/// Saldo líquido de alguém no grupo: positivo = tem a receber, negativo = deve.
public struct Balance: Hashable, Sendable {
    public let participantID: Participant.ID
    public let paid: Money
    public let owed: Money

    public var net: Money { paid - owed }

    public init(participantID: Participant.ID, paid: Money, owed: Money) {
        self.participantID = participantID
        self.paid = paid
        self.owed = owed
    }
}

public enum BalanceCalculator {
    /// Um saldo por participante, na ordem do grupo. A soma dos `net` é sempre zero.
    public static func balances(for group: LedgerGroup, expenses: [Expense]) throws(SplitError) -> [Balance] {
        var paid: [Participant.ID: Money] = [:]
        var owed: [Participant.ID: Money] = [:]

        for expense in expenses where expense.groupID == group.id {
            paid[expense.payerID, default: .zero] += expense.amount
            for (participantID, share) in try SplitCalculator.allocate(expense.amount, by: expense.split) {
                owed[participantID, default: .zero] += share
            }
        }

        return group.participants.map { participant in
            Balance(
                participantID: participant.id,
                paid: paid[participant.id] ?? .zero,
                owed: owed[participant.id] ?? .zero
            )
        }
    }
}
