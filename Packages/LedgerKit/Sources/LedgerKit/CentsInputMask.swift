/// Máscara de digitação de valor: cada dígito entra pela direita como centavo
/// (1 → 0,01 → 0,12 → 1,23) e apagar remove o último dígito.
public struct CentsInputMask: Sendable {
    public let maximum: Money

    public init(maximum: Money = .maximum) {
        self.maximum = maximum
    }

    /// Aplica uma edição do teclado. `replacement` vazio significa apagar.
    /// Caracteres que não são dígitos (colados, por exemplo) são ignorados.
    public func apply(replacement: String, to current: Money) -> Money {
        if replacement.isEmpty {
            return Money(cents: current.cents / 10)
        }
        var cents = current.cents
        for character in replacement {
            guard let digit = character.wholeNumberValue, character.isASCII else { continue }
            let (shifted, overflow) = cents.multipliedReportingOverflow(by: 10)
            guard !overflow else { return current }
            let next = shifted + Int64(digit)
            guard next <= maximum.cents else { return current }
            cents = next
        }
        return Money(cents: cents)
    }
}
