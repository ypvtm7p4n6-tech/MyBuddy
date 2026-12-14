import SwiftUI
#if os(iOS)
import UIKit
#endif

// De pagina Meldingen (`.settings(.notifications)`): de hoofdschakelaar, een schakelaar per soort, het tijdstip en de komende meldingen
// zoals de rekenmotor ze uitrekent (`FinanceData.reminders`). Inplannen doet `ReminderScheduler` (App/Notifications).

struct NotificationsPage: View {
    @Environment(AppStore.self) private var store
    @Environment(ReminderScheduler.self) private var scheduler: ReminderScheduler?
    @Environment(\.openURL) private var openURL

    private var settings: ReminderSettings { scheduler?.settings ?? ReminderStore.load() }

    private func binding<T>(_ keyPath: WritableKeyPath<ReminderSettings, T>) -> Binding<T> {
        Binding(get: { settings[keyPath: keyPath] },
                set: { value in
                    var new = settings
                    new[keyPath: keyPath] = value
                    let data = store.data
                    Task { await scheduler?.update(new, data: data) }
                })
    }

    private var timeBinding: Binding<Date> {
        Binding(get: {
            YearMonth.calendar.date(bySettingHour: settings.hour, minute: settings.minute, second: 0,
                                    of: YearMonth.calendar.startOfDay(for: Date())) ?? Date()
        }, set: { date in
            let c = YearMonth.calendar.dateComponents([.hour, .minute], from: date)
            var new = settings
            new.hour = c.hour ?? 9
            new.minute = c.minute ?? 0
            let data = store.data
            Task { await scheduler?.update(new, data: data) }
        })
    }

    var body: some View {
        ListScaffold(title: ReminderText.pageTitle) {
            if settings.isEnabled && scheduler?.authorized == false {
                SettingsNotice(text: ReminderText.deniedText, symbol: "bell.slash.fill", actionTitle: "Open Instellingen") {
                    #if os(iOS)
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    #else
                    if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") { openURL(url) }
                    #endif
                }
            }
            Section {
                Toggle(ReminderText.masterTitle, isOn: binding(\.isEnabled))
                    .frame(minHeight: Theme.minTapTarget)
                if settings.isEnabled, scheduler?.authorized == true {
                    // Wat er echt bij het systeem staat ingepland (niet alleen wat de rekenmotor zou plannen).
                    Text(ReminderText.scheduledText(scheduler?.scheduledCount ?? 0))
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
                }
                if settings.isEnabled {
                    DatePicker(ReminderText.timeTitle, selection: timeBinding, displayedComponents: .hourAndMinute)
                        .environment(\.locale, Fmt.locale)
                        .frame(minHeight: Theme.minTapTarget)
                }
            } footer: {
                SettingsFootnote(ReminderText.deviceFooter)
            }
            if settings.isEnabled {
                Section {
                    kindToggle(.payday, \.payday)
                    kindToggle(.transfers, \.transfers)
                    kindToggle(.lowBalance, \.lowBalance)
                    kindToggle(.goal, \.goals)
                } header: {
                    SectionHeader("Waarover")
                }
                upcomingSection
            }
        }
        .task { await scheduler?.refreshAuthorization() }
    }

    private func kindToggle(_ kind: ReminderKind, _ keyPath: WritableKeyPath<ReminderSettings, Bool>) -> some View {
        Toggle(isOn: binding(keyPath)) {
            VStack(alignment: .leading, spacing: 2) {
                Text(ReminderText.kindTitle(kind))
                Text(ReminderText.kindDetail(kind))
                    .font(.footnote)
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .frame(minHeight: Theme.minTapTarget)
    }

    /// De eerstvolgende vijf meldingen, zoals ze worden ingepland.
    @ViewBuilder
    private var upcomingSection: some View {
        let upcoming = Array(store.data.reminders(now: Date(), settings: settings).prefix(5))
        Section {
            if upcoming.isEmpty {
                MonthExplanation(text: ReminderText.noneUpcoming)
            }
            ForEach(upcoming) { reminder in
                VStack(alignment: .leading, spacing: 2) {
                    Text(reminder.title)
                    Text("\(DayText.short(reminder.fireDate)) om \(ReminderText.time(hour: settings.hour, minute: settings.minute)) · \(reminder.body)")
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
                }
                .accessibilityElement(children: .combine)
            }
        } header: {
            SectionHeader(ReminderText.upcomingTitle)
        }
    }
}
