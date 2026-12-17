import Foundation
import LedgerKit
import Observation

@MainActor
@Observable
public final class ExpenseFormViewModel {
    public enum SplitMode: String, CaseIterable, Sendable {
        case equal
        case weighted
        case percentage
    }

    public let group: LedgerGroup
    public var title = ""
    public var amount = Money.zero
    public var payerID: Participant.ID
    public var date: Date
    public var mode = SplitMode.equal
    public private(set) var included: Set<Participant.ID>
    public private(set) var weights: [Participant.ID: Int]
    /// Percentual inteiro na tela; vira pontos-base (×100) na regra de divisão.
    public private(set) var percentages: [Participant.ID: Int]
    public private(set) var error: ExpenseValidationError?
    public private(set) var saveFailed = false
    public private(set) var isSaving = false

    @ObservationIgnored private let repository: any LedgerRepository
    @ObservationIgnored private let makeID: @Sendable () -> UUID

    public init(
        group: LedgerGroup,
        repository: any LedgerRepository,
        now: @Sendable () -> Date = Date.init,
        makeID: @escaping @Sendable () -> UUID = UUID.init
    ) {
        self.group = group
        self.repository = repository
        self.makeID = makeID
        self.payerID = group.participants.first?.id ?? UUID()
        self.date = now()
        self.included = Set(group.participants.map(\.id))
        self.weights = Dictionary(uniqueKeysWithValues: group.participants.map { ($0.id, 1) })
        self.percentages = Self.evenPercentages(for: group.participants.map(\.id))
    }

    public static let weightRange = 1...20

    public func isIncluded(_ participant: Participant) -> Bool { included.contains(participant.id) }

    public func setIncluded(_ isIncluded: Bool, for participant: Participant) {
        if isIncluded { included.insert(participant.id) } else { included.remove(participant.id) }
        percentages = Self.evenPercentages(for: includedIDs)
        error = nil
    }

    public func weight(of participant: Participant) -> Int { weights[participant.id] ?? 1 }

    public func setWeight(_ weight: Int, for participant: Participant) {
        weights[participant.id] = min(max(weight, Self.weightRange.lowerBound), Self.weightRange.upperBound)
    }

    public func percentage(of participant: Participant) -> Int { percentages[participant.id] ?? 0 }

    public func setPercentage(_ percentage: Int, for participant: Participant) {
        percentages[participant.id] = min(max(percentage, 0), 100)
    }

    public var percentageTotal: Int {
        includedIDs.reduce(0) { $0 + (percentages[$1] ?? 0) }
    }

    public var split: SplitRule {
        let ids = includedIDs
        switch mode {
        case .equal:
            return .equal(ids)
        case .weighted:
            return .weighted(ids.map { .init(participantID: $0, value: weights[$0] ?? 1) })
        case .percentage:
            return .percentage(ids.map { .init(participantID: $0, value: (percentages[$0] ?? 0) * 100) })
        }
    }

    /// Prévia de quanto cada um paga; vazia enquanto a divisão não fecha.
    public var preview: [Participant.ID: Money] {
        (try? SplitCalculator.allocate(amount, by: split)) ?? [:]
    }

    public func save() async -> Bool {
        let draft = Expense(
            id: makeID(), groupID: group.id, title: title, amount: amount, payerID: payerID, split: split, date: date)
        switch LedgerValidator.validate(draft, in: group) {
        case .failure(let failure):
            error = failure
            return false
        case .success(let expense):
            error = nil
            isSaving = true
            defer { isSaving = false }
            do {
                try await repository.save(expense)
                saveFailed = false
                return true
            } catch {
                saveFailed = true
                return false
            }
        }
    }

    private var includedIDs: [Participant.ID] {
        group.participants.map(\.id).filter(included.contains)
    }

    /// 100% dividido em inteiros; a sobra vai para os primeiros (3 pessoas → 34, 33, 33).
    static func evenPercentages(for ids: [Participant.ID]) -> [Participant.ID: Int] {
        guard !ids.isEmpty else { return [:] }
        let base = 100 / ids.count
        let extra = 100 % ids.count
        return Dictionary(
            uniqueKeysWithValues: ids.enumerated().map { ($0.element, base + ($0.offset < extra ? 1 : 0)) })
    }
}
