import Foundation
import Observation
import UserNotifications

// MARK: - Meldingen inplannen bij het systeem
//
// Welke meldingen er komen rekent de rekenmotor uit (`FinanceData.reminders`, App/Core/Reminders.swift); dit bestand plant ze in bij
// `UNUserNotificationCenter`. Elke keer worden alle meldingen van MyBuddy (id's met `ReminderRules.idPrefix`) vervangen door de nieuwe
// lijst, zodat er nooit iets dubbel of verouderd blijft staan. Toestemming wordt pas gevraagd als je meldingen aanzet.

/// Wat de scheduler van het meldingencentrum nodig heeft (in de tests een nagemaakte versie).
protocol ReminderCenter: Sendable {
    func isAuthorized() async -> Bool?
    func requestAuthorization() async -> Bool
    func pendingIdentifiers() async -> [String]
    func remove(_ identifiers: [String])
    func add(_ reminder: Reminder, calendar: Calendar) async throws
}

struct SystemReminderCenter: ReminderCenter {
    /// true: toegestaan, false: geweigerd, nil: nog niet gevraagd.
    func isAuthorized() async -> Bool? {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        switch settings.authorizationStatus {
        case .notDetermined: return nil
        case .denied: return false
        default: return true
        }
    }

    func requestAuthorization() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    func pendingIdentifiers() async -> [String] {
        await UNUserNotificationCenter.current().pendingNotificationRequests().map(\.identifier)
    }

    func remove(_ identifiers: [String]) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    func add(_ reminder: Reminder, calendar: Calendar) async throws {
        let content = UNMutableNotificationContent()
        content.title = reminder.title
        content.body = reminder.body
        content.sound = .default
        // Een tik op de melding opent de pagina waar ze over gaat (`NotificationRouter`, `ReminderLink`).
        content.userInfo = [ReminderLink.userInfoKey: reminder.link]
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: reminder.fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        try await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: reminder.id, content: content, trigger: trigger))
    }
}

/// De instellingen van meldingen, per apparaat in UserDefaults (meldingen zijn van het toestel, niet van je gegevens).
enum ReminderStore {
    static let key = "reminders.settings"

    static func load(_ defaults: UserDefaults = .standard) -> ReminderSettings {
        guard let data = defaults.data(forKey: key),
              let settings = try? JSONDecoder().decode(ReminderSettings.self, from: data) else { return ReminderSettings() }
        return settings
    }

    static func save(_ settings: ReminderSettings, _ defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(settings) { defaults.set(data, forKey: key) }
    }
}

@MainActor
@Observable
final class ReminderScheduler {
    private(set) var settings: ReminderSettings
    /// true: toegestaan, false: geweigerd, nil: nog niet gevraagd (of nog niet gelezen).
    private(set) var authorized: Bool?
    /// Hoeveel meldingen er nu zijn ingepland.
    private(set) var scheduledCount = 0

    @ObservationIgnored private let center: any ReminderCenter
    @ObservationIgnored private let defaults: UserDefaults

    init(center: any ReminderCenter = SystemReminderCenter(), defaults: UserDefaults = .standard) {
        self.center = center
        self.defaults = defaults
        self.settings = ReminderStore.load(defaults)
    }

    /// Leest of meldingen mogen (zonder te vragen).
    func refreshAuthorization() async {
        authorized = await center.isAuthorized()
    }

    /// Nieuwe instellingen: bewaren en opnieuw inplannen. Aanzetten vraagt zo nodig toestemming; weigert het systeem, dan blijft de
    /// schakelaar aan maar wordt er niets ingepland (de pagina zegt waarom).
    func update(_ new: ReminderSettings, data: FinanceData, now: Date = Date()) async {
        settings = new
        ReminderStore.save(new, defaults)
        if new.isEnabled && authorized == nil {
            authorized = await center.isAuthorized()
            if authorized == nil { authorized = await center.requestAuthorization() }
        }
        await reschedule(data: data, now: now)
    }

    /// Vervangt alle meldingen van MyBuddy door de meldingen van nu.
    func reschedule(data: FinanceData, now: Date = Date(), calendar: Calendar = YearMonth.calendar) async {
        let ours = await center.pendingIdentifiers().filter { $0.hasPrefix(ReminderRules.idPrefix) }
        if !ours.isEmpty { center.remove(ours) }
        guard settings.isEnabled else { scheduledCount = 0; return }
        if authorized == nil { authorized = await center.isAuthorized() }
        guard authorized == true else { scheduledCount = 0; return }
        for reminder in data.reminders(now: now, settings: settings, calendar: calendar) {
            // Een melding die het systeem weigert slaat de rest niet over.
            try? await center.add(reminder, calendar: calendar)
        }
        // Tel wat het systeem echt heeft staan: zo zegt de pagina alleen wat er ingepland is.
        scheduledCount = await center.pendingIdentifiers().filter { $0.hasPrefix(ReminderRules.idPrefix) }.count
    }
}

// MARK: - Een tik op een melding

/// Ontvangt een tik op een melding van MyBuddy (ook als de app eerst nog moest opstarten) en onthoudt de pagina waar ze over gaat;
/// `RootView` opent die pagina met de router. Toont meldingen ook als de app open is.
@MainActor
@Observable
final class NotificationRouter: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationRouter()

    /// De pagina die een tik vroeg en die nog niet geopend is.
    var pending: Destination?

    /// Zet deze router als delegate van het meldingencentrum (bij het opstarten, vóór een tik binnen kan komen).
    func install() {
        UNUserNotificationCenter.current().delegate = self
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        let link = response.notification.request.content.userInfo[ReminderLink.userInfoKey] as? String
        Task { @MainActor in
            if let link, let destination = ReminderLink.destination(link) {
                NotificationRouter.shared.pending = destination
            }
            completionHandler()
        }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }
}
