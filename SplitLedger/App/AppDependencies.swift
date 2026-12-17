import Foundation
import LedgerKit
import LedgerPersistence

/// Composition root: único lugar que conhece as implementações concretas.
struct AppDependencies {
    let repository: any LedgerRepository
    /// Verdadeiro quando o banco não abriu e o app caiu para memória (nada será salvo).
    let isUsingVolatileStorage: Bool
    let now: @Sendable () -> Date

    static func live() -> AppDependencies {
        do {
            let directory = try FileManager.default.url(
                for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            let repository = try CoreDataLedgerRepository(
                store: .sqlite(directory.appendingPathComponent("SplitLedger.sqlite")))
            return AppDependencies(repository: repository, isUsingVolatileStorage: false, now: Date.init)
        } catch {
            return AppDependencies(
                repository: InMemoryLedgerRepository(), isUsingVolatileStorage: true, now: Date.init)
        }
    }

    static func preview() -> AppDependencies {
        let ana = Participant(name: "Ana")
        let bruno = Participant(name: "Bruno")
        let carla = Participant(name: "Carla")
        let group = LedgerGroup(name: "Viagem", participants: [ana, bruno, carla], createdAt: .now)
        let expense = Expense(
            groupID: group.id, title: "Hospedagem", amount: Money(cents: 90_000), payerID: ana.id,
            split: .equal([ana.id, bruno.id, carla.id]), date: .now)
        return AppDependencies(
            repository: InMemoryLedgerRepository(groups: [group], expenses: [expense]),
            isUsingVolatileStorage: false, now: Date.init)
    }
}
