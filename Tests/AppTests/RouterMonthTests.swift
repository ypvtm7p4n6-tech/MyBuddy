import XCTest
@testable import MyBuddy

/// De maand en de dag waarop een maandpagina opent: een dagkaart op Home of een item op de Tijdlijn kan in een andere maand vallen
/// dan de huidige (docs/work/plan6.md).
@MainActor
final class RouterMonthTests: XCTestCase {
    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        YearMonth.calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    func testShowDayOpensTheMonthOfThatDay() {
        let router = Router()
        router.showCurrentMonth(YearMonth(year: 2026, month: 12))
        router.periodMode = .year
        let day = date(2027, 1, 4)
        router.showDay(day)
        XCTAssertEqual(router.focusMonth, YearMonth(year: 2027, month: 1))
        XCTAssertEqual(router.periodMode, .month)
        XCTAssertEqual(router.focusDay, day)
    }

    func testAnotherWayToAMonthPageForgetsTheDay() {
        let router = Router()
        router.showDay(date(2027, 1, 4))
        router.showCurrentMonth(YearMonth(year: 2026, month: 12))
        XCTAssertNil(router.focusDay)
        XCTAssertEqual(router.focusMonth, YearMonth(year: 2026, month: 12))
    }
}
