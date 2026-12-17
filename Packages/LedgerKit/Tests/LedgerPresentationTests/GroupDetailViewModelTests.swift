import Foundation
import LedgerKit
import LedgerPresentation
import XCTest

@MainActor
final class GroupDetailViewModelTests: XCTestCase {
    private let ana = Participant(name: "Ana")
    private let bruno = Participant(name: "Bruno")

    private func makeGroup() -> LedgerGroup {
        LedgerGroup(name: "Casa", participants: [ana, bruno], createdAt: fixedDate)
    }

    func testLoadBuildsSummary() async {
        let group = makeGroup()
        let expense = Expense(
            groupID: group.id, title: "Luz", amount: Money(cents: 6_001), payerID: ana.id,
            split: .equal([ana.id, bruno.id]), date: fixedDate)
        let viewModel = GroupDetailViewModel(
            groupID: group.id, repository: InMemoryLedgerRepository(groups: [group], expenses: [expense]))

        await viewModel.load()

        XCTAssertEqual(viewModel.state, .loaded)
        XCTAssertEqual(viewModel.expenses, [expense])
        XCTAssertEqual(viewModel.summary?.totalSpent, Money(cents: 6_001))
        XCTAssertEqual(viewModel.summary?.transfers.first?.from, bruno)
        XCTAssertEqual(viewModel.summary?.transfers.first?.amount, Money(cents: 3_000))
        XCTAssertEqual(viewModel.payerName(of: expense), "Ana")
    }

    func testMissingGroupAndFailure() async {
        let repository = InMemoryLedgerRepository()
        let viewModel = GroupDetailViewModel(groupID: UUID(), repository: repository)

        await viewModel.load()
        XCTAssertEqual(viewModel.state, .notFound)

        await repository.failNextOperations(with: StubError())
        await viewModel.load()
        XCTAssertEqual(viewModel.state, .failed)
    }

    func testDeletingExpenseRecomputesBalances() async {
        let group = makeGroup()
        let expense = Expense(
            groupID: group.id, title: "Luz", amount: Money(cents: 1_000), payerID: ana.id,
            split: .equal([ana.id, bruno.id]), date: fixedDate)
        let viewModel = GroupDetailViewModel(
            groupID: group.id, repository: InMemoryLedgerRepository(groups: [group], expenses: [expense]))
        await viewModel.load()

        await viewModel.delete(expense)

        XCTAssertTrue(viewModel.expenses.isEmpty)
        XCTAssertEqual(viewModel.summary?.isSettled, true)
    }
}
