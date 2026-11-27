import AppKit
import Foundation
import WebKit

enum AppConfig {
    /// The Scale Plus dashboard. Override with SCALE_BASE_URL for testing.
    static let baseURL: URL = {
        if let raw = ProcessInfo.processInfo.environment["SCALE_BASE_URL"], let url = URL(string: raw) {
            return url
        }
        return URL(string: "https://app.scaleplus.gg")!
    }()

    static var host: String { baseURL.host ?? "app.scaleplus.gg" }

    static func url(_ path: String) -> URL {
        URL(string: path, relativeTo: baseURL)!.absoluteURL
    }

    /// Google and some identity providers refuse embedded web views that
    /// do not look like a full browser.
    static let browserUserAgent =
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"
}

/// Signs in to the Scale Plus dashboard with its normal Keycloak web flow.
///
/// The app keeps its own persistent WebKit cookie store, like a browser
/// profile. The dashboard session cookie lives there, and the Keycloak SSO
/// cookie lets the app renew that session silently when it expires. The user
/// stays signed in until they choose Sign Out.
@MainActor
final class AuthController: NSObject, ObservableObject {
    enum Status: Equatable {
        case unknown
        case signedOut
        case signingIn
        case signedIn
    }

    @Published private(set) var status: Status = .unknown
    @Published private(set) var lastError: String?

    let dataStore = WKWebsiteDataStore.default()

    private var signInWindow: NSWindow?
    private var signInWebView: WKWebView?
    private var silentWebView: WKWebView?
    private var silentContinuation: CheckedContinuation<Bool, Never>?
    private var silentTask: Task<Void, Never>?
    private var renewal: Task<Bool, Never>?

    var onSignedIn: (() -> Void)?

    func bootstrap() async {
        let cookies = await sessionCookies()
        status = cookies.isEmpty ? .signedOut : .signedIn
    }

    // MARK: Cookies

    func sessionCookies() async -> [HTTPCookie] {
        let host = AppConfig.host
        let all = await dataStore.httpCookieStore.allCookies()
        return all.filter { cookie in
            let domain = cookie.domain.hasPrefix(".") ? String(cookie.domain.dropFirst()) : cookie.domain
            let notExpired = cookie.expiresDate.map { $0 > Date() } ?? true
            return notExpired && (host == domain || host.hasSuffix("." + domain))
        }
    }

    func cookieHeader() async -> String? {
        let cookies = await sessionCookies()
        guard !cookies.isEmpty else { return nil }
        return HTTPCookie.requestHeaderFields(with: cookies)["Cookie"]
    }

    /// Keeps any cookie the server sends back with an API response.
    func store(responseCookies response: HTTPURLResponse, for url: URL) async {
        let fields = response.allHeaderFields.reduce(into: [String: String]()) { result, pair in
            if let key = pair.key as? String, let value = pair.value as? String { result[key] = value }
        }
        for cookie in HTTPCookie.cookies(withResponseHeaderFields: fields, for: url) {
            await dataStore.httpCookieStore.setCookie(cookie)
        }
    }

    // MARK: Interactive sign-in

    func signIn() {
        if let window = signInWindow {
            AppActivation.bringForward(window)
            return
        }
        lastError = nil
        status = .signingIn

        let webView = makeWebView()
        signInWebView = webView

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 720),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Sign in to Scale.gg"
        window.contentView = webView
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        signInWindow = window

        AppActivation.bringForward(window)
        webView.load(URLRequest(url: AppConfig.url("/login?returnTo=%2F")))
    }

    private func finishInteractiveSignIn() {
        guard status == .signingIn else { return }
        status = .signedIn
        closeSignInWindow()
        onSignedIn?()
    }

    private func closeSignInWindow() {
        signInWebView?.navigationDelegate = nil
        signInWebView?.stopLoading()
        signInWebView = nil
        signInWindow?.delegate = nil
        signInWindow?.close()
        signInWindow = nil
        DispatchQueue.main.async { AppActivation.returnToMenuBar() }
    }

    // MARK: Silent renewal

    /// Asks the dashboard for a fresh session. When the Keycloak SSO session
    /// is still valid this completes with no user interaction.
    func renewSilently() async -> Bool {
        if let renewal { return await renewal.value }
        let task = Task<Bool, Never> { @MainActor in
            await self.runSilentRenewal()
        }
        renewal = task
        let result = await task.value
        renewal = nil
        if !result {
            status = .signedOut
        }
        return result
    }

    private func runSilentRenewal() async -> Bool {
        let webView = makeWebView()
        silentWebView = webView
        let result = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            silentContinuation = continuation
            webView.load(URLRequest(url: AppConfig.url("/login?returnTo=%2F")))
            silentTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 25_000_000_000)
                self.completeSilent(false)
            }
        }
        silentTask?.cancel()
        silentTask = nil
        webView.navigationDelegate = nil
        webView.stopLoading()
        silentWebView = nil
        return result
    }

    private func completeSilent(_ success: Bool) {
        guard let continuation = silentContinuation else { return }
        silentContinuation = nil
        continuation.resume(returning: success)
    }

    // MARK: Sign out

    func signOut() async {
        closeSignInWindow()
        // End the dashboard session on the server (best effort), then forget
        // every cookie this app holds, including the Keycloak SSO cookie.
        if let header = await cookieHeader() {
            var request = URLRequest(url: AppConfig.url("/logout"))
            request.httpShouldHandleCookies = false
            request.setValue(header, forHTTPHeaderField: "Cookie")
            request.timeoutInterval = 8
            _ = try? await URLSession.shared.data(for: request)
        }
        await dataStore.removeData(
            ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(),
            modifiedSince: .distantPast
        )
        status = .signedOut
    }

    // MARK: Helpers

    private func makeWebView() -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = dataStore
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.customUserAgent = AppConfig.browserUserAgent
        webView.navigationDelegate = self
        return webView
    }

    /// True once the browser is back on the dashboard, past the sign-in routes.
    nonisolated static func isSignedInLanding(_ url: URL?) -> Bool {
        guard let url, url.host == AppConfig.host else { return false }
        let path = url.path
        let authPaths = ["/login", "/auth", "/logout", "/forgot-password", "/reset-password", "/update-tokens"]
        return !authPaths.contains { path == $0 || path.hasPrefix($0 + "/") }
    }

    private func handleLanding(_ webView: WKWebView, url: URL?) -> Bool {
        guard Self.isSignedInLanding(url) else { return false }
        if webView === signInWebView {
            finishInteractiveSignIn()
            return true
        }
        if webView === silentWebView {
            completeSilent(true)
            return true
        }
        return false
    }
}

extension AuthController: WKNavigationDelegate {
    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void
    ) {
        // Stop as soon as the dashboard home is requested: the session cookie
        // is already stored, and the full dashboard does not need to load here.
        if navigationAction.targetFrame?.isMainFrame != false,
           Self.isSignedInLanding(navigationAction.request.url),
           webView === silentWebView || webView === signInWebView,
           webView.url != nil {
            decisionHandler(.cancel)
            _ = handleLanding(webView, url: navigationAction.request.url)
            return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, didReceiveServerRedirectForProvisionalNavigation navigation: WKNavigation!) {
        _ = handleLanding(webView, url: webView.url)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        if handleLanding(webView, url: webView.url) { return }
        // The silent view settled on a page that wants credentials.
        if webView === silentWebView, webView.url?.host != AppConfig.host {
            completeSilent(false)
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        navigationFailed(webView, error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        navigationFailed(webView, error)
    }

    private func navigationFailed(_ webView: WKWebView, _ error: Error) {
        let nsError = error as NSError
        // Cancelled on purpose (we stopped at the dashboard home).
        if nsError.code == NSURLErrorCancelled || nsError.domain == "WebKitErrorDomain" { return }
        if webView === silentWebView {
            completeSilent(false)
        } else if webView === signInWebView {
            lastError = error.localizedDescription
        }
    }
}

extension AuthController: NSWindowDelegate {
    func windowWillClose(_ notification: Notification) {
        guard (notification.object as? NSWindow) === signInWindow else { return }
        signInWebView?.navigationDelegate = nil
        signInWebView = nil
        signInWindow = nil
        DispatchQueue.main.async { AppActivation.returnToMenuBar() }
        if status == .signingIn {
            Task { @MainActor in
                let cookies = await self.sessionCookies()
                self.status = cookies.isEmpty ? .signedOut : .signedIn
            }
        }
    }
}

/// A menu-bar-only app is never the active app, so its windows cannot take
/// keyboard input: typing goes to the app behind. While the sign-in or
/// Preferences window is open, the app becomes a normal app (with a Dock
/// icon), and it goes back to the menu bar when the window closes.
@MainActor
enum AppActivation {
    static func bringForward(_ window: NSWindow? = nil) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        if let window {
            window.makeKeyAndOrderFront(nil)
            window.orderFrontRegardless()
        }
    }

    static func returnToMenuBar() {
        // Stay a normal app while any titled window is still on screen.
        let open = NSApp.windows.contains { $0.isVisible && $0.styleMask.contains(.titled) && $0.title != "Scale Sales Preview" }
        if !open { NSApp.setActivationPolicy(.accessory) }
    }
}
