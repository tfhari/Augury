import XCTest
@testable import AuguryKit

final class RosterImportTests: XCTestCase {

    private func fixture(_ name: String) throws -> String {
        let url = try XCTUnwrap(
            Bundle.module.url(forResource: name, withExtension: "txt", subdirectory: "Fixtures"),
            "Missing fixture \(name).txt"
        )
        return try String(contentsOf: url, encoding: .utf8)
    }

    private func unit(_ roster: ParsedRoster, _ name: String, _ nth: Int = 0) throws -> ParsedUnit {
        let matches = roster.units.filter { $0.name == name }
        XCTAssertGreaterThan(matches.count, nth, "No unit #\(nth) named \(name)")
        return try XCTUnwrap(matches.count > nth ? matches[nth] : nil)
    }

    // MARK: - Format detection

    func testDetectsBothFormats() throws {
        XCTAssertEqual(RosterImport.detectFormat(try fixture("gw_slaneshmas")), .gwApp)
        XCTAssertEqual(RosterImport.detectFormat(try fixture("nr_slaneshmas")), .newRecruitText)
        XCTAssertNil(RosterImport.detectFormat("just some text"))
        XCTAssertThrowsError(try RosterImport.parse("just some text")) { error in
            XCTAssertEqual(error as? RosterImportError, .unrecognizedFormat)
        }
    }

    // MARK: - Official app export

    func testOfficialAppHeaderAndFooter() throws {
        let roster = try RosterImport.parse(try fixture("gw_slaneshmas"))
        XCTAssertEqual(roster.format, .gwApp)
        XCTAssertEqual(roster.name, "Slaneshmas")
        XCTAssertEqual(roster.totalPoints, 1995)
        XCTAssertEqual(roster.faction, "Aeldari")
        XCTAssertEqual(roster.detachment, "Armoured Warhost and Eldritch Raiders")
        XCTAssertEqual(roster.detachmentPoints, 3)
        XCTAssertEqual(roster.armyDisposition, "Purge the Foe")
        XCTAssertEqual(roster.battleSize, "Strike Force")
        XCTAssertEqual(roster.pointsLimit, 2000)
        XCTAssertEqual(roster.unrecognizedHeaderLines, [])
        XCTAssertEqual(roster.exporterVersion, "v2.8.1 (1)")
        XCTAssertEqual(roster.dataVersion, "v995")
    }

    func testOfficialAppUnits() throws {
        let roster = try RosterImport.parse(try fixture("gw_slaneshmas"))
        XCTAssertEqual(roster.units.count, 10)
        XCTAssertEqual(roster.units.compactMap(\.points).reduce(0, +), 1995)

        let avatar = try unit(roster, "Avatar of Khaine")
        XCTAssertTrue(avatar.isWarlord)
        XCTAssertEqual(avatar.role, "CHARACTERS")
        XCTAssertEqual(avatar.wargear, [ParsedWargear(count: 1, name: "The Wailing Doom")])
        XCTAssertEqual(roster.units.filter(\.isWarlord).count, 1)

        let serpent = try unit(roster, "Wave Serpent")
        XCTAssertEqual(serpent.role, "DEDICATED TRANSPORTS")
        XCTAssertEqual(serpent.wargear.count, 3)

        let wraithknight = try unit(roster, "Wraithknight")
        XCTAssertEqual(wraithknight.wargear.first { $0.name == "Starcannon" }?.count, 2)

        XCTAssertEqual(try unit(roster, "Wraithknight with Ghostglaive", 0).points, 380)
        XCTAssertEqual(try unit(roster, "Wraithknight with Ghostglaive", 1).points, 400)
    }

    func testOfficialAppModelGroups() throws {
        let roster = try RosterImport.parse(try fixture("gw_slaneshmas"))
        let corsairs = try unit(roster, "Corsair Voidscarred")

        XCTAssertEqual(corsairs.role, "OTHER DATASHEETS")
        XCTAssertEqual(corsairs.enhancements, ["Alacritous Assault"])
        XCTAssertTrue(corsairs.wargear.isEmpty)
        XCTAssertEqual(corsairs.modelGroups.map(\.name),
                       ["Voidscarred Felarch", "Corsair Voidscarred", "Shade Runner", "Soul Weaver"])
        XCTAssertEqual(corsairs.modelGroups.map(\.count), [1, 7, 1, 1])
        XCTAssertEqual(corsairs.modelCount, 10)

        let troopers = corsairs.modelGroups[1]
        XCTAssertEqual(troopers.wargear, [
            ParsedWargear(count: 2, name: "Blaster"),
            ParsedWargear(count: 7, name: "Close combat weapon"),
            ParsedWargear(count: 1, name: "Faolchú"),
            ParsedWargear(count: 5, name: "Power sword"),
            ParsedWargear(count: 5, name: "Shuriken pistol"),
        ])
    }

    // MARK: - New Recruit export

    func testNewRecruitHeaderAndFooter() throws {
        let roster = try RosterImport.parse(try fixture("nr_slaneshmas"))
        XCTAssertEqual(roster.format, .newRecruitText)
        XCTAssertEqual(roster.name, "Imported List")
        XCTAssertEqual(roster.totalPoints, 1995)
        XCTAssertEqual(roster.faction, "Aeldari")
        XCTAssertEqual(roster.detachment, "Armoured Warhost and Eldritch Raiders")
        XCTAssertEqual(roster.detachmentPoints, 3)
        XCTAssertEqual(roster.armyDisposition, "Purge the Foe")
        XCTAssertEqual(roster.battleSize, "Strike Force")
        XCTAssertEqual(roster.pointsLimit, 2000)
        XCTAssertEqual(roster.exporterVersion, "v39.10")
        XCTAssertEqual(roster.dataVersion, "v2")
    }

    func testNewRecruitContinuationLines() throws {
        let roster = try RosterImport.parse(try fixture("nr_slaneshmas"))
        XCTAssertEqual(roster.units.count, 10)

        let farseer = try unit(roster, "Farseer Skyrunner")
        XCTAssertEqual(farseer.wargear.map(\.name),
                       ["Eldritch Storm", "Shuriken Pistol", "Singing Spear", "Twin Shuriken Catapult"])
        XCTAssertTrue(farseer.modelGroups.isEmpty)
    }

    func testNewRecruitModelGroups() throws {
        let roster = try RosterImport.parse(try fixture("nr_slaneshmas"))
        let corsairs = try unit(roster, "Corsair Voidscarred")

        XCTAssertEqual(corsairs.enhancements, ["Alacritous Assault"])
        XCTAssertEqual(corsairs.modelGroups.map(\.name),
                       ["Voidscarred Felarch", "Voidscarred", "Voidscarred with Corsair blaster"])
        XCTAssertEqual(corsairs.modelGroups.map(\.count), [1, 8, 1])
        XCTAssertEqual(corsairs.modelCount, 10)
        XCTAssertEqual(corsairs.modelGroups[0].wargear.count, 4)
        XCTAssertEqual(corsairs.modelGroups[1].wargear.count, 5)
        XCTAssertEqual(corsairs.modelGroups[1].wargear.first { $0.name == "Power sword" }?.count, 7)
        XCTAssertEqual(corsairs.modelGroups[2].wargear.map(\.name), ["Close combat weapon", "Corsair blaster"])
    }

    // MARK: - Line helpers

    func testWargearCounts() {
        XCTAssertEqual(RosterTextParser.parseWargear("2x Blaster"), ParsedWargear(count: 2, name: "Blaster"))
        XCTAssertEqual(RosterTextParser.parseWargear("Mistshield"), ParsedWargear(count: 1, name: "Mistshield"))
        XCTAssertEqual(RosterTextParser.parseWargear("1x Relic [20 pts]"), ParsedWargear(count: 1, name: "Relic"))
    }

    func testIndentationLevels() {
        XCTAssertEqual(RosterTextParser.lineItem(from: "  \u{2022} 1x Felarch")?.level, 1)
        XCTAssertEqual(RosterTextParser.lineItem(from: "     \u{25E6} 1x Mistshield")?.level, 2)
        XCTAssertEqual(RosterTextParser.lineItem(from: "    1x Shuriken Pistol")?.level, 1)
        XCTAssertEqual(RosterTextParser.lineItem(from: "    \u{2022} 1x Close combat weapon")?.level, 2)
        XCTAssertEqual(RosterTextParser.lineItem(from: "      1x Mistshield")?.level, 2)
    }
}
