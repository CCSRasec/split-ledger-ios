import Foundation
import LedgerKit
import LedgerPersistence
import XCTest

final class CoreDataLedgerRepositoryTests: XCTestCase {
    private let ana = Participant(id: UUID(), name: "Ana")
    private let bruno = Participant(id: UUID(), name: "Bruno")
    private let carla = Participant(id: UUID(), name: "Carla")
    private let date = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeGroup(name: String = "Viagem", createdAt: Date? = nil) -> LedgerGroup {
        LedgerGroup(name: name, participants: [carla, ana, bruno], createdAt: createdAt ?? date)
    }

    private func makeExpense(
        in group: LedgerGroup, cents: Int64 = 1_000, split: SplitRule? = nil, offset: TimeInterval = 0
    )
        -> Expense
    {
        Expense(
            groupID: group.id, title: "Mercado", amount: Money(cents: cents), payerID: ana.id,
            split: split ?? .equal(group.participants.map(\.id)), date: date.addingTimeInterval(offset))
    }

    func testGroupRoundTripKeepsParticipantOrder() async throws {
        let repository = try CoreDataLedgerRepository(store: .inMemory)
        let older = makeGroup(name: "Antigo", createdAt: date)
        let newer = makeGroup(name: "Novo", createdAt: date.addingTimeInterval(60))

        try await repository.save(older)
        try await repository.save(newer)

        let groups = try await repository.groups()
        XCTAssertEqual(groups, [newer, older])
        XCTAssertEqual(groups.first?.participants.map(\.name), ["Carla", "Ana", "Bruno"])
        let fetched = try await repository.group(id: older.id)
        XCTAssertEqual(fetched, older)
        let missing = try await repository.group(id: UUID())
        XCTAssertNil(missing)
    }

    func testSavingExistingGroupUpdatesInPlace() async throws {
        let repository = try CoreDataLedgerRepository(store: .inMemory)
        var group = makeGroup()
        try await repository.save(group)

        group.name = "Viagem Rio"
        group.participants = [bruno, Participant(id: UUID(), name: "Davi")]
        try await repository.save(group)

        let groups = try await repository.groups()
        XCTAssertEqual(groups, [group])
    }

    func testExpensesRoundTripEverySplitRule() async throws {
        let repository = try CoreDataLedgerRepository(store: .inMemory)
        let group = makeGroup()
        try await repository.save(group)
        let rules: [SplitRule] = [
            .equal([ana.id, bruno.id]),
            .weighted([.init(participantID: ana.id, value: 2), .init(participantID: carla.id, value: 1)]),
            .percentage([.init(participantID: bruno.id, value: 2_500), .init(participantID: carla.id, value: 7_500)]),
        ]
        let expenses = rules.enumerated().map {
            makeExpense(in: group, cents: 1_001, split: $0.element, offset: Double($0.offset))
        }

        for expense in expenses { try await repository.save(expense) }

        let stored = try await repository.expenses(inGroup: group.id)
        XCTAssertEqual(stored, expenses.reversed())
    }

    func testDeletingGroupCascadesToExpenses() async throws {
        let repository = try CoreDataLedgerRepository(store: .inMemory)
        let group = makeGroup()
        let other = makeGroup(name: "Casa")
        try await repository.save(group)
        try await repository.save(other)
        try await repository.save(makeExpense(in: group))
        let kept = makeExpense(in: other)
        try await repository.save(kept)

        try await repository.deleteGroup(id: group.id)

        let removed = try await repository.expenses(inGroup: group.id)
        let remaining = try await repository.expenses(inGroup: other.id)
        XCTAssertTrue(removed.isEmpty)
        XCTAssertEqual(remaining, [kept])
    }

    func testDeleteExpense() async throws {
        let repository = try CoreDataLedgerRepository(store: .inMemory)
        let group = makeGroup()
        try await repository.save(group)
        let first = makeExpense(in: group)
        let second = makeExpense(in: group, offset: 10)
        try await repository.save(first)
        try await repository.save(second)

        try await repository.deleteExpense(id: first.id)

        let stored = try await repository.expenses(inGroup: group.id)
        XCTAssertEqual(stored, [second])
    }

    func testExpenseForMissingGroupFailsWithoutSideEffects() async throws {
        let repository = try CoreDataLedgerRepository(store: .inMemory)
        let ghost = makeGroup()

        do {
            try await repository.save(makeExpense(in: ghost))
            XCTFail("deveria falhar")
        } catch {
            XCTAssertEqual(error as? LedgerRepositoryError, .groupNotFound)
        }

        let groups = try await repository.groups()
        XCTAssertTrue(groups.isEmpty)
    }

    func testSQLiteStoreSurvivesReopening() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("ledger.sqlite")
        let group = makeGroup()
        let expense = makeExpense(in: group)

        do {
            let repository = try CoreDataLedgerRepository(store: .sqlite(url))
            try await repository.save(group)
            try await repository.save(expense)
        }

        let reopened = try CoreDataLedgerRepository(store: .sqlite(url))
        let groups = try await reopened.groups()
        let expenses = try await reopened.expenses(inGroup: group.id)
        XCTAssertEqual(groups, [group])
        XCTAssertEqual(expenses, [expense])
    }
}
