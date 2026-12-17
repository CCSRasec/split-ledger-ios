import Foundation
import LedgerKit
import LedgerPresentation
import XCTest

@MainActor
final class GroupFormViewModelTests: XCTestCase {
    func testAddAndRemoveParticipants() {
        let viewModel = GroupFormViewModel(repository: InMemoryLedgerRepository(), makeID: sequentialIDs())

        viewModel.newParticipantName = "   "
        XCTAssertFalse(viewModel.canAddParticipant)
        viewModel.addParticipant()
        XCTAssertTrue(viewModel.participants.isEmpty)

        for name in ["Ana", "Bruno", "Carla"] {
            viewModel.newParticipantName = name
            viewModel.addParticipant()
        }
        XCTAssertEqual(viewModel.newParticipantName, "")
        viewModel.removeParticipants(atOffsets: IndexSet(integer: 1))

        XCTAssertEqual(viewModel.participants.map(\.name), ["Ana", "Carla"])
    }

    func testCanSaveNeedsNameAndTwoParticipants() {
        let viewModel = GroupFormViewModel(repository: InMemoryLedgerRepository())
        viewModel.name = "Casa"
        viewModel.newParticipantName = "Ana"
        viewModel.addParticipant()
        XCTAssertFalse(viewModel.canSave)

        viewModel.newParticipantName = "Bruno"
        viewModel.addParticipant()
        XCTAssertTrue(viewModel.canSave)

        viewModel.name = "  "
        XCTAssertFalse(viewModel.canSave)
    }

    func testSavePersistsNormalizedGroup() async throws {
        let repository = InMemoryLedgerRepository()
        let viewModel = GroupFormViewModel(repository: repository, now: { fixedDate }, makeID: sequentialIDs())
        viewModel.name = " Viagem  Rio "
        for name in ["Ana", "Bruno"] {
            viewModel.newParticipantName = name
            viewModel.addParticipant()
        }

        let saved = await viewModel.save()

        XCTAssertEqual(saved?.name, "Viagem Rio")
        XCTAssertEqual(saved?.createdAt, fixedDate)
        let stored = try await repository.groups()
        XCTAssertEqual(stored, [saved].compactMap { $0 })
    }

    func testValidationErrorsAreExposed() async throws {
        let repository = InMemoryLedgerRepository()
        let viewModel = GroupFormViewModel(repository: repository)
        viewModel.name = "Casa"
        for name in ["Ana", "ana"] {
            viewModel.newParticipantName = name
            viewModel.addParticipant()
        }

        let saved = await viewModel.save()

        XCTAssertNil(saved)
        XCTAssertEqual(viewModel.errors, [.duplicateParticipantName("ana")])
        let stored = try await repository.groups()
        XCTAssertTrue(stored.isEmpty)
    }

    func testStorageFailureIsReported() async {
        let repository = InMemoryLedgerRepository()
        await repository.failNextOperations(with: StubError())
        let viewModel = GroupFormViewModel(repository: repository)
        viewModel.name = "Casa"
        for name in ["Ana", "Bruno"] {
            viewModel.newParticipantName = name
            viewModel.addParticipant()
        }

        let saved = await viewModel.save()

        XCTAssertNil(saved)
        XCTAssertTrue(viewModel.saveFailed)
        XCTAssertFalse(viewModel.isSaving)
    }
}
