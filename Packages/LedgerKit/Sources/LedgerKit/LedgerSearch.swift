public enum LedgerSearch {
    /// Busca por nome do grupo ou de participante, sem diferenciar caixa nem acento.
    public static func filter(_ groups: [LedgerGroup], query: String) -> [LedgerGroup] {
        let key = query.normalizedWhitespace.comparisonKey
        guard !key.isEmpty else { return groups }
        return groups.filter { group in
            group.name.comparisonKey.contains(key)
                || group.participants.contains { $0.name.comparisonKey.contains(key) }
        }
    }
}
