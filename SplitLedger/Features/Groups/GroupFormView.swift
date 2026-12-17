import LedgerKit
import LedgerPresentation
import SwiftUI

struct GroupFormView: View {
    let onSaved: (LedgerGroup) -> Void
    @State private var viewModel: GroupFormViewModel
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isParticipantFieldFocused: Bool

    init(dependencies: AppDependencies, onSaved: @escaping (LedgerGroup) -> Void) {
        self.onSaved = onSaved
        _viewModel = State(
            initialValue: GroupFormViewModel(repository: dependencies.repository, now: dependencies.now))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Group") {
                    TextField("Name (e.g. Beach trip)", text: $viewModel.name)
                        .textInputAutocapitalization(.sentences)
                }

                Section {
                    ForEach(viewModel.participants) { participant in
                        Text(participant.name)
                    }
                    .onDelete { viewModel.removeParticipants(atOffsets: $0) }

                    HStack {
                        TextField("Person's name", text: $viewModel.newParticipantName)
                            .textInputAutocapitalization(.words)
                            .focused($isParticipantFieldFocused)
                            .submitLabel(.next)
                            .onSubmit(addParticipant)
                        Button("Add person", systemImage: "plus.circle.fill", action: addParticipant)
                            .labelStyle(.iconOnly)
                            .disabled(!viewModel.canAddParticipant)
                    }
                } header: {
                    Text("People")
                } footer: {
                    Text("At least two people. Swipe to remove.")
                }

                if !viewModel.errors.isEmpty || viewModel.saveFailed {
                    Section {
                        ForEach(viewModel.errors, id: \.self) { error in
                            Text(error.message)
                        }
                        if viewModel.saveFailed {
                            Text("Couldn't save. Try again.")
                        }
                    }
                    .foregroundStyle(.red)
                }
            }
            .navigationTitle("New group")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        Task {
                            if let group = await viewModel.save() {
                                onSaved(group)
                                dismiss()
                            }
                        }
                    }
                    .disabled(!viewModel.canSave)
                }
            }
        }
    }

    private func addParticipant() {
        viewModel.addParticipant()
        isParticipantFieldFocused = true
    }
}
