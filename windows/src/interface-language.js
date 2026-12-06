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
  let catalog = {};
  const key = "scale.sales.interfaceLanguage";
  const inherit = "profile";
  let choice = inherit;
  let profile = "en";
  let locale = "en";
  try {
    const saved = localStorage.getItem(key);
    if (Object.hasOwn(names, saved)) choice = saved;
  } catch { /* English or the current in-memory preference remains available. */ }
  const text = (english, values = {}) => {
    if (typeof english !== "string") return english ?? "";
    const message = catalog[locale]?.[english] ?? english;
    return message.replace(/\{(\w+)\}/g, (original, key) => Object.hasOwn(values, key) ? values[key] : original);
  };
  let checkedSavedPreference = false;
  function apply() {
    locale = choice === inherit ? profile : choice;
    const dropdown = document.getElementById("ui-language");
    if (dropdown) {
      dropdown.value = choice;
      const inherited = dropdown.querySelector('option[value="profile"]');
      if (inherited) inherited.textContent = text("Use ScalePlus profile");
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
    window.scale.setSettings({ interfaceLanguage: value });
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
    setCatalog(messages) { catalog = messages; },
    changeLanguage,
    setProfileLanguage(value, savedChoice) {
      if (savedChoice === inherit || Object.hasOwn(names, savedChoice)) {
        choice = savedChoice;
      } else if (!checkedSavedPreference && choice !== inherit) {
        window.scale.setSettings({ interfaceLanguage: choice });
      }
      checkedSavedPreference = true;
      profile = Object.hasOwn(names, value) ? value : "en";
      apply();
    },
    options: () => [[inherit, text("Use ScalePlus profile")], ...Object.entries(names)],
    selection: () => choice,
  };
})();
