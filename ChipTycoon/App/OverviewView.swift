import SwiftUI
import Charts

struct OverviewView: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        let g = store.g
        ScrollView {
            VStack(spacing: 14) {
                LazyVGrid(columns: grid2, spacing: 10) {
                    StatTile(label: "Geld", value: money(g.totalCash), sub: g.totalDebt > 0 ? "schuld \(money(g.totalDebt))" : nil, color: g.totalCash < 0 ? Theme.bad : .primary)
                    StatTile(label: "Omzet per maand", value: money(g.mRev))
                    StatTile(label: "Winst per maand", value: money(g.mProfit), color: g.mProfit < 0 ? Theme.bad : Theme.good)
                    StatTile(label: "Netto vermogen", value: money(g.netWorth), sub: "jouw belang \(pct(g.founderPct))")
                    StatTile(label: "Merk", value: pct(g.brand), sub: "marketing niveau \(g.marketing)")
                    StatTile(label: "Fab-bezetting", value: pct(g.utilization), sub: "\(nl(g.fab.k, 1))k wafers · \(nodeTable[g.fab.tech].name)")
                }

                Card("Omzet en winst per maand", icon: "chart.xyaxis.line") {
                    let pts = Array(g.hist.suffix(120))
                    if pts.count < 3 {
                        Text("Laat het spel even lopen om een grafiek te zien.").foregroundStyle(.secondary)
                    } else {
                        Chart {
                            ForEach(pts, id: \.t) { h in
                                LineMark(x: .value("Jaar", startYear + Double(h.t) / 12), y: .value("Omzet", h.rev), series: .value("Reeks", "Omzet"))
                                    .foregroundStyle(Theme.accent)
                                LineMark(x: .value("Jaar", startYear + Double(h.t) / 12), y: .value("Winst", h.profit), series: .value("Reeks", "Winst"))
                                    .foregroundStyle(.orange)
                            }
                        }
                        .chartXScale(domain: .automatic(includesZero: false))
                        .chartXAxis { AxisMarks(values: .automatic(desiredCount: 5)) { v in
                            AxisGridLine(); AxisValueLabel { if let d = v.as(Double.self) { Text(String(Int(d))) } }
                        } }
                        .frame(height: 170)
                        HStack(spacing: 12) {
                            Label("Omzet", systemImage: "circle.fill").foregroundStyle(Theme.accent)
                            Label("Winst", systemImage: "circle.fill").foregroundStyle(.orange)
                        }.font(.caption)
                    }
                }

                Card("Jouw marktaandeel", icon: "chart.pie") {
                    if g.ownSegments.isEmpty {
                        Text("Je verkoopt nog niets. Ontwerp een chip bij Chips.").foregroundStyle(.secondary)
                    }
                    ForEach(g.ownSegments) { s in
                        let share = g.segShare[s.id] ?? 0
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Label(s.name, systemImage: s.icon).font(.subheadline)
                                Spacer()
                                Text(pct(share)).font(.subheadline.monospacedDigit())
                            }
                            MeterBar(value: share)
                        }
                    }
                }

                Card("Tips", icon: "lightbulb") {
                    ForEach(tips(g), id: \.self) { t in
                        Label(t, systemImage: "arrow.right.circle").font(.subheadline)
                    }
                }

                Card("Laatste nieuws", icon: "newspaper") {
                    ForEach(g.news.prefix(5)) { n in
                        HStack(alignment: .top) {
                            Text(dateText(n.t)).font(.caption.monospacedDigit()).foregroundStyle(.secondary).frame(width: 64, alignment: .leading)
                            Text(n.text).font(.subheadline)
                        }
                    }
                }
            }
            .padding(14)
        }
    }

    private func tips(_ g: GameState) -> [String] {
        var t: [String] = []
        if g.researchActive.count < g.researchSlots && g.researchItemsAvailable > 0 { t.append("Je onderzoeksteam is niet bezet: start nieuw onderzoek.") }
        for s in g.researchedSegments where !g.products.contains(where: { $0.seg == s.id && $0.status != .retired }) && g.year >= s.start {
            t.append("De markt \(s.name) is open en je hebt daar nog geen chip.")
            break
        }
        for p in g.products where p.status == .sale && p.score < -0.4 {
            t.append("\(p.name) is verouderd (score \(nl(p.score, 1))). Ontwerp een opvolger.")
            break
        }
        if g.utilization > 0.92 { t.append("Je fab zit vol. Breid capaciteit uit of gebruik een foundry.") }
        if g.products.contains(where: { $0.mode == "Niet te produceren" }) { t.append("Een product kan niet worden gemaakt: bouw je fab om of kies een andere node.") }
        if g.totalCash < 0 { t.append("Je staat rood! Leen geld of verlaag je kosten.") }
        if g.totalCash > g.E * 40 && g.level("assembly") == 0 && g.year > 1975 { t.append("Je hebt veel geld op de plank: overweeg nieuwe secties zoals assemblage of geheugen.") }
        if t.isEmpty { t.append("Alles loopt. Kijk naar de tijdlijn welke markten eraan komen.") }
        return t
    }
}

extension GameState {
    var researchItemsAvailable: Int { researchItems.filter { researchState($0) == "beschikbaar" }.count }
}
