# Changelog

The iOS app's releases, newest first. Each entry says what changed and what only a real device can show.

## Unreleased

### New
- **Finishing touches to the motion:** the toast and the field to correct shake when something did not work, "Describe a game" slides on and back in its direction, rows in Optionen and in the result sheet unroll, the toast grows in slightly, and an enlarged card resists past four times and springs back at the fingers' speed (#161). Device check: enlarge a card as far as it goes, let go while moving and while resting.
- **Livelier app:** a dealt kingdom's piles land one after another, picked cards and hit cans fly to their row in a curve, Go and the switches are springy, numbers roll to their new value, the ring on an expansion or a picked card fills and draws its tick, and icons such as the lock, the star and the music blur into each other (#159). With Reduce Motion nothing moves. Device check: Go several times in a row with card pictures loaded (does the landing stay smooth?), hold Go, slide over several cards in the picker, flip switches, then all of it with Reduce Motion on.
- **Look closer at a card:** two fingers on the picture in a card's sheet lift it off, up to four times as large and following the fingers; it springs back when you let go (#155). The website too. Device check: how it feels, on a single card and on a pile, and that swiping to the next card and pulling the sheet down still work.
- **Describe a game:** say what you would like ("a lot of interaction like Masquerade, attacks but nice reactions") in the search bar above the expansions or under "More", in German or English. The app asks how many expansions and which ones, then finds ten cards that fit, with what each one does and which go well together (#152). Works offline; the website too. Device check: type a few wishes of your own, also with the largest text size.
- **Boxes for own cards:** every own card goes into "My cards", the fan cards or a box with a name of your own, switched on and off like an expansion. "New card" now asks where it comes from: made in the app, or designed in one of the two card generators and brought in as files; with the new generator's "Editable files" the name, cost, types and text are filled in (#146). The website too. Device check: export a card in both generators, pick the files (also a .zip) on the iPhone.
- **Fan cards:** the box is in the collection, with Archivist (Fan) by rinkworks; off until switched on. Fan and own boxes stand below the printed expansions, apart from them.
- **Invite friends by link:** "Send invite" under the sync QR code sends a link (WhatsApp, Messages …). The friend taps it, the website asks "Join this group?" and connects, or opens the app on an iPhone. Share links now go straight to the https address. Device check: send an invite to a second iPhone, open it with and without the app, and on Android.
- **Arcana previews of 25 December:** Gambler with its Study Mathematics, Piper, Retriever and the Projects Banking and Lecture Hall can be drawn.
- **Arcana previews of 24 December:** Statue Garden, Frontier, Gallery and the Projects Forestry and Storage can be drawn.
- **Arcana previews of 23 December:** Bourg, Carriage House, Trinkets and the Projects Transportation and Chemistry can be drawn; the Cart pile lies beside the supply whenever a card needs it.
- **Share live (SharePlay):** "More" on the table starts it, or hold two iPhones together. Every iPhone with the app shows the same kingdom, and a new deal or a replaced card changes on all of them (#117). Android friends keep using the QR code. Device check: needs two iPhones: start from "More" and by holding them together, replace a card on each, join as a third, leave.
- **All cards as pictures:** a switch beside "Mine / All" shows the whole card pictures instead of the list. Device check: scroll fast through "All" with every picture pack loaded.
- **Flip through a pile:** tap the picture in a card's sheet to see the next card of its pile or group: split piles, Knights, Castles, Ruins, Loot, Envious/Deluded, Miserable, the Travellers (Page → Champion), Prizes, Heirlooms and more (#83). Pictures of Loot and Ruins cards are found by their own names.
- **Haptics:** a long press on a card and on the name at the top is felt like on the rest of the iPhone, the wheel of fortune ticks in the hand as it slows down, and switches and expansion tiles give a clear tap. On Android the website does the same for the wheel, switches and tiles. Device check: how strong the taps feel, and the wheel's ticks at full speed.
- **Cards zoom open:** a tapped card grows out of its place on the table, in the list and in "All cards", and shrinks back into it when dragged down (iOS 18, #114). After swiping on, it goes back into the card you ended on. Device check: that it stays smooth with card pictures.
- **More for Siri and Shortcuts:** who leads the podium, the kingdom of the day (named or played), what a card does, and opening a card, in German and English (#116). Device check: the phrases by voice.
- **See what is loading:** while the group's pictures load, a list shows every pack with its state and how many MB are in. On iOS 26 and later the progress also shows in the Dynamic Island and on the Lock Screen after leaving the app (#122), with a short line that stays the same during a load (#138). Device check: start a load, go to the Home Screen, lock the phone, come back; the display can stay small, and shows its ring then.

### Changed
- **Header buttons closer together:** they stand 8 points apart, like the buttons under the Podium's table. The website too.
- **Version with build and pull request:** the splash screen and a hold on the name at the top show "0.2.0 (67) beta · PR 141": version, Apple's build number and the pull request whose merge started the build. Device check: the number in the first TestFlight build after the merge.
- **Picking cards works like Photos:** a tap picks a card, a sideways slide picks (or unpicks) several, holding a card opens it; the (i) that covered long names is gone (#129). The website too. Device check: slide across rows and back, scroll starting on a card, hold a card.
- **Optionen tidied up:** explanations wait behind a small ⓘ; "More options" is gone because everything is always open; the promo cards are one pack in the collection (all or none, unfold it for single ones); all cards, recommended kingdoms, own and blocked cards and rulebooks share one box; importing pictures sits with the friends sync; the podium's settings are under Game and the player count under View. The group buttons hide while scrolling down. The website has the same.
- **The background stands still** on every tab while scrolling; only the clouds, birds and the windmill move. Device check: switch between the tabs after scrolling, nothing jumps.
- **Box picker:** Go deals at once without asking who won; a tap on an emblem ticks the box; the question and its hint are gone and the game mode sign sits top right, so the boxes start high up. A ticked tile stays see-through.
- **Sort button:** the cost order shows a gold coin instead of a dollar sign.
- **Splash screen:** the crown and the name are centred together, and the version with "(beta)" stands small at the bottom. Device check: the launch screen may show the crown at its old place once until iOS refreshes its cache.
- **Still background:** the fairground no longer moves when the phone is tilted.
- **Podium:** the buttons under the table (all titles, the rule, scan) are one height.
- **New logo:** the splash screen, the header and the tour show the app icon's gold crown on its own, without the old circle (#81). Device check: the launch screen may show the old crown once until iOS refreshes its cache.

### Fixed
- The can toss after a spin no longer keeps the processor fully busy, which used battery for nothing (#162).
- The wheel of fortune keeps its size and place while it spins and after it stops (#161); it shrank when the number appeared.
- The card view no longer closes by itself while its picture is enlarged with two fingers or its text is scrolled (#157): it closes by the ✕ or when pulled down from its top. Two fingers of which one lands on the wiki link no longer open it. Device check: scroll a long card up and down quickly, enlarge a picture and let go while the fingers come together.
- The trashing rule and the "Cursed" mode no longer count Frontier, Fortress, Cage, Fool's Gold, Market Square and Old Witch as cards that trash from the hand.
- A kingdom shared from a phone with own cards shows friends the right cards: own cards moved the numbers of the newest ones (Arcana) in links and QR codes (#146).
- Every card's picture is equally large when opened: cards of a pile or group (Potter, Knights, Castles …) were drawn smaller than single cards (#142).
- **Cards without pictures:** numbers on coins, shields, costs, pile counts, the podium and the widgets all have one height and sit in the middle (3, 5, 7 and 9 hung low); the shield, token and bin symbols and the box emblems are centred. On the website too, where a stripe of the card's colour also pushed the symbol aside. A type too long to stand beside the cost ("Unterschlupf", or any type beside coin and debt) stands above it: on the website the cost covered it, in the app it got tiny. On the website the names of Night cards are light on their dark band, as in the app.
- An interrupted picture pack goes on where it stopped instead of starting over at zero, broken downloads are tried again by themselves, every pack is checked against its checksum before it is imported, and at the end the app says how many packs are missing (#131). A load can be cancelled: the packs that are in stay, and the next load gets only the rest. Device check: switch Wi-Fi off and on during a load.
- Shared links (kingdom, results, friends sync, their QR codes) open in the app when it is installed, else on the website (#140). Links sent before still open the website. Device check: tap a new link in WhatsApp and scan its code with the Camera app, with and without the app; on a fresh install the tour still comes. The app names the group before joining a friends sync, and an invite opened during a running sync is no longer lost.
- After deleting all pictures every pack loads again; before, only packs changed since then did (#122). The website too. The bar no longer jumps back, and packs are saved one by one as they arrive.
- At the largest text sizes the app name, the tab names and "Go!" are no longer cut off (#118): they stop growing at a size that fits, and holding a tab shows its name large.
- At the largest text sizes the page texts are whole too (#124): the game mode and "Königreich des Tages" signs, the expansion tiles, the drawn boxes, "Alle auswählen", the edition switch and rows of two buttons wrap or stand under each other; the mode sign hangs above the "Königreich" heading instead of over it; the winner question, the "new badge" sheet and the Podium's "how it counts" scroll. A word too long for its place gets smaller instead of breaking. Badges, coins, the wheel's hub and the Podium's stands have one size, so their text stops growing at the largest normal size; on a phone sideways the text beside the cans stops earlier. Normal text sizes keep their layout.
- At normal text sizes too, card types and names, landscapes, tokens and the names in the Podium table are whole (#126): a long word gets smaller instead of breaking or ending in "…". On a phone sideways the Podium's "how it counts" scrolls, and the drawn boxes take the question's place beside the cans.
- Card texts show victory points, coins and potions again ("Wert 1 SP für je 3 Aktionskarten"): the symbols had been left out (#109).
- Smoother with card pictures (#79): the sky (clouds, windmill, birds) moves by Core Animation, so the app does no work while idle; pictures are read in the background and ahead of time (at start and after each deal); shadows come from plain shapes; a card's box is looked up in a table built once; saving runs in the background. Measured on an iPhone 15: about 1.2 s of main-thread work in 2 minutes of use, stutters 23 ms on average. Device check: one recording showed long freezes in which the app did no work at all, likely the recorder; the owner should say if the app ever freezes for seconds.
- Box icons show as the bare symbol, never cut off, in their box's colour (#77): small on the right of a card's type line with a dark rim and shadow, like on a printed card; the same on the roof's sign and, lighter, in the box picker; in lists in the box's colour with a darker shadow. Box photos keep their circle.
- A white square behind the box symbols is gone (#77).
- A tap on a card no longer opens its neighbour (Bat opened Horn): a wide picture's hidden overflow took the taps.
- The Boons and Hexes decks show a Boon's and a Hex's picture, and a tap opens them to flip through all 12.
- Pictures whose name has a hyphen (Will-o'-Wisp, City-state, Ill-Gotten Gains …) show again: their file was never found.
- The Card widget shows the same box emblems as the table, made from your own box pictures (#77).

## 0.2.0 – 2026-12-19

### New
- **Seasons:** the Podium counts by quarter (Q1–Q4) and keeps the top three of past seasons.
- **Black Market:** an own Black Market deck, from a scan or picked by hand; optionally 15 cards dealt.
- **Arcana** is shown as coming in 2027 and is not drawn yet.
- **App version:** hold "Carnivinion" at the top to see the version and build.

### Simpler: one button for each action
- **Go does each step:** it spins the wheel, tosses the boxes and deals. The separate spin, skip and reshuffle buttons are gone. Pressing Go three times quickly shows the hint to hold it to change the expansions.
- **Header:** a sort button (cost, name, box) replaces the reshuffle button. "Selbst wählen" is gone from the header because it is in "Mehr". On the Podium, Share and History sit beside the language.
- **Sharing** opens the iPhone's share menu at once (AirDrop, WhatsApp, Messages …), with "QR-Code zeigen" in it.
- **Podium:** All titles, the rule and Scan sit in one row.
- **Optionen tidied up:** each group has short blocks with a title. Game: draw, events & co., kingdom rules, variety behind "Mehr Optionen". A new Podium group holds the result questions and the friends sync. App: view, sound, help. Language and sort order are only in the header now.
- **History:** one bin at the top asks whether to delete the games without a result or the whole history.

### Look
- The box emblems sit on a sign in the roof (at most three, then "+n"), all the same size; a photo icon fills its circle.
- The scallops hang under the roof, the pennants are no longer covered, and the mode sign hangs readably under the roof.
- A new potion flask. Card names stay clear of the lock. Tokens line up and their names no longer break mid-word.
- The splash plays smoothly: it waits until the app has started before it moves. The first-run tour comes after it.
- The mode note says the kingdom still has 10 cards when only some fit the game mode.

### Only a real device can show
- The apps in the share menu (AirDrop, WhatsApp) and that a shared file opens in Carnivinion.
- The Black Market scan with the camera.
- The splash on a real start (cold start after the app was closed).
- Scrolling with many own card photos.

## 0.1.0 – 2026-12-18

- First TestFlight build: Kingdom, Podium, Go, Mehr and Optionen.
