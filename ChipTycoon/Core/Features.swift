import Foundation

// MARK: - Spelmodi

/// Moeilijkheid: bepaalt concurrentie, startgeld, gebeurtenissen, onderzoekskosten en de strengheid van klanten.
enum Difficulty: String, Codable, CaseIterable, Identifiable {
    case easy, normal, hard
    var id: String { rawValue }
    var title: String { switch self { case .easy: return "Makkelijk"; case .normal: return "Normaal"; case .hard: return "Moeilijk" } }
    var blurb: String {
        switch self {
        case .easy: return "Meer startgeld, zwakkere concurrenten, minder rampen, soepele klanten."
        case .normal: return "Het bedoelde spel."
        case .hard: return "Weinig startgeld, scherpe en snelle concurrenten, meer rampen, strenge klanten."
        }
    }
    var cashMult: Double { switch self { case .easy: return 1.6; case .normal: return 1; case .hard: return 0.7 } }
    var rivalShift: Double { switch self { case .easy: return -0.15; case .normal: return 0; case .hard: return 0.2 } }
    var rivalCatchUp: Double { switch self { case .easy: return 0.001; case .normal: return 0.003; case .hard: return 0.006 } }
    var eventRate: Double { switch self { case .easy: return 0.02; case .normal: return 0.03; case .hard: return 0.045 } }
    var eventSeverity: Double { switch self { case .easy: return 0.7; case .normal: return 1; case .hard: return 1.3 } }
    var researchCost: Double { switch self { case .easy: return 0.8; case .normal: return 1; case .hard: return 1.25 } }
    var sampleTolerance: Double { switch self { case .easy: return 0.05; case .normal: return 0.02; case .hard: return 0 } }
    var contractPay: Double { switch self { case .easy: return 1.2; case .normal: return 1; case .hard: return 0.9 } }
    var startFieldBonus: Int { switch self { case .easy: return 10; case .normal: return 0; case .hard: return -5 } }
}

/// Speltempo. Marathon: 1971–2040 duurt 40 uur echte tijd (pauze, 1×, 2×). Arcade: snel, vier standen.
enum Tempo: String, Codable, CaseIterable, Identifiable {
    case marathon, arcade
    var id: String { rawValue }
    var title: String { self == .marathon ? "Marathon (40 uur)" : "Arcade (snel)" }
    var blurb: String {
        self == .marathon
        ? "De tijd loopt vanzelf: het hele spel duurt ongeveer 40 uur. Standen: pauze, normaal en 2× sneller."
        : "Snelle partij: vier snelheden, een spel duurt een paar uur."
    }
    /// Standen die in de interface getoond worden.
    var speeds: [Int] { self == .marathon ? [0, 1, 2] : [0, 1, 2, 3, 4] }
    /// Seconden echte tijd per spelmaand bij een bepaalde stand.
    func secondsPerMonth(_ speed: Int) -> Double {
        switch self {
        case .marathon:
            let normal = 40.0 * 3600 / ((endYear - startYear) * 12)     // ≈ 174 s per maand
            return speed >= 2 ? normal / 2 : normal
        case .arcade:
            return [1.2, 1.2, 0.5, 0.2, 0.07][min(max(speed, 0), 4)]
        }
    }
}

// MARK: - Onderzoeksvelden (niveau 0–100): hoe hoger, hoe goedkoper

struct FieldSpec: Identifiable {
    let id: String, name: String, icon: String, effect: String
}
let fieldSpecs: [FieldSpec] = [
    FieldSpec(id: "litho", name: "Lithografie", icon: "viewfinder", effect: "Goedkopere scanners en fab-ombouw"),
    FieldSpec(id: "process", name: "Procesintegratie", icon: "waveform.path.ecg", effect: "Goedkopere eigen wafers en metrologie"),
    FieldSpec(id: "design", name: "Ontwerpmethodiek", icon: "pencil.and.ruler", effect: "Goedkoper en sneller chipontwerp, goedkopere EDA"),
    FieldSpec(id: "packaging", name: "Packaging & test", icon: "shippingbox", effect: "Goedkopere verpakking, testers en bonders"),
    FieldSpec(id: "memory", name: "Geheugentechnologie", icon: "memorychip", effect: "Goedkopere geheugenfabriek, hogere marge"),
    FieldSpec(id: "display", name: "Displaytechnologie", icon: "display", effect: "Goedkopere schermfabriek, hogere marge"),
    FieldSpec(id: "power", name: "Energie & accu's", icon: "battery.100", effect: "Goedkopere accu- en power-IC-sectie"),
    FieldSpec(id: "assembly", name: "Productieautomatisering", icon: "gearshape.2", effect: "Goedkopere assemblagelijnen, hogere apparaatmarge"),
    FieldSpec(id: "software", name: "Software & AI", icon: "chevron.left.forwardslash.chevron.right", effect: "Goedkopere software-/cloudsectie en snellere softwareontwikkeling"),
    FieldSpec(id: "rnd", name: "Fundamenteel onderzoek", icon: "atom", effect: "Goedkoper en sneller onderzoek, minder kosten voor IP"),
]
let fieldById: [String: FieldSpec] = Dictionary(uniqueKeysWithValues: fieldSpecs.map { ($0.id, $0) })

func fieldForCategory(_ cat: String) -> String {
    switch cat {
    case "Procesnodes": return "litho"
    case "Architectuur", "Kernen", "Cache", "Integratie": return "design"
    case "Zuinigheid": return "power"
    case "Packaging": return "packaging"
    case "Kwaliteit", "Productie": return "process"
    default: return "rnd"
    }
}

/// Staffelkorting: hoe meer je in één keer koopt, hoe goedkoper per stuk.
func bulkFactor(_ n: Int, rate: Double = 0.03, cap: Double = 0.30) -> Double {
    1 - min(cap, rate * Double(max(0, n - 1)))
}

// MARK: - Apparatuur (prijzen verankerd aan echte waarden, per jaar geïnterpoleerd)

struct ToolSpec: Identifiable {
    let id: String, name: String, icon: String, field: String
    let needs: String?            // onderzoek dat eerst klaar moet zijn
    let needsDivision: String?    // sectie die eerst gebouwd moet zijn
    let year: Double
    let anchors: [(Double, Double)]   // (jaar, prijs per stuk in $)
    let maxOwned: Int
    let effect: String
    let real: String              // toelichting op de echte prijs
}

let toolSpecs: [ToolSpec] = [
    ToolSpec(id: "metrology", name: "Inspectie & metrologie", icon: "scope", field: "process", needs: "m1", needsDivision: nil, year: 1980,
             anchors: [(1980, 0.4e6), (2000, 2e6), (2024, 3.4e6)], maxOwned: 20,
             effect: "+1,5% yield-rijpheid per stuk (max +30%)", real: "Gemiddeld circa $3,4 mln per tool in 2024 (marktonderzoek); leading-edge tools duurder."),
    ToolSpec(id: "ate", name: "Chiptesters (ATE)", icon: "checkmark.seal", field: "packaging", needs: "q1", needsDivision: nil, year: 1975,
             anchors: [(1975, 0.5e6), (1995, 1.5e6), (2024, 3e6)], maxOwned: 30,
             effect: "−1,5% test- en verpakkingskosten per stuk (max −30%)", real: "Een testsysteem uit de jaren 70 kostte meer dan $500k; moderne testers schatten we op enkele miljoenen."),
    ToolSpec(id: "eda", name: "EDA- en simulatieserver", icon: "server.rack", field: "design", needs: "u_eda", needsDivision: nil, year: 1982,
             anchors: [(1982, 0.1e6), (1995, 0.8e6), (2010, 6e6), (2024, 40e6)], maxOwned: 20,
             effect: "−2,5% ontwikkelkosten en −2% ontwikkeltijd per stuk (max −40%)", real: "Schatting: van een werkstation naar een rekenfarm met duizenden cores."),
    ToolSpec(id: "emulator", name: "Hardware-emulator", icon: "cpu", field: "design", needs: "q2", needsDivision: nil, year: 1998,
             anchors: [(1998, 1e6), (2010, 10e6), (2024, 60e6)], maxOwned: 10,
             effect: "−7% kans op erratum per stuk (max −50%)", real: "Schatting: emulatiesystemen voor chipverificatie kosten tientallen miljoenen."),
    ToolSpec(id: "bonder", name: "Packaginglijn (bonders)", icon: "link", field: "packaging", needs: "pk1", needsDivision: nil, year: 1998,
             anchors: [(1998, 0.8e6), (2012, 3e6), (2024, 8e6)], maxOwned: 20,
             effect: "−2% verpakkingskosten per stuk (max −30%)", real: "Schatting: flip-chip- en hybrid-bonders van enkele tot tientallen miljoenen."),
    ToolSpec(id: "smt", name: "Assemblagelijn (SMT)", icon: "wrench.and.screwdriver", field: "assembly", needs: "u_assembly", needsDivision: "assembly", year: 1975,
             anchors: [(1975, 0.15e6), (1995, 0.6e6), (2024, 2e6)], maxOwned: 30,
             effect: "+0,4 procentpunt apparaatmarge per lijn (max +8)", real: "Schatting: een volledige SMT-lijn kost circa $1–3 mln."),
    ToolSpec(id: "memline", name: "Geheugenlijn (DRAM/NAND)", icon: "memorychip", field: "memory", needs: "u_memory", needsDivision: "memory", year: 1972,
             anchors: [(1972, 2e6), (1995, 300e6), (2010, 2e9), (2024, 8e9)], maxOwned: 5,
             effect: "+12% geheugenomzet per lijn", real: "Schatting: een geheugenfab kost enkele miljarden dollars."),
    ToolSpec(id: "glass", name: "Schermlijn (LCD/OLED)", icon: "display", field: "display", needs: "u_display", needsDivision: "display", year: 1990,
             anchors: [(1990, 60e6), (2005, 1.5e9), (2024, 3.5e9)], maxOwned: 5,
             effect: "+12% schermomzet per lijn", real: "Schatting: een moderne glazen-schermfabriek kost $2–5 mld."),
    ToolSpec(id: "rack", name: "Serverrek (cloud)", icon: "server.rack", field: "software", needs: "u_cloud", needsDivision: "cloud", year: 2006,
             anchors: [(2006, 0.05e6), (2020, 0.5e6), (2025, 3e6)], maxOwned: 500,
             effect: "+0,3% cloudomzet per rek (max +100%)", real: "Rekken variëren van tientallen duizenden tot circa $3 mln voor AI-racks."),
    ToolSpec(id: "aicluster", name: "AI-trainingscluster", icon: "brain", field: "software", needs: "u_ml", needsDivision: "software", year: 2012,
             anchors: [(2012, 2e6), (2016, 20e6), (2023, 300e6), (2030, 1e9)], maxOwned: 10,
             effect: "AI-modellen leren 25% sneller en AI-/datacenterchips +0,03 score per cluster (max +0,2)", real: "Duizenden GPU's à $25–30k per stuk kosten al snel enkele honderden miljoenen."),
]
let toolById: [String: ToolSpec] = Dictionary(uniqueKeysWithValues: toolSpecs.map { ($0.id, $0) })

func interpolatePrice(_ anchors: [(Double, Double)], _ y: Double) -> Double {
    guard let first = anchors.first, let last = anchors.last else { return 0 }
    if y <= first.0 { return first.1 }
    if y >= last.0 { return last.1 * pow(1.02, y - last.0) }
    for i in 1..<anchors.count where y <= anchors[i].0 {
        let (y0, p0) = anchors[i - 1], (y1, p1) = anchors[i]
        let t = (y - y0) / (y1 - y0)
        return p0 * pow(p1 / p0, t)
    }
    return last.1
}

/// Duizend wafers per maand die één lithografiescanner aankan, per procesnode.
let scannerThroughput: [Double] = [0.5, 0.6, 0.8, 1.0, 1.2, 1.5, 2, 2.5, 3, 3.5, 4, 4.5, 4.5, 4, 4, 3.5, 3.5, 3.5, 3, 3, 3, 3, 2.5, 2.5, 2.5]

// MARK: - Klantopdrachten

enum ContractStatus: String, Codable { case offered, accepted, active, failed, completed, expired }

struct Contract: Codable, Identifiable {
    var id: Int
    var client: String
    var seg: String
    var perfReq: Double          // minimale prestaties (absoluut)
    var maxPower: Double         // maximale warmteproductie (W)
    var minRel: Double           // minimale betrouwbaarheid
    var minArch: Int             // compatibiliteit: minimaal deze architectuur
    var minEco: Int              // compatibiliteit: softwareplatform van minstens dit niveau
    var feature: String?         // vereiste technologie (onderzoek-id)
    var qty: Double              // stuks per maand
    var price: Double            // vaste prijs per stuk
    var nre: Double              // vergoeding bij goedgekeurd sample
    var duration: Int            // looptijd in maanden
    var deadlineMonths: Int      // tijd om een sample te leveren
    var expiresT: Int            // aanbod vervalt
    var deadlineT = 0
    var status: ContractStatus = .offered
    var attempts = 0
    var productId: Int?
    var startT = 0
    var endT = 0
    var shortMonths = 0
    var report: [String] = []
    var earned = 0.0
}

let clientNames: [String: [String]] = [
    "calc": ["Casio-achtig Kalkulator", "Rekenwerk NV", "Pocketcalc Inc."],
    "home": ["Tandem Home Computers", "Atarium", "Commodus"],
    "pc": ["Dellux", "Compaqt", "Hewlett-Parker"],
    "console": ["Nintendoo", "Sega-Sony Games", "Atari Plus"],
    "server": ["Sun Systemen", "Big Blue Servers", "Rackspace Corp."],
    "laptop": ["Pearbook", "Lenova", "Thinkpadd"],
    "auto": ["Voltra Motors", "Bavarian Auto", "Toyoda Parts"],
    "phone": ["Pear Devices", "Nokio", "Helio Mobile"],
    "iot": ["Wearable Labs", "SmartHome Co.", "Sensorium"],
    "dc": ["Nimbus Cloud", "Hyperscale Inc.", "Gigacloud"],
    "ai": ["DeepThought AI", "Cortex Labs", "Neuronix"],
]

// MARK: - Software en AI

enum SwKind: String, Codable, CaseIterable, Identifiable {
    case os, compiler, devtools, aiModel
    var id: String { rawValue }
    var title: String {
        switch self { case .os: return "Besturingssysteem"; case .compiler: return "Compilers & drivers"; case .devtools: return "Ontwikkeltools"; case .aiModel: return "AI-model" }
    }
    var needs: String {
        switch self { case .os, .compiler: return "u_software"; case .devtools: return "u_eda"; case .aiModel: return "u_ml" }
    }
    var startCost: Double { switch self { case .os: return 1.0; case .compiler: return 0.6; case .devtools: return 0.5; case .aiModel: return 1.5 } }
    var revenueWeight: Double { switch self { case .os: return 1.0; case .compiler: return 0.5; case .devtools: return 0.4; case .aiModel: return 1.2 } }
    func relevance(_ seg: String) -> Double {
        switch self {
        case .os:
            return ["pc": 0.2, "laptop": 0.2, "phone": 0.2, "server": 0.15, "home": 0.15, "dc": 0.1, "console": 0.1, "iot": 0.08][seg] ?? 0
        case .compiler:
            return ["dc": 0.12, "ai": 0.12, "server": 0.1][seg] ?? 0.08
        case .devtools:
            return 0.06
        case .aiModel:
            return ["ai": 0.25, "dc": 0.15, "phone": 0.12, "auto": 0.12, "laptop": 0.1, "pc": 0.06, "iot": 0.08][seg] ?? 0
        }
    }
}

enum SwLicense: String, Codable, CaseIterable, Identifiable {
    case internalOnly, licensed, openSource, saas
    var id: String { rawValue }
    var title: String {
        switch self {
        case .internalOnly: return "Alleen eigen apparaten"
        case .licensed: return "Licentie aan andere bedrijven"
        case .openSource: return "Open source"
        case .saas: return "Cloud-abonnement (SaaS)"
        }
    }
    var blurb: String {
        switch self {
        case .internalOnly: return "Volle voorsprong voor je eigen chips en apparaten, geen inkomsten."
        case .licensed: return "Licentie-inkomsten, maar concurrenten profiteren mee: 60% van het voordeel."
        case .openSource: return "Geen inkomsten, wel merk, grotere community (groeit 30% sneller) en 80% van het voordeel."
        case .saas: return "Abonnementen via je cloud (cloud-sectie vereist): inkomsten en 70% van het voordeel."
        }
    }
    var factor: Double { switch self { case .internalOnly: return 1; case .licensed: return 0.6; case .openSource: return 0.8; case .saas: return 0.7 } }
}

struct SoftwareProject: Codable, Identifiable {
    var id: Int
    var name: String
    var kind: SwKind
    var license: SwLicense
    var quality = 5.0        // 0–100
    var team = 1             // 0–3 ontwikkelaarsteams
    var revenue = 0.0        // laatste maand
}
