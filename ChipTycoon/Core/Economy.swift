import Foundation

func clamp(_ x: Double, _ a: Double, _ b: Double) -> Double { max(a, min(b, x)) }
func logi(_ x: Double) -> Double { 1 / (1 + exp(-x)) }

let beta = 2.0        // gevoeligheid van klanten voor kwaliteitsverschillen
let outsideA = 0.8    // aantrekkingskracht van "niet kopen / oude chips"

// MARK: - Markt

func segVol(_ s: Segment, _ y: Double) -> Double {
    y < s.start ? 0 : s.vmax * logi((y - s.ymid) / s.w)
}
func segPrice(_ s: Segment, _ y: Double) -> Double {
    s.p0 + (s.p1 - s.p0) * logi((y - s.ym) / s.wp)
}
func segPower(_ s: Segment, _ y: Double) -> Double {
    clamp(s.pw0 * pow(1.16, max(0, y - s.start)), s.pw0, s.pwMax)
}
func marketTotal(_ y: Double) -> Double {
    segments.reduce(0) { $0 + segVol($1, y) * segPrice($1, y) }
}
/// Maandelijkse schaal van de economie (≈3% van de totale chipmarkt): alle kosten en investeringen zijn hierop gebaseerd.
func scaleE(_ y: Double) -> Double { max(0.15e6, 0.03 * marketTotal(y)) }

func interestRate(_ y: Double) -> Double {
    let pts: [(Double, Double)] = [(1971, 0.07), (1980, 0.14), (1986, 0.09), (1995, 0.08), (2003, 0.05), (2009, 0.03), (2015, 0.035), (2021, 0.03), (2024, 0.06), (2030, 0.05), (2040, 0.05)]
    for i in 1..<pts.count where y <= pts[i].0 {
        let t = (y - pts[i - 1].0) / (pts[i].0 - pts[i - 1].0)
        return pts[i - 1].1 + (pts[i].1 - pts[i - 1].1) * clamp(t, 0, 1)
    }
    return 0.05
}

func foundryAvailable(_ node: Int, _ y: Double) -> Bool {
    y >= 1987 && nodeTable[node].year + 0.5 <= y
}

// MARK: - Techniek

struct Tech {
    var arch = 0, node = 0, cores = 1, cache = 0
    var accel = 0.0, pow = 1.0, relAll = 0.0, yieldM = 1.0, pk = 1.0, bug = 1.0
    var relSeg: [String: Double] = [:]
    var chiplet = false, hbm = false, euv = false, highna = false
}

func techStats(_ done: Set<String>) -> Tech {
    var t = Tech()
    for it in researchItems where done.contains(it.id) {
        let f = it.fx
        if let n = f.node { t.node = max(t.node, n) }
        if let a = f.arch { t.arch = max(t.arch, a) }
        if let c = f.cores { t.cores = max(t.cores, c) }
        if let c = f.cache { t.cache = max(t.cache, c) }
        if let a = f.accel { t.accel = max(t.accel, a) }
        if let p = f.pow { t.pow *= p }
        if let r = f.rel {
            if f.relSegs.isEmpty { t.relAll += r } else { for s in f.relSegs { t.relSeg[s, default: 0] += r } }
        }
        if let y = f.yieldM { t.yieldM *= y }
        if let p = f.pk { t.pk *= p }
        if let b = f.bug { t.bug *= b }
        if f.chiplet { t.chiplet = true }
        if f.hbm { t.hbm = true }
        if f.euv { t.euv = true }
        if f.highna { t.highna = true }
    }
    return t
}

enum Cache {
    static var ind: [Int: Tech] = [:]
    static var ref: [String: Double] = [:]
}
/// Techniek waar de hele industrie in een bepaald jaar over beschikt.
func industryTech(_ y: Double) -> Tech {
    let k = Int((y * 2).rounded())
    if let t = Cache.ind[k] { return t }
    let yy = Double(k) / 2
    let done = Set(researchItems.filter { $0.ind <= yy }.map { $0.id })
    let t = techStats(done)
    Cache.ind[k] = t
    return t
}
func industryNode(_ y: Double) -> Int {
    var n = 0
    for i in 0..<nodeTable.count {
        let d = i < 5 ? 0.0 : 0.5
        if nodeTable[i].year + d <= y { n = i }
    }
    return n
}

// MARK: - Chipontwerp

struct DesignCfg {
    var node = 0, arch = 0, cores = 1
    var clock = 0.8, cache = 0, accel = 0.0
}

struct DesignStats {
    var trans = 0.0, area = 0.0, maxArea = 800.0
    var perf = 0.0, power = 0.0, rel = 0.0, ghz = 0.0
}

func designStats(_ T: Tech, _ s: Segment, _ c: DesignCfg) -> DesignStats {
    let a = archTable[c.arch], n = nodeTable[c.node]
    let accel = clamp(c.accel, 0, 0.9)
    let cache = max(0, c.cache)
    let trans = a.tr * Double(c.cores) * (1 + 0.25 * Double(cache)) / (1 - accel) * 1.15
    let area = max(1.5, trans / n.dens)
    let ghz = n.fmax * c.clock
    let cacheMult = 1 + 0.12 * pow(Double(cache), 0.85)
    var perf = a.ipc * ghz * pow(Double(c.cores), 0.85) * cacheMult * (1 + s.accelK * accel)
    if T.hbm && (s.id == "dc" || s.id == "ai") { perf *= 1.25 }
    let power = max(0.002, area * n.pd * pow(c.clock, 2.5) * T.pow * (1 + 0.3 * accel))
    let rel = 0.90 + T.relAll + (T.relSeg[s.id] ?? 0) - max(0, c.clock - 0.85) * 0.25
    return DesignStats(trans: trans, area: area, maxArea: T.chiplet ? 1600 : 800, perf: perf, power: power, rel: rel, ghz: ghz)
}

func dieCount(_ area: Double, _ node: Int) -> Double {
    let wa = waferArea(node)
    let d = 2 * sqrt(wa / Double.pi)
    return max(1, (wa / area - Double.pi * d / sqrt(2 * area)).rounded(.down))
}

func yieldFor(_ area: Double, _ node: Int, maturity m: Double, _ T: Tech) -> Double {
    let d0 = 0.5 / (1 + 0.25 * Double(node)) * (1 + 4 * (1 - clamp(m, 0, 1)))
    let eff = T.chiplet ? min(area, 200) + max(0, area - 200) * 0.15 : area
    return clamp(exp(-d0 * eff / 100), 0.02, 0.98)
}

func foundryMaturity(_ node: Int, _ y: Double) -> Double {
    clamp((y - nodeTable[node].year) / 2.5, 0, 1)
}

/// Stukkosten van verpakking en test
func packagingCost(_ s: Segment, _ area: Double, _ y: Double, pkgLevel: Int, _ T: Tech) -> Double {
    (0.12 * segPrice(s, y) + 0.01 * area) * (1 - 0.1 * Double(pkgLevel)) * T.pk * (T.chiplet ? 1.25 : 1)
}

/// Beste ontwerp dat een techniekset toelaat voor een segment (gebruikt voor referentieprestaties en de knop "Beste ontwerp").
func autoDesign(_ T: Tech, _ s: Segment, node: Int, y: Double, arch: Int? = nil) -> (DesignCfg, DesignStats) {
    let budget = segPower(s, y) * 0.9
    let a = arch ?? T.arch
    let cmax = min(s.typCores, T.cores)
    let cacheL = min(s.typCache, T.cache)
    let ac = min(s.typAccel, T.accel)
    var best: (DesignCfg, DesignStats)?
    var cores = 1
    while cores <= cmax {
        var cl = 1.0
        while cl >= 0.25 {
            let cfg = DesignCfg(node: node, arch: a, cores: cores, clock: cl, cache: cacheL, accel: ac)
            let st = designStats(T, s, cfg)
            if st.area <= s.typArea && st.area <= st.maxArea && st.power <= budget {
                if best == nil || st.perf > best!.1.perf { best = (cfg, st) }
            }
            cl -= 0.05
        }
        cores *= 2
    }
    if let b = best { return b }
    let cfg = DesignCfg(node: node, arch: a, cores: 1, clock: 0.25, cache: 0, accel: 0)
    return (cfg, designStats(T, s, cfg))
}

/// Verwachte prestaties van de markt: wat de industrie in dat jaar kan.
func referencePerf(_ s: Segment, _ y: Double) -> Double {
    let k = Int((clamp(y, startYear, 2045) * 2).rounded())
    let key = "\(s.id)#\(k)"
    if let v = Cache.ref[key] { return v }
    let yy = Double(k) / 2
    let T = industryTech(yy)
    let ad = autoDesign(T, s, node: industryNode(yy), y: yy)
    let v = max(1e-7, 1.0 * ad.1.perf)
    Cache.ref[key] = v
    return v
}

/// De marktscore van een chip: boven 0 = beter dan het marktgemiddelde.
func marketScore(_ s: Segment, perf: Double, power: Double, rel: Double, price: Double, y: Double, brand: Double, bonus: Double) -> Double {
    let budget = segPower(s, y)
    let perfIdx = clamp(log(perf / referencePerf(s, y)), -2.5, 2.5)
    let effIdx = clamp(log(budget / power), -1.5, 0.8)
    let priceIdx = clamp(log(segPrice(s, y) / max(price, 1e-6)), -2, 2)
    let relIdx = (rel - s.relReq) * 10
    var v = s.wPerf * perfIdx + s.wEff * effIdx + s.wPrice * priceIdx + s.wRel * relIdx + 0.6 * (brand - 0.35) + bonus
    if power > budget * 1.5 { v -= (power / budget - 1.5) * 1.5 }
    return v
}

// MARK: - Opmaak (Nederlands)

func nl(_ x: Double, _ d: Int = 1) -> String {
    // Eigen opmaak met decimale komma: NumberFormatter gedraagt zich per platform verschillend.
    var str = String(format: "%.\(d)f", x)
    if let dot = str.firstIndex(of: ".") {
        str.replaceSubrange(dot...dot, with: ",")
    }
    // duizendtallen met punt
    let parts = str.split(separator: ",", omittingEmptySubsequences: false)
    var intPart = String(parts[0])
    let neg = intPart.hasPrefix("-")
    if neg { intPart.removeFirst() }
    var out = ""
    for (i, ch) in intPart.reversed().enumerated() {
        if i > 0 && i % 3 == 0 { out.append(".") }
        out.append(ch)
    }
    var res = String(out.reversed())
    if neg { res = "-" + res }
    if parts.count > 1 { res += "," + parts[1] }
    return res
}
func money(_ n: Double) -> String {
    let a = abs(n), s = n < 0 ? "−" : ""
    if !n.isFinite { return "–" }
    if a >= 1e12 { return "\(s)$\(nl(a / 1e12, 2)) bln" }
    if a >= 1e9 { return "\(s)$\(nl(a / 1e9, 2)) mld" }
    if a >= 1e6 { return "\(s)$\(nl(a / 1e6, 1)) mln" }
    if a >= 1e4 { return "\(s)$\(nl(a / 1e3, 0))k" }
    if a >= 100 { return "\(s)$\(nl(a, 0))" }
    return "\(s)$\(nl(a, 2))"
}
func count(_ n: Double) -> String {
    let a = abs(n)
    if a >= 1e9 { return "\(nl(a / 1e9, 2)) mld" }
    if a >= 1e6 { return "\(nl(a / 1e6, 1)) mln" }
    if a >= 1e4 { return "\(nl(a / 1e3, 0))k" }
    return nl(a, 0)
}
func pct(_ x: Double, _ d: Int = 0) -> String { "\(nl(x * 100, d))%" }
func watts(_ w: Double) -> String { w < 1 ? "\(nl(w * 1000, 0)) mW" : "\(nl(w, w < 10 ? 1 : 0)) W" }
func ghzText(_ g: Double) -> String { g < 0.1 ? "\(nl(g * 1000, 0)) MHz" : g < 1 ? "\(nl(g * 1000, 0)) MHz" : "\(nl(g, 2)) GHz" }
func transText(_ mtr: Double) -> String {
    if mtr >= 1000 { return "\(nl(mtr / 1000, 1)) mld" }
    if mtr >= 1 { return "\(nl(mtr, 1)) mln" }
    return nl(mtr * 1e6, 0)
}
let monthNames = ["jan", "feb", "mrt", "apr", "mei", "jun", "jul", "aug", "sep", "okt", "nov", "dec"]
func dateText(_ t: Int) -> String { "\(monthNames[t % 12]) \(1971 + t / 12)" }
