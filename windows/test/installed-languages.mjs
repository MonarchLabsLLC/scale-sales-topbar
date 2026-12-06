import assert from "node:assert/strict";
import { mkdtemp, readFile, rm } from "node:fs/promises";
import { tmpdir } from "node:os";
import path from "node:path";
import { _electron as electron } from "playwright-core";

const executablePath = process.argv[2];
assert.ok(executablePath, "Pass the installed application executable");
const catalog = JSON.parse(await readFile(
  new URL("../../Sources/ScaleSalesTopbar/Resources/sales-messages.json", import.meta.url),
  "utf8",
));
const profile = await mkdtemp(path.join(tmpdir(), "scale-sales-language-"));
const launch = () => electron.launch({ executablePath, args: [`--user-data-dir=${profile}`] });

async function checkLanguage(page, locale, selection) {
  const expectedButton = catalog[locale]?.["Sign in to Scale.gg"] ?? "Sign in to Scale.gg";
  await page.getByRole("button", { name: expectedButton, exact: true }).waitFor();
  assert.equal(await page.locator("html").getAttribute("lang"), locale);
  assert.equal(await page.locator("#ui-language").inputValue(), selection);
}

let app;
try {
  app = await launch();
  let page = await app.firstWindow();
  for (const locale of ["en", "fr-FR", "es-ES", "de-DE", "it-IT"]) {
    await page.locator("#ui-language").selectOption(locale);
    await checkLanguage(page, locale, locale);
  }
  await app.close();
  app = await launch();
  page = await app.firstWindow();
  await checkLanguage(page, "it-IT", "it-IT");
  await page.locator("#ui-language").selectOption("profile");
  await checkLanguage(page, "en", "profile");
  console.log("Installed app passed five languages, restart persistence and signed-out profile fallback.");
} finally {
  await app?.close();
  await rm(profile, { recursive: true, force: true, maxRetries: 3, retryDelay: 250 });
}
