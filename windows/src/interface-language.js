// Local interface language. Product data and account state stay in their existing stores.
(function () {
  "use strict";
  const names = {
  "en": "English",
  "fr-FR": "Français",
  "es-ES": "Español",
  "de-DE": "Deutsch",
  "it-IT": "Italiano"
};
  const catalog = {
  "fr-FR": {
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
    "Annual": "Tous les ans",
    "Forecast": "Prévisions",
    "Last 14 days": "Les derniers jours de 14",
    "Last 30 days": "Les derniers jours de 30",
    "Last 7 days": "Les derniers jours de 7",
    "Monthly": "Mensuel",
    "No subscriptions or payment plans are scheduled in GrooveSell yet.": "Aucun abonnement ou plan de paiement n'est encore prévu en GrooveSell.",
    "Other": "Autres",
    "Payment plans": "Plans de paiement",
    "Quarterly": "Trimestriel",
    "Refresh": "Rafraîchir",
    "Retry": "Réessayer",
    "Sales": "Ventes",
    "Scale Sales": "Ventes de Scale",
    "Show sales from": "Afficher les ventes de",
    "Sign in with your Scale.gg account to see your GrooveSell and ScalePay sales from the system tray.": "Connectez-vous avec votre compte Scale.gg pour voir vos ventes GrooveSell et ScalePay depuis le plateau système.",
    "The forecast covers GrooveSell subscriptions and payment plans. ScalePay does not have a forecast yet.": "La prévision couvre les abonnements et les plans de paiement de GrooveSell. ScalePay n'a pas encore de prévision.",
    "Today": "Aujourd'hui",
    "Top products": "Produits phares",
    "Tray icon": "Icône du bac",
    "Yesterday": "Hier",
    "You stay signed in for 30 days.": "Vous restez connecté pour les jours 30."
  },
  "es-ES": {
    "Sign in to Scale.gg": "Iniciar sesión en Scale.gg",
    "Signed in to Scale.gg": "Sesión iniciada en Scale.gg",
    "Not signed in": "Sesión sin iniciar",
    "Sign Out": "Cerrar sesión",
    "Sign In…": "Iniciar sesión…",
    "Sign out": "Cerrar sesión",
    "Sign in": "Iniciar sesión",
    "Finish signing in…": "Termina de iniciar sesión…",
    "Open dashboard": "Abrir el panel de control",
    "Open Scale Sales when I log in": "Abrir Scale Sales al iniciar sesión",
    "Open Scale Sales when I sign in to my computer": "Abrir Scale Sales al iniciar sesión en el equipo",
    "Account": "Cuenta",
    "Quit": "Salir",
    "Language of the interface": "Idioma de la interfaz",
    "Settings": "Ajustes",
    "Preferences": "Preferencias",
    "General": "General",
    "Language": "Idioma",
    "Annual": "Anual",
    "Forecast": "Pronóstico",
    "Last 14 days": "Últimos días de 14",
    "Last 30 days": "Últimos días de 30",
    "Last 7 days": "Últimos días de 7",
    "Monthly": "mensual",
    "No subscriptions or payment plans are scheduled in GrooveSell yet.": "Todavía no se han programado suscripciones ni planes de pago en GrooveSell.",
    "Other": "Otros",
    "Payment plans": "Planes de pago",
    "Quarterly": "Trimestral",
    "Refresh": "Actualizar",
    "Retry": "Reintentar",
    "Sales": "Ventas",
    "Scale Sales": "Ventas de Scale",
    "Show sales from": "Mostrar las ventas desde",
    "Sign in with your Scale.gg account to see your GrooveSell and ScalePay sales from the system tray.": "Inicia sesión con tu cuenta de Scale.gg para ver tus ventas de GrooveSell y ScalePay desde la bandeja del sistema.",
    "The forecast covers GrooveSell subscriptions and payment plans. ScalePay does not have a forecast yet.": "El pronóstico cubre las suscripciones y planes de pago de GrooveSell. ScalePay no tiene un pronóstico todavía.",
    "Today": "Hoy",
    "Top products": "Productos principales",
    "Tray icon": "Icono de la bandeja",
    "Yesterday": "Ayer",
    "You stay signed in for 30 days.": "Te quedas para los días de 30."
  },
  "de-DE": {
    "Sign in to Scale.gg": "Bei Scale.gg anmelden",
    "Signed in to Scale.gg": "Bei Scale.gg angemeldet",
    "Not signed in": "Nicht angemeldet",
    "Sign Out": "Abmeldung",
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
    "Annual": "Jährlich",
    "Forecast": "Prognose",
    "Last 14 days": "Letzte 14 Tage",
    "Last 30 days": "Letzte 30 Tage",
    "Last 7 days": "Letzte 7 Tage",
    "Monthly": "Monatlich",
    "No subscriptions or payment plans are scheduled in GrooveSell yet.": "Noch sind keine Abonnements oder Zahlungspläne in GrooveSell geplant.",
    "Other": "Sonstige",
    "Payment plans": "Zahlungspläne",
    "Quarterly": "Vierteljährlich",
    "Refresh": "Aktualisieren",
    "Retry": "Wiederholung",
    "Sales": "Verkäufe",
    "Scale Sales": "Verkauf von Scale",
    "Show sales from": "Zeige Verkäufe von",
    "Sign in with your Scale.gg account to see your GrooveSell and ScalePay sales from the system tray.": "Melden Sie sich mit Ihrem Scale.gg-Konto an, um Ihre GrooveSell- und ScalePay-Verkäufe aus dem System-Tray zu sehen.",
    "The forecast covers GrooveSell subscriptions and payment plans. ScalePay does not have a forecast yet.": "Die Prognose umfasst Abonnements und Zahlungspläne von GrooveSell. ScalePay hat noch keine Prognose.",
    "Today": "Heute",
    "Top products": "Top-Produkte",
    "Tray icon": "Tablett-Symbol",
    "Yesterday": "Gestern",
    "You stay signed in for 30 days.": "Sie bleiben für 30 Tage angemeldet."
  },
  "it-IT": {
    "Sign in to Scale.gg": "Accedi a Scale.gg",
    "Signed in to Scale.gg": "Accesso a Scale.gg effettuato",
    "Not signed in": "Accesso non effettuato",
    "Sign Out": "Esci",
    "Sign In…": "Accedi…",
    "Sign out": "Esci",
    "Sign in": "Accedi",
    "Finish signing in…": "Completa l’accesso…",
    "Open dashboard": "Apri cruscotto",
    "Open Scale Sales when I log in": "Apri Scale Sales all’accesso",
    "Open Scale Sales when I sign in to my computer": "Apri Scale Sales all’accesso al computer",
    "Account": "Account",
    "Quit": "Esci",
    "Language of the interface": "Lingua dell’interfaccia",
    "Settings": "Impostazioni",
    "Preferences": "Preferenze",
    "General": "Generali",
    "Language": "Lingua",
    "Annual": "Annuale",
    "Forecast": "Previsioni",
    "Last 14 days": "Ultimi giorni 14",
    "Last 30 days": "Ultimi giorni 30",
    "Last 7 days": "Ultimi giorni 7",
    "Monthly": "Mese",
    "No subscriptions or payment plans are scheduled in GrooveSell yet.": "Non sono ancora previsti abbonamenti o piani di pagamento in GrooveSell.",
    "Other": "Altri",
    "Payment plans": "Piani di pagamento",
    "Quarterly": "Trimestrale",
    "Refresh": "Aggiorna",
    "Retry": "Riprova",
    "Sales": "Vendite",
    "Scale Sales": "Vendite Scale",
    "Show sales from": "Mostra le vendite da",
    "Sign in with your Scale.gg account to see your GrooveSell and ScalePay sales from the system tray.": "Accedi con il tuo account Scale.gg per vedere le tue vendite GrooveSell e ScalePay dal vassoio di sistema.",
    "The forecast covers GrooveSell subscriptions and payment plans. ScalePay does not have a forecast yet.": "La previsione copre gli abbonamenti GrooveSell e i piani di pagamento. ScalePay non ha ancora una previsione.",
    "Today": "Oggi",
    "Top products": "Prodotti di punta",
    "Tray icon": "Icona vassoio",
    "Yesterday": "Ieri",
    "You stay signed in for 30 days.": "Restate con noi per i giorni della 30."
  }
};
  const key = "scale.sales.interfaceLanguage";
  const inherit = "profile";
  let choice = inherit;
  let profile = "en";
  let locale = "en";
  try {
    const saved = localStorage.getItem(key);
    if (Object.hasOwn(names, saved)) choice = saved;
  } catch { /* English or the current in-memory preference remains available. */ }
  const text = english => catalog[locale]?.[english] ?? english;
  const profileLabel = {
    en: "Use ScalePlus profile",
    "fr-FR": "Utiliser le profil ScalePlus",
    "es-ES": "Usar el perfil de ScalePlus",
    "de-DE": "ScalePlus-Profil verwenden",
    "it-IT": "Usa il profilo ScalePlus",
  };
  function apply() {
    locale = choice === inherit ? profile : choice;
    const dropdown = document.getElementById("ui-language");
    if (dropdown) {
      dropdown.value = choice;
      const inherited = dropdown.querySelector('option[value="profile"]');
      if (inherited) inherited.textContent = profileLabel[locale];
    }
    document.documentElement.lang = locale;
    document.documentElement.dir = /^(ar|fa|he|ur)(-|$)/i.test(locale) ? "rtl" : "ltr";
    for (const node of document.querySelectorAll("[data-ui-copy]")) {
      node.textContent = text(node.dataset.uiCopy);
    }
    for (const attribute of ["aria-label", "title", "placeholder"]) {
      for (const node of document.querySelectorAll("[data-ui-" + attribute + "]")) {
        node.setAttribute(attribute, text(node.getAttribute("data-ui-" + attribute)));
      }
    }
  }
  function changeLanguage(value) {
    if (value !== inherit && !Object.hasOwn(names, value)) return;
    choice = value;
    try {
      if (choice === inherit) localStorage.removeItem(key);
      else localStorage.setItem(key, choice);
    } catch { /* Keep the in-memory preference. */ }
    apply();
  }
  const picker = document.getElementById("ui-language");
  if (picker) {
    picker.addEventListener("change", () => changeLanguage(picker.value));
  }
  apply();
  window.scaleInterface = {
    text,
    changeLanguage,
    setProfileLanguage(value) {
      profile = Object.hasOwn(names, value) ? value : "en";
      apply();
    },
    options: () => [[inherit, profileLabel[locale]], ...Object.entries(names)],
    selection: () => choice,
  };
})();
