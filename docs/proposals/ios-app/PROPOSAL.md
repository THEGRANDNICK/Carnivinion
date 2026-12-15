# Native iOS app – setup proposal

Status: **decided 2026-12-13**, work tracked in GitHub issues.

**Owner's answers:** D1 build on Windows + GitHub Actions macOS runners; Apple and Google developer accounts exist. D2 changed on 2026-12-15: keep the playful fairground look across the app, made cleaner and built on Court's structure (see docs/DESIGN.md). D3 German and English only. D4 iOS 17. D5 no mascot; accent red, four tabs as today. D6 first a rough version with all four tabs, then each tab built out step by step.

## Goal

Carnivinion becomes a native iPhone (and iPad) app written in Swift, with everything the web app does today, and feels at home on iOS. The web app keeps running while the app is built.

## What the web app does today (inventory)

Source: `index.html` (one file, ~4,250 lines: ~800 lines CSS, one 1.27 MB data line, ~3,400 lines JS), `sw.js` (offline cache v37), `manifest.webmanifest`, `privacy.html`. Live at https://carnivinion.duckdns.org/.

**Data (line 828, `const DATA`)** – from dominiontabs (MIT) and extra-recommended-sets (MIT):

| Key | Count | Content |
|---|---|---|
| `cards` | 813 | per card: names `n` and texts `d`, `x` in 7 languages, types `t`, cost `c`, … |
| `boxes` | 18 | box id, localised names, editions (`e`: 1st/2nd ed. card lists) |
| `groups` | 32 | card piles that belong together |
| `types` / `typesL` | 61 / 6 | card types and landscape types |
| `official` | 269 | recommended kingdoms (`n` name, `s` supply, `l` landscapes) |

UI strings: English + German inline (line ~875), French, Spanish, Italian, Dutch, Czech in `TRANSL` (line 831). **7 languages today.**

**Places (tab bar):** Königreich · Podium · Scannen · Optionen.

**Features by place**

1. **First run** – language picker (7), guided tour, "which boxes do you own" (18 boxes, editions 1 / 2 / both), player count.
2. **Königreich** – three steps:
   - *Anzahl*: fortune wheel picks how many boxes (min/max), or choose by hand.
   - *Boxen*: box-throwing (can pyramids) picks which boxes, weighted towards unseen cards.
   - *Karten*: the kingdom on a "table" (or list): 10 supply cards + landscapes, sort by cost/name/box, lock a card, replace a card, block a card, card detail sheet with texts and photo, setup notes (Colony/Platinum, Shelters, extra piles), result entry, share.
   - 15 game modes (Normal, Schlachtfeld, Punktejagd, Geldregen, Nachtmarkt, Schildwall, Landschaftsfest, Pfennigmarkt, Königshof, Friedensmarkt, Verflucht, Silberlöffel, Goldenes Zeitalter, Harte Zeiten, Empfohlen, Gauklerchaos, Eigene Typen).
   - Kingdom rules: +Buy, village, trashing, draw, mixed costs; no attacks / add a reaction; no repeats until every card was played; max landscapes; Colony/Shelter rule.
   - Quick mode (skip wheel and boxes), keep screen awake, fair music (synthesised flute/drone/drum via WebAudio) and sounds, confetti.
3. **Podium** – history (open, enter result, favourite, delete), favourites, podium of players, 20 achievements with profiles, leader change moment, "who won last".
4. **Scannen** – QR scanner (shared kingdom or score code), "scan the table" card recognition with Tesseract OCR (live or photo).
5. **Optionen** – collection, promos, own custom cards, game settings above, card catalogue and search, blocked cards, recommended kingdoms, rulebooks (imported PDFs), images and rules import (zip/jpg/pdf named after cards, icons, covers, setup), backup as .zip, friends sync via the user's own GitHub repo + token (sync code as QR), language, sounds, volume, theme (auto/light/dark), tour again.
6. **Sharing** – kingdom as link / QR (compact bit encoding, `encodeK`/`kingdomBits`), score codes.
7. **Storage** – localStorage (settings, history, players) and IndexedDB (photos, rulebooks). No server, no accounts, no tracking.

## Proposed setup

### Where the code lives

One repository, the web app stays exactly where it is (GitHub Pages / duckdns keep serving the root). The iOS app gets its own folder:

```
Carnivinion/
├─ index.html, sw.js, …            web app, unchanged
├─ CLAUDE.md                       working rules (from the Court template)
├─ docs/
│  ├─ DESIGN.md                    design guide (from the Court template)
│  └─ proposals/ios-app/PROPOSAL.md
├─ tools/
│  └─ export_data.js               reads DATA + strings out of index.html → ios/…/Resources
├─ ios/
│  ├─ project.yml                  XcodeGen spec (the .xcodeproj is generated, not committed)
│  ├─ Carnivinion/
│  │  ├─ App/                      CarnivinionApp.swift, root TabView, theme tokens
│  │  ├─ Model/                    Card, Box, Kingdom, Game, Player (Codable)
│  │  ├─ Engine/                   randomizer: pools, modes, rules, draw, replace, seen-rotation, share codes
│  │  ├─ Features/
│  │  │  ├─ Onboarding/  Kingdom/ (Wheel, Boxes, Table)  Podium/  Scan/  Settings/
│  │  ├─ Services/                 Storage, Photos, Import, Sync (GitHub), Audio, OCR, QR
│  │  └─ Resources/                cards.json, Localizable.xcstrings, Assets.xcassets, sounds
│  └─ CarnivinionTests/            engine tests (Swift Testing)
└─ .github/workflows/ios.yml       build + test on a macOS runner
```

Why this shape:
- **The web app is the data source.** `tools/export_data.js` (Node, runs on Windows) writes the same card data and strings the website uses into the app, so cards are fixed once and both stay in step.
- **XcodeGen instead of a committed `.xcodeproj`:** the project file is generated from a short readable YAML, so it can be edited on Windows without breaking the binary-like `project.pbxproj`, and there are never merge conflicts in it.
- **Engine apart from UI:** the randomizer is pure Swift with no SwiftUI, so it is fully tested by `xcodebuild test` and is checked against the web app's results.

### Stack (Apple frameworks first, least code)

| Web today | iOS |
|---|---|
| HTML/CSS/JS | SwiftUI, iOS 17+ deployment target (D4), built with Xcode 26 (App Store needs the iOS 26 SDK since 28 Apr 2026) |
| localStorage / IndexedDB | JSON files in Application Support; photos and PDFs as files |
| Tesseract OCR | Vision `VNRecognizeTextRequest` (on device, no download) |
| jsQR / qrcodejs | VisionKit `DataScannerViewController` / Core Image QR generator |
| JSZip | ZIPFoundation (Swift package, MIT) – only external dependency |
| PDF rulebooks | PDFKit |
| WebAudio synth music | AVAudioEngine, or the tunes rendered once to audio files (simpler) |
| Wake lock | `UIApplication.isIdleTimerDisabled` |
| Share link / QR | `ShareLink` with the **same** code as the web, so app and web read each other's links |
| GitHub sync, token | URLSession; token in the Keychain |
| Strings | String Catalog (`Localizable.xcstrings`) |

### Building without a Mac (Nick works on Windows)

Swift for iOS can only be compiled, run in the simulator, signed and uploaded on macOS. Options:

| Option | Cost | Good for | Limits |
|---|---|---|---|
| **A. GitHub Actions macOS runner** | free (repo is public) | build + tests on every push, from Windows | no simulator to look at; upload to TestFlight needs signing secrets in GitHub |
| B. Xcode Cloud | 25 h/month included in the Apple Developer Program (99 USD/year) | TestFlight builds straight to the iPhone | workflow is set up once in Xcode on a Mac |
| C. Rented cloud Mac (e.g. MacinCloud, AWS EC2 Mac) | ~25–50 USD/month or per hour | full Xcode, simulator, screenshots | remote desktop, extra cost |
| D. Own Mac (a used Mac mini M1 is enough) | one-off | everything, fastest loop | hardware |

**Recommendation:** A from the start (free, catches every compile error), plus the Apple Developer Program and TestFlight to look at it on Nick's iPhone; add B, C or D only when the UI phase needs a simulator. Testing on a real iPhone needs the developer account in any case.

## Open decisions for the owner

- **D1 – How do you build?** A (GitHub Actions) / B (Xcode Cloud) / C (cloud Mac) / D (own Mac), and do you already have, or want, the Apple Developer Program (99 USD/year)?
- **D2 – Which look?** The Court DESIGN.md asks for a quiet white/navy surface, Figtree and one accent. Carnivinion today is the opposite: a night fairground with tents, bunting, wood buttons, Georgia-style titles, wheel and can-throwing. Options: (a) keep the fairground look and write it into DESIGN.md as this app's personality, keeping Court's structure rules (layers, sheets, states, words, accessibility); (b) Court's clean look with the fairground only in the mascot and the wheel/box moments; (c) fully Court. *Recommended: (b)* – it fits the sister-app rule and keeps what makes the app fun.
- **D3 – Languages.** The template says German + English. The web app has 7 (EN, DE, FR, ES, IT, NL, CS). Keep all 7 (strings already exist) or ship DE + EN first? *Recommended: all 7, the export script brings them for free; DE + EN are the ones checked by hand.*
- **D4 – Minimum iOS.** iOS 17 (covers iPhone XS and newer, modern SwiftUI) or iOS 26 only (newest APIs, fewer phones). *Recommended: iOS 17.*
- **D5 – Accent, mascot, tabs** (DESIGN.md placeholders). Proposal: accent the existing red `#A8322D` (dark mode lighter variant to be picked); mascot the raven that already sits on the table; tabs as today: Königreich · Podium · Scannen · Optionen.
- **D6 – Scope of version 1.** Everything at once, or first release = Königreich + Podium + Optionen, then Scannen (OCR), friends sync and image import? *Recommended: phased, see milestones.*

## Draft milestones and issues

- **1 · Foundation** – Add CLAUDE.md and docs/DESIGN.md · Export card data and strings for the app · Create the iOS project skeleton with XcodeGen · Build and test the app on GitHub Actions
- **2 · Randomizer engine** – Port the kingdom draw with modes and rules · Port share codes so app and web read each other's links · Test the engine against the web app's results
- **3 · Play** – First run (language, boxes, players) · Wheel and box draw · Kingdom table, card sheet, lock/replace/block · Settings
- **4 · Podium** – History, results, favourites, podium, achievements
- **5 · Scan & import** – QR scan, table scan with Vision, image/rulebook import and backup, GitHub sync
- **6 · Release** – App icon and store texts (DE/EN), privacy text for the App Store, TestFlight, App Store review

Legal note for the store: the app stays an unofficial fan project; App Store review is stricter than the web about third-party trademarks ("Dominion" in name, description, keywords), so the store texts are checked in milestone 6.
