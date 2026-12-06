import AppKit
import SwiftUI

@MainActor
final class AppModel: ObservableObject {
    let auth: AuthController
    let sales: SalesStore

    init() {
        let auth = AuthController()
        let sales = SalesStore(auth: auth)
        self.auth = auth
        self.sales = sales

        auth.onSignedIn = { [weak sales] in
            guard let sales else { return }
            Task { await sales.refresh(Self.currentSource(), includeForecast: false) }
        }

        Task {
            await auth.bootstrap()
            if auth.status == .signedIn {
                await sales.refresh(Self.currentSource(), includeForecast: false)
            }
        }
        restartTimer()
        if CommandLine.arguments.contains("--preview-window") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.showPreviewWindow() }
        }
        NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.restartTimerIfNeeded() }
        }
    }

    private var previewWindow: NSWindow?

    /// Developer aid: `--preview-window` also shows the pop-up as a normal
    /// window, which is easier to inspect and screenshot.
    private func showPreviewWindow() {
        let view = PopoverView().environmentObject(auth).environmentObject(sales)
        let window = NSWindow(contentViewController: NSHostingController(rootView: view))
        window.title = "Scale Sales Preview"
        window.isReleasedWhenClosed = false
        window.center()
        window.orderFrontRegardless()
        previewWindow = window
    }

    private var timerMinutes = -1

    private func restartTimerIfNeeded() {
        let minutes = UserDefaults.standard.object(forKey: PrefKey.refreshMinutes) as? Int ?? 5
        if minutes != timerMinutes { restartTimer() }
    }

    private func restartTimer() {
        let minutes = UserDefaults.standard.object(forKey: PrefKey.refreshMinutes) as? Int ?? 5
        timerMinutes = minutes
        sales.startAutoRefresh(minutes: minutes) { Self.currentSource() }
    }

    static func currentSource() -> SalesSource {
        SalesSource(rawValue: UserDefaults.standard.string(forKey: PrefKey.source) ?? "") ?? .groove
    }
}

struct MenuBarLabel: View {
    @ObservedObject var auth: AuthController
    @ObservedObject var sales: SalesStore
    @AppStorage(PrefKey.showRevenue) private var showRevenue = false
    @AppStorage(PrefKey.source) private var sourceRaw = SalesSource.groove.rawValue

    var body: some View {
        let source = SalesSource(rawValue: sourceRaw) ?? .groove
        HStack(spacing: 4) {
            Image(nsImage: MenuBarIcon.make())
            if showRevenue, auth.status == .signedIn, let revenue = sales.todayRevenue(for: source) {
                Text(revenue)
            }
        }
    }
}

@main
struct ScaleSalesTopbarApp: App {
    @StateObject private var model = AppModel()

    init() {
        Self.handleCommandLine()
    }

    var body: some Scene {
        MenuBarExtra {
            PopoverView()
                .environmentObject(model.auth)
                .environmentObject(model.sales)
        } label: {
            MenuBarLabel(auth: model.auth, sales: model.sales)
        }
        .menuBarExtraStyle(.window)

        Window("Scale Sales Preferences", id: "preferences") {
            PreferencesView()
                .environmentObject(model.auth)
                .environmentObject(model.sales)
        }
        .windowResizability(.contentSize)

    }

    /// Developer helpers: `--render-icon <dir>` writes the tray icons as PNG
    /// files and exits; `--snapshot <file.png>` renders the pop-up with sample
    /// data (see SampleData.swift) and exits.
    private static func handleCommandLine() {
        let args = CommandLine.arguments
        if args.contains("--self-test") {
            exit(MainActor.assumeIsolated { SelfTest.run() })
        }
        if let index = args.firstIndex(of: "--render-icon"), index + 1 < args.count {
            let dir = URL(fileURLWithPath: args[index + 1], isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            for (name, size, color) in [
                ("tray-black-16.png", 16.0, NSColor.black), ("tray-black-32.png", 32.0, .black),
                ("tray-white-16.png", 16.0, NSColor.white), ("tray-white-32.png", 32.0, .white),
                ("tray-black-64.png", 64.0, .black), ("tray-black-256.png", 256.0, .black),
            ] {
                try? MenuBarIcon.writePNG(to: dir.appendingPathComponent(name), size: size, color: color)
            }
            exit(0)
        }
        if let index = args.firstIndex(of: "--snapshot"), index + 1 < args.count {
            let source = args.firstIndex(of: "--source").flatMap { args.indices.contains($0 + 1) ? SalesSource(rawValue: args[$0 + 1]) : nil } ?? .groove
            let forecast = args.contains("--forecast")
            MainActor.assumeIsolated {
                let language = args.firstIndex(of: "--language").flatMap { args.indices.contains($0 + 1) ? InterfaceLanguage.fromProfile(args[$0 + 1]) : nil } ?? .english
                SampleData.snapshot(to: URL(fileURLWithPath: args[index + 1]), source: source, forecast: forecast, language: language)
            }
            exit(0)
        }
    }
}
