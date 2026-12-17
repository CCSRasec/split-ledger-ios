import Foundation

public enum LedgerRepositoryError: Error, Equatable, Sendable {
    case groupNotFound
    case storage(String)
}

/// Fonte de dados do app. As implementações devolvem valores de domínio (`Sendable`),
/// nunca objetos de persistência.
public protocol LedgerRepository: Sendable {
    func groups() async throws -> [LedgerGroup]
    func group(id: LedgerGroup.ID) async throws -> LedgerGroup?
    func save(_ group: LedgerGroup) async throws
    func deleteGroup(id: LedgerGroup.ID) async throws
    func expenses(inGroup groupID: LedgerGroup.ID) async throws -> [Expense]
    func save(_ expense: Expense) async throws
    func deleteExpense(id: Expense.ID) async throws
}

/// Implementação em memória para testes e previews.
public actor InMemoryLedgerRepository: LedgerRepository {
    private var storedGroups: [LedgerGroup.ID: LedgerGroup] = [:]
    private var storedExpenses: [Expense.ID: Expense] = [:]
    private var failure: (any Error)?

    public init(groups: [LedgerGroup] = [], expenses: [Expense] = []) {
        storedGroups = Dictionary(uniqueKeysWithValues: groups.map { ($0.id, $0) })
        storedExpenses = Dictionary(uniqueKeysWithValues: expenses.map { ($0.id, $0) })
    }

    /// Faz toda operação seguinte falhar, para exercitar estados de erro.
    public func failNextOperations(with error: (any Error)?) {
        failure = error
    }

    public func groups() throws -> [LedgerGroup] {
        try throwIfNeeded()
        return storedGroups.values.sorted { ($0.createdAt, $0.id.uuidString) > ($1.createdAt, $1.id.uuidString) }
    }

    public func group(id: LedgerGroup.ID) throws -> LedgerGroup? {
        try throwIfNeeded()
        return storedGroups[id]
    }

    public func save(_ group: LedgerGroup) throws {
        try throwIfNeeded()
        storedGroups[group.id] = group
    }

    public func deleteGroup(id: LedgerGroup.ID) throws {
        try throwIfNeeded()
        storedGroups[id] = nil
        storedExpenses = storedExpenses.filter { $0.value.groupID != id }
    }

    public func expenses(inGroup groupID: LedgerGroup.ID) throws -> [Expense] {
        try throwIfNeeded()
        return storedExpenses.values
            .filter { $0.groupID == groupID }
            .sorted { ($0.date, $0.id.uuidString) > ($1.date, $1.id.uuidString) }
    }

    public func save(_ expense: Expense) throws {
        try throwIfNeeded()
        guard storedGroups[expense.groupID] != nil else { throw LedgerRepositoryError.groupNotFound }
        storedExpenses[expense.id] = expense
    }

    public func deleteExpense(id: Expense.ID) throws {
        try throwIfNeeded()
        storedExpenses[id] = nil
    }

    private func throwIfNeeded() throws {
        if let failure { throw failure }
    }
}
