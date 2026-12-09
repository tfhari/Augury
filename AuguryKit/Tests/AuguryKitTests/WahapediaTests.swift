import XCTest
@testable import AuguryKit

/// Rows below are copied from Wahapedia's live 11th edition files (Dec 2026),
/// except Datasheets.csv, whose rows are trimmed to the columns we read.
final class WahapediaTests: XCTestCase {

    static let datasheetsCSV = [
        "id|name|faction_id|source_id|legend|role|loadout|transport|virtual|is_support|leader_head|leader_footer|damaged_w|damaged_description|link|",
        "000000001|Warboss|OR|000000001|false|Characters|||false|false|||||https://wahapedia.ru|",
        "000000002|Warboss in Mega Armour|OR|000000001|false|Characters|||false|false|||1-3|<b>Worse</b> while damaged.|https://wahapedia.ru|",
    ].joined(separator: "\n")

    static let modelsCSV = """
    datasheet_id|line|name|M|T|Sv|inv_sv|inv_sv_descr|W|Ld|OC|base_size|base_size_descr|
    000000001|1|Warboss|6"|6|4+|5||6|6+|1|50mm||
    000000002|1|Warboss in Mega Armour|5"|7|2+|5||7|6+|1|50mm||
    """

    static let wargearCSV = """
    datasheet_id|line|line_in_wargear|dice|name|description|range|type|A|BS_WS|S|AP|D|
    000000001|1|1||Kombi-rokkit - Busta Rokkit||24|Ranged|1|5|10|-2|3|
    000000001|2|2||Kombi-rokkit - Shoota|LETHAL HITS: non-MONSTER/VEHICLE, Rapid Fire 1|18|Ranged|2|5|4|0|1|
    000000001|3|1||Kombi-skorcha - Shoota|LETHAL HITS: non-MONSTER/VEHICLE, Rapid Fire 1|18|Ranged|2|5|4|0|1|
    000000001|4|2||Kombi-skorcha - Skorcha|BLAST 1, Torrent|12|Ranged|3|-|5|0|1|
    000000001|5|1||Kustom Shoota|LETHAL HITS: non-MONSTER/VEHICLE, Rapid Fire 2|18|Ranged|4|5|4|0|1|
    """

    static let costsCSV = """
    datasheet_id|line|description|cost|
    000000001|1|YOUR UNIT COSTS||
    000000001|2|1 model|100|
    000000002|1|YOUR 1ST TO 2ND UNITS COST||
    000000002|2|1 model|115|
    000000002|3|YOUR 3RD+ UNIT COSTS||
    000000002|4|1 model|135|
    """

    static func buildSample() -> [Datasheet] {
        WahapediaDatasetBuilder.build(.init(
            datasheets: datasheetsCSV, models: modelsCSV, wargear: wargearCSV, costs: costsCSV
        ))
    }

    // MARK: - CSV

    func testPipeCSVDropsTrailingDelimiter() {
        let csv = PipeCSV("a|b|c|\n1||3|\n")
        XCTAssertEqual(csv.columns, ["a", "b", "c"])
        XCTAssertEqual(csv.rows.count, 1)
        XCTAssertEqual(csv.rows[0]["a"], "1")
        XCTAssertNil(csv.rows[0].text("b"))
        XCTAssertEqual(csv.rows[0].text("c"), "3")
    }

    func testLastUpdateFile() {
        let csv = PipeCSV("last_update|\n2026-12-04 20:51:58|\n")
        XCTAssertEqual(csv.rows.first?.text("last_update"), "2026-12-04 20:51:58")
    }

    func testHTMLToPlainText() {
        XCTAssertEqual(HTMLText.plain("<b>Lance</b> &amp; more<br>next"), "Lance & more\nnext")
    }

    // MARK: - Keywords

    func testKeywordsWithConditionAndValue() {
        let result = WeaponKeywordParser.parse("LETHAL HITS: non-MONSTER/VEHICLE, Rapid Fire 1")
        XCTAssertNil(result.notes)
        XCTAssertEqual(result.keywords, [
            WeaponKeyword(name: "LETHAL HITS", value: nil, condition: "non-MONSTER/VEHICLE",
                          raw: "LETHAL HITS: non-MONSTER/VEHICLE"),
            WeaponKeyword(name: "RAPID FIRE", value: "1", condition: nil, raw: "Rapid Fire 1"),
        ])
    }

    func testKeywordValues() {
        XCTAssertEqual(WeaponKeywordParser.keyword("Anti-infantry 4+").name, "ANTI-INFANTRY")
        XCTAssertEqual(WeaponKeywordParser.keyword("Anti-infantry 4+").value, "4+")
        XCTAssertEqual(WeaponKeywordParser.keyword("Sustained Hits D3").value, "D3")
        XCTAssertEqual(WeaponKeywordParser.keyword("Lance").name, "LANCE")
        XCTAssertNil(WeaponKeywordParser.keyword("Lance").value)
    }

    func testProseBecomesNotes() {
        let text = "Each time this weapon is selected to shoot, pick one target."
        let result = WeaponKeywordParser.parse(text)
        XCTAssertEqual(result.keywords, [])
        XCTAssertEqual(result.notes, text)
    }

    func testEmptyKeywords() {
        XCTAssertEqual(WeaponKeywordParser.parse(nil).keywords, [])
        XCTAssertEqual(WeaponKeywordParser.parse("").keywords, [])
    }

    // MARK: - Builder

    func testBuilderJoinsFiles() throws {
        let sheets = Self.buildSample()
        XCTAssertEqual(sheets.map(\.name), ["Warboss", "Warboss in Mega Armour"])

        let warboss = try XCTUnwrap(sheets.first)
        XCTAssertEqual(warboss.factionID, "OR")
        XCTAssertEqual(warboss.role, "Characters")
        XCTAssertFalse(warboss.isLegends)

        let model = try XCTUnwrap(warboss.models.first)
        XCTAssertEqual(model.toughness, 6)
        XCTAssertEqual(model.save, "4+")
        XCTAssertEqual(model.invulnerableSave, "5+")
        XCTAssertEqual(model.wounds, 6)
        XCTAssertEqual(model.objectiveControl, 1)
        XCTAssertEqual(model.move, "6\"")

        XCTAssertEqual(warboss.weapons.count, 5)
        XCTAssertEqual(warboss.weapons.map(\.name).first, "Kombi-rokkit - Busta Rokkit")
    }

    func testWeaponProfiles() throws {
        let weapons = try XCTUnwrap(Self.buildSample().first?.weapons)

        let rokkit = weapons[0]
        XCTAssertEqual(rokkit.type, .ranged)
        XCTAssertEqual(rokkit.range, "24")
        XCTAssertEqual(rokkit.attacks, "1")
        XCTAssertEqual(rokkit.skill, 5)
        XCTAssertEqual(rokkit.strength, "10")
        XCTAssertEqual(rokkit.armourPenetration, -2)
        XCTAssertEqual(rokkit.damage, "3")
        XCTAssertEqual(rokkit.keywords, [])

        let skorcha = weapons[3]
        XCTAssertNil(skorcha.skill, "Torrent weapons have no BS")
        XCTAssertEqual(skorcha.keywords.map(\.name), ["BLAST", "TORRENT"])
        XCTAssertEqual(skorcha.keywords.first?.value, "1")

        // Same stats but different weapons: they must not merge.
        XCTAssertNotEqual(weapons[1].mergeKey, weapons[2].mergeKey)
        // A better-BS copy (a Leader's version) must not merge either.
        var leaderCopy = weapons[1]
        XCTAssertEqual(leaderCopy.mergeKey, weapons[1].mergeKey)
        leaderCopy.skill = 3
        XCTAssertNotEqual(leaderCopy.mergeKey, weapons[1].mergeKey)
    }

    func testCostTiers() throws {
        let sheets = Self.buildSample()
        XCTAssertEqual(sheets[0].costs, [UnitCost(tier: "YOUR UNIT COSTS", description: "1 model", points: 100)])
        XCTAssertEqual(sheets[1].costs, [
            UnitCost(tier: "YOUR 1ST TO 2ND UNITS COST", description: "1 model", points: 115),
            UnitCost(tier: "YOUR 3RD+ UNIT COSTS", description: "1 model", points: 135),
        ])
    }

    func testDamagedBracket() {
        let megaArmour = Self.buildSample()[1]
        XCTAssertEqual(megaArmour.damagedWounds, "1-3")
        XCTAssertEqual(megaArmour.damagedDescription, "Worse while damaged.")
    }

    func testInteger() {
        XCTAssertEqual(WahapediaDatasetBuilder.integer("3+"), 3)
        XCTAssertEqual(WahapediaDatasetBuilder.integer("-2"), -2)
        XCTAssertEqual(WahapediaDatasetBuilder.integer("6\""), 6)
        XCTAssertNil(WahapediaDatasetBuilder.integer("-"))
        XCTAssertNil(WahapediaDatasetBuilder.integer(nil))
    }
}
