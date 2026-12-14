import XCTest
@testable import MyBuddyCore

/// De periode van de uren kan een aantal dagen vóór de uitbetaling eindigen (`WorkSettings.periodOffsetDays`).
final class WorkPeriodOffsetTests: XCTestCase {
    private let payout = CalendarDay(year: 2026, month: 11, day: 25)

    private func monthly() -> SalarySettings {
        SalarySettings(mode: .hourly, fixedMonthly: 0, hourlyRate: 20, hoursPerWeek: 36, payDay: 25)
    }

    private func days(_ range: ClosedRange<Int>) -> (CalendarDay, CalendarDay) {
        (CalendarDay(dayNumber: range.lowerBound), CalendarDay(dayNumber: range.upperBound))
    }

    func testWithoutOffsetNothingChanges() {
        let salary = monthly()
        XCTAssertEqual(WorkPeriods.period(forPayoutOn: payout, salary: salary, basis: .current),
                       WorkPeriods.period(forPayoutOn: payout, salary: salary, basis: .current, offsetDays: 0))
        let (first, last) = days(WorkPeriods.period(forPayoutOn: payout, salary: salary, basis: .current))
        XCTAssertEqual(first, CalendarDay(year: 2026, month: 11, day: 1))
        XCTAssertEqual(last, CalendarDay(year: 2026, month: 11, day: 30))
    }

    func testAMonthlyPeriodShiftsBack() {
        let (first, last) = days(WorkPeriods.period(forPayoutOn: payout, salary: monthly(), basis: .current, offsetDays: 5))
        XCTAssertEqual(first, CalendarDay(year: 2026, month: 10, day: 27))
        XCTAssertEqual(last, CalendarDay(year: 2026, month: 11, day: 25))
    }

    func testTheLastPeriodShiftsBackToo() {
        let (first, last) = days(WorkPeriods.period(forPayoutOn: payout, salary: monthly(), basis: .previous, offsetDays: 3))
        XCTAssertEqual(first, CalendarDay(year: 2026, month: 9, day: 28))
        XCTAssertEqual(last, CalendarDay(year: 2026, month: 10, day: 28))
    }

    func testACyclePeriodKeepsItsLength() throws {
        var salary = monthly()
        salary.setSchedule(.weeks, interval: 2)
        let cycle = try XCTUnwrap(salary.cycleDays)
        let plain = WorkPeriods.period(forPayoutOn: payout, salary: salary, basis: .current)
        let shifted = WorkPeriods.period(forPayoutOn: payout, salary: salary, basis: .current, offsetDays: 4)
        XCTAssertEqual(shifted.count, cycle)
        XCTAssertEqual(shifted.upperBound, plain.upperBound - 4)
        XCTAssertEqual(shifted.lowerBound, plain.lowerBound - 4)
    }

    func testTheOffsetIsClampedAndStoredOnlyWhenSet() throws {
        var work = WorkSettings()
        work.periodOffsetDays = 99
        XCTAssertEqual(work.periodOffsetDays, 27)
        work.periodOffsetDays = -3
        XCTAssertEqual(work.periodOffsetDays, 0)
        XCTAssertEqual(String(decoding: try JSONEncoder().encode(WorkSettings()), as: UTF8.self), "{}", "standaard schrijft niets")
        work.periodOffsetDays = 4
        let data = try JSONEncoder().encode(work)
        XCTAssertEqual(try JSONDecoder().decode(WorkSettings.self, from: data).periodOffsetDays, 4)
        XCTAssertEqual(try JSONDecoder().decode(WorkSettings.self, from: Data(#"{"periodOffsetDays":400}"#.utf8)).periodOffsetDays, 27)
    }

    func testTheReportUsesTheShiftedPeriod() throws {
        var d = FinanceData(startMonth: YearMonth(year: 2026, month: 9))
        d.salary = monthly()
        d.work.hoursSource = .calendar
        d.work.periodOffsetDays = 5
        let report = try XCTUnwrap(d.workReport(forPayoutOn: payout, asOf: Date(timeIntervalSince1970: 0)))
        XCTAssertEqual(CalendarDay(dayNumber: report.period.upperBound), CalendarDay(year: 2026, month: 11, day: 25))
    }
}
