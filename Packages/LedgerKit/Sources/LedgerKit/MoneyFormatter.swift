import Foundation

/// Formata centavos como moeda, convertendo via `Decimal` para não perder precisão.
public struct MoneyFormatter: Sendable {
    public let locale: Locale
    public let currencyCode: String

    public init(locale: Locale = Locale(identifier: "pt_BR"), currencyCode: String = "BRL") {
        self.locale = locale
        self.currencyCode = currencyCode
    }

    public func string(from money: Money) -> String {
        let value = Decimal(money.cents) / 100
        return value.formatted(.currency(code: currencyCode).locale(locale))
    }
}
