const test = require("node:test");
const assert = require("node:assert/strict");
const messages = require("../../Sources/ScaleSalesTopbar/Resources/sales-messages.json");

test("both desktop clients ship complete regional catalogs with matching placeholders", () => {
  assert.deepEqual(Object.keys(messages).sort(), ["de-DE", "es-ES", "fr-FR", "it-IT"]);
  const keys = Object.keys(messages["fr-FR"]).sort();
  const tokens = value => [...value.matchAll(/\{\w+\}/g)].map(match => match[0]).sort();
  for (const [locale, catalog] of Object.entries(messages)) {
    assert.deepEqual(Object.keys(catalog).sort(), keys, locale);
    for (const [source, translated] of Object.entries(catalog)) {
      assert.ok(translated.trim(), source);
      assert.deepEqual(tokens(source), tokens(translated), source);
      for (const brand of ["Groove.cm", "Scale.gg", "GrooveSell", "ScalePay", "ScalePlus"]) {
        if (source.includes(brand)) assert.ok(translated.includes(brand), locale + " " + source);
      }
    }
  }
});
