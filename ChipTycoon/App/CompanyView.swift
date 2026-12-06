import SwiftUI

struct CompanyView: View {
    @Environment(GameStore.self) private var store
    @State private var subName = ""
    @State private var subLegal: Legal = .bv
    @State private var from = 0
    @State private var to = 0

    var body: some View {
        let g = store.g
        ScrollView {
            VStack(spacing: 14) {
                legalCard(g)
                capitalCard(g)
                if g.root.legal == .ipo { stockCard(g) }
                structureIntro(g)
                ForEach(g.entities) { en in EntityCard(entityId: en.id) }
                newSubCard(g)
                if g.entities.count > 1 { transferCard(g) }
            }
            .padding(14)
        }
    }

    // MARK: Rechtsvorm

    private func legalCard(_ g: GameState) -> some View {
        Card("Rechtsvorm", icon: "doc.text") {
            HStack {
                Text(g.root.legal.title).font(.title3.bold())
                Spacer()
                Pill(text: "Jouw belang \(pct(g.founderPct))")
            }
            Text(g.root.legal.blurb).font(.caption).foregroundStyle(.secondary)
            Row(label: "Belasting", value: taxText(g.root.legal))
            Row(label: "Vaste overhead", value: "\(money(g.E * g.root.legal.overhead)) per maand")
            Row(label: "Kredietwaardigheid", value: "×\(nl(g.root.legal.creditMult, 1))")
            Row(label: "Privévermogen (uitgekeerd)", value: money(g.personal))
            if g.root.legal != .ipo {
                Divider()
                Text("Omzetten").font(.subheadline.weight(.semibold))
                ForEach([Legal.bv, .inc].filter { $0 != g.root.legal }) { l in
                    ActionButton(title: "Word \(l.title)", detail: money(g.conversionCost(to: l)), disabledReason: nil) {
                        store.perform { $0.convertLegal(to: l) }
                    }
                }
            }
        }
    }

    private func taxText(_ l: Legal) -> String {
        switch l {
        case .eenmanszaak: return "20% / 40%"
        case .bv: return "19% / 25,8%"
        case .inc: return "25%"
        case .ipo: return "24%"
        }
    }

    // MARK: Kapitaal

    private func capitalCard(_ g: GameState) -> some View {
        Card("Kapitaal ophalen", icon: "banknote") {
            let value = g.companyValue
            Row(label: "Geschatte bedrijfswaarde", value: money(value))
            if !g.root.legal.canEquity {
                Text("Als eenmanszaak kun je geen aandelen uitgeven. Word een BV of Inc om investeerders aan te trekken.").font(.caption).foregroundStyle(.secondary)
            } else if g.root.legal != .ipo {
                let prem = g.root.legal == .inc ? "venture capital (premie)" : "investeerder (korting 15%)"
                Text("Verkoop een deel van je bedrijf aan een \(prem). Je belang daalt; zakt het onder 20% en maak je verlies, dan word je ontslagen.").font(.caption).foregroundStyle(.secondary)
                HStack {
                    ForEach([0.1, 0.2, 0.3], id: \.self) { f in
                        let proceeds = value * f * (g.root.legal == .inc ? 1.15 : 0.85)
                        Button("\(pct(f)) · \(money(proceeds))") { store.perform { $0.raiseEquity(fraction: f) } }
                            .buttonStyle(.bordered)
                    }
                }
                Divider()
                Text("Beursgang (IPO)").font(.subheadline.weight(.semibold))
                Text("Verkoop 25% aan het publiek. Daarna hang je af van kwartaalcijfers en aandeelhoudersstemming.").font(.caption).foregroundStyle(.secondary)
                ActionButton(title: "Ga naar de beurs", detail: nil, disabledReason: g.ipoRequirement) {
                    store.perform { $0.goPublic() }
                }
            }
        }
    }

    private func stockCard(_ g: GameState) -> some View {
        Card("Aandeel", icon: "chart.line.uptrend.xyaxis") {
            Row(label: "Koers", value: "$\(nl(g.stock.price, 2))")
            Row(label: "Beurswaarde", value: money(g.stock.price * g.stock.shares))
            Row(label: "Sentiment", value: nl(g.stock.sentiment, 2), color: g.stock.sentiment >= 1 ? Theme.good : Theme.warn)
            Row(label: "Jouw aandelen", value: pct(g.founderPct, 1))
            Text("Elk kwartaal wordt je winst vergeleken met de verwachting van analisten. Beter: de koers stijgt; slechter: de koers daalt.").font(.caption).foregroundStyle(.secondary)
            HStack {
                ForEach([0.05, 0.1, 0.2], id: \.self) { f in
                    Button("Geef \(pct(f)) uit") { store.perform { $0.issueShares(fraction: f) } }.buttonStyle(.bordered)
                }
            }
            HStack {
                ForEach([0.05, 0.1, 0.25], id: \.self) { f in
                    let amount = max(0, g.available(0)) * f
                    Button("Terugkoop \(money(amount))") { store.perform { $0.buyback(amount: amount) } }.buttonStyle(.bordered)
                }
            }
        }
    }

    // MARK: Structuur

    private func structureIntro(_ g: GameState) -> some View {
        Card("Bedrijfsstructuur", icon: "point.3.connected.trianglepath.dotted") {
            Text(g.entities.count == 1
                 ? "Je hebt één bedrijf waarin alles zit. Richt dochterbedrijven op voor aparte secties: elk heeft eigen geld, belasting, krediet en een eigen faillissementsrisico. De moeder krijgt dividend en kan belangen verkopen."
                 : "Je hebt een holding met \(g.entities.count - 1) dochter\(g.entities.count == 2 ? "" : "s"). Verplaats secties via het tabblad Secties.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private func newSubCard(_ g: GameState) -> some View {
        Card("Nieuw dochterbedrijf", icon: "plus.rectangle.on.rectangle") {
            if !g.root.legal.canSub {
                Text("Een eenmanszaak kan geen dochters oprichten. Word een BV of Inc.").font(.caption).foregroundStyle(.secondary)
            } else {
                TextField("Naam, bijv. \(g.companyName) Fab BV", text: $subName).textFieldStyle(.roundedBorder)
                Picker("Rechtsvorm", selection: $subLegal) {
                    Text("BV").tag(Legal.bv); Text("Inc.").tag(Legal.inc)
                }.pickerStyle(.segmented)
                ActionButton(title: "Oprichten", detail: money(g.E), disabledReason: nil) {
                    if store.perform({ $0.createSub(name: subName, legal: subLegal) }) { subName = "" }
                }
                Text("Daarna kun je secties, het lab of de fab aan de dochter toewijzen en geld storten.").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func transferCard(_ g: GameState) -> some View {
        Card("Geld overmaken", icon: "arrow.left.arrow.right") {
            Picker("Van", selection: $from) { ForEach(g.entities) { Text($0.name).tag($0.id) } }
            Picker("Naar", selection: $to) { ForEach(g.entities) { Text($0.name).tag($0.id) } }
            let cash = g.entIndex(from).map { max(0, g.available($0)) } ?? 0
            HStack {
                ForEach([0.1, 0.25, 0.5], id: \.self) { f in
                    Button("\(pct(f)) · \(money(cash * f))") { store.perform { $0.transfer(from: from, to: to, amount: cash * f) } }
                        .buttonStyle(.bordered)
                }
            }
            Text("Van een dochter naar de moeder geldt als dividend: de moeder ontvangt haar belang.").font(.caption).foregroundStyle(.secondary)
        }
    }
}

struct EntityCard: View {
    @Environment(GameStore.self) private var store
    let entityId: Int

    var body: some View {
        let g = store.g
        if let i = g.entIndex(entityId) {
            let en = g.entities[i]
            Card {
                HStack {
                    Image(systemName: en.parent == nil ? "building.columns" : "building.2").foregroundStyle(Theme.accent)
                    Text(en.name).font(.headline)
                    Spacer()
                    Pill(text: en.legal.title)
                    if en.listed { Pill(text: "Beursgenoteerd", color: .purple) }
                }
                let held = g.heldNames(for: en.id)
                if !held.isEmpty { Text(held.joined(separator: " · ")).font(.caption).foregroundStyle(.secondary) }
                Row(label: "Geld", value: money(en.cash), color: en.cash < 0 ? Theme.bad : .primary)
                Row(label: "Schuld", value: money(en.debt))
                Row(label: "Waarde", value: money(g.value(of: en)))
                Row(label: "Winst laatste 12 mnd", value: money(en.net12), color: en.net12 < 0 ? Theme.bad : Theme.good)
                if en.loss > 0 { Row(label: "Verrekenbaar verlies", value: money(en.loss)) }
                if en.parent != nil { Row(label: "Belang van de moeder", value: pct(en.pct)) }
                if en.negMonths > 0 { Label("Rood staan: nog \(3 - en.negMonths) maand tot faillissement!", systemImage: "exclamationmark.triangle.fill").font(.caption).foregroundStyle(Theme.bad) }
                Divider()
                let limit = g.creditLimit(en)
                HStack {
                    Button("Lenen \(money(limit * 0.5))") { store.perform { $0.borrow(en.id, limit * 0.5) } }.buttonStyle(.bordered).disabled(limit < 1)
                    Button("Aflossen \(money(min(en.debt, max(0, en.cash))))") { store.perform { $0.repay(en.id, en.debt) } }.buttonStyle(.bordered).disabled(en.debt < 1)
                }
                Text("Kredietruimte \(money(limit)) · rente \(pct(interestRate(g.year) + g.modSum("rate"), 1))").font(.caption2).foregroundStyle(.secondary)
                VStack(alignment: .leading) {
                    Text(en.parent == nil ? "Dividend aan aandeelhouders: \(pct(en.payout))" : "Dividend aan de moeder: \(pct(en.payout))").font(.caption)
                    Slider(value: Binding(get: { en.payout }, set: { v in store.perform { $0.setPayout(en.id, v); return nil } }), in: 0...1, step: 0.1)
                }
                if en.parent != nil {
                    Toggle("Moeder dekt tekorten (garantie)", isOn: Binding(get: { en.guarantee }, set: { v in store.perform { $0.setGuarantee(en.id, v); return nil } }))
                        .font(.caption)
                    HStack {
                        Button("Verkoop 10% belang") { store.perform { $0.sellStake(en.id, fraction: 0.1) } }.buttonStyle(.bordered)
                        Button("Beursgang dochter") { store.perform { $0.subIPO(en.id) } }.buttonStyle(.bordered)
                    }
                }
            }
        }
    }
}

extension GameState {
    /// Namen van de onderdelen die bij dit bedrijf horen.
    func heldNames(for entId: Int) -> [String] {
        var names: [String] = []
        if labEnt == entId { names.append("Ontwerplab") }
        if fab.ent == entId && fab.k > 0 { names.append("Fab") }
        for d in divSpecs where (divEnt[d.id] ?? 0) == entId && level(d.id) > 0 { names.append(d.name) }
        return names
    }
}
