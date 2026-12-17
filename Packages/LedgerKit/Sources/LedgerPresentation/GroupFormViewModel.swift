import Foundation
import LedgerKit
import Observation

@MainActor
@Observable
public final class GroupFormViewModel {
    public var name = ""
    public var newParticipantName = ""
    public private(set) var participants: [Participant] = []
    public private(set) var errors: [GroupValidationError] = []
    public private(set) var isSaving = false
    public private(set) var saveFailed = false

    @ObservationIgnored private let repository: any LedgerRepository
    @ObservationIgnored private let now: @Sendable () -> Date
    @ObservationIgnored private let makeID: @Sendable () -> UUID

    public init(
        repository: any LedgerRepository,
        now: @escaping @Sendable () -> Date = Date.init,
        makeID: @escaping @Sendable () -> UUID = UUID.init
    ) {
        self.repository = repository
        self.now = now
        self.makeID = makeID
    }

    public var canAddParticipant: Bool {
        !newParticipantName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var canSave: Bool {
        !isSaving && !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && participants.count >= LedgerValidator.minimumParticipants
    }

    public func addParticipant() {
        guard canAddParticipant else { return }
        participants.append(Participant(id: makeID(), name: newParticipantName))
        newParticipantName = ""
        errors = []
    }

    public func removeParticipants(atOffsets offsets: IndexSet) {
        participants = participants.enumerated().filter { !offsets.contains($0.offset) }.map(\.element)
        errors = []
    }

    /// Valida, persiste e devolve o grupo salvo; `nil` quando há erro (exposto em `errors`/`saveFailed`).
    public func save() async -> LedgerGroup? {
        let draft = LedgerGroup(id: makeID(), name: name, participants: participants, createdAt: now())
        switch LedgerValidator.validate(draft) {
        case .failure(let failure):
            errors = failure.errors
            return nil
        case .success(let group):
            errors = []
            isSaving = true
            defer { isSaving = false }
            do {
                try await repository.save(group)
                saveFailed = false
                return group
            } catch {
                saveFailed = true
                return nil
            }
        }
    }
}
