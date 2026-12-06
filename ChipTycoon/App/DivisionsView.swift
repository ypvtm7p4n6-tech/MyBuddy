import SwiftUI

struct DivisionsView: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        let g = store.g
        ScrollView {
            VStack(spacing: 14) {
                Text("Breid je bedrijf uit met aparte secties. Elke sectie hoort bij een bedrijf: laat ze in één bedrijf, of bouw een holding met dochters (tab Bedrijf).")
                    .font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)

                Card("Ontwerplab", icon: "pencil.and.ruler") {
                    Row(label: "Niveau", value: "\(g.labLevel) van \(g.root.legal.maxLab)")
                    Row(label: "Ontwerpteams / onderzoeksteams", value: "\(g.devSlots) / \(g.researchSlots)")
                    Row(label: "Kosten per maand", value: money(g.E * 0.03 * pow(Double(g.labLevel), 1.3)))
                    ActionButton(title: "Lab uitbreiden", detail: money(g.labUpgradeCost()), disabledReason: g.labLevel >= g.root.legal.maxLab ? "Maximaal niveau voor deze rechtsvorm." : nil) {
                        store.perform { $0.upgradeLab() }
                    }
                    entityPicker(g, what: "lab", current: g.labEnt)
                }

                Card("Marketing", icon: "megaphone") {
                    Stepper("Niveau \(g.marketing) · \(money(g.E * 0.02 * pow(Double(max(g.marketing, 0)), 1.2))) per maand", value: Binding(get: { g.marketing }, set: { v in store.perform { $0.setMarketing(v); return nil } }), in: 0...5)
                    Text("Merk \(pct(g.brand)). Een sterk merk verhoogt de marktscore van al je chips.").font(.caption).foregroundStyle(.secondary)
                }

                Card("Fab", icon: "building.2.crop.circle") {
                    Text("Capaciteit en procesnode beheer je bij Fab & productie.").font(.caption).foregroundStyle(.secondary)
                    entityPicker(g, what: "fab", current: g.fab.ent)
                }

                ForEach(divSpecs) { d in divisionCard(g, d) }
            }
            .padding(14)
        }
    }

    @ViewBuilder
    private func divisionCard(_ g: GameState, _ d: DivSpec) -> some View {
        let lvl = g.level(d.id)
        let locked = g.year < d.year
        Card(d.name, icon: d.icon) {
            Text(d.desc).font(.subheadline)
            Text(d.effect).font(.caption).foregroundStyle(.secondary)
            HStack {
                Pill(text: lvl == 0 ? "Niet gebouwd" : "Niveau \(lvl) van \(d.maxLevel)", color: lvl == 0 ? .gray : Theme.accent)
                if locked { Pill(text: "Vanaf \(Int(d.year))", color: Theme.warn) }
            }
            ActionButton(title: lvl == 0 ? "Bouwen" : "Uitbreiden", detail: money(g.divisionCost(d)), disabledReason: g.canBuild(d)) {
                store.perform { $0.buildDivision(d.id) }
            }
            if g.canBuild(d) == nil && d.maxLevel - lvl >= 3 {
                ActionButton(title: "3 niveaus in één keer (staffelkorting)", detail: money(g.divisionCost(d, levels: 3)), disabledReason: nil) {
                    store.perform { $0.buildDivision(d.id, levels: 3) }
                }
            }
            if lvl > 0 { entityPicker(g, what: d.id, current: g.divEnt[d.id] ?? 0) }
        }
    }

    @ViewBuilder
    private func entityPicker(_ g: GameState, what: String, current: Int) -> some View {
        if g.entities.count > 1 {
            HStack {
                Text("Onderdeel van").font(.caption).foregroundStyle(.secondary)
                Picker("Bedrijf", selection: Binding(get: { current }, set: { v in store.perform { $0.assign(what, to: v) } })) {
                    ForEach(g.entities) { Text($0.name).tag($0.id) }
                }
                .labelsHidden()
                Text("(herstructurering \(money(g.E * 0.15)))").font(.caption2).foregroundStyle(.secondary)
            }
        }
    }
}
