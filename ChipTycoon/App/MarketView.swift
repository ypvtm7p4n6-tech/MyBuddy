import SwiftUI
import Charts

struct MarketView: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        let g = store.g
        ScrollView {
            VStack(spacing: 14) {
                Text("Elke markt heeft eigen eisen: sommige willen vooral snelheid, andere zuinigheid, lage prijs of betrouwbaarheid.")
                    .font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                ForEach(segments) { s in SegmentCard(seg: s, g: g) }
            }
            .padding(14)
        }
    }
}

struct SegmentCard: View {
    let seg: Segment
    let g: GameState

    var body: some View {
        let open = g.year >= seg.start
        let share = g.segShare[seg.id] ?? 0
        Card {
            HStack {
                Label(seg.name, systemImage: seg.icon).font(.headline)
                Spacer()
                if open { if share > 0 { Pill(text: "Jij \(pct(share))") } else { Pill(text: "Open", color: .gray) } }
                else { Pill(text: "Vanaf \(Int(seg.start))", color: Theme.warn) }
            }
            Text(seg.blurb).font(.caption).foregroundStyle(.secondary)
            if open {
                LazyVGrid(columns: grid2, spacing: 6) {
                    Row(label: "Vraag per maand", value: count(segVol(seg, g.year) * g.segMod(seg.id)))
                    Row(label: "Chipprijs", value: money(segPrice(seg, g.year)))
                    Row(label: "Vermogensbudget", value: watts(segPower(seg, g.year)))
                    Row(label: "Marktomvang/mnd", value: money(segVol(seg, g.year) * segPrice(seg, g.year)))
                }
                weights
                let rivals = g.rivalShares(seg)
                if !rivals.isEmpty {
                    Divider()
                    Text("Marktaandeel").font(.caption.weight(.semibold))
                    if share > 0 {
                        shareRow("Jij", share, Theme.accent)
                    }
                    ForEach(rivals.prefix(6), id: \.name) { r in shareRow(r.name, r.share, .gray) }
                }
            }
        }
    }

    private var weights: some View {
        HStack(spacing: 6) {
            weightPill("Snelheid", seg.wPerf)
            weightPill("Zuinig", seg.wEff)
            weightPill("Prijs", seg.wPrice)
            weightPill("Betrouwbaar", seg.wRel)
        }
    }
    private func weightPill(_ n: String, _ w: Double) -> some View {
        Pill(text: "\(n) \(w >= 1.2 ? "●●●" : w >= 0.6 ? "●●" : "●")", color: w >= 1.2 ? Theme.accent : .secondary)
    }
    private func shareRow(_ name: String, _ v: Double, _ c: Color) -> some View {
        HStack {
            Text(name).font(.caption).frame(width: 110, alignment: .leading)
            MeterBar(value: v * 2, color: c)
            Text(pct(v)).font(.caption.monospacedDigit()).frame(width: 44, alignment: .trailing)
        }
    }
}
