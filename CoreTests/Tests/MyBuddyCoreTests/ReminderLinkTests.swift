import XCTest
@testable import MyBuddyCore

/// Een tik op een melding opent de pagina waar ze over gaat (`ReminderLink`), en elke melding heeft zo'n link.
final class ReminderLinkTests: XCTestCase {
    func testKnownLinksOpenTheirPage() {
        let id = UUID()
        XCTAssertEqual(ReminderLink.destination("distribute"), .distribute)
        XCTAssertEqual(ReminderLink.destination("cashflow"), .cashflow)
        XCTAssertEqual(ReminderLink.destination("timeline"), .timeline)
        XCTAssertEqual(ReminderLink.destination("salary"), .salary)
        XCTAssertEqual(ReminderLink.destination("pot:\(id.uuidString)"), .pot(id))
        XCTAssertEqual(ReminderLink.destination("goal:\(id.uuidString)"), .goal(id))
    }

    func testUnknownOrBrokenLinksOpenOnlyTheApp() {
        XCTAssertNil(ReminderLink.destination(""))
        XCTAssertNil(ReminderLink.destination("instellingen"))
        XCTAssertNil(ReminderLink.destination("pot:geen-id"))
        XCTAssertNil(ReminderLink.destination("goal:"))
    }

    func testEveryReminderHasALinkThatOpensAPage() {
        var d = makeBaseData()
        _ = addBufferPot(&d)
        d.materialize(upTo: oct2026)
        d.addBankSnapshot(balance: 100, date: day(oct2026, 1))
        d.upsertLine(MoneyLine(name: "Auto", amount: 6_000, isRecurring: false, day: 3), kind: .expense,
                     in: YearMonth(year: 2026, month: 11))
        var settings = ReminderSettings()
        settings.isEnabled = true
        let list = d.reminders(now: day(oct2026, 15), days: 400, settings: settings)
        XCTAssertEqual(Set(list.map(\.kind)), Set(ReminderKind.allCases), "elke soort komt voor")
        for reminder in list {
            XCTAssertNotNil(ReminderLink.destination(reminder.link), "\(reminder.id) → \(reminder.link)")
        }
        XCTAssertTrue(list.filter { $0.kind == .payday || $0.kind == .transfers }.allSatisfy { $0.link == "distribute" })
        XCTAssertTrue(list.filter { $0.kind == .lowBalance }.allSatisfy { $0.link == "cashflow" })
        XCTAssertTrue(list.filter { $0.kind == .goal }.allSatisfy { $0.link.hasPrefix("pot:") })
    }
}
