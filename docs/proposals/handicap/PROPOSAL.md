# Handicap mode from the podium ("Jahrmarkts-Ausgleich")

Issue #54. Status: not built – the owner decided on 2026-12-19 to leave the handicap out.

## Goal

Whoever wins too often gets a small, funny burden at the start of the next game, and whoever lags behind gets a small boost, so every game at the table stays open. It is optional and off by default.

## What the app already knows

- `Podium.standings` gives every player a **performance score**: actual wins against expected wins (1 / players per game), cushioned by 2 games. 1.0 is average, above 1 means "wins more than they should".
- Players are ranked from 3 games on (`Podium.minGames`).
- Names are entered only after a game, at "Ergebnis". The table does not know yet who sits down to play.

## Handicap ideas (all with Dominion's own cards, nothing extra to print)

The starting deck stays 10 cards so every rule stays easy to say aloud.

| Level | Who | What changes at setup | Feel |
|---|---|---|---|
| Krone (gold) | rank 1, score ≥ 1.5 | 1 Estate → 1 **Curse** in the starting deck ("Fluch des Champions") | the Nick idea: one dead card, −1 VP |
| Krone (silver) | rank 1, score ≥ 1.2 | starts **last** in turn order | soft, no deck change |
| Hofnarr-Bonus | last rank, score ≤ 0.8 | 1 Copper → 1 **Silver** ("Goldene Trostmünze") | a better first shuffle |
| Underdog | last rank | **chooses** the start player | social, no deck change |

Funny extras on the screen (no rules effect): a jester's hat on the leader's name in the podium, a short fairground line when the handicap is dealt ("Der Champion trägt heute den Fluch!"), and a small "Handicap" note on the table so nobody forgets it during setup.

Optional, stronger variant for groups that want it: the leader's final points get **−3 VP** in the score pad automatically ("Jahrmarkts-Steuer"). This needs no change at setup, only at "Ergebnis".

## Decisions for the owner

- **D1 – which handicaps:** (a) only the Curse for the leader, (b) Curse for the leader + Silver for the last (recommended), (c) the graded table above, (d) points tax in the score pad instead of cards.
- **D2 – who plays tonight:** the app needs the names before the game. (a) chips of the known podium names on the table, tap who plays (recommended), (b) use the players of the last game, (c) apply it only to the overall leader and last, whoever sits down.
- **D3 – when it applies:** (a) from the podium's normal ranking (3 games, recommended), (b) only once someone has won 2 in a row.
- **D4 – where it is switched on:** (a) a switch under Options › Game › "More options" (recommended), (b) a choice in the Go flow each time.
- **D5 – the web app:** (a) iOS only first (recommended), (b) web and iOS together.

## Plan once decided (sketch)

- Engine: `Handicap.swift` – pure function `handicaps(standings, playing:) -> [name: Handicap]`, unit-tested (leader gets the Curse, last gets the Silver, nothing under 3 games, ties).
- Kingdom: a small "Handicap" row under the round row, listing the names and the change.
- Settings: one stored key `handicap` (added, never renamed).
- Strings: German and English in `ios/AppStrings.json`.
