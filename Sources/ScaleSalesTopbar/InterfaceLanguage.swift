import Foundation
import SwiftUI

enum InterfaceLanguage: String, CaseIterable, Identifiable {
    case profile = "profile"
    case english = "en", french = "fr-FR", spanish = "es-ES", german = "de-DE", italian = "it-IT"

    static let preferenceKey = "scale.interfaceLanguage"
    var id: String { rawValue }
    var nativeName: String {
        switch self {
        case .profile: return "Use ScalePlus profile"
        case .english: return "English"
        case .french: return "Français"
        case .spanish: return "Español"
        case .german: return "Deutsch"
        case .italian: return "Italiano"
        }
    }

    func resolved(using profileLanguage: InterfaceLanguage) -> InterfaceLanguage {
        self == .profile ? profileLanguage : self
    }

    static func fromProfile(_ value: String?) -> InterfaceLanguage? {
        guard let value, let language = InterfaceLanguage(rawValue: value), language != .profile else { return nil }
        return language
    }

    func optionName(in language: InterfaceLanguage) -> String {
        self == .profile ? language.text("Use ScalePlus profile") : nativeName
    }

    var directionIsRightToLeft: Bool {
        ["ar", "fa", "he", "ur"].contains(String(rawValue.split(separator: "-")[0]))
    }

    var formattingLocale: Locale {
        Locale(identifier: self == .english || self == .profile ? "en_US" : rawValue)
    }

    func text(_ english: String) -> String {
        Self.catalog[rawValue]?[english] ?? english
    }

    func text(_ english: String, _ token: String, _ value: String) -> String {
        text(english).replacingOccurrences(of: "{" + token + "}", with: value)
    }

    private static let catalog: [String: [String: String]] = {
        let url = Bundle.main.url(forResource: "sales-messages", withExtension: "json")
            ?? Bundle.module.url(forResource: "sales-messages", withExtension: "json")
        guard let url, let data = try? Data(contentsOf: url),
              let messages = try? JSONDecoder().decode([String: [String: String]].self, from: data)
        else { return [:] }
        return messages
    }()
}

private struct InterfaceLanguageKey: EnvironmentKey {
    static let defaultValue = InterfaceLanguage.english
}

extension EnvironmentValues {
    var salesLanguage: InterfaceLanguage {
        get { self[InterfaceLanguageKey.self] }
        set { self[InterfaceLanguageKey.self] = newValue }
    }
}
