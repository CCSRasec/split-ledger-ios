import Foundation
import LedgerKit

/// Texto simples do resumo, para mandar no grupo de mensagens via ShareLink.
enum GroupSummaryText {
    static func render(
        _ summary: GroupSummary, formatter: MoneyFormatter = MoneyFormatter(locale: .autoupdatingCurrent)
    )
        -> String
    {
        var lines = [
            summary.group.name,
            String(localized: "Total spent: \(formatter.string(from: summary.totalSpent))"),
            "",
            String(localized: "Balances"),
        ]
        for line in summary.lines {
            lines.append("• \(line.participant.name): \(balanceDescription(line.balance.net, formatter: formatter))")
        }
        lines.append("")
        lines.append(String(localized: "Settle up"))
        if summary.isSettled {
            lines.append(String(localized: "Everyone is settled."))
        } else {
            for transfer in summary.transfers {
                let amount = formatter.string(from: transfer.amount)
                lines.append("• " + String(localized: "\(transfer.from.name) pays \(amount) to \(transfer.to.name)"))
            }
        }
        return lines.joined(separator: "\n")
    }

    static func balanceDescription(_ net: Money, formatter: MoneyFormatter) -> String {
        let amount = formatter.string(from: net.magnitude)
        if net.isPositive { return String(localized: "gets back \(amount)") }
        if net.isNegative { return String(localized: "owes \(amount)") }
        return String(localized: "settled")
    }
}
