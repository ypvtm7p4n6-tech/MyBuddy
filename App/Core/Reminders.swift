import Foundation

// MARK: - Meldingen: wat MyBuddy je wanneer laat weten
//
// Foundation-only (tests: ReminderTests). Welke meldingen er komen rekent de rekenmotor uit; het inplannen bij het systeem doet
// `ReminderScheduler` (App/Notifications) met `UNUserNotificationCenter`. De meldingen volgen dezelfde regels als de tijdlijn
// (`timeline`) en Dag voor dag (`dayEventsByMonth`), dus ze zeggen hetzelfde als de pagina's. Meldingen zijn van het apparaat: de
// instellingen worden niet gesynchroniseerd.

/// De keuzes voor meldingen (per apparaat bewaard).
struct ReminderSettings: Codable, Equatable, Sendable {
    /// Hoofdschakelaar: uit betekent geen enkele melding.
    var isEnabled = false
    var payday = true
    var transfers = true
    var lowBalance = true
    var goals = true
    /// Het tijdstip van de dag waarop meldingen komen (lokale tijd).
    var hour = 9
    var minute = 0

    init() {}

    enum CodingKeys: String, CodingKey { case isEnabled, payday, transfers, lowBalance, goals, hour, minute }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        isEnabled = (try? c.decodeIfPresent(Bool.self, forKey: .isEnabled)) ?? false
        payday = (try? c.decodeIfPresent(Bool.self, forKey: .payday)) ?? true
        transfers = (try? c.decodeIfPresent(Bool.self, forKey: .transfers)) ?? true
        lowBalance = (try? c.decodeIfPresent(Bool.self, forKey: .lowBalance)) ?? true
        goals = (try? c.decodeIfPresent(Bool.self, forKey: .goals)) ?? true
        hour = min(max((try? c.decodeIfPresent(Int.self, forKey: .hour)) ?? 9, 0), 23)
        minute = min(max((try? c.decodeIfPresent(Int.self, forKey: .minute)) ?? 0, 0), 59)
    }
}

enum ReminderKind: String, CaseIterable, Sendable {
    case payday, transfers, lowBalance, goal
}

/// Eén melding: wanneer, wat en een vast id (dezelfde melding krijgt bij opnieuw inplannen hetzelfde id, dus nooit dubbel).
struct Reminder: Identifiable, Equatable, Sendable {
    let id: String
    let kind: ReminderKind
    let fireDate: Date
    let title: String
    let body: String
    /// Waar een tik op de melding heen gaat, als tekst (de schermen maken er een pagina van, `ReminderLink`): "distribute",
    /// "cashflow", "pot:<uuid>" of "goal:<uuid>".
    let link: String
}

enum ReminderRules {
    /// iOS houdt hooguit 64 meldingen tegelijk vast; MyBuddy blijft daar ruim onder.
    static let maxCount = 48
    /// Hoe ver vooruit meldingen worden ingepland (de app plant opnieuw bij elke wijziging en bij elke keer openen).
    static let defaultDays = 30
    /// Het voorvoegsel van elk id, zodat de app alleen haar eigen meldingen vervangt.
    static let idPrefix = "mybuddy."
}

extension FinanceData {
    /// De meldingen vanaf `now` voor de komende `days` dagen, op tijd gesorteerd en hooguit `ReminderRules.maxCount`. Leeg als
    /// meldingen uit staan. Een melding waarvan het tijdstip al voorbij is, valt weg.
    func reminders(now: Date, days: Int = ReminderRules.defaultDays, settings: ReminderSettings,
                   calendar: Calendar = YearMonth.calendar) -> [Reminder] {
        guard settings.isEnabled, days > 0 else { return [] }
        let today = CalendarDay(date: now, calendar: calendar)
        let last = today.adding(days: days)
        var result: [Reminder] = []

        func at(_ day: CalendarDay) -> Date? {
            calendar.date(bySettingHour: settings.hour, minute: settings.minute, second: 0, of: day.date(calendar: calendar))
        }
        func add(_ kind: ReminderKind, _ key: String, _ day: CalendarDay, _ title: String, _ body: String, link: String) {
            guard let fire = at(day), fire > now else { return }
            result.append(Reminder(id: "\(ReminderRules.idPrefix)\(kind.rawValue).\(key)", kind: kind, fireDate: fire, title: title,
                                   body: body, link: link))
        }

        // Salaris, saldo onder nul en doelen: dezelfde items als de tijdlijn (vanaf morgen voor het saldo: de dag ervoor waarschuwen).
        let items = timeline(from: today, through: last.adding(days: 1), today: now, options: TimelineOptions(amountThreshold: 1_000_000_000),
                             calendar: calendar)
        for item in items {
            switch item.kind {
            case .salary where settings.payday:
                let amount = item.amountCents.map { Fmt.euro(CentsMath.value($0)) } ?? ""
                add(.payday, item.day.key, item.day, "Je salaris komt vandaag binnen",
                    amount.isEmpty ? "Kijk bij Verdelen wat je ermee doet." : "\(amount) komt op je rekening. Kijk bij Verdelen wat je ermee doet.",
                    link: "distribute")
            case .lowBalance where settings.lowBalance:
                let warnDay = max(today, item.day.adding(days: -1))
                add(.lowBalance, item.day.key, warnDay, warnDay == item.day ? "Je saldo dreigt vandaag onder nul te komen" : "Morgen dreigt je saldo onder nul te komen",
                    item.detail.map { "\($0). Kijk bij Dag voor dag wat er gebeurt." } ?? "Kijk bij Dag voor dag wat er gebeurt.",
                    link: "cashflow")
            case .potGoal where settings.goals, .lifeGoal where settings.goals:
                let link: String
                switch item.target {
                case .pot(let id): link = "pot:\(id.uuidString)"
                case .goal(let id): link = "goal:\(id.uuidString)"
                default: link = "timeline"
                }
                add(.goal, item.id, item.day, "Deze maand haal je een doel", [item.title, item.detail].compactMap { $0 }.joined(separator: ". ") + ".",
                    link: link)
            default:
                break
            }
        }

        // Overschrijvingen naar spaarpotten en beleggingen: per dag één melding met het totaal.
        if settings.transfers {
            let firstMonth = YearMonth(year: today.year, month: today.month)
            let lastMonth = YearMonth(year: last.year, month: last.month)
            let byMonth = dayEventsByMonth(from: firstMonth, to: lastMonth, asOf: now)
            var totals: [CalendarDay: (cents: Int, count: Int)] = [:]
            for (month, events) in byMonth {
                for event in events where event.kind == .toPot || event.kind == .toHolding {
                    let day = CalendarDay(year: month.year, month: month.month, day: event.day)
                    guard day >= today && day <= last else { continue }
                    let cents = abs(CentsMath.int(event.bankAmount))
                    guard cents > 0 else { continue }
                    var entry = totals[day] ?? (0, 0)
                    entry.cents += cents
                    entry.count += 1
                    totals[day] = entry
                }
            }
            for (day, entry) in totals {
                let what = entry.count == 1 ? "1 spaarpot of belegging" : "\(entry.count) spaarpotten en beleggingen"
                add(.transfers, day.key, day, "Vandaag overschrijven naar je spaarpotten",
                    "\(Fmt.euro(CentsMath.value(entry.cents))) naar \(what), zoals bij Verdelen staat.", link: "distribute")
            }
        }

        return Array(result.sorted { $0.fireDate != $1.fireDate ? $0.fireDate < $1.fireDate : $0.id < $1.id }.prefix(ReminderRules.maxCount))
    }
}
