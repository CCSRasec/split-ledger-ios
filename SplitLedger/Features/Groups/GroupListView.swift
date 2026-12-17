import LedgerKit
import LedgerPresentation
import SwiftUI

struct GroupListView: View {
    let dependencies: AppDependencies
    @State private var viewModel: GroupListViewModel
    @State private var isCreatingGroup = false
    @State private var groupPendingDeletion: LedgerGroup?

    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
        _viewModel = State(initialValue: GroupListViewModel(repository: dependencies.repository))
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Groups")
                .navigationDestination(for: LedgerGroup.ID.self) { groupID in
                    GroupDetailView(groupID: groupID, dependencies: dependencies)
                }
                .searchable(text: $viewModel.query, prompt: "Search groups or people")
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Button("New group", systemImage: "plus") { isCreatingGroup = true }
                    }
                }
                .safeAreaInset(edge: .top) {
                    if dependencies.isUsingVolatileStorage {
                        Label(
                            "Storage unavailable: changes will be lost when you close the app.",
                            systemImage: "exclamationmark.triangle"
                        )
                        .font(.footnote)
                        .padding()
                        .frame(maxWidth: .infinity)
                        .background(.yellow.opacity(0.2))
                    }
                }
                .sheet(isPresented: $isCreatingGroup) {
                    GroupFormView(dependencies: dependencies) { _ in
                        Task { await viewModel.load() }
                    }
                }
                .confirmationDialog(
                    "Delete group?",
                    isPresented: Binding(
                        get: { groupPendingDeletion != nil }, set: { if !$0 { groupPendingDeletion = nil } }),
                    presenting: groupPendingDeletion
                ) { group in
                    Button("Delete \(group.name)", role: .destructive) {
                        Task { await viewModel.delete(group) }
                    }
                } message: { _ in
                    Text("The group and all its expenses will be removed from this device.")
                }
                .task { await viewModel.load() }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .idle, .loading:
            ProgressView()
        case .failed:
            ContentUnavailableView {
                Label("Couldn't load your groups", systemImage: "externaldrive.badge.exclamationmark")
            } actions: {
                Button("Try again") { Task { await viewModel.load() } }
            }
        case .loaded where viewModel.groups.isEmpty:
            ContentUnavailableView {
                Label("No groups yet", systemImage: "person.3")
            } description: {
                Text("Create a group for a trip or a shared house and start adding expenses.")
            } actions: {
                Button("New group") { isCreatingGroup = true }
                    .buttonStyle(.borderedProminent)
            }
        case .loaded where viewModel.visibleGroups.isEmpty:
            ContentUnavailableView.search(text: viewModel.query)
        case .loaded:
            List(viewModel.visibleGroups) { group in
                NavigationLink(value: group.id) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(group.name).font(.headline)
                        Text(group.participants.map(\.name).formatted(.list(type: .and)))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
                .swipeActions {
                    Button("Delete", systemImage: "trash", role: .destructive) { groupPendingDeletion = group }
                }
            }
            .refreshable { await viewModel.load() }
        }
    }
}

#Preview {
    GroupListView(dependencies: .preview())
}
