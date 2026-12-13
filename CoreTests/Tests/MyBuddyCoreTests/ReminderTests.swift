import XCTest
import Foundation
@testable import MyBuddyCore

/// Meldingen (App/Core/Reminders.swift): uit is niets, salaris op de salarisdag, overschrijvingen per dag, saldo onder nul een dag
/// vooraf, doelen, het tijdstip, vaste en unieke id's, niets in het verleden en een bovengrens. "Nu" is 15 oktober 2026 om 12:00.
final class ReminderTests: XCTestCase {
    private var now: Date { day(oct2026, 15) }
    private let nov2026 = YearMonth(year: 2026, month: 11)

    private func data(bank: Double = 10_000) -> FinanceData {
        var d = makeBaseData()
        _ = addBufferPot(&d)
        d.materialize(upTo: oct2026)
        d.addBankSnapshot(balance: bank, date: day(oct2026, 1))
        return d
    }

    private var on: ReminderSettings {
        var s = ReminderSettings()
        s.isEnabled = true
        return s
    }

    func testOffMeansNothing() {
        XCTAssertTrue(data().reminders(now: now, settings: ReminderSettings()).isEmpty)
    }

    func testPaydayComesOnTheSalaryDayAtTheChosenTime() throws {
        var settings = on
        settings.hour = 8
        settings.minute = 30
        let list = data().reminders(now: now, days: 45, settings: settings)
        let paydays = list.filter { $0.kind == .payday }
        XCTAssertFalse(paydays.isEmpty)
        let cal = YearMonth.calendar
        for reminder in paydays {
            let c = cal.dateComponents([.hour, .minute], from: reminder.fireDate)
            XCTAssertEqual(c.hour, 8)
            XCTAssertEqual(c.minute, 30)
            XCTAssertTrue(reminder.body.contains("3.000"), reminder.body)
        }
    }

    func testTransfersAreOnePerDayWithTheTotal() {
        let list = data().reminders(now: now, days: 45, settings: on)
        let transfers = list.filter { $0.kind == .transfers }
        XCTAssertFalse(transfers.isEmpty, "de buffer krijgt elke maand 200")
        let days = transfers.map { YearMonth.calendar.startOfDay(for: $0.fireDate) }
        XCTAssertEqual(Set(days).count, days.count, "één melding per dag")
        XCTAssertTrue(transfers.contains { $0.body.contains("200") })
    }

    func testALowBalanceIsAnnouncedTheDayBefore() throws {
        var d = data(bank: 100)
        d.upsertLine(MoneyLine(name: "Auto", amount: 6_000, isRecurring: false, day: 3), kind: .expense, in: nov2026)
        let low = d.timeline(from: CalendarDay(date: now), through: CalendarDay(date: now).adding(days: 45), today: now)
            .first { $0.kind == .lowBalance }
        let item = try XCTUnwrap(low)
        let reminder = try XCTUnwrap(d.reminders(now: now, days: 45, settings: on).first { $0.kind == .lowBalance })
        let expected = max(CalendarDay(date: now), item.day.adding(days: -1))
        XCTAssertEqual(CalendarDay(date: reminder.fireDate), expected)
    }

    func testEachKindCanBeSwitchedOff() {
        var settings = on
        settings.payday = false
        settings.transfers = false
        settings.lowBalance = false
        settings.goals = false
        XCTAssertTrue(data().reminders(now: now, days: 365, settings: settings).isEmpty)
    }

    func testIdsAreStableUniqueAndPrefixed() {
        let d = data()
        let first = d.reminders(now: now, days: 60, settings: on)
        let again = d.reminders(now: now, days: 60, settings: on)
        XCTAssertEqual(first, again, "opnieuw inplannen geeft dezelfde meldingen")
        XCTAssertEqual(Set(first.map(\.id)).count, first.count)
        XCTAssertTrue(first.allSatisfy { $0.id.hasPrefix(ReminderRules.idPrefix) })
    }

    func testNothingInThePastAndSortedAndCapped() {
        let list = data().reminders(now: now, days: 400, settings: on)
        XCTAssertTrue(list.allSatisfy { $0.fireDate > now })
        XCTAssertEqual(list.map(\.fireDate), list.map(\.fireDate).sorted())
        XCTAssertLessThanOrEqual(list.count, ReminderRules.maxCount)
    }

    func testAGoalInTheWindowGetsAReminder() throws {
        let d = data()
        let month = try XCTUnwrap(d.potGoalMonth(d.pots[0].id, current: oct2026))
        let days = month.firstDay.timeIntervalSince(now) / 86_400 + 5
        let goals = d.reminders(now: now, days: Int(days), settings: on).filter { $0.kind == .goal }
        XCTAssertEqual(goals.count, 1)
        XCTAssertTrue(goals[0].body.contains("Buffer"), goals[0].body)
    }

    func testSettingsReadMildlyAndClampTheTime() throws {
        let json = #"{"isEnabled":true,"hour":31,"minute":-5,"payday":false}"#
        let s = try JSONDecoder().decode(ReminderSettings.self, from: Data(json.utf8))
        XCTAssertTrue(s.isEnabled)
        XCTAssertFalse(s.payday)
        XCTAssertTrue(s.transfers, "ontbrekend is aan")
        XCTAssertEqual(s.hour, 23)
        XCTAssertEqual(s.minute, 0)
        XCTAssertEqual(try JSONDecoder().decode(ReminderSettings.self, from: Data("{}".utf8)), ReminderSettings())
    }
}
