import SwiftUI

enum PrefKey {
    static let source = "salesSource"
    static let showRevenue = "showRevenueInMenuBar"
    static let refreshMinutes = "refreshMinutes"
}

enum SalesTab: Hashable {
    case sales
    case forecast
}

/// The pop-up that opens from the menu bar icon.
struct PopoverView: View {
    @EnvironmentObject private var localizedAccount: AuthController
    @AppStorage(InterfaceLanguage.preferenceKey) private var localizedChoice = InterfaceLanguage.profile
    private var interfaceLanguage: InterfaceLanguage { localizedChoice.resolved(using: localizedAccount.profileLanguage) }

    @EnvironmentObject private var auth: AuthController
    @EnvironmentObject private var sales: SalesStore
    @Environment(\.openWindow) private var openWindow
    @AppStorage(PrefKey.source) private var sourceRaw = SalesSource.groove.rawValue
    @StateObject private var tabBox = Box(SalesTab.sales)
    @StateObject private var refreshingBox = Box(false)
    private var tab: SalesTab { tabBox.value }
    private var refreshing: Bool { refreshingBox.value }

    private var source: SalesSource { SalesSource(rawValue: sourceRaw) ?? .groove }

    var body: some View {
        VStack(spacing: 0) {
            switch auth.status {
            case .signedIn:
                header
                Rectangle().fill(Theme.border).frame(height: 1)
                ScrollView {
                    PopoverContent(source: source, tab: tab)
                        .padding(14)
                }
                .frame(height: 560)
                Rectangle().fill(Theme.border).frame(height: 1)
                footer
            case .unknown:
                ProgressView().frame(width: 600, height: 300)
            case .signedOut, .signingIn:
                SignedOutView()
            }
        }
        .frame(width: 600)
        .background(Theme.background)
        .environment(\.colorScheme, .light)
        .environment(\.salesLanguage, interfaceLanguage)
        .environment(\.locale, interfaceLanguage.formattingLocale)
        .environment(\.layoutDirection, interfaceLanguage.directionIsRightToLeft ? .rightToLeft : .leftToRight)
        .onAppear { refreshIfStale() }
        .onChange(of: sourceRaw) { _, _ in
            if !source.hasForecast { tabBox.value = .sales }
            sales.ensureLoaded(source)
        }
        .onChange(of: tabBox.value) { _, newTab in
            if newTab == .forecast { sales.loadForecastIfNeeded() }
        }
    }

    private func refreshIfStale() {
        guard auth.status == .signedIn else { return }
        auth.refreshLanguageOnOpen()
        sales.ensureLoaded(source)
        if let last = sales.lastUpdated, Date().timeIntervalSince(last) < 60 { return }
        if sales.lastUpdated != nil { Task { await sales.refresh(source, includeForecast: tab == .forecast) } }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "chart.bar")
                .font(.system(size: 13))
                .foregroundStyle(Theme.muted)
            if source.hasForecast {
                TabSwitch(selection: $tabBox.value)
            } else {
                Text(interfaceLanguage.text("Sales")).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.foreground)
            }
            Spacer(minLength: 6)
            SourceMenu(sourceRaw: $sourceRaw)
            Button {
                Task {
                    refreshingBox.value = true
                    await sales.refresh(source, includeForecast: tab == .forecast)
                    refreshingBox.value = false
                }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 12, weight: .semibold))
                    .rotationEffect(.degrees(refreshing ? 360 : 0))
                    .animation(refreshing ? .linear(duration: 0.8).repeatForever(autoreverses: false) : .default, value: refreshing)
                    .foregroundStyle(Theme.foreground)
                    .frame(width: 26, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(interfaceLanguage.text("Refresh"))
            Menu {
                Button(interfaceLanguage.text("Preferences…")) { openPreferences() }
                Button(interfaceLanguage.text("Open Scale.gg Dashboard")) { NSWorkspace.shared.open(AppConfig.baseURL) }
                if let url = source.openURL {
                    Button(interfaceLanguage.text("Open {source}", "source", interfaceLanguage.text(source.shortLabel))) { NSWorkspace.shared.open(url) }
                }
                Divider()
                Button(interfaceLanguage.text("Sign Out")) { Task { await auth.signOut(); sales.reset() } }
                Button(interfaceLanguage.text("Quit Scale Sales")) { NSApp.terminate(nil) }
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.foreground)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.white)
    }

    private var footer: some View {
        HStack {
            if let last = sales.lastUpdated {
                Text(interfaceLanguage.text("Updated {time}", "time", last.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(interfaceLanguage.formattingLocale))))
            } else {
                Text(interfaceLanguage.text("Live from Scale.gg"))
            }
            Spacer()
            Button(interfaceLanguage.text("Open dashboard")) { NSWorkspace.shared.open(AppConfig.baseURL) }
                .buttonStyle(.plain)
                .underline()
        }
        .font(.system(size: 11))
        .foregroundStyle(Theme.muted)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color.white)
    }

    private func openPreferences() {
        openWindow(id: "preferences")
        DispatchQueue.main.async {
            AppActivation.bringForward(NSApp.windows.first { $0.title == "Scale Sales Preferences" })
        }
    }
}

/// The body of the pop-up. Kept separate from the scroll view so it can also
/// be rendered to an image for screenshots and checks.
struct PopoverContent: View {
    @Environment(\.salesLanguage) private var interfaceLanguage
    @EnvironmentObject private var sales: SalesStore
    let source: SalesSource
    let tab: SalesTab

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if tab == .forecast && source.hasForecast {
                forecast
            } else {
                salesBody
            }
        }
    }

    @ViewBuilder
    private var salesBody: some View {
        switch sales.widgets(for: source) {
        case .idle, .loading:
            LoadingCard(label: interfaceLanguage.text("Loading {source} sales", "source", interfaceLanguage.text(source.shortLabel)))
        case .failed(let message):
            ErrorCard(
                title: interfaceLanguage.text("Could not load sales from {source}.", "source", interfaceLanguage.text(source.shortLabel)),
                message: message,
                openURL: source.openURL,
                openLabel: interfaceLanguage.text("Open {source}", "source", interfaceLanguage.text(source.shortLabel))
            ) {
                Task { await sales.refresh(source, includeForecast: false) }
            }
        case .ready(let widgets):
            let missing = sales.missingFeeds(for: source)
            if !missing.isEmpty {
                Text(interfaceLanguage.text("Totals exclude unavailable sales from {source}.", "source",
                    missing.map(\.shortLabel).formatted(.list(type: .and).locale(interfaceLanguage.formattingLocale))))
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.muted)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.white))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.border))
            }
            ForEach(widgets) { widget in
                StatWidgetCard(widget: widget)
            }
        }
    }

    @ViewBuilder
    private var forecast: some View {
        switch sales.projections {
        case .idle, .loading:
            LoadingCard(label: interfaceLanguage.text("Loading Groove.cm forecast"))
        case .failed(let message):
            ErrorCard(title: interfaceLanguage.text("The Groove.cm forecast could not be loaded"), message: message, openURL: nil, openLabel: "") {
                Task { await sales.loadProjections() }
            }
        case .ready(let projections):
            ForecastCard(projections: projections, showsCombinedNote: source == .combined)
        }
    }
}

struct TabSwitch: View {
    @Environment(\.salesLanguage) private var interfaceLanguage
    @Binding var selection: SalesTab

    var body: some View {
        HStack(spacing: 2) {
            item("Sales", .sales)
            item("Forecast", .forecast)
        }
        .padding(2)
        .background(Capsule().fill(Color.white))
        .overlay(Capsule().stroke(Theme.border))
    }

    private func item(_ label: String, _ value: SalesTab) -> some View {
        let active = selection == value
        return Button {
            selection = value
        } label: {
            Text(interfaceLanguage.text(label))
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(active ? Color.white : Theme.muted)
                .padding(.horizontal, 13)
                .padding(.vertical, 5)
                .background(Capsule().fill(active ? Theme.foreground : Color.clear))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

struct SourceMenu: View {
    @EnvironmentObject private var localizedAccount: AuthController
    @AppStorage(InterfaceLanguage.preferenceKey) private var localizedChoice = InterfaceLanguage.profile
    private var interfaceLanguage: InterfaceLanguage { localizedChoice.resolved(using: localizedAccount.profileLanguage) }

    @Binding var sourceRaw: String

    private var source: SalesSource { SalesSource(rawValue: sourceRaw) ?? .groove }

    var body: some View {
        Menu {
            ForEach(SalesSource.allCases) { option in
                Button {
                    sourceRaw = option.rawValue
                } label: {
                    if option == source {
                        Label(interfaceLanguage.text(option.pickerLabel), systemImage: "checkmark")
                    } else {
                        Text(interfaceLanguage.text(option.pickerLabel))
                    }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(interfaceLanguage.text(source.pickerLabel))
                    .font(.system(size: 12.5, weight: .semibold))
                    .lineLimit(1)
                Spacer(minLength: 4)
                Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold))
            }
            .foregroundStyle(Theme.foreground)
            .padding(.horizontal, 10)
            .frame(width: 250, height: 28)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.white))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.olive.opacity(0.55), lineWidth: 1))
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .help(interfaceLanguage.text("Sales source"))
    }
}

struct LoadingCard: View {
    let label: String

    var body: some View {
        VStack(spacing: 10) {
            ProgressView().controlSize(.small)
            Text(label).font(.system(size: 12)).foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity, minHeight: 260)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.white))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.border))
    }
}

struct ErrorCard: View {
    @EnvironmentObject private var localizedAccount: AuthController
    @AppStorage(InterfaceLanguage.preferenceKey) private var localizedChoice = InterfaceLanguage.profile
    private var interfaceLanguage: InterfaceLanguage { localizedChoice.resolved(using: localizedAccount.profileLanguage) }

    let title: String
    let message: String
    let openURL: URL?
    let openLabel: String
    let retry: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.foreground)
            Text(interfaceLanguage.text(message)).font(.system(size: 12)).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
            HStack {
                Button(action: retry) {
                    Label(interfaceLanguage.text("Retry"), systemImage: "arrow.clockwise")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14).padding(.vertical, 7)
                        .background(Capsule().fill(Theme.foreground))
                }
                .buttonStyle(.plain)
                if let openURL {
                    Button {
                        NSWorkspace.shared.open(openURL)
                    } label: {
                        Label(openLabel, systemImage: "arrow.up.right.square")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Theme.foreground)
                            .padding(.horizontal, 14).padding(.vertical, 7)
                            .overlay(Capsule().stroke(Theme.border))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, minHeight: 240)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.white))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.border))
    }
}

struct SignedOutView: View {
    @AppStorage(InterfaceLanguage.preferenceKey) private var languageChoice = InterfaceLanguage.profile
    private var interfaceLanguage: InterfaceLanguage { languageChoice.resolved(using: auth.profileLanguage) }
    @EnvironmentObject private var auth: AuthController

    var body: some View {
        VStack(spacing: 14) {
            Image(nsImage: MenuBarIcon.make(size: 44))
                .renderingMode(.template)
                .foregroundStyle(Theme.foreground)
            Text(interfaceLanguage.text("Scale Sales"))
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(Theme.foreground)
            Text(interfaceLanguage.text("Sign in with your Scale.gg account to see your GrooveSell and ScalePay sales from the menu bar."))
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 360)
            Button {
                auth.signIn()
            } label: {
                Text(interfaceLanguage.text(auth.status == .signingIn ? "Finish signing in…" : "Sign in to Scale.gg"))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20).padding(.vertical, 9)
                    .background(Capsule().fill(Theme.foreground))
            }
            .buttonStyle(.plain)
            if let error = auth.lastError {
                Text(interfaceLanguage.text(error)).font(.system(size: 11)).foregroundStyle(.red)
            }
            Text(interfaceLanguage.text("You stay signed in for 30 days."))
                .font(.system(size: 11))
                .foregroundStyle(Theme.muted)
            Button(interfaceLanguage.text("Quit")) { NSApp.terminate(nil) }
                .buttonStyle(.plain)
                .font(.system(size: 11))
                .foregroundStyle(Theme.muted)
        }
        .padding(32)
        .frame(width: 600, height: 340)
    }
}
