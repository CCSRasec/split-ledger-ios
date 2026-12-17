import Foundation
import LedgerKit
import XCTest

final class MoneyTests: XCTestCase {
    func testArithmeticStaysInCents() {
        let tenCents = Money(cents: 10)
        let total = Array(repeating: tenCents, count: 1_000).sum()
        XCTAssertEqual(total, Money(cents: 10_000))
        XCTAssertEqual(Money(cents: 500) - Money(cents: 750), Money(cents: -250))
        XCTAssertEqual((-Money(cents: 30)).magnitude, Money(cents: 30))
    }

    func testSignHelpers() {
        XCTAssertTrue(Money(cents: 1).isPositive)
        XCTAssertFalse(Money.zero.isPositive)
        XCTAssertFalse(Money.zero.isNegative)
        XCTAssertTrue(Money(cents: -1).isNegative)
    }

    func testFormatsBrazilianReal() {
        let formatter = MoneyFormatter()
        XCTAssertEqual(normalized(formatter.string(from: Money(cents: 123_456))), "R$ 1.234,56")
        XCTAssertEqual(normalized(formatter.string(from: Money(cents: 5))), "R$ 0,05")
        XCTAssertEqual(normalized(formatter.string(from: .maximum)), "R$ 999.999.999,99")
    }

    private func normalized(_ text: String) -> String {
        text.replacingOccurrences(of: "\u{00A0}", with: " ")
    }
}

final class CentsInputMaskTests: XCTestCase {
    private let mask = CentsInputMask()

    func testDigitsEnterFromTheRight() {
        var value = Money.zero
        for digit in ["1", "2", "3", "4"] {
            value = mask.apply(replacement: digit, to: value)
        }
        XCTAssertEqual(value, Money(cents: 1_234))
    }

    func testDeletionDropsLastDigit() {
        XCTAssertEqual(mask.apply(replacement: "", to: Money(cents: 1_234)), Money(cents: 123))
        XCTAssertEqual(mask.apply(replacement: "", to: Money(cents: 5)), .zero)
    }

    func testPasteIgnoresNonDigits() {
        XCTAssertEqual(mask.apply(replacement: "R$ 12,50", to: .zero), Money(cents: 1_250))
        XCTAssertEqual(mask.apply(replacement: "١٢", to: .zero), .zero, "dígitos não ASCII são ignorados")
    }

    func testRejectsInputAboveMaximum() {
        let capped = CentsInputMask(maximum: Money(cents: 999))
        XCTAssertEqual(capped.apply(replacement: "9", to: Money(cents: 99)), Money(cents: 999))
        XCTAssertEqual(capped.apply(replacement: "1", to: Money(cents: 999)), Money(cents: 999))
        XCTAssertEqual(mask.apply(replacement: "1", to: .maximum), .maximum)
    }
}
