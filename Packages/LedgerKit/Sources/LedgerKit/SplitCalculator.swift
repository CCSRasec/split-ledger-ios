public enum SplitError: Error, Hashable, Sendable {
    case nonPositiveAmount
    case amountAboveLimit
    case noParticipants
    case duplicateParticipant
    case nonPositiveWeight
    case weightTotalTooLarge
    case percentagesMustTotal100(actual: Int)
}

/// Divide um valor em centavos pelo método do maior resto (Hamilton).
///
/// 1. Cada parte recebe `floor(valor × peso / somaDosPesos)`.
/// 2. Os centavos que sobram (sempre menos que o número de partes) vão, um a um,
///    para as partes com maior resto `valor × peso mod somaDosPesos`.
/// 3. Empate de resto: vence quem aparece antes na lista.
///
/// A soma das partes é sempre igual ao valor, e o resultado só depende da entrada.
public enum SplitCalculator {
    /// Limite da soma dos pesos. Com `Money.maximum` (~1e11) o produto fica abaixo de 1e17.
    public static let maximumWeightTotal = 1_000_000

    public static func allocate(_ amount: Money, by rule: SplitRule) throws(SplitError) -> [Participant.ID: Money] {
        if case .percentage(let shares) = rule {
            let total = shares.reduce(0) { $0 + $1.value }
            guard total == SplitRule.fullPercentage else { throw .percentagesMustTotal100(actual: total) }
        }
        let parts = try allocate(amount, weights: rule.weights.map { ($0.participantID, $0.value) })
        return Dictionary(uniqueKeysWithValues: parts.map { ($0.id, $0.amount) })
    }

    public static func allocate(
        _ amount: Money,
        weights: [(id: Participant.ID, weight: Int)]
    ) throws(SplitError) -> [(id: Participant.ID, amount: Money)] {
        guard amount.isPositive else { throw .nonPositiveAmount }
        guard amount <= .maximum else { throw .amountAboveLimit }
        guard !weights.isEmpty else { throw .noParticipants }
        guard Set(weights.map(\.id)).count == weights.count else { throw .duplicateParticipant }
        guard weights.allSatisfy({ $0.weight > 0 }) else { throw .nonPositiveWeight }

        let totalWeight = weights.reduce(0) { $0 + $1.weight }
        guard totalWeight <= maximumWeightTotal else { throw .weightTotalTooLarge }

        let total = Int64(totalWeight)
        var shares = weights.map { entry -> (base: Int64, remainder: Int64) in
            let product = amount.cents * Int64(entry.weight)
            return (product / total, product % total)
        }

        var leftover = amount.cents - shares.reduce(0) { $0 + $1.base }
        let order = shares.indices.sorted { lhs, rhs in
            shares[lhs].remainder != shares[rhs].remainder
                ? shares[lhs].remainder > shares[rhs].remainder
                : lhs < rhs
        }
        for index in order where leftover > 0 {
            shares[index].base += 1
            leftover -= 1
        }

        return zip(weights, shares).map { ($0.id, Money(cents: $1.base)) }
    }
}
