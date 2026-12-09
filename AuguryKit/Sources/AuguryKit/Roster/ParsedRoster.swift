import Foundation

/// The list formats Augury can read.
public enum RosterFormat: String, Sendable, Codable, Equatable {
    /// Text export from the official Warhammer 40,000 app.
    case gwApp
    /// Text export from New Recruit.
    case newRecruitText
}

/// A list exactly as written in an export, before any name is matched
/// against rules data. Points come from the export and are never recalculated.
public struct ParsedRoster: Sendable, Codable, Equatable {
    public var format: RosterFormat
    public var name: String
    public var totalPoints: Int?
    public var faction: String?
    /// The detachment line as written, e.g. "Armoured Warhost and Eldritch Raiders".
    public var detachment: String?
    public var detachmentPoints: Int?
    /// How the army scores, e.g. "Purge the Foe".
    public var armyDisposition: String?
    /// e.g. "Strike Force".
    public var battleSize: String?
    public var pointsLimit: Int?
    /// Header lines we didn't recognise, kept so nothing is silently lost.
    public var unrecognizedHeaderLines: [String]
    public var units: [ParsedUnit]
    /// Version of the app that made the export, e.g. "v2.8.1 (1)" or "v39.10".
    public var exporterVersion: String?
    /// Rules data version the list was built on, e.g. "v995".
    public var dataVersion: String?

    public init(
        format: RosterFormat,
        name: String = "",
        totalPoints: Int? = nil,
        faction: String? = nil,
        detachment: String? = nil,
        detachmentPoints: Int? = nil,
        armyDisposition: String? = nil,
        battleSize: String? = nil,
        pointsLimit: Int? = nil,
        unrecognizedHeaderLines: [String] = [],
        units: [ParsedUnit] = [],
        exporterVersion: String? = nil,
        dataVersion: String? = nil
    ) {
        self.format = format
        self.name = name
        self.totalPoints = totalPoints
        self.faction = faction
        self.detachment = detachment
        self.detachmentPoints = detachmentPoints
        self.armyDisposition = armyDisposition
        self.battleSize = battleSize
        self.pointsLimit = pointsLimit
        self.unrecognizedHeaderLines = unrecognizedHeaderLines
        self.units = units
        self.exporterVersion = exporterVersion
        self.dataVersion = dataVersion
    }
}

public struct ParsedUnit: Sendable, Codable, Equatable {
    public var name: String
    public var points: Int?
    /// The section heading the unit was listed under, e.g. "CHARACTERS".
    public var role: String?
    public var isWarlord: Bool
    public var enhancements: [String]
    /// Named groups of models with their own wargear (multi-model units).
    public var modelGroups: [ParsedModelGroup]
    /// Wargear listed straight under the unit (single-model units).
    public var wargear: [ParsedWargear]

    public init(
        name: String,
        points: Int? = nil,
        role: String? = nil,
        isWarlord: Bool = false,
        enhancements: [String] = [],
        modelGroups: [ParsedModelGroup] = [],
        wargear: [ParsedWargear] = []
    ) {
        self.name = name
        self.points = points
        self.role = role
        self.isWarlord = isWarlord
        self.enhancements = enhancements
        self.modelGroups = modelGroups
        self.wargear = wargear
    }

    /// Total models in the unit. A unit with no model groups is one model.
    public var modelCount: Int {
        modelGroups.isEmpty ? 1 : modelGroups.reduce(0) { $0 + $1.count }
    }
}

/// A group of models in the export, e.g. "7x Corsair Voidscarred".
/// Its wargear is a total for the whole group; which model carries what is
/// worked out later (loadout inference).
public struct ParsedModelGroup: Sendable, Codable, Equatable {
    public var count: Int
    public var name: String
    public var wargear: [ParsedWargear]

    public init(count: Int, name: String, wargear: [ParsedWargear] = []) {
        self.count = count
        self.name = name
        self.wargear = wargear
    }
}

public struct ParsedWargear: Sendable, Codable, Equatable {
    public var count: Int
    public var name: String

    public init(count: Int, name: String) {
        self.count = count
        self.name = name
    }
}
