# Mot de Passe sur iPhone (appli native)

Une coque [Capacitor](https://capacitorjs.com) autour du jeu : le même jeu, installé comme une vraie appli iPhone (TestFlight), sans Safari.
Le jeu à la racine du dépôt reste la seule source. `npm run sync` le recopie dans `www/`, puis dans le projet Xcode (`ios/`).

Ce que la coque ajoute, sans toucher au jeu :
- écran qui reste allumé pendant la partie (`navigator.wakeLock` relayé à iOS, `JeuViewController` dans `AppDelegate.swift`) ;
- portrait seul, iPhone seul, thème sombre, barre d'état claire, écran de lancement noir (#030405) ;
- icône 1024 px tirée de `icons/icon-512.png` (`python3 outils/icone-ios.py`).

Version affichée : `VERSION` (ex. 1.0). Numéro de build : numéro du run du workflow TestFlight.

## Compilation et TestFlight

- `.github/workflows/appli-ios.yml` : compile sans signer à chaque PR (vérification).
- `.github/workflows/testflight.yml` : compile, signe (signature gérée par Apple) et envoie sur TestFlight à chaque modif sur `main`, ou à la main depuis l'onglet Actions.
  Il lui faut 4 secrets (Settings › Secrets and variables › Actions) : `APPLE_TEAM_ID`, `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8`. Tant qu'ils manquent, il ne fait rien.

Chez Apple : App ID `fr.shopatat.motdepasse`, et une appli créée dans App Store Connect avec cet identifiant.

## À la main, sur un Mac

```sh
cd appli-ios
npm ci
npm run sync
npx cap open ios
```

## Contrôle au simulateur

`.github/workflows/diag-ios.yml` lance l'appli dans un simulateur iPhone à chaque PR, joue un début de partie tout seul (`outils/diag-parcours.js`) et vérifie que les sons arrivent et partent, que l'écran allumé est actif et qu'il n'y a pas d'erreur JavaScript. Les lignes `DIAG` sont dans les annotations du run.

Attention : le `SceneDelegate` de Capacitor crée lui-même le contrôleur de la page, c'est là qu'il faut nommer `JeuViewController` (le storyboard est ignoré).
