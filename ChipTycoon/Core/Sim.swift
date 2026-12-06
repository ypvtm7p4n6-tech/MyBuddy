import Foundation

// MARK: - Hulpfuncties op de spelstatus

extension GameState {
    var E: Double { scaleE(year) }
    var tech: Tech { techStats(researchDone) }

    func modSum(_ key: String) -> Double { mods.filter { $0.key == key }.reduce(0) { $0 + $1.amt } }
    var econFactor: Double { clamp(1 + modSum("econ"), 0.4, 1.3) }
    func segMod(_ id: String) -> Double { clamp(1 + modSum("econ") + modSum("seg:" + id), 0.2, 2.5) }
    var memIndex: Double { clamp(1 + 0.4 * sin(memPhase) + modSum("mem"), 0.5, 1.6) }
    var capMod: Double { clamp(1 + modSum("cap") * (1 - 0.12 * Double(level("materials"))), 0.2, 1) }
    var devSlots: Int { 1 + (labLevel + 1) / 2 }
    var researchSlots: Int { 1 + labLevel / 2 }
    var foundryPriceMod: Double { 1 + modSum("foundry") }

    mutating func addMod(_ key: String, _ amt: Double, months: Int) { mods.append(Mod(key: key, amt: amt, until: t + months)) }

    /// Bonussen op de marktscore uit secties (software, accu, cloud, geheugen).
    func divisionBonus(_ seg: String) -> Double {
        var b = 0.0
        b += softwareBonus(seg)
        if ["dc", "ai"].contains(seg) { b += toolEffect("aicluster", per: 0.03, cap: 0.2) }
        if ["phone", "laptop", "iot", "auto"].contains(seg) { b += 0.04 * Double(level("battery")) }
        if ["dc", "ai"].contains(seg) { b += 0.04 * Double(level("cloud")) + 0.04 * Double(level("memory")) }
        return b
    }

    func rivalAttraction(_ s: Segment) -> Double {
        var a = 0.0
        let y = year
        for r in rivals {
            guard let w = r.w[s.id], y >= r.start, y >= s.start else { continue }
            var fade = 1.0
            if let e = r.end, y > e { fade = max(0.1, 1 - (y - e) * 0.08) }
            let ramp = clamp((y - max(s.start, r.start)) / 3, 0.3, 1)
            a += w * fade * ramp * exp(beta * (r.str[s.id] ?? 0))
        }
        return a
    }

    // Waardering en vermogen

    func annualRev(_ en: Entity) -> Double {
        if en.hist.count >= 12 { return en.rev12 }
        guard !en.hist.isEmpty else { return 0 }
        return en.hist.reduce(0) { $0 + $1.rev } / Double(en.hist.count) * 12
    }
    func value(of en: Entity) -> Double {
        let rev = annualRev(en)
        let g = en.prevRev12 > 0 ? en.rev12 / en.prevRev12 - 1 : 0.2
        let v = rev * (1.5 + 3 * clamp(g, 0, 1)) + max(en.net12 * (en.hist.count >= 12 ? 1 : 12.0 / Double(max(1, en.hist.count))), 0) * 8 + en.cash - en.debt
        return max(v, en.cash - en.debt, 0)
    }
    func ownership(of en: Entity) -> Double { en.parent == nil ? 1 : en.pct }
    var consolidatedEquity: Double { entities.reduce(0) { $0 + value(of: $1) * ownership(of: $1) } }
    var companyValue: Double { root.legal == .ipo ? stock.price * stock.shares : consolidatedEquity }
    var netWorth: Double { personal + founderPct * companyValue }
    var totalCash: Double { entities.reduce(0) { $0 + $1.cash } }
    var totalDebt: Double { entities.reduce(0) { $0 + $1.debt } }

    func creditLimit(_ en: Entity) -> Double {
        let avg = en.hist.suffix(6).isEmpty ? 0 : en.hist.suffix(6).reduce(0) { $0 + $1.rev } / Double(en.hist.suffix(6).count)
        return max(0, en.legal.creditMult * (avg * 3 + E * 2) - en.debt)
    }

    // MARK: Kosten van een product

    func unitCostEstimate(_ p: Product) -> Double {
        let s = segmentById[p.seg]!
        let T = tech, y = year
        let dpw = dieCount(p.area, p.node)
        let mF = foundryMaturity(p.node, y)
        let wafer = nodeTable[p.node].wafer
        let pkg = packagingCost(s, p.area, y, pkgLevel: level("packaging"), T)
        if fab.tech >= p.node && fab.k > 0 {
            let mO = max(mF * 0.5, clamp(Double(fab.nodeExp[String(p.node)] ?? 0) / 30 * T.yieldM, 0, 1))
            return 0.28 * wafer / (dpw * yieldFor(p.area, p.node, maturity: mO, T)) + pkg
        }
        return wafer * foundryPriceMod / (dpw * yieldFor(p.area, p.node, maturity: mF, T)) + pkg
    }

    /// Prijs met de hoogste winst voor een chip met deze eigenschappen.
    func optimalPrice(seg s: Segment, perf: Double, power: Double, rel: Double, unitCost: Double, excluding pid: Int? = nil) -> Double {
        let y = year
        let ref = segPrice(s, y)
        let D = segVol(s, y) * segMod(s.id)
        let rA = rivalAttraction(s)
        var others = 0.0
        for p in products where p.status == .sale && p.seg == s.id && p.id != pid { others += exp(beta * p.score) }
        var best = (ref, -Double.infinity)
        var m = 0.3
        while m <= 2.5 {
            let price = ref * m
            let sc = marketScore(s, perf: perf, power: power, rel: rel, price: price, y: y, brand: brand, bonus: divisionBonus(s.id))
            let a = exp(beta * sc)
            let units = D * a / (outsideA + rA + others + a)
            let profit = (price - unitCost) * units
            if profit > best.1 { best = (price, profit) }
            m += 0.05
        }
        return best.0
    }
}

// MARK: - Nieuw spel

extension GameState {
    static func makeRivals(_ g: inout GameState) -> [Rival] {
        func r(_ id: String, _ name: String, _ start: Double, _ end: Double?, _ w: [String: Double]) -> Rival {
            var base: [String: Double] = [:]
            for k in w.keys { base[k] = -0.1 + g.rand() * 0.45 + g.difficulty.rivalShift }
            return Rival(id: id, name: name, start: start, end: end, w: w, base: base, str: base)
        }
        return [
            r("intellix", "Intellix", 1971, nil, ["calc": 0.4, "home": 0.3, "pc": 1.6, "server": 1.8, "laptop": 1.4, "dc": 1.5, "ai": 0.3]),
            r("motovolt", "Motovolt", 1971, 2008, ["calc": 0.8, "home": 0.8, "auto": 1.0, "pc": 0.7, "console": 0.3]),
            r("yamato", "Yamato Electric", 1971, nil, ["calc": 1.0, "home": 0.6, "console": 1.2, "phone": 0.5, "auto": 0.6, "iot": 0.4]),
            r("advanta", "Advanta Micro", 1975, nil, ["pc": 0.9, "server": 0.7, "laptop": 0.8, "dc": 0.8, "console": 0.8, "ai": 0.6]),
            r("samsun", "Samsun Semicon", 1980, nil, ["phone": 1.2, "console": 0.3, "auto": 0.4, "iot": 0.8, "laptop": 0.3]),
            r("armada", "ARMada", 1990, nil, ["phone": 1.6, "iot": 1.4, "laptop": 0.4, "auto": 0.8, "server": 0.3, "dc": 0.4]),
            r("nvortex", "Nvortex", 1993, nil, ["console": 1.0, "pc": 0.4, "ai": 2.0, "dc": 0.6, "auto": 0.5, "laptop": 0.3]),
            r("quanta", "Quanta Wave", 1995, nil, ["phone": 1.4, "auto": 0.5, "iot": 0.6]),
        ]
    }

    static func new(name: String, legal: Legal, startYear y0: Double, seed: UInt64 = 42, difficulty: Difficulty = .normal, tempo: Tempo = .marathon) -> GameState {
        var g = GameState(companyName: name, startYearChosen: y0)
        g.difficulty = difficulty
        g.tempo = tempo
        g.rng = seed &* 0x9E3779B97F4A7C15 &+ 1
        g.t = Int(((y0 - startYear) * 12).rounded())
        let y = g.year
        let e0 = scaleE(y)
        g.rivals = makeRivals(&g)
        g.memPhase = g.rand() * 6.28

        // Onderzoek: alles wat de industrie 2 jaar voor de start al had
        g.researchDone = Set(researchItems.filter { $0.ind <= y0 - 2 }.map { $0.id })
        let T = g.tech

        // Fab: modernste toegestane node van 3 jaar geleden
        var tech = 0
        for i in 0..<nodeTable.count where nodeTable[i].year <= y0 - 3 && i <= T.node {
            if i >= 18 && !T.euv { continue }
            if i >= 22 && !T.highna { continue }
            tech = i
        }
        g.fab.tech = tech

        // Startproducten: de twee grootste beschikbare markten
        let avail = segments.filter { y >= $0.start }.sorted { segVol($0, y) * segPrice($0, y) > segVol($1, y) * segPrice($1, y) }
        var wafersNeeded = 0.0
        for s in avail.prefix(2) {
            let node = min(tech, T.node)
            let (cfg, st) = autoDesign(T, s, node: node, y: y)
            var p = Product(id: g.nextProductId, name: "", seg: s.id, node: cfg.node, arch: cfg.arch, cores: cfg.cores, clock: cfg.clock, cache: cfg.cache, accel: cfg.accel, test: 1)
            p.name = g.autoName(seg: s)
            g.nextProductId += 1
            p.area = st.area; p.trans = st.trans; p.perf = st.perf; p.power = st.power; p.rel = st.rel
            p.status = .sale
            p.launchT = g.t - 12
            p.price = segPrice(s, y)
            let units = segVol(s, y) * 0.12
            let dpw = dieCount(p.area, p.node)
            wafersNeeded += units / (dpw * yieldFor(p.area, p.node, maturity: 0.8, T))
            g.products.append(p)
        }
        g.fab.k = max(0.5, (wafersNeeded * 1.3 / 1000 * 10).rounded() / 10)
        let fabValue = g.fab.k * nodeTable[tech].capex * 1e6
        g.fab.nodeExp[String(tech)] = 36

        let base = max(2e6, 25 * e0)
        var cash = max(base, fabValue * 0.5 + 15 * e0)
        switch legal {
        case .eenmanszaak: cash *= 0.6
        case .bv: cash *= 0.8
        case .inc: cash *= 1.2; g.founderPct = 0.8
        case .ipo: break
        }
        cash *= difficulty.cashMult
        // Onderzoeksvelden: de kennis van de industrie tot nu toe
        let startLvl = max(0, min(60, Int((y0 - startYear) * 0.9)) + difficulty.startFieldBonus)
        for f in fieldSpecs { g.fieldLevel[f.id] = startLvl }
        g.entities = [Entity(id: 0, name: name, legal: legal == .ipo ? .bv : legal, parent: nil, cash: cash)]
        g.entities[0].capexBook = fabValue
        g.labLevel = min(legal.maxLab, 1 + (y0 >= 1990 ? 1 : 0) + (y0 >= 2005 ? 1 : 0) + (y0 >= 2015 ? 1 : 0))
        g.marketing = 1
        for d in divSpecs { g.divEnt[d.id] = 0; g.divLevel[d.id] = 0 }
        // Historische gebeurtenissen vóór de start zijn al gebeurd
        for ev in historicalEvents where ev.time <= y { g.fired.insert(ev.id) }
        for i in g.products.indices {
            let s = segmentById[g.products[i].seg]!
            g.products[i].score = marketScore(s, perf: g.products[i].perf, power: g.products[i].power, rel: g.products[i].rel, price: g.products[i].price, y: y, brand: g.brand, bonus: 0)
            let c = g.unitCostEstimate(g.products[i])
            g.products[i].price = g.optimalPrice(seg: s, perf: g.products[i].perf, power: g.products[i].power, rel: g.products[i].rel, unitCost: c, excluding: g.products[i].id)
        }
        g.addLog("\(name) is opgericht als \(legal == .ipo ? Legal.bv.title : legal.title). Veel succes!", kind: 1)
        return g
    }

    func autoName(seg s: Segment) -> String {
        let prefixes = ["Ax", "Zen", "Vex", "Nova", "Kryo", "Orion", "Lyra", "Titan", "Helix", "Pulse", "Apex", "Quark"]
        let n = products.count
        let pre = prefixes[(n * 5 + Int(year)) % prefixes.count]
        return "\(pre)-\(Int(year) % 100)\(["A", "B", "C", "D"][n % 4])"
    }
}

// MARK: - Hulp voor de interface

extension GameState {
    /// Geschat marktaandeel per concurrent in een segment.
    func rivalShares(_ s: Segment) -> [(name: String, share: Double)] {
        let y = year
        var items: [(String, Double)] = []
        for r in rivals {
            guard let w = r.w[s.id], y >= r.start, y >= s.start else { continue }
            var fade = 1.0
            if let e = r.end, y > e { fade = max(0.1, 1 - (y - e) * 0.08) }
            let ramp = clamp((y - max(s.start, r.start)) / 3, 0.3, 1)
            items.append((r.name, w * fade * ramp * exp(beta * (r.str[s.id] ?? 0))))
        }
        let mine = segShare[s.id] ?? 0
        let total = (outsideA + items.reduce(0) { $0 + $1.1 }) / max(1 - mine, 0.05)
        return items.map { (name: $0.0, share: $0.1 / total) }.sorted { $0.share > $1.share }
    }

    var ownSegments: [Segment] {
        segments.filter { s in products.contains { $0.seg == s.id && $0.status == .sale } }
    }
    var researchedSegments: [Segment] { segments.filter { year >= $0.start - 0.5 } }
}
