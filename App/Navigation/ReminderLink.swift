import Foundation
// Foundation-only: geen SwiftUI. In het testpakket (CoreTests/Tests/MyBuddyCoreTests) staat dit bestand als symlink tussen de tests;
// de tests staan in ReminderLinkTests.swift.
#if canImport(MyBuddyCore)
@testable import MyBuddyCore
#endif

/// Van de link van een melding (`Reminder.link`) naar de pagina die een tik opent. Een onbekende of kapotte link geeft nil: dan
/// opent alleen de app.
enum ReminderLink {
    static let userInfoKey = "mybuddy.link"

    static func destination(_ link: String) -> Destination? {
        switch link {
        case "distribute": return .distribute
        case "cashflow": return .cashflow
        case "timeline": return .timeline
        case "salary": return .salary
        default:
            if link.hasPrefix("pot:"), let id = UUID(uuidString: String(link.dropFirst(4))) { return .pot(id) }
            if link.hasPrefix("goal:"), let id = UUID(uuidString: String(link.dropFirst(5))) { return .goal(id) }
            return nil
        }
    }
}
