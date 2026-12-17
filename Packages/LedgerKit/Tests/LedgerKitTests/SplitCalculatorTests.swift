import LedgerKit
import XCTest

final class SplitCalculatorTests: XCTestCase {
    private let a = Fixture.ana.id
    private let b = Fixture.bruno.id
    private let c = Fixture.carla.id

    func testEqualSplitGivesExtraCentToEarlierParticipantsOnTie() throws {
        let parts = try SplitCalculator.allocate(Money(cents: 10_000), by: .equal([a, b, c]))
        XCTAssertEqual(parts, [a: Money(cents: 3_334), b: Money(cents: 3_333), c: Money(cents: 3_333)])

        let small = try SplitCalculator.allocate(Money(cents: 10), by: .equal([a, b, c]))
        XCTAssertEqual(small, [a: Money(cents: 4), b: Money(cents: 3), c: Money(cents: 3)])
    }

    func testLeftoverGoesToLargestRemainderNotToFirst() throws {
        // 100 × 1/3 = 33 resto 1; 100 × 2/3 = 66 resto 2 → o centavo vai para quem tem peso 2.
        let parts = try SplitCalculator.allocate(
            Money(cents: 100), by: .weighted([.init(participantID: a, value: 1), .init(participantID: b, value: 2)]))
        XCTAssertEqual(parts, [a: Money(cents: 33), b: Money(cents: 67)])

        let three = try SplitCalculator.allocate(
            Money(cents: 101),
            by: .weighted([
                .init(participantID: a, value: 1), .init(participantID: b, value: 1), .init(participantID: c, value: 3),
            ]))
        XCTAssertEqual(three, [a: Money(cents: 20), b: Money(cents: 20), c: Money(cents: 61)])
    }

    func testTwoLeftoverCentsSkipSmallestRemainder() throws {
        // Pesos 3, 3, 1 de 5 centavos: bases 2, 2, 0; restos 1, 1, 5 → sobra 1 centavo, vai para o peso 1.
        let parts = try SplitCalculator.allocate(
            Money(cents: 5),
            by: .weighted([
                .init(participantID: a, value: 3), .init(participantID: b, value: 3), .init(participantID: c, value: 1),
            ]))
        XCTAssertEqual(parts, [a: Money(cents: 2), b: Money(cents: 2), c: Money(cents: 1)])
    }

    func testPercentageInBasisPoints() throws {
        let parts = try SplitCalculator.allocate(
            Money(cents: 100),
            by: .percentage([
                .init(participantID: a, value: 3_333), .init(participantID: b, value: 3_333),
                .init(participantID: c, value: 3_334),
            ]))
        XCTAssertEqual(parts, [a: Money(cents: 33), b: Money(cents: 33), c: Money(cents: 34)])
    }

    func testPercentageMustTotalExactly100() {
        XCTAssertThrowsError(
            try SplitCalculator.allocate(
                Money(cents: 100),
                by: .percentage([.init(participantID: a, value: 5_000), .init(participantID: b, value: 4_999)]))
        ) { XCTAssertEqual($0 as? SplitError, .percentagesMustTotal100(actual: 9_999)) }

        XCTAssertNoThrow(
            try SplitCalculator.allocate(
                Money(cents: 100),
                by: .percentage([.init(participantID: a, value: 10_000)])))
    }

    func testRejectsInvalidInput() {
        func error(_ amount: Int64, _ weights: [(UUID, Int)]) -> SplitError? {
            do {
                _ = try SplitCalculator.allocate(
                    Money(cents: amount), weights: weights.map { (id: $0.0, weight: $0.1) })
                return nil
            } catch {
                return error
            }
        }
        XCTAssertEqual(error(0, [(a, 1)]), .nonPositiveAmount)
        XCTAssertEqual(error(-5, [(a, 1)]), .nonPositiveAmount)
        XCTAssertEqual(error(Money.maximum.cents + 1, [(a, 1)]), .amountAboveLimit)
        XCTAssertEqual(error(100, []), .noParticipants)
        XCTAssertEqual(error(100, [(a, 1), (a, 1)]), .duplicateParticipant)
        XCTAssertEqual(error(100, [(a, 1), (b, 0)]), .nonPositiveWeight)
        XCTAssertEqual(error(100, [(a, SplitCalculator.maximumWeightTotal), (b, 1)]), .weightTotalTooLarge)
        XCTAssertNil(error(Money.maximum.cents, [(a, SplitCalculator.maximumWeightTotal - 1), (b, 1)]))
    }

    func testPropertiesHoldForManyRandomInputs() throws {
        var generator = SeededGenerator(seed: 42)
        for _ in 0..<2_000 {
            let amount = Int64.random(in: 1...10_000_000, using: &generator)
            let count = Int.random(in: 1...8, using: &generator)
            let weights = (0..<count).map { (id: id(1_000 + $0), weight: Int.random(in: 1...50, using: &generator)) }
            let totalWeight = Int64(weights.reduce(0) { $0 + $1.weight })

            let parts = try SplitCalculator.allocate(Money(cents: amount), weights: weights)

            XCTAssertEqual(parts.map(\.amount).sum(), Money(cents: amount))
            XCTAssertEqual(parts.map(\.id), weights.map(\.id))
            for (part, weight) in zip(parts, weights) {
                let floor = amount * Int64(weight.weight) / totalWeight
                XCTAssertTrue((floor...floor + 1).contains(part.amount.cents))
            }
            XCTAssertEqual(
                try SplitCalculator.allocate(Money(cents: amount), weights: weights).map(\.amount), parts.map(\.amount))
        }
    }
}
