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

    func testScheduledText() {
        XCTAssertEqual(ReminderText.scheduledText(0), "Geen meldingen ingepland")
        XCTAssertEqual(ReminderText.scheduledText(1), "1 melding ingepland")
        XCTAssertEqual(ReminderText.scheduledText(12), "12 meldingen ingepland")
    }

    func testEveryKindHasATitleAndDetail() {
        for kind in ReminderKind.allCases {
            XCTAssertFalse(ReminderText.kindTitle(kind).isEmpty)
            XCTAssertFalse(ReminderText.kindDetail(kind).isEmpty)
        }
    }
}
