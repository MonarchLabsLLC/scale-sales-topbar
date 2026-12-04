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
    for (const attribute of ["aria-label", "title"]) {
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
