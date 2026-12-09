import Foundation

/// A source of rules data. Wahapedia is the first one; replacing it means
/// writing another type that conforms to this, and nothing else changes.
public protocol RulesDataProvider: Sendable {
    /// Shown in Settings and credits, e.g. "Wahapedia".
    var sourceName: String { get }

    /// The source's current version or update stamp, fetched cheaply, so the
    /// app can skip a full download when nothing changed.
    func latestVersion() async throws -> String

    /// Downloads everything and converts it into Augury's types.
    func fetchDataset() async throws -> RulesDataset
}
