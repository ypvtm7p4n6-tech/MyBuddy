import SwiftUI

/// De schil van de app: een native tabbalk met een eigen navigatiepad per tab (`Router.paths`).
/// Drie tabs op iPhone, iPad en Mac: Home, Bibliotheek en Zoeken (de zoektab staat los); op iPad en Mac staat in de zijbalk
/// daaronder de sectie Bibliotheek met Maandoverzicht, Spaarpotten, Beleggingen en Doelen (`AppTab.sidebarItems`). iPhone: tabbalk onderin (op iOS 26 als
/// glas boven de inhoud, krimpt bij omlaag scrollen). iPad en Mac: de tabbalk wordt een zijbalk met dezelfde drie items.
/// Instellingen is geen tab: de profielknop op de tabwortels opent de pagina Instellingen (iPhone en iPad), op de Mac staat
/// Instellingen in het `Settings`-venster (zie `SettingsScene`). De titels en symbolen van de tabs zijn gelijk aan
/// `AppTab.title` en `AppTab.symbol`.
struct RootView: View {
    @Environment(AppStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.scenePhase) private var scenePhase
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif
    /// De agenda voor de uren van je salaris (nil in previews zonder agenda).
    @Environment(WorkCalendarController.self) private var workCalendar: WorkCalendarController?
    /// De meldingen van dit apparaat (nil in previews).
    @Environment(ReminderScheduler.self) private var reminders: ReminderScheduler?
    /// Een tik op een melding: de pagina waar ze over gaat.
    private let notificationRouter = NotificationRouter.shared
    #if os(macOS)
    @Environment(\.openSettings) private var openSettings
    #endif

    var body: some View {
        @Bindable var router = router
        tabs
            .sheet(item: $router.orderPage) { page in BlockOrderSheet(page: page) }
            .task { await store.refreshPrices() }
            // De uren uit je agenda: toestemming lezen (zonder te vragen) en zo nodig de diensten ophalen.
            .task { await refreshWorkCalendar() }
            // Zolang de app open staat, gaat de klok bij: een nieuwe dag of een betaaldag verandert de "nu"-saldi.
            .task(id: scenePhase) { await keepClockFresh() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {
                    store.refreshClock()
                    Task { await store.refreshPrices() }
                    // Terug uit Instellingen van het systeem kan de toegang veranderd zijn; een nieuwe dag vraagt nieuwe diensten.
                    Task { await refreshWorkCalendar() }
                    Task {
                        await reminders?.refreshAuthorization()
                        await reminders?.reschedule(data: store.data)
                    }
                }
            }
            // Een tik op een melding opent de pagina waar ze over gaat, ook als de app er net voor opstartte.
            .onChange(of: notificationRouter.pending) { _, _ in openNotificationTarget() }
            .onAppear { openNotificationTarget() }
            // Meldingen volgen je gegevens: kort na een wijziging (een reeks wijzigingen telt één keer) worden ze opnieuw ingepland.
            .task(id: store.data) {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard !Task.isCancelled else { return }
                await reminders?.reschedule(data: store.data)
            }
            // Verandert er iets in de agenda, dan worden de diensten kort daarna opnieuw gelezen (een reeks wijzigingen telt één keer).
            .task(id: workCalendar?.changeCount ?? 0) {
                guard (workCalendar?.changeCount ?? 0) > 0, store.data.usesCalendarHours else { return }
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                guard !Task.isCancelled else { return }
                await workCalendar?.refresh(into: store, force: true)
            }
            // Begint er een nieuwe maand terwijl de app openstaat, dan schuiven de maandpagina's mee, maar alleen
            // als je niet zelf naar een andere maand was gebladerd.
            .onChange(of: store.now) { old, new in
                if router.focusMonth == old { router.resetFocus(to: new) }
            }
            #if os(macOS)
            // Een diepe link naar Instellingen opent op de Mac het Settings-venster; dat venster wist het verzoek.
            .onChange(of: router.settingsRequest) { _, request in
                if request != nil { openSettings() }
            }
            .onAppear {
                if router.settingsRequest != nil { openSettings() }
            }
            #endif
    }

    // MARK: Tabs

    /// De selectie van de tabbalk. Tik je op de tab waar je al op zit, dan ga je terug naar de wortel van die tab;
    /// een andere tab laat zijn eigen pad zoals het was.
    private var selection: Binding<AppTab> {
        Binding(
            get: { router.tab },
            set: { newTab in
                if newTab == router.tab {
                    router.popToRoot(newTab)
                } else {
                    router.select(newTab)
                }
            }
        )
    }

    private var tabs: some View {
        withMinimizingTabBar(tabView)
    }

    /// iPad (normale breedte) en Mac: de Bibliotheek is een sectie, zoals in de zijbalk van Apple TV en Apple Muziek: in de zijbalk
    /// de kop Bibliotheek met "Alle pagina's" en de vier onderdelen eronder, in de tabbalk bovenaan één item "Bibliotheek". iPhone
    /// (en een smal iPad-venster): drie gewone tabs.
    private var usesLibrarySection: Bool {
        #if os(iOS)
        return horizontalSizeClass == .regular
        #else
        return true
        #endif
    }

    private var tabView: some View {
        TabView(selection: selection) {
            Tab(LocalizedStringKey(AppTab.home.title), systemImage: AppTab.home.symbol, value: AppTab.home) {
                TabRoot(.home)
            }
            if usesLibrarySection {
                TabSection(LocalizedStringKey(AppTab.library.title)) {
                    Tab("Alle pagina's", systemImage: AppTab.library.symbol, value: AppTab.library) {
                        TabRoot(.library)
                    }
                    ForEach(AppTab.sidebarItems) { item in
                        Tab(LocalizedStringKey(item.title), systemImage: item.symbol, value: item) {
                            TabRoot(item)
                        }
                    }
                }
            } else {
                Tab(LocalizedStringKey(AppTab.library.title), systemImage: AppTab.library.symbol, value: AppTab.library) {
                    TabRoot(.library)
                }
            }
            Tab(value: AppTab.search, role: .search) {
                TabRoot(.search)
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        // Wordt het venster smal terwijl een onderdeel uit de zijbalk open is, dan ga je naar de Bibliotheek (die tab bestaat dan wel).
        .onChange(of: usesLibrarySection) { _, regular in
            if !regular, router.tab.rootDestination != nil { router.select(.library) }
        }
    }

    /// Op iOS 26 krijgt de tabbalk de balk "Nog te verdelen" erboven (`MonthAccessory`) en schuift hij weg als je omlaag scrolt (op de Mac niet: die waarde bestaat daar niet). Eerdere versies laten alles zoals het is.
    @ViewBuilder
    private func withMinimizingTabBar<Content: View>(_ content: Content) -> some View {
        #if os(iOS)
        if #available(iOS 26.0, macOS 26.0, *) {
            // De balk boven de tabbalk, zoals de mini-speler van Apple Muziek: het systeem tekent hem en past hem aan bij een
            // nieuwe iOS-versie; bij scrollen schuift hij naast de gekrompen tabbalk.
            content
                .tabBarMinimizeBehavior(.onScrollDown)
                .tabViewBottomAccessory { MonthAccessory() }
        } else {
            content
        }
        #else
        // `.onScrollDown` bestaat alleen op iOS en iPadOS.
        content
        #endif
    }

    // MARK: Meldingen

    private func openNotificationTarget() {
        guard let destination = notificationRouter.pending else { return }
        notificationRouter.pending = nil
        router.showCurrentMonth(store.now)
        router.go(destination)
    }

    // MARK: Agenda

    private func refreshWorkCalendar() async {
        guard let workCalendar else { return }
        await workCalendar.prepare()
        await workCalendar.refresh(into: store)
    }

    // MARK: Klok

    /// Controleert elke minuut of er een nieuwe dag of maand is (alleen terwijl de app actief is).
    /// Het eerste moment na het actief worden regelt `onChange(of: scenePhase)`.
    private func keepClockFresh() async {
        guard scenePhase == .active else { return }
        while !Task.isCancelled {
            do {
                try await Task.sleep(nanoseconds: 60_000_000_000)
            } catch {
                return
            }
            store.refreshClock()
        }
    }
}
