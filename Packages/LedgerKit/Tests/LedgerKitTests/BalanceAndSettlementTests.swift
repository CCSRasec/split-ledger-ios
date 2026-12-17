import LedgerKit
import XCTest

final class BalanceCalculatorTests: XCTestCase {
    func testPaidMinusOwedPerParticipantInGroupOrder() throws {
        let group = Fixture.group()
        let ids = group.participants.map(\.id)
        let expenses = [
            Fixture.expense(9_000, paidBy: Fixture.ana, split: .equal(ids)),
            Fixture.expense(
                3_000, paidBy: Fixture.bruno,
                split: .weighted([
                    .init(participantID: Fixture.bruno.id, value: 1), .init(participantID: Fixture.carla.id, value: 2),
                ])),
        ]

        let balances = try BalanceCalculator.balances(for: group, expenses: expenses)

        XCTAssertEqual(balances.map(\.participantID), ids)
        XCTAssertEqual(balances.map(\.paid), [Money(cents: 9_000), Money(cents: 3_000), .zero])
        XCTAssertEqual(balances.map(\.owed), [Money(cents: 3_000), Money(cents: 4_000), Money(cents: 5_000)])
        XCTAssertEqual(balances.map(\.net), [Money(cents: 6_000), Money(cents: -1_000), Money(cents: -5_000)])
        XCTAssertEqual(balances.map(\.net).sum(), .zero)
    }

    func testIgnoresExpensesFromOtherGroups() throws {
        let group = Fixture.group()
        let other = Fixture.group(id: id(999))
        let expense = Fixture.expense(1_000, paidBy: Fixture.ana, split: .equal([Fixture.ana.id]), group: other)

        let balances = try BalanceCalculator.balances(for: group, expenses: [expense])

        XCTAssertTrue(balances.allSatisfy { $0.paid == .zero && $0.owed == .zero })
    }

    func testNetSumsToZeroWithOddCents() throws {
        let group = Fixture.group()
        let ids = group.participants.map(\.id)
        let expenses = (1...50).map {
            Fixture.expense(Int64($0 * 7 + 1), paidBy: group.participants[$0 % 3], split: .equal(ids))
        }
        XCTAssertEqual(try BalanceCalculator.balances(for: group, expenses: expenses).map(\.net).sum(), .zero)
    }
}

final class SettlementPlannerTests: XCTestCase {
    private func balance(_ participant: Participant, _ net: Int64) -> Balance {
        net >= 0
            ? Balance(participantID: participant.id, paid: Money(cents: net), owed: .zero)
            : Balance(participantID: participant.id, paid: .zero, owed: Money(cents: -net))
    }

    func testEveryoneOwesTheSinglePayer() {
        let settlements = SettlementPlanner.settle([
            balance(Fixture.ana, 6_000), balance(Fixture.bruno, -3_000), balance(Fixture.carla, -3_000),
        ])
        XCTAssertEqual(
            settlements,
            [
                Settlement(from: Fixture.bruno.id, to: Fixture.ana.id, amount: Money(cents: 3_000)),
                Settlement(from: Fixture.carla.id, to: Fixture.ana.id, amount: Money(cents: 3_000)),
            ])
    }

    func testLargestDebtorPaysLargestCreditorFirst() {
        let settlements = SettlementPlanner.settle([
            balance(Fixture.ana, 5_000), balance(Fixture.bruno, 1_000),
            balance(Fixture.carla, -4_000), balance(Fixture.davi, -2_000),
        ])
        XCTAssertEqual(
            settlements,
            [
                Settlement(from: Fixture.carla.id, to: Fixture.ana.id, amount: Money(cents: 4_000)),
                Settlement(from: Fixture.davi.id, to: Fixture.ana.id, amount: Money(cents: 1_000)),
                Settlement(from: Fixture.davi.id, to: Fixture.bruno.id, amount: Money(cents: 1_000)),
            ])
    }

    func testSettledGroupHasNoTransfers() {
        XCTAssertEqual(SettlementPlanner.settle([balance(Fixture.ana, 0), balance(Fixture.bruno, 0)]), [])
        XCTAssertEqual(SettlementPlanner.settle([]), [])
    }

    func testTransfersZeroEveryBalanceWithAtMostNMinusOneMoves() throws {
        var generator = SeededGenerator(seed: 7)
        for _ in 0..<500 {
            let people = (0..<Int.random(in: 2...8, using: &generator)).map {
                Participant(id: id(500 + $0), name: "P\($0)")
            }
            let group = Fixture.group(people)
            let expenses = (0..<Int.random(in: 1...6, using: &generator)).map { _ in
                Fixture.expense(
                    Int64.random(in: 1...500_000, using: &generator),
                    paidBy: people.randomElement(using: &generator)!,
                    split: .equal(people.map(\.id)), group: group)
            }
            let balances = try BalanceCalculator.balances(for: group, expenses: expenses)

            let settlements = SettlementPlanner.settle(balances)

            var net = Dictionary(uniqueKeysWithValues: balances.map { ($0.participantID, $0.net) })
            for settlement in settlements {
                XCTAssertTrue(settlement.amount.isPositive)
                net[settlement.from, default: .zero] += settlement.amount
                net[settlement.to, default: .zero] -= settlement.amount
            }
            XCTAssertTrue(net.values.allSatisfy { $0 == .zero })
            XCTAssertLessThanOrEqual(settlements.count, people.count - 1)
        }
    }
}

final class GroupSummaryTests: XCTestCase {
    func testBuildsLinesAndNamedTransfers() throws {
        let group = Fixture.group()
        let expenses = [Fixture.expense(9_000, paidBy: Fixture.ana, split: .equal(group.participants.map(\.id)))]

        let summary = try GroupSummary(group: group, expenses: expenses)

        XCTAssertEqual(summary.totalSpent, Money(cents: 9_000))
        XCTAssertEqual(summary.lines.map(\.participant), group.participants)
        XCTAssertEqual(summary.transfers.map(\.from.name), ["Bruno", "Carla"])
        XCTAssertEqual(summary.transfers.map(\.to.name), ["Ana", "Ana"])
        XCTAssertFalse(summary.isSettled)
        XCTAssertTrue(try GroupSummary(group: group, expenses: []).isSettled)
    }
}
