import Foundation
import LedgerKit
import XCTest

struct StubError: Error {}

let fixedDate = Date(timeIntervalSince1970: 1_800_000_000)

func sequentialIDs() -> @Sendable () -> UUID {
    let counter = Counter()
    return { UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", counter.next()))! }
}

private final class Counter: @unchecked Sendable {
    private let lock = NSLock()
    private var value = 0
    func next() -> Int {
        lock.lock()
        defer { lock.unlock() }
        value += 1
        return value
    }
}

@MainActor
func waitUntil(timeout: Duration = .seconds(2), _ condition: () -> Bool) async throws {
    let clock = ContinuousClock()
    let deadline = clock.now + timeout
    while !condition() {
        guard clock.now < deadline else {
            XCTFail("condição não atendida a tempo")
            return
        }
        try await Task.sleep(for: .milliseconds(5))
    }
}
