import SwiftUI
import Charts

struct FinanceView: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        let g = store.g
        ScrollView {
            VStack(spacing: 14) {
                Card("Vermogen en geld", icon: "chart.xyaxis.line") {
                    let pts = Array(g.hist.suffix(240))
                    if pts.count < 3 {
                        Text("Nog te weinig gegevens.").foregroundStyle(.secondary)
                    } else {
                        Chart {
                            ForEach(pts, id: \.t) { h in
                                LineMark(x: .value("Jaar", startYear + Double(h.t) / 12), y: .value("Waarde", h.worth), series: .value("Reeks", "Netto vermogen"))
                                    .foregroundStyle(Theme.accent)
                                LineMark(x: .value("Jaar", startYear + Double(h.t) / 12), y: .value("Geld", h.cash), series: .value("Reeks", "Geld"))
                                    .foregroundStyle(.orange)
                            }
                        }
                        .chartXScale(domain: .automatic(includesZero: false))
                        .chartYScale(type: .linear)
                        .frame(height: 180)
                        HStack(spacing: 12) {
                            Label("Netto vermogen", systemImage: "circle.fill").foregroundStyle(Theme.accent)
                            Label("Geld", systemImage: "circle.fill").foregroundStyle(.orange)
                        }.font(.caption)
                    }
                }
                if g.root.legal == .ipo {
                    Card("Aandeelkoers", icon: "chart.line.uptrend.xyaxis") {
                        let pts = Array(g.hist.suffix(240)).filter { $0.stock > 0 }
                        if pts.count > 2 {
                            Chart(pts, id: \.t) { h in
                                LineMark(x: .value("Jaar", startYear + Double(h.t) / 12), y: .value("Koers", h.stock)).foregroundStyle(.purple)
                            }
                            .chartXScale(domain: .automatic(includesZero: false))
                            .frame(height: 150)
                        }
                    }
                }
                Card("Per bedrijf (laatste maand)", icon: "building.2") {
                    ForEach(g.entities) { en in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(en.name).font(.subheadline.weight(.semibold))
                            Row(label: "Omzet", value: money(en.hist.last?.rev ?? 0))
                            Row(label: "Winst voor belasting", value: money(en.hist.last?.pre ?? 0))
                            Row(label: "Winst na belasting", value: money(en.hist.last?.net ?? 0), color: (en.hist.last?.net ?? 0) < 0 ? Theme.bad : Theme.good)
                            Row(label: "Geld / schuld", value: "\(money(en.cash)) / \(money(en.debt))")
                        }
                        if en.id != g.entities.last?.id { Divider() }
                    }
                }
                Card("Beste en slechtste producten", icon: "list.number") {
                    let sold = g.products.filter { $0.status == .sale }.sorted { $0.profit > $1.profit }
                    if sold.isEmpty { Text("Geen producten.").foregroundStyle(.secondary) }
                    ForEach(sold) { p in Row(label: p.name, value: "\(money(p.profit)) per maand", color: p.profit < 0 ? Theme.bad : .primary) }
                }
                Card("Belasting en kosten", icon: "percent") {
                    Text("Belasting wordt per bedrijf berekend over de maandwinst. Verliezen worden verrekend met latere winst. Een BV betaalt 19% over een eerste deel van de winst en 25,8% daarboven; een eenmanszaak 20%/40%; een Inc 25%. Dividend aan de eigenaar is 15% belast (niet bij een eenmanszaak).")
                        .font(.caption).foregroundStyle(.secondary)
                    Row(label: "Rente op leningen", value: pct(interestRate(g.year) + g.modSum("rate"), 1))
                    Row(label: "Wafercapaciteit-kosten", value: "\(money(g.fab.k * nodeTable[g.fab.tech].capex * 1e6 * 0.012)) per maand")
                }
            }
            .padding(14)
        }
    }
}

struct NewsView: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        let g = store.g
        List(g.news) { n in
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: icon(n.kind)).foregroundStyle(color(n.kind)).frame(width: 20)
                VStack(alignment: .leading, spacing: 2) {
                    Text(n.text).font(.subheadline)
                    Text(dateText(n.t)).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }
    private func icon(_ k: Int) -> String { k == 1 ? "flag.fill" : k == 2 ? "bolt.fill" : k == 3 ? "exclamationmark.triangle.fill" : "circle.fill" }
    private func color(_ k: Int) -> Color { k == 1 ? Theme.good : k == 2 ? .orange : k == 3 ? Theme.bad : .gray }
}
