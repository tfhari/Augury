import Foundation

// Augury's own rules types. Every data source is converted into these, and
// the rest of the app only ever sees these. Nothing here knows about
// Wahapedia or any other source.

public struct RulesDataset: Sendable, Codable, Equatable {
    /// Which provider produced this, e.g. "Wahapedia".
    public var sourceName: String
    /// The source's own version or update stamp, e.g. "2026-12-04 20:51:58".
    public var sourceVersion: String
    public var datasheets: [Datasheet]

    public init(sourceName: String, sourceVersion: String, datasheets: [Datasheet]) {
        self.sourceName = sourceName
        self.sourceVersion = sourceVersion
        self.datasheets = datasheets
    }
}

public struct Datasheet: Sendable, Codable, Equatable, Identifiable {
    public var id: String
    public var name: String
    public var factionID: String
    /// Battlefield role as the source words it, e.g. "Characters".
    public var role: String?
    public var isLegends: Bool
    public var models: [ModelProfile]
    public var weapons: [WeaponProfile]
    public var costs: [UnitCost]
    /// Wounds range where the unit's stats get worse, e.g. "1-5".
    public var damagedWounds: String?
    /// What changes in that range, as plain text.
    public var damagedDescription: String?

    public init(id: String, name: String, factionID: String, role: String? = nil, isLegends: Bool = false,
                models: [ModelProfile] = [], weapons: [WeaponProfile] = [], costs: [UnitCost] = [],
                damagedWounds: String? = nil, damagedDescription: String? = nil) {
        self.id = id
        self.name = name
        self.factionID = factionID
        self.role = role
        self.isLegends = isLegends
        self.models = models
        self.weapons = weapons
        self.costs = costs
        self.damagedWounds = damagedWounds
        self.damagedDescription = damagedDescription
    }
}

public struct ModelProfile: Sendable, Codable, Equatable {
    public var name: String
    public var move: String
    public var toughness: Int
    public var save: String
    public var invulnerableSave: String?
    public var wounds: Int
    public var leadership: String
    public var objectiveControl: Int

    public init(name: String, move: String, toughness: Int, save: String, invulnerableSave: String?,
                wounds: Int, leadership: String, objectiveControl: Int) {
        self.name = name
        self.move = move
        self.toughness = toughness
        self.save = save
        self.invulnerableSave = invulnerableSave
        self.wounds = wounds
        self.leadership = leadership
        self.objectiveControl = objectiveControl
    }
}

public enum WeaponType: String, Sendable, Codable, Equatable {
    case ranged
    case melee
}

public struct WeaponProfile: Sendable, Codable, Equatable {
    /// Full profile name, e.g. "Kombi-rokkit - Busta Rokkit" for one of several profiles.
    public var name: String
    public var type: WeaponType
    /// nil for melee.
    public var range: String?
    /// Kept as text because it can be dice: "D6+1".
    public var attacks: String
    /// BS or WS as a number (3 for "3+"); nil when the weapon doesn't roll to hit (Torrent).
    public var skill: Int?
    public var strength: String
    public var armourPenetration: Int
    public var damage: String
    public var keywords: [WeaponKeyword]
    /// Source text that isn't a keyword list (a rule written as a sentence), kept as-is.
    public var notes: String?

    public init(name: String, type: WeaponType, range: String?, attacks: String, skill: Int?,
                strength: String, armourPenetration: Int, damage: String, keywords: [WeaponKeyword],
                notes: String? = nil) {
        self.notes = notes
        self.name = name
        self.type = type
        self.range = range
        self.attacks = attacks
        self.skill = skill
        self.strength = strength
        self.armourPenetration = armourPenetration
        self.damage = damage
        self.keywords = keywords
    }

    /// Two profiles merge into one row on the game screen only when this matches.
    public var mergeKey: String {
        [NameNormalizer.key(name), type.rawValue, range ?? "", attacks, skill.map { String($0) } ?? "-",
         strength, String(armourPenetration), damage,
         keywords.map(\.raw).joined(separator: ",")].joined(separator: "|")
    }
}

/// A weapon keyword such as [LANCE] or [SUSTAINED HITS 1].
/// Explanations live in Augury's own glossary, keyed by `name`.
public struct WeaponKeyword: Sendable, Codable, Equatable {
    /// Glossary key, e.g. "SUSTAINED HITS".
    public var name: String
    /// The number or dice after the name, e.g. "1" or "D3".
    public var value: String?
    /// Who it applies to, when limited, e.g. "non-MONSTER/VEHICLE".
    public var condition: String?
    /// As written in the source.
    public var raw: String

    public init(name: String, value: String? = nil, condition: String? = nil, raw: String) {
        self.name = name
        self.value = value
        self.condition = condition
        self.raw = raw
    }
}

/// One points tier for a datasheet, e.g. "1st to 2nd unit: 1 model, 115 pts".
public struct UnitCost: Sendable, Codable, Equatable {
    /// Which copies of the unit this tier covers, as the source words it.
    public var tier: String?
    public var description: String
    public var points: Int

    public init(tier: String?, description: String, points: Int) {
        self.tier = tier
        self.description = description
        self.points = points
    }
}
