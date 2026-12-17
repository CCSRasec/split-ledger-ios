import CoreData
import Foundation
import LedgerKit

/// Repositório Core Data. O `actor` é a única porta de escrita: cada operação roda
/// inteira dentro de um `perform` do contexto privado e devolve só valores de domínio,
/// então nenhum `NSManagedObject` atravessa a fronteira de isolamento.
public actor CoreDataLedgerRepository: LedgerRepository {
    public enum Store: Sendable {
        case inMemory
        case sqlite(URL)
    }

    private let container: NSPersistentContainer
    private let context: NSManagedObjectContext

    public init(store: Store) throws {
        let container = NSPersistentContainer(name: "SplitLedger", managedObjectModel: LedgerModel.shared)
        let description = NSPersistentStoreDescription()
        switch store {
        case .inMemory:
            description.type = NSInMemoryStoreType
        case .sqlite(let url):
            description.type = NSSQLiteStoreType
            description.url = url
            #if os(iOS)
                description.setOption(
                    FileProtectionType.completeUntilFirstUserAuthentication as NSObject,
                    forKey: NSPersistentStoreFileProtectionKey
                )
            #endif
        }
        description.shouldAddStoreAsynchronously = false
        description.shouldMigrateStoreAutomatically = true
        description.shouldInferMappingModelAutomatically = true
        container.persistentStoreDescriptions = [description]

        let loadResult = LoadResult()
        container.loadPersistentStores { _, error in loadResult.error = error }
        if let error = loadResult.error {
            throw LedgerRepositoryError.storage(error.localizedDescription)
        }

        let context = container.newBackgroundContext()
        context.mergePolicy = NSMergePolicy.mergeByPropertyObjectTrump
        context.undoManager = nil
        self.container = container
        self.context = context
    }

    public func groups() async throws -> [LedgerGroup] {
        try await read { context in
            let request = NSFetchRequest<NSManagedObject>(entityName: LedgerModel.Entity.group)
            request.sortDescriptors = [NSSortDescriptor(key: "createdAt", ascending: false)]
            return try context.fetch(request).map(Mapping.group)
        }
    }

    public func group(id: LedgerGroup.ID) async throws -> LedgerGroup? {
        try await read { context in
            try Self.fetch(LedgerModel.Entity.group, id: id, in: context).map(Mapping.group)
        }
    }

    public func save(_ group: LedgerGroup) async throws {
        try await write { context in
            let object =
                try Self.fetch(LedgerModel.Entity.group, id: group.id, in: context)
                ?? NSEntityDescription.insertNewObject(forEntityName: LedgerModel.Entity.group, into: context)
            object.setValue(group.id, forKey: "id")
            object.setValue(group.name, forKey: "name")
            object.setValue(group.createdAt, forKey: "createdAt")

            let existing = (object.value(forKey: "participants") as? NSOrderedSet)?.array as? [NSManagedObject] ?? []
            var byID = Dictionary(
                uniqueKeysWithValues: existing.compactMap { item in
                    (item.value(forKey: "id") as? UUID).map { ($0, item) }
                })
            let ordered = group.participants.map { participant -> NSManagedObject in
                let item =
                    byID.removeValue(forKey: participant.id)
                    ?? NSEntityDescription.insertNewObject(forEntityName: LedgerModel.Entity.participant, into: context)
                item.setValue(participant.id, forKey: "id")
                item.setValue(participant.name, forKey: "name")
                return item
            }
            byID.values.forEach(context.delete)
            object.setValue(NSOrderedSet(array: ordered), forKey: "participants")
        }
    }

    public func deleteGroup(id: LedgerGroup.ID) async throws {
        try await write { context in
            if let object = try Self.fetch(LedgerModel.Entity.group, id: id, in: context) {
                context.delete(object)
            }
        }
    }

    public func expenses(inGroup groupID: LedgerGroup.ID) async throws -> [Expense] {
        try await read { context in
            let request = NSFetchRequest<NSManagedObject>(entityName: LedgerModel.Entity.expense)
            request.predicate = NSPredicate(format: "group.id == %@", groupID as CVarArg)
            request.sortDescriptors = [NSSortDescriptor(key: "date", ascending: false)]
            return try context.fetch(request).map { try Mapping.expense($0, groupID: groupID) }
        }
    }

    public func save(_ expense: Expense) async throws {
        try await write { context in
            guard let group = try Self.fetch(LedgerModel.Entity.group, id: expense.groupID, in: context) else {
                throw LedgerRepositoryError.groupNotFound
            }
            let object =
                try Self.fetch(LedgerModel.Entity.expense, id: expense.id, in: context)
                ?? NSEntityDescription.insertNewObject(forEntityName: LedgerModel.Entity.expense, into: context)
            object.setValue(expense.id, forKey: "id")
            object.setValue(expense.title, forKey: "title")
            object.setValue(expense.amount.cents, forKey: "amountCents")
            object.setValue(expense.payerID, forKey: "payerID")
            object.setValue(expense.date, forKey: "date")
            object.setValue(try Mapping.encode(expense.split), forKey: "splitData")
            object.setValue(group, forKey: "group")
        }
    }

    public func deleteExpense(id: Expense.ID) async throws {
        try await write { context in
            if let object = try Self.fetch(LedgerModel.Entity.expense, id: id, in: context) {
                context.delete(object)
            }
        }
    }

    private func read<T: Sendable>(_ body: @escaping @Sendable (NSManagedObjectContext) throws -> T) async throws -> T {
        let context = self.context
        do {
            return try await context.perform { try body(context) }
        } catch let error as LedgerRepositoryError {
            throw error
        } catch {
            throw LedgerRepositoryError.storage(error.localizedDescription)
        }
    }

    private func write(_ body: @escaping @Sendable (NSManagedObjectContext) throws -> Void) async throws {
        try await read { context in
            do {
                try body(context)
                if context.hasChanges { try context.save() }
            } catch {
                context.rollback()
                throw error
            }
        }
    }

    private static func fetch(_ entity: String, id: UUID, in context: NSManagedObjectContext) throws -> NSManagedObject?
    {
        let request = NSFetchRequest<NSManagedObject>(entityName: entity)
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        request.fetchLimit = 1
        return try context.fetch(request).first
    }
}

private final class LoadResult: @unchecked Sendable {
    // Escrito só no callback de loadPersistentStores, que é síncrono com shouldAddStoreAsynchronously = false.
    var error: (any Error)?
}

enum Mapping {
    static func group(_ object: NSManagedObject) throws -> LedgerGroup {
        guard
            let id = object.value(forKey: "id") as? UUID,
            let name = object.value(forKey: "name") as? String,
            let createdAt = object.value(forKey: "createdAt") as? Date
        else { throw LedgerRepositoryError.storage("Grupo corrompido") }

        let items = (object.value(forKey: "participants") as? NSOrderedSet)?.array as? [NSManagedObject] ?? []
        let participants = try items.map { item -> Participant in
            guard let id = item.value(forKey: "id") as? UUID, let name = item.value(forKey: "name") as? String else {
                throw LedgerRepositoryError.storage("Participante corrompido")
            }
            return Participant(id: id, name: name)
        }
        return LedgerGroup(id: id, name: name, participants: participants, createdAt: createdAt)
    }

    static func expense(_ object: NSManagedObject, groupID: LedgerGroup.ID) throws -> Expense {
        guard
            let id = object.value(forKey: "id") as? UUID,
            let title = object.value(forKey: "title") as? String,
            let cents = object.value(forKey: "amountCents") as? Int64,
            let payerID = object.value(forKey: "payerID") as? UUID,
            let date = object.value(forKey: "date") as? Date,
            let splitData = object.value(forKey: "splitData") as? Data
        else { throw LedgerRepositoryError.storage("Despesa corrompida") }

        return Expense(
            id: id,
            groupID: groupID,
            title: title,
            amount: Money(cents: cents),
            payerID: payerID,
            split: try JSONDecoder().decode(SplitRule.self, from: splitData),
            date: date
        )
    }

    static func encode(_ split: SplitRule) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try encoder.encode(split)
    }
}
