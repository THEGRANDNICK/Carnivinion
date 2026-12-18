# Design and UX review of the iOS app – 2026-12-18

Two independent reviewers (design against docs/DESIGN.md, UX walk-through of the player's jobs) looked at all 48 CI screenshots of main and the SwiftUI code. Their findings (D = design, U = UX) were merged and each one got a verdict. Standing owner decisions (DominGen-simple, fairground style, tabs, one Go, red #A8322D, German + English) were not reopened.

## Agreed: fix now

| # | Item | From | Severity |
|---|---|---|---|
| F1 | Card text loses its line breaks ("+2 CardsWhen another player…"): `Lang.plain` drops the `<line>` tag. Turn it into a paragraph break; unit test on Moat. | D4, U1 | must |
| F2 | The floating action bar (Result, More, Skip, Spin) covers the last cards, box tiles and the wheel sign. Content scrolls clear of it on every stage, portrait and landscape. **Done for cards and tiles:** checked scrolled to the end on the table, the box grid and the wheel, upright and sideways; they already clear the bar. | D1, U7 | must |
| F3 | First launch shows only Dominion with no way to find the other boxes. Add a "My boxes ▸" stall under the box grid that opens Options › Collection; when only one box is owned it starts ticked so Go works at once. | D19, U3 | must |
| F4 | Every re-roll adds a game nobody played to History. Re-dealing replaces the current entry while it has no result, is not a favourite and was never started. | U2 | must |
| F5 | Result sheet: Save stays disabled until it is valid (2+ players, a winner) with one status line instead of a far-away toast; chosen players look chosen (current stall); the winner's crown is filled and VoiceOver says "Winner: Ann" with the selected trait. | D5, U8, U10 | must |
| F6 | One word per idea in the app texts: German "Optionen" (not "Einstellungen", which stays only for the iPhone Settings app); More-menu item "Glücksrad / Wheel of fortune" instead of "Zufall / Random"; one name for the can toss; English "No result" instead of the second "Skip"; one favourite term and one empty-state text. Changed in index.html, exported. | U5, U6, U11, U17 | should |
| F7 | "Skip" on the wheel and can toss is a plain tent, not a second red button. | D10 | should |
| F8 | History dates read naturally in 24 h ("today 15:37", "Fri 18 Dec 15:37"). | D8, U18 | should |
| F9 | History: bulk "Delete games without result" moves to the end of the list next to "Delete entire history"; delete arms for 4 s and asks "Really delete?"; each card is one VoiceOver element with its actions. | D7, U12, U13 | should |
| F10 | Podium before anyone is ranked: one friendly sentence instead of pale ghost blocks; table headers in one style and title case. | D11, D12, U9 | should |
| F11 | Options › Collection: every row has the same layout (name and switch on one line, edition picker under it only where a box has editions); the picker has the VoiceOver label "Edition, ‹box›". | D3, U15 | should |
| F12 | VoiceOver: the lock says which card ("Moat: keep"); the music button says on or off. | U10, D16 | should |
| F13 | Inactive tab labels and the music icon get enough contrast (muted ink, not pale gold/grey). | D15, D16 | should |

## Agreed: later (needs the owner or is bigger)

- The wheel sign half hidden behind the action bar at rest (F2): fitting it needs a smaller wheel, which reverses the bigger-wheel choice; owner's call.
- Compact table cards, three per row, type as a stripe instead of a full tint (D13): changes the look of the main screen; owner's call.
- Scenery showing through tiles and headings (D2) and a fade under the bunting (D14): needs a visual pass on device.
- Screenshot runs in German, dark mode, iPhone SE and the largest text size (D6, U25): CI time; worth an issue.
- A page title on every tab (D9); Scan also from Podium and Friends (U14); one Players stepper (U16); inline rename instead of an alert (U19); the logo tap leaving the table (U20); only locked padlocks shown (U21); Friends setup leading with "Join" (U24); a shared sheet close button (D17); tour, card-sheet and box-sheet polish (D20–D23, U22, U23).

## Kept on purpose

The round Go in the centre that deals from the remembered boxes; the result flow and score pad; two-tap delete that protects favourites; empty states with icon and sentence; Dynamic Type via `relativeTo:` and Reduce Motion; game-mode cards with the rest under "More options"; the fairground look.
