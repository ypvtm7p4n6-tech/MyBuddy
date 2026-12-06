import Foundation

// MARK: - Statische spelgegevens (tijdlijn 1971–2040)

let startYear = 1971.0
let endYear = 2040.0

struct NodeSpec {
    let name: String
    let year: Double      // jaar waarin de industrie dit node haalt
    let dens: Double      // miljoen transistors per mm²
    let fmax: Double      // maximale kloksnelheid (GHz)
    let wafer: Double     // foundry-waferprijs ($)
    let capex: Double     // fab-kosten per 1000 wafers/maand (mln $)
    let pd: Double        // vermogensdichtheid (W/mm² bij volle klok)
}

private let nodeNames = ["10 µm", "6 µm", "3 µm", "1,5 µm", "1 µm", "800 nm", "500 nm", "350 nm", "250 nm", "180 nm", "130 nm", "90 nm", "65 nm", "45 nm", "32 nm", "22 nm", "14 nm", "10 nm", "7 nm", "5 nm", "3 nm", "2 nm", "1,4 nm", "1 nm", "0,7 nm"]
private let nodeYears: [Double] = [1971, 1974, 1977, 1982, 1985, 1989, 1993, 1995, 1997, 1999, 2001, 2004, 2006, 2008, 2010, 2012, 2015, 2017, 2019, 2021, 2023, 2025, 2028, 2031, 2034]
private let nodeDens: [Double] = [0.0002, 0.0004, 0.001, 0.004, 0.006, 0.015, 0.03, 0.07, 0.13, 0.3, 0.6, 1.4, 2.5, 3.2, 4.5, 8, 25, 45, 90, 135, 190, 250, 320, 400, 500]
private let nodeFmax: [Double] = [0.001, 0.003, 0.008, 0.025, 0.04, 0.07, 0.1, 0.2, 0.4, 1.0, 2.0, 3.2, 3.6, 3.8, 4.0, 4.2, 4.5, 4.7, 4.9, 5.1, 5.3, 5.5, 5.6, 5.8, 6.0]
private let nodeWafer: [Double] = [30, 40, 60, 100, 140, 200, 400, 600, 800, 1000, 2500, 3000, 3500, 4000, 4000, 4500, 5500, 7000, 9500, 15000, 20000, 28000, 38000, 50000, 65000]
private let nodeCapex: [Double] = [0.6, 0.8, 1.1, 1.6, 2.2, 3, 4.5, 7, 10, 15, 22, 32, 45, 60, 80, 105, 135, 180, 250, 330, 420, 520, 620, 720, 830]
private let nodePd: [Double] = [0.02, 0.025, 0.03, 0.04, 0.05, 0.07, 0.1, 0.15, 0.22, 0.35, 0.5, 0.7, 0.65, 0.6, 0.55, 0.5, 0.45, 0.42, 0.4, 0.38, 0.36, 0.34, 0.32, 0.3, 0.28]

let nodeTable: [NodeSpec] = (0..<nodeNames.count).map {
    NodeSpec(name: nodeNames[$0], year: nodeYears[$0], dens: nodeDens[$0], fmax: nodeFmax[$0],
             wafer: nodeWafer[$0], capex: nodeCapex[$0], pd: nodePd[$0])
}

func waferArea(_ node: Int) -> Double {
    node <= 2 ? 2000 : node <= 5 ? 7000 : node <= 9 ? 31400 : 70700
}

struct ArchSpec { let name: String; let year: Double; let ipc: Double; let tr: Double }
let archTable: [ArchSpec] = [
    ArchSpec(name: "4-bit CPU", year: 1971, ipc: 0.06, tr: 0.0023),
    ArchSpec(name: "8-bit CPU", year: 1974, ipc: 0.10, tr: 0.006),
    ArchSpec(name: "16-bit CPU", year: 1979, ipc: 0.18, tr: 0.03),
    ArchSpec(name: "32-bit CPU", year: 1985, ipc: 0.35, tr: 0.28),
    ArchSpec(name: "Pipelining (RISC)", year: 1989, ipc: 0.8, tr: 1.1),
    ArchSpec(name: "Superscalair", year: 1993, ipc: 1.5, tr: 3.1),
    ArchSpec(name: "Out-of-order", year: 1996, ipc: 2.2, tr: 6),
    ArchSpec(name: "Diepe pijplijn + SIMD", year: 2000, ipc: 2.4, tr: 20),
    ArchSpec(name: "64-bit", year: 2003, ipc: 2.8, tr: 30),
    ArchSpec(name: "Zuinige multicore-kern", year: 2006, ipc: 3.2, tr: 40),
    ArchSpec(name: "Brede OoO-kern", year: 2010, ipc: 4.0, tr: 60),
    ArchSpec(name: "Hybride kernen (big.LITTLE)", year: 2014, ipc: 4.6, tr: 80),
    ArchSpec(name: "Mega-brede decode", year: 2019, ipc: 5.6, tr: 120),
    ArchSpec(name: "Volgende-gen kern 2025", year: 2025, ipc: 6.5, tr: 160),
    ArchSpec(name: "Volgende-gen kern 2033", year: 2033, ipc: 7.5, tr: 200),
]

// MARK: - Markten (segmenten)

struct Segment: Identifiable {
    let id: String, name: String, icon: String
    let start: Double
    let vmax: Double, ymid: Double, w: Double          // volume: logistische groei (stuks/maand)
    let p0: Double, p1: Double, ym: Double, wp: Double  // referentieprijs van een chip
    let pw0: Double, pwMax: Double                      // vermogensbudget (W)
    let wPerf: Double, wEff: Double, wPrice: Double, wRel: Double
    let relReq: Double, accelK: Double, dm: Double      // dm: apparaatprijs als veelvoud van chipprijs
    let typCores: Int, typCache: Int, typAccel: Double, typArea: Double
    let blurb: String
}

let segments: [Segment] = [
    Segment(id: "calc", name: "Rekenmachines & embedded", icon: "plus.forwardslash.minus", start: 1971, vmax: 3e6, ymid: 1979, w: 2.5, p0: 12, p1: 3, ym: 1978, wp: 3, pw0: 1.5, pwMax: 1.5, wPerf: 0.15, wEff: 0.6, wPrice: 1.3, wRel: 0.3, relReq: 0.85, accelK: 0, dm: 3, typCores: 1, typCache: 0, typAccel: 0, typArea: 20, blurb: "Goedkoop en zuinig. Prestaties doen er nauwelijks toe."),
    Segment(id: "home", name: "Thuiscomputers", icon: "house", start: 1977, vmax: 4e6, ymid: 1988, w: 3, p0: 12, p1: 20, ym: 1985, wp: 4, pw0: 2, pwMax: 6, wPerf: 0.6, wEff: 0.3, wPrice: 1.1, wRel: 0.3, relReq: 0.85, accelK: 0.5, dm: 5, typCores: 1, typCache: 1, typAccel: 0.1, typArea: 60, blurb: "De hobbycomputer-golf: prijs en prestaties tellen even zwaar."),
    Segment(id: "pc", name: "Desktop-pc's", icon: "desktopcomputer", start: 1981, vmax: 25e6, ymid: 2000, w: 3.3, p0: 25, p1: 130, ym: 1992, wp: 5, pw0: 2, pwMax: 125, wPerf: 1.2, wEff: 0.5, wPrice: 1.1, wRel: 0.5, relReq: 0.88, accelK: 1.2, dm: 6, typCores: 8, typCache: 3, typAccel: 0.2, typArea: 250, blurb: "Het kernsegment: prestaties winnen, mits je koeling aankan."),
    Segment(id: "console", name: "Spelcomputers", icon: "gamecontroller", start: 1983, vmax: 6e6, ymid: 2000, w: 5, p0: 20, p1: 90, ym: 2005, wp: 6, pw0: 3, pwMax: 120, wPerf: 0.9, wEff: 0.3, wPrice: 0.9, wRel: 0.4, relReq: 0.88, accelK: 5, dm: 4, typCores: 8, typCache: 3, typAccel: 0.45, typArea: 350, blurb: "Grafische kracht (geïntegreerde GPU) is hier koning."),
    Segment(id: "server", name: "Servers & workstations", icon: "server.rack", start: 1987, vmax: 1.2e6, ymid: 2008, w: 6, p0: 150, p1: 1000, ym: 2000, wp: 6, pw0: 8, pwMax: 250, wPerf: 1.4, wEff: 0.6, wPrice: 0.7, wRel: 1.0, relReq: 0.94, accelK: 0.8, dm: 3, typCores: 64, typCache: 4, typAccel: 0.05, typArea: 500, blurb: "Weinig stuks, hoge prijs, betrouwbaarheid (ECC) telt zwaar."),
    Segment(id: "laptop", name: "Laptops", icon: "laptopcomputer", start: 1992, vmax: 20e6, ymid: 2010, w: 4.5, p0: 120, p1: 140, ym: 2000, wp: 5, pw0: 2, pwMax: 45, wPerf: 0.9, wEff: 1.1, wPrice: 1.0, wRel: 0.5, relReq: 0.88, accelK: 1, dm: 8, typCores: 8, typCache: 3, typAccel: 0.25, typArea: 160, blurb: "Batterijduur wint: zuinigheid is net zo belangrijk als snelheid."),
    Segment(id: "auto", name: "Automotive", icon: "car", start: 1993, vmax: 40e6, ymid: 2018, w: 9, p0: 3, p1: 50, ym: 2020, wp: 5, pw0: 1, pwMax: 30, wPerf: 0.5, wEff: 0.7, wPrice: 0.9, wRel: 2.0, relReq: 0.96, accelK: 2, dm: 12, typCores: 8, typCache: 2, typAccel: 0.3, typArea: 150, blurb: "Betrouwbaarheid boven alles; trage maar enorme groei naar zelfrijdende auto's."),
    Segment(id: "phone", name: "Telefoons", icon: "iphone", start: 1998, vmax: 160e6, ymid: 2010, w: 3.5, p0: 3, p1: 30, ym: 2008, wp: 3, pw0: 0.4, pwMax: 6, wPerf: 0.8, wEff: 1.4, wPrice: 1.1, wRel: 0.5, relReq: 0.88, accelK: 2, dm: 10, typCores: 8, typCache: 2, typAccel: 0.45, typArea: 110, blurb: "Enorme volumes na de smartphone-revolutie; elke milliwatt telt."),
    Segment(id: "dc", name: "Datacenters", icon: "building.2", start: 2006, vmax: 1.4e6, ymid: 2017, w: 5, p0: 800, p1: 3500, ym: 2018, wp: 5, pw0: 80, pwMax: 350, wPerf: 1.5, wEff: 1.0, wPrice: 0.6, wRel: 1.0, relReq: 0.94, accelK: 1.5, dm: 3, typCores: 128, typCache: 5, typAccel: 0.1, typArea: 750, blurb: "Hyperscalers kopen kernen per rack; prestaties per watt winnen."),
    Segment(id: "iot", name: "IoT & wearables", icon: "applewatch", start: 2010, vmax: 90e6, ymid: 2023, w: 5, p0: 1.2, p1: 3.5, ym: 2020, wp: 6, pw0: 0.03, pwMax: 0.3, wPerf: 0.2, wEff: 1.6, wPrice: 1.4, wRel: 0.5, relReq: 0.88, accelK: 1, dm: 8, typCores: 1, typCache: 1, typAccel: 0.1, typArea: 15, blurb: "Minuscule, spotgoedkope chips op batterijen."),
    Segment(id: "ai", name: "AI-versnellers", icon: "brain", start: 2016, vmax: 0.9e6, ymid: 2027, w: 3.5, p0: 2500, p1: 20000, ym: 2025, wp: 3, pw0: 150, pwMax: 700, wPerf: 1.8, wEff: 0.8, wPrice: 0.5, wRel: 0.6, relReq: 0.9, accelK: 40, dm: 2, typCores: 8, typCache: 3, typAccel: 0.85, typArea: 800, blurb: "Reuzenchips met HBM-geheugen; marges zijn gigantisch."),
]
let segmentById: [String: Segment] = Dictionary(uniqueKeysWithValues: segments.map { ($0.id, $0) })

// MARK: - Onderzoek

struct Fx {
    var node: Int? = nil
    var arch: Int? = nil
    var cores: Int? = nil
    var cache: Int? = nil
    var accel: Double? = nil
    var pow: Double? = nil
    var rel: Double? = nil
    var relSegs: [String] = []
    var yieldM: Double? = nil
    var pk: Double? = nil
    var chiplet = false
    var hbm = false
    var euv = false
    var highna = false
    var bug: Double? = nil
}

struct ResearchItem: Identifiable {
    let id: String, cat: String, name: String, desc: String
    let ind: Double        // jaar waarin de industrie dit haalt
    let cost: Double       // veelvoud van E (maandelijkse marktschaal)
    let dur: Int           // maanden
    let req: [String]
    let fx: Fx
    var availableFrom: Double { ind - 2 }
}

let researchItems: [ResearchItem] = {
    var r: [ResearchItem] = []
    func add(_ id: String, _ cat: String, _ name: String, _ ind: Double, _ cost: Double, _ dur: Int, _ fx: Fx, _ req: [String] = [], _ desc: String = "") {
        r.append(ResearchItem(id: id, cat: cat, name: name, desc: desc, ind: ind, cost: cost, dur: dur, req: req, fx: fx))
    }
    for i in 1..<nodeTable.count {
        add("n\(i)", "Procesnodes", "\(nodeTable[i].name)-proces", nodeTable[i].year, 0.5 + 0.06 * Double(i), 3 + i * 2 / 5,
            Fx(node: i), i > 1 ? ["n\(i - 1)"] : [], "Ontwerpkit en procestechnologie voor \(nodeTable[i].name).")
    }
    for j in 1..<archTable.count {
        add("a\(j)", "Architectuur", archTable[j].name, archTable[j].year, 0.7 + 0.1 * Double(j), 4 + j / 2,
            Fx(arch: j), j > 1 ? ["a\(j - 1)"] : [], "Nieuwe kernarchitectuur: hogere IPC, grotere kern.")
    }
    let cores: [(Int, Double)] = [(2, 2001), (4, 2005), (8, 2010), (16, 2014), (32, 2018), (64, 2021), (128, 2025), (256, 2030), (512, 2036)]
    for (k, (n, y)) in cores.enumerated() {
        add("c\(n)", "Kernen", "\(n) kernen", y, 0.6 + 0.12 * Double(k), 5, Fx(cores: n), k == 0 ? ["a7"] : ["c\(cores[k - 1].0)"], "Maximaal \(n) kernen per chip.")
    }
    let caches: [(Int, Double, String)] = [(1, 1985, "On-chip L1-cache"), (2, 1993, "L2-cache"), (3, 2003, "L3-cache"), (4, 2012, "Grote eDRAM-cache"), (5, 2021, "3D-gestapelde cache")]
    for (l, y, n) in caches {
        add("k\(l)", "Cache", n, y, 0.5 + 0.1 * Double(l), 4, Fx(cache: l), l == 1 ? ["a3"] : ["k\(l - 1)"], "Cache-niveau \(l): meer prestaties, meer oppervlak.")
    }
    add("p1", "Zuinigheid", "Low-power CMOS", 1978, 0.4, 4, Fx(pow: 0.9))
    add("p2", "Zuinigheid", "Clock gating", 1998, 0.5, 4, Fx(pow: 0.92), ["p1"])
    add("p3", "Zuinigheid", "DVFS & multi-Vt", 2003, 0.6, 5, Fx(pow: 0.9), ["p2"])
    add("p4", "Zuinigheid", "High-k metal gate", 2007, 0.8, 5, Fx(pow: 0.9), ["p3"])
    add("p5", "Zuinigheid", "FinFET-transistors", 2012, 1.1, 6, Fx(pow: 0.8), ["p4", "n15"])
    add("p6", "Zuinigheid", "Gate-all-around", 2023, 1.5, 6, Fx(pow: 0.85), ["p5", "n20"])
    add("p7", "Zuinigheid", "Backside power delivery", 2026, 1.6, 6, Fx(pow: 0.9), ["p6"])
    add("s1", "Integratie", "SoC-integratie", 1992, 0.7, 5, Fx(accel: 0.12), ["a4"], "Tot 12% van de chip als geïntegreerde extra's (grafisch, modem).")
    add("s2", "Integratie", "Geïntegreerde GPU", 2005, 0.9, 6, Fx(accel: 0.3), ["s1"], "Tot 30% accelerator.")
    add("s3", "Integratie", "NPU / AI-engine", 2016, 1.2, 6, Fx(accel: 0.5), ["s2"], "Tot 50% accelerator.")
    add("s4", "Integratie", "AI-accelerator-architectuur", 2018, 1.5, 7, Fx(accel: 0.85), ["s3"], "Tot 85% accelerator: nodig voor serieuze AI-chips.")
    add("pk1", "Packaging", "Flip-chip packaging", 1998, 0.5, 4, Fx(pk: 0.9))
    add("pk2", "Packaging", "2.5D-interposer", 2012, 0.9, 5, Fx(pk: 0.92), ["pk1"])
    add("chiplet", "Packaging", "Chiplets", 2019, 1.4, 7, Fx(chiplet: true), ["pk2", "n18"], "Grotere chips met veel betere yield.")
    add("hbm", "Packaging", "3D-stapeling / HBM", 2020, 1.5, 7, Fx(hbm: true), ["chiplet"], "Datacenter- en AI-chips krijgen +25% prestaties.")
    add("q1", "Kwaliteit", "Design-for-test", 1980, 0.4, 3, Fx(rel: 0.02, bug: 0.7))
    add("q2", "Kwaliteit", "Formele verificatie", 1998, 0.6, 4, Fx(rel: 0.03, bug: 0.5), ["q1"])
    add("q3", "Kwaliteit", "ECC & RAS", 1995, 0.6, 4, Fx(rel: 0.04, relSegs: ["server", "dc", "ai"]))
    add("q4", "Kwaliteit", "ISO 26262-veiligheid", 2005, 0.8, 5, Fx(rel: 0.06, relSegs: ["auto"]))
    add("q5", "Kwaliteit", "Hardwarebeveiliging", 2018, 0.9, 5, Fx(rel: 0.03), ["q2"])
    add("m1", "Productie", "Yield-learning", 1980, 0.5, 4, Fx(yieldM: 1.3))
    add("m2", "Productie", "Geavanceerde procesbesturing", 1995, 0.7, 5, Fx(yieldM: 1.25), ["m1"])
    add("m3", "Productie", "AI-yieldbeheer", 2018, 1.0, 5, Fx(yieldM: 1.2), ["m2"])
    add("euv", "Productie", "EUV-lithografie", 2016, 1.6, 8, Fx(euv: true), ["n16"], "Nodig om je eigen fab naar 7 nm of kleiner te ombouwen.")
    add("highna", "Productie", "High-NA EUV", 2024, 2.0, 8, Fx(highna: true), ["euv"], "Nodig om je eigen fab naar 1,4 nm of kleiner te ombouwen.")
    // Bedrijfsonderdelen: eerst ontwikkelen, dan pas bouwen
    let units: [(String, String, Double, Double, String)] = [
        ("u_memory", "Geheugenproductie", 1972, 0.6, "Ontsluit de geheugensectie (DRAM/NAND) en geheugenlijnen."),
        ("u_assembly", "Apparaatassemblage", 1975, 0.5, "Ontsluit de assemblagesectie en SMT-lijnen."),
        ("u_packaging", "Eigen packaging & test", 1978, 0.5, "Ontsluit de packagingsectie (OSAT)."),
        ("u_ip", "Licentiemodel voor ontwerpen", 1978, 0.4, "Ontsluit de sectie IP-licenties."),
        ("u_software", "Systeemsoftware", 1982, 0.6, "Ontsluit de softwaresectie: besturingssystemen en compilers."),
        ("u_eda", "Elektronisch ontwerpen (EDA)", 1982, 0.5, "Ontsluit EDA-servers en ontwikkeltools."),
        ("u_equipment", "Machinebouw", 1985, 0.8, "Ontsluit de equipmentsectie."),
        ("u_materials", "Halfgeleidermaterialen", 1985, 0.6, "Ontsluit de sectie materialen & chemie."),
        ("u_foundry", "Foundrymodel", 1987, 0.6, "Ontsluit foundry-diensten voor andere bedrijven."),
        ("u_display", "Schermtechnologie", 1990, 0.8, "Ontsluit de schermsectie en schermlijnen."),
        ("u_battery", "Accu- en powertechnologie", 1995, 0.6, "Ontsluit de sectie accu's & power-ICs."),
        ("u_cloud", "Cloudplatform", 2006, 1.0, "Ontsluit de cloudsectie, serverrekken en SaaS."),
        ("u_ml", "Machine learning", 2012, 1.0, "Ontsluit AI-modellen en AI-trainingsclusters."),
        ("u_llm", "Grote taalmodellen", 2018, 1.4, "AI-modellen worden 50% krachtiger."),
    ]
    for (id, name, y, c, d) in units {
        add(id, "Bedrijfsonderdelen", name, y, c, 4, Fx(), id == "u_llm" ? ["u_ml"] : [], d)
    }
    return r
}()
let researchById: [String: ResearchItem] = Dictionary(uniqueKeysWithValues: researchItems.map { ($0.id, $0) })

// MARK: - Secties (divisies)

struct DivSpec: Identifiable {
    let id: String, name: String, icon: String, desc: String, effect: String
    let year: Double, maxLevel: Int, costMult: Double
    let field: String             // onderzoeksveld dat de bouwkosten verlaagt
    let needs: String             // onderzoek dat eerst klaar moet zijn
}
let divSpecs: [DivSpec] = [
    DivSpec(id: "memory", name: "Geheugen (DRAM/NAND)", icon: "memorychip", desc: "Eigen RAM- en flashfabriek. Zeer cyclisch: boom en bust.", effect: "Winst hangt af van de geheugencyclus. Verhoogt marges van je apparaten en de prestaties van datacenter-/AI-chips (HBM).", year: 1972, maxLevel: 5, costMult: 8, field: "memory", needs: "u_memory"),
    DivSpec(id: "packaging", name: "Packaging & test (OSAT)", icon: "shippingbox", desc: "Eigen verpakkings- en testlijnen.", effect: "−10% packagingkosten per niveau en omzet uit klantwerk.", year: 1978, maxLevel: 4, costMult: 4, field: "packaging", needs: "u_packaging"),
    DivSpec(id: "assembly", name: "Assemblage & apparaten", icon: "wrench.and.screwdriver", desc: "Bouw zelf rekenmachines, pc's, laptops, telefoons en auto-modules met je eigen chips.", effect: "Elk niveau verwerkt 20% van je chips in eigen apparaten: grotere omzet, extra marge.", year: 1975, maxLevel: 5, costMult: 5, field: "assembly", needs: "u_assembly"),
    DivSpec(id: "software", name: "Software & ecosysteem", icon: "chevron.left.forwardslash.chevron.right", desc: "Besturingssystemen, compilers, drivers, ontwikkeltools en AI-modellen.", effect: "Elk niveau geeft ruimte voor één softwareproject (zie Software & AI). Eigen software maakt je chips aantrekkelijker.", year: 1982, maxLevel: 5, costMult: 4, field: "software", needs: "u_software"),
    DivSpec(id: "equipment", name: "Equipment & tooling", icon: "gearshape.2", desc: "Eigen machinebouw voor fabs.", effect: "−6% fab-bouwkosten per niveau en omzet uit machineverkoop.", year: 1985, maxLevel: 5, costMult: 9, field: "litho", needs: "u_equipment"),
    DivSpec(id: "foundry", name: "Foundry-diensten", icon: "building.columns", desc: "Verkoop ongebruikte fabcapaciteit aan andere chipbedrijven.", effect: "Ongebruikte wafers leveren omzet op (1/3 van de overcapaciteit per niveau).", year: 1987, maxLevel: 3, costMult: 3, field: "process", needs: "u_foundry"),
    DivSpec(id: "display", name: "Schermen (LCD/OLED)", icon: "display", desc: "Eigen schermfabriek voor laptops en telefoons.", effect: "Verhoogt de marge van je apparaten (pc, laptop, telefoon, console).", year: 1990, maxLevel: 4, costMult: 7, field: "display", needs: "u_display"),
    DivSpec(id: "battery", name: "Accu's & power-ICs", icon: "battery.100", desc: "Batterijen en voedingschips.", effect: "+0,04 marktscore per niveau in telefoon, laptop, IoT en auto.", year: 1995, maxLevel: 4, costMult: 5, field: "power", needs: "u_battery"),
    DivSpec(id: "cloud", name: "Cloud & datacenters", icon: "cloud", desc: "Verhuur rekenkracht op je eigen chips.", effect: "Omzet groeit met de cloudmarkt; +0,04 score per niveau in datacenter en AI.", year: 2006, maxLevel: 5, costMult: 12, field: "software", needs: "u_cloud"),
    DivSpec(id: "ip", name: "IP-licenties", icon: "doc.badge.gearshape", desc: "Verkoop je architectuur en ontwerpblokken in licentie (zoals ARM).", effect: "Royalty's die groeien met je architectuurvoorsprong; halveert kosten van patentclaims.", year: 1980, maxLevel: 4, costMult: 3, field: "design", needs: "u_ip"),
    DivSpec(id: "materials", name: "Materialen & chemie", icon: "flask", desc: "Eigen siliciumwafers, gassen en fotolak.", effect: "−4% kosten eigen wafers per niveau en tekorten raken je minder.", year: 1985, maxLevel: 4, costMult: 4, field: "process", needs: "u_materials"),
]
let divSpecById: [String: DivSpec] = Dictionary(uniqueKeysWithValues: divSpecs.map { ($0.id, $0) })

// MARK: - Rechtsvormen

enum Legal: String, Codable, CaseIterable, Identifiable {
    case eenmanszaak, bv, inc, ipo
    var id: String { rawValue }
    var title: String {
        switch self {
        case .eenmanszaak: return "Eenmanszaak"
        case .bv: return "BV"
        case .inc: return "Inc. (VS)"
        case .ipo: return "Beursgenoteerd (IPO)"
        }
    }
    var blurb: String {
        switch self {
        case .eenmanszaak: return "Geen oprichtingskosten, geen overhead, maar je bent privé aansprakelijk: een faillissement is meteen game over. Geen dochters, geen investeerders, maximaal niveau 2 per sectie. Hoge belasting bij groei."
        case .bv: return "Beperkte aansprakelijkheid, 19%/25,8% vennootschapsbelasting. Je kunt dochterbedrijven oprichten (holding), investeerders binnenhalen en later naar de beurs."
        case .inc: return "Amerikaanse Inc.: 25% belasting, venture capital met hoge waarderingen, ruimere kredietlijnen. Je kunt dochters oprichten en naar de beurs."
        case .ipo: return "Beursnotering: grote kapitaalinjecties, aandelenkoers en kwartaalcijfers, dividendbeleid. Meer overhead; aandeelhouders straffen tegenvallende resultaten."
        }
    }
    /// Belastingschijven op maandwinst: (bovengrens als veelvoud van E, tarief)
    var brackets: [(Double, Double)] {
        switch self {
        case .eenmanszaak: return [(0.05, 0.20), (.infinity, 0.40)]
        case .bv: return [(0.10, 0.19), (.infinity, 0.258)]
        case .inc: return [(.infinity, 0.25)]
        case .ipo: return [(.infinity, 0.24)]
        }
    }
    var overhead: Double {   // vaste kosten per maand, in E
        switch self { case .eenmanszaak: return 0; case .bv: return 0.010; case .inc: return 0.020; case .ipo: return 0.12 }
    }
    var creditMult: Double {
        switch self { case .eenmanszaak: return 0.5; case .bv: return 1.0; case .inc: return 1.2; case .ipo: return 2.0 }
    }
    var canSub: Bool { self != .eenmanszaak }
    var canEquity: Bool { self != .eenmanszaak }
    var maxDivLevel: Int { self == .eenmanszaak ? 2 : 99 }
    var maxLab: Int { self == .eenmanszaak ? 3 : 8 }
    var personalLiability: Bool { self == .eenmanszaak }
}
