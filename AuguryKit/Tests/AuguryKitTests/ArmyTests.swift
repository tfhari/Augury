import XCTest
@testable import AuguryKit

/// Made-up stats, shaped like real datasheets. These tests check the
/// bookkeeping, not the numbers.
enum TestRules {
    static func weapon(_ name: String, _ type: WeaponType, a: String, skill: Int?, s: String = "4",
                       ap: Int = 0, d: String = "1", keywords: [WeaponKeyword] = []) -> WeaponProfile {
        WeaponProfile(name: name, type: type, range: type == .melee ? nil : "12", attacks: a, skill: skill,
                      strength: s, armourPenetration: ap, damage: d, keywords: keywords)
    }

    static func model(_ name: String, w: Int = 1) -> ModelProfile {
        ModelProfile(name: name, move: "7\"", toughness: 3, save: "4+", invulnerableSave: "5+",
                     wounds: w, leadership: "6+", objectiveControl: 1)
    }

    static let corsairs = Datasheet(
        id: "000002532", name: "Corsair Voidscarred", factionID: "AE",
        models: [model("Corsair Voidscarred"), model("Voidscarred Felarch", w: 2)],
        weapons: [
            weapon("Blaster", .ranged, a: "1", skill: 3, s: "8", ap: -3, d: "D6"),
            weapon("Shuriken pistol", .ranged, a: "1", skill: 3, ap: -1,
                   keywords: [WeaponKeyword(name: "PISTOL", raw: "Pistol")]),
            weapon("Neuro disruptor", .ranged, a: "1", skill: 3, ap: -2, d: "2"),
            weapon("Power sword", .melee, a: "3", skill: 3, s: "5", ap: -2),
            weapon("Close combat weapon", .melee, a: "2", skill: 3),
            weapon("Paired Hekatarii blades", .melee, a: "4", skill: 3, ap: -1),
        ]
    )

    static let warboss = Datasheet(
        id: "000000001", name: "Warboss", factionID: "OR",
        models: [model("Warboss", w: 6)],
        weapons: [
            weapon("Kombi-rokkit - Busta Rokkit", .ranged, a: "1", skill: 5, s: "10", ap: -2, d: "3"),
            weapon("Kombi-rokkit - Shoota", .ranged, a: "2", skill: 5),
            weapon("Big choppa", .melee, a: "5", skill: 2, s: "8", ap: -2, d: "2"),
        ]
    )

    static let dataset = RulesDataset(sourceName: "Test", sourceVersion: "t1", datasheets: [corsairs, warboss])
}

final class ArmyTests: XCTestCase {

    private func officialRoster() throws -> ParsedRoster {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "gw_slaneshmas", withExtension: "txt",
                                                  subdirectory: "Fixtures"))
        return try RosterImport.parse(String(contentsOf: url, encoding: .utf8))
    }

    private func corsairUnit() throws -> ArmyUnit {
        let army = ArmyBuilder.build(try officialRoster(), rules: TestRules.dataset)
        return try XCTUnwrap(army.units.first { $0.name == "Corsair Voidscarred" })
    }

    // MARK: - Loadout inference

    func testLoadoutInferenceKeepsKitsTogether() {
        let wargear = [
            ParsedWargear(count: 2, name: "Blaster"),
            ParsedWargear(count: 7, name: "Close combat weapon"),
            ParsedWargear(count: 1, name: "Faolchú"),
            ParsedWargear(count: 5, name: "Power sword"),
            ParsedWargear(count: 5, name: "Shuriken pistol"),
        ]
        let loadouts = LoadoutInference.distribute(wargear, across: 7)
        XCTAssertEqual(loadouts.count, 7)

        func has(_ loadout: [ParsedWargear], _ name: String) -> Bool { loadout.contains { $0.name == name } }
        XCTAssertTrue(loadouts.allSatisfy { has($0, "Close combat weapon") })
        XCTAssertEqual(loadouts.filter { has($0, "Blaster") }.count, 2)
        XCTAssertEqual(loadouts.filter { has($0, "Power sword") && has($0, "Shuriken pistol") }.count, 5)
        XCTAssertEqual(loadouts.filter { has($0, "Blaster") && has($0, "Power sword") }.count, 0)
        XCTAssertEqual(loadouts.filter { has($0, "Faolchú") }.count, 1)

        // Every item is accounted for.
        for item in wargear {
            let total = loadouts.flatMap { $0 }.filter { $0.name == item.name }.reduce(0) { $0 + $1.count }
            XCTAssertEqual(total, item.count, item.name)
        }
    }

    func testLoadoutInferenceWholeShares() {
        let loadouts = LoadoutInference.distribute([ParsedWargear(count: 4, name: "Bolt pistol")], across: 2)
        XCTAssertEqual(loadouts, [[ParsedWargear(count: 2, name: "Bolt pistol")],
                                  [ParsedWargear(count: 2, name: "Bolt pistol")]])
    }

    // MARK: - Building

    func testBuildsEveryModel() throws {
        let unit = try corsairUnit()
        XCTAssertEqual(unit.models.count, 10)
        XCTAssertEqual(unit.datasheetID, "000002532")
        XCTAssertEqual(unit.enhancements, ["Alacritous Assault"])
        XCTAssertTrue(unit.hasMixedModels)

        let felarch = try XCTUnwrap(unit.models.first { $0.name == "Voidscarred Felarch" })
        XCTAssertEqual(felarch.profile?.wounds, 2)
        XCTAssertEqual(felarch.otherWargear, ["Mistshield"])
        XCTAssertEqual(Set(felarch.weapons.map(\.name)),
                       ["Close combat weapon", "Neuro disruptor", "Power sword"])

        // Shade Runner isn't a named model on the test datasheet: falls back to the first stat line.
        let runner = try XCTUnwrap(unit.models.first { $0.name == "Shade Runner" })
        XCTAssertEqual(runner.profile?.name, "Corsair Voidscarred")
    }

    func testUnmatchedUnitsAreWarnedAbout() throws {
        let army = ArmyBuilder.build(try officialRoster(), rules: TestRules.dataset)
        XCTAssertTrue(army.warnings.contains("Couldn't find a datasheet for Wraithknight."))
        XCTAssertEqual(army.rulesVersion, "t1")
        XCTAssertEqual(army.armyDisposition, "Purge the Foe")

        let noRules = ArmyBuilder.build(try officialRoster(), rules: nil)
        XCTAssertEqual(noRules.warnings.count, 1)
        XCTAssertEqual(noRules.units.count, 10)
    }

    // MARK: - Attack rows

    func testAttackRowsTotalLivingModels() throws {
        let unit = try corsairUnit()
        let ranged = unit.attackRows(.ranged)

        let pistols = try XCTUnwrap(ranged.first { $0.weaponName == "Shuriken pistol" })
        // 5 troopers + Shade Runner + Soul Weaver.
        XCTAssertEqual(pistols.weaponCount, 7)
        XCTAssertEqual(pistols.totalAttacks, "7")

        let blasters = try XCTUnwrap(ranged.first { $0.weaponName == "Blaster" })
        XCTAssertEqual(blasters.weaponCount, 2)
        XCTAssertEqual(blasters.totalAttacks, "2")
        XCTAssertEqual(blasters.carrierLabel, "2 Corsair Voidscarred")

        let melee = unit.attackRows(.melee)
        let swords = try XCTUnwrap(melee.first { $0.weaponName == "Power sword" })
        // 5 troopers + Felarch + Soul Weaver.
        XCTAssertEqual(swords.weaponCount, 7)
        XCTAssertEqual(swords.totalAttacks, "21")
    }

    func testRemovingAModelRemovesItsWeapons() throws {
        let roster = try officialRoster()
        var army = ArmyBuilder.build(roster, rules: TestRules.dataset)
        let unitIndex = try XCTUnwrap(army.units.firstIndex { $0.name == "Corsair Voidscarred" })
        let unit = army.units[unitIndex]

        let casualty = try XCTUnwrap(unit.defaultCasualty)
        XCTAssertEqual(casualty.name, "Corsair Voidscarred")
        XCTAssertTrue(casualty.weapons.contains { $0.name == "Power sword" },
                      "Remove-one takes a basic trooper, not a special weapon")

        army.setModel(casualty.id, inUnit: unit.id, alive: false)
        let after = army.units[unitIndex]
        XCTAssertEqual(after.aliveModels.count, 9)
        XCTAssertEqual(after.attackRows(.ranged).first { $0.weaponName == "Shuriken pistol" }?.weaponCount, 6)
        XCTAssertEqual(after.attackRows(.melee).first { $0.weaponName == "Power sword" }?.totalAttacks, "18")

        army.setModel(casualty.id, inUnit: unit.id, alive: true)
        XCTAssertEqual(army.units[unitIndex].aliveModels.count, 10)
    }

    func testDestroyedUnit() throws {
        var unit = try corsairUnit()
        for index in unit.models.indices { unit.models[index].isAlive = false }
        XCTAssertTrue(unit.isDestroyed)
        XCTAssertNil(unit.defaultCasualty)
        XCTAssertEqual(unit.attackRows(.ranged), [])
    }

    func testMultiProfileWeapon() {
        let model = ArmyBuilder.makeModel(
            name: "Warboss",
            wargear: [ParsedWargear(count: 1, name: "Kombi-rokkit"), ParsedWargear(count: 1, name: "Big choppa")],
            sheet: TestRules.warboss
        )
        let unit = ArmyUnit(name: "Warboss", models: [model])
        let rows = unit.attackRows(.ranged)
        XCTAssertEqual(rows.count, 2)
        XCTAssertTrue(rows.allSatisfy(\.isAlternative))
        XCTAssertEqual(rows.map(\.weaponName), ["Kombi-rokkit", "Kombi-rokkit"])
        XCTAssertEqual(rows.map(\.profileName), ["Busta Rokkit", "Shoota"])
        XCTAssertFalse(unit.hasMixedModels)
    }

    func testDiceAttackTotals() {
        XCTAssertEqual(AttackMath.multiply("2", by: 4), "8")
        XCTAssertEqual(AttackMath.multiply("D6", by: 1), "D6")
        XCTAssertEqual(AttackMath.multiply("D6", by: 2), "2×D6")
        XCTAssertEqual(AttackMath.multiply("D6+1", by: 3), "3×(D6+1)")
    }

    // MARK: - Saving

    func testArmyStoreRoundTrip() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = ArmyStore(directory: directory)

        var army = ArmyBuilder.build(try officialRoster(), rules: TestRules.dataset)
        let unit = army.units[4]
        army.setModel(unit.models[0].id, inUnit: unit.id, alive: false)

        try store.save(army, as: .mine)
        XCTAssertEqual(store.load(.mine), army)
        XCTAssertNil(store.load(.opponent))

        try store.save(nil, as: .mine)
        XCTAssertNil(store.load(.mine))
    }
}

final class KeywordGlossaryTests: XCTestCase {

    func testNumberIsFilledIn() throws {
        let entry = try XCTUnwrap(KeywordGlossary.explain(WeaponKeyword(name: "SUSTAINED HITS", value: "2", raw: "")))
        XCTAssertEqual(entry.title, "Sustained Hits 2")
        XCTAssertTrue(entry.body.contains("2 extra hits"))
    }

    func testPlainBlastMeansOne() throws {
        let entry = try XCTUnwrap(KeywordGlossary.explain(WeaponKeyword(name: "BLAST", raw: "Blast")))
        XCTAssertEqual(entry.title, "Blast")
        XCTAssertTrue(entry.body.hasPrefix("Add 1 attack dice"))
    }

    func testAnti() throws {
        let entry = try XCTUnwrap(KeywordGlossary.explain(WeaponKeyword(name: "ANTI-INFANTRY", value: "4+", raw: "")))
        XCTAssertEqual(entry.title, "Anti-Infantry 4+")
        XCTAssertTrue(entry.body.contains("INFANTRY"))
    }

    func testCondition() throws {
        let keyword = WeaponKeyword(name: "LETHAL HITS", condition: "non-MONSTER/VEHICLE", raw: "")
        let entry = try XCTUnwrap(KeywordGlossary.explain(keyword))
        XCTAssertTrue(entry.body.hasSuffix("Only applies when the target is non-MONSTER/VEHICLE."))
    }

    func testUnknownKeyword() {
        XCTAssertNil(KeywordGlossary.explain(WeaponKeyword(name: "SHURIKEN", raw: "")))
    }

    /// Every keyword name the Wahapedia parser produces from the sample rows has an entry.
    func testSampleKeywordsAreCovered() {
        for raw in ["Rapid Fire 1", "BLAST 1", "Torrent", "LETHAL HITS", "Lance", "Twin-linked",
                    "Devastating Wounds", "Melta 2", "Hazardous", "Pistol", "Close-Quarters", "Cleave 1"] {
            XCTAssertTrue(KeywordGlossary.isKnown(WeaponKeywordParser.keyword(raw)), raw)
        }
    }
}
