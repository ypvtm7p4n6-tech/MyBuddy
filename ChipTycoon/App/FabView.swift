import SwiftUI

struct FabView: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        let g = store.g
        let n = nodeTable[g.fab.tech]
        ScrollView {
            VStack(spacing: 14) {
                Card("Je fab", icon: "building.2.crop.circle") {
                    Row(label: "Capaciteit", value: "\(nl(g.fab.k * 1000, 0)) wafers/maand")
                    Row(label: "Procesnode", value: n.name)
                    Row(label: "Bezetting", value: pct(g.utilization), color: g.utilization > 0.95 ? Theme.warn : .primary)
                    MeterBar(value: g.utilization, color: g.utilization > 0.95 ? Theme.warn : Theme.accent)
                    Row(label: "Vaste kosten", value: "\(money(g.fab.k * n.capex * 1e6 * 0.012)) per maand")
                    Row(label: "Waarde (vervangingskosten)", value: money(g.fab.k * n.capex * 1e6))
                    Text("Een eigen fab maakt wafers voor ongeveer 28% van de foundry-prijs, maar kost veel vaste lasten. Zonder fab (fabless) kun je vanaf 1987 bij een foundry produceren tegen volle prijs. Een groot deel van de markt bepaalt dus: bouw je eigen fab, of huur capaciteit.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if !g.fab.queue.isEmpty {
                    Card("In aanbouw", icon: "hammer") {
                        ForEach(Array(g.fab.queue.enumerated()), id: \.offset) { _, j in
                            Row(label: j.isTech ? "Ombouw naar \(nodeTable[j.tech].name)" : "+\(nl(j.amount * 1000, 0)) wafers/maand", value: "nog \(j.left) mnd")
                        }
                    }
                }
                Card("Capaciteit uitbreiden", icon: "plus.square") {
                    Text("Duurt 12 maanden. Kosten hangen af van je procesnode (\(n.name)).").font(.caption).foregroundStyle(.secondary)
                    ForEach([0.1, 0.25, 0.5, 1.0], id: \.self) { f in
                        let k = max(0.1, (g.fab.k * f * 10).rounded() / 10)
                        ActionButton(title: "+\(nl(k * 1000, 0)) wafers/maand", detail: money(g.fabExpandCost(k)), disabledReason: nil) {
                            store.perform { $0.expandFab(k) }
                        }
                    }
                }
                Card("Naar een kleiner procesnode", icon: "arrow.down.right.and.arrow.up.left") {
                    let T = g.tech
                    let next = Array((g.fab.tech + 1)..<min(nodeTable.count, g.fab.tech + 4))
                    if next.isEmpty { Text("Je fab loopt voorop.").foregroundStyle(.secondary) }
                    ForEach(next, id: \.self) { t in
                        ActionButton(title: "Bouw om naar \(nodeTable[t].name)", detail: money(g.fabRetrofitCost(t)), disabledReason: g.canRetrofit(t)) {
                            store.perform { $0.retrofitFab(t) }
                        }
                    }
                    Text("Vereist: onderzocht procesnode (nu t/m \(nodeTable[T.node].name)), EUV vanaf 7 nm en High-NA vanaf 1,4 nm.").font(.caption).foregroundStyle(.secondary)
                }
                Card("Yield-ervaring per node", icon: "chart.bar") {
                    let exp = g.fab.nodeExp.compactMap { k, v -> (Int, Int)? in Int(k).map { ($0, v) } }.sorted { $0.0 > $1.0 }
                    if exp.isEmpty { Text("Nog geen productie.").foregroundStyle(.secondary) }
                    ForEach(exp, id: \.0) { e in
                        HStack {
                            Text(nodeTable[e.0].name).frame(width: 70, alignment: .leading)
                            MeterBar(value: Double(e.1) / 30)
                            Text("\(e.1) mnd").font(.caption.monospacedDigit()).frame(width: 60, alignment: .trailing)
                        }
                    }
                    Text("Hoe langer je een node maakt, hoe hoger je yield (na 30 maanden volwassen).").font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(14)
        }
    }
}
