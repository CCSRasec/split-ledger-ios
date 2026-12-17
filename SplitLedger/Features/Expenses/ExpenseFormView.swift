import LedgerKit
import LedgerPresentation
import SwiftUI

struct ExpenseFormView: View {
    let onSaved: () -> Void
    @State private var viewModel: ExpenseFormViewModel
    @Environment(\.dismiss) private var dismiss
    private let formatter = MoneyFormatter(locale: .autoupdatingCurrent)

    init(group: LedgerGroup, dependencies: AppDependencies, onSaved: @escaping () -> Void) {
        self.onSaved = onSaved
        _viewModel = State(
            initialValue: ExpenseFormViewModel(group: group, repository: dependencies.repository, now: dependencies.now)
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Expense") {
                    TextField("Description (e.g. Groceries)", text: $viewModel.title)
                    LabeledContent("Amount") {
                        CurrencyTextField(amount: $viewModel.amount, accessibilityLabel: String(localized: "Amount"))
                    }
                    Picker("Paid by", selection: $viewModel.payerID) {
                        ForEach(viewModel.group.participants) { participant in
                            Text(participant.name).tag(participant.id)
                        }
                    }
                    DatePicker("Date", selection: $viewModel.date, displayedComponents: .date)
                }

                Section {
                    Picker("Split", selection: $viewModel.mode) {
                        Text("Equally").tag(ExpenseFormViewModel.SplitMode.equal)
                        Text("By weight").tag(ExpenseFormViewModel.SplitMode.weighted)
                        Text("By %").tag(ExpenseFormViewModel.SplitMode.percentage)
                    }
                    .pickerStyle(.segmented)

                    ForEach(viewModel.group.participants) { participant in
                        participantRow(participant)
                    }
                } header: {
                    Text("Split")
                } footer: {
                    splitFooter
                }

                if let error = viewModel.error {
                    Section { Text(error.message).foregroundStyle(.red) }
                }
                if viewModel.saveFailed {
                    Section { Text("Couldn't save. Try again.").foregroundStyle(.red) }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("New expense")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        Task {
                            if await viewModel.save() {
                                onSaved()
                                dismiss()
                            }
                        }
                    }
                    .disabled(viewModel.isSaving)
                }
            }
        }
    }

    @ViewBuilder
    private func participantRow(_ participant: Participant) -> some View {
        let included = Binding(
            get: { viewModel.isIncluded(participant) },
            set: { viewModel.setIncluded($0, for: participant) })

        VStack(alignment: .leading, spacing: 6) {
            Toggle(isOn: included) {
                VStack(alignment: .leading) {
                    Text(participant.name)
                    if let share = viewModel.preview[participant.id] {
                        Text(formatter.string(from: share))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                }
            }

            if viewModel.isIncluded(participant) {
                switch viewModel.mode {
                case .equal:
                    EmptyView()
                case .weighted:
                    Stepper(
                        "Weight: \(viewModel.weight(of: participant))",
                        value: Binding(
                            get: { viewModel.weight(of: participant) },
                            set: { viewModel.setWeight($0, for: participant) }),
                        in: ExpenseFormViewModel.weightRange)
                case .percentage:
                    Stepper(
                        "Share: \(viewModel.percentage(of: participant))%",
                        value: Binding(
                            get: { viewModel.percentage(of: participant) },
                            set: { viewModel.setPercentage($0, for: participant) }),
                        in: 0...100)
                }
            }
        }
    }

    @ViewBuilder
    private var splitFooter: some View {
        switch viewModel.mode {
        case .equal:
            Text("Leftover cents go to the first people in the list, so the total always matches.")
        case .weighted:
            Text("Use weights for couples or kids, e.g. 2 for a couple and 1 for a single person.")
        case .percentage:
            Text("Total: \(viewModel.percentageTotal)% of 100%")
                .foregroundStyle(viewModel.percentageTotal == 100 ? Color.secondary : Color.red)
        }
    }
}
