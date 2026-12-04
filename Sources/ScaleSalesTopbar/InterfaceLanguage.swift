import Foundation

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
        guard self == .profile else { return nativeName }
        return [
            "fr-FR": "Utiliser le profil ScalePlus",
            "es-ES": "Usar el perfil de ScalePlus",
            "de-DE": "ScalePlus-Profil verwenden",
            "it-IT": "Usa il profilo ScalePlus",
        ][language.rawValue] ?? nativeName
    }

    var directionIsRightToLeft: Bool {
        ["ar", "fa", "he", "ur"].contains(String(rawValue.split(separator: "-")[0]))
    }

    func text(_ english: String) -> String {
        Self.catalog[rawValue]?[english] ?? english
    }

    private static let catalog: [String: [String: String]] = [
        "fr-FR": [
            "Sign in to Scale.gg": "Se connecter à Scale.gg",
            "Signed in to Scale.gg": "Connecté à Scale.gg",
            "Not signed in": "Non connecté",
            "Sign Out": "Se déconnecter",
            "Sign In…": "Se connecter…",
            "Sign out": "Se déconnecter",
            "Sign in": "Se connecter",
            "Finish signing in…": "Terminer la connexion…",
            "Open dashboard": "Ouvrir le tableau de bord",
            "Open Scale Sales when I log in": "Ouvrir Scale Sales à l’ouverture de session",
            "Open Scale Sales when I sign in to my computer": "Ouvrir Scale Sales à l’ouverture de session",
            "Account": "Compte",
            "Quit": "Quitter",
            "Language of the interface": "Langue de l’interface",
            "Settings": "Paramètres",
            "Preferences": "Préférences",
            "General": "Général",
            "Language": "Langue",
        ],
        "es-ES": [
            "Sign in to Scale.gg": "Iniciar sesión en Scale.gg",
            "Signed in to Scale.gg": "Sesión iniciada en Scale.gg",
            "Not signed in": "Sesión sin iniciar",
            "Sign Out": "Cerrar sesión",
            "Sign In…": "Iniciar sesión…",
            "Sign out": "Cerrar sesión",
            "Sign in": "Iniciar sesión",
            "Finish signing in…": "Termina de iniciar sesión…",
            "Open dashboard": "Abrir el panel",
            "Open Scale Sales when I log in": "Abrir Scale Sales al iniciar sesión",
            "Open Scale Sales when I sign in to my computer": "Abrir Scale Sales al iniciar sesión en el equipo",
            "Account": "Cuenta",
            "Quit": "Salir",
            "Language of the interface": "Idioma de la interfaz",
            "Settings": "Ajustes",
            "Preferences": "Preferencias",
            "General": "General",
            "Language": "Idioma",
        ],
        "de-DE": [
            "Sign in to Scale.gg": "Bei Scale.gg anmelden",
            "Signed in to Scale.gg": "Bei Scale.gg angemeldet",
            "Not signed in": "Nicht angemeldet",
            "Sign Out": "Abmelden",
            "Sign In…": "Anmelden…",
            "Sign out": "Abmelden",
            "Sign in": "Anmelden",
            "Finish signing in…": "Anmeldung abschließen…",
            "Open dashboard": "Dashboard öffnen",
            "Open Scale Sales when I log in": "Scale Sales bei der Anmeldung öffnen",
            "Open Scale Sales when I sign in to my computer": "Scale Sales bei der Anmeldung am Computer öffnen",
            "Account": "Konto",
            "Quit": "Beenden",
            "Language of the interface": "Sprache der Benutzeroberfläche",
            "Settings": "Einstellungen",
            "Preferences": "Einstellungen",
            "General": "Allgemein",
            "Language": "Sprache",
        ],
        "it-IT": [
            "Sign in to Scale.gg": "Accedi a Scale.gg",
            "Signed in to Scale.gg": "Accesso a Scale.gg effettuato",
            "Not signed in": "Accesso non effettuato",
            "Sign Out": "Esci",
            "Sign In…": "Accedi…",
            "Sign out": "Esci",
            "Sign in": "Accedi",
            "Finish signing in…": "Completa l’accesso…",
            "Open dashboard": "Apri la dashboard",
            "Open Scale Sales when I log in": "Apri Scale Sales all’accesso",
            "Open Scale Sales when I sign in to my computer": "Apri Scale Sales all’accesso al computer",
            "Account": "Account",
            "Quit": "Esci",
            "Language of the interface": "Lingua dell’interfaccia",
            "Settings": "Impostazioni",
            "Preferences": "Preferenze",
            "General": "Generali",
            "Language": "Lingua",
        ],
    ]
}
