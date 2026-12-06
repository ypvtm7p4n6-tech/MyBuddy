import SwiftUI

/// Horizontale tijdlijn 1971–2040: markten, procesnodes, architecturen, wereldgebeurtenissen en jouw eigen mijlpalen.
struct TimelineScreen: View {
    @Environment(GameStore.self) private var store

    private struct Item: Identifiable { let id = UUID(); let icon: String; let text: String; let color: Color }

    private func items(_ y: Int, _ g: GameState) -> [Item] {
        var r: [Item] = []
        for s in segments where Int(s.start) == y { r.append(Item(icon: s.icon, text: "Markt: \(s.name)", color: Theme.accent)) }
        for n in nodeTable where Int(n.year) == y && n.year > 1971 { r.append(Item(icon: "square.grid.3x3", text: "\(n.name)-proces", color: .blue)) }
        for a in archTable where Int(a.year) == y && a.year > 1971 { r.append(Item(icon: "cpu", text: a.name, color: .purple)) }
        for e in historicalEvents where Int(e.time) == y { r.append(Item(icon: "bolt", text: String(e.text.split(separator: ":").first ?? ""), color: .orange)) }
        for n in g.news where n.kind == 1 && 1971 + n.t / 12 == y && !n.text.hasPrefix("Onderzoek") {
            r.append(Item(icon: "flag.fill", text: n.text, color: Theme.good))
        }
        return r
    }

    private let eras: [(String, Int, Int, Color)] = [
        ("Rekenmachines", 1971, 1980, .teal), ("Thuiscomputers", 1977, 1990, .indigo), ("Pc-tijdperk", 1981, 2006, .blue),
        ("Mobiel", 1998, 2025, .pink), ("Cloud", 2006, 2040, .orange), ("AI", 2016, 2040, .purple),
    ]

    var body: some View {
        let g = store.g
        let current = Int(g.year)
        VStack(alignment: .leading, spacing: 8) {
            Text("Scrol door de geschiedenis. Groen: jouw mijlpalen.").font(.caption).foregroundStyle(.secondary).padding(.horizontal, 14).padding(.top, 8)
            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    VStack(alignment: .leading, spacing: 6) {
                        // tijdperken als balken
                        ZStack(alignment: .topLeading) {
                            Color.clear.frame(width: CGFloat(70 * 150), height: CGFloat(eras.count * 22 + 4))
                            ForEach(Array(eras.enumerated()), id: \.offset) { i, e in
                                Text(e.0).font(.caption2.weight(.semibold)).foregroundStyle(.white)
                                    .padding(.horizontal, 6)
                                    .frame(width: CGFloat((e.2 - e.1 + 1) * 150), height: 18, alignment: .leading)
                                    .background(RoundedRectangle(cornerRadius: 6).fill(e.3.opacity(0.75)))
                                    .offset(x: CGFloat((e.1 - 1971) * 150), y: CGFloat(i * 22))
                            }
                        }
                        HStack(alignment: .top, spacing: 0) {
                            ForEach(1971...2040, id: \.self) { y in
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(String(y)).font(.subheadline.bold().monospacedDigit())
                                        .foregroundStyle(y == current ? Theme.accent : .primary)
                                    Rectangle().fill(y == current ? Theme.accent : Color.gray.opacity(0.4)).frame(height: y == current ? 3 : 1)
                                    ForEach(items(y, g)) { it in
                                        HStack(alignment: .top, spacing: 4) {
                                            Image(systemName: it.icon).font(.caption2).foregroundStyle(it.color)
                                            Text(it.text).font(.caption2).fixedSize(horizontal: false, vertical: true)
                                        }
                                    }
                                    Spacer(minLength: 0)
                                }
                                .frame(width: 150, alignment: .topLeading)
                                .padding(.trailing, 0)
                                .opacity(y > current ? 0.75 : 1)
                                .id(y)
                            }
                        }
                        .frame(minHeight: 360, alignment: .top)
                    }
                    .padding(.horizontal, 14)
                }
                .onAppear { proxy.scrollTo(max(1971, current - 1), anchor: .leading) }
            }
        }
    }
}
