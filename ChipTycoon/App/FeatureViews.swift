import SwiftUI

// MARK: - Onderzoeksvelden (in het scherm Onderzoek)

struct FieldsCard: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        let g = store.g
        Card("Onderzoeksvelden (niveau 0–100)", icon: "chart.bar.xaxis") {
            Text("Hoe hoger het niveau, hoe goedkoper alles in dat vakgebied (tot −50% op niveau 100). Afgerond onderzoek geeft er ook punten bij. Maximum in \(Int(g.year)): \(g.fieldCap).")
                .font(.caption).foregroundStyle(.secondary)
            ForEach(fieldSpecs) { f in
                let lvl = g.fieldLevelOf(f.id)
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Label(f.name, systemImage: f.icon).font(.subheadline.weight(.semibold))
                        Spacer()
                        Text("\(lvl) · \(pct(1 - g.fieldMult(f.id))) korting").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }
                    MeterBar(value: Double(lvl) / 100)
                    Text(f.effect).font(.caption2).foregroundStyle(.secondary)
                    HStack {
                        ForEach([1, 5, 10], id: \.self) { n in
                            Button("+\(n) · \(money(g.fieldInvestCost(f.id, levels: n)))") {
                                store.perform { $0.investField(f.id, levels: n) }
                            }
                            .buttonStyle(.bordered).controlSize(.small)
                            .disabled(lvl >= g.fieldCap)
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }
}

// MARK: - Opdrachten

struct ContractsView: View {
    @Environment(GameStore.self) private var store
    @State private var designFor: Int?

    var body: some View {
        let g = store.g
        ScrollView {
            VStack(spacing: 14) {
                Card("Klantopdrachten", icon: "doc.text.magnifyingglass") {
                    Text("Bedrijven vragen chips op maat: met eisen aan snelheid, warmte, betrouwbaarheid en compatibiliteit. Je ontwerpt een sample; voldoet het niet, dan keurt de klant het af (één herkansing). Goedgekeurd: je krijgt de ontwikkelvergoeding en een vaste afname tegen een vaste prijs.")
                        .font(.caption).foregroundStyle(.secondary)
                    Text("Een sterker merk levert meer aanvragen op.").font(.caption2).foregroundStyle(.secondary)
                }
                let offers = g.contracts.filter { $0.status == .offered }
                let open = g.contracts.filter { $0.status == .accepted || $0.status == .active }
                let done = g.contracts.filter { [.failed, .completed].contains($0.status) }.suffix(8)
                if offers.isEmpty && open.isEmpty {
                    Card { Text("Nog geen aanvragen. Wacht even of verbeter je merk (marketing).").foregroundStyle(.secondary) }
                }
                ForEach(offers) { c in contractCard(g, c) }
                ForEach(open) { c in contractCard(g, c) }
                if !done.isEmpty {
                    Card("Afgerond", icon: "archivebox") {
                        ForEach(Array(done)) { c in
                            Row(label: "\(c.client) · \(segmentById[c.seg]?.name ?? c.seg)",
                                value: c.status == .completed ? "Voltooid · \(money(c.earned))" : "Mislukt",
                                color: c.status == .completed ? Theme.good : Theme.bad)
                        }
                    }
                }
            }
            .padding(14)
        }
        .sheet(item: Binding(get: { designFor.map { IdBox(id: $0) } }, set: { designFor = $0?.id })) { box in
            DesignerView(forContract: box.id).environment(store)
        }
    }

    @ViewBuilder
    private func contractCard(_ g: GameState, _ c: Contract) -> some View {
        let s = segmentById[c.seg]!
        let ref = referencePerf(s, g.year)
        Card("\(c.client) · \(s.name)", icon: s.icon) {
            HStack {
                switch c.status {
                case .offered: Pill(text: "Aanbod · vervalt over \(max(0, c.expiresT - g.t)) mnd", color: .blue)
                case .accepted: Pill(text: "Sample nodig · deadline over \(max(0, c.deadlineT - g.t)) mnd", color: Theme.warn)
                case .active: Pill(text: "Levering loopt · nog \(max(0, c.endT - g.t)) mnd", color: Theme.good)
                default: EmptyView()
                }
                if c.attempts > 0 { Pill(text: "Herkansing", color: Theme.bad) }
            }
            Row(label: "Snelheid", value: "minimaal \(nl(c.perfReq / ref, 2))× marktgemiddelde")
            Row(label: "Warmte", value: "maximaal \(watts(c.maxPower))")
            Row(label: "Betrouwbaarheid", value: "minimaal \(pct(c.minRel, 1))")
            Row(label: "Compatibiliteit", value: "architectuur ≥ \(archTable[c.minArch].name)" + (c.minEco > 0 ? ", softwareniveau \(c.minEco)" : ""))
            if let f = c.feature { Row(label: "Vereist", value: researchById[f]?.name ?? f) }
            Divider()
            Row(label: "Afname", value: "\(count(c.qty)) stuks per maand, \(c.duration) maanden")
            Row(label: "Prijs per chip", value: money(c.price))
            Row(label: "Ontwikkelvergoeding", value: money(c.nre))
            Row(label: "Totale waarde", value: money(c.qty * c.price * Double(c.duration) + c.nre), color: Theme.good)
            if !c.report.isEmpty {
                ForEach(c.report, id: \.self) { Label($0, systemImage: "xmark.octagon").font(.caption).foregroundStyle(Theme.bad) }
            }
            switch c.status {
            case .offered:
                HStack {
                    Button("Aannemen") { store.perform { $0.acceptContract(c.id) } }.buttonStyle(.borderedProminent)
                    Button("Afwijzen") { store.perform { g in g.declineContract(c.id); return nil } }.buttonStyle(.bordered)
                }
            case .accepted:
                let busy = g.products.contains { $0.contractId == c.id && $0.status == .dev }
                Button(busy ? "Sample in ontwikkeling…" : "Sample ontwerpen") { designFor = c.id }
                    .buttonStyle(.borderedProminent).disabled(busy)
            case .active:
                if let p = g.products.first(where: { $0.id == c.productId }) {
                    Row(label: "Geleverd vorige maand", value: "\(count(p.units)) van \(count(c.qty))", color: p.units < c.qty * 0.8 ? Theme.warn : .primary)
                }
                Row(label: "Verdiend", value: money(c.earned))
            default: EmptyView()
            }
        }
    }
}

struct IdBox: Identifiable { let id: Int }

// MARK: - Apparatuur

struct EquipmentView: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        let g = store.g
        ScrollView {
            VStack(spacing: 14) {
                Card("Lithografiescanners (fabcapaciteit)", icon: "viewfinder") {
                    Text("Een scanner bepaalt hoeveel wafers je fab per maand kan belichten. De uitbreiding is inclusief ets-, depositie- en cleanroomapparatuur (circa 4× de scanner). Levertijd 12 maanden. Ter vergelijking: een High-NA EUV-scanner kost in het echt circa $380 mln.")
                        .font(.caption).foregroundStyle(.secondary)
                    Row(label: "Fab", value: "\(nl(g.fab.k, 1))k wafers/maand op \(nodeTable[g.fab.tech].name)")
                    Row(label: "Eén scanner", value: "\(money(g.scannerPrice)) · +\(nl(g.scannerK * 1000, 0)) wafers/maand")
                    Row(label: "Complete uitbreiding per scanner", value: money(g.scannerBundlePrice))
                    ForEach([1, 4, 10], id: \.self) { n in
                        ActionButton(title: "\(n) scanner\(n == 1 ? "" : "s") bestellen" + (n > 1 ? " (−\(pct(1 - bulkFactor(n))))" : ""),
                                     detail: money(g.scannerTotal(n)), disabledReason: nil) {
                            store.perform { $0.buyScanners(n) }
                        }
                    }
                }
                LazyVGrid(columns: grid3, spacing: 12) {
                    ForEach(toolSpecs) { t in toolCard(g, t) }
                }
            }
            .padding(14)
        }
    }

    @ViewBuilder
    private func toolCard(_ g: GameState, _ t: ToolSpec) -> some View {
        let n = g.toolCount(t.id)
        let reason = g.toolUnavailable(t)
        Card(t.name, icon: t.icon) {
            Text(t.effect).font(.subheadline)
            Text(t.real).font(.caption2).foregroundStyle(.secondary)
            HStack {
                Pill(text: "\(n) van \(t.maxOwned)", color: n > 0 ? Theme.accent : .gray)
                Pill(text: "\(fieldById[t.field]?.name ?? t.field) \(g.fieldLevelOf(t.field))", color: .purple)
            }
            Row(label: "Prijs per stuk", value: money(g.toolUnitPrice(t)))
            if g.toolUnitPrice(t) < g.toolBasePrice(t) * 0.999 {
                Row(label: "Zonder onderzoekskorting", value: money(g.toolBasePrice(t)), color: .secondary)
            }
            ForEach([1, 5], id: \.self) { k in
                ActionButton(title: "Koop \(k)" + (k > 1 ? " (−\(pct(1 - bulkFactor(k))))" : ""), detail: money(g.toolTotalPrice(t, k)), disabledReason: reason) {
                    store.perform { $0.buyTool(t.id, count: k) }
                }
            }
        }
    }
}

// MARK: - Software & AI

struct SoftwareView: View {
    @Environment(GameStore.self) private var store
    @State private var kind: SwKind = .os
    @State private var license: SwLicense = .licensed
    @State private var name = ""

    var body: some View {
        let g = store.g
        ScrollView {
            VStack(spacing: 14) {
                Card("Software & AI", icon: "brain.head.profile") {
                    Text("Software maakt je chips aantrekkelijker (ecosysteem) en kan zelf geld opleveren. Kies per project: alleen voor je eigen apparaten, in licentie aan andere bedrijven, open source of als cloudabonnement.")
                        .font(.caption).foregroundStyle(.secondary)
                    Row(label: "Projecten", value: "\(g.software.count) van \(g.softwareSlots) (software-sectie niveau \(g.level("software")))")
                    Row(label: "Omzet per maand", value: money(g.software.reduce(0) { $0 + $1.revenue }))
                }
                Card("Nieuw project", icon: "plus.square") {
                    Picker("Soort", selection: $kind) { ForEach(SwKind.allCases) { Text($0.title).tag($0) } }
                    Picker("Model", selection: $license) { ForEach(SwLicense.allCases) { Text($0.title).tag($0) } }
                    Text(license.blurb).font(.caption).foregroundStyle(.secondary)
                    TextField("Naam (optioneel)", text: $name).textFieldStyle(.roundedBorder)
                    ActionButton(title: "Start project", detail: money(g.softwareStartCost(kind)), disabledReason: g.softwareUnavailable(kind)) {
                        let k = kind, l = license, n = name
                        if store.perform({ $0.startSoftware(kind: k, name: n, license: l) }) { name = "" }
                    }
                }
                ForEach(g.software) { p in projectCard(g, p) }
            }
            .padding(14)
        }
    }

    @ViewBuilder
    private func projectCard(_ g: GameState, _ p: SoftwareProject) -> some View {
        Card(p.name, icon: p.kind == .aiModel ? "brain" : "chevron.left.forwardslash.chevron.right") {
            HStack { Pill(text: p.kind.title); Pill(text: p.license.title, color: .purple) }
            HStack { Text("Kwaliteit").font(.caption); MeterBar(value: p.quality / 100); Text(nl(p.quality, 0)).font(.caption.monospacedDigit()) }
            Row(label: "Teams", value: "\(p.team) · \(money(g.softwareTeamCost(p))) per maand")
            Stepper("Ontwikkelteams: \(p.team)", value: Binding(get: { p.team }, set: { v in store.perform { g in g.setSoftwareTeam(p.id, v); return nil } }), in: 0...3)
            Picker("Model", selection: Binding(get: { p.license }, set: { v in store.perform { $0.setSoftwareLicense(p.id, v) } })) {
                ForEach(SwLicense.allCases) { Text($0.title).tag($0) }
            }
            if p.revenue > 0 { Row(label: "Omzet vorige maand", value: money(p.revenue), color: Theme.good) }
            Button("Stoppen", role: .destructive) { store.perform { g in g.stopSoftware(p.id); return nil } }.buttonStyle(.bordered)
        }
    }
}

// MARK: - Prijslijst

struct PriceListView: View {
    @Environment(GameStore.self) private var store
    @State private var search = ""
    @State private var onlyAvailable = false

    var body: some View {
        let g = store.g
        let list = g.priceList().filter {
            (search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) || $0.category.localizedCaseInsensitiveContains(search))
                && (!onlyAvailable || $0.available)
        }
        let cats = list.reduce(into: [String]()) { if !$0.contains($1.category) { $0.append($1.category) } }
        ScrollView {
            VStack(spacing: 14) {
                Card("Prijslijst", icon: "tag") {
                    Text("Alles wat je kunt kopen, met de prijs van nu. Doorgestreept: de prijs zonder korting door je onderzoeksniveaus. Bij meerdere stuks in één keer krijg je staffelkorting.")
                        .font(.caption).foregroundStyle(.secondary)
                    TextField("Zoeken", text: $search).textFieldStyle(.roundedBorder)
                    Toggle("Alleen wat nu kan", isOn: $onlyAvailable)
                    Row(label: "Beschikbaar geld", value: money(g.available(0)))
                }
                ForEach(cats, id: \.self) { cat in
                    Card(cat) {
                        ForEach(list.filter { $0.category == cat }) { e in
                            HStack(alignment: .firstTextBaseline) {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(e.name).font(.subheadline).foregroundStyle(e.available ? .primary : .secondary)
                                    if !e.note.isEmpty { Text(e.note).font(.caption2).foregroundStyle(.secondary) }
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 1) {
                                    Text(money(e.price)).font(.subheadline.monospacedDigit().weight(.semibold))
                                        .foregroundStyle(e.price > g.available(0) ? Theme.bad : .primary)
                                    if e.base > e.price * 1.001 {
                                        Text(money(e.base)).font(.caption2.monospacedDigit()).strikethrough().foregroundStyle(.secondary)
                                    }
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
            .padding(14)
        }
    }
}
