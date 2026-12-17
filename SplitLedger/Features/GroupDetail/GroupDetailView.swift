import LedgerKit
import LedgerPresentation
import SwiftUI

struct GroupDetailView: View {
    let dependencies: AppDependencies
    @State private var viewModel: GroupDetailViewModel
    @State private var isAddingExpense = false
    private let formatter = MoneyFormatter(locale: .autoupdatingCurrent)

    init(groupID: LedgerGroup.ID, dependencies: AppDependencies) {
        self.dependencies = dependencies
        _viewModel = State(initialValue: GroupDetailViewModel(groupID: groupID, repository: dependencies.repository))
    }

    var body: some View {
        content
            .navigationTitle(viewModel.group?.name ?? "")
            .toolbar {
                if let summary = viewModel.summary {
                    ToolbarItem(placement: .primaryAction) {
                        ShareLink(
                            item: GroupSummaryText.render(summary, formatter: formatter),
                            subject: Text(summary.group.name)
                        ) {
                            Label("Share summary", systemImage: "square.and.arrow.up")
                        }
                    }
                    ToolbarItem(placement: .primaryAction) {
                        Button("Add expense", systemImage: "plus") { isAddingExpense = true }
                    }
                }
            }
            .sheet(isPresented: $isAddingExpense) {
                if let group = viewModel.group {
                    ExpenseFormView(group: group, dependencies: dependencies) {
                        Task { await viewModel.load() }
                    }
                }
            }
            .task { await viewModel.load() }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .loading:
            ProgressView()
        case .notFound:
            ContentUnavailableView("Group not found", systemImage: "questionmark.folder")
        case .failed:
            ContentUnavailableView {
                Label("Couldn't load the group", systemImage: "externaldrive.badge.exclamationmark")
            } actions: {
                Button("Try again") { Task { await viewModel.load() } }
            }
        case .loaded:
            if let summary = viewModel.summary {
                list(summary)
            }
        }
    }

    private func list(_ summary: GroupSummary) -> some View {
        List {
            Section {
                LabeledContent("Total spent", value: formatter.string(from: summary.totalSpent))
                    .font(.headline)
            }

            Section("Balances") {
                ForEach(summary.lines, id: \.participant.id) { line in
                    BalanceRow(line: line, formatter: formatter)
                }
            }

            Section("Settle up") {
                if summary.isSettled {
                    Label("Everyone is settled.", systemImage: "checkmark.seal")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(summary.transfers, id: \.self) { transfer in
                        let amount = formatter.string(from: transfer.amount)
                        Label {
                            Text("\(transfer.from.name) pays \(amount) to \(transfer.to.name)")
                        } icon: {
                            Image(systemName: "arrow.right.circle")
                        }
                    }
                }
            }

            Section("Expenses") {
                if viewModel.expenses.isEmpty {
                    Button("Add the first expense") { isAddingExpense = true }
                }
                ForEach(viewModel.expenses) { expense in
                    ExpenseRow(expense: expense, payer: viewModel.payerName(of: expense), formatter: formatter)
                        .swipeActions {
                            Button("Delete", systemImage: "trash", role: .destructive) {
                                Task { await viewModel.delete(expense) }
                            }
                        }
                }
            }
        }
        .refreshable { await viewModel.load() }
    }
}

private struct BalanceRow: View {
    let line: GroupSummary.Line
    let formatter: MoneyFormatter

    var body: some View {
        let net = line.balance.net
        HStack {
            Image(systemName: net.isPositive ? "arrow.down.left" : net.isNegative ? "arrow.up.right" : "equal")
                .foregroundStyle(net.isPositive ? .green : net.isNegative ? .red : .secondary)
                .accessibilityHidden(true)
            Text(line.participant.name)
            Spacer()
            Text(GroupSummaryText.balanceDescription(net, formatter: formatter))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct ExpenseRow: View {
    let expense: Expense
    let payer: String
    let formatter: MoneyFormatter

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline) {
                details
                Spacer()
                amount
            }
            VStack(alignment: .leading, spacing: 4) {
                details
                amount
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(expense.title)
            Text("Paid by \(payer) · \(expense.date.formatted(date: .abbreviated, time: .omitted))")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var amount: some View {
        Text(formatter.string(from: expense.amount)).monospacedDigit()
    }
}

#Preview {
    NavigationStack {
        GroupListView(dependencies: .preview())
    }
}
