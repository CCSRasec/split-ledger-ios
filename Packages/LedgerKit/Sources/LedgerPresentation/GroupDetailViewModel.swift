import Foundation
import LedgerKit
import Observation

@MainActor
@Observable
public final class GroupDetailViewModel {
    public enum State: Equatable, Sendable {
        case loading
        case loaded
        case notFound
        case failed
    }

    public let groupID: LedgerGroup.ID
    public private(set) var state: State = .loading
    public private(set) var summary: GroupSummary?
    public private(set) var expenses: [Expense] = []

    @ObservationIgnored private let repository: any LedgerRepository

    public init(groupID: LedgerGroup.ID, repository: any LedgerRepository) {
        self.groupID = groupID
        self.repository = repository
    }

    public var group: LedgerGroup? { summary?.group }

    public func load() async {
        do {
            guard let group = try await repository.group(id: groupID) else {
                state = .notFound
                return
            }
            let expenses = try await repository.expenses(inGroup: groupID)
            summary = try GroupSummary(group: group, expenses: expenses)
            self.expenses = expenses
            state = .loaded
        } catch {
            state = .failed
        }
    }

    public func delete(_ expense: Expense) async {
        do {
            try await repository.deleteExpense(id: expense.id)
            await load()
        } catch {
            state = .failed
        }
    }

    public func payerName(of expense: Expense) -> String {
        group?.participant(id: expense.payerID)?.name ?? ""
    }
}
