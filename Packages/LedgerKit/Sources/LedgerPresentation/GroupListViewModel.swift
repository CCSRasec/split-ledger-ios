import Combine
import Foundation
import LedgerKit
import Observation

@MainActor
@Observable
public final class GroupListViewModel {
    public private(set) var state: LoadState = .idle
    public private(set) var groups: [LedgerGroup] = []
    public private(set) var visibleGroups: [LedgerGroup] = []

    public var query = "" {
        didSet { querySubject.send(query) }
    }

    @ObservationIgnored private let repository: any LedgerRepository
    @ObservationIgnored private let querySubject = PassthroughSubject<String, Never>()
    @ObservationIgnored private var appliedQuery = ""
    @ObservationIgnored private var searchSubscription: AnyCancellable?

    /// A busca usa Combine para debounce: a lista só refiltra quando a digitação pausa.
    public init(
        repository: any LedgerRepository,
        searchDebounce: DispatchQueue.SchedulerTimeType.Stride = .milliseconds(250)
    ) {
        self.repository = repository
        searchSubscription =
            querySubject
            .debounce(for: searchDebounce, scheduler: DispatchQueue.main)
            .removeDuplicates()
            .sink { [weak self] query in
                MainActor.assumeIsolated { self?.applyQuery(query) }
            }
    }

    public func load() async {
        if groups.isEmpty { state = .loading }
        do {
            groups = try await repository.groups()
            visibleGroups = LedgerSearch.filter(groups, query: appliedQuery)
            state = .loaded
        } catch {
            state = .failed
        }
    }

    public func delete(_ group: LedgerGroup) async {
        do {
            try await repository.deleteGroup(id: group.id)
            await load()
        } catch {
            state = .failed
        }
    }

    private func applyQuery(_ query: String) {
        appliedQuery = query
        visibleGroups = LedgerSearch.filter(groups, query: query)
    }
}
