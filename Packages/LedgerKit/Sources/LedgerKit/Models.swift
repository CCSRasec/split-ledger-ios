import Foundation

public struct Participant: Identifiable, Hashable, Sendable, Codable {
    public let id: UUID
    public var name: String

    public init(id: UUID = UUID(), name: String) {
        self.id = id
        self.name = name
    }
}

public struct LedgerGroup: Identifiable, Hashable, Sendable, Codable {
    public let id: UUID
    public var name: String
    /// A ordem é significativa: desempata a distribuição de centavos e a lista de acertos.
    public var participants: [Participant]
    public let createdAt: Date

    public init(id: UUID = UUID(), name: String, participants: [Participant], createdAt: Date) {
        self.id = id
        self.name = name
        self.participants = participants
        self.createdAt = createdAt
    }

    public func participant(id: Participant.ID) -> Participant? {
        participants.first { $0.id == id }
    }
}

/// Como uma despesa é dividida. Pesos e percentuais são inteiros para manter a conta exata.
public enum SplitRule: Hashable, Sendable, Codable {
    /// Partes iguais entre os participantes listados.
    case equal([Participant.ID])
    /// Proporcional a pesos inteiros positivos (ex.: casal = 2, pessoa = 1).
    case weighted([Share])
    /// Percentual em pontos-base (10000 = 100%), somando exatamente 10000.
    case percentage([Share])

    public struct Share: Hashable, Sendable, Codable {
        public let participantID: Participant.ID
        public let value: Int

        public init(participantID: Participant.ID, value: Int) {
            self.participantID = participantID
            self.value = value
        }
    }

    public static let fullPercentage = 10_000

    public var participantIDs: [Participant.ID] {
        switch self {
        case .equal(let ids): ids
        case .weighted(let shares), .percentage(let shares): shares.map(\.participantID)
        }
    }

    /// Pesos que alimentam a distribuição; dividir por igual é peso 1 para todos.
    public var weights: [Share] {
        switch self {
        case .equal(let ids): ids.map { Share(participantID: $0, value: 1) }
        case .weighted(let shares), .percentage(let shares): shares
        }
    }
}

public struct Expense: Identifiable, Hashable, Sendable, Codable {
    public let id: UUID
    public let groupID: LedgerGroup.ID
    public var title: String
    public var amount: Money
    public var payerID: Participant.ID
    public var split: SplitRule
    public var date: Date

    public init(
        id: UUID = UUID(),
        groupID: LedgerGroup.ID,
        title: String,
        amount: Money,
        payerID: Participant.ID,
        split: SplitRule,
        date: Date
    ) {
        self.id = id
        self.groupID = groupID
        self.title = title
        self.amount = amount
        self.payerID = payerID
        self.split = split
        self.date = date
    }
}
