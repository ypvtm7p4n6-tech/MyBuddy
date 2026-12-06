import Foundation

// MARK: - Spelstatus (volledig Codable, dus eenvoudig op te slaan)

struct MonthFlow: Codable { var rev = 0.0, cost = 0.0, capex = 0.0, interco = 0.0 }
struct HistPoint: Codable { var rev = 0.0, pre = 0.0, net = 0.0 }

struct Entity: Codable, Identifiable {
    var id: Int
    var name: String
    var legal: Legal
    var parent: Int?            // nil = moederbedrijf
    var pct: Double = 1         // aandeel dat de moeder bezit (bij dochters)
    var cash: Double
    var debt = 0.0
    var loss = 0.0              // verliesverrekening
    var capexBook = 0.0
    var payout = 0.0            // uitkeringsbeleid (0...1 van nettowinst)
    var guarantee = false       // moeder dekt tekorten
    var negMonths = 0
    var listed = false          // beursgenoteerd dochterbedrijf (carve-out)
    var flow = MonthFlow()
    var hist: [HistPoint] = []  // laatste 24 maanden
    var lastRev: Double { hist.last?.rev ?? 0 }
    var rev12: Double { hist.suffix(12).reduce(0) { $0 + $1.rev } }
    var net12: Double { hist.suffix(12).reduce(0) { $0 + $1.net } }
    var prevRev12: Double { hist.dropLast(12).suffix(12).reduce(0) { $0 + $1.rev } }
}

enum ProductStatus: String, Codable { case dev, sale, retired }

struct Product: Codable, Identifiable {
    var id: Int
    var name: String
    var seg: String
    var node: Int, arch: Int, cores: Int
    var clock: Double, cache: Int, accel: Double
    var test: Int               // 0 = haastig, 1 = normaal, 2 = grondig
    var area = 0.0, trans = 0.0, perf = 0.0, power = 0.0, rel = 0.0
    var devLeft = 0, launchT = 0
    var status: ProductStatus = .dev
    var price = 0.0
    var autoPrice = true
    var bug = false
    // maandcijfers
    var score = 0.0, share = 0.0, demand = 0.0
    var units = 0.0, revenue = 0.0, profit = 0.0
    var totalUnits = 0.0, totalRevenue = 0.0
    var mode = ""               // "eigen fab" / "foundry" / "niet te produceren"
    var contractId: Int?        // ontworpen voor een klantopdracht
}

struct ActiveResearch: Codable { var id: String; var left: Int }
struct FabJob: Codable { var isTech: Bool; var amount: Double; var tech: Int; var left: Int }

struct Fab: Codable {
    var k = 0.6                 // capaciteit in duizend wafers per maand
    var tech = 0                // procesnode van de fab
    var ent = 0
    var queue: [FabJob] = []
    var nodeExp: [String: Int] = [:]   // maanden eigen productie per node
    var used = 0.0              // wafers gebruikt vorige maand
}

struct Rival: Codable, Identifiable {
    var id: String
    var name: String
    var start: Double
    var end: Double?
    var w: [String: Double]
    var base: [String: Double]
    var str: [String: Double]
}

struct Mod: Codable { var key: String; var amt: Double; var until: Int }
struct News: Codable, Identifiable { var id = UUID(); var t: Int; var text: String; var kind: Int = 0 }
struct Pending: Codable { var id: String; var title: String; var text: String; var options: [String] }
struct Hist: Codable { var t: Int; var rev: Double, profit: Double, cash: Double, worth: Double, stock: Double }

struct Stock: Codable {
    var shares = 1e9
    var price = 0.0
    var sentiment = 1.0
    var lastQuarterNet = 0.0
    var acc = 0.0               // winst in het lopende kwartaal
    var expect = 0.0            // verwachting van analisten
}

struct GameState: Codable {
    var companyName: String
    var startYearChosen: Double
    var t = 0                       // maanden sinds jan 1971
    var rng: UInt64 = 0x9E3779B97F4A7C15

    var entities: [Entity] = []
    var nextEntityId = 1
    var founderPct = 1.0
    var personal = 0.0              // privévermogen (uitgekeerd)

    var researchDone: Set<String> = []
    var researchActive: [ActiveResearch] = []

    var labLevel = 1
    var labEnt = 0
    var marketing = 1
    var brand = 0.35

    var fab = Fab()
    var divLevel: [String: Int] = [:]
    var divEnt: [String: Int] = [:]

    var products: [Product] = []
    var nextProductId = 1
    var rivals: [Rival] = []
    var mods: [Mod] = []
    var fired: Set<String> = []
    var memPhase = 0.0
    var stock = Stock()

    // Spelmodi en uitbreidingen
    var difficulty: Difficulty = .normal
    var tempo: Tempo = .marathon
    var fieldLevel: [String: Int] = [:]
    var tools: [String: Int] = [:]
    var contracts: [Contract] = []
    var nextContractId = 1
    var software: [SoftwareProject] = []
    var nextSoftwareId = 1

    var news: [News] = []
    var hist: [Hist] = []
    var pending: Pending?
    var over: String?               // reden van game over
    var finished = false            // 2040 bereikt

    // laatste maandcijfers (voor het dashboard)
    var mRev = 0.0, mProfit = 0.0, mInterco = 0.0
    var segShare: [String: Double] = [:]
    var segDemand: [String: Double] = [:]
    var segRivalA: [String: Double] = [:]
    var utilization = 0.0
    var avgShareCache = 0.0

    var year: Double { startYear + Double(t) / 12 }

    mutating func rand() -> Double {
        rng = rng &+ 0x9E3779B97F4A7C15
        var z = rng
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        z ^= z >> 31
        return Double(z >> 11) / Double(1 << 53)
    }
    mutating func gauss() -> Double {
        var u = 0.0
        for _ in 0..<6 { u += rand() }
        return (u - 3) / 0.7071
    }
    mutating func addLog(_ text: String, kind: Int = 0) {
        news.insert(News(t: t, text: text, kind: kind), at: 0)
        if news.count > 200 { news.removeLast(news.count - 200) }
    }

    func level(_ id: String) -> Int { divLevel[id] ?? 0 }
    func entIndex(_ id: Int) -> Int? { entities.firstIndex { $0.id == id } }
    var root: Entity { entities[0] }
}
