import XCTest
import Combine
@testable import Ripcord

private func sampleRelease(_ tag: String, draft: Bool = false, prerelease: Bool = false) -> Data {
    Data("""
        {"tag_name":"\(tag)","draft":\(draft),"prerelease":\(prerelease),
         "published_at":"2026-01-01T00:00:00Z","html_url":"https://invalid.example/"}
        """.utf8)
}

final class UpdateCheckerTests: XCTestCase {
    func testNumericOrdering() throws {
        XCTAssertEqual(try StableRelease.newerVersion(in: sampleRelease("v1.10.0"), than: "1.9.9"), "1.10.0")
        XCTAssertEqual(try StableRelease.newerVersion(in: sampleRelease("0.1.2"), than: "0.1.1"), "0.1.2")
        XCTAssertNil(try StableRelease.newerVersion(in: sampleRelease("v0.1.1"), than: "0.1.1"))
        XCTAssertNil(try StableRelease.newerVersion(in: sampleRelease("v0.99.999"), than: "1.0.0"))
    }

    func testOnlyPublishedStableVersionsQualify() {
        for data in [sampleRelease("v2.0.0", draft: true), sampleRelease("2.0.0", prerelease: true),
                     Data("null".utf8), Data(#"{"tag_name":"v2.0.0","draft":false,"prerelease":false}"#.utf8),
                     Data(#"{"tag_name":"2.0.0","draft":false,"prerelease":false,"published_at":null}"#.utf8)] {
            XCTAssertThrowsError(try StableRelease.newerVersion(in: data, than: "1.0.0"))
        }
    }

    func testStrictVersionParsing() {
        for tag in ["", "v", "2.", "v2", "2.0", "2..0", "2.0.0.0", "2.00.0", "vv2.0.0",
                    "v2.0.0-beta.1", "+2.0.0", "v2.0.0/other", "2.-1.0", "99999999999999999999.0.0"] {
            XCTAssertThrowsError(try StableRelease.newerVersion(in: sampleRelease(tag), than: "1.0.0"), tag)
        }
        XCTAssertThrowsError(try StableRelease.newerVersion(in: sampleRelease("v2.0.0"), than: "unknown"))
    }

    @MainActor
    private func waitFor(_ expected: UpdateChecker.Status, on checker: UpdateChecker) async {
        let finished = expectation(description: "Update check")
        let observation = checker.$status.first(where: { $0 == expected }).sink { _ in finished.fulfill() }
        await fulfillment(of: [finished], timeout: 1)
        observation.cancel()
        XCTAssertEqual(checker.status, expected)
    }

    @MainActor
    func testManualChecksAndNoDefaultNetwork() async {
        let name = "RipcordTests.\(UUID())"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        var requests = 0
        let checker = UpdateChecker(defaults: defaults, version: "0.1.1") {
            requests += 1
            return sampleRelease("v0.1.2")
        }
        XCTAssertFalse(checker.daily)
        checker.check(automatically: true)
        XCTAssertEqual(checker.status, .idle)
        XCTAssertEqual(requests, 0)
        checker.check()
        checker.check()
        await waitFor(.available("0.1.2"), on: checker)
        XCTAssertEqual(requests, 1)
        XCTAssertEqual(UpdateChecker.releasePage.absoluteString, "https://github.com/falling-duke/ripcord/releases/latest")
    }

    @MainActor
    func testOfflineIsNotPresentedAsUpToDate() async {
        let name = "RipcordTests.\(UUID())"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let checker = UpdateChecker(defaults: defaults, version: "0.1.1") {
            throw URLError(.notConnectedToInternet)
        }
        checker.check()
        await waitFor(.failed, on: checker)
    }

    @MainActor
    func testUpdateBadgeSurvivesRelaunchUntilInstalled() async {
        let name = "RipcordTests.\(UUID())"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let fetch = { () async throws -> Data in sampleRelease("v0.1.2") }
        let checker = UpdateChecker(defaults: defaults, version: "0.1.1", fetch: fetch)
        checker.daily = true
        await waitFor(.available("0.1.2"), on: checker)
        let restarted = UpdateChecker(defaults: defaults, version: "0.1.1", fetch: fetch)
        XCTAssertEqual(restarted.status, .available("0.1.2"))
        let installed = UpdateChecker(defaults: defaults, version: "0.1.2", fetch: fetch)
        XCTAssertEqual(installed.status, .idle)
        installed.daily = false
        XCTAssertNil(defaults.object(forKey: "availableUpdateVersion"))
    }

    @MainActor
    func testDailyOptInAcrossLaunches() async {
        let name = "RipcordTests.\(UUID())"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        var requests = 0
        let fetch = { () async throws -> Data in
            requests += 1
            return sampleRelease("v0.1.1")
        }
        let first = UpdateChecker(defaults: defaults, version: "0.1.1", fetch: fetch)
        first.daily = true
        await waitFor(.current, on: first)
        let restarted = UpdateChecker(defaults: defaults, version: "0.1.1", fetch: fetch)
        XCTAssertTrue(restarted.daily)
        XCTAssertEqual(restarted.status, .idle)
        XCTAssertEqual(requests, 1)
        defaults.set(Date().addingTimeInterval(-86_401), forKey: "lastUpdateCheck")
        let tomorrow = UpdateChecker(defaults: defaults, version: "0.1.1", fetch: fetch)
        await waitFor(.current, on: tomorrow)
        XCTAssertEqual(requests, 2)
        tomorrow.daily = false
        let disabled = UpdateChecker(defaults: defaults, version: "0.1.1", fetch: fetch)
        XCTAssertFalse(disabled.daily)
        XCTAssertEqual(disabled.status, .idle)
    }
}
