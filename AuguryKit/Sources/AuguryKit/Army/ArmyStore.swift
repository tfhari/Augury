import Foundation

/// Which side an army is on.
public enum ArmySide: String, Sendable, Codable, CaseIterable, Identifiable {
    case mine
    case opponent

    public var id: String { rawValue }
}

/// Saves the two current armies (with casualties) on the device, so a game
/// survives the app being closed.
public struct ArmyStore: Sendable {
    public let directory: URL

    public init(directory: URL) {
        self.directory = directory
    }

    /// Application Support/Augury.
    public static func standard() throws -> ArmyStore {
        let base = try FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        )
        return ArmyStore(directory: base.appendingPathComponent("Augury", isDirectory: true))
    }

    private func fileURL(_ side: ArmySide) -> URL {
        directory.appendingPathComponent("army-\(side.rawValue).json")
    }

    public func load(_ side: ArmySide) -> Army? {
        guard let data = try? Data(contentsOf: fileURL(side)) else { return nil }
        return try? JSONDecoder().decode(Army.self, from: data)
    }

    public func save(_ army: Army?, as side: ArmySide) throws {
        let url = fileURL(side)
        guard let army else {
            try? FileManager.default.removeItem(at: url)
            return
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONEncoder().encode(army).write(to: url, options: .atomic)
    }
}
