import XCTest

/// Elke pagina opent, scrolt van boven naar beneden en blijft draaien, met voorbeelddata en in een lege app. Zo valt een crash op die
/// alleen in de echte app gebeurt (zoals lang indrukken in de Bibliotheek deed). Daarnaast een paar paden die een maand of melding raken.
final class AllPagesUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = true
        app = XCUIApplication()
    }

    private func launch(_ arguments: [String]) {
        app.terminate()
        app.launchArguments = ["-mybuddy-demo"] + arguments
        app.launch()
    }

    private func checkPages(_ names: [String], extra: [String] = []) {
        for name in names {
            launch(extra + ["-mybuddy-open", name])
            XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: 10), "\(name) \(extra): de pagina opent")
            for _ in 0..<4 { app.swipeUp(velocity: .fast) }
            app.swipeDown(velocity: .fast)
            XCTAssertEqual(app.state, .runningForeground, "\(name) \(extra): de app draait nog na het scrollen")
        }
    }

    private let moneyPages = ["income", "salary", "wagechange", "expenses", "distribute", "bank", "cashflow", "flow"]
    private let planningPages = ["pots", "portfolio", "goals", "timeline", "tools", "projection", "accelerators", "buffer",
                                 "savingsgoal", "purchase"]
    private let settingsPages = ["settings", "account", "password", "deleteaccount", "conflictbackups", "calculations", "prices",
                                 "data", "startdate", "workhours", "notifications", "layout", "about", "importreview"]

    func testMoneyPagesOpen() { checkPages(moneyPages) }
    func testPlanningPagesOpen() { checkPages(planningPages + ["pot0", "holding0", "goal0"]) }
    func testSettingsPagesOpen() { checkPages(settingsPages) }
    func testMoneyAndPlanningPagesOpenInAnEmptyApp() {
        checkPages(["home", "library"] + moneyPages + planningPages, extra: ["-mybuddy-demo-empty"])
    }

    /// "Alles wissen" staat onderaan Gegevens; de melding dat het gelukt is staat bovenaan en moet dan in beeld komen.
    func testErasingEverythingShowsTheNotice() {
        launch(["-mybuddy-open", "data"])
        let erase = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Alles wissen'")).firstMatch
        var count = 0
        while !(erase.exists && erase.isHittable) && count < 8 { app.swipeUp(); count += 1 }
        erase.tap()
        let confirm = app.buttons["Wis alle gegevens"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "de bevestiging verschijnt")
        confirm.tap()
        let notice = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Alles is gewist'")).firstMatch
        XCTAssertTrue(notice.waitForExistence(timeout: 5), "de melding staat er")
        XCTAssertTrue(notice.isHittable, "de melding is in beeld")
    }

    /// Een item op de Tijdlijn van een latere maand opent Dag voor dag op die dag, niet op de huidige maand.
    func testATimelineItemOpensItsOwnDay() throws {
        launch(["-mybuddy-open", "timeline"])
        XCTAssertTrue(app.navigationBars["Tijdlijn"].waitForExistence(timeout: 10))
        for _ in 0..<3 { app.swipeUp() }
        let items = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Salaris'")).allElementsBoundByIndex
        let height = app.windows.firstMatch.frame.height
        guard let item = items.last(where: { $0.isHittable && $0.frame.midY < height * 0.75 && $0.frame.midY > height * 0.2 }) else {
            throw XCTSkip("geen salaris in beeld op de Tijdlijn")
        }
        let label = item.label
        let match = try XCTUnwrap(label.range(of: "[0-9]{1,2} (jan|feb|mrt|apr|mei|jun|jul|aug|sep|okt|nov|dec)", options: .regularExpression),
                                  "het item noemt zijn dag: \(label)")
        let day = String(label[match])
        item.press(forDuration: 1.2)
        let show = app.buttons["Toon in Dag voor dag"].firstMatch
        XCTAssertTrue(show.waitForExistence(timeout: 5), "het menu heeft Toon in Dag voor dag")
        show.tap()
        XCTAssertTrue(app.navigationBars["Bankrekening"].waitForExistence(timeout: 5))
        let header = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", day)).firstMatch
        XCTAssertTrue(header.waitForExistence(timeout: 5), "Dag voor dag toont \(day)")
    }
}
