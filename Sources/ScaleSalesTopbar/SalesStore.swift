import Foundation
import SwiftUI

enum LoadState<Value> {
    case idle
    case loading
    case ready(Value)
    case failed(String)

    var value: Value? {
        if case .ready(let value) = self { return value }
        return nil
    }

    var isPending: Bool {
        switch self {
        case .idle, .loading: return true
        default: return false
        }
    }
}

enum APIError: Error {
    case signedOut
    case message(String)
}

/// Loads the same sales reports the dashboard's Sales Overview shows.
@MainActor
final class SalesStore: ObservableObject {
    @Published private(set) var feeds: [SalesSource: LoadState<[StatWidget]>] = [
        .scalegg: .idle,
        .groove: .idle,
    ]
    @Published private(set) var projections: LoadState<RevenueProjections> = .idle
    @Published private(set) var lastUpdated: Date?

    let auth: AuthController
    private var timer: Timer?

    init(auth: AuthController) {
        self.auth = auth
    }

    // MARK: Public

    /// Loads the feeds a source needs, if they are not loaded yet.
    func ensureLoaded(_ source: SalesSource) {
        for feed in source.feeds {
            if case .idle = feeds[feed] { Task { await load(feed) } }
        }
    }

    func refresh(_ source: SalesSource, includeForecast: Bool) async {
        await withTaskGroup(of: Void.self) { group in
            for feed in source.feeds {
                group.addTask { await self.load(feed) }
            }
            if includeForecast {
                group.addTask { await self.loadProjections() }
            }
        }
    }

    func loadForecastIfNeeded() {
        if case .idle = projections { Task { await loadProjections() } }
    }

    func setFeed(_ feed: SalesSource, _ state: LoadState<[StatWidget]>) {
        feeds[feed] = state
    }

    func setProjections(_ state: LoadState<RevenueProjections>) {
        projections = state
    }

    func reset() {
        feeds = [.scalegg: .idle, .groove: .idle]
        projections = .idle
        lastUpdated = nil
    }

    func startAutoRefresh(minutes: Int, source: @escaping @MainActor () -> SalesSource) {
        timer?.invalidate()
        guard minutes > 0 else { return }
        timer = Timer.scheduledTimer(withTimeInterval: TimeInterval(minutes * 60), repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.auth.status == .signedIn else { return }
                await self.refresh(source(), includeForecast: false)
            }
        }
    }

    /// The widgets to show for a source. Combined is built from both feeds.
    func widgets(for source: SalesSource) -> LoadState<[StatWidget]> {
        switch source {
        case .scalegg, .groove:
            return feeds[source] ?? .idle
        case .combined:
            let scale = feeds[.scalegg] ?? .idle
            let groove = feeds[.groove] ?? .idle
            if scale.isPending || groove.isPending { return .loading }
            if case .failed(let a) = scale, case .failed(let b) = groove { return .failed(a.isEmpty ? b : a) }
            return .ready(CombinedStats.build(scaleGg: scale.value, groove: groove.value))
        }
    }

    func missingFeeds(for source: SalesSource) -> [SalesSource] {
        guard source == .combined else { return [] }
        return source.feeds.filter { if case .failed = feeds[$0] { return true } else { return false } }
    }

    func todayRevenue(for source: SalesSource) -> String? {
        widgets(for: source).value.flatMap(CombinedStats.todayRevenue(in:))
    }

    // MARK: Loading

    func load(_ feed: SalesSource) async {
        let label = feed.shortLabel
        if feeds[feed]?.value == nil { feeds[feed] = .loading }
        var path = "/api/stats/\(feed.rawValue)"
        if feed == .scalegg {
            let zone = TimeZone.current.identifier
            path += "?timeZone=\(zone.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "UTC")"
        }
        do {
            let payload: WidgetsPayload = try await get(path)
            if let widgets = payload.widgets {
                feeds[feed] = .ready(widgets)
                lastUpdated = Date()
            } else {
                feeds[feed] = .failed(payload.error ?? "\(label) sales reporting is temporarily unavailable.")
            }
        } catch APIError.signedOut {
            feeds[feed] = .idle
        } catch APIError.message(let message) {
            feeds[feed] = .failed(message.isEmpty ? "\(label) sales reporting is temporarily unavailable." : message)
        } catch {
            feeds[feed] = .failed("\(label) sales reporting is temporarily unavailable.")
        }
    }

    func loadProjections() async {
        let fallback = "The Groove.cm forecast is temporarily unavailable."
        if projections.value == nil { projections = .loading }
        do {
            let payload: ProjectionsPayload = try await get("/api/stats/groove/projections")
            if let value = payload.projections {
                projections = .ready(value)
            } else {
                projections = .failed(payload.error ?? fallback)
            }
        } catch APIError.signedOut {
            projections = .idle
        } catch APIError.message(let message) {
            projections = .failed(message.isEmpty ? fallback : message)
        } catch {
            projections = .failed(fallback)
        }
    }

    // MARK: HTTP

    private var lastRequest: Task<Void, Never>?

    /// One request at a time, so two reports never renew the sign-in at once.
    private func get<T: Decodable>(_ path: String) async throws -> T {
        let previous = lastRequest
        let task = Task { () -> Result<T, Error> in
            await previous?.value
            do { return .success(try await self.fetch(path)) } catch { return .failure(error) }
        }
        lastRequest = Task { _ = await task.value }
        return try await task.value.get()
    }

    private func fetch<T: Decodable>(_ path: String) async throws -> T {
        guard let token = auth.token() else { throw APIError.signedOut }
        let url = AppConfig.url(path)
        var request = URLRequest(url: url)
        request.httpShouldHandleCookies = false
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 45
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw APIError.message("Could not reach Scale.gg. Check your connection.")
        }
        guard let http = response as? HTTPURLResponse else { throw APIError.message("") }

        // Only the dashboard's own JSON answer ends the sign-in. A captive
        // portal, firewall page or outage is a temporary problem.
        let isJSON = (http.value(forHTTPHeaderField: "Content-Type") ?? "").contains("json")
        if http.statusCode == 401, isJSON {
            auth.forget(token)
            throw APIError.signedOut
        }
        guard isJSON else { throw APIError.message("") }
        do {
            let decoded = try JSONDecoder().decode(T.self, from: data)
            if !(200..<300).contains(http.statusCode) {
                if let error = (decoded as? WidgetsPayload)?.error ?? (decoded as? ProjectionsPayload)?.error {
                    throw APIError.message(error)
                }
                throw APIError.message("")
            }
            return decoded
        } catch let error as APIError {
            throw error
        } catch {
            throw APIError.message("")
        }
    }
}
