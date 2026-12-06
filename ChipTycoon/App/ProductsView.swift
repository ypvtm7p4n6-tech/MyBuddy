import SwiftUI

struct ProductsView: View {
    @Environment(GameStore.self) private var store
    @State private var showDesigner = false
    @State private var showRetired = false

    var body: some View {
        let g = store.g
        let dev = g.products.filter { $0.status == .dev }
        let sale = g.products.filter { $0.status == .sale }.sorted { $0.revenue > $1.revenue }
        let old = g.products.filter { $0.status == .retired }
        ScrollView {
            VStack(spacing: 14) {
                HStack {
                    VStack(alignment: .leading) {
                        Text("Ontwerpteams: \(dev.count) van \(g.devSlots) bezet").font(.subheadline)
                        Text("Elk nieuw ontwerp kost geld en tijd, maar verouderde chips verliezen marktaandeel.").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button { showDesigner = true } label: { Label("Nieuw ontwerp", systemImage: "plus") }
                        .buttonStyle(.borderedProminent)
                }
                if !dev.isEmpty {
                    Card("In ontwikkeling", icon: "hammer") {
                        ForEach(dev) { p in
                            let s = segmentById[p.seg]!
                            VStack(alignment: .leading, spacing: 4) {
                                HStack { Label(p.name, systemImage: s.icon); Spacer(); Text("nog \(p.devLeft) mnd").foregroundStyle(.secondary) }
                                Text("\(s.name) · \(nodeTable[p.node].name) · \(p.cores) kern\(p.cores == 1 ? "" : "en")").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                ForEach(sale) { p in ProductCard(product: p) }
                if sale.isEmpty && dev.isEmpty {
                    Card { Text("Je hebt geen producten in de markt. Start een ontwerp!").foregroundStyle(.secondary) }
                }
                if !old.isEmpty {
                    DisclosureGroup("Gepensioneerd (\(old.count))", isExpanded: $showRetired) {
                        ForEach(old) { p in
                            Row(label: p.name, value: "\(count(p.totalUnits)) stuks · \(money(p.totalRevenue))")
                        }
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Theme.cardFill))
                }
            }
            .padding(14)
        }
        .sheet(isPresented: $showDesigner) { DesignerView() }
    }
}

struct ProductCard: View {
    @Environment(GameStore.self) private var store
    let product: Product

    var body: some View {
        let g = store.g
        let p = g.products.first { $0.id == product.id } ?? product
        let s = segmentById[p.seg]!
        let ref = referencePerf(s, g.year)
        Card {
            HStack {
                Label(p.name, systemImage: s.icon).font(.headline)
                Spacer()
                Pill(text: p.mode, color: p.mode.hasPrefix("Niet") || p.mode.hasPrefix("Geen") ? Theme.bad : Theme.accent)
            }
            Text("\(s.name) · \(nodeTable[p.node].name) · \(archTable[p.arch].name) · \(p.cores) kern\(p.cores == 1 ? "" : "en") · \(ghzText(nodeTable[p.node].fmax * p.clock))")
                .font(.caption).foregroundStyle(.secondary)
            LazyVGrid(columns: grid2, spacing: 6) {
                Row(label: "Prestaties", value: "\(nl(p.perf / ref, 2))× markt")
                Row(label: "Vermogen", value: "\(watts(p.power)) / \(watts(segPower(s, g.year)))")
                Row(label: "Chipoppervlak", value: "\(nl(p.area, 0)) mm²")
                Row(label: "Betrouwbaarheid", value: pct(p.rel, 1))
                Row(label: "Verkocht/mnd", value: count(p.units))
                Row(label: "Omzet/mnd", value: money(p.revenue))
                Row(label: "Winst/mnd", value: money(p.profit), color: p.profit < 0 ? Theme.bad : Theme.good)
                Row(label: "Marktscore", value: nl(p.score, 2), color: p.score < 0 ? Theme.warn : Theme.good)
            }
            HStack {
                Text("Aandeel").font(.caption).foregroundStyle(.secondary)
                MeterBar(value: p.share * 2)
                Text(pct(p.share)).font(.caption.monospacedDigit())
            }
            Divider()
            HStack {
                Text("Prijs \(money(p.price))").font(.subheadline.weight(.semibold))
                Text("(markt \(money(segPrice(s, g.year))))").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Toggle("Auto", isOn: Binding(get: { p.autoPrice }, set: { v in store.perform { $0.setAutoPrice(p.id, v); return nil } }))
                    .toggleStyle(.switch).fixedSize()
            }
            if !p.autoPrice {
                HStack {
                    ForEach([("−10%", 0.9), ("−1%", 0.99), ("+1%", 1.01), ("+10%", 1.1)], id: \.0) { b in
                        Button(b.0) { store.perform { $0.setPrice(p.id, p.price * b.1); return nil } }.buttonStyle(.bordered)
                    }
                }
            }
            HStack {
                Spacer()
                Button("Uit de handel nemen", role: .destructive) { store.perform { $0.retire(p.id); return nil } }
                    .buttonStyle(.borderless).font(.caption)
            }
        }
    }
}

struct DesignerView: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    var forContract: Int? = nil
    init(forContract: Int? = nil) { self.forContract = forContract }

    @State private var segId = "pc"
    @State private var node = 0
    @State private var arch = 0
    @State private var coresExp = 0
    @State private var clock = 0.8
    @State private var cache = 0
    @State private var accel = 0.0
    @State private var test = 1
    @State private var name = ""
    @State private var ready = false

    private var seg: Segment { segmentById[segId] ?? segments[0] }
    private func coreOptions(_ T: Tech) -> [Int] {
        var o: [Int] = []; var c = 1
        while c <= T.cores { o.append(c); c *= 2 }
        return o
    }
    private func cfg(_ T: Tech) -> DesignCfg {
        let opts = coreOptions(T)
        let cores = opts[min(coresExp, opts.count - 1)]
        return DesignCfg(node: node, arch: arch, cores: cores, clock: clock, cache: cache, accel: accel)
    }
    private func applyBest() {
        let (c, _) = store.g.bestDesign(seg: seg)
        node = c.node; arch = c.arch; clock = c.clock; cache = c.cache; accel = c.accel
        coresExp = Int(log2(Double(max(1, c.cores))).rounded())
    }

    var body: some View {
        let g = store.g
        let T = g.tech
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    if let c = contract(g) { contractCard(g, T, c) }
                    Card("Markt", icon: seg.icon) {
                        Picker("Segment", selection: $segId) {
                            ForEach(g.researchedSegments) { Text($0.name).tag($0.id) }
                        }
                        Text(seg.blurb).font(.caption).foregroundStyle(.secondary)
                        TextField("Naam (optioneel)", text: $name).textFieldStyle(.roundedBorder)
                    }
                    Card("Ontwerp", icon: "slider.horizontal.3") {
                        Picker("Procesnode", selection: $node) {
                            ForEach(0...T.node, id: \.self) { Text(nodeTable[$0].name).tag($0) }
                        }
                        Picker("Architectuur", selection: $arch) {
                            ForEach(0...T.arch, id: \.self) { Text(archTable[$0].name).tag($0) }
                        }
                        Picker("Kernen", selection: $coresExp) {
                            ForEach(Array(coreOptions(T).enumerated()), id: \.offset) { Text("\($0.element)").tag($0.offset) }
                        }
                        VStack(alignment: .leading) {
                            Text("Klok: \(pct(clock)) van het maximum (\(ghzText(nodeTable[node].fmax * clock)))").font(.subheadline)
                            Slider(value: $clock, in: 0.25...1.0, step: 0.05)
                        }
                        if T.cache > 0 {
                            Stepper("Cache-niveau: \(cache)", value: $cache, in: 0...T.cache)
                        }
                        if T.accel > 0 {
                            VStack(alignment: .leading) {
                                Text("Integratie (GPU/NPU/modem): \(pct(accel))").font(.subheadline)
                                Slider(value: $accel, in: 0...max(T.accel, 0.01), step: 0.05)
                            }
                        }
                        Picker("Testfase", selection: $test) {
                            Text("Haastig").tag(0); Text("Normaal").tag(1); Text("Grondig").tag(2)
                        }.pickerStyle(.segmented)
                        Button("Beste ontwerp voor deze markt") { applyBest() }.buttonStyle(.bordered)
                    }
                    previewCard(g, T)
                }
                .padding(14)
            }
            .navigationTitle("Nieuw chipontwerp")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Sluit") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Start") {
                        let c = cfg(T)
                        let cid = forContract
                        if store.perform({ $0.startProduct(name: name, seg: seg, cfg: c, test: test, contractId: cid) }) { dismiss() }
                    }
                    .disabled(!g.preview(seg: seg, cfg: cfg(T), test: test).canLaunch)
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 520, minHeight: 640)
        #endif
        .onAppear {
            if !ready {
                ready = true
                if let c = contract(g) { segId = c.seg; applyBest(); return }
                segId = g.researchedSegments.max(by: { segVol($0, g.year) * segPrice($0, g.year) < segVol($1, g.year) * segPrice($1, g.year) })?.id ?? "pc"
                applyBest()
            }
        }
        .onChange(of: segId) { _, _ in applyBest() }
    }

    private func contract(_ g: GameState) -> Contract? {
        guard let id = forContract else { return nil }
        return g.contracts.first { $0.id == id }
    }

    @ViewBuilder
    private func contractCard(_ g: GameState, _ T: Tech, _ c: Contract) -> some View {
        let pv = g.preview(seg: seg, cfg: cfg(T), test: test)
        let fails = g.contractFailures(c, perf: pv.stats.perf, power: pv.stats.power, rel: pv.rel, arch: arch)
        Card("Opdracht van \(c.client)", icon: "doc.text.magnifyingglass") {
            Text("Het sample wordt gekeurd zodra het ontwerp klaar is. Voldoet het niet, dan wordt het afgekeurd.").font(.caption).foregroundStyle(.secondary)
            if fails.isEmpty {
                Label("Dit ontwerp voldoet aan alle eisen.", systemImage: "checkmark.seal.fill").foregroundStyle(Theme.good)
            } else {
                ForEach(fails, id: \.self) { Label($0, systemImage: "xmark.octagon.fill").font(.caption).foregroundStyle(Theme.bad) }
            }
        }
    }

    @ViewBuilder
    private func previewCard(_ g: GameState, _ T: Tech) -> some View {
        let pv = g.preview(seg: seg, cfg: cfg(T), test: test)
        let ref = referencePerf(seg, g.year)
        Card("Voorspelling", icon: "chart.bar.doc.horizontal") {
            Row(label: "Transistors", value: transText(pv.stats.trans))
            Row(label: "Chipoppervlak", value: "\(nl(pv.stats.area, 0)) mm²")
            Row(label: "Prestaties", value: "\(nl(pv.stats.perf / ref, 2))× marktgemiddelde")
            Row(label: "Vermogen", value: "\(watts(pv.stats.power)) (budget \(watts(segPower(seg, g.year))))", color: pv.stats.power > segPower(seg, g.year) ? Theme.warn : .primary)
            Row(label: "Betrouwbaarheid", value: pct(pv.rel, 1))
            Row(label: "Yield (nu)", value: pct(pv.yieldPct))
            Row(label: "Productie", value: pv.mode, color: pv.mode.hasPrefix("Niet") ? Theme.bad : .primary)
            Row(label: "Kostprijs per chip", value: money(pv.unitCost))
            Row(label: "Aanbevolen prijs", value: money(pv.price))
            Row(label: "Marktscore", value: nl(pv.score, 2), color: pv.score < 0 ? Theme.warn : Theme.good)
            Row(label: "Verwacht marktaandeel", value: pct(pv.share))
            Row(label: "Verwacht per maand", value: "\(count(pv.units)) stuks · \(money(pv.units * pv.price))")
            Divider()
            Row(label: "Ontwikkelkosten", value: money(pv.cost))
            Row(label: "Ontwikkeltijd", value: "\(pv.months) maanden")
            Row(label: "Kans op erratum", value: pct(pv.bugChance))
            ForEach(pv.issues, id: \.self) { Label($0, systemImage: "exclamationmark.triangle.fill").font(.caption).foregroundStyle(Theme.bad) }
        }
    }
}
