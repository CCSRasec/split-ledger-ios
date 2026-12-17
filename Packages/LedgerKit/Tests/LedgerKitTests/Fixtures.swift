import Foundation
import LedgerKit

func id(_ n: Int) -> UUID {
    UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", n))!
}

enum Fixture {
    static let ana = Participant(id: id(1), name: "Ana")
    static let bruno = Participant(id: id(2), name: "Bruno")
    static let carla = Participant(id: id(3), name: "Carla")
    static let davi = Participant(id: id(4), name: "Davi")

    static let date = Date(timeIntervalSince1970: 1_800_000_000)

    static func group(_ participants: [Participant] = [ana, bruno, carla], id groupID: UUID = id(100)) -> LedgerGroup {
        LedgerGroup(id: groupID, name: "Viagem", participants: participants, createdAt: date)
    }

    static func expense(
        _ cents: Int64,
        paidBy payer: Participant,
        split: SplitRule,
        group: LedgerGroup = group(),
        id expenseID: UUID = UUID()
    ) -> Expense {
        Expense(
            id: expenseID, groupID: group.id, title: "Despesa", amount: Money(cents: cents), payerID: payer.id,
            split: split, date: date)
    }
}

/// Gerador determinístico para os testes de propriedade (SplitMix64).
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
