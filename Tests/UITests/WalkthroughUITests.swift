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

        // Home: de hero-kaarten.
        app.swipeLeft()
        pause()
        app.swipeLeft()
        pause()

        // Een spaarpot opent met de zoom uit zijn tegel, terug krimpt hij weer in. Rustig scrollen tot de tegel in beeld is.
        let pot = button(startingWith: "Vakantie")
        var swipes = 0
        while !(pot.exists && pot.isHittable) && swipes < 6 {
            app.swipeUp(velocity: .slow)
            swipes += 1
        }
        if pot.exists && pot.isHittable {
            pause()
            pot.tap()
            pause(3)
            app.swipeUp(velocity: .slow)
            pause()
            back()
            pause()
        }

        // De balk boven de tabbalk opent Verdelen.
        let bar = button(startingWith: "Nog te verdelen deze maand")
        if bar.waitForExistence(timeout: 5) && bar.isHittable {
            bar.tap()
            pause(3)
            app.swipeUp(velocity: .slow)
            pause()
            back()
        }

        // De nieuwe Tijdlijn, rechtstreeks via de Bibliotheek: de rij pictogrammen bovenaan. Eerst omhoog scrollen: na omlaag scrollen
        // is de tabbalk gekrompen en staat Bibliotheek er niet.
        app.swipeDown(velocity: .slow)
        app.swipeDown(velocity: .slow)
        pause()
        let library = app.buttons["Bibliotheek"].firstMatch
        if library.waitForExistence(timeout: 5) {
            library.tap()
            pause(2)
        }
        let chapterRow = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Alle pagina's")).firstMatch
        if chapterRow.waitForExistence(timeout: 5) {
            chapterRow.swipeLeft()
            pause()
            chapterRow.swipeLeft()
            pause()
        }
        let timeline = app.buttons["Tijdlijn"].firstMatch
        if timeline.waitForExistence(timeout: 5) && timeline.isHittable {
            timeline.tap()
            pause(3)
            app.swipeUp(velocity: .slow)
            pause()
            app.swipeUp(velocity: .slow)
            pause()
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
