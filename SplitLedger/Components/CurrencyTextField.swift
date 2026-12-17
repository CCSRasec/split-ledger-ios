import LedgerKit
import SwiftUI
import UIKit

/// Campo de valor com máscara de centavos. Usa `UITextField` porque a máscara precisa
/// interceptar cada tecla e fixar o cursor no fim, o que o `TextField` do SwiftUI não expõe.
struct CurrencyTextField: UIViewRepresentable {
    @Binding var amount: Money
    let accessibilityLabel: String
    var formatter = MoneyFormatter(locale: .autoupdatingCurrent)

    func makeUIView(context: Context) -> UITextField {
        let field = UITextField()
        field.delegate = context.coordinator
        field.keyboardType = .numberPad
        field.textAlignment = .right
        field.font = .preferredFont(forTextStyle: .title3)
        field.adjustsFontForContentSizeCategory = true
        field.accessibilityLabel = accessibilityLabel
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.text = formatter.string(from: amount)
        return field
    }

    func updateUIView(_ field: UITextField, context: Context) {
        context.coordinator.parent = self
        let text = formatter.string(from: amount)
        if field.text != text { field.text = text }
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: CurrencyTextField
        private let mask = CentsInputMask()

        init(parent: CurrencyTextField) {
            self.parent = parent
        }

        func textField(
            _ textField: UITextField,
            shouldChangeCharactersIn range: NSRange,
            replacementString string: String
        ) -> Bool {
            let next = mask.apply(replacement: string, to: parent.amount)
            parent.amount = next
            textField.text = parent.formatter.string(from: next)
            moveCaretToEnd(textField)
            return false
        }

        func textFieldDidChangeSelection(_ textField: UITextField) {
            // A máscara só faz sentido editando pelo fim; cursor no meio confundiria a digitação.
            let end = textField.endOfDocument
            if textField.selectedTextRange?.start != end { moveCaretToEnd(textField) }
        }

        private func moveCaretToEnd(_ textField: UITextField) {
            let end = textField.endOfDocument
            textField.selectedTextRange = textField.textRange(from: end, to: end)
        }
    }
}
