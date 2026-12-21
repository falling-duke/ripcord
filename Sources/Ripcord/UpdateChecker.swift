import Foundation
import Combine

/// GitHub supplies version information only. The browser destination is always ours.
private final class GitHubRelease: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }

    static func fetch() async throws -> Data {
        let url = URL(string: "https://api.github.com/repos/falling-duke/ripcord/releases/latest")!
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8)
        request.setValue("Ripcord", forHTTPHeaderField: "User-Agent")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForResource = 12
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.urlCache = nil
        let session = URLSession(configuration: config, delegate: GitHubRelease(), delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200, http.url == url else {
            throw URLError(.badServerResponse)
        }
        return data
    }
}

struct StableRelease: Decodable {
    let tag_name: String
    let draft: Bool
    let prerelease: Bool
    let published_at: Date

    // Only vMAJOR.MINOR.PATCH or MAJOR.MINOR.PATCH. Compare numbers, so 1.10.0 beats 1.9.0.
    private static func components(_ version: String) throws -> [Int] {
        let parts = version.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3 else { throw URLError(.cannotParseResponse) }
        return try parts.map { part in
            guard let n = Int(part), n >= 0, String(n) == part else {
                throw URLError(.cannotParseResponse)
            }
            return n
        }
    }

    static func newerVersion(in data: Data, than current: String) throws -> String? {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let release = try decoder.decode(StableRelease.self, from: data)
        guard !release.draft, !release.prerelease, release.published_at <= Date() else {
            throw URLError(.cannotParseResponse)
        }
        return try newerVersion(tag: release.tag_name, than: current)
    }

    static func newerVersion(tag: String, than current: String) throws -> String? {
        let version = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
        return try components(current).lexicographicallyPrecedes(components(version)) ? version : nil
    }
}

@MainActor
final class UpdateChecker: ObservableObject {
    static let releasePage = URL(string: "https://github.com/falling-duke/ripcord/releases/latest")!
    enum Status: Equatable {
        case idle, checking, current, available(String), failed
    }
    @Published private(set) var status: Status = .idle
    let currentVersion: String
    @Published var daily: Bool {
        didSet {
            defaults.set(daily, forKey: "checkForUpdatesDaily")
            if !daily { defaults.removeObject(forKey: "availableUpdateVersion") }
            if !daily, automatic, request != nil {
                request?.cancel()
                request = nil
                status = .idle
            }
            schedule()
        }
    }

    private let defaults: UserDefaults
    private let fetch: @MainActor () async throws -> Data
    private var timer: Timer?
    private var request: Task<Void, Never>?
    private var automatic = false

    init(defaults: UserDefaults = .standard,
         version: String = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—",
         fetch: @escaping @MainActor () async throws -> Data = GitHubRelease.fetch) {
        self.defaults = defaults
        self.fetch = fetch
        currentVersion = version
        daily = defaults.bool(forKey: "checkForUpdatesDaily")
        if daily, let prior = defaults.string(forKey: "availableUpdateVersion"),
           let newer = try? StableRelease.newerVersion(tag: prior, than: version) {
            status = .available(newer)
        }
        schedule()
    }

    private func schedule() {
        timer?.invalidate()
        guard daily, request == nil else { return }
        let last = defaults.object(forKey: "lastUpdateCheck") as? Date ?? .distantPast
        let remaining = 86_400 + last.timeIntervalSinceNow
        guard remaining > 0, remaining <= 86_400 else { check(automatically: true); return }
        timer = Timer.scheduledTimer(withTimeInterval: remaining, repeats: false) { [weak self] _ in
            Task { @MainActor in self?.check(automatically: true) }
        }
    }

    func check(automatically: Bool = false) {
        guard request == nil, !automatically || daily else { return }
        timer?.invalidate()
        automatic = automatically
        status = .checking
        defaults.set(Date(), forKey: "lastUpdateCheck")
        request = Task { [weak self, fetch, currentVersion] in
            let result: Status
            do {
                try Task.checkCancellation()
                let data = try await fetch()
                if let newer = try StableRelease.newerVersion(in: data, than: currentVersion) {
                    result = .available(newer)
                } else {
                    result = .current
                }
            } catch {
                result = .failed
            }
            guard !Task.isCancelled, let self else { return }
            if self.daily {
                switch result {
                case .available(let version): self.defaults.set(version, forKey: "availableUpdateVersion")
                case .current: self.defaults.removeObject(forKey: "availableUpdateVersion")
                default: break
                }
            }
            self.status = result
            self.request = nil
            self.schedule()
        }
    }
}
