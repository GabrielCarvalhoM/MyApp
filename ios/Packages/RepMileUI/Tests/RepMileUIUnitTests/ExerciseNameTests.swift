import CoachingPresentation
import Foundation
import XCTest
@testable import RepMileUI

/// #181: every exercise id the engine can emit (the configurations of CoachingCore's bound repertoire catalog, read-only) has a popular
/// pt-BR name in the copy table, so no screen falls back to a catalogue id such as `leg-extension-machine`. en/es may be PENDING_TRANSLATION
/// (that locale ships the pt-BR name), never missing.
final class ExerciseNameTests: XCTestCase {
    /// `CoachingCore/r7/b0/REPERTOIRE_CATALOG_B0.json`, the catalog `src/r7b-repertoire.mjs` loads (`strength.configurations[].id`).
    private static let catalog = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .appendingPathComponent("../../../../../CoachingCore/r7/b0/REPERTOIRE_CATALOG_B0.json").standardized
    private static let copy = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../Copy/copy.psv").standardized

    private struct Catalog: Decodable {
        struct Strength: Decodable { let configurations: [Configuration] }
        struct Configuration: Decodable { let id: String }
        let strength: Strength
    }

    private func catalogIds() throws -> [String] {
        let data = try Data(contentsOf: Self.catalog)
        return try JSONDecoder().decode(Catalog.self, from: data).strength.configurations.map(\.id)
    }

    /// `exercise.<id>` rows of copy.psv: key → (pt-BR, en, es).
    private func copyRows() throws -> [String: [String]] {
        let text = try String(contentsOf: Self.copy, encoding: .utf8)
        var rows: [String: [String]] = [:]
        for line in text.split(separator: "\n") where line.hasPrefix("exercise.") {
            let parts = line.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
            rows[parts[0]] = Array(parts.dropFirst())
        }
        return rows
    }

    func testTheCatalogIsReadAndHasEveryConfiguration() throws {
        let ids = try catalogIds()
        XCTAssertEqual(ids.count, 76, "R7B0-CATALOG-2 holds 76 configurations (39 R6-origin + 37 B0-origin)")
        XCTAssertEqual(Set(ids).count, ids.count)
    }

    func testEveryCatalogIdHasAPortugueseNameThatIsNotTheId() throws {
        let rows = try copyRows()
        var missing: [String] = []
        for id in try catalogIds() {
            guard let row = rows["exercise." + id], row.count == 3, !row[0].isEmpty, row[0] != "PENDING_TRANSLATION" else { missing.append(id); continue }
            XCTAssertNotEqual(row[0].lowercased(), id, "\(id): the pt-BR name is the catalogue id")
            XCTAssertFalse(row[0].contains("-") && !row[0].contains(" "), "\(id): '\(row[0])' reads as an id, not a name")
            XCTAssertFalse(row[1].isEmpty || row[2].isEmpty, "\(id): en/es must be a name or PENDING_TRANSLATION, never empty")
        }
        XCTAssertEqual(missing, [], "catalogue ids without a pt-BR name fall back to the raw id on screen")
    }

    /// The bundled pt-BR table resolves every id through `L.code` (the path every screen uses), with no raw-id fallback.
    func testTheShippedTableResolvesEveryCatalogId() throws {
        for id in try catalogIds() {
            let name = L.code("exercise", Code(raw: id))
            XCTAssertNotNil(name, "\(id) has no shipped name")
            XCTAssertNotEqual(name, id)
        }
    }

    func testTheExamplesOfTheIssueReadAsPopularNames() throws {
        let rows = try copyRows()
        XCTAssertEqual(rows["exercise.leg-extension-machine"]?.first, "Cadeira extensora")
        // Founder Decision card #194 (provisional): dead bug and bird dog keep the gym's own names.
        XCTAssertEqual(rows["exercise.dead-bug"]?.first, "Dead bug")
        XCTAssertEqual(rows["exercise.dead-bug-practice"]?.first, "Dead bug (técnica)")
        XCTAssertEqual(rows["exercise.bird-dog"]?.first, "Bird dog")
    }
}
