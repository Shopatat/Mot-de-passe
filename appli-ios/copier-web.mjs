// Copie le jeu (racine du dépôt) dans www/, que Capacitor embarque dans l'appli iPhone.
// Le jeu en ligne reste la seule source : on ne modifie rien ici, on recopie.
import { cpSync, rmSync, mkdirSync } from "node:fs";

const racine = new URL("../", import.meta.url);
const www = new URL("./www/", import.meta.url);
const aCopier = ["index.html", "manifest.json", "sw.js", "fonts", "icons", "sounds"];

rmSync(www, { recursive: true, force: true });
mkdirSync(www);
for (const nom of aCopier) cpSync(new URL(nom, racine), new URL(nom, www), { recursive: true });
console.log("Jeu copié dans www/ :", aCopier.join(", "));
