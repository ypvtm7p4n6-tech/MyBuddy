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
}
