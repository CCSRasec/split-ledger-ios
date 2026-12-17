public struct Settlement: Hashable, Sendable {
    public let from: Participant.ID
    public let to: Participant.ID
    public let amount: Money

    public init(from: Participant.ID, to: Participant.ID, amount: Money) {
        self.from = from
        self.to = to
        self.amount = amount
    }
}

/// Lista de acertos pelo método guloso: o maior devedor paga ao maior credor
/// o menor dos dois valores, e repete até zerar.
///
/// Gera no máximo `n − 1` transferências, mas não garante o mínimo absoluto
/// (esse problema é NP-difícil). Empates seguem a ordem dos saldos recebidos,
/// então a saída é determinística.
public enum SettlementPlanner {
    public static func settle(_ balances: [Balance]) -> [Settlement] {
        var creditors = balances.enumerated()
            .filter { $0.element.net.isPositive }
            .map { (order: $0.offset, id: $0.element.participantID, amount: $0.element.net) }
        var debtors = balances.enumerated()
            .filter { $0.element.net.isNegative }
            .map { (order: $0.offset, id: $0.element.participantID, amount: $0.element.net.magnitude) }

        var settlements: [Settlement] = []
        while let creditorIndex = largest(in: creditors), let debtorIndex = largest(in: debtors) {
            let amount = min(creditors[creditorIndex].amount, debtors[debtorIndex].amount)
            settlements.append(
                Settlement(from: debtors[debtorIndex].id, to: creditors[creditorIndex].id, amount: amount))
            creditors[creditorIndex].amount -= amount
            debtors[debtorIndex].amount -= amount
            creditors.removeAll { !$0.amount.isPositive }
            debtors.removeAll { !$0.amount.isPositive }
        }
        return settlements
    }

    private static func largest(in entries: [(order: Int, id: Participant.ID, amount: Money)]) -> Int? {
        entries.indices.max { lhs, rhs in
            entries[lhs].amount != entries[rhs].amount
                ? entries[lhs].amount < entries[rhs].amount
                : entries[lhs].order > entries[rhs].order
        }
    }
}
