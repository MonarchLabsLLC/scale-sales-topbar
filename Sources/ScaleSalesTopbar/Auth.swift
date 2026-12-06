import AppKit
import CryptoKit
import Foundation
import Security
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

/// The 30-day pass the dashboard issues to this computer.
struct AppPass: Codable, Equatable {
    let token: String
    let expiresAt: Date

    func isValid(at now: Date = Date()) -> Bool { expiresAt > now }

    /// Reads the dashboard's reply to a code exchange.
    static func decode(_ data: Data) -> AppPass? {
        struct Reply: Decodable { let token: String; let expiresAt: String }
        let format = ISO8601DateFormatter()
        format.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let reply = try? JSONDecoder().decode(Reply.self, from: data),
              let expiry = format.date(from: reply.expiresAt) else { return nil }
        return AppPass(token: reply.token, expiresAt: expiry)
    }
}

/// Keeps the pass in a file only this Mac user can read.
///
/// The Keychain ties an item to the app's code signature. These builds are not
/// signed with a developer certificate, so every update would look like a
/// different app and macOS would ask for a password.
struct PassStore {
    let file: URL

    static let standard = PassStore(
        file: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("gg.scale.salestopbar/pass.json")
    )

    func load() -> AppPass? {
        guard let data = try? Data(contentsOf: file),
              let pass = try? JSONDecoder().decode(AppPass.self, from: data), pass.isValid() else { return nil }
        return pass
    }

    func save(_ pass: AppPass) throws {
        let manager = FileManager.default
        let folder = file.deletingLastPathComponent()
        try manager.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        // Create the file private first, so the pass is never readable by others.
        let temporary = folder.appendingPathComponent("pass-\(UUID().uuidString).tmp")
        guard manager.createFile(
            atPath: temporary.path, contents: try JSONEncoder().encode(pass), attributes: [.posixPermissions: 0o600]
        ) else { throw CocoaError(.fileWriteUnknown) }
        do {
            _ = try manager.replaceItemAt(file, withItemAt: temporary)
        } catch {
            try? manager.removeItem(at: temporary)
            throw error
        }
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var target = file
        try? target.setResourceValues(values)
    }

    func clear() { try? FileManager.default.removeItem(at: file) }
}

enum PKCE {
    static func verifier() -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        precondition(SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) == errSecSuccess)
        return base64URL(Data(bytes))
    }

    static func challenge(for verifier: String) -> String {
        base64URL(Data(SHA256.hash(data: Data(verifier.utf8))))
    }

    private static func base64URL(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}

/// Signs in once on the normal Scale.gg page and keeps a 30-day pass.
///
/// Only Sign Out, the end of the 30 days, or the dashboard refusing the pass
/// can sign the app out. A network problem never does.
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
    @Published private(set) var profileLanguage = InterfaceLanguage.english

    let dataStore = WKWebsiteDataStore.default()

    private let store = PassStore.standard
    private var pass: AppPass?
    private var verifier: String?
    private var signInWindow: NSWindow?
    private var signInWebView: WKWebView?

    var onSignedIn: (() -> Void)?

    func bootstrap() async {
        pass = store.load()
        status = pass == nil ? .signedOut : .signedIn
        if let token = token() { Task { await refreshProfileLanguage(token: token) } }
    }

    private var lastLanguageToken: String?
    private var lastLanguageCheck = Date.distantPast

    func refreshLanguageOnOpen() {
        if let token = token() { Task { await refreshProfileLanguage(token: token) } }
    }

    private func refreshProfileLanguage(token: String) async {
        guard lastLanguageToken != token || Date().timeIntervalSince(lastLanguageCheck) >= 60 else { return }
        lastLanguageToken = token
        lastLanguageCheck = Date()
        var request = URLRequest(url: AppConfig.url("/api/desktop/v1/me"))
        request.timeoutInterval = 5
        request.httpShouldHandleCookies = false
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        guard let (data, response) = try? await URLSession.shared.data(for: request, delegate: ProfileRequestDelegate()),
              (response as? HTTPURLResponse)?.statusCode == 200, pass?.token == token else { return }
        struct Reply: Decodable { let uiLocale: String? }
        let reply = try? JSONDecoder().decode(Reply.self, from: data)
        profileLanguage = InterfaceLanguage.fromProfile(reply?.uiLocale) ?? .english
    }

    // MARK: Pass

    /// The current pass, or nil (and signed out) when its 30 days are over.
    func token() -> String? {
        guard let pass else { return nil }
        if pass.isValid() { return pass.token }
        forget(pass.token)
        return nil
    }

    /// The dashboard refused this pass. A newer pass is left alone.
    func forget(_ token: String) {
        guard pass?.token == token else { return }
        profileLanguage = .english
        lastLanguageToken = nil
        pass = nil
        store.clear()
        if status != .signingIn { status = .signedOut }
    }

    // MARK: Interactive sign-in

    func signIn() {
        if let window = signInWindow {
            AppActivation.bringForward(window)
            return
        }
        lastError = nil
        status = .signingIn
        let verifier = PKCE.verifier()
        self.verifier = verifier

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
        webView.load(URLRequest(url: AppConfig.url("/auth/desktop?challenge=\(PKCE.challenge(for: verifier))")))
    }

    private func finishInteractiveSignIn(_ url: URL) {
        guard status == .signingIn, let verifier else { return }
        self.verifier = nil
        let code = Self.completionCode(url)
        closeSignInWindow()
        Task {
            let newPass = await exchange(code: code, verifier: verifier)
            // Signed out, or a new sign-in started, while the code was redeemed.
            guard status == .signingIn, signInWindow == nil else {
                if let newPass { await end(newPass.token) }
                return
            }
            guard let newPass else {
                lastError = "Sign-in did not finish. Please try again."
                status = pass == nil ? .signedOut : .signedIn
                return
            }
            do {
                try store.save(newPass)
            } catch {
                lastError = "Scale Sales could not save your sign-in on this Mac."
                status = .signedOut
                await end(newPass.token)
                return
            }
            pass = newPass
            profileLanguage = .english
            lastLanguageToken = nil
            status = .signedIn
            onSignedIn?()
            await refreshProfileLanguage(token: newPass.token)
            // The pass replaces the web sign-in, so keep no website cookies.
            await clearWebData()
        }
    }

    private func exchange(code: String?, verifier: String) async -> AppPass? {
        guard let code else { return nil }
        var request = URLRequest(url: AppConfig.url("/api/desktop/v1/exchange"))
        request.httpMethod = "POST"
        request.httpShouldHandleCookies = false
        request.timeoutInterval = 30
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONEncoder().encode(["code": code, "verifier": verifier])
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return AppPass.decode(data)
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

    // MARK: Sign out

    func signOut() async {
        profileLanguage = .english
        lastLanguageToken = nil
        closeSignInWindow()
        let token = pass?.token
        pass = nil
        store.clear()
        status = .signedOut
        if let token { await end(token) }
        await clearWebData()
    }

    /// Ends the pass on the server (best effort).
    private func end(_ token: String) async {
        var request = URLRequest(url: AppConfig.url("/api/desktop/v1/logout"))
        request.httpMethod = "POST"
        request.httpShouldHandleCookies = false
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.timeoutInterval = 8
        _ = try? await URLSession.shared.data(for: request)
    }

    private func clearWebData() async {
        await dataStore.removeData(
            ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(),
            modifiedSince: .distantPast
        )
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

    /// True when the dashboard has finished the sign-in, well or badly.
    nonisolated static func isSignInComplete(_ url: URL?) -> Bool {
        guard let url, url.scheme == AppConfig.baseURL.scheme, url.host == AppConfig.host else { return false }
        return url.path == "/auth/desktop/complete"
    }

    nonisolated static func completionCode(_ url: URL) -> String? {
        guard isSignInComplete(url) else { return nil }
        return URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?.first { $0.name == "code" }?.value
    }
}

extension AuthController: WKNavigationDelegate {
    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void
    ) {
        if let url = navigationAction.request.url,
           navigationAction.targetFrame?.isMainFrame != false,
           webView === signInWebView, Self.isSignInComplete(url) {
            decisionHandler(.cancel)
            finishInteractiveSignIn(url)
            return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, didReceiveServerRedirectForProvisionalNavigation navigation: WKNavigation!) {
        finishIfComplete(webView)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        finishIfComplete(webView)
    }

    private func finishIfComplete(_ webView: WKWebView) {
        guard webView === signInWebView, let url = webView.url, Self.isSignInComplete(url) else { return }
        finishInteractiveSignIn(url)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        navigationFailed(webView, error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        navigationFailed(webView, error)
    }

    private func navigationFailed(_ webView: WKWebView, _ error: Error) {
        let nsError = error as NSError
        // Cancelled on purpose (we stopped at the completed sign-in).
        if nsError.code == NSURLErrorCancelled || nsError.domain == "WebKitErrorDomain" { return }
        if webView === signInWebView { lastError = error.localizedDescription }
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
            verifier = nil
            status = pass == nil ? .signedOut : .signedIn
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

/// The desktop pass is scoped to the configured portal. Never follow redirects for profile lookup.
private final class ProfileRequestDelegate: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}
