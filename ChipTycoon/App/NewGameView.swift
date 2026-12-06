import SwiftUI

struct NewGameView: View {
    @Environment(GameStore.self) private var store
    @State private var name = "Mijn Chipbedrijf"
    @State private var era = 1971.0
    @State private var legal: Legal = .bv

    private let eras: [(Double, String, String)] = [
        (1971, "1971 · De eerste microprocessor", "Begin klein met rekenmachinechips en beleef de hele geschiedenis."),
        (1985, "1985 · Thuiscomputers", "32-bit tijdperk, de pc-markt ontstaat."),
        (1995, "1995 · Pc-boom", "Superscalair, laptops en de eerste mobiele telefoons."),
        (2005, "2005 · Multicore", "De smartphone staat voor de deur, datacenters groeien."),
        (2015, "2015 · Mobiel & cloud", "FinFET, hyperscalers en de eerste AI-versnellers."),
        (2025, "2025 · AI-tijdperk", "GAA-transistors, chiplets en de strijd om AI."),
    ]
    private let startLegal: [Legal] = [.eenmanszaak, .bv, .inc]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Chip Tycoon").font(.system(size: 40, weight: .heavy, design: .rounded))
                    Text("Bouw een processorbedrijf van 1971 tot 2040: ontwerp chips voor rekenmachines, pc's, laptops, telefoons, auto's, datacenters en AI. Bouw fabs, kies je bedrijfsstructuur en ga zelfs naar de beurs.")
                        .foregroundStyle(.secondary)
                }

                Card("Je bedrijf", icon: "building.2") {
                    TextField("Naam", text: $name).textFieldStyle(.roundedBorder)
                }

                Card("Startperiode", icon: "calendar") {
                    ForEach(eras, id: \.0) { e in
                        Button {
                            era = e.0
                        } label: {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(e.1).font(.subheadline.weight(.semibold))
                                    Text(e.2).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: era == e.0 ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(era == e.0 ? Theme.accent : .secondary)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }

                Card("Rechtsvorm", icon: "doc.text") {
                    ForEach(startLegal) { l in
                        Button {
                            legal = l
                        } label: {
                            HStack(alignment: .top) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(l.title).font(.subheadline.weight(.semibold))
                                    Text(l.blurb).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer()
                                Image(systemName: legal == l ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(legal == l ? Theme.accent : .secondary)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    Text("Later kun je omzetten naar een andere vorm, dochterbedrijven oprichten (holding) en naar de beurs (IPO).")
                        .font(.caption).foregroundStyle(.secondary)
                }

                HStack {
                    Button {
                        store.newGame(name: name, legal: legal, startYear: era)
                    } label: {
                        Text("Start spel").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)

                    if store.hasSave {
                        Button {
                            store.load()
                        } label: {
                            Text("Doorgaan").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.large)
                    }
                }
            }
            .padding(20)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
    }
}
