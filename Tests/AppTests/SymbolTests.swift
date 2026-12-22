import UIKit
import XCTest
@testable import MyBuddy

/// Elk SF Symbol in de broncode bestaat. Een verkeerde naam geeft geen fout maar een leeg vakje: "Werk 2 uur extra per week" had zo
/// geen pictogram. De test leest de Swift-bestanden van de app (de simulator ziet de schijf van de Mac).
@MainActor
final class SymbolTests: XCTestCase {
    func testEverySymbolInTheSourceExists() throws {
        let app = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("App")
        guard let files = FileManager.default.enumerator(at: app, includingPropertiesForKeys: nil) else {
            throw XCTSkip("de broncode is hier niet te lezen")
        }
        // Alleen teksten direct achter een label voor een symbool, en in Versnellers elke tekst in de vorm van een symboolnaam.
        let labelled = try NSRegularExpression(pattern: #"(?:symbol|systemImage|systemName|Symbol): "([a-z0-9.]+)""#)
        let dotted = try NSRegularExpression(pattern: #""([a-z0-9]+(?:\.[a-z0-9]+)+)""#)
        var checked = 0
        var missing: [String] = []
        for case let file as URL in files where file.pathExtension == "swift" {
            guard let source = try? String(contentsOf: file, encoding: .utf8) else { continue }
            let expression = file.lastPathComponent == "Accelerators.swift" ? dotted : labelled
            for match in expression.matches(in: source, range: NSRange(source.startIndex..., in: source)) {
                guard let range = Range(match.range(at: 1), in: source) else { continue }
                let name = String(source[range])
                checked += 1
                if UIImage(systemName: name) == nil { missing.append("\(file.lastPathComponent): \(name)") }
            }
        }
        guard checked > 0 else { throw XCTSkip("de broncode is hier niet te lezen") }
        XCTAssertGreaterThan(checked, 100)
        XCTAssertEqual(missing, [], "deze symbolen bestaan niet")
    }
}
