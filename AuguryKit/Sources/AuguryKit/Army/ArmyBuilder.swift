import Foundation

/// Turns an imported list into an `Army`: finds each unit's datasheet,
/// gives every model its stat line and weapons, and works out who carries
/// what when the export only lists totals.
public enum ArmyBuilder {

    public static func build(_ roster: ParsedRoster, rules: RulesDataset?) -> Army {
        var warnings: [String] = []
        if rules == nil {
            warnings.append("No rules data yet, so weapon stats are missing. Refresh rules data and import again.")
        }

        let units = roster.units.map { parsed -> ArmyUnit in
            let sheet = rules.flatMap { datasheet(named: parsed.name, in: $0) }
            if rules != nil, sheet == nil {
                warnings.append("Couldn't find a datasheet for \(parsed.name).")
            }
            var unit = ArmyUnit(
                name: parsed.name,
                datasheetID: sheet?.id,
                role: parsed.role,
                points: parsed.points,
                isWarlord: parsed.isWarlord,
                enhancements: parsed.enhancements,
                damagedWounds: sheet?.damagedWounds,
                damagedDescription: sheet?.damagedDescription
            )

            if parsed.modelGroups.isEmpty {
                // Single-model unit: the model is the unit.
                unit.models = [makeModel(name: parsed.name, wargear: parsed.wargear, sheet: sheet)]
            } else {
                for group in parsed.modelGroups {
                    let loadouts = LoadoutInference.distribute(group.wargear, across: group.count)
                    for loadout in loadouts {
                        unit.models.append(makeModel(name: group.name, wargear: loadout, sheet: sheet))
                    }
                }
            }
            return unit
        }

        return Army(
            name: roster.name,
            faction: roster.faction,
            detachment: roster.detachment,
            armyDisposition: roster.armyDisposition,
            totalPoints: roster.totalPoints,
            units: units,
            warnings: warnings,
            rulesVersion: rules?.sourceVersion
        )
    }

    static func makeModel(name: String, wargear: [ParsedWargear], sheet: Datasheet?) -> ArmyModel {
        var weapons: [EquippedWeapon] = []
        var other: [String] = []
        for item in wargear {
            let profiles = sheet.map { weaponProfiles(named: item.name, in: $0) } ?? []
            if profiles.isEmpty {
                other.append(item.count > 1 ? "\(item.count)× \(item.name)" : item.name)
            } else {
                weapons.append(EquippedWeapon(name: item.name, count: item.count, profiles: profiles))
            }
        }
        return ArmyModel(
            name: name,
            profile: sheet.flatMap { modelProfile(named: name, in: $0) },
            weapons: weapons,
            otherWargear: other
        )
    }

    // MARK: - Matching

    /// Prefers a current datasheet over a Legends one with the same name.
    static func datasheet(named name: String, in rules: RulesDataset) -> Datasheet? {
        let key = NameNormalizer.key(name)
        let matches = rules.datasheets.filter { NameNormalizer.key($0.name) == key }
        return matches.first { !$0.isLegends } ?? matches.first
    }

    /// The model's own stat line if the datasheet has one by that name,
    /// otherwise the datasheet's first.
    static func modelProfile(named name: String, in sheet: Datasheet) -> ModelProfile? {
        let key = NameNormalizer.key(name)
        return sheet.models.first { NameNormalizer.key($0.name) == key } ?? sheet.models.first
    }

    /// Every profile for a weapon: an exact name match, or all the
    /// "Weapon - Profile" rows of a multi-profile weapon.
    static func weaponProfiles(named name: String, in sheet: Datasheet) -> [WeaponProfile] {
        let key = NameNormalizer.key(name)
        var found = sheet.weapons.filter { NameNormalizer.key($0.name) == key }
        if found.isEmpty {
            found = sheet.weapons.filter { weapon in
                guard let range = weapon.name.range(of: " - ") else { return false }
                return NameNormalizer.key(String(weapon.name[..<range.lowerBound])) == key
            }
        }
        var unique: [WeaponProfile] = []
        for profile in found where !unique.contains(where: { $0.mergeKey == profile.mergeKey }) {
            unique.append(profile)
        }
        return unique
    }
}

/// Splits a model group's wargear totals into one loadout per model.
///
/// Example, 7 Corsair Voidscarred with 2 blasters, 7 close combat weapons,
/// 1 Faolchú, 5 power swords and 5 shuriken pistols:
/// - Items every model has (7 close combat weapons) go to everyone.
/// - Items with the same leftover count are treated as one kit (power
///   sword + pistol, 5 each) and go to the same models.
/// - Bigger kits are placed first; each kit goes to the models carrying
///   the fewest extra items so far.
///
/// Result: 5 models with power sword, pistol and close combat weapon (one
/// of them with the Faolchú), and 2 with blaster and close combat weapon.
/// It's a best guess; the loadout screen lets you fix it.
public enum LoadoutInference {

    public static func distribute(_ wargear: [ParsedWargear], across modelCount: Int) -> [[ParsedWargear]] {
        guard modelCount > 0 else { return [] }
        var loadouts = Array(repeating: [ParsedWargear](), count: modelCount)
        var load = Array(repeating: 0, count: modelCount)

        // Whole shares first: 7 swords on 7 models is one each.
        var leftovers: [(item: String, count: Int)] = []
        for item in wargear {
            let each = item.count / modelCount
            let remainder = item.count % modelCount
            if each > 0 {
                for index in 0..<modelCount {
                    loadouts[index].append(ParsedWargear(count: each, name: item.name))
                }
            }
            if remainder > 0 {
                leftovers.append((item.name, remainder))
            }
        }

        // Group leftovers that share a count into kits, biggest kits first.
        var kitOrder: [Int] = []
        var kits: [Int: [String]] = [:]
        for leftover in leftovers {
            if kits[leftover.count] == nil { kitOrder.append(leftover.count) }
            kits[leftover.count, default: []].append(leftover.item)
        }
        kitOrder.sort(by: >)

        for size in kitOrder {
            let receivers = (0..<modelCount)
                .sorted { load[$0] == load[$1] ? $0 < $1 : load[$0] < load[$1] }
                .prefix(size)
            for index in receivers.sorted() {
                for name in kits[size] ?? [] {
                    add(name, to: &loadouts[index])
                }
                load[index] += 1
            }
        }
        return loadouts
    }

    private static func add(_ name: String, to loadout: inout [ParsedWargear]) {
        if let existing = loadout.firstIndex(where: { $0.name == name }) {
            loadout[existing].count += 1
        } else {
            loadout.append(ParsedWargear(count: 1, name: name))
        }
    }
}
