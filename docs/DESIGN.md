# Carnivinion – design guide

How the app looks, feels and speaks, so anything new fits in as if it had always been there. Each rule comes with its reason.

This app is a **sister of Court** (the TSG Rohrbach team app). Both share one way of building screens: the same layers, components, spacing, shapes, states and behaviour. Carnivinion keeps its own **playful night-fairground look** (parchment and night colours, gold trim, bunting, wood, a gothic title type), made cleaner and calmer so it reads like a Court screen in fairground clothes. Someone who knows one app should find their way in the other within seconds.

> **Owner decision 2026-12-16: the app looks exactly like the website.** The web app (`index.html`, its CSS and SVG art) is the design source: sky and fairground backdrop, header with garland and valance, numbered steps, market-tent buttons, striped stalls, the wooden card table, its fonts and colours. Where this guide differs from the website, the website wins; the sections below that still describe a Court-like look are rewritten as each screen is rebuilt. Web art reaches the app through `tools/export_data.js` (`Art.xcassets`), never redrawn by hand.

If this guide and the app disagree, find out which is right, then fix the other in the same change.

---

## 1. Who it is for

Dominion players at the table: one phone lies between the cards and is passed around, mostly in the evening, often without reception. Used once per game night, for a few minutes before and after a game.

- **One glance, one thumb.** The most common action takes two taps and no reading.
- **Nothing to learn.** It behaves like the iPhone apps people already know.
- **Calm.** Not a feed. No noise, no urgency that is not real.
- **For everyone.** Readable without glasses, in bright light and in the dark, in German and in English.

## 2. Personality

- **Playful, but tidy.** The fairground is the costume, Court is the skeleton. Every screen is a clean Court layout (one column, cards, sheets, one primary button); the fairground lives in colour, type, trim and a few moments, never in extra controls or clutter.
- **Where the fairground shows:**
  - everywhere, quietly: parchment / night-navy grounds, gold trim lines, the gothic title type, the red accent, wooden texture only on the primary button;
  - loudly, only in **moments**: the fortune wheel, the can throw, confetti when the kingdom is ready, the podium celebration and the first-run tour. Moments are full-screen overlays (layer 3) and end back in the calm screen.
- **The fairground is the background,** like on the website: sky, hills, windmill, castle, tents and garlands behind every screen, with drifting clouds and birds (still with Reduce Motion). The scene itself never moves, not with the scroll and not between tabs (owner 2026-12-22).
- **No mascot.** Empty states use a simple outline icon instead.
- **Confident, not chatty.** Short labels. A screen that needs a paragraph of explanation gets simplified instead.

## 3. Structure

### The places (tab bar)

| Tab | What it answers |
|---|---|
| **Königreich** (Kingdom) | What do we play tonight? The last boxes are tapped already → the Go medallion → the kingdom on the table. "Mehr" holds picking the cards, the wheel and **Scannen** (a sheet: a shared kingdom by QR, or the cards lying on the table); on the table it leads back to the boxes and the wheel. |
| **Podium** | Who won, who leads? The standings, players and their titles; "Verlauf ▸" below them opens History. |
| **Los!** (Go) | Not a place: the round red medallion in the centre of the bar deals a new kingdom from wherever you are (owner decision 2026-12-17, like DominGen). It is the one floating button the app has. |
| **Optionen** (Options) | My boxes, the game (mode, drawing, rules, podium), cards, friends and pictures, app. Its group buttons hide while scrolling down (owner 2026-12-22). |

Order in the bar: Königreich · Podium · Go · Mehr · Optionen (owner decision 2026-12-18): five equal slots, the Go exactly in the middle. "Mehr" is no page: it opens the Kingdom's choice sheet for the step on screen (scan, wheel, boxes, share, history). At most **five** tabs.

**Verlauf** (History) – what did we play? The games, newest first; a star shows only the favourites. It is no tab: a page of its own under the header, opened from the Podium's "Verlauf ▸" and from "Mehr" on the Königreich, with the ✕ of every sheet back to where it came from; opening a game from it shows the table. New features go **into** a place, as a section, a sub-tab (pills) or a sheet.

### Layers – three, no more

1. **Tab** – lists and overviews. Scrolls, never covers anything.
2. **Sheet** – one thing in detail or one form. Slides over the tab; the tab stays visible behind a dimmed backdrop.
3. **Overlay** – full screen for one visual task (photo, cropper, editor).

A sheet may open one more sheet or an overlay. Needing a fourth level means it is too deep: use a fold inside the sheet.

### Frame

- **Header:** the large iOS navigation title of the tab in the title type, on a thin bunting band. No accounts, so no profile picture.
- **Tab bar:** floats above the bottom edge on phones, shrinks while scrolling down.
- **iPad:** the iOS tab bar / side bar adapts by itself; content in a centred column of at most 1100 pt.

## 4. Layout

- **Phone first:** design at 390 px, check 375 and 320 px, then desktop. Nothing runs off the edge.
- **One column.** Side by side only for small equal things.
- **One left edge, one baseline per row.**
- **Space instead of lines;** 1 px dividers only inside a card or list.
- **Safe areas** respected; floating things measured from the safe edge.
- **Spacing: one scale, `Theme.Space`** – 4 · 8 · 12 · 16 · 24 · 32; page, section and panel gaps use the scale:
  - 4 (`xs`) inside a label: a title and its hint;
  - 8 (`s`) small neighbours: buttons in a row, a section heading and its panel, a panel and its hint;
  - 12 (`m`) inside a panel (row and content padding), between the cards of a list and the parts of a sheet;
  - 16 (`l`) the side margin of every page and sheet;
  - 24 (`xl`) above a section heading; 32 (`xxl`) above a group title and at the end of a page;
  - every tab's content starts under the garland (`garland`, 64).
- **A section is heading → panel,** nothing floating between panels. What everyone must know is one line under the heading; any other explanation waits behind a small ⓘ in its row (`PanelRow(info:)`), or is left out (owner 2026-12-22). The panel's wooden frame sits on the page margin; headings start where the text in the panel starts. Panel rows are at least 56 pt high.

## 5. Colour

One accent, one trim colour, three meanings, the rest parchment and night neutrals. Colours are used by **role** (named colours in `ios/Carnivinion/Resources/Assets.xcassets`), never as a hex value in code. Values come from the web app and are checked for contrast.

| Role | Light (parchment) | Dark (night fair) | Used for |
|---|---|---|---|
| Ground / surface | `#f3ebd7` / `#fbf6e9` | `#1c2240` / `#2a2533` | page / cards and sheets |
| Soft fill | `#efe5cf` | `#352f40` | icon buttons, tags, segmented controls |
| Line | `#ddcca9` | `#463d4e` | borders, dividers |
| Text / secondary | `#2b2118` / `#6b5a47` | `#f1e8d6` / `#bba98e` | |
| **Accent** (text, tint) | `#a8322d` | `#e8746a` | current tab, links, accent text |
| **Accent fill** | `#a8322d` | `#a8322d` | the primary button (white text 6.6 : 1) |
| **Trim** (gold) | `#d6a032` | `#d6a032` | decoration only: bunting, frames, coins, the wheel; dark text `#3a2606` on it |
| Good / on | `#24703f` | `#45a96b` | success, switches on |
| Warning / maybe | `#85590c` | `#d29b3a` | uncertain states |
| Danger | `#b23b33` | `#e5715f` | delete, errors (always with a word or icon, never colour alone, as it is close to the accent) |
| Card types | web `--t-…` colours | same | only the type stripe of a card, never as UI colour |

- **Accent means "this is the action" or "you are here".** One filled primary button per screen.
- **Gold is trim, not action.** Never on a button, never as the only signal.
- **Green, amber, red belong to meaning and danger,** never to decoration or categories.
- **Dark mode is a full citizen** (the night fair): every screen designed and checked in both.
- **Contrast** ≥ 4.5 : 1 for text in both themes (checked for every pair above). Light / dark / "like the system" is the user's choice.

## 6. Type

- **The website's three typefaces,** bundled (SIL OFL, `Resources/Fonts/OFL.txt`):
  - **Alegreya Sans** for everything you read or tap (`Font.text`).
  - **Grenze Gotisch** for titles, signs, the app name and numbers on the fairground (`Font.fair`).
  - **Grenze** for card names on piles and tiles (`Font.card`).
- Sizes: page title 30 pt, section title 20 pt, card title 16 pt, text 15 pt, secondary 13–14 pt, tags 11 pt capitals with wide spacing.
- Changing numbers (costs, scores) use tabular figures.
- **Text size is the user's choice** (iOS Dynamic Type): letters grow, boxes don't. Every layout holds at the largest size at 320 pt: rows may wrap, never clip or overlap. Only the app name, the language chip, the tab names and "Go!" stop growing at a size that fits (`chromeText()`), like Apple's bars; holding a tab or the chip then shows its name large (owner 2026-12-22). The splash is a picture and keeps one size; its version is meant to be quiet, below 4.5 : 1 (owner 2026-12-23).

## 7. Shape and depth

- **Round and soft:** cards 20, inner elements 12, buttons 10, fields 8, sheets 16 on top, pills and avatars fully round.
- **Flat with a hint of craft:** cards have a 1 px line and a very faint warm shadow; a playing card shows its type stripe on the left. Depth only for things that float: tab bar, toast, sheet, the primary button.
- **The primary button** may carry a subtle wood grain and a gold edge; every other control stays flat.
- **Touch targets** ≥ 40 pt (44 where there is room), 8 apart.

## 8. Icons and pictures

- **One icon family:** simple outlines on a 24 pt grid, 1.8 pt stroke, round ends – Court's style. The tab bar uses the web app's own icons (castle, podium, cog), exported from `index.html`; Verlauf, which the web has no tab for, an hourglass in the same ink; the Go medallion carries its word, no icon.
- **Box emblems** (the round coloured coats of arms) stay as they are: they are content, like photos.
- An icon alone needs a screen-reader label and is only used alone for close, edit, delete, share, add. Otherwise icon plus word.
- **Emoji are content, not interface** – never on a button or a tab.
- Photo thumbnails square, 6–12 px corners, tight grid; tap opens the full-screen viewer.

## 9. Components

Use what exists. A new component needs a reason none of these fits.

| Need | Component | Looks like |
|---|---|---|
| Main action of a screen | **Primary button** | the red market tent in Königreich's action bar (`TentButton(primary:)`); in a sheet the red stall (`StallButtonStyle(current: true)`) |
| Any other action | **Stall button** | cream stall with a striped edge (`StallButtonStyle()`); in the action bar the cream tent |
| Small action in a panel row | **Stall button** | the same stall, e.g. "Select all / None", "Open" |
| A menu | **Stall or tent with "▾"** | the label ends in " ▾" ("More ▾", "Deutsch ▾", "Photo ▾") |
| Delete | **Danger stall** | red text, two taps (`StallButtonStyle(danger: true)`) |
| A card, type or filter to pick | **Wooden chip** | light wood, red when chosen (`woodChip(on:)`) – never for an action |
| Many cards to pick | **Card grid** (`PickStage`) | tap picks one, a sideways slide several as in Photos, a hold opens the card; no (i) on the cards (owner 2026-12-23) |
| Action that ends a form | **Wide button** | full width, at the bottom |
| Action without a word | **Icon button** | 40 px circle, soft fill; red variant for delete |
| Choice of 2–4 | **Segmented control** | soft track, chosen segment raised |
| Views inside a tab | **Pills** | row of rounded pills under the title |
| On / off | **Switch** | iPhone style, green when on, label + one help line left |
| Fact about a card | **Tag** | tiny capitals on soft fill, max two per card |
| Something unread | **Badge** | small red pill with a number |
| Section not always needed | **Fold** | title row with chevron, opens in place (`FoldRow`) |
| Detail or form | **Sheet** | section 11 |
| Short confirmation | **Toast** | section 12 |
| A person | **Avatar** | round picture or initial on a colour |

**The card** is the model for every list item: left a small block (date, icon or picture), middle a title and one line of facts in secondary colour, right or below at most one inline action. One tap target for "open". No other controls on a card.

## 10. Screens

- **List:** page title, optional pills, cards under section titles. What needs the user's action first. Long lists grouped by day or month, not paginated.
- **Detail sheet:** title and the key fact on top, the main action right below, the rest in folds in a fixed order. Edit in the title row on the right. Destructive actions at the very bottom.
- **Form:** one column, label above field, full width. Ask only what is needed now; the rest under **"Mehr Optionen"**. Sensible defaults. One wide primary button at the bottom; cancel by closing the sheet. Errors next to their field, in plain words, input kept. A draft that took effort survives closing by accident.
- **Feedback under a form:** at most **one** short status line above the main button (secondary colour, red only for a real problem); details open in a sheet. Prevent errors (sort, disable, pre-fill) instead of warning about them.
- **Settings:** folds of switches and segmented controls; changes apply at once, no "Save".

## 11. Behaviour (iPhone conventions; Android and desktop inherit)

- **Sheets** rise from the bottom on phones, centred from 700 px. Close by ✕, backdrop tap, Back, and pulling down from anywhere once scrolled to the top.
- **Back is one idea:** Back button, left-edge swipe and ✕ all close the top layer.
- **The page behind a layer never moves.**
- **Every gesture has a visible twin** (a button).
- **Destructive actions take two taps:** the button turns into "Wirklich löschen?" for four seconds. No pop-up dialogs, no system `alert` / `confirm`. Sensitive actions ask for password or Face ID again.

## 12. States

Every screen is designed in all of them:

| State | What the user sees |
|---|---|
| Empty | an outline icon, one friendly sentence, and the button to start if there is one |
| Loading | the last known content stays; no full-screen spinner |
| Done | the change visible at once, plus a toast |
| Offline | reading works; actions are kept and sent later, and the app says so |
| Error | one sentence: what happened and what to do; never a code or raw server text |

**Toast:** dark pill, centred, 12 px above the tab bar, one line, gone after a few seconds, never over a button. **Badges** disappear once seen. Haptics sparingly: medium tap for a long press, light tap for switches and expansion tiles, a tick per wheel segment, success / error pattern for results; scrolling, tabs and normal buttons stay silent.

## 13. Motion

150 ms fades, 200 ms finger-following settle, 300 ms sheet arrival, ease out. Motion explains where things come from. Playful motion only in the moments: wheel, can throw, the deal, confetti, podium and the first-run tour. Reduced motion respected: things stand still or only fade.

Small animations are shared (iOS `App/Motion.swift`, owner 2026-12-31); use these before inventing another:

| Animation | Where |
|---|---|
| Stagger (`DealtIn`) | the kingdom's piles land one after another, only right after a deal |
| Arc path (`ArcPath`, `ArcIn`) | a hit can's emblem and a picked card's name fly to their row in a curve |
| Squash and stretch (`PressStyle(bouncy:)`, `WoodSwitch`) | Go, tent buttons and the wooden switch; not cards, rows or small buttons |
| Odometer (`.rolls`) | numbers that change: steppers, score pad, the podium's scores |
| Ring to checkbox (`TickRing`) | everything picked from many: expansions, cards, the Black Market deck |
| Icon swap (`IconSwap`) | a button whose icon changes: music, sort order, lock, star, crown |
| Shake on error (`.shakes`, `model.warn`) | the field to correct, and the toast when something did not work; never for news |
| Directional slides (`.push`) | pages one after another: on comes in from the right, back from the left |
| Smooth height (`FoldRow`, `.smooth`) | rows that open, come or go in place |
| Scale from 0.97 (`.popUp`) | small things that appear over or between others: toast, tie question |
| Velocity spring and rubber banding (`PinchPeek`) | the app's own drags; iOS lists, sheets and pages have both already |

## 14. Words

- German and English, always both, equally complete; German default.
- Informal "du". Short. Name what the user sees, not how it works.
- The same word for the same thing everywhere (glossary: Königreich – kingdom · Box – box (an expansion) · Querformat-Karte – landscape · Spielmodus – game mode · Sammlung – collection · Podium – podium).
- Buttons say what happens ("Speichern", "Absagen"), never "OK".
- Dates read naturally ("Sa 14. Nov", "heute", "morgen"), 24-hour times.
- Errors never blame the user.

## 15. Accessibility

Visible 2 px focus outline · every control has a name · colour is never the only signal · text scales to 130 % without loss · targets ≥ 40 px · reduced motion and system dark mode honoured · sheets announced as dialogs, closing returns focus.

## 16. Do and don't

| Do | Don't |
|---|---|
| Put new things into an existing tab, sheet or fold | Add a tab, a floating button (the Go medallion in the tab bar is the only one) or a second header row |
| Fairground in colour, type, trim and moments | Scenery behind lists, text or buttons; wood or stripes on every control |
| One filled accent button per screen | Two primary buttons side by side |
| Reuse a component from section 9 | Invent a new card or button for one screen |
| Prevent mistakes (sort, disable, pre-fill) | Pile warning boxes under a form |
| Empty state with icon and next step | A blank area or a lone "Keine Daten" |
| Confirm with a toast | A dialog that says "Gespeichert" |
| Design light + dark, German + English together | Add dark mode or English later |
| Role colours | Hex values or new shades in code |
| Labels of two or three words | A paragraph explaining a control |

## 17. Before a new screen is done

1. Clear within two seconds what it is for and what to tap?
2. Lives in one of the places, at one of the three levels?
3. Only components from section 9?
4. Edges and baselines line up?
5. Right in light and dark, German and English?
6. Holds at 320 px and the largest text size?
7. Empty, loading, offline and error states designed?
8. Every layer closes by ✕, Back, pull down and edge swipe?
9. Every action reachable without a gesture, and by keyboard on a computer?
10. Looked at on a real iPhone, not only in the test browser?
11. Would a Court user find their way, and does it still feel like the fair?
