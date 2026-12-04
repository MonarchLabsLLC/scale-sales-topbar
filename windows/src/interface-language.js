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
    "Language": "Langue"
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
    "Open dashboard": "Abrir el panel",
    "Open Scale Sales when I log in": "Abrir Scale Sales al iniciar sesión",
    "Open Scale Sales when I sign in to my computer": "Abrir Scale Sales al iniciar sesión en el equipo",
    "Account": "Cuenta",
    "Quit": "Salir",
    "Language of the interface": "Idioma de la interfaz",
    "Settings": "Ajustes",
    "Preferences": "Preferencias",
    "General": "General",
    "Language": "Idioma"
  },
  "de-DE": {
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
    "Language": "Sprache"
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
    "Open dashboard": "Apri la dashboard",
    "Open Scale Sales when I log in": "Apri Scale Sales all’accesso",
    "Open Scale Sales when I sign in to my computer": "Apri Scale Sales all’accesso al computer",
    "Account": "Account",
    "Quit": "Esci",
    "Language of the interface": "Lingua dell’interfaccia",
    "Settings": "Impostazioni",
    "Preferences": "Preferenze",
    "General": "Generali",
    "Language": "Lingua"
  }
};
  const key = "scale.sales.interfaceLanguage";
  let locale = "en";
  try {
    const saved = localStorage.getItem(key);
    if (Object.hasOwn(names, saved)) locale = saved;
  } catch { /* English or the current in-memory preference remains available. */ }
  const text = english => catalog[locale]?.[english] ?? english;
  function apply() {
    document.documentElement.lang = locale;
    document.documentElement.dir = /^(ar|fa|he|ur)(-|$)/i.test(locale) ? "rtl" : "ltr";
    for (const node of document.querySelectorAll("[data-ui-copy]")) {
      node.textContent = text(node.dataset.uiCopy);
    }
    for (const attribute of ["aria-label", "title"]) {
      for (const node of document.querySelectorAll("[data-ui-" + attribute + "]")) {
        node.setAttribute(attribute, text(node.getAttribute("data-ui-" + attribute)));
      }
    }
  }
  function changeLanguage(value) {
    if (!Object.hasOwn(names, value)) return;
    locale = value;
    try { localStorage.setItem(key, locale); } catch { /* Keep the in-memory preference. */ }
    apply();
  }
  const picker = document.getElementById("ui-language");
  if (picker) {
    picker.value = locale;
    picker.addEventListener("change", () => changeLanguage(picker.value));
  }
  apply();
  window.scaleInterface = { text, changeLanguage, names, locale: () => locale };
})();
