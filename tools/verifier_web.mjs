// Ouvre la version web comme un iPhone 14 (écran tactile), touche quelques boutons et fait des captures.
// node tools/verifier_web.mjs [adresse]   (Playwright installé dans ~/.local/opt/playwright)
import { createRequire } from "node:module";
import os from "node:os";
const require = createRequire(os.homedir() + "/.local/opt/playwright/");
const { chromium, devices } = require("playwright");

const url = process.argv[2] ?? "http://127.0.0.1:8095/";
const browser = await chromium.launch();
const { defaultBrowserType, ...iphone } = devices["iPhone 14"];
const page = await browser.newPage(iphone);
const errors = [];
page.on("console", (m) => { if (m.type() === "error") errors.push(m.text()); });
page.on("pageerror", (e) => errors.push(String(e)));

const wait = (ms) => page.waitForTimeout(ms);
const tap = async (x, y) => { await page.touchscreen.tap(x, y); await wait(400); };

await page.goto(url);
await wait(8000); // chargement du moteur
await page.screenshot({ path: "screenshots/web_menu.png" });
await tap(195, 329); // Forger (sur le web, pas de bouton Quitter)
await tap(195, 82); // Épée en fer
// Chauffe : doigt maintenu 1,5 s sur la zone de jeu (le soufflet).
await page.mouse.move(195, 400);
await page.mouse.down();
await wait(1500);
await page.screenshot({ path: "screenshots/web_forge.png" });
await page.mouse.up();
// Donjon : menu > Donjons > Mine abandonnée > ATTAQUE puis Roulade
await page.goto(url);
await wait(8000);
await tap(195, 387); // Donjons
await tap(195, 180); // Mine abandonnée
await tap(270, 579); // ATTAQUE
await tap(85, 579); // Roulade
await page.screenshot({ path: "screenshots/web_donjon.png" });
await browser.close();
console.log(errors.length ? "Erreurs :\n" + errors.join("\n") : "Aucune erreur dans la console du navigateur");
