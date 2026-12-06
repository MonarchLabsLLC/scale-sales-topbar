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
        Self.catalog[rawValue]?[english] ?? additionalMessages[english] ?? english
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

private extension InterfaceLanguage {
    var additionalMessages: [String: String] {
        switch self {
        case .profile, .english: return [:]
        case .french: return Self.frMessages
        case .spanish: return Self.esMessages
        case .german: return Self.deMessages
        case .italian: return Self.itMessages
        }
    }

    static let frMessages: [String: String] = [
        "1 minute": "1 minute",
        "15 minutes": "15 minutes",
        "30 minutes": "30 minutes",
        "5 minutes": "5 minutes",
        "Both — Combined ScalePay + Groove.cm": "Les deux — Combiné ScalePay + Groove.cm",
        "Groove.cm — GrooveSell": "— GrooveSell",
        "Live from Scale.gg": "En direct de Scale.gg",
        "Menu bar": "Barre de menus",
        "No sales in this period.": "Pas de ventes pendant cette période.",
        "No subscriptions or payment plans are scheduled in GrooveSell yet.": "Aucun abonnement ou plan de paiement n'est encore prévu en GrooveSell.",
        "Only when I open it": "Seulement quand je l'ouvre.",
        "Open Scale.gg Dashboard": "Ouvrir le tableau de bord Scale.gg",
        "Open dashboard": "Ouvrir le tableau de bord",
        "Preferences…": "Préférences...",
        "Quit Scale Sales": "Quitter les ventes de Scale",
        "Refresh": "Rafraîchir",
        "Refresh sales every": "Rafraîchir les ventes chaque",
        "Retry": "Réessayer",
        "Revenue Forecast": "Prévisions de chiffre d’affaires",
        "Sales": "Ventes",
        "Sales source": "Source des ventes",
        "Scale Sales": "Ventes de Scale",
        "ScalePay — Affiliate Marketplace": "ScalePay — Marché affilié",
        "Show sales from": "Afficher les ventes de",
        "Show today's revenue next to the icon": "Afficher les revenus d'aujourd'hui à côté de l'icône",
        "Sign Out": "Se déconnecter",
        "Sign in with your Scale.gg account to see your GrooveSell and ScalePay sales from the menu bar.": "Connectez-vous avec votre compte Scale.gg pour voir vos ventes GrooveSell et ScalePay depuis la barre de menus.",
        "The forecast covers GrooveSell subscriptions and payment plans. ScalePay does not have a forecast yet.": "La prévision couvre les abonnements et les plans de paiement de GrooveSell. ScalePay n'a pas encore de prévision.",
        "Top products": "Meilleures ventes",
        "You stay signed in for 30 days.": "Vous restez connecté pour les jours 30.",
    ]

    static let esMessages: [String: String] = [
        "1 minute": "1 minute",
        "15 minutes": "15 minutos",
        "30 minutes": "30 minutos",
        "5 minutes": "5 minutos",
        "Both — Combined ScalePay + Groove.cm": "Ambos — Combinación de ScalePay + Groove.cm",
        "Groove.cm — GrooveSell": "Groove.cm — GrooveSell",
        "Live from Scale.gg": "En vivo desde Scale.gg",
        "Menu bar": "Barra de menús",
        "No sales in this period.": "No hay ventas en este período.",
        "No subscriptions or payment plans are scheduled in GrooveSell yet.": "Todavía no se han programado suscripciones ni planes de pago en GrooveSell.",
        "Only when I open it": "Sólo cuando la abro",
        "Open Scale.gg Dashboard": "Abrir el panel de control Scale.gg",
        "Open dashboard": "Abrir el panel de control",
        "Preferences…": "Preferencias...",
        "Quit Scale Sales": "Salir de las ventas de Scale",
        "Refresh": "Actualizar",
        "Refresh sales every": "Actualizar las ventas cada",
        "Retry": "Reintentar",
        "Revenue Forecast": "Previsión de ingresos",
        "Sales": "Ventas",
        "Sales source": "Origen de las ventas",
        "Scale Sales": "Ventas de Scale",
        "ScalePay — Affiliate Marketplace": "ScalePay — Mercado de afiliados",
        "Show sales from": "Mostrar las ventas desde",
        "Show today's revenue next to the icon": "Mostrar los ingresos de hoy junto al icono",
        "Sign Out": "Cerrar sesión",
        "Sign in with your Scale.gg account to see your GrooveSell and ScalePay sales from the menu bar.": "Inicia sesión con tu cuenta Scale.gg para ver tus ventas de GrooveSell y ScalePay desde la barra de menús.",
        "The forecast covers GrooveSell subscriptions and payment plans. ScalePay does not have a forecast yet.": "El pronóstico cubre las suscripciones y planes de pago de GrooveSell. ScalePay no tiene un pronóstico todavía.",
        "Top products": "Productos más vendidos",
        "You stay signed in for 30 days.": "Te quedas para los días de 30.",
    ]

    static let deMessages: [String: String] = [
        "1 minute": "1-Minute",
        "15 minutes": "15 Minuten",
        "30 minutes": "30 Minuten",
        "5 minutes": "5 Minuten",
        "Both — Combined ScalePay + Groove.cm": "Beides — Kombinierte ScalePay + Groove.cm",
        "Groove.cm — GrooveSell": "Groove.cm — GrooveSell",
        "Live from Scale.gg": "Live von Scale.gg",
        "Menu bar": "Menüleiste",
        "No sales in this period.": "Keine Verkäufe in diesem Zeitraum.",
        "No subscriptions or payment plans are scheduled in GrooveSell yet.": "Noch sind keine Abonnements oder Zahlungspläne in GrooveSell geplant.",
        "Only when I open it": "Nur wenn ich es öffne",
        "Open Scale.gg Dashboard": "Scale.gg Dashboard öffnen",
        "Open dashboard": "Dashboard öffnen",
        "Preferences…": "Präferenzen...",
        "Quit Scale Sales": "Scale-Verkauf beenden",
        "Refresh": "Aktualisieren",
        "Refresh sales every": "Umsatz auffrischen",
        "Retry": "Wiederholung",
        "Revenue Forecast": "Umsatzprognose",
        "Sales": "Verkäufe",
        "Sales source": "Verkaufsquelle",
        "Scale Sales": "Verkauf von Scale",
        "ScalePay — Affiliate Marketplace": "ScalePay — Affiliate-Marktplatz",
        "Show sales from": "Zeige Verkäufe von",
        "Show today's revenue next to the icon": "Zeigen Sie die heutigen Einnahmen neben dem Symbol",
        "Sign Out": "Abmelden",
        "Sign in with your Scale.gg account to see your GrooveSell and ScalePay sales from the menu bar.": "Melden Sie sich mit Ihrem Scale.gg-Konto an, um Ihre GrooveSell- und ScalePay-Verkäufe aus der Menüleiste zu sehen.",
        "The forecast covers GrooveSell subscriptions and payment plans. ScalePay does not have a forecast yet.": "Die Prognose umfasst Abonnements und Zahlungspläne von GrooveSell. ScalePay hat noch keine Prognose.",
        "Top products": "Meistverkaufte Produkte",
        "You stay signed in for 30 days.": "Sie bleiben für 30 Tage angemeldet.",
    ]

    static let itMessages: [String: String] = [
        "1 minute": "1 minuto",
        "15 minutes": "Minuti 15",
        "30 minutes": "Minuti 30",
        "5 minutes": "Minuti 5",
        "Both — Combined ScalePay + Groove.cm": "Entrambi i componenti combinati ScalePay + Groove.cm",
        "Groove.cm — GrooveSell": "Groove.cm GrooveSell",
        "Live from Scale.gg": "In diretta da Scale.gg",
        "Menu bar": "Barra dei menù",
        "No sales in this period.": "Nessuna vendita in questo periodo.",
        "No subscriptions or payment plans are scheduled in GrooveSell yet.": "Non sono ancora previsti abbonamenti o piani di pagamento in GrooveSell.",
        "Only when I open it": "Solo quando lo apro.",
        "Open Scale.gg Dashboard": "Aprire la dashboard Scale.gg",
        "Open dashboard": "Apri la bacheca",
        "Preferences…": "Preferenze.",
        "Quit Scale Sales": "Esce dalle vendite Scale",
        "Refresh": "Aggiorna",
        "Refresh sales every": "Aggiorna le vendite ogni",
        "Retry": "Riprova",
        "Revenue Forecast": "Previsioni dei ricavi",
        "Sales": "Vendite",
        "Sales source": "Origine delle vendite",
        "Scale Sales": "Vendite Scale",
        "ScalePay — Affiliate Marketplace": "ScalePay - Mercato degli affiliati",
        "Show sales from": "Mostra le vendite da",
        "Show today's revenue next to the icon": "Mostra le entrate di oggi accanto all'icona",
        "Sign Out": "Esci",
        "Sign in with your Scale.gg account to see your GrooveSell and ScalePay sales from the menu bar.": "Accedi con il tuo account Scale.gg per vedere le tue vendite GrooveSell e ScalePay dalla barra dei menu.",
        "The forecast covers GrooveSell subscriptions and payment plans. ScalePay does not have a forecast yet.": "La previsione copre gli abbonamenti GrooveSell e i piani di pagamento. ScalePay non ha ancora una previsione.",
        "Top products": "Prodotti più venduti",
        "You stay signed in for 30 days.": "Rimani con me per i giorni della 30.",
    ]
}
