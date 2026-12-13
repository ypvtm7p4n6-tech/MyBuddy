import XCTest
@testable import MyBuddyCore

final class ReminderTextTests: XCTestCase {
    func testSummaryAndTime() {
        var s = ReminderSettings()
        XCTAssertEqual(ReminderText.summary(s), "Uit")
        s.isEnabled = true
        s.hour = 9
        s.minute = 5
        XCTAssertEqual(ReminderText.summary(s), "Aan, om 9:05")
        XCTAssertEqual(ReminderText.time(hour: 17, minute: 30), "17:30")
    }

    func testEveryKindHasATitleAndDetail() {
        for kind in ReminderKind.allCases {
            XCTAssertFalse(ReminderText.kindTitle(kind).isEmpty)
            XCTAssertFalse(ReminderText.kindDetail(kind).isEmpty)
        }
    }
}
