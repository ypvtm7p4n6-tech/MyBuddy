import SwiftUI
import Observation

/// Houdt het lopende spel vast, draait de spelklok en slaat op.
@Observable
@MainActor
final class GameStore {
    var game: GameState?
    var speed = 0
    var toast: String?
    var hasSave = false
    var dismissedFinish = false

    private var clock: Timer?
    private var accumulator = 0.0

    static let placeholder = GameState.new(name: "", legal: .bv, startYear: 1971)
    /// Veilige toegang: de views gebruiken dit zodat ze nooit op een lege status crashen.
    var g: GameState { game ?? GameStore.placeholder }

    private static var saveURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base.appendingPathComponent("chiptycoon-save-v2.json")
    }

    init() {
        hasSave = FileManager.default.fileExists(atPath: GameStore.saveURL.path)
        startClock()
        prepareDemoIfRequested()
    }

    // MARK: Demo (voor schermafbeeldingen in CI): -ct-demo <jaar> [-ct-section <naam>] [-ct-tab <nummer>]

    static var launchArgs: [String] { ProcessInfo.processInfo.arguments }
    static func argument(_ key: String) -> String? {
        guard let i = launchArgs.firstIndex(of: key), i + 1 < launchArgs.count else { return nil }
        return launchArgs[i + 1]
    }

    private func prepareDemoIfRequested() {
        guard let yearText = GameStore.argument("-ct-demo"), let year = Double(yearText) else { return }
        var g = GameState.new(name: "Demo Chips BV", legal: .bv, startYear: year, seed: 7)
        for d in divSpecs where g.canBuild(d) == nil && ["memory", "assembly", "software", "packaging"].contains(d.id) { _ = g.buildDivision(d.id) }
        if let it = researchItems.first(where: { g.researchState($0) == "beschikbaar" }) { _ = g.startResearch(it.id) }
        if let s = g.researchedSegments.first(where: { $0.id == "laptop" }) ?? g.researchedSegments.first {
            let (cfg, _) = g.bestDesign(seg: s)
            _ = g.startProduct(name: "Demo-X1", seg: s, cfg: cfg, test: 1)
        }
        _ = g.createSub(name: "Demo Fab BV", legal: .bv)
        for _ in 0..<30 {
            g.tick()
            if g.pending != nil { g.resolvePending(0) }
        }
        game = g
    }

    func newGame(name: String, legal: Legal, startYear: Double, difficulty: Difficulty = .normal, tempo: Tempo = .marathon) {
        game = GameState.new(name: name.isEmpty ? "Mijn Chipbedrijf" : name, legal: legal, startYear: startYear,
                             seed: UInt64.random(in: 1...UInt64.max / 2), difficulty: difficulty, tempo: tempo)
        speed = 0
        dismissedFinish = false
        save()
    }

    func load() {
        guard let data = try? Data(contentsOf: GameStore.saveURL),
              let loaded = try? JSONDecoder().decode(GameState.self, from: data) else {
            showToast("Opgeslagen spel kon niet worden geladen.")
            return
        }
        game = loaded
        speed = 0
    }

    func save() {
        guard let game, game.over == nil, let data = try? JSONEncoder().encode(game) else { return }
        try? data.write(to: GameStore.saveURL, options: .atomic)
        hasSave = true
    }

    /// Zet de snelheid; alleen standen die bij het gekozen tempo horen.
    func setSpeed(_ s: Int) {
        let allowed = g.tempo.speeds
        speed = allowed.contains(s) ? s : (allowed.last ?? 0)
    }

    /// Wissel van tempo tijdens het spel.
    func setTempo(_ t: Tempo) {
        guard var g = game else { return }
        g.tempo = t
        game = g
        if !t.speeds.contains(speed) { speed = t.speeds.last ?? 0 }
    }

    /// Resterende echte speeltijd tot 2040 bij de normale stand.
    var remainingRealTime: String {
        let months = max(0, (endYear - g.year) * 12)
        let secs = months * g.tempo.secondsPerMonth(1)
        let h = Int(secs / 3600), m = Int(secs.truncatingRemainder(dividingBy: 3600) / 60)
        return h > 0 ? "nog \(h) u \(m) min" : "nog \(m) min"
    }

    func showToast(_ text: String) {
        toast = text
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 3_500_000_000)
            if self?.toast == text { self?.toast = nil }
        }
    }

    /// Voer een speleractie uit; een foutmelding verschijnt als melding.
    @discardableResult
    func perform(_ action: (inout GameState) -> String?) -> Bool {
        guard var g = game else { return false }
        let error = action(&g)
        game = g
        if let error { showToast(error); return false }
        return true
    }

    // MARK: Spelklok

    private func startClock() {
        guard clock == nil else { return }
        clock = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.step(0.05) }
        }
    }

    private func step(_ dt: Double) {
        guard speed > 0, var g = game, g.over == nil, g.pending == nil else { return }
        if !g.tempo.speeds.contains(speed) { speed = g.tempo.speeds.last ?? 0 }
        accumulator += dt
        let spm = g.tempo.secondsPerMonth(speed)
        var n = 0
        while accumulator >= spm && n < 3 && g.over == nil && g.pending == nil {
            accumulator -= spm
            g.tick()
            n += 1
            if g.t % 12 == 0 { game = g; save() }
        }
        game = g
        if g.over != nil || g.pending != nil { speed = 0 }
    }
}
