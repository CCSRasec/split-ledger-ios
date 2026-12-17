import Foundation

public enum GroupValidationError: Error, Hashable, Sendable {
    case emptyName
    case nameTooLong(limit: Int)
    case notEnoughParticipants(minimum: Int)
    case emptyParticipantName
    case participantNameTooLong(limit: Int)
    case duplicateParticipantName(String)
}

public enum ExpenseValidationError: Error, Hashable, Sendable {
    case emptyTitle
    case titleTooLong(limit: Int)
    case payerNotInGroup
    case participantNotInGroup
    case split(SplitError)
}

public enum LedgerValidator {
    public static let nameLimit = 60
    public static let minimumParticipants = 2

    /// Normaliza espaços e devolve o grupo pronto para salvar, ou todos os erros encontrados.
    public static func validate(_ group: LedgerGroup) -> Result<LedgerGroup, GroupValidationErrors> {
        var errors: [GroupValidationError] = []
        var normalized = group
        normalized.name = group.name.normalizedWhitespace
        normalized.participants = group.participants.map {
            Participant(id: $0.id, name: $0.name.normalizedWhitespace)
        }

        if normalized.name.isEmpty {
            errors.append(.emptyName)
        } else if normalized.name.count > nameLimit {
            errors.append(.nameTooLong(limit: nameLimit))
        }

        if normalized.participants.count < minimumParticipants {
            errors.append(.notEnoughParticipants(minimum: minimumParticipants))
        }

        var seen = Set<String>()
        for participant in normalized.participants {
            if participant.name.isEmpty {
                errors.append(.emptyParticipantName)
            } else if participant.name.count > nameLimit {
                errors.append(.participantNameTooLong(limit: nameLimit))
            } else if !seen.insert(participant.name.comparisonKey).inserted {
                errors.append(.duplicateParticipantName(participant.name))
            }
        }

        return errors.isEmpty ? .success(normalized) : .failure(GroupValidationErrors(errors: errors))
    }

    public static func validate(_ expense: Expense, in group: LedgerGroup) -> Result<Expense, ExpenseValidationError> {
        var normalized = expense
        normalized.title = expense.title.normalizedWhitespace

        guard !normalized.title.isEmpty else { return .failure(.emptyTitle) }
        guard normalized.title.count <= nameLimit else { return .failure(.titleTooLong(limit: nameLimit)) }

        let memberIDs = Set(group.participants.map(\.id))
        guard memberIDs.contains(expense.payerID) else { return .failure(.payerNotInGroup) }
        guard expense.split.participantIDs.allSatisfy(memberIDs.contains) else {
            return .failure(.participantNotInGroup)
        }

        do {
            _ = try SplitCalculator.allocate(expense.amount, by: expense.split)
        } catch {
            return .failure(.split(error))
        }
        return .success(normalized)
    }
}

public struct GroupValidationErrors: Error, Hashable, Sendable {
    public let errors: [GroupValidationError]
}

extension String {
    var normalizedWhitespace: String {
        split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    var comparisonKey: String {
        folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "pt_BR"))
    }
}
