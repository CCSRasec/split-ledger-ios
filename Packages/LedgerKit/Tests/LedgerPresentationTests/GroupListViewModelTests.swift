import Foundation
import LedgerKit
import LedgerPresentation
import XCTest

@MainActor
final class GroupListViewModelTests: XCTestCase {
    private let trip = LedgerGroup(
        name: "Viagem Salvador", participants: [Participant(name: "Ana"), Participant(name: "Bruno")],
        createdAt: fixedDate.addingTimeInterval(60))
    private let house = LedgerGroup(
        name: "República", participants: [Participant(name: "Joaquim"), Participant(name: "Lia")],
        createdAt: fixedDate)

    func testLoadShowsNewestFirst() async {
        let viewModel = GroupListViewModel(repository: InMemoryLedgerRepository(groups: [house, trip]))
        XCTAssertEqual(viewModel.state, .idle)

        await viewModel.load()

        XCTAssertEqual(viewModel.state, .loaded)
        XCTAssertEqual(viewModel.visibleGroups, [trip, house])
    }

    func testSearchIsDebounced() async throws {
        let viewModel = GroupListViewModel(
            repository: InMemoryLedgerRepository(groups: [house, trip]), searchDebounce: .milliseconds(300))
        await viewModel.load()

        viewModel.query = "r"
        viewModel.query = "rep"
        try await Task.sleep(for: .milliseconds(60))
        XCTAssertEqual(viewModel.visibleGroups, [trip, house], "não filtra antes do debounce")

        try await waitUntil { viewModel.visibleGroups == [house] }
        viewModel.query = ""
        try await waitUntil { viewModel.visibleGroups == [trip, house] }
    }

    func testReloadKeepsCurrentFilter() async throws {
        let repository = InMemoryLedgerRepository(groups: [house])
        let viewModel = GroupListViewModel(repository: repository, searchDebounce: .milliseconds(1))
        await viewModel.load()
        viewModel.query = "salvador"
        try await waitUntil { viewModel.visibleGroups.isEmpty }

        try await repository.save(trip)
        await viewModel.load()

        XCTAssertEqual(viewModel.visibleGroups, [trip])
    }

    func testFailureAndDelete() async {
        let repository = InMemoryLedgerRepository(groups: [house, trip])
        let viewModel = GroupListViewModel(repository: repository)
        await viewModel.load()

        await viewModel.delete(house)
        XCTAssertEqual(viewModel.groups, [trip])

        await repository.failNextOperations(with: StubError())
        await viewModel.load()
        XCTAssertEqual(viewModel.state, .failed)
    }
}
