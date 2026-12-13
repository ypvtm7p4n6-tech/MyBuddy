#if os(macOS)
import SwiftUI

/// Het `Settings`-venster van de Mac (Cmd+komma, App-menu). Instellingen is daar geen tab maar een eigen venster met acht
/// panes: Account, Rekenen, Werkuren, Meldingen, Koersen, Gegevens, Indeling en Over; elke pane toont `SettingsPane(page:)`. De scene heeft de
/// gegevens van de actieve sessie nodig (`ActiveSession`); `auth` en `cloud` staan op `MyBuddyApp` en komen er expliciet in.
struct SettingsScene: Scene {
    let session: ActiveSession
    let auth: AuthStore
    let cloud: CloudAccount
    let workCalendar: WorkCalendarController
    let reminders: ReminderScheduler

    init(session: ActiveSession, auth: AuthStore, cloud: CloudAccount, workCalendar: WorkCalendarController,
         reminders: ReminderScheduler) {
        self.session = session
        self.auth = auth
        self.cloud = cloud
        self.workCalendar = workCalendar
        self.reminders = reminders
    }

    var body: some Scene {
        Settings {
            SettingsSceneContent(session: session, auth: auth, cloud: cloud)
                .environment(workCalendar)
                .environment(reminders)
        }
    }
}

/// Zonder actieve sessie (niemand is ingelogd) is er niets om in te stellen.
private struct SettingsSceneContent: View {
    let session: ActiveSession
    let auth: AuthStore
    let cloud: CloudAccount

    var body: some View {
        if let store = session.store, let router = session.router {
            SettingsPanes(router: router)
                .environment(store)
                .environment(router)
                .environment(auth)
                .environment(\.cloudAccount, cloud)
                .environment(\.syncController, session.sync)
        } else {
            ContentUnavailableView(
                "Log eerst in",
                systemImage: "person.crop.circle",
                description: Text("Instellingen zijn er zodra je bent ingelogd.")
            )
            .frame(width: 520, height: 320)
        }
    }
}

/// De acht panes. De laatst gebruikte pane wordt onthouden; een diepe link (`router.go(.settings(_))`) zet
/// `router.settingsRequest`, waarna hier de pane van die pagina opent en het verzoek wordt gewist. Is de pagina een subpagina
/// (Wachtwoord wijzigen, Account verwijderen, Back-ups van conflicten, Importoverzicht), dan krijgt de pane die subpagina als
/// `subpageRequest` en gaat hij er zelf naartoe (`SettingsPane`).
private struct SettingsPanes: View {
    let router: Router
    @AppStorage("settings.pane") private var paneRaw = SettingsPage.account.rawValue
    @State private var subpageRequest: SettingsPage?

    private var selection: Binding<SettingsPage> {
        Binding(
            get: { SettingsPage(rawValue: paneRaw)?.pane ?? SettingsPage.account },
            set: { page in paneRaw = page.rawValue }
        )
    }

    var body: some View {
        TabView(selection: selection) {
            Tab("Account", systemImage: "person.crop.circle", value: SettingsPage.account) {
                SettingsPane(page: .account, subpageRequest: $subpageRequest)
            }
            Tab("Rekenen", systemImage: "percent", value: SettingsPage.calculations) {
                SettingsPane(page: .calculations, subpageRequest: $subpageRequest)
            }
            Tab(LocalizedStringKey(SettingsPage.workHours.title), systemImage: SettingsPage.workHours.symbol, value: SettingsPage.workHours) {
                SettingsPane(page: .workHours, subpageRequest: $subpageRequest)
            }
            Tab(LocalizedStringKey(SettingsPage.notifications.title), systemImage: SettingsPage.notifications.symbol, value: SettingsPage.notifications) {
                SettingsPane(page: .notifications, subpageRequest: $subpageRequest)
            }
            Tab("Koersen", systemImage: "arrow.triangle.2.circlepath", value: SettingsPage.prices) {
                SettingsPane(page: .prices, subpageRequest: $subpageRequest)
            }
            Tab("Gegevens", systemImage: "externaldrive", value: SettingsPage.data) {
                SettingsPane(page: .data, subpageRequest: $subpageRequest)
            }
            Tab("Indeling", systemImage: "arrow.up.arrow.down", value: SettingsPage.layout) {
                SettingsPane(page: .layout, subpageRequest: $subpageRequest)
            }
            Tab("Over MyBuddy", systemImage: "info.circle", value: SettingsPage.about) {
                SettingsPane(page: .about, subpageRequest: $subpageRequest)
            }
        }
        .frame(width: 520)
        .onAppear { consumeRequest() }
        .onChange(of: router.settingsRequest) { _, _ in consumeRequest() }
    }

    private func consumeRequest() {
        guard let page = router.settingsRequest else { return }
        paneRaw = page.pane.rawValue
        subpageRequest = page.parent == nil ? nil : page
        router.settingsRequest = nil
    }
}
#endif
