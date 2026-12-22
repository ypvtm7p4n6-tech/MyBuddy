import SwiftUI

// De Tijdlijn (`Destination.timeline`, Plannen): wat er gebeurde en wat er komt op één tijdas, per maand, zoals Agenda en Wallet. De
// lijst opent bij "Vandaag"; het verleden staat gedempt erboven. Elke rij opent de pagina erachter (salaris, uitgaven, een spaarpot,
// een doel, Dag voor dag). Alle items en bedragen komen uit de rekenmotor (`FinanceData.timelineMonths`, App/Core/Timeline.swift).

struct TimelinePage: View {
    @Environment(AppStore.self) private var store
    @Environment(Router.self) private var router

    /// Hoe ver terug: "Komend" begint vandaag, "Alles" ook de afgelopen twee maanden.
    enum Span: String, CaseIterable, Identifiable {
        case upcoming, all
        var id: String { rawValue }
        var title: String { self == .upcoming ? "Komend" : "Met verleden" }
    }

    @State private var span: Span = .upcoming
    @State private var showsSmall = false

    private var todayDay: CalendarDay { CalendarDay(date: store.today) }

    private var months: [TimelineMonth] {
        let today = todayDay
        let from = span == .upcoming ? today : today.adding(days: -62)
        return store.data.timelineMonths(from: from, through: today.adding(days: 366), today: store.today,
                                         options: TimelineOptions(amountThreshold: showsSmall ? 0 : 100))
    }

    var body: some View {
        let months = months
        // Eén keer voor de hele lijst: het eerste item van vandaag of later, alleen met het verleden in beeld.
        let markerID = todayMarkerID(in: months)
        ListScaffold(title: TimelineText.pageTitle) {
            Section {
                Picker("Periode", selection: $span) {
                    ForEach(Span.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                Toggle("Ook kleine bedragen", isOn: $showsSmall)
                    .frame(minHeight: Theme.minTapTarget)
            } footer: {
                SettingsFootnote("Salaris, grote uitgaven en inkomsten, rente, loonwijzigingen, wanneer je doelen gehaald worden en wanneer je saldo onder nul dreigt te komen. Kleine bedragen zijn onder de \(Fmt.euro(100)).")
            }
            if months.isEmpty {
                ContentUnavailableView("Nog niets op de tijdlijn", systemImage: "calendar.day.timeline.left",
                                       description: Text("Vul je salaris, uitgaven en spaarpotten in, dan verschijnt hier wat er komt."))
            }
            ForEach(months) { month in
                Section {
                    ForEach(month.items) { item in
                        if item.id == markerID {
                            TimelineTodayRow()
                        }
                        TimelineRow(item: item, today: todayDay) { open(item) }
                            .modifier(TimelineItemMenu(item: item, open: { open(item) }))
                    }
                } header: {
                    SectionHeader(Fmt.month(month.month).capitalized)
                }
            }
        }
    }

    /// De markering "Vandaag" staat vóór het eerste item van vandaag of later, alleen met het verleden in beeld.
    private func todayMarkerID(in months: [TimelineMonth]) -> String? {
        guard span == .all else { return nil }
        let allItems = months.flatMap(\.items)
        guard allItems.contains(where: \.isPast) else { return nil }
        return allItems.first(where: { !$0.isPast })?.id
    }

    /// Een maandpagina opent op de maand van het item, Dag voor dag op de dag zelf.
    private func open(_ item: TimelineItem) {
        guard let destination = TimelinePage.destination(for: item.target) else { return }
        let day = item.day.date()
        if destination == .cashflow, !item.isMonthOnly {
            router.showDay(day)
        } else {
            router.showMonth(YearMonth(date: day))
        }
        router.open(destination)
    }

    static func destination(for target: TimelineTarget?) -> Destination? {
        switch target {
        case .salary: return .salary
        case .income: return .income
        case .expenses: return .expenses
        case .bank: return .bank
        case .cashflow: return .cashflow
        case .interest: return .pots
        case .pot(let id): return .pot(id)
        case .goal(let id): return .goal(id)
        case .wage(let month): return .wageChange(month)
        case .startDate: return .settings(.startDate)
        case nil: return nil
        }
    }
}

/// Eén item: een gekleurd symbool, de titel, wanneer ("Over 3 dagen", "In maart 2027") met de uitleg, en het bedrag met teken.
private struct TimelineRow: View {
    let item: TimelineItem
    let today: CalendarDay
    let action: () -> Void

    private var color: Color {
        switch item.kind {
        case .lowBalance: return Theme.negative
        case .salary, .income, .interest: return Theme.positive
        case .potGoal, .lifeGoal: return AppDomain.goals.color
        case .wageChange, .startDate: return AppDomain.money.color
        case .expense: return Theme.textSecondary
        }
    }

    private var amountText: String? {
        guard let cents = item.amountCents else { return nil }
        let value = Fmt.euro(abs(CentsMath.value(cents)))
        return cents < 0 ? "− \(value)" : "+ \(value)"
    }

    private var when: String {
        let relative = TimelineText.relative(item, today: today)
        let date = item.isMonthOnly ? nil : "\(item.day.day) \(Fmt.shortMonthNames[item.day.month - 1])"
        return [date, relative, item.detail].compactMap { $0 }.joined(separator: " · ")
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                SymbolBadge(symbol: TimelineText.symbol(item.kind), color: color, size: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(.body)
                        .foregroundStyle(.primary)
                    Text(when)
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer(minLength: 8)
                if let amountText {
                    Text(amountText)
                        .font(.body.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(item.amountCents ?? 0 > 0 ? Theme.positive : Color.primary)
                        .layoutPriority(1)
                }
            }
            .frame(minHeight: Theme.minTapTarget)
            .contentShape(Rectangle())
            .opacity(item.isPast ? 0.55 : 1)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel([item.title, when, amountText].compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(.isLink)
    }
}

/// Lang indrukken op een item: de pagina erachter openen, of de dag tonen in Dag voor dag.
private struct TimelineItemMenu: ViewModifier {
    let item: TimelineItem
    let open: () -> Void

    func body(content: Content) -> some View {
        if let destination = TimelinePage.destination(for: item.target) {
            let extra = destination == .cashflow || item.isMonthOnly
                ? [] : [PageMenuAction(title: "Toon in Dag voor dag", symbol: "list.bullet.rectangle", destination: .cashflow,
                                       day: item.day.date())]
            content.pageContextMenu(destination, extra: extra, open: open)
        } else {
            content
        }
    }
}

/// De markering tussen verleden en toekomst.
private struct TimelineTodayRow: View {
    var body: some View {
        HStack(spacing: 8) {
            Circle().fill(Theme.accent).frame(width: 8, height: 8)
            Text(TimelineText.todayTitle)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.accent)
            Rectangle().fill(Theme.accent.opacity(0.4)).frame(height: 1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

#if DEBUG
@MainActor
private func timelinePreviewStore() -> AppStore {
    let store = AppStore(storage: nil)
    store.loadSampleData()
    return store
}

#Preview("Tijdlijn") {
    NavigationStack { TimelinePage() }
        .environment(timelinePreviewStore())
        .environment(Router())
}

#Preview("Tijdlijn, donker") {
    NavigationStack { TimelinePage() }
        .environment(timelinePreviewStore())
        .environment(Router())
        .preferredColorScheme(.dark)
}
#endif
