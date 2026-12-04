import ServiceManagement
import SwiftUI

struct PreferencesView: View {
    @AppStorage(InterfaceLanguage.preferenceKey) private var languageChoice = InterfaceLanguage.profile
    private var interfaceLanguage: InterfaceLanguage { languageChoice.resolved(using: auth.profileLanguage) }
    @EnvironmentObject private var auth: AuthController
    @EnvironmentObject private var sales: SalesStore
    @AppStorage(PrefKey.source) private var sourceRaw = SalesSource.groove.rawValue
    @AppStorage(PrefKey.showRevenue) private var showRevenue = false
    @AppStorage(PrefKey.refreshMinutes) private var refreshMinutes = 5
    @StateObject private var launchBox = Box(SMAppService.mainApp.status == .enabled)
    @StateObject private var errorBox = Box<String?>(nil)


    var body: some View {
        Form {
            Section("Sales") {
                Picker("Show sales from", selection: $sourceRaw) {
                    Text("Groove.cm — GrooveSell").tag(SalesSource.groove.rawValue)
                    Text("ScalePay — Affiliate Marketplace").tag(SalesSource.scalegg.rawValue)
                    Text("Both — Combined ScalePay + Groove.cm").tag(SalesSource.combined.rawValue)
                }
                .pickerStyle(.radioGroup)
            }

            Section("Menu bar") {
                Toggle("Show today's revenue next to the icon", isOn: $showRevenue)
                Picker("Refresh sales every", selection: $refreshMinutes) {
                    Text("1 minute").tag(1)
                    Text("5 minutes").tag(5)
                    Text("15 minutes").tag(15)
                    Text("30 minutes").tag(30)
                    Text("Only when I open it").tag(0)
                }
            }

            Section(interfaceLanguage.text("General")) {
                Picker(interfaceLanguage.text("Language"), selection: $languageChoice) {
                    ForEach(InterfaceLanguage.allCases) { language in
                        Text(language.optionName(in: interfaceLanguage)).tag(language)
                    }
                }
                Toggle(interfaceLanguage.text("Open Scale Sales when I log in"), isOn: $launchBox.value)
                    .onChange(of: launchBox.value) { _, enabled in setLaunchAtLogin(enabled) }
                if let loginItemError = errorBox.value {
                    Text(loginItemError).font(.caption).foregroundStyle(.red)
                }
            }

            Section(interfaceLanguage.text("Account")) {
                HStack {
                    Text(interfaceLanguage.text(auth.status == .signedIn ? "Signed in to Scale.gg" : "Not signed in"))
                    Spacer()
                    if auth.status == .signedIn {
                        Button(interfaceLanguage.text("Sign Out")) { Task { await auth.signOut(); sales.reset() } }
                    } else {
                        Button(interfaceLanguage.text("Sign In…")) { auth.signIn() }
                    }
                }
            }
        }
        .environment(\.layoutDirection, interfaceLanguage.directionIsRightToLeft ? .rightToLeft : .leftToRight)
        .formStyle(.grouped)
        .frame(width: 460)
        .fixedSize(horizontal: false, vertical: true)
        .onDisappear {
            DispatchQueue.main.async { AppActivation.returnToMenuBar() }
        }
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            errorBox.value = nil
        } catch {
            errorBox.value = "Could not change this setting: \(error.localizedDescription)"
            launchBox.value = SMAppService.mainApp.status == .enabled
        }
    }
}
