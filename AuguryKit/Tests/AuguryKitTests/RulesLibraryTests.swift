import XCTest
@testable import AuguryKit

/// A provider that never touches the network.
private final class MockProvider: RulesDataProvider, @unchecked Sendable {
    let sourceName = "Mock Source"
    var version = "v1"
    var fetchCount = 0
    var shouldFail = false

    struct Offline: Error {}

    func latestVersion() async throws -> String {
        if shouldFail { throw Offline() }
        return version
    }

    func fetchDataset() async throws -> RulesDataset {
        if shouldFail { throw Offline() }
        fetchCount += 1
        return RulesDataset(sourceName: sourceName, sourceVersion: version,
                            datasheets: WahapediaTests.buildSample())
    }
}

final class RulesLibraryTests: XCTestCase {

    private var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("AuguryTests-\(UUID().uuidString)", isDirectory: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    func testDownloadsOnlyWhenVersionChanges() async throws {
        let provider = MockProvider()
        let library = RulesLibrary(provider: provider, cache: RulesCache(directory: directory))

        let first = await library.refresh()
        XCTAssertEqual(first, .updated(from: nil, to: "v1"))
        XCTAssertEqual(provider.fetchCount, 1)

        let second = await library.refresh()
        XCTAssertEqual(second, .upToDate(version: "v1"))
        XCTAssertEqual(provider.fetchCount, 1, "Same version must not download again")

        provider.version = "v2"
        let third = await library.refresh()
        XCTAssertEqual(third, .updated(from: "v1", to: "v2"))
        XCTAssertEqual(provider.fetchCount, 2)
    }

    func testCacheSurvivesRestart() async throws {
        let provider = MockProvider()
        let cache = RulesCache(directory: directory)
        _ = await RulesLibrary(provider: provider, cache: cache).refresh()

        // A new library, as after relaunching the app, offline.
        provider.shouldFail = true
        let relaunched = RulesLibrary(provider: provider, cache: cache)
        let cached = await relaunched.loadCached()
        XCTAssertEqual(cached?.sourceVersion, "v1")
        XCTAssertEqual(cached?.datasheets.count, 2)

        let result = await relaunched.refresh()
        guard case .failed(_, let usingCache) = result else {
            return XCTFail("Expected a failed refresh, got \(result)")
        }
        XCTAssertTrue(usingCache)
        let stillThere = await relaunched.dataset
        XCTAssertNotNil(stillThere)
    }

    func testFailureWithNoCache() async {
        let provider = MockProvider()
        provider.shouldFail = true
        let library = RulesLibrary(provider: provider, cache: RulesCache(directory: directory))

        let result = await library.refresh()
        guard case .failed(_, let usingCache) = result else {
            return XCTFail("Expected a failed refresh, got \(result)")
        }
        XCTAssertFalse(usingCache)
    }

    func testDatasheetLookupUsesNameMatching() async {
        let library = RulesLibrary(provider: MockProvider(), cache: RulesCache(directory: directory))
        _ = await library.refresh()

        let found = await library.datasheet(named: "warboss in mega-armour")
        XCTAssertEqual(found?.id, "000000002")
        let wrongFaction = await library.datasheet(named: "Warboss", factionID: "AE")
        XCTAssertNil(wrongFaction)
    }
}
