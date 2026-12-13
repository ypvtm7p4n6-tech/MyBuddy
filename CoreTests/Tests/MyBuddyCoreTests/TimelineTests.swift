import XCTest
import Foundation
@testable import MyBuddyCore

/// De tijdlijn (App/Core/Timeline.swift): de soorten, de volgorde, de drempel, verleden en toekomst, doelen per maand, saldo onder nul,
/// loonwijziging en startdatum. "Nu" is 15 oktober 2026; de basisdata zijn die van TestSupport (vast salaris 3000, huur 1000, toeslag 100).
final class TimelineTests: XCTestCase {
    private let nov2026 = YearMonth(year: 2026, month: 11)
    private let dec2026 = YearMonth(year: 2026, month: 12)
    private var today: Date { day(oct2026, 15) }

    private func data(bank: Double = 10_000) -> (FinanceData, Pot) {
        var d = makeBaseData()
        let pot = addBufferPot(&d)
        d.materialize(upTo: oct2026)
        d.addBankSnapshot(balance: bank, date: day(oct2026, 1))
        return (d, pot)
    }

    private func range(_ d: FinanceData, through last: YearMonth = YearMonth(year: 2026, month: 12),
                       options: TimelineOptions = TimelineOptions()) -> [TimelineItem] {
        d.timeline(from: CalendarDay(year: 2026, month: 10, day: 1),
                   through: CalendarDay(year: last.year, month: last.month, day: last.dayCount), today: today, options: options)
    }

    func testSalaryRentAndIncomeAppearEveryMonthWithTheirSign() {
        let (d, _) = data()
        let items = range(d)
        let salaries = items.filter { $0.kind == .salary }
        XCTAssertEqual(salaries.count, 3, "oktober, november en december")
        XCTAssertTrue(salaries.allSatisfy { $0.amountCents == 300_000 && $0.target == .salary })
        let rent = items.filter { $0.kind == .expense && $0.title == "Huur" }
        XCTAssertEqual(rent.count, 3)
        XCTAssertTrue(rent.allSatisfy { $0.amountCents == -100_000 })
        XCTAssertEqual(items.filter { $0.kind == .income && $0.title == "Toeslag" }.count, 3, "100 haalt de drempel van 100")
    }

    func testItemsAreSortedByDayAndIdsAreUnique() {
        let (d, _) = data()
        let items = range(d)
        XCTAssertEqual(items.map(\.day), items.map(\.day).sorted())
        XCTAssertEqual(Set(items.map(\.id)).count, items.count)
    }

    func testTheThresholdHidesSmallLines() {
        let (d, _) = data()
        let items = range(d, options: TimelineOptions(amountThreshold: 150))
        XCTAssertTrue(items.contains { $0.title == "Huur" })
        XCTAssertFalse(items.contains { $0.title == "Toeslag" }, "100 is onder de drempel van 150")
        XCTAssertTrue(items.contains { $0.kind == .salary }, "salaris staat er altijd")
    }

    func testPastAndFutureFollowToday() {
        let (d, _) = data()
        let todayDay = CalendarDay(date: today)
        for item in range(d) {
            XCTAssertEqual(item.isPast, item.day < todayDay, item.id)
        }
    }

    func testAPotGoalIsInTheMonthTheEngineGives() throws {
        let (d, pot) = data()
        let month = try XCTUnwrap(d.potGoalMonth(pot.id, current: oct2026))
        XCTAssertGreaterThan(month, oct2026)
        let items = d.timeline(from: CalendarDay(year: 2026, month: 10, day: 1),
                               through: CalendarDay(year: month.year, month: month.month, day: month.dayCount), today: today)
        let goal = try XCTUnwrap(items.first { $0.kind == .potGoal })
        XCTAssertEqual(goal.day, CalendarDay(year: month.year, month: month.month, day: 1))
        XCTAssertTrue(goal.isMonthOnly)
        XCTAssertEqual(goal.target, .pot(pot.id))
        XCTAssertEqual(goal.title, "Buffer haalt het doel")
    }

    func testAPotGoalOutsideTheRangeIsNotShown() {
        let (d, _) = data()
        XCTAssertFalse(range(d, through: oct2026).contains { $0.kind == .potGoal })
    }

    func testANegativeBalanceIsFlaggedOnceAtTheStartOfTheStreak() {
        var (d, _) = data(bank: 100)
        d.upsertLine(MoneyLine(name: "Auto", amount: 6_000, isRecurring: false, day: 3), kind: .expense, in: nov2026)
        let items = range(d)
        let warnings = items.filter { $0.kind == .lowBalance }
        XCTAssertFalse(warnings.isEmpty, "na de auto komt het saldo onder nul")
        XCTAssertTrue(warnings.allSatisfy { !$0.isPast && $0.target == .cashflow })
        // Elke waarschuwing begint een reeks: de dag ervoor was het saldo niet negatief.
        for warning in warnings {
            let before = warning.day.adding(days: -1)
            let series = d.bankDailySeries(from: before.date(), to: before.date(), asOf: today)
            if let point = series.first, before >= CalendarDay(date: today) {
                XCTAssertGreaterThanOrEqual(CentsMath.int(point.balance), 0, "\(warning.day.key) is het begin van een reeks")
            }
        }
    }

    func testAHealthyBalanceGivesNoWarnings() {
        let (d, _) = data(bank: 50_000)
        XCTAssertFalse(range(d).contains { $0.kind == .lowBalance })
    }

    func testAWageChangeAndTheStartDateHaveTheirOwnItems() throws {
        var (d, _) = data()
        d.setSalaryChange(SalaryChange(from: dec2026, fixedMonthly: 3_200))
        d.setStart(CalendarDay(year: 2026, month: 10, day: 5))
        let items = range(d)
        let wage = try XCTUnwrap(items.first { $0.kind == .wageChange })
        XCTAssertEqual(wage.day, CalendarDay(year: 2026, month: 12, day: 1))
        XCTAssertEqual(wage.target, .wage(dec2026))
        XCTAssertTrue(wage.detail?.contains("3.200") ?? false, wage.detail ?? "")
        let start = try XCTUnwrap(items.first { $0.kind == .startDate })
        XCTAssertEqual(start.day, CalendarDay(year: 2026, month: 10, day: 5))
        XCTAssertTrue(start.isPast)
    }

    func testMonthsGroupTheItemsInOrder() {
        let (d, _) = data()
        let months = d.timelineMonths(from: CalendarDay(year: 2026, month: 10, day: 1),
                                      through: CalendarDay(year: 2026, month: 12, day: 31), today: today)
        XCTAssertEqual(months.map(\.month), [oct2026, nov2026, dec2026])
        XCTAssertTrue(months.allSatisfy { m in !m.items.isEmpty && m.items.allSatisfy { $0.day.month == m.month.month } })
        XCTAssertEqual(months.flatMap(\.items), range(d))
    }

    func testAnEmptyOrReversedRangeGivesNothing() {
        let (d, _) = data()
        XCTAssertTrue(d.timeline(from: CalendarDay(year: 2026, month: 12, day: 1),
                                 through: CalendarDay(year: 2026, month: 10, day: 1), today: today).isEmpty)
    }

    func testRelativeTexts() {
        let today = CalendarDay(year: 2026, month: 10, day: 15)
        func item(_ day: CalendarDay, monthOnly: Bool = false) -> TimelineItem {
            TimelineItem(id: "x", day: day, kind: .salary, title: "", detail: nil, amountCents: nil, isPast: false,
                         isMonthOnly: monthOnly, target: nil)
        }
        XCTAssertEqual(TimelineText.relative(item(today), today: today), "Vandaag")
        XCTAssertEqual(TimelineText.relative(item(today.adding(days: 1)), today: today), "Morgen")
        XCTAssertEqual(TimelineText.relative(item(today.adding(days: -1)), today: today), "Gisteren")
        XCTAssertEqual(TimelineText.relative(item(today.adding(days: 10)), today: today), "Over 10 dagen")
        XCTAssertEqual(TimelineText.relative(item(today.adding(days: -3)), today: today), "3 dagen geleden")
        XCTAssertEqual(TimelineText.relative(item(CalendarDay(year: 2027, month: 3, day: 1), monthOnly: true), today: today),
                       "In maart 2027")
        XCTAssertTrue(TimelineKind.allCases.allSatisfy { !TimelineText.symbol($0).isEmpty })
    }
}
