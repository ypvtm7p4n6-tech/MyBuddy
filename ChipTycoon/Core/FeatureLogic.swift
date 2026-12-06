import Foundation

// MARK: - Onderzoeksvelden

extension GameState {
    func fieldLevelOf(_ f: String) -> Int { fieldLevel[f] ?? 0 }
    /// Prijsfactor door onderzoeksniveau: niveau 0 → 100%, niveau 50 → ~72%, niveau 100 → 50%.
    func fieldMult(_ f: String) -> Double { 1 - 0.5 * pow(Double(fieldLevelOf(f)) / 100, 0.85) }
    /// Hoogste niveau dat in dit jaar haalbaar is (20 in 1971, 100 vanaf ~2033).
    var fieldCap: Int { min(100, Int(20 + 1.3 * (year - startYear))) }

    func fieldInvestCost(_ f: String, levels n: Int) -> Double {
        var total = 0.0
        var l = fieldLevelOf(f)
        for _ in 0..<max(1, n) {
            total += E * 0.12 * pow(1 + Double(l) / 15, 1.8)
            l += 1
        }
        return total * bulkFactor(n, rate: 0.015, cap: 0.25) * difficulty.researchCost
    }

    mutating func investField(_ f: String, levels n: Int) -> String? {
        guard fieldById[f] != nil else { return "Onbekend vakgebied." }
        let room = fieldCap - fieldLevelOf(f)
        guard room > 0 else { return "Maximaal niveau voor \(Int(year)) bereikt (\(fieldCap)). Later kan het hoger." }
        let k = min(n, room)
        if let err = spend(labEnt, fieldInvestCost(f, levels: k), capex: false) { return err }
        fieldLevel[f] = fieldLevelOf(f) + k
        return nil
    }

    mutating func raiseField(_ f: String, by n: Int) {
        fieldLevel[f] = min(fieldCap, fieldLevelOf(f) + n)
    }
}

// MARK: - Apparatuur

extension GameState {
    func toolCount(_ id: String) -> Int { tools[id] ?? 0 }
    func toolEffect(_ id: String, per: Double, cap: Double) -> Double { min(cap, per * Double(toolCount(id))) }

    func toolBasePrice(_ t: ToolSpec) -> Double { interpolatePrice(t.anchors, year) }
    func toolUnitPrice(_ t: ToolSpec) -> Double { toolBasePrice(t) * fieldMult(t.field) }
    func toolTotalPrice(_ t: ToolSpec, _ n: Int) -> Double { toolUnitPrice(t) * Double(n) * bulkFactor(n) }

    func toolUnavailable(_ t: ToolSpec) -> String? {
        if year < t.year { return "Bestaat pas vanaf \(Int(t.year))." }
        if let r = t.needs, !researchDone.contains(r) { return "Eerst onderzoeken: \(researchById[r]?.name ?? r)." }
        if let d = t.needsDivision, level(d) == 0 { return "Bouw eerst de sectie \(divSpecById[d]?.name ?? d)." }
        if toolCount(t.id) >= t.maxOwned { return "Maximum bereikt (\(t.maxOwned))." }
        return nil
    }

    func toolEntity(_ t: ToolSpec) -> Int {
        switch t.id {
        case "metrology": return fab.ent
        case "ate", "bonder": return divEnt["packaging"].flatMap { level("packaging") > 0 ? $0 : nil } ?? labEnt
        case "eda", "emulator": return labEnt
        case "smt": return divEnt["assembly"] ?? 0
        case "memline": return divEnt["memory"] ?? 0
        case "glass": return divEnt["display"] ?? 0
        case "rack": return divEnt["cloud"] ?? 0
        case "aicluster": return divEnt["software"] ?? 0
        default: return 0
        }
    }

    mutating func buyTool(_ id: String, count n: Int) -> String? {
        guard let t = toolById[id] else { return "Onbekend apparaat." }
        if let r = toolUnavailable(t) { return r }
        let k = min(n, t.maxOwned - toolCount(id))
        guard k > 0 else { return "Maximum bereikt." }
        if let err = spend(toolEntity(t), toolTotalPrice(t, k), capex: true) { return err }
        tools[id] = toolCount(id) + k
        addLog("\(k)× \(t.name) gekocht.", kind: 1)
        return nil
    }

    // Lithografiescanners = fabcapaciteit. Een scanner is ~25% van de investering; de rest is etsen, depositie, cleanroom.
    var scannerK: Double { scannerThroughput[fab.tech] }
    var scannerPrice: Double { 0.25 * nodeTable[fab.tech].capex * 1e6 * scannerK * fieldMult("litho") }
    var scannerBundlePrice: Double { scannerPrice * 4 * (1 - 0.06 * Double(level("equipment"))) }
    func scannerTotal(_ n: Int) -> Double { scannerBundlePrice * Double(n) * bulkFactor(n) }

    mutating func buyScanners(_ n: Int) -> String? {
        guard n > 0 else { return nil }
        if let err = spend(fab.ent, scannerTotal(n), capex: true) { return err }
        fab.queue.append(FabJob(isTech: false, amount: scannerK * Double(n), tech: fab.tech, left: 12))
        addLog("\(n) lithografiescanner\(n == 1 ? "" : "s") besteld (\(nodeTable[fab.tech].name)): klaar over 12 maanden.")
        return nil
    }

    // Effecten van apparatuur en velden op kosten
    var pkgFactor: Double {
        fieldMult("packaging") / 1 * (1 - toolEffect("ate", per: 0.015, cap: 0.3)) * (1 - toolEffect("bonder", per: 0.02, cap: 0.3))
    }
    var ownWaferFactor: Double { (0.6 + 0.4 * fieldMult("process")) * (1 - 0.04 * Double(level("materials"))) }
    var maturityBonus: Double { 1 + toolEffect("metrology", per: 0.015, cap: 0.3) }
    var deviceMarginBonus: Double {
        0.06 * Double(fieldLevelOf("assembly")) / 100 + toolEffect("smt", per: 0.004, cap: 0.08)
            + software.filter { $0.license == .internalOnly }.reduce(0) { $0 + 0.02 * $1.quality / 100 }
    }
}

// MARK: - Klantopdrachten

extension GameState {
    var activeOffers: [Contract] { contracts.filter { $0.status == .offered } }

    mutating func maybeOfferContract() {
        guard contracts.filter({ $0.status == .offered }).count < 4 else { return }
        guard rand() < 0.06 + 0.08 * brand else { return }
        let y = year
        let open = segments.filter { y >= $0.start + 1 }
        guard !open.isEmpty else { return }
        let total = open.reduce(0) { $0 + segVol($1, y) * segPrice($1, y) }
        var pick = rand() * total
        var seg = open[0]
        for s in open { pick -= segVol(s, y) * segPrice(s, y); if pick <= 0 { seg = s; break } }
        let ref = referencePerf(seg, y)
        let hardF: Double = difficulty == .hard ? 1.1 : difficulty == .easy ? 0.9 : 1
        let indArch = industryTech(y).arch
        var feature: String?
        switch seg.id {
        case "auto": feature = y >= 2005 ? "q4" : nil
        case "server", "dc": feature = y >= 1995 ? "q3" : nil
        case "ai": feature = "s4"
        case "console": feature = y >= 2005 ? "s2" : nil
        default: feature = nil
        }
        let names = clientNames[seg.id] ?? ["Klant"]
        let c = Contract(
            id: nextContractId,
            client: names[Int(rand() * Double(names.count)) % names.count],
            seg: seg.id,
            perfReq: ref * (0.8 + rand() * 0.5) * hardF,
            maxPower: segPower(seg, y) * (0.55 + rand() * 0.4),
            minRel: seg.relReq + rand() * 0.03,
            minArch: max(0, indArch - Int(rand() * 3)),
            minEco: ["pc", "laptop", "phone", "server", "dc"].contains(seg.id) && y >= 1985 ? Int(rand() * 3) : 0,
            feature: feature,
            qty: max(1000, segVol(seg, y) * (0.03 + rand() * 0.07)),
            price: segPrice(seg, y) * (0.9 + rand() * 0.35) * difficulty.contractPay,
            nre: E * (0.4 + rand() * 1.1) * difficulty.contractPay,
            duration: 24 + Int(rand() * 37),
            deadlineMonths: 10 + Int(rand() * 11),
            expiresT: t + 8)
        nextContractId += 1
        contracts.append(c)
        addLog("Nieuwe opdracht: \(c.client) zoekt een chip voor \(seg.name).", kind: 1)
    }

    /// Lijst met eisen waaraan een chip niet voldoet (leeg = goedgekeurd).
    func contractFailures(_ c: Contract, perf: Double, power: Double, rel: Double, arch: Int) -> [String] {
        let tol = difficulty.sampleTolerance
        var f: [String] = []
        let ref = referencePerf(segmentById[c.seg]!, year)
        if perf < c.perfReq * (1 - tol) { f.append("Snelheid te laag: \(nl(perf / ref, 2))× markt, vereist \(nl(c.perfReq / ref, 2))×.") }
        if power > c.maxPower * (1 + tol) { f.append("Te heet: \(watts(power)), maximaal \(watts(c.maxPower)).") }
        if rel < c.minRel - tol * 0.1 { f.append("Betrouwbaarheid te laag: \(pct(rel, 1)), vereist \(pct(c.minRel, 1)).") }
        if arch < c.minArch { f.append("Niet compatibel: minimaal architectuur \(archTable[c.minArch].name).") }
        if c.minEco > 0 && level("software") < c.minEco { f.append("Softwareplatform te klein: software-sectie niveau \(c.minEco) vereist.") }
        if let ft = c.feature, !researchDone.contains(ft) { f.append("Vereist technologie: \(researchById[ft]?.name ?? ft).") }
        return f
    }

    mutating func acceptContract(_ id: Int) -> String? {
        guard let i = contracts.firstIndex(where: { $0.id == id && $0.status == .offered }) else { return "Opdracht niet meer beschikbaar." }
        contracts[i].status = .accepted
        contracts[i].deadlineT = t + contracts[i].deadlineMonths
        addLog("Opdracht van \(contracts[i].client) aangenomen. Lever binnen \(contracts[i].deadlineMonths) maanden een sample.")
        return nil
    }
    mutating func declineContract(_ id: Int) {
        if let i = contracts.firstIndex(where: { $0.id == id && $0.status == .offered }) { contracts[i].status = .expired }
    }

    /// Wordt aangeroepen als een ontwerp voor een opdracht klaar is: de klant keurt het sample.
    mutating func evaluateSample(productIndex pi: Int) {
        guard let cid = products[pi].contractId, let ci = contracts.firstIndex(where: { $0.id == cid }) else { return }
        let p = products[pi]
        let fails = contractFailures(contracts[ci], perf: p.perf, power: p.power, rel: p.rel, arch: p.arch)
        contracts[ci].report = fails
        if fails.isEmpty {
            contracts[ci].status = .active
            contracts[ci].productId = p.id
            contracts[ci].startT = t
            contracts[ci].endT = t + contracts[ci].duration
            products[pi].price = contracts[ci].price
            products[pi].autoPrice = false
            if let li = entIndex(labEnt) { entities[li].cash += contracts[ci].nre }
            contracts[ci].earned += contracts[ci].nre
            brand = min(1, brand + 0.01)
            addLog("Sample goedgekeurd door \(contracts[ci].client)! Ontwikkelvergoeding \(money(contracts[ci].nre)) ontvangen; levering start.", kind: 1)
        } else {
            contracts[ci].attempts += 1
            products[pi].status = .retired
            products[pi].contractId = nil
            if contracts[ci].attempts < 2 {
                contracts[ci].status = .accepted
                contracts[ci].deadlineT = max(contracts[ci].deadlineT, t) + 6
                addLog("Sample afgekeurd door \(contracts[ci].client): \(fails.joined(separator: " ")) Je krijgt nog één kans (6 maanden extra).", kind: 3)
            } else {
                contracts[ci].status = .failed
                brand = max(0, brand - 0.03)
                addLog("Opdracht van \(contracts[ci].client) verloren: ook het tweede sample voldeed niet.", kind: 3)
            }
        }
    }

    mutating func processContracts() {
        for i in contracts.indices {
            switch contracts[i].status {
            case .offered where t > contracts[i].expiresT:
                contracts[i].status = .expired
            case .accepted where t > contracts[i].deadlineT && !products.contains(where: { $0.contractId == contracts[i].id && $0.status == .dev }):
                contracts[i].status = .failed
                brand = max(0, brand - 0.03)
                addLog("Te laat: de deadline van \(contracts[i].client) is verstreken.", kind: 3)
            case .active:
                if let pi = products.firstIndex(where: { $0.id == contracts[i].productId }) {
                    contracts[i].earned += products[pi].revenue
                    if products[pi].units < contracts[i].qty * 0.8 && t - contracts[i].startT > 3 { contracts[i].shortMonths += 1 } else { contracts[i].shortMonths = 0 }
                    if contracts[i].shortMonths >= 6 {
                        contracts[i].status = .failed
                        products[pi].contractId = nil; products[pi].autoPrice = true
                        brand = max(0, brand - 0.05)
                        addLog("\(contracts[i].client) zegt de opdracht op: je leverde te weinig.", kind: 3)
                    } else if t >= contracts[i].endT {
                        contracts[i].status = .completed
                        products[pi].contractId = nil; products[pi].autoPrice = true
                        brand = min(1, brand + 0.02)
                        addLog("Opdracht van \(contracts[i].client) voltooid. \(products[pi].name) gaat nu de vrije markt op.", kind: 1)
                    }
                } else {
                    contracts[i].status = .failed
                }
            default: break
            }
        }
        if contracts.count > 40 { contracts.removeAll { [.expired, .failed, .completed].contains($0.status) && t - max($0.endT, $0.expiresT) > 24 } }
    }
}

// MARK: - Software en AI

extension GameState {
    var softwareSlots: Int { min(5, level("software")) }

    func softwareUnavailable(_ k: SwKind) -> String? {
        if level("software") == 0 { return "Bouw eerst de sectie Software & AI." }
        if !researchDone.contains(k.needs) { return "Eerst onderzoeken: \(researchById[k.needs]?.name ?? k.needs)." }
        if software.count >= softwareSlots { return "Breid de software-sectie uit voor meer projecten (\(softwareSlots))." }
        return nil
    }
    func softwareStartCost(_ k: SwKind) -> Double { E * 0.6 * k.startCost * fieldMult("software") }
    func softwareTeamCost(_ p: SoftwareProject) -> Double { E * 0.02 * pow(Double(p.team), 1.2) * p.kind.startCost * fieldMult("software") }

    mutating func startSoftware(kind: SwKind, name: String, license: SwLicense) -> String? {
        if let r = softwareUnavailable(kind) { return r }
        if license == .saas && level("cloud") == 0 { return "SaaS vereist de cloud-sectie." }
        if let err = spend(divEnt["software"] ?? 0, softwareStartCost(kind), capex: false) { return err }
        software.append(SoftwareProject(id: nextSoftwareId, name: name.isEmpty ? "\(kind.title) \(nextSoftwareId)" : name, kind: kind, license: license))
        nextSoftwareId += 1
        return nil
    }
    mutating func setSoftwareTeam(_ id: Int, _ team: Int) { if let i = software.firstIndex(where: { $0.id == id }) { software[i].team = max(0, min(3, team)) } }
    mutating func setSoftwareLicense(_ id: Int, _ l: SwLicense) -> String? {
        guard let i = software.firstIndex(where: { $0.id == id }) else { return nil }
        if l == .saas && level("cloud") == 0 { return "SaaS vereist de cloud-sectie." }
        if software[i].license == .openSource && l != .openSource { brand = max(0, brand - 0.02) }
        software[i].license = l
        return nil
    }
    mutating func stopSoftware(_ id: Int) { software.removeAll { $0.id == id } }

    /// Extra marktscore voor eigen chips uit software.
    func softwareBonus(_ seg: String) -> Double {
        let llm = researchDone.contains("u_llm") ? 1.5 : 1.0
        let b = software.reduce(0) { $0 + $1.quality / 100 * $1.kind.relevance(seg) * $1.license.factor * ($1.kind == .aiModel ? llm : 1) }
        return min(0.5, b)
    }

    mutating func runSoftware(_ e: Double) {
        let ent = entIndex(divEnt["software"] ?? 0) ?? 0
        let reach = 0.4 + brand
        for i in software.indices {
            var p = software[i]
            let speed = (1 + Double(fieldLevelOf("software")) / 100) * (p.license == .openSource ? 1.3 : 1)
                * (p.kind == .aiModel ? 1 + 0.25 * Double(toolCount("aicluster")) : 1)
            if p.team > 0 { p.quality += 0.9 * Double(p.team) * speed * (1 - p.quality / 110) }
            else { p.quality -= 0.15 }
            p.quality = clamp(p.quality, 0, 100)
            entities[ent].flow.cost += softwareTeamCost(p)
            var rev = 0.0
            let q = pow(p.quality / 100, 1.5)
            switch p.license {
            case .licensed: rev = e * 0.35 * q * p.kind.revenueWeight * reach
            case .saas: rev = level("cloud") > 0 ? e * 0.5 * q * p.kind.revenueWeight * reach * (1 + 0.003 * Double(toolCount("rack"))) : 0
            case .openSource: brand = min(1, brand + 0.0006 * p.quality / 100)
            case .internalOnly: break
            }
            p.revenue = rev
            entities[ent].flow.rev += rev
            entities[ent].flow.cost += rev * 0.15
            software[i] = p
        }
    }
}

// MARK: - Prijslijst (alles met een prijs, op één plek)

struct PriceEntry: Identifiable {
    let id = UUID()
    let category: String
    let name: String
    let price: Double
    let base: Double          // prijs zonder korting door onderzoeksniveau
    let note: String
    let available: Bool
}

extension GameState {
    func priceList() -> [PriceEntry] {
        var r: [PriceEntry] = []
        // Fab
        let lithoBase = scannerPrice / max(fieldMult("litho"), 0.01)
        r.append(PriceEntry(category: "Fab", name: "Lithografiescanner (\(nodeTable[fab.tech].name))", price: scannerPrice, base: lithoBase, note: "+\(nl(scannerK * 1000, 0)) wafers/maand; alleen de scanner", available: true))
        r.append(PriceEntry(category: "Fab", name: "Fab-uitbreiding per scanner (incl. etsen, depositie, cleanroom)", price: scannerBundlePrice, base: lithoBase * 4, note: "staffelkorting tot 30%", available: true))
        for t in (fab.tech + 1)..<min(nodeTable.count, fab.tech + 4) {
            r.append(PriceEntry(category: "Fab", name: "Ombouw naar \(nodeTable[t].name)", price: fabRetrofitCost(t), base: fabRetrofitCost(t) / max(fieldMult("litho"), 0.01), note: canRetrofit(t) ?? "mogelijk", available: canRetrofit(t) == nil))
        }
        r.append(PriceEntry(category: "Fab", name: "Foundry-wafer (\(nodeTable[industryNode(year)].name))", price: nodeTable[industryNode(year)].wafer * foundryPriceMod, base: nodeTable[industryNode(year)].wafer, note: "per wafer, bij productie", available: year >= 1987))
        // Apparatuur
        for tl in toolSpecs {
            r.append(PriceEntry(category: "Apparatuur", name: tl.name, price: toolUnitPrice(tl), base: toolBasePrice(tl), note: "per stuk · \(toolCount(tl.id)) in bezit", available: toolUnavailable(tl) == nil))
        }
        // Secties
        r.append(PriceEntry(category: "Secties", name: "Ontwerplab niveau \(labLevel + 1)", price: labUpgradeCost(), base: labUpgradeCost() / max(fieldMult("design"), 0.01), note: "", available: labLevel < root.legal.maxLab))
        for d in divSpecs {
            r.append(PriceEntry(category: "Secties", name: "\(d.name) niveau \(level(d.id) + 1)", price: divisionCost(d), base: divisionCost(d) / max(fieldMult(d.field), 0.01), note: canBuild(d) ?? "", available: canBuild(d) == nil))
        }
        // Onderzoek
        for it in researchItems where !researchDone.contains(it.id) {
            r.append(PriceEntry(category: "Onderzoek", name: it.name, price: researchCost(it), base: researchCost(it) / max(fieldMult("rnd"), 0.01), note: "\(researchMonths(it)) mnd · \(researchState(it))", available: researchState(it) == "beschikbaar"))
        }
        for f in fieldSpecs {
            r.append(PriceEntry(category: "Onderzoeksvelden", name: "\(f.name) niveau \(fieldLevelOf(f.id) + 1)", price: fieldInvestCost(f.id, levels: 1), base: fieldInvestCost(f.id, levels: 1), note: "10 niveaus in één keer: \(money(fieldInvestCost(f.id, levels: 10)))", available: fieldLevelOf(f.id) < fieldCap))
        }
        // Software
        for k in SwKind.allCases {
            r.append(PriceEntry(category: "Software & AI", name: "Nieuw project: \(k.title)", price: softwareStartCost(k), base: softwareStartCost(k) / max(fieldMult("software"), 0.01), note: softwareUnavailable(k) ?? "", available: softwareUnavailable(k) == nil))
        }
        // Bedrijf
        r.append(PriceEntry(category: "Bedrijf", name: "Dochterbedrijf oprichten", price: E, base: E, note: "", available: root.legal.canSub))
        r.append(PriceEntry(category: "Bedrijf", name: "Sectie verplaatsen (herstructurering)", price: E * 0.15, base: E * 0.15, note: "", available: entities.count > 1))
        for l in [Legal.bv, .inc] where l != root.legal && root.legal != .ipo {
            r.append(PriceEntry(category: "Bedrijf", name: "Omzetten naar \(l.title)", price: conversionCost(to: l), base: conversionCost(to: l), note: "", available: true))
        }
        r.append(PriceEntry(category: "Bedrijf", name: "Marketing niveau \(marketing)", price: E * 0.02 * pow(Double(max(marketing, 0)), 1.2), base: E * 0.02 * pow(Double(max(marketing, 0)), 1.2), note: "per maand", available: true))
        return r
    }
}
