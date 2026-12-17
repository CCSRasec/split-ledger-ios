import Foundation
import LedgerKit

extension GroupValidationError {
    var message: String {
        switch self {
        case .emptyName:
            String(localized: "Give the group a name.")
        case .nameTooLong(let limit):
            String(localized: "The group name can have up to \(limit) characters.")
        case .notEnoughParticipants(let minimum):
            String(localized: "Add at least \(minimum) people.")
        case .emptyParticipantName:
            String(localized: "Every person needs a name.")
        case .participantNameTooLong(let limit):
            String(localized: "Names can have up to \(limit) characters.")
        case .duplicateParticipantName(let name):
            String(localized: "\(name) is already in the group.")
        }
    }
}

extension ExpenseValidationError {
    var message: String {
        switch self {
        case .emptyTitle:
            String(localized: "Describe the expense.")
        case .titleTooLong(let limit):
            String(localized: "The description can have up to \(limit) characters.")
        case .payerNotInGroup, .participantNotInGroup:
            String(localized: "Only people in the group can take part.")
        case .split(let error):
            error.message
        }
    }
}

extension SplitError {
    var message: String {
        switch self {
        case .nonPositiveAmount:
            String(localized: "Enter an amount greater than zero.")
        case .amountAboveLimit:
            String(localized: "The amount is above the limit.")
        case .noParticipants:
            String(localized: "Choose who takes part in the expense.")
        case .duplicateParticipant, .nonPositiveWeight, .weightTotalTooLarge:
            String(localized: "Check the split weights.")
        case .percentagesMustTotal100(let actual):
            String(localized: "Percentages must add up to 100% (now \(actual / 100)%).")
        }
    }
}
