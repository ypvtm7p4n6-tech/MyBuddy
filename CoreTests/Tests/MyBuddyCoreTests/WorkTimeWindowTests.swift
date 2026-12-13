import XCTest
import Foundation
@testable import MyBuddyCore

/// Avond- en nachttoeslag (`PayRuleKind.timeWindow`): de minuten van een dienst krijgen de factor van het venster dat ze raken, over
/// middernacht heen, samen met de dagtoeslagen (hoogste of optellen), met de pauze evenredig verdeeld, en de opslag blijft mild.
/// 10 november 2026 is een dinsdag, 15 november een zondag.
final class WorkTimeWindowTests: XCTestCase {
    private let cal = YearMonth.calendar

    private func day(_ d: Int) -> CalendarDay { CalendarDay(year: 2026, month: 11, day: d) }
    private func shift(_ d: Int, _ fromHour: Int, _ hours: Int) -> WorkShift {
        let start = engDate(cal, 2026, 11, d, fromHour)
        return engShift(start, start.addingTimeInterval(Double(hours) * 3_600))
    }

    private func rules(_ pay: [PayRule], breaks: [BreakRule] = [], combine: PayCombine = .highest) -> WorkRules {
        var r = WorkRules()
        r.payRules = pay
        r.breakRules = breaks
        r.combine = combine
        return r
    }

    private let evening = PayRule(kind: .timeWindow(start: 20 * 60, end: 6 * 60), factor: 1.25)

    func testAnEveningShiftIsSplitAtTheStartOfTheWindow() throws {
        let ledger = WorkLedger(shifts: [shift(10, 16, 6)], rules: rules([evening]), calendar: cal)
        let tuesday = try XCTUnwrap(ledger.days[day(10).dayNumber])
        XCTAssertEqual(tuesday.byFactor, [100: 240, 125: 120], "16–20 gewoon, 20–22 avondtoeslag")
        XCTAssertEqual(tuesday.paidMinutes, 360)
        XCTAssertEqual(tuesday.weighted100, 240 * 100 + 120 * 125)
    }

    func testANightShiftOverMidnightIsAllInTheWindow() throws {
        let ledger = WorkLedger(shifts: [shift(10, 22, 8)], rules: rules([evening]), calendar: cal)
        XCTAssertEqual(ledger.days[day(10).dayNumber]?.byFactor, [125: 120], "22–24 op dinsdag")
        XCTAssertEqual(ledger.days[day(11).dayNumber]?.byFactor, [125: 360], "0–6 op woensdag")
        XCTAssertEqual(ledger.days[day(11).dayNumber]?.shifts, 0, "de dienst begint op dinsdag")
    }

    func testAShiftThatRunsOutOfTheWindowInTheMorning() throws {
        let ledger = WorkLedger(shifts: [shift(11, 4, 6)], rules: rules([evening]), calendar: cal)
        XCTAssertEqual(ledger.days[day(11).dayNumber]?.byFactor, [125: 120, 100: 240], "4–6 nacht, 6–10 gewoon")
    }

    func testTheHighestOfSundayAndTheWindowCounts() throws {
        let sunday = PayRule(kind: .weekday(1), factor: 1.5)
        let ledger = WorkLedger(shifts: [shift(15, 18, 4)], rules: rules([sunday, evening]), calendar: cal)
        XCTAssertEqual(ledger.days[day(15).dayNumber]?.byFactor, [150: 240], "zondag 1,5 wint van avond 1,25")
    }

    func testAddingSundayAndTheWindow() throws {
        let sunday = PayRule(kind: .weekday(1), factor: 1.5)
        let ledger = WorkLedger(shifts: [shift(15, 18, 4)], rules: rules([sunday, evening], combine: .add), calendar: cal)
        XCTAssertEqual(ledger.days[day(15).dayNumber]?.byFactor, [150: 120, 175: 120], "18–20 zondag, 20–22 zondag plus avond")
    }

    func testTheBreakIsSharedOverTheParts() throws {
        let breakRule = BreakRule(fromHours: 5.5, minutes: 30)
        let ledger = WorkLedger(shifts: [shift(10, 16, 6)], rules: rules([evening], breaks: [breakRule]), calendar: cal)
        let tuesday = try XCTUnwrap(ledger.days[day(10).dayNumber])
        XCTAssertEqual(tuesday.breakMinutes, 30)
        XCTAssertEqual(tuesday.byFactor, [100: 220, 125: 110], "30 minuten pauze naar verhouding 240:120")
        XCTAssertEqual(tuesday.paidMinutes, 330)
    }

    func testADisabledWindowDoesNothing() throws {
        var off = evening
        off.isEnabled = false
        let ledger = WorkLedger(shifts: [shift(10, 16, 6)], rules: rules([off]), calendar: cal)
        XCTAssertEqual(ledger.days[day(10).dayNumber]?.byFactor, [100: 360])
    }

    func testWithoutWindowsTheSegmentsAreTheDayFactor() {
        let standard = WorkRules()
        for d in 1...30 {
            let segments = standard.factorSegments(on: day(d), startMinute: 480, minutes: 300)
            XCTAssertEqual(segments.count, 1)
            XCTAssertEqual(segments.first?.factor, standard.factorHundredths(on: day(d)))
            XCTAssertEqual(segments.first?.minutes, 300)
        }
    }

    func testTheWindowContainsItsStartButNotItsEnd() {
        let kind = PayRuleKind.timeWindow(start: 1320, end: 360)
        XCTAssertTrue(kind.windowContains(minute: 1320))
        XCTAssertTrue(kind.windowContains(minute: 0))
        XCTAssertTrue(kind.windowContains(minute: 359))
        XCTAssertFalse(kind.windowContains(minute: 360))
        XCTAssertFalse(kind.windowContains(minute: 720))
        XCTAssertFalse(PayRuleKind.timeWindow(start: 600, end: 600).windowContains(minute: 600))
    }

    func testStorageRoundTripsAndBadWindowsAreSkipped() throws {
        let rule = PayRule(kind: .timeWindow(start: 1320, end: 360), factor: 1.5)
        let data = try JSONEncoder().encode(rule)
        XCTAssertTrue(String(decoding: data, as: UTF8.self).contains("window:1320-360"))
        XCTAssertEqual(try JSONDecoder().decode(PayRule.self, from: data), rule)

        let json = """
        {"payRules":[{"id":"\(UUID().uuidString)","kind":"window:1320-1320","factor":1.5,"isEnabled":true},
                     {"id":"\(UUID().uuidString)","kind":"window:1320-360","factor":1.25,"isEnabled":true},
                     {"id":"\(UUID().uuidString)","kind":"weekday:1","factor":1.5,"isEnabled":true}]}
        """
        let decoded = try JSONDecoder().decode(WorkRules.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.payRules.map(\.kind), [.timeWindow(start: 1320, end: 360), .weekday(1)],
                       "een venster zonder lengte wordt overgeslagen, de rest blijft")
    }

    func testTheTitleNamesTheWindow() {
        XCTAssertEqual(WorkText.ruleTitle(PayRule(kind: .timeWindow(start: 1320, end: 360), factor: 1.5)), "Avond en nacht 22:00–06:00")
        XCTAssertEqual(WorkText.clock(0), "00:00")
        XCTAssertEqual(WorkText.clock(1439), "23:59")
        XCTAssertEqual(WorkText.clock(1500), "01:00")
    }
}
