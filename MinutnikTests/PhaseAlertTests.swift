import XCTest
@testable import Minutnik

final class PhaseAlertTests: XCTestCase {
    private let now = Date(timeIntervalSinceReferenceDate: 1_000)

    func testDelayIsTimeLeftUntilAlert() {
        let alert = PhaseAlert(at: now.addingTimeInterval(90.5), title: "Rozluźnij")
        XCTAssertEqual(alert.delay(after: now), 90.5)
        XCTAssertEqual(alert.delay(after: now.addingTimeInterval(30)), 60.5)
    }

    func testAlertDueNowOrInThePastHasNoDelay() {
        let alert = PhaseAlert(at: now, title: "Koniec sesji")
        XCTAssertNil(alert.delay(after: now))
        XCTAssertNil(alert.delay(after: now.addingTimeInterval(1)))
    }
}
