import CoreData

/// Modelo Core Data montado em código: o mesmo modelo serve ao app e ao `swift test`,
/// sem depender do compilador de `.xcdatamodeld` do Xcode.
enum LedgerModel {
    enum Entity {
        static let group = "GroupEntity"
        static let participant = "ParticipantEntity"
        static let expense = "ExpenseEntity"
    }

    /// Um único modelo por processo; vários modelos com as mesmas entidades confundem o Core Data.
    /// Não é mutado depois de montado, por isso o `nonisolated(unsafe)`.
    nonisolated(unsafe) static let shared: NSManagedObjectModel = make()

    private static func make() -> NSManagedObjectModel {
        let group = NSEntityDescription()
        group.name = Entity.group
        group.managedObjectClassName = NSStringFromClass(NSManagedObject.self)

        let participant = NSEntityDescription()
        participant.name = Entity.participant
        participant.managedObjectClassName = NSStringFromClass(NSManagedObject.self)

        let expense = NSEntityDescription()
        expense.name = Entity.expense
        expense.managedObjectClassName = NSStringFromClass(NSManagedObject.self)

        let groupParticipants = relationship(
            "participants", to: participant, toMany: true, deleteRule: .cascadeDeleteRule)
        groupParticipants.isOrdered = true
        let participantGroup = relationship("group", to: group, toMany: false, deleteRule: .nullifyDeleteRule)
        groupParticipants.inverseRelationship = participantGroup
        participantGroup.inverseRelationship = groupParticipants

        let groupExpenses = relationship("expenses", to: expense, toMany: true, deleteRule: .cascadeDeleteRule)
        let expenseGroup = relationship("group", to: group, toMany: false, deleteRule: .nullifyDeleteRule)
        groupExpenses.inverseRelationship = expenseGroup
        expenseGroup.inverseRelationship = groupExpenses

        group.properties = [
            attribute("id", .UUIDAttributeType),
            attribute("name", .stringAttributeType),
            attribute("createdAt", .dateAttributeType),
            groupParticipants,
            groupExpenses,
        ]
        participant.properties = [
            attribute("id", .UUIDAttributeType),
            attribute("name", .stringAttributeType),
            participantGroup,
        ]
        expense.properties = [
            attribute("id", .UUIDAttributeType),
            attribute("title", .stringAttributeType),
            attribute("amountCents", .integer64AttributeType),
            attribute("payerID", .UUIDAttributeType),
            attribute("date", .dateAttributeType),
            attribute("splitData", .binaryDataAttributeType),
            expenseGroup,
        ]

        let model = NSManagedObjectModel()
        model.entities = [group, participant, expense]
        return model
    }

    private static func attribute(_ name: String, _ type: NSAttributeType) -> NSAttributeDescription {
        let attribute = NSAttributeDescription()
        attribute.name = name
        attribute.attributeType = type
        attribute.isOptional = false
        return attribute
    }

    private static func relationship(
        _ name: String,
        to destination: NSEntityDescription,
        toMany: Bool,
        deleteRule: NSDeleteRule
    ) -> NSRelationshipDescription {
        let relationship = NSRelationshipDescription()
        relationship.name = name
        relationship.destinationEntity = destination
        relationship.minCount = 0
        relationship.maxCount = toMany ? 0 : 1
        relationship.deleteRule = deleteRule
        relationship.isOptional = true
        return relationship
    }
}
