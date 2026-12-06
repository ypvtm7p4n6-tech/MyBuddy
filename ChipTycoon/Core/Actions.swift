import Foundation

struct DesignPreview {
    var stats = DesignStats()
    var issues: [String] = []
    var mode = ""
    var unitCost = 0.0
    var price = 0.0
    var score = 0.0
    var units = 0.0
    var share = 0.0
    var cost = 0.0
    var months = 0
    var bugChance = 0.0
    var rel = 0.0
    var yieldPct = 0.0
    var canLaunch: Bool { issues.isEmpty }
}

extension GameState {
    func available(_ idx: Int) -> Double { entities[idx].cash - entities[idx].flow.cost - entities[idx].flow.capex }

    mutating func spend(_ entId: Int, _ amount: Double, capex: Bool) -> String? {
        guard let i = entIndex(entId) else { return "Onbekend bedrijf." }
        guard available(i) >= amount else { return "Onvoldoende geld bij \(entities[i].name) (nodig: \(money(amount)))." }
        if capex { entities[i].flow.capex += amount } else { entities[i].flow.cost += amount }
        return nil
    }

    // MARK: Ontwerp

    func devCost(node: Int, trans: Double, test: Int) -> Double {
        let complexity = clamp(log(1 + trans) / log(1 + 1e5), 0, 1.5)
        return E * 0.12 * (1 + 0.12 * Double(node)) * (0.5 + complexity) * [0.8, 1.0, 1.25][test]
            * fieldMult("design") * (1 - toolEffect("eda", per: 0.025, cap: 0.4))
    }
    func devMonths(node: Int, test: Int) -> Int {
        max(2, Int(((3 + 0.5 * Double(node)) * [0.7, 1.0, 1.3][test] * (1 - 0.05 * Double(labLevel - 1)) * (1 - toolEffect("eda", per: 0.02, cap: 0.4))).rounded()))
    }

    func preview(seg s: Segment, cfg: DesignCfg, test: Int, priceMultiplier: Double? = nil) -> DesignPreview {
        let T = tech, y = year
        var pv = DesignPreview()
        let st = designStats(T, s, cfg)
        pv.stats = st
        pv.rel = st.rel + [-0.02, 0, 0.01][test]
        if y < s.start - 0.5 { pv.issues.append("Deze markt bestaat nog niet.") }
        if cfg.node > T.node { pv.issues.append("Procesnode nog niet onderzocht.") }
        if cfg.arch > T.arch { pv.issues.append("Architectuur nog niet onderzocht.") }
        if cfg.cores > T.cores { pv.issues.append("Zoveel kernen zijn nog niet onderzocht.") }
        if cfg.cache > T.cache { pv.issues.append("Dit cacheniveau is nog niet onderzocht.") }
        if cfg.accel > T.accel + 1e-9 { pv.issues.append("Deze integratiegraad is nog niet onderzocht.") }
        if st.area > st.maxArea { pv.issues.append("Chip is groter dan de maximale reticle (\(nl(st.maxArea, 0)) mm²).") }
        if st.power > segPower(s, y) * 2.5 { pv.issues.append("Veel te heet voor deze markt.") }
        var tmp = Product(id: -1, name: "", seg: s.id, node: cfg.node, arch: cfg.arch, cores: cfg.cores, clock: cfg.clock, cache: cfg.cache, accel: cfg.accel, test: test)
        tmp.area = st.area
        pv.unitCost = unitCostEstimate(tmp)
        let own = fab.tech >= cfg.node && fab.k > 0
        let fnd = foundryAvailable(cfg.node, y)
        pv.mode = own ? "Eigen fab" : (fnd ? "Foundry" : "Niet te produceren")
        if !own && !fnd { pv.issues.append("Geen fab of foundry kan deze node produceren: bouw je fab om of kies een oudere node.") }
        pv.price = priceMultiplier.map { segPrice(s, y) * $0 } ?? optimalPrice(seg: s, perf: st.perf, power: st.power, rel: pv.rel, unitCost: pv.unitCost)
        pv.score = marketScore(s, perf: st.perf, power: st.power, rel: pv.rel, price: pv.price, y: y, brand: brand, bonus: divisionBonus(s.id))
        var others = 0.0
        for p in products where p.status == .sale && p.seg == s.id { others += exp(beta * p.score) }
        let a = exp(beta * pv.score)
        let tot = outsideA + rivalAttraction(s) + others + a
        pv.share = a / tot
        pv.units = segVol(s, y) * segMod(s.id) * pv.share
        pv.cost = devCost(node: cfg.node, trans: st.trans, test: test)
        pv.months = devMonths(node: cfg.node, test: test)
        let complexity = clamp(log(1 + st.trans) / log(1 + 1e5), 0, 1.5)
        pv.bugChance = clamp([0.25, 0.06, 0.01][test] * T.bug * (0.5 + complexity) * (1 - toolEffect("emulator", per: 0.07, cap: 0.5)), 0, 0.8)
        pv.yieldPct = yieldFor(st.area, cfg.node, maturity: foundryMaturity(cfg.node, y), T)
        let devCount = products.filter { $0.status == .dev }.count
        if devCount >= devSlots { pv.issues.append("Alle ontwerpteams zijn bezet (\(devSlots)).") }
        return pv
    }

    func bestDesign(seg s: Segment) -> (DesignCfg, DesignStats) {
        let T = tech
        let node = min(T.node, max(fab.tech, industryNode(year)))
        // gebruik een node die je ook echt kunt maken
        var n = min(T.node, node)
        while n > 0 && !(fab.tech >= n || foundryAvailable(n, year)) { n -= 1 }
        return autoDesign(T, s, node: n, y: year)
    }

    // MARK: Acties (geven nil terug bij succes, anders een foutmelding)

    mutating func startProduct(name: String, seg: Segment, cfg: DesignCfg, test: Int, contractId: Int? = nil) -> String? {
        let pv = preview(seg: seg, cfg: cfg, test: test)
        if let issue = pv.issues.first { return issue }
        if let cid = contractId {
            guard let c = contracts.first(where: { $0.id == cid }), c.status == .accepted else { return "Deze opdracht staat niet open." }
            guard c.seg == seg.id else { return "Deze opdracht is voor een andere markt." }
            if products.contains(where: { $0.contractId == cid && $0.status == .dev }) { return "Er wordt al een sample voor deze opdracht ontworpen." }
        }
        if let err = spend(labEnt, pv.cost, capex: false) { return err }
        var p = Product(id: nextProductId, name: name.isEmpty ? autoName(seg: seg) : name, seg: seg.id, node: cfg.node, arch: cfg.arch, cores: cfg.cores, clock: cfg.clock, cache: cfg.cache, accel: cfg.accel, test: test)
        nextProductId += 1
        p.area = pv.stats.area; p.trans = pv.stats.trans; p.perf = pv.stats.perf; p.power = pv.stats.power; p.rel = pv.rel
        p.devLeft = pv.months
        p.price = pv.price
        p.bug = rand() < pv.bugChance
        p.contractId = contractId
        products.append(p)
        addLog("Ontwikkeling gestart: \(p.name) (\(pv.months) maanden, \(money(pv.cost))).")
        return nil
    }

    mutating func retire(_ id: Int) { if let i = products.firstIndex(where: { $0.id == id }) { products[i].status = .retired } }
    mutating func setPrice(_ id: Int, _ price: Double) { if let i = products.firstIndex(where: { $0.id == id }) { products[i].price = max(price, 0.001); products[i].autoPrice = false } }
    mutating func setAutoPrice(_ id: Int, _ on: Bool) { if let i = products.firstIndex(where: { $0.id == id }) { products[i].autoPrice = on } }

    // Onderzoek

    /// Korting door onderzoeksniveaus: half het eigen vakgebied, half fundamenteel onderzoek.
    func researchDiscount(_ it: ResearchItem) -> Double { 0.5 * fieldMult(fieldForCategory(it.cat)) + 0.5 * fieldMult("rnd") }
    func researchCost(_ it: ResearchItem) -> Double { E * it.cost * researchDiscount(it) * difficulty.researchCost }
    func researchMonths(_ it: ResearchItem) -> Int {
        max(2, Int((Double(it.dur) * (1 - 0.04 * Double(labLevel - 1)) * (1 - 0.25 * Double(fieldLevelOf("rnd")) / 100)).rounded()))
    }
    func researchState(_ it: ResearchItem) -> String {
        if researchDone.contains(it.id) { return "klaar" }
        if researchActive.contains(where: { $0.id == it.id }) { return "bezig" }
        if year < it.availableFrom { return "toekomst" }
        if !it.req.allSatisfy({ researchDone.contains($0) }) { return "vergrendeld" }
        return "beschikbaar"
    }
    mutating func startResearch(_ id: String) -> String? {
        guard let it = researchById[id] else { return "Onbekend onderzoek." }
        guard researchState(it) == "beschikbaar" else { return "Dit onderzoek is nu niet beschikbaar." }
        guard researchActive.count < researchSlots else { return "Alle onderzoeksteams zijn bezet (\(researchSlots)). Breid je lab uit." }
        if let err = spend(labEnt, researchCost(it), capex: false) { return err }
        researchActive.append(ActiveResearch(id: id, left: researchMonths(it)))
        return nil
    }

    // Lab en marketing

    func labUpgradeCost() -> Double { E * (2 + 2.5 * Double(labLevel)) * fieldMult("design") }
    mutating func upgradeLab() -> String? {
        guard labLevel < root.legal.maxLab else { return "Maximaal niveau voor deze rechtsvorm (\(root.legal.maxLab))." }
        if let err = spend(labEnt, labUpgradeCost(), capex: true) { return err }
        labLevel += 1
        return nil
    }
    mutating func setMarketing(_ l: Int) { marketing = max(0, min(5, l)) }

    // Fab

    func fabExpandCost(_ k: Double) -> Double { nodeTable[fab.tech].capex * k * 1e6 * (1 - 0.06 * Double(level("equipment"))) * fieldMult("litho") }
    func fabRetrofitCost(_ tech: Int) -> Double { 0.55 * nodeTable[tech].capex * fab.k * 1e6 * (1 - 0.06 * Double(level("equipment"))) * fieldMult("litho") }
    func canRetrofit(_ tech: Int) -> String? {
        let T = self.tech
        if tech <= fab.tech { return "Dit is geen verbetering." }
        if tech > T.node { return "Onderzoek eerst de \(nodeTable[tech].name)-proces." }
        if year < nodeTable[tech].year - 1 { return "Nog te vroeg: de industrie haalt dit pas in \(Int(nodeTable[tech].year))." }
        if tech >= 18 && !T.euv { return "EUV-lithografie is nog niet onderzocht." }
        if tech >= 22 && !T.highna { return "High-NA EUV is nog niet onderzocht." }
        if fab.queue.contains(where: { $0.isTech }) { return "Er loopt al een ombouw." }
        return nil
    }
    mutating func expandFab(_ k: Double) -> String? {
        if let err = spend(fab.ent, fabExpandCost(k), capex: true) { return err }
        fab.queue.append(FabJob(isTech: false, amount: k, tech: fab.tech, left: 12))
        return nil
    }
    mutating func retrofitFab(_ tech: Int) -> String? {
        if let err = canRetrofit(tech) { return err }
        if let err = spend(fab.ent, fabRetrofitCost(tech), capex: true) { return err }
        fab.queue.append(FabJob(isTech: true, amount: 0, tech: tech, left: 12))
        return nil
    }

    // Secties

    func divisionCost(_ d: DivSpec) -> Double { E * d.costMult * (1 + 0.8 * Double(level(d.id))) * fieldMult(d.field) }
    /// Kosten van meerdere niveaus in één keer, met staffelkorting.
    func divisionCost(_ d: DivSpec, levels n: Int) -> Double {
        var total = 0.0
        for k in 0..<n { total += E * d.costMult * (1 + 0.8 * Double(level(d.id) + k)) * fieldMult(d.field) }
        return total * bulkFactor(n, rate: 0.05, cap: 0.2)
    }
    func canBuild(_ d: DivSpec) -> String? {
        if year < d.year { return "Beschikbaar vanaf \(Int(d.year))." }
        if !researchDone.contains(d.needs) { return "Ontwikkel eerst: \(researchById[d.needs]?.name ?? d.needs) (Onderzoek)." }
        let lvl = level(d.id)
        if lvl >= d.maxLevel { return "Maximaal niveau." }
        let ent = entIndex(divEnt[d.id] ?? 0).map { entities[$0] } ?? root
        if lvl >= ent.legal.maxDivLevel { return "Een \(ent.legal.title.lowercased()) kan niet verder groeien dan niveau \(ent.legal.maxDivLevel). Word een BV of Inc." }
        return nil
    }
    mutating func buildDivision(_ id: String) -> String? {
        guard let d = divSpecById[id] else { return "Onbekende sectie." }
        if let err = canBuild(d) { return err }
        if let err = spend(divEnt[id] ?? 0, divisionCost(d), capex: true) { return err }
        divLevel[id] = level(id) + 1
        addLog("\(d.name): niveau \(level(id)).", kind: 1)
        return nil
    }
    mutating func buildDivision(_ id: String, levels n: Int) -> String? {
        guard let d = divSpecById[id] else { return "Onbekende sectie." }
        if let err = canBuild(d) { return err }
        let ent = entIndex(divEnt[id] ?? 0).map { entities[$0] } ?? root
        let k = max(1, min(n, d.maxLevel - level(id), ent.legal.maxDivLevel - level(id)))
        if let err = spend(divEnt[id] ?? 0, divisionCost(d, levels: k), capex: true) { return err }
        divLevel[id] = level(id) + k
        addLog("\(d.name): niveau \(level(id)).", kind: 1)
        return nil
    }

    // Bedrijfsstructuur

    mutating func createSub(name: String, legal: Legal) -> String? {
        guard root.legal.canSub else { return "Een eenmanszaak kan geen dochterbedrijven oprichten. Word eerst een BV of Inc." }
        guard legal == .bv || legal == .inc else { return "Een dochter is een BV of een Inc." }
        if let err = spend(0, E * 1.0, capex: false) { return err }
        var en = Entity(id: nextEntityId, name: name.isEmpty ? "Dochter \(nextEntityId)" : name, legal: legal, parent: 0, cash: 0)
        en.payout = 0.5
        nextEntityId += 1
        entities.append(en)
        addLog("Dochterbedrijf opgericht: \(en.name) (\(legal.title)).", kind: 1)
        return nil
    }

    /// Verplaats een sectie, het ontwerplab ("lab") of de fab ("fab") naar een ander bedrijf.
    mutating func assign(_ what: String, to entId: Int) -> String? {
        guard entIndex(entId) != nil else { return "Onbekend bedrijf." }
        if let err = spend(0, E * 0.15, capex: false) { return err }
        switch what {
        case "lab": labEnt = entId
        case "fab": fab.ent = entId
        default: divEnt[what] = entId
        }
        return nil
    }

    mutating func transfer(from: Int, to: Int, amount: Double) -> String? {
        guard let a = entIndex(from), let b = entIndex(to), a != b else { return "Kies twee verschillende bedrijven." }
        guard amount > 0, available(a) >= amount else { return "Onvoldoende geld." }
        entities[a].cash -= amount
        if entities[a].parent == to { entities[b].cash += amount * entities[a].pct } else { entities[b].cash += amount }
        return nil
    }

    mutating func setPayout(_ id: Int, _ v: Double) { if let i = entIndex(id) { entities[i].payout = clamp(v, 0, 1) } }
    mutating func setGuarantee(_ id: Int, _ on: Bool) { if let i = entIndex(id) { entities[i].guarantee = on } }

    mutating func borrow(_ id: Int, _ amount: Double) -> String? {
        guard let i = entIndex(id) else { return "Onbekend bedrijf." }
        guard amount > 0, amount <= creditLimit(entities[i]) + 1 else { return "Zoveel krediet krijg je niet (limiet \(money(creditLimit(entities[i]))))." }
        entities[i].debt += amount; entities[i].cash += amount
        return nil
    }
    mutating func repay(_ id: Int, _ amount: Double) -> String? {
        guard let i = entIndex(id) else { return "Onbekend bedrijf." }
        let a = min(amount, entities[i].debt)
        guard a > 0, available(i) >= a else { return "Onvoldoende geld of geen schuld." }
        entities[i].debt -= a; entities[i].cash -= a
        return nil
    }

    // Kapitaal

    mutating func raiseEquity(fraction f: Double) -> String? {
        guard root.legal.canEquity else { return "Een eenmanszaak kan geen investeerders aantrekken." }
        guard root.legal != .ipo else { return "Beursgenoteerd: geef nieuwe aandelen uit." }
        guard f > 0, f <= 0.4 else { return "Verkoop tussen 5% en 40%." }
        let premium = root.legal == .inc ? 1.15 : 0.85
        let proceeds = companyValue * f * premium
        founderPct *= (1 - f)
        entities[0].cash += proceeds
        addLog("\(root.legal == .inc ? "Venture capital" : "Investeerder"): \(pct(f)) verkocht voor \(money(proceeds)). Jouw belang: \(pct(founderPct)).", kind: 1)
        return nil
    }

    var ipoRequirement: String? {
        guard root.legal == .bv || root.legal == .inc else { return root.legal == .ipo ? "Je bent al beursgenoteerd." : "Alleen een BV of Inc kan naar de beurs." }
        let rev = entities.reduce(0) { $0 + annualRev($1) * ownership(of: $1) }
        if rev < 10 * E { return "Je jaaromzet moet minimaal \(money(10 * E)) zijn (nu \(money(rev)))." }
        if entities[0].net12 <= 0 && consolidatedNet12 <= 0 { return "Je moet winstgevend zijn." }
        return nil
    }
    var consolidatedNet12: Double { entities.reduce(0) { $0 + $1.net12 * ownership(of: $1) } }

    mutating func goPublic() -> String? {
        if let r = ipoRequirement { return r }
        let value = consolidatedEquity * 1.2
        let proceeds = value * 0.25 * 0.95
        entities[0].cash += proceeds
        entities[0].legal = .ipo
        stock = Stock()
        stock.price = value / stock.shares
        stock.expect = max(0, consolidatedNet12 / 4)
        founderPct *= 0.75
        addLog("Beursgang! \(money(proceeds)) opgehaald. Waardering \(money(value)). Jouw belang: \(pct(founderPct)).", kind: 1)
        return nil
    }
    mutating func issueShares(fraction f: Double) -> String? {
        guard root.legal == .ipo, f > 0, f <= 0.3 else { return "Alleen voor beursgenoteerde bedrijven (max 30%)." }
        let newShares = stock.shares * f / (1 - f)
        let proceeds = newShares * stock.price * 0.97
        founderPct *= stock.shares / (stock.shares + newShares)
        stock.shares += newShares
        entities[0].cash += proceeds
        stock.sentiment = max(0.4, stock.sentiment - 0.05)
        return nil
    }
    mutating func buyback(amount: Double) -> String? {
        guard root.legal == .ipo, stock.price > 0 else { return "Alleen voor beursgenoteerde bedrijven." }
        guard amount > 0, available(0) >= amount else { return "Onvoldoende geld." }
        let removed = min(stock.shares * 0.5, amount / stock.price)
        entities[0].cash -= amount
        founderPct *= stock.shares / (stock.shares - removed)
        stock.shares -= removed
        stock.sentiment = min(1.8, stock.sentiment + 0.02)
        return nil
    }
    mutating func sellStake(_ id: Int, fraction f: Double) -> String? {
        guard let i = entIndex(id), entities[i].parent != nil else { return "Alleen dochters." }
        guard f > 0, entities[i].pct - f >= 0.51 - 1e-9 else { return "Je moet minstens 51% houden." }
        let proceeds = value(of: entities[i]) * f * (entities[i].listed ? 1.1 : 0.9)
        entities[i].pct -= f
        entities[0].cash += proceeds
        addLog("\(pct(f)) van \(entities[i].name) verkocht voor \(money(proceeds)).", kind: 1)
        return nil
    }
    mutating func subIPO(_ id: Int) -> String? {
        guard let i = entIndex(id), entities[i].parent != nil else { return "Alleen dochters." }
        guard !entities[i].listed else { return "Deze dochter is al genoteerd." }
        guard annualRev(entities[i]) >= 6 * E, entities[i].net12 > 0 else { return "De dochter heeft \(money(6 * E)) jaaromzet en winst nodig." }
        guard entities[i].pct - 0.2 >= 0.51 else { return "Je moet minstens 51% houden." }
        let proceeds = value(of: entities[i]) * 0.2 * 1.25 * 0.95
        entities[i].pct -= 0.2
        entities[i].listed = true
        entities[0].cash += proceeds
        addLog("Beursgang van \(entities[i].name): \(money(proceeds)) opgehaald.", kind: 1)
        return nil
    }
    func conversionCost(to: Legal) -> Double {
        switch (root.legal, to) {
        case (.eenmanszaak, .bv): return E * 0.5
        case (.eenmanszaak, .inc): return E * 0.8
        default: return E * 1.0
        }
    }
    mutating func convertLegal(to: Legal) -> String? {
        let from = root.legal
        guard to != from, to != .ipo, from != .ipo else { return "Deze omzetting kan niet." }
        if from != .eenmanszaak && to == .eenmanszaak { return "Terug naar eenmanszaak kan niet." }
        if to == .eenmanszaak { return "Deze omzetting kan niet." }
        if let err = spend(0, conversionCost(to: to), capex: false) { return err }
        entities[0].legal = to
        addLog("Rechtsvorm gewijzigd naar \(to.title).", kind: 1)
        return nil
    }

    // Keuze-gebeurtenissen

    mutating func resolvePending(_ option: Int) {
        guard let p = pending, let ev = choiceEvents.first(where: { $0.id == p.id }), option < ev.options.count else { pending = nil; return }
        pending = nil
        let result = ev.options[option].1(&self)
        addLog(result, kind: 2)
    }
}
