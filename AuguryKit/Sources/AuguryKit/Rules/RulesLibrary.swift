import Foundation

/// Stores the last downloaded dataset on the device as JSON, so the app
/// works with no connection.
public struct RulesCache: Sendable {
    public let directory: URL

    public init(directory: URL) {
        self.directory = directory
    }

    /// Application Support/Augury.
    public static func standard() throws -> RulesCache {
        let base = try FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        )
        return RulesCache(directory: base.appendingPathComponent("Augury", isDirectory: true))
    }

    func fileURL(for sourceName: String) -> URL {
        directory.appendingPathComponent("rules-\(NameNormalizer.key(sourceName).replacingOccurrences(of: " ", with: "-")).json")
    }

    public func load(sourceName: String) throws -> RulesDataset? {
        let url = fileURL(for: sourceName)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return try JSONDecoder().decode(RulesDataset.self, from: Data(contentsOf: url))
    }

    public func save(_ dataset: RulesDataset) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(dataset)
        try data.write(to: fileURL(for: dataset.sourceName), options: .atomic)
    }
}

/// The app's one place to get rules data. It knows nothing about Wahapedia:
/// give it any `RulesDataProvider`.
public actor RulesLibrary {

    public enum RefreshResult: Equatable, Sendable {
        /// The cached data already matches the source.
        case upToDate(version: String)
        /// New data was downloaded and cached.
        case updated(from: String?, to: String)
        /// The refresh failed. `usingCache` says whether older data is still available.
        case failed(message: String, usingCache: Bool)
    }

    public let provider: any RulesDataProvider
    private let cache: RulesCache
    public private(set) var dataset: RulesDataset?

    public init(provider: any RulesDataProvider, cache: RulesCache) {
        self.provider = provider
        self.cache = cache
    }

    /// Loads whatever is on the device. Call at launch, before `refresh()`.
    @discardableResult
    public func loadCached() -> RulesDataset? {
        if dataset == nil {
            dataset = try? cache.load(sourceName: provider.sourceName)
        }
        return dataset
    }

    /// Checks the source's version and downloads only if it changed.
    public func refresh() async -> RefreshResult {
        loadCached()
        let previous = dataset?.sourceVersion
        do {
            let latest = try await provider.latestVersion()
            if latest == previous {
                return .upToDate(version: latest)
            }
            let fresh = try await provider.fetchDataset()
            try cache.save(fresh)
            dataset = fresh
            return .updated(from: previous, to: fresh.sourceVersion)
        } catch {
            return .failed(message: String(describing: error), usingCache: dataset != nil)
        }
    }

    /// Datasheet by name, using the same matching rules as list import.
    public func datasheet(named name: String, factionID: String? = nil) -> Datasheet? {
        let key = NameNormalizer.key(name)
        return dataset?.datasheets.first { sheet in
            NameNormalizer.key(sheet.name) == key && (factionID == nil || sheet.factionID == factionID)
        }
    }
}
