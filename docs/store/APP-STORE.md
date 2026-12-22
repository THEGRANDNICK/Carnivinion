# App Store page – Carnivinion

Everything to paste into App Store Connect (#37). German is the primary language, English the second. Submitting is the owner's.

Limits: name 30, subtitle 30, promotional text 170, keywords 100 characters (comma-separated, no spaces needed), description 4000.

## Deutsch (Primärsprache)

**Name:** Carnivinion

**Untertitel:** Königreiche für Dominion

**Werbetext:** Dreh das Glücksrad, wirf die Dosen und leg dein nächstes Dominion-Königreich auf den Tisch – mit Podium, Verlauf und Widget.

**Schlüsselwörter:** dominion,randomizer,königreich,kartenspiel,deckbau,brettspiel,zufall,spieleabend,karten,erweiterung

**Beschreibung:**

Carnivinion ist ein Jahrmarkt für eure Dominion-Abende: Es stellt euch das Königreich zusammen, damit ihr gleich losspielen könnt.

DREHEN, WERFEN, SPIELEN
• Das Glücksrad sagt, mit wie vielen Erweiterungen ihr spielt, beim Dosenwerfen fallen die Erweiterungen.
• Oder tippt eure Erweiterungen selbst an und drückt „Los!“.
• Zehn Königreichkarten, Landschaften und alles, was dazugehört, liegen auf dem Tisch: Vorrat, Tableaus, Marker und das Startdeck.
• Eine Karte behalten, ersetzen oder sperren – ein Tipp genügt.

SPIELMODI UND REGELN
• Von „Normal“ bis „Gauklerchaos“: Spielmodi für jede Runde.
• Regeln wie +Kauf, Dorf oder Entsorgen im Königreich, keine Angriffe, Kolonie und Unterschlupf.
• Empfohlene Königreiche aus den Spielanleitungen.

PODIUM UND VERLAUF
• Tragt ein, wer gewonnen hat – das Podium zeigt, wer vorne liegt, mit 20 Titeln.
• Jedes Spiel landet im Verlauf, Lieblingskönigreiche markiert ihr mit einem Stern.
• Mit Freunden teilen: Ergebnisse über eure eigene GitHub-Datei, Königreiche per QR-Code und Link.

FÜR DEN TISCH
• Karten auf dem Tisch abscannen, QR-Codes der Website lesen.
• Eigene Karten, eigene Fotos von Karten und Boxen.
• Widgets: das Podium und eine Karte deiner Wahl oder eine zufällige.
• „Neues Königreich“ per Siri und Kurzbefehl.
• Funktioniert ohne Internet, sammelt keine Daten.

Carnivinion ist ein inoffizielles Fanprojekt und steht in keiner Verbindung zu Rio Grande Games, ASS Altenburger oder Donald X. Vaccarino. Dominion ist eine Marke ihrer jeweiligen Inhaber. Für Carnivinion braucht ihr das Kartenspiel Dominion.

## English

**Name:** Carnivinion

**Subtitle:** Kingdoms for Dominion

**Promotional text:** Spin the wheel, knock down the cans and put your next Dominion kingdom on the table – with a podium, history and widgets.

**Keywords:** dominion,randomizer,kingdom,card game,deckbuilder,board game,random,game night,cards,expansion

**Description:**

Carnivinion is a fairground for your Dominion nights: it sets up the kingdom so you can start playing right away.

SPIN, THROW, PLAY
• The wheel of fortune decides how many expansions you play, the can toss knocks them down.
• Or tap your expansions yourself and press "Go!".
• Ten kingdom cards, landscapes and everything that comes with them on the table: supply, mats, tokens and the starting deck.
• Keep, replace or block a card with one tap.

GAME MODES AND RULES
• From "Normal" to "Jester's chaos": a game mode for every round.
• Rules like +Buy, a village or trashing in the kingdom, no attacks, Colony and Shelters.
• Recommended kingdoms from the rulebooks.

PODIUM AND HISTORY
• Enter who won – the podium shows who leads, with 20 titles.
• Every game goes into the history; star your favourite kingdoms.
• Share with friends: results through your own GitHub file, kingdoms as QR code and link.

AT THE TABLE
• Scan the cards on the table, read the website's QR codes.
• Your own cards, your own photos of cards and boxes.
• Widgets: the podium, and a card of your choice or a random one.
• "New kingdom" with Siri and Shortcuts.
• Works offline, collects no data.

Carnivinion is an unofficial fan project and is not affiliated with Rio Grande Games, ASS Altenburger or Donald X. Vaccarino. Dominion is a trademark of its respective owners. You need the Dominion card game to use Carnivinion.

## Other fields

| Field | Value |
|---|---|
| Category | Primary: Entertainment · Secondary: Utilities (Board games is a Games subcategory and would make it a game, which it is not) |
| Age rating | 4+ (all answers "None") |
| Price | Free |
| Support URL | the GitHub Pages site of the web app |
| Privacy policy URL | required even with no data: a short page "Carnivinion collects no data. Friends sync talks only to the GitHub repository you enter." on the same site |
| Copyright | 2026 Nicolas Vogt |

## App Privacy (App Store Connect › App Privacy)

"Data Not Collected". Matches `ios/Carnivinion/Resources/PrivacyInfo.xcprivacy` (no tracking, no collected data types, no required-reason APIs; checked 2026-12-18: no UserDefaults, no file timestamps, no uptime APIs in the app or widget). The friends sync sends results only to the GitHub repository the user enters, with their own token; that is not collection by the developer.

## Review notes (paste into "Notes" for App Review)

Carnivinion is a companion app for the physical card game Dominion: it picks which cards to play with. It contains no card artwork from the game; card names and rules text come from the open dominiontabs project (MIT). Emblems are original drawings. Friends sync is optional and needs the user's own GitHub repository and token; everything else works without an account and offline.

## Wording check (guideline 5.2 Intellectual Property)

- "Dominion" appears only as the game the app is for ("for Dominion", "Kingdoms for Dominion"), never as the app's name or in its icon.
- The disclaimer sits at the end of the description and in the app's credits (Optionen › App).
- No official artwork, logo or box picture ships with the app; players may import their own photos.
- Risk: App Review may still ask for permission from the rights holder. If so, the fallback is the subtitle "Kartenspiel-Randomizer" and the keyword field without "dominion".

## Screenshots

Required: 6.9" iPhone (1320 × 2868 or 1290 × 2796). The CI screenshots of the iPhone 17 simulator are 1206 × 2622 and do not fit; take them with the "Store screenshots" workflow (`store-screens.yml`, by hand), which runs the iPhone 17 Pro Max and the 13" iPad in German and English. Suggested set, German first:

1. The expansion grid with three ticked (frosted tiles)
2. The wheel of fortune
3. The kingdom on the table
4. A card sheet
5. The Podium with results
6. The widgets on the home screen

Each set in German and English. iPad screenshots only if the iPad build is offered (it is: TARGETED_DEVICE_FAMILY 1,2), 13" at 2064 × 2752.
