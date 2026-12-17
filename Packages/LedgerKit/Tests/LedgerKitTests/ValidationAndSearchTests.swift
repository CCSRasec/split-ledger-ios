import LedgerKit
import XCTest

final class GroupValidationTests: XCTestCase {
    func testNormalizesWhitespace() throws {
        let group = LedgerGroup(
            name: "  Viagem   Rio ", participants: [Participant(name: " Ana "), Participant(name: "Bruno  Lima")],
            createdAt: Fixture.date)
        let valid = try LedgerValidator.validate(group).get()
        XCTAssertEqual(valid.name, "Viagem Rio")
        XCTAssertEqual(valid.participants.map(\.name), ["Ana", "Bruno Lima"])
    }

    func testCollectsAllErrors() {
        let group = LedgerGroup(
            name: "   ", participants: [Participant(name: "Ana")], createdAt: Fixture.date)
        XCTAssertEqual(errors(group), [.emptyName, .notEnoughParticipants(minimum: 2)])
    }

    func testDuplicateNamesIgnoreCaseAndAccents() {
        let group = LedgerGroup(
            name: "Casa", participants: [Participant(name: "José"), Participant(name: "jose"), Participant(name: " ")],
            createdAt: Fixture.date)
        XCTAssertEqual(errors(group), [.duplicateParticipantName("jose"), .emptyParticipantName])
    }

    func testLengthLimits() {
        let long = String(repeating: "a", count: LedgerValidator.nameLimit + 1)
        let exact = String(repeating: "b", count: LedgerValidator.nameLimit)
        let group = LedgerGroup(
            name: long, participants: [Participant(name: long), Participant(name: exact)], createdAt: Fixture.date)
        XCTAssertEqual(errors(group), [.nameTooLong(limit: 60), .participantNameTooLong(limit: 60)])
    }

    func testNamesAtTheLimitAreAccepted() throws {
        let exact = String(repeating: "c", count: LedgerValidator.nameLimit)
        let group = LedgerGroup(
            name: exact, participants: [Participant(name: exact), Participant(name: "Ana")], createdAt: Fixture.date)
        XCTAssertEqual(try LedgerValidator.validate(group).get().name, exact)
    }

    private func errors(_ group: LedgerGroup) -> [GroupValidationError] {
        if case .failure(let failure) = LedgerValidator.validate(group) { return failure.errors }
        return []
    }
}

final class ExpenseValidationTests: XCTestCase {
    private let group = Fixture.group([Fixture.ana, Fixture.bruno])

    func testValidExpenseIsNormalized() throws {
        var expense = Fixture.expense(1_000, paidBy: Fixture.ana, split: .equal([Fixture.ana.id]), group: group)
        expense.title = "  Mercado  da   esquina "
        XCTAssertEqual(try LedgerValidator.validate(expense, in: group).get().title, "Mercado da esquina")
    }

    func testRejectsInvalidExpenses() {
        var expense = Fixture.expense(1_000, paidBy: Fixture.ana, split: .equal([Fixture.ana.id]), group: group)
        expense.title = " "
        XCTAssertEqual(error(expense), .emptyTitle)

        expense.title = String(repeating: "x", count: 61)
        XCTAssertEqual(error(expense), .titleTooLong(limit: 60))

        expense.title = String(repeating: "x", count: 60)
        XCTAssertNil(error(expense))

        expense.title = "Mercado"
        expense.payerID = Fixture.carla.id
        XCTAssertEqual(error(expense), .payerNotInGroup)

        expense.payerID = Fixture.ana.id
        expense.split = .equal([Fixture.ana.id, Fixture.carla.id])
        XCTAssertEqual(error(expense), .participantNotInGroup)

        expense.split = .equal([])
        XCTAssertEqual(error(expense), .split(.noParticipants))

        expense.split = .equal([Fixture.ana.id])
        expense.amount = .zero
        XCTAssertEqual(error(expense), .split(.nonPositiveAmount))
    }

    private func error(_ expense: Expense) -> ExpenseValidationError? {
        if case .failure(let error) = LedgerValidator.validate(expense, in: group) { return error }
        return nil
    }
}

final class LedgerSearchTests: XCTestCase {
    func testMatchesGroupOrParticipantIgnoringCaseAndAccents() {
        let trip = LedgerGroup(name: "Viagem São Paulo", participants: [Fixture.ana], createdAt: Fixture.date)
        let house = LedgerGroup(
            name: "República", participants: [Participant(name: "Joaquim")], createdAt: Fixture.date)
        let groups = [trip, house]

        XCTAssertEqual(LedgerSearch.filter(groups, query: "sao"), [trip])
        XCTAssertEqual(LedgerSearch.filter(groups, query: "REPUBLICA"), [house])
        XCTAssertEqual(LedgerSearch.filter(groups, query: "joaq"), [house])
        XCTAssertEqual(LedgerSearch.filter(groups, query: "   "), groups)
        XCTAssertEqual(LedgerSearch.filter(groups, query: "xyz"), [])
    }
}

final class InMemoryLedgerRepositoryTests: XCTestCase {
    func testDeletingGroupRemovesItsExpenses() async throws {
        let group = Fixture.group()
        let repository = InMemoryLedgerRepository(groups: [group])
        try await repository.save(Fixture.expense(100, paidBy: Fixture.ana, split: .equal([Fixture.ana.id])))

        try await repository.deleteGroup(id: group.id)

        let groups = try await repository.groups()
        let expenses = try await repository.expenses(inGroup: group.id)
        XCTAssertTrue(groups.isEmpty)
        XCTAssertTrue(expenses.isEmpty)
    }

    func testExpenseRequiresExistingGroup() async {
        let repository = InMemoryLedgerRepository()
        do {
            try await repository.save(Fixture.expense(100, paidBy: Fixture.ana, split: .equal([Fixture.ana.id])))
            XCTFail("deveria falhar")
        } catch {
            XCTAssertEqual(error as? LedgerRepositoryError, .groupNotFound)
        }
    }
}
