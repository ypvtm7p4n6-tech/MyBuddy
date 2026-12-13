import XCTest

/// Een rondleiding door de app in de iPhone-simulator, rustig genoeg om te bekijken: CI neemt het scherm van de simulator op terwijl
/// deze test loopt (`xcrun simctl io recordVideo`) en zet de video bij de screenshots. Draait alleen als `WALKTHROUGH` is gezet.
final class WalkthroughUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = true
        app = XCUIApplication()
    }

    private func pause(_ seconds: Double = 1.6) {
        Thread.sleep(forTimeInterval: seconds)
    }

    private func button(startingWith text: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", text)).firstMatch
    }

    private func back() {
        let backButton = app.navigationBars.buttons.element(boundBy: 0)
        if backButton.exists { backButton.tap() }
        pause()
    }

    func testWalkThroughTheApp() throws {
        guard ProcessInfo.processInfo.environment["WALKTHROUGH"] != nil else { throw XCTSkip("alleen voor de video in CI") }
        app.launchArguments = ["-mybuddy-demo", "-mybuddy-demo-hours"]
        app.launch()
        pause(3)

        // Home: de hero-kaarten en de planken.
        app.swipeLeft()
        pause()
        app.swipeLeft()
        pause()
        app.swipeUp()
        pause()

        // Een spaarpot opent met de zoom uit zijn tegel, terug krimpt hij weer in.
        let pot = button(startingWith: "Vakantie")
        if pot.waitForExistence(timeout: 5) {
            pot.tap()
            pause(2.5)
            app.swipeUp()
            pause()
            back()
        }
        app.swipeDown()
        app.swipeDown()
        pause()

        // De balk boven de tabbalk opent Verdelen.
        let bar = button(startingWith: "Nog te verdelen deze maand")
        if bar.waitForExistence(timeout: 5) {
            bar.tap()
            pause(2.5)
            app.swipeUp()
            pause()
            back()
        }

        // De Bibliotheek met de rij pictogrammen, en de nieuwe Tijdlijn.
        let library = app.buttons["Bibliotheek"].firstMatch
        if library.waitForExistence(timeout: 5) {
            library.tap()
            pause(2)
        }
        let timeline = app.buttons["Tijdlijn"].firstMatch
        var swipes = 0
        while !(timeline.exists && timeline.isHittable) && swipes < 6 {
            app.swipeUp()
            swipes += 1
        }
        if timeline.exists {
            timeline.tap()
            pause(2.5)
            app.swipeUp()
            pause()
            app.swipeUp()
            pause()
            back()
        }

        // Salaris met de uren uit de (demo-)agenda.
        app.swipeDown()
        app.swipeDown()
        let salaryPath = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Inkomen'")).firstMatch
        if salaryPath.waitForExistence(timeout: 5) {
            salaryPath.tap()
            pause(2)
            back()
        }

        // Instellingen en Werkuren.
        let home = app.buttons["Home"].firstMatch
        if home.exists { home.tap() }
        pause()
        let profile = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'instellingen'")).firstMatch
        if profile.waitForExistence(timeout: 5) {
            profile.tap()
            pause(2)
            let work = button(startingWith: "Werkuren")
            if work.waitForExistence(timeout: 5) {
                work.tap()
                pause(2.5)
                app.swipeUp()
                pause()
            }
        }
        pause(2)
    }
}
