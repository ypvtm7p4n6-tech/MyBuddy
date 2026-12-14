import Foundation
// Foundation-only: geen SwiftUI. In het testpakket (CoreTests/Tests/MyBuddyCoreTests) staat dit bestand als symlink tussen de tests;
// de tests staan in ReminderTextTests.swift.
#if canImport(MyBuddyCore)
@testable import MyBuddyCore
#endif

/// De woorden van de pagina Meldingen. Welke meldingen er komen en wanneer rekent de rekenmotor uit (`FinanceData.reminders`).
enum ReminderText {
    static let pageTitle = "Meldingen"
    static let masterTitle = "Meldingen van MyBuddy"
    static let timeTitle = "Tijdstip"
    static let upcomingTitle = "Komende meldingen"
    static let deviceFooter = "Meldingen zijn van dit apparaat en gaan niet mee met de synchronisatie. MyBuddy plant ze opnieuw in als je iets verandert en elke keer als je de app opent."
    static let deniedText = "MyBuddy mag geen meldingen sturen. Zet ze aan bij Instellingen van je apparaat."
    static let noneUpcoming = "De komende 30 dagen is er niets om te melden."

    static func kindTitle(_ kind: ReminderKind) -> String {
        switch kind {
        case .payday: return "Salaris komt binnen"
        case .transfers: return "Overschrijven naar spaarpotten"
        case .lowBalance: return "Saldo dreigt onder nul"
        case .goal: return "Een doel wordt gehaald"
        }
    }

    static func kindDetail(_ kind: ReminderKind) -> String {
        switch kind {
        case .payday: return "Op de dag dat je salaris binnenkomt."
        case .transfers: return "Op de dagen dat er geld naar je spaarpotten en beleggingen gaat."
        case .lowBalance: return "De dag ervoor, als je saldo volgens de planning onder nul komt."
        case .goal: return "In de maand dat een spaarpot of doel gehaald wordt."
        }
    }

    /// "3 meldingen ingepland", "1 melding ingepland", "Geen meldingen ingepland".
    static func scheduledText(_ count: Int) -> String {
        switch count {
        case 0: return "Geen meldingen ingepland"
        case 1: return "1 melding ingepland"
        default: return "\(count) meldingen ingepland"
        }
    }

    /// "9:05", "17:30".
    static func time(hour: Int, minute: Int) -> String {
        "\(hour):\(minute < 10 ? "0" : "")\(minute)"
    }

    /// De ondertitel van de rij in Instellingen: "Uit" of "Aan, om 9:00".
    static func summary(_ settings: ReminderSettings) -> String {
        settings.isEnabled ? "Aan, om \(time(hour: settings.hour, minute: settings.minute))" : "Uit"
    }
}
