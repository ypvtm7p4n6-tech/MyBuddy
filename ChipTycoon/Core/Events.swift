import Foundation

struct HistEvent {
    let id: String
    let time: Double
    let text: String
    let apply: (inout GameState) -> Void
}

let historicalEvents: [HistEvent] = [
    HistEvent(id: "oil73", time: 1973.8, text: "Oliecrisis: de wereldeconomie krimpt, klanten stellen aankopen uit.") { $0.addMod("econ", -0.15, months: 18) },
    HistEvent(id: "glut85", time: 1985.4, text: "Chipcrisis: overaanbod van geheugenchips drukt de prijzen.") { $0.addMod("econ", -0.08, months: 12); $0.addMod("mem", -0.35, months: 24) },
    HistEvent(id: "win95", time: 1995.6, text: "Een nieuw besturingssysteem veroorzaakt een pc-boom.") { $0.addMod("seg:pc", 0.15, months: 24); $0.addMod("seg:laptop", 0.1, months: 24) },
    HistEvent(id: "dotcom00", time: 2000.2, text: "De dotcom-zeepbel knalt: IT-budgetten worden geschrapt.") { $0.addMod("econ", -0.18, months: 24); $0.addMod("seg:server", -0.2, months: 24) },
    HistEvent(id: "iphone07", time: 2007.4, text: "De smartphone-revolutie begint: telefoonchips worden de grootste markt.") { $0.addMod("seg:phone", 0.25, months: 36) },
    HistEvent(id: "crisis08", time: 2008.7, text: "Financiële crisis: krediet droogt op en de vraag stort in.") { $0.addMod("econ", -0.2, months: 18); $0.addMod("rate", 0.02, months: 24) },
    HistEvent(id: "crypto18", time: 2018.4, text: "Cryptohype: de vraag naar grafische chips schiet omhoog.") { $0.addMod("seg:console", 0.1, months: 12); $0.addMod("seg:ai", 0.1, months: 12) },
    HistEvent(id: "covid20", time: 2020.2, text: "Pandemie: lockdowns drukken de economie.") { $0.addMod("econ", -0.1, months: 3) },
    HistEvent(id: "wfh20", time: 2020.5, text: "Thuiswerken: laptops en pc's vliegen over de toonbank.") { $0.addMod("seg:laptop", 0.25, months: 18); $0.addMod("seg:pc", 0.15, months: 18) },
    HistEvent(id: "short21", time: 2021.2, text: "Wereldwijd chiptekort: foundry-prijzen stijgen en autofabrieken staan stil.") { $0.addMod("foundry", 0.5, months: 24); $0.addMod("seg:auto", -0.15, months: 12) },
    HistEvent(id: "export22", time: 2022.8, text: "Exportbeperkingen op geavanceerde chips raken datacenter en AI.") { $0.addMod("seg:dc", -0.1, months: 24); $0.addMod("seg:ai", -0.15, months: 24) },
    HistEvent(id: "ai23", time: 2023.2, text: "AI-boom: iedereen wil versnellers voor grote taalmodellen.") { $0.addMod("seg:ai", 0.3, months: 36); $0.addMod("seg:dc", 0.15, months: 36) },
    HistEvent(id: "energy29", time: 2029.5, text: "Energiecrisis: stroomkosten drukken de datacenter-uitbouw.") { $0.addMod("seg:dc", -0.12, months: 18) },
    HistEvent(id: "quantum34", time: 2034.1, text: "Doorbraak in kwantumcomputers zorgt voor nieuwe investeringsgolf.") { $0.addMod("econ", 0.06, months: 24) },
]

struct RandomEvent {
    let id: String
    let minYear: Double
    let weight: Double
    let text: String
    let apply: (inout GameState) -> Void
}

let randomEvents: [RandomEvent] = [
    RandomEvent(id: "fire", minYear: 1971, weight: 1, text: "Brand in de fab! De capaciteit is tijdelijk 30% lager.") { $0.addMod("cap", -0.3, months: 3) },
    RandomEvent(id: "quake", minYear: 1971, weight: 0.6, text: "Aardbeving bij de fab: productie ligt twee maanden voor de helft stil.") { $0.addMod("cap", -0.5, months: 2) },
    RandomEvent(id: "press", minYear: 1971, weight: 1.2, text: "Goede pers: een tijdschrift roemt je chips. Je merk groeit.") { $0.brand = min(1, $0.brand + 0.05) },
    RandomEvent(id: "shortage", minYear: 1990, weight: 0.8, text: "Tekort aan grondstoffen: foundry-prijzen liggen een half jaar hoger.") { $0.addMod("foundry", 0.3, months: 6) },
    RandomEvent(id: "breakthrough", minYear: 1971, weight: 1.0, text: "Een concurrent kondigt een technologische doorbraak aan.") { g in
        guard !g.rivals.isEmpty else { return }
        let i = Int(g.rand() * Double(g.rivals.count)) % g.rivals.count
        let keys = Array(g.rivals[i].base.keys)
        guard !keys.isEmpty else { return }
        let k = keys[Int(g.rand() * Double(keys.count)) % keys.count]
        g.rivals[i].base[k, default: 0] += 0.3
        g.rivals[i].str[k, default: 0] += 0.3
        g.addLog("\(g.rivals[i].name) komt met een sterke nieuwe generatie in \(segmentById[k]?.name ?? k).", kind: 2)
    },
]

struct ChoiceEvent {
    let id: String
    let title: String
    let minYear: Double
    let weight: Double
    let text: (GameState) -> String
    let options: [(String, (inout GameState) -> String)]
}

extension GameState {
    /// Schade door gebeurtenissen; zwaarder op moeilijk, lichter op makkelijk.
    var patentFactor: Double { (level("ip") > 0 ? 0.5 : 1) * (0.6 + 0.4 * fieldMult("rnd")) }

    mutating func chargeRoot(_ amount: Double) {
        let a = amount * difficulty.eventSeverity
        if let i = entIndex(labEnt) { entities[i].flow.cost += a }
        else { entities[0].flow.cost += a }
    }
}

let choiceEvents: [ChoiceEvent] = [
    ChoiceEvent(id: "patent", title: "Patentclaim", minYear: 1975, weight: 1,
        text: { g in "Een concurrent beweert dat jouw ontwerp zijn patenten schendt. Schikken kost \(money(g.E * 0.8 * g.patentFactor)). Procederen: 50% kans dat je wint, anders betaal je \(money(g.E * 2.5 * g.patentFactor)) en lijdt je merk schade." },
        options: [
            ("Schikken", { g in g.chargeRoot(g.E * 0.8 * g.patentFactor); return "Patentzaak geschikt." }),
            ("Procederen", { g in
                if g.rand() < 0.5 { return "Je wint de patentzaak!" }
                g.chargeRoot(g.E * 2.5 * g.patentFactor); g.brand = max(0, g.brand - 0.05); return "Je verliest de patentzaak." }),
        ]),
    ChoiceEvent(id: "talent", title: "Topontwerper wil vertrekken", minYear: 1971, weight: 1,
        text: { g in "Je beste ontwerper krijgt een aanbod van een concurrent. Een bonus kost \(money(g.E * 0.4))." },
        options: [
            ("Bonus betalen", { g in g.chargeRoot(g.E * 0.4); return "Je ontwerper blijft." }),
            ("Laten gaan", { g in
                for i in g.researchActive.indices { g.researchActive[i].left += 2 }
                return "Je ontwerper vertrekt; lopend onderzoek loopt 2 maanden uit." }),
        ]),
    ChoiceEvent(id: "audit", title: "Belastingcontrole", minYear: 1971, weight: 0.6,
        text: { g in "De fiscus wil je boeken inzien. Een externe adviseur kost \(money(g.E * 0.3)); zonder advies riskeer je een boete." },
        options: [
            ("Adviseur inhuren", { g in g.chargeRoot(g.E * 0.3); return "De controle verloopt zonder problemen." }),
            ("Zelf afhandelen", { g in
                if g.rand() < 0.5 { return "De fiscus vindt niets." }
                g.chargeRoot(g.E * 1.2); return "De fiscus legt een boete op." }),
        ]),
    ChoiceEvent(id: "bigcustomer", title: "Grootafnemer klopt aan", minYear: 1985, weight: 0.8,
        text: { g in "Een grote klant biedt een eenmalige order aan: \(money(g.E * 1.5)) omzet, maar je moet 6 maanden 10% fabcapaciteit vrijmaken." },
        options: [
            ("Aannemen", { g in
                if let i = g.entIndex(g.labEnt) { g.entities[i].cash += g.E * 1.5 }
                g.addMod("cap", -0.1, months: 6); return "Order aangenomen." }),
            ("Afslaan", { _ in "Order afgeslagen." }),
        ]),
]
