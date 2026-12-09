import Foundation

/// One list format. Add a new format by adding a type that conforms to this
/// and listing it in `RosterImport.importers`.
public protocol RosterImporter: Sendable {
    var format: RosterFormat { get }
    /// Cheap check for whether `text` looks like this format.
    func canImport(_ text: String) -> Bool
    func parse(_ text: String) throws -> ParsedRoster
}

public enum RosterImportError: Error, Equatable {
    case unrecognizedFormat
    case noUnitsFound
}

/// Entry point for importing a pasted or shared list.
public enum RosterImport {
    public static let importers: [any RosterImporter] = [
        GWAppTextImporter(),
        NewRecruitTextImporter(),
    ]

    public static func detectFormat(_ text: String) -> RosterFormat? {
        importers.first { $0.canImport(text) }?.format
    }

    public static func parse(_ text: String) throws -> ParsedRoster {
        guard let importer = importers.first(where: { $0.canImport(text) }) else {
            throw RosterImportError.unrecognizedFormat
        }
        return try importer.parse(text)
    }
}

/// Official Warhammer 40,000 app text export.
public struct GWAppTextImporter: RosterImporter {
    public init() {}
    public var format: RosterFormat { .gwApp }

    public func canImport(_ text: String) -> Bool {
        if text.contains("Exported with App Version") { return true }
        // Footer missing (partial paste): the official app is the one that uses ◦.
        return text.contains("\u{25E6}") && !text.contains("New Recruit")
    }

    public func parse(_ text: String) throws -> ParsedRoster {
        try RosterTextParser.parse(text, format: format)
    }
}

/// New Recruit text export.
public struct NewRecruitTextImporter: RosterImporter {
    public init() {}
    public var format: RosterFormat { .newRecruitText }

    public func canImport(_ text: String) -> Bool {
        text.contains("Exported with New Recruit")
    }

    public func parse(_ text: String) throws -> ParsedRoster {
        try RosterTextParser.parse(text, format: format)
    }
}
