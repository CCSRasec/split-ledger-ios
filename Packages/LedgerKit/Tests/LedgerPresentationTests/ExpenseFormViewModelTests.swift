import Foundation
import LedgerKit
import LedgerPresentation
import XCTest

@MainActor
final class ExpenseFormViewModelTests: XCTestCase {
    private let ana = Participant(name: "Ana")
    private let bruno = Participant(name: "Bruno")
    private let carla = Participant(name: "Carla")

    private func makeViewModel(repository: InMemoryLedgerRepository? = nil) async -> (
        ExpenseFormViewModel, InMemoryLedgerRepository
    ) {
        let group = LedgerGroup(name: "Viagem", participants: [ana, bruno, carla], createdAt: fixedDate)
        let repository = repository ?? InMemoryLedgerRepository(groups: [group])
        let viewModel = ExpenseFormViewModel(group: group, repository: repository, now: { fixedDate })
        return (viewModel, repository)
    }

    func testDefaults() async {
        let (viewModel, _) = await makeViewModel()
        XCTAssertEqual(viewModel.payerID, ana.id)
        XCTAssertEqual(viewModel.date, fixedDate)
        XCTAssertEqual(viewModel.split, .equal([ana.id, bruno.id, carla.id]))
        XCTAssertEqual([ana, bruno, carla].map(viewModel.percentage(of:)), [34, 33, 33])
        XCTAssertEqual(viewModel.percentageTotal, 100)
        XCTAssertTrue(viewModel.preview.isEmpty, "sem valor não há prévia")
    }

    func testPreviewFollowsModeAndParticipants() async {
        let (viewModel, _) = await makeViewModel()
        viewModel.amount = Money(cents: 100)
        XCTAssertEqual(
            viewModel.preview, [ana.id: Money(cents: 34), bruno.id: Money(cents: 33), carla.id: Money(cents: 33)])

        viewModel.mode = .weighted
        viewModel.setWeight(2, for: carla)
        XCTAssertEqual(
            viewModel.preview, [ana.id: Money(cents: 25), bruno.id: Money(cents: 25), carla.id: Money(cents: 50)])

        viewModel.setIncluded(false, for: bruno)
        XCTAssertEqual(viewModel.preview, [ana.id: Money(cents: 33), carla.id: Money(cents: 67)])
        XCTAssertEqual(viewModel.percentage(of: ana), 50, "percentuais são redistribuídos ao mudar quem participa")
    }

    func testPercentageModeUsesBasisPointsAndBlocksWrongTotal() async {
        let (viewModel, _) = await makeViewModel()
        viewModel.amount = Money(cents: 1_000)
        viewModel.mode = .percentage
        viewModel.setPercentage(50, for: ana)
        viewModel.setPercentage(30, for: bruno)
        viewModel.setPercentage(20, for: carla)
        XCTAssertEqual(
            viewModel.split,
            .percentage([
                .init(participantID: ana.id, value: 5_000), .init(participantID: bruno.id, value: 3_000),
                .init(participantID: carla.id, value: 2_000),
            ]))
        XCTAssertEqual(viewModel.preview[ana.id], Money(cents: 500))

        viewModel.setPercentage(150, for: carla)
        XCTAssertEqual(viewModel.percentage(of: carla), 100, "limita a 100")
        XCTAssertEqual(viewModel.percentageTotal, 180)
        XCTAssertTrue(viewModel.preview.isEmpty)
    }

    func testWeightIsClamped() async {
        let (viewModel, _) = await makeViewModel()
        viewModel.setWeight(0, for: ana)
        viewModel.setWeight(99, for: bruno)
        XCTAssertEqual(viewModel.weight(of: ana), 1)
        XCTAssertEqual(viewModel.weight(of: bruno), 20)
    }

    func testSaveValidatesAndPersists() async throws {
        let (viewModel, repository) = await makeViewModel()
        viewModel.amount = Money(cents: 4_500)

        let rejected = await viewModel.save()
        XCTAssertFalse(rejected)
        XCTAssertEqual(viewModel.error, .emptyTitle)

        viewModel.title = " Jantar "
        viewModel.payerID = bruno.id
        let saved = await viewModel.save()

        XCTAssertTrue(saved)
        XCTAssertNil(viewModel.error)
        let stored = try await repository.expenses(inGroup: viewModel.group.id)
        XCTAssertEqual(stored.count, 1)
        XCTAssertEqual(stored.first?.title, "Jantar")
        XCTAssertEqual(stored.first?.payerID, bruno.id)
        XCTAssertEqual(stored.first?.amount, Money(cents: 4_500))
    }

    func testSaveReportsSplitErrorsAndStorageFailure() async {
        let (viewModel, repository) = await makeViewModel()
        viewModel.title = "Táxi"
        viewModel.amount = Money(cents: 100)
        viewModel.mode = .percentage
        viewModel.setPercentage(10, for: ana)
        var saved = await viewModel.save()
        XCTAssertFalse(saved)
        XCTAssertEqual(viewModel.error, .split(.percentagesMustTotal100(actual: 7_600)))

        viewModel.mode = .equal
        await repository.failNextOperations(with: StubError())
        saved = await viewModel.save()
        XCTAssertFalse(saved)
        XCTAssertTrue(viewModel.saveFailed)
    }
}
