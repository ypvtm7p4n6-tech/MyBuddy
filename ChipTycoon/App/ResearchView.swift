import SwiftUI

struct ResearchView: View {
    @Environment(GameStore.self) private var store
    @State private var filter = 0   // 0 beschikbaar, 1 alles

    private var categories: [String] {
        var seen: [String] = []
        for it in researchItems where !seen.contains(it.cat) { seen.append(it.cat) }
        return seen
    }

    var body: some View {
        let g = store.g
        ScrollView {
            VStack(spacing: 14) {
                Card("Lopend onderzoek (\(g.researchActive.count) van \(g.researchSlots) teams)", icon: "flask") {
                    if g.researchActive.isEmpty { Text("Niemand aan het werk. Kies hieronder onderzoek.").foregroundStyle(.secondary) }
                    ForEach(g.researchActive, id: \.id) { a in
                        let it = researchById[a.id]!
                        VStack(alignment: .leading, spacing: 3) {
                            HStack { Text(it.name); Spacer(); Text("nog \(a.left) mnd").foregroundStyle(.secondary) }
                            MeterBar(value: 1 - Double(a.left) / Double(max(1, g.researchMonths(it))))
                        }
                    }
                    Text("Meer teams en snellere resultaten krijg je door je lab uit te breiden (tab Secties).").font(.caption).foregroundStyle(.secondary)
                }
                FieldsCard()
                Picker("Toon", selection: $filter) {
                    Text("Beschikbaar").tag(0)
                    Text("Alles").tag(1)
                }.pickerStyle(.segmented)

                ForEach(categories, id: \.self) { cat in
                    let items = researchItems.filter { $0.cat == cat && (filter == 1 || ["beschikbaar", "bezig", "vergrendeld"].contains(g.researchState($0))) }
                    if !items.isEmpty {
                        Card(cat) {
                            ForEach(items) { it in researchRow(g, it) }
                        }
                    }
                }
            }
            .padding(14)
        }
    }

    @ViewBuilder
    private func researchRow(_ g: GameState, _ it: ResearchItem) -> some View {
        let state = g.researchState(it)
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text(it.name).font(.subheadline.weight(.semibold))
                    if !it.desc.isEmpty { Text(it.desc).font(.caption).foregroundStyle(.secondary) }
                    Text("De industrie haalt dit rond \(Int(it.ind))").font(.caption2).foregroundStyle(.secondary)
                }
                Spacer()
                switch state {
                case "klaar": Pill(text: "Klaar", color: Theme.good)
                case "bezig": Pill(text: "Bezig", color: Theme.accent)
                case "toekomst": Pill(text: "Vanaf \(Int(it.availableFrom))", color: .gray)
                case "vergrendeld":
                    Pill(text: "Eerst: \(it.req.filter { !g.researchDone.contains($0) }.compactMap { researchById[$0]?.name }.joined(separator: ", "))", color: Theme.warn)
                default:
                    Button("\(money(g.researchCost(it))) · \(g.researchMonths(it)) mnd") {
                        store.perform { $0.startResearch(it.id) }
                    }.buttonStyle(.bordered)
                }
            }
        }
        .padding(.vertical, 2)
    }
}
