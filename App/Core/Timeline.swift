import Foundation

// MARK: - De tijdlijn: wat er gebeurde en wat er komt, op één tijdas
//
// Foundation-only (tests: TimelineTests). De tijdlijn zet bestaande rekenregels naast elkaar en rekent zelf niets nieuws uit: salaris,
// inkomsten, uitgaven en rente komen uit `dayEventsByMonth`, het banksaldo per dag uit `bankDailySeries`, de maand waarin een spaarpot
// zijn doel haalt uit `potGoalMonth`, de maand waarin een levensdoel gehaald wordt uit `analyze(_:current:today:)`, loonwijzigingen uit
// `salaryChanges` en de startdatum uit `effectiveStartDay`. Zo zegt de tijdlijn altijd hetzelfde als de pagina's erachter.
// Doelen gelden per maand: hun item staat op de eerste dag van die maand (`isMonthOnly`).

/// Wat een item van de tijdlijn opent (de schermen vertalen dit naar hun bestemming).
enum TimelineTarget: Hashable, Sendable {
    case salary, income, expenses, bank, cashflow, interest
    case pot(UUID)
    case goal(UUID)
    case wage(YearMonth)
    case startDate
}

enum TimelineKind: String, CaseIterable, Sendable {
    /// Salaris (alle uitbetalingen van één dag samen).
    case salary
    /// Overige inkomsten (vanaf de drempel).
    case income
    /// Een uitgave vanaf de drempel.
    case expense
    /// Rente op een spaarpot.
    case interest
    /// Een loonwijziging gaat in.
    case wageChange
    /// Een spaarpot haalt zijn doelbedrag (per maand).
    case potGoal
    /// Een levensdoel wordt gehaald (per maand).
    case lifeGoal
    /// Het banksaldo zakt onder nul (de eerste dag van zo'n reeks in een maand).
    case lowBalance
    /// Vanaf hier telt alles mee.
    case startDate
}

struct TimelineItem: Identifiable, Equatable, Sendable {
    let id: String
    let day: CalendarDay
    let kind: TimelineKind
    let title: String
    /// Een korte uitleg onder de titel, of nil.
    let detail: String?
    /// Het bedrag in centen met teken (+ erbij, − eraf), of nil als het item geen bedrag heeft.
    let amountCents: Int?
    /// De dag ligt vóór vandaag (vandaag zelf telt als nu, niet als verleden).
    let isPast: Bool
    /// Het item geldt voor een hele maand (een doel), niet voor die ene dag.
    let isMonthOnly: Bool
    let target: TimelineTarget?
}

/// De keuzes van een tijdlijn.
struct TimelineOptions: Equatable, Sendable {
    /// Uitgaven en overige inkomsten tellen pas vanaf dit bedrag (in euro's), zodat de tijdlijn over de grote dingen gaat.
    var amountThreshold: Double = 100

    init(amountThreshold: Double = 100) {
        self.amountThreshold = amountThreshold
    }
}

/// Een maand van de tijdlijn met haar items (voor een lijst met een kop per maand).
struct TimelineMonth: Identifiable, Equatable, Sendable {
    let month: YearMonth
    let items: [TimelineItem]
    var id: String { month.key }
}

extension FinanceData {
    /// De items van `from` tot en met `through`, op dag gesorteerd (bij gelijke dag in de volgorde van `TimelineKind`).
    func timeline(from: CalendarDay, through: CalendarDay, today: Date = Date(), options: TimelineOptions = TimelineOptions(),
                  calendar: Calendar = YearMonth.calendar) -> [TimelineItem] {
        guard from <= through else { return [] }
        let todayDay = CalendarDay(date: today, calendar: calendar)
        let firstMonth = YearMonth(year: from.year, month: from.month)
        let lastMonth = YearMonth(year: through.year, month: through.month)
        let thresholdCents = CentsMath.int(max(0, options.amountThreshold))
        var items: [TimelineItem] = []

        func add(_ id: String, _ day: CalendarDay, _ kind: TimelineKind, _ title: String, detail: String? = nil, cents: Int? = nil,
                 monthOnly: Bool = false, target: TimelineTarget?) {
            guard day >= from && day <= through else { return }
            items.append(TimelineItem(id: id, day: day, kind: kind, title: title, detail: detail, amountCents: cents,
                                      isPast: day < todayDay, isMonthOnly: monthOnly, target: target))
        }

        // 1. Salaris, inkomsten, uitgaven en rente: dezelfde gebeurtenissen als Dag voor dag.
        let byMonth = dayEventsByMonth(from: firstMonth, to: lastMonth, asOf: today)
        for month in firstMonth.range(count: max(0, lastMonth.index - firstMonth.index + 1)) {
            let events = byMonth[month] ?? []
            var salaryByDay: [Int: (cents: Int, details: [String])] = [:]
            for event in events {
                let day = CalendarDay(year: month.year, month: month.month, day: event.day)
                switch event.kind {
                case .salary:
                    var entry = salaryByDay[event.day] ?? (0, [])
                    entry.cents += CentsMath.int(event.bankAmount)
                    if let detail = event.detail { entry.details.append(detail) }
                    salaryByDay[event.day] = entry
                case .income:
                    let cents = CentsMath.int(event.bankAmount)
                    if abs(cents) >= thresholdCents {
                        add("income-\(event.id)", day, .income, event.title, cents: cents, target: .income)
                    }
                case .expense:
                    // Het bankdeel én het potdeel samen: de uitgave zoals je haar kent.
                    let cents = CentsMath.int(event.bankAmount) + CentsMath.int(event.potAmount)
                    if abs(cents) >= thresholdCents {
                        add("expense-\(event.id)", day, .expense, event.title,
                            detail: event.potAmount != 0 ? "Deels uit een spaarpot" : nil, cents: cents, target: .expenses)
                    }
                case .interest:
                    let cents = CentsMath.int(event.potAmount)
                    if cents != 0 {
                        add("interest-\(event.id)", day, .interest, event.title, cents: cents,
                            target: event.potID.map { .pot($0) } ?? .interest)
                    }
                case .toPot, .toHolding, .bankEntry:
                    break
                }
            }
            for (dayNumber, entry) in salaryByDay where entry.cents != 0 {
                let day = CalendarDay(year: month.year, month: month.month, day: dayNumber)
                add("salary-\(day.key)", day, .salary, "Salaris", detail: entry.details.first, cents: entry.cents, target: .salary)
            }
        }

        // 2. Loonwijzigingen: op de eerste dag van hun maand.
        for change in salaryChanges {
            let day = CalendarDay(year: change.from.year, month: change.from.month, day: 1)
            add("wage-\(change.from.key)", day, .wageChange, "Nieuw loon", detail: TimelineText.wageDetail(change, salary: salary),
                monthOnly: true, target: .wage(change.from))
        }

        // 3. Doelen: de maand waarin een spaarpot of levensdoel gehaald wordt (vanaf de huidige maand vooruit gerekend).
        let current = YearMonth(date: today, calendar: calendar)
        for pot in pots {
            guard let goal = pot.goalAmount, goal > 0, let month = potGoalMonth(pot.id, current: current), month > current else { continue }
            add("potgoal-\(pot.id.uuidString)", CalendarDay(year: month.year, month: month.month, day: 1), .potGoal,
                "\(pot.name) haalt het doel", detail: "Doel \(Fmt.euro(goal))", cents: nil, monthOnly: true, target: .pot(pot.id))
        }
        for goal in goals {
            let analysis = analyze(goal, current: current, today: today)
            guard let month = analysis.reachMonth, month > current, !analysis.isReached else { continue }
            add("lifegoal-\(goal.id.uuidString)", CalendarDay(year: month.year, month: month.month, day: 1), .lifeGoal,
                "\(goal.name) gehaald", detail: analysis.inputs.target > 0 ? "Doel \(Fmt.euro(analysis.inputs.target))" : nil,
                monthOnly: true, target: .goal(goal.id))
        }

        // 4. Banksaldo onder nul: de eerste dag van elke reeks dagen onder nul, alleen vanaf vandaag (het verleden is al gebeurd).
        let warnFrom = max(from, todayDay)
        if warnFrom <= through {
            var wasNegative = false
            for point in bankDailySeries(from: warnFrom.date(calendar: calendar), to: through.date(calendar: calendar), asOf: today) {
                let negative = CentsMath.int(point.balance) < 0
                if negative && !wasNegative {
                    let day = CalendarDay(date: point.date, calendar: calendar)
                    add("low-\(day.key)", day, .lowBalance, "Saldo onder nul", detail: "Verwacht saldo \(Fmt.euro(point.balance))",
                        cents: nil, target: .cashflow)
                }
                wasNegative = negative
            }
        }

        // 5. De startdatum.
        if let start = effectiveStartDay {
            add("start-\(start.key)", start, .startDate, "Startdatum", detail: "Vanaf hier telt alles mee", target: .startDate)
        }

        let order = Dictionary(uniqueKeysWithValues: TimelineKind.allCases.enumerated().map { ($1, $0) })
        return items.sorted { a, b in
            if a.day != b.day { return a.day < b.day }
            if a.kind != b.kind { return (order[a.kind] ?? 0) < (order[b.kind] ?? 0) }
            return a.id < b.id
        }
    }

    /// De tijdlijn per maand (lege maanden vallen weg).
    func timelineMonths(from: CalendarDay, through: CalendarDay, today: Date = Date(), options: TimelineOptions = TimelineOptions(),
                        calendar: Calendar = YearMonth.calendar) -> [TimelineMonth] {
        let items = timeline(from: from, through: through, today: today, options: options, calendar: calendar)
        var months: [TimelineMonth] = []
        for item in items {
            let month = YearMonth(year: item.day.year, month: item.day.month)
            if let last = months.last, last.month == month {
                months[months.count - 1] = TimelineMonth(month: month, items: last.items + [item])
            } else {
                months.append(TimelineMonth(month: month, items: [item]))
            }
        }
        return months
    }
}

/// De woorden van de tijdlijn (bedragen en datums komen uit de rekenmotor).
enum TimelineText {
    static let pageTitle = "Tijdlijn"
    static let todayTitle = "Vandaag"

    static func wageDetail(_ change: SalaryChange, salary: SalarySettings) -> String {
        var parts: [String] = []
        if let rate = change.hourlyRate { parts.append("\(Fmt.euroExact(rate)) per uur") }
        if let fixed = change.fixedMonthly { parts.append("\(Fmt.euro(fixed)) \(salary.isMonthly ? "per maand" : "per uitbetaling")") }
        if let hours = change.hoursPerWeek { parts.append("\(Fmt.input(hours)) uur per week") }
        return parts.isEmpty ? "Loon wijzigt" : parts.joined(separator: " · ")
    }

    /// "Over 3 dagen", "Morgen", "Vandaag", "Gisteren", "5 dagen geleden"; bij een doel "In maart 2027".
    static func relative(_ item: TimelineItem, today: CalendarDay) -> String {
        if item.isMonthOnly { return "In \(Fmt.month(YearMonth(year: item.day.year, month: item.day.month)))" }
        let diff = item.day.dayNumber - today.dayNumber
        switch diff {
        case 0: return "Vandaag"
        case 1: return "Morgen"
        case -1: return "Gisteren"
        case 2...: return "Over \(diff) dagen"
        default: return "\(-diff) dagen geleden"
        }
    }

    /// Het symbool bij een soort.
    static func symbol(_ kind: TimelineKind) -> String {
        switch kind {
        case .salary: return "briefcase.fill"
        case .income: return "arrow.down.circle.fill"
        case .expense: return "arrow.up.circle.fill"
        case .interest: return "percent"
        case .wageChange: return "eurosign.arrow.circlepath"
        case .potGoal: return "flag.checkered"
        case .lifeGoal: return "star.fill"
        case .lowBalance: return "exclamationmark.triangle.fill"
        case .startDate: return "calendar.badge.plus"
        }
    }
}
