import XCTest
#if canImport(ChipCore)
@testable import ChipCore
#endif

/// Eenvoudige "bot" die het spel speelt, om balans en stabiliteit te testen.
struct Autopilot {
    var aggressive = true
    var buildDivisions = true

    func play(_ g: inout GameState) {
        let e = g.E, y = g.year
        let T = g.tech
        // onderzoek: goedkoopste beschikbare eerst
        if g.researchActive.count < g.researchSlots {
            let cands = researchItems.filter { g.researchState($0) == "beschikbaar" }.sorted { $0.cost < $1.cost }
            for it in cands where g.available(0) > g.researchCost(it) * 3 {
                if g.startResearch(it.id) == nil { break }
            }
        }
        // nieuwe producten
        for s in segments where y >= s.start - 0.5 {
            let mine = g.products.filter { $0.seg == s.id && $0.status != .retired }
            if mine.contains(where: { $0.status == .dev }) { continue }
            let bestScore = mine.filter { $0.status == .sale }.map { $0.score }.max()
            let needNew = bestScore == nil ? true : (bestScore! < 0.15 && g.t % 6 == 0)
            if needNew {
                let (cfg, _) = g.bestDesign(seg: s)
                let pv = g.preview(seg: s, cfg: cfg, test: 1)
                if pv.canLaunch && g.available(0) > pv.cost * 4 && pv.score > -0.3 {
                    _ = g.startProduct(name: "", seg: s, cfg: cfg, test: 1)
                }
            }
        }
        for p in g.products where p.status == .sale && p.score < -1.2 && g.t - p.launchT > 24 { g.retire(p.id) }
        // fab
        if g.utilization > 0.9 || g.products.contains(where: { $0.mode == "Geen capaciteit" }) {
            let k = max(0.3, g.fab.k * 0.25)
            if g.fabExpandCost(k) < g.available(0) * 0.5 && !g.fab.queue.contains(where: { !$0.isTech }) { _ = g.expandFab(k) }
        }
        let want = min(T.node, nodeTable.count - 1)
        if want > g.fab.tech, g.canRetrofit(want) == nil, g.fabRetrofitCost(want) < g.available(0) * 0.4 { _ = g.retrofitFab(want) }
        if g.labLevel < 6, g.labUpgradeCost() < g.available(0) * 0.15 { _ = g.upgradeLab() }
        if buildDivisions {
            for d in divSpecs where g.canBuild(d) == nil && g.divisionCost(d) < g.available(0) * 0.12 { _ = g.buildDivision(d.id) }
        }
        // onderzoeksvelden, apparatuur, opdrachten en software
        if g.t % 6 == 0 {
            for f in fieldSpecs where g.fieldInvestCost(f.id, levels: 5) < g.available(0) * 0.03 { _ = g.investField(f.id, levels: 5) }
            for tl in toolSpecs where g.toolUnavailable(tl) == nil && g.toolTotalPrice(tl, 2) < g.available(0) * 0.02 { _ = g.buyTool(tl.id, count: 2) }
        }
        for c in g.contracts where c.status == .offered && g.available(0) > c.nre { _ = g.acceptContract(c.id) }
        for c in g.contracts where c.status == .accepted && !g.products.contains(where: { $0.contractId == c.id && $0.status == .dev }) {
            let s = segmentById[c.seg]!
            let (cfg, _) = g.bestDesign(seg: s)
            _ = g.startProduct(name: "", seg: s, cfg: cfg, test: 2, contractId: c.id)
        }
        for k in SwKind.allCases where g.softwareUnavailable(k) == nil && !g.software.contains(where: { $0.kind == k }) && g.softwareStartCost(k) < g.available(0) * 0.05 {
            _ = g.startSoftware(kind: k, name: "", license: k == .aiModel ? .openSource : .licensed)
        }
        if g.pending != nil { g.resolvePending(0) }
        _ = e
    }
}

final class SimTests: XCTestCase {
    func run(_ g0: GameState, bot: Autopilot?, report: Bool) -> GameState {
        var g = g0
        var lastYear = Int(g.year)
        while g.year < endYear && g.over == nil {
            if let b = bot { b.play(&g) }
            if g.pending != nil { g.resolvePending(0) }
            g.tick()
            XCTAssertTrue(g.totalCash.isFinite, "cash NaN in \(g.year)")
            XCTAssertTrue(g.mRev.isFinite && g.mProfit.isFinite)
            if Int(g.year) != lastYear {
                lastYear = Int(g.year)
                if report && lastYear % 5 == 0 {
                    let sh = g.segShare.map { "\($0.key):\(Int($0.value * 100))" }.sorted().joined(separator: " ")
                    print("\(lastYear) cash \(money(g.totalCash)) omzet/mnd \(money(g.mRev)) winst \(money(g.mProfit)) waarde \(money(g.netWorth)) fab \(nl(g.fab.k,1))k@\(nodeTable[g.fab.tech].name) util \(Int(g.utilization*100))% prod \(g.products.filter{$0.status == .sale}.count) merk \(nl(g.brand,2)) | \(sh)")
                }
            }
        }
        if let o = g.over { print("GAME OVER \(Int(g.year)): \(o)") }
        return g
    }

    func testBotFrom1971() {
        let g = run(GameState.new(name: "Test", legal: .bv, startYear: 1971), bot: Autopilot(), report: true)
        print("Markt 2040 per maand: \(money(marketTotal(2040)))")
        print("Eindwaarde \(money(g.netWorth)), jaar \(g.year)")
        XCTAssertNil(g.over)
    }

    func testDoNothingSurvivesOrDiesGracefully() {
        let g = run(GameState.new(name: "Test", legal: .eenmanszaak, startYear: 1971), bot: nil, report: false)
        print("Niets doen: jaar \(g.year) \(g.over ?? "overleefd")")
    }

    func testModernStarts() {
        for y in [1985.0, 1995.0, 2005.0, 2015.0, 2025.0] {
            let g = run(GameState.new(name: "Test", legal: .inc, startYear: y), bot: Autopilot(), report: false)
            print("Start \(Int(y)): eind \(Int(g.year)) waarde \(money(g.netWorth)) \(g.over ?? "")")
        }
    }

    func testCodableRoundtrip() throws {
        var g = GameState.new(name: "Test", legal: .bv, startYear: 1990)
        for _ in 0..<24 { g.tick() }
        let data = try JSONEncoder().encode(g)
        let h = try JSONDecoder().decode(GameState.self, from: data)
        XCTAssertEqual(h.t, g.t)
        XCTAssertEqual(h.products.count, g.products.count)
    }

    func testDifficultyMatters() {
        var res: [Difficulty: Double] = [:]
        for d in Difficulty.allCases {
            let g = run(GameState.new(name: "D", legal: .bv, startYear: 1985, difficulty: d), bot: Autopilot(), report: false)
            res[d] = g.netWorth
            print("Moeilijkheid \(d.title): eindwaarde \(money(g.netWorth)) \(g.over ?? "")")
        }
        XCTAssertGreaterThan(res[.easy]!, res[.hard]!)
    }

    func testFieldsToolsAndBulk() {
        var g = GameState.new(name: "F", legal: .bv, startYear: 1995)
        let ate = toolById["ate"]!
        XCTAssertLessThan(g.toolTotalPrice(ate, 10), g.toolUnitPrice(ate) * 10)       // staffelkorting
        let before = g.toolUnitPrice(ate)
        g.fieldLevel["packaging"] = 100
        XCTAssertLessThan(g.toolUnitPrice(ate), before)
        XCTAssertEqual(g.fieldMult("packaging"), 0.5, accuracy: 1e-9)
        // high-NA-achtige prijs in 2025: scanner op 1,4 nm moet honderden miljoenen kosten
        var m = GameState.new(name: "M", legal: .bv, startYear: 2025)
        m.fab.tech = 22
        m.fieldLevel["litho"] = 0
        print("Scanner 2025 op \(nodeTable[22].name): \(money(m.scannerPrice)), +\(m.scannerK)k wafers")
        XCTAssertGreaterThan(m.scannerPrice, 1e8)
        // onderzoek vóór gebruik
        var n = GameState.new(name: "N", legal: .bv, startYear: 1971)
        n.t += 12 * 15
        XCTAssertNotNil(n.canBuild(divSpecById["software"]!))
        n.researchDone.insert("u_software")
        XCTAssertNil(n.canBuild(divSpecById["software"]!))
        // apparatuur kopen
        n.researchDone.insert("q1")
        n.entities[0].cash = 1e12
        XCTAssertNil(n.buyTool("ate", count: 3))
        XCTAssertEqual(n.toolCount("ate"), 3)
        XCTAssertNil(n.investField("rnd", levels: 10))
        XCTAssertNotNil(n.priceList().first { $0.category == "Apparatuur" })
    }

    func testContractAcceptAndReject() {
        var g = GameState.new(name: "C", legal: .bv, startYear: 2005)
        g.entities[0].cash = 1e12
        let seg = segmentById["pc"]!
        let ref = referencePerf(seg, g.year)
        g.contracts.append(Contract(id: 99, client: "Test", seg: "pc", perfReq: ref * 50, maxPower: 1, minRel: 0.9, minArch: 0, minEco: 0, feature: nil, qty: 1e5, price: 200, nre: 1e6, duration: 24, deadlineMonths: 12, expiresT: g.t + 8))
        XCTAssertNil(g.acceptContract(99))
        let (cfg, _) = g.bestDesign(seg: seg)
        XCTAssertNil(g.startProduct(name: "X", seg: seg, cfg: cfg, test: 2, contractId: 99))
        for _ in 0..<30 { if g.pending != nil { g.resolvePending(0) }; g.tick() }
        let c = g.contracts.first { $0.id == 99 }!
        XCTAssertFalse(c.report.isEmpty, "onmogelijke eisen moeten worden afgekeurd")
        XCTAssertTrue(c.status == .accepted || c.status == .failed)
        // haalbare opdracht wordt goedgekeurd
        var h = GameState.new(name: "C2", legal: .bv, startYear: 2005)
        h.entities[0].cash = 1e12
        h.contracts.append(Contract(id: 7, client: "Ok", seg: "pc", perfReq: ref * 0.3, maxPower: 500, minRel: 0.5, minArch: 0, minEco: 0, feature: nil, qty: 1e5, price: 200, nre: 1e6, duration: 24, deadlineMonths: 30, expiresT: h.t + 8))
        _ = h.acceptContract(7)
        XCTAssertNil(h.startProduct(name: "Y", seg: seg, cfg: cfg, test: 2, contractId: 7))
        for _ in 0..<30 { if h.pending != nil { h.resolvePending(0) }; h.tick() }
        let c2 = h.contracts.first { $0.id == 7 }!
        XCTAssertTrue(c2.status == .active || c2.status == .completed, "status \(c2.status) \(c2.report)")
        XCTAssertGreaterThan(c2.earned, 0)
    }

    func testMarathonTempoIs40Hours() {
        let months = (endYear - startYear) * 12
        let hours = Tempo.marathon.secondsPerMonth(1) * months / 3600
        XCTAssertEqual(hours, 40, accuracy: 0.01)
        XCTAssertEqual(Tempo.marathon.secondsPerMonth(2) * 2, Tempo.marathon.secondsPerMonth(1), accuracy: 1e-9)
        XCTAssertEqual(Tempo.marathon.speeds, [0, 1, 2])
    }
}
