import Foundation
import LedgerKit
import LedgerPersistence
import XCTest

/// Exercitam escrita e leitura simultâneas. Rodar também com `swift test --sanitize=thread`:
/// qualquer acesso ao contexto fora da fila dele aparece como data race.
final class ConcurrencyTests: XCTestCase {
    private let people = (0..<4).map { Participant(id: UUID(), name: "P\($0)") }
    private let date = Date(timeIntervalSince1970: 1_800_000_000)

    func testConcurrentWritesAreAllPersisted() async throws {
        let repository = try CoreDataLedgerRepository(store: .inMemory)
        let group = LedgerGroup(name: "Casa", participants: people, createdAt: date)
        try await repository.save(group)
        let ids = people.map(\.id)
        let payer = people[0].id

        try await withThrowingTaskGroup(of: Void.self) { tasks in
            for index in 0..<200 {
                tasks.addTask {
                    try await repository.save(
                        Expense(
                            groupID: group.id, title: "Item \(index)", amount: Money(cents: Int64(index + 1)),
                            payerID: payer, split: .equal(ids), date: Date(timeIntervalSince1970: Double(index))))
                }
            }
            try await tasks.waitForAll()
        }

        let expenses = try await repository.expenses(inGroup: group.id)
        XCTAssertEqual(expenses.count, 200)
        XCTAssertEqual(expenses.map(\.amount).sum(), Money(cents: 200 * 201 / 2))
    }

    func testReadersSeeConsistentSnapshotsWhileWritersRun() async throws {
        let repository = try CoreDataLedgerRepository(store: .inMemory)
        let group = LedgerGroup(name: "Viagem", participants: people, createdAt: date)
        try await repository.save(group)
        let ids = people.map(\.id)
        let payer = people[1].id

        try await withThrowingTaskGroup(of: Void.self) { tasks in
            for index in 0..<100 {
                tasks.addTask {
                    try await repository.save(
                        Expense(
                            groupID: group.id, title: "Item \(index)", amount: Money(cents: 300), payerID: payer,
                            split: .equal(ids), date: Date(timeIntervalSince1970: Double(index))))
                }
                tasks.addTask {
                    let expenses = try await repository.expenses(inGroup: group.id)
                    let summary = try GroupSummary(group: group, expenses: expenses)
                    XCTAssertEqual(summary.lines.map(\.balance.net).sum(), .zero)
                }
            }
            try await tasks.waitForAll()
        }

        let final = try await repository.expenses(inGroup: group.id)
        XCTAssertEqual(final.count, 100)
    }

    func testConcurrentUpsertsOfSameGroupKeepOneRecord() async throws {
        let repository = try CoreDataLedgerRepository(store: .inMemory)
        let base = LedgerGroup(name: "Base", participants: people, createdAt: date)

        try await withThrowingTaskGroup(of: Void.self) { tasks in
            for index in 0..<50 {
                tasks.addTask {
                    var copy = base
                    copy.name = "Nome \(index)"
                    try await repository.save(copy)
                }
            }
            try await tasks.waitForAll()
        }

        let groups = try await repository.groups()
        XCTAssertEqual(groups.count, 1)
        XCTAssertEqual(groups.first?.participants, people)
    }
}
