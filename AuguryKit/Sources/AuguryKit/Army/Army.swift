import Foundation

/// An imported list, matched to rules data, with every model tracked
/// individually so casualties remove exactly the right weapons.
public struct Army: Sendable, Codable, Equatable, Identifiable {
    public var id: UUID
    public var name: String
    public var faction: String?
    public var detachment: String?
    public var armyDisposition: String?
    public var totalPoints: Int?
    public var units: [ArmyUnit]
    /// Problems found while matching the list to rules data.
    public var warnings: [String]
    /// Rules data version the army was matched against.
    public var rulesVersion: String?

    public init(id: UUID = UUID(), name: String, faction: String? = nil, detachment: String? = nil,
                armyDisposition: String? = nil, totalPoints: Int? = nil, units: [ArmyUnit] = [],
                warnings: [String] = [], rulesVersion: String? = nil) {
        self.id = id
        self.name = name
        self.faction = faction
        self.detachment = detachment
        self.armyDisposition = armyDisposition
        self.totalPoints = totalPoints
        self.units = units
        self.warnings = warnings
        self.rulesVersion = rulesVersion
    }

    public mutating func setModel(_ modelID: UUID, inUnit unitID: UUID, alive: Bool) {
        guard let u = units.firstIndex(where: { $0.id == unitID }),
              let m = units[u].models.firstIndex(where: { $0.id == modelID }) else { return }
        units[u].models[m].isAlive = alive
    }

    /// Brings every model in the army back, for a new game.
    public mutating func restoreAll() {
        for u in units.indices {
            for m in units[u].models.indices {
                units[u].models[m].isAlive = true
            }
        }
    }
}

public struct ArmyUnit: Sendable, Codable, Equatable, Identifiable {
    public var id: UUID
    public var name: String
    public var datasheetID: String?
    public var role: String?
    public var points: Int?
    public var isWarlord: Bool
    public var enhancements: [String]
    public var models: [ArmyModel]
    public var damagedWounds: String?
    public var damagedDescription: String?

    public init(id: UUID = UUID(), name: String, datasheetID: String? = nil, role: String? = nil,
                points: Int? = nil, isWarlord: Bool = false, enhancements: [String] = [],
                models: [ArmyModel] = [], damagedWounds: String? = nil, damagedDescription: String? = nil) {
        self.id = id
        self.name = name
        self.datasheetID = datasheetID
        self.role = role
        self.points = points
        self.isWarlord = isWarlord
        self.enhancements = enhancements
        self.models = models
        self.damagedWounds = damagedWounds
        self.damagedDescription = damagedDescription
    }

    public var aliveModels: [ArmyModel] { models.filter(\.isAlive) }
    public var isDestroyed: Bool { !models.isEmpty && aliveModels.isEmpty }

    /// Different stat lines in the unit (e.g. sergeant and troopers), each once.
    public var distinctProfiles: [ModelProfile] {
        var seen: [ModelProfile] = []
        for profile in models.compactMap(\.profile) where !seen.contains(profile) {
            seen.append(profile)
        }
        return seen
    }

    /// True when the unit mixes differently named models, so rows should say who carries what.
    public var hasMixedModels: Bool {
        Set(models.map(\.name)).count > 1
    }

    /// The model the "remove one" button takes: one with the most common
    /// name and loadout still alive, so sergeants and special weapons stay.
    public var defaultCasualty: ArmyModel? {
        let alive = aliveModels
        guard !alive.isEmpty else { return nil }
        let groups = Dictionary(grouping: alive, by: \.loadoutSignature)
        let biggest = groups.max { a, b in
            a.value.count == b.value.count ? a.key > b.key : a.value.count < b.value.count
        }
        return biggest?.value.last
    }

    /// Attack rows for the models still alive. Weapons merge into one row
    /// only when their whole profile matches.
    public func attackRows(_ type: WeaponType) -> [AttackRow] {
        var rows: [String: AttackRow] = [:]
        var order: [String] = []
        for model in models where model.isAlive {
            for weapon in model.weapons {
                for profile in weapon.profiles where profile.type == type {
                    let key = profile.mergeKey
                    if rows[key] == nil {
                        order.append(key)
                        rows[key] = AttackRow(profile: profile, isAlternative: weapon.profiles.count > 1)
                    }
                    rows[key]?.weaponCount += weapon.count
                    rows[key]?.carriers[model.name, default: 0] += 1
                }
            }
        }
        return order.compactMap { rows[$0] }
    }

    /// Wargear on living models that isn't a weapon (shields, pets, relics).
    public var otherWargear: [String] {
        var seen: [String] = []
        for item in aliveModels.flatMap(\.otherWargear) where !seen.contains(item) {
            seen.append(item)
        }
        return seen
    }
}

public struct ArmyModel: Sendable, Codable, Equatable, Identifiable {
    public var id: UUID
    public var name: String
    public var profile: ModelProfile?
    public var weapons: [EquippedWeapon]
    public var otherWargear: [String]
    public var isAlive: Bool

    public init(id: UUID = UUID(), name: String, profile: ModelProfile? = nil,
                weapons: [EquippedWeapon] = [], otherWargear: [String] = [], isAlive: Bool = true) {
        self.id = id
        self.name = name
        self.profile = profile
        self.weapons = weapons
        self.otherWargear = otherWargear
        self.isAlive = isAlive
    }

    /// Name plus everything carried, for grouping identical models.
    public var loadoutSignature: String {
        let gear = weapons.map { "\($0.count)×\($0.name)" } + otherWargear
        return ([name] + gear.sorted()).joined(separator: "|")
    }
}

/// A weapon a model carries, with every profile it can fire with.
public struct EquippedWeapon: Sendable, Codable, Equatable {
    /// Name as written in the list.
    public var name: String
    public var count: Int
    public var profiles: [WeaponProfile]

    public init(name: String, count: Int, profiles: [WeaponProfile]) {
        self.name = name
        self.count = count
        self.profiles = profiles
    }
}

/// One line on the unit card: a weapon profile and how much of it the
/// living models have.
public struct AttackRow: Sendable, Equatable, Identifiable {
    public var profile: WeaponProfile
    /// One of several profiles of the same weapon (pick one when shooting).
    public var isAlternative: Bool
    /// How many of this weapon the unit has right now.
    public var weaponCount: Int
    /// Model name → how many of those models carry it.
    public var carriers: [String: Int]

    public init(profile: WeaponProfile, isAlternative: Bool, weaponCount: Int = 0, carriers: [String: Int] = [:]) {
        self.profile = profile
        self.isAlternative = isAlternative
        self.weaponCount = weaponCount
        self.carriers = carriers
    }

    public var id: String { profile.mergeKey }

    /// "Kombi-rokkit" for "Kombi-rokkit - Busta Rokkit".
    public var weaponName: String {
        guard let range = profile.name.range(of: " - ") else { return profile.name }
        return String(profile.name[..<range.lowerBound])
    }

    /// "Busta Rokkit" for "Kombi-rokkit - Busta Rokkit"; nil for single-profile weapons.
    public var profileName: String? {
        guard let range = profile.name.range(of: " - ") else { return nil }
        return String(profile.name[range.upperBound...])
    }

    /// "Felarch" or "5 Corsair Voidscarred", sorted by name.
    public var carrierLabel: String {
        carriers.sorted { $0.key < $1.key }
            .map { $0.value > 1 ? "\($0.value) \($0.key)" : $0.key }
            .joined(separator: ", ")
    }

    /// Attacks to roll, before keyword bonuses: "8", "2×D6", "D6+1".
    public var totalAttacks: String {
        AttackMath.multiply(profile.attacks, by: weaponCount)
    }
}

enum AttackMath {
    /// "2" × 4 → "8"; "D6" × 2 → "2×D6"; "D6+1" × 3 → "3×(D6+1)".
    static func multiply(_ attacks: String, by count: Int) -> String {
        let trimmed = attacks.trimmingCharacters(in: .whitespaces)
        if let value = Int(trimmed) {
            return String(value * count)
        }
        guard count > 1 else { return trimmed }
        let needsBrackets = trimmed.contains("+") || trimmed.contains("-")
        return needsBrackets ? "\(count)×(\(trimmed))" : "\(count)×\(trimmed)"
    }
}
