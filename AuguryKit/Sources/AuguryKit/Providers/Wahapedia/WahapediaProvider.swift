import Foundation

/// Rules data from Wahapedia's 11th edition export.
/// Personal use; credit "powered by Wahapedia" in the app.
public struct WahapediaProvider: RulesDataProvider {
    public static let defaultBaseURL = URL(string: "https://wahapedia.ru/wh40k11ed/")!

    public var sourceName: String { "Wahapedia" }

    private let baseURL: URL
    private let session: URLSession

    public init(baseURL: URL = WahapediaProvider.defaultBaseURL, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.session = session
    }

    public enum ProviderError: Error, Equatable {
        case badResponse(file: String, status: Int)
        case notUTF8(file: String)
        case missingVersion
    }

    public func latestVersion() async throws -> String {
        let csv = PipeCSV(try await download("Last_update.csv"))
        guard let version = csv.rows.first?.text("last_update") else {
            throw ProviderError.missingVersion
        }
        return version
    }

    public func fetchDataset() async throws -> RulesDataset {
        async let version = latestVersion()
        async let datasheets = download("Datasheets.csv")
        async let models = download("Datasheets_models.csv")
        async let wargear = download("Datasheets_wargear.csv")
        async let costs = download("Datasheets_models_cost.csv")

        let files = WahapediaDatasetBuilder.Files(
            datasheets: try await datasheets,
            models: try await models,
            wargear: try await wargear,
            costs: try await costs
        )
        return RulesDataset(
            sourceName: sourceName,
            sourceVersion: try await version,
            datasheets: WahapediaDatasetBuilder.build(files)
        )
    }

    private func download(_ file: String) async throws -> String {
        var request = URLRequest(url: baseURL.appendingPathComponent(file))
        request.setValue("Augury/0.1 (personal use)", forHTTPHeaderField: "User-Agent")
        request.cachePolicy = .reloadIgnoringLocalCacheData

        let (data, response) = try await session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            throw ProviderError.badResponse(file: file, status: status)
        }
        guard let text = String(data: data, encoding: .utf8) else {
            throw ProviderError.notUTF8(file: file)
        }
        return text
    }
}
