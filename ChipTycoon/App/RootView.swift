import SwiftUI

enum NavSection: String, CaseIterable, Identifiable {
    case overview, products, contracts, research, fab, equipment, divisions, software, company, market, timeline, finance, prices, news
    var id: String { rawValue }
    var title: String {
        switch self {
        case .overview: return "Overzicht"
        case .products: return "Chips"
        case .research: return "Onderzoek"
        case .fab: return "Fab & productie"
        case .divisions: return "Secties"
        case .company: return "Bedrijf"
        case .market: return "Markten"
        case .timeline: return "Tijdlijn"
        case .finance: return "Financiën"
        case .news: return "Nieuws"
        case .contracts: return "Opdrachten"
        case .equipment: return "Apparatuur"
        case .software: return "Software & AI"
        case .prices: return "Prijzen"
        }
    }
    var icon: String {
        switch self {
        case .overview: return "gauge.with.dots.needle.67percent"
        case .products: return "cpu"
        case .research: return "flask"
        case .fab: return "building.2.crop.circle"
        case .divisions: return "square.grid.3x3"
        case .company: return "briefcase"
        case .market: return "chart.pie"
        case .timeline: return "clock.arrow.circlepath"
        case .finance: return "eurosign.circle"
        case .news: return "newspaper"
        case .contracts: return "doc.text.magnifyingglass"
        case .equipment: return "wrench.adjustable"
        case .software: return "brain.head.profile"
        case .prices: return "tag"
        }
    }
    @ViewBuilder var destination: some View {
        switch self {
        case .overview: OverviewView()
        case .products: ProductsView()
        case .research: ResearchView()
        case .fab: FabView()
        case .divisions: DivisionsView()
        case .company: CompanyView()
        case .market: MarketView()
        case .timeline: TimelineScreen()
        case .finance: FinanceView()
        case .news: NewsView()
        case .contracts: ContractsView()
        case .equipment: EquipmentView()
        case .software: SoftwareView()
        case .prices: PriceListView()
        }
    }
}

struct RootView: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        ZStack {
            if store.game == nil {
                NewGameView()
            } else {
                MainView()
            }
            if let toast = store.toast {
                VStack {
                    Spacer()
                    Text(toast)
                        .font(.subheadline)
                        .padding(.horizontal, 16).padding(.vertical, 10)
                        .background(Capsule().fill(Color.black.opacity(0.85)))
                        .foregroundStyle(.white)
                        .padding(.bottom, 24)
                }
                .transition(.opacity)
                .allowsHitTesting(false)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: store.toast)
    }
}

struct MainView: View {
    @Environment(GameStore.self) private var store
    @State private var selection: NavSection? = GameStore.argument("-ct-section").flatMap { NavSection(rawValue: $0) } ?? .overview
    @State private var tab = Int(GameStore.argument("-ct-tab") ?? "0") ?? 0
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    #endif

    var body: some View {
        Group {
            #if os(iOS)
            if sizeClass == .compact { compactLayout } else { splitLayout }
            #else
            splitLayout
            #endif
        }
        .sheet(isPresented: Binding(get: { store.g.pending != nil }, set: { _ in })) {
            PendingEventView().interactiveDismissDisabled()
        }
        .sheet(isPresented: Binding(get: { store.g.over != nil }, set: { _ in })) {
            GameOverView().interactiveDismissDisabled()
        }
        .sheet(isPresented: Binding(get: { store.g.finished && store.g.over == nil && !store.dismissedFinish }, set: { _ in })) {
            FinishedView()
        }
    }

    private var splitLayout: some View {
        NavigationSplitView {
            List(NavSection.allCases, selection: $selection) { sec in
                Label(sec.title, systemImage: sec.icon).tag(sec)
            }
            .navigationTitle("Chip Tycoon")
            #if os(macOS)
            .navigationSplitViewColumnWidth(min: 170, ideal: 190)
            #endif
        } detail: {
            VStack(spacing: 0) {
                HUDView()
                Divider()
                (selection ?? .overview).destination
            }
        }
    }

    #if os(iOS)
    private var compactLayout: some View {
        TabView(selection: $tab) {
            ForEach(Array([NavSection.overview, .products, .research, .company].enumerated()), id: \.offset) { i, sec in
                NavigationStack {
                    VStack(spacing: 0) { HUDView(); Divider(); sec.destination }
                        .toolbar(.hidden, for: .navigationBar)
                }
                .tabItem { Label(sec.title, systemImage: sec.icon) }
                .tag(i)
            }
            NavigationStack {
                List {
                    ForEach([NavSection.contracts, .fab, .equipment, .divisions, .software, .prices, .market, .timeline, .finance, .news]) { sec in
                        NavigationLink {
                            VStack(spacing: 0) { HUDView(); Divider(); sec.destination }
                                .navigationBarTitleDisplayMode(.inline)
                                .navigationTitle(sec.title)
                        } label: { Label(sec.title, systemImage: sec.icon) }
                    }
                    Section {
                        Button("Opslaan") { store.save(); store.showToast("Opgeslagen.") }
                        Button("Nieuw spel", role: .destructive) { store.game = nil; store.speed = 0 }
                    }
                }
                .navigationTitle("Meer")
            }
            .tabItem { Label("Meer", systemImage: "ellipsis.circle") }
            .tag(4)
        }
    }
    #endif
}

/// Balk bovenin: datum, geld, tijdsbesturing.
struct HUDView: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        @Bindable var store = store
        let g = store.g
        VStack(spacing: 6) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(dateText(g.t)).font(.headline.monospacedDigit())
                    Text(g.companyName).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 4)
                hudStat("Geld", money(g.totalCash), g.totalCash < 0 ? Theme.bad : .primary)
                hudStat("Winst/mnd", money(g.mProfit), g.mProfit < 0 ? Theme.bad : Theme.good)
                hudStat("Waarde", money(g.netWorth), .primary)
            }
            HStack {
                Picker("Tijd", selection: Binding(get: { store.speed }, set: { store.setSpeed($0) })) {
                    ForEach(g.tempo.speeds, id: \.self) { s in
                        if s == 0 {
                            Label("Pauze", systemImage: "pause.fill").tag(0)
                        } else if g.tempo == .marathon {
                            Text(s == 1 ? "▶ Normaal" : "▶▶ 2×").tag(s)
                        } else {
                            Text("\(s)×").tag(s)
                        }
                    }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: g.tempo == .marathon ? 300 : 280)
                Spacer()
                if g.tempo == .marathon {
                    Text(store.remainingRealTime).font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                }
                ProgressView(value: min(1, max(0, (g.year - startYear) / (endYear - startYear))))
                    .frame(width: 70)
                    .tint(Theme.accent)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
    }

    private func hudStat(_ label: String, _ value: String, _ color: Color) -> some View {
        VStack(alignment: .trailing, spacing: 0) {
            Text(label).font(.caption2).foregroundStyle(.secondary)
            Text(value).font(.subheadline.weight(.semibold).monospacedDigit()).foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.6)
        }
    }
}

struct PendingEventView: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        let p = store.g.pending
        VStack(alignment: .leading, spacing: 14) {
            Label(p?.title ?? "Gebeurtenis", systemImage: "exclamationmark.bubble").font(.title2.bold())
            Text(p?.text ?? "").fixedSize(horizontal: false, vertical: true)
            ForEach(Array((p?.options ?? []).enumerated()), id: \.offset) { i, label in
                Button {
                    store.perform { g in g.resolvePending(i); return nil }
                } label: {
                    Text(label).frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }
            Spacer(minLength: 0)
        }
        .padding(24)
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 280)
        #endif
    }
}

struct GameOverView: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "xmark.octagon.fill").font(.system(size: 48)).foregroundStyle(Theme.bad)
            Text("Game over").font(.largeTitle.bold())
            Text(store.g.over ?? "").multilineTextAlignment(.center)
            Text("\(dateText(store.g.t)) · eindwaarde \(money(store.g.netWorth))").foregroundStyle(.secondary)
            Button("Nieuw spel") { store.game = nil; store.speed = 0 }
                .buttonStyle(.borderedProminent)
        }
        .padding(30)
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 300)
        #endif
    }
}

struct FinishedView: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        let g = store.g
        VStack(spacing: 14) {
            Image(systemName: "trophy.fill").font(.system(size: 48)).foregroundStyle(.yellow)
            Text("2040: je bent er!").font(.largeTitle.bold())
            Text("\(g.companyName) overleefde zeventig jaar chipgeschiedenis.").multilineTextAlignment(.center)
            VStack(spacing: 6) {
                Row(label: "Netto vermogen", value: money(g.netWorth))
                Row(label: "Jaaromzet", value: money(g.mRev * 12))
                Row(label: "Producten gelanceerd", value: "\(g.products.count)")
                Row(label: "Rechtsvorm", value: g.root.legal.title)
                Row(label: "Bedrijven", value: "\(g.entities.count)")
            }
            .frame(maxWidth: 360)
            HStack {
                Button("Doorspelen") { store.dismissedFinish = true }.buttonStyle(.borderedProminent)
                Button("Nieuw spel") { store.game = nil; store.speed = 0 }.buttonStyle(.bordered)
            }
        }
        .padding(30)
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 360)
        #endif
    }
}
