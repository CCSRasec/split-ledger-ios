/// Visão consolidada de um grupo, pronta para tela e para o texto compartilhável.
public struct GroupSummary: Hashable, Sendable {
    public struct Line: Hashable, Sendable {
        public let participant: Participant
        public let balance: Balance
    }

    public struct Transfer: Hashable, Sendable {
        public let from: Participant
        public let to: Participant
        public let amount: Money
    }

    public let group: LedgerGroup
    public let totalSpent: Money
    public let lines: [Line]
    public let transfers: [Transfer]

    public var isSettled: Bool { transfers.isEmpty }

    public init(group: LedgerGroup, expenses: [Expense]) throws(SplitError) {
        let groupExpenses = expenses.filter { $0.groupID == group.id }
        let balances = try BalanceCalculator.balances(for: group, expenses: groupExpenses)
        let byID = Dictionary(uniqueKeysWithValues: group.participants.map { ($0.id, $0) })

        self.group = group
        self.totalSpent = groupExpenses.map(\.amount).sum()
        self.lines = zip(group.participants, balances).map { Line(participant: $0, balance: $1) }
        self.transfers = SettlementPlanner.settle(balances).compactMap { settlement in
            guard let from = byID[settlement.from], let to = byID[settlement.to] else { return nil }
            return Transfer(from: from, to: to, amount: settlement.amount)
        }
    }
}
