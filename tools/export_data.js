#!/usr/bin/env node
// Exports the web app's card data and UI strings (German + English) into the iOS app.
// The web app (index.html) stays the one source; never edit the generated files by hand.
//   node tools/export_data.js           writes the files
//   node tools/export_data.js --check   fails if the files are not up to date
'use strict';
const fs = require('fs');
const path = require('path');

const ROOT = path.join(__dirname, '..');
const RES = path.join(ROOT, 'ios', 'Carnivinion', 'Resources');
const OUT_CARDS = path.join(RES, 'cards.json');
const OUT_STRINGS = path.join(RES, 'Localizable.xcstrings');
const APP_STRINGS = path.join(ROOT, 'ios', 'AppStrings.json'); // strings only the iOS app has, {key: [en, de]}

const lines = fs.readFileSync(path.join(ROOT, 'index.html'), 'utf8').split('\n');
const lineStarting = prefix => {
  const i = lines.findIndex(l => l.startsWith(prefix));
  if (i < 0) throw new Error(`index.html: no line starting with "${prefix}"`);
  return i;
};

// --- card data: the one-line `const DATA = {...};`, cut down to English [0] and German [1]
const dataLine = lines[lineStarting('const DATA = ')];
const DATA = JSON.parse(dataLine.slice(dataLine.indexOf('{'), dataLine.lastIndexOf('}') + 1));
const enDe = a => (Array.isArray(a) ? [a[0] ?? null, a[1] ?? null] : a);
const cards = {};
for (const [key, c] of Object.entries(DATA.cards)) {
  const o = { n: enDe(c.n), d: enDe(c.d), x: enDe(c.x), t: c.t, k: c.k };
  for (const f of ['c', 'p', 'dc', 'g']) if (c[f] !== undefined) o[f] = c[f];
  cards[key] = o;
}
const data = {
  cards,
  boxes: DATA.boxes.map(b => ({ id: b.id, n: enDe(b.n), e: b.e })),
  groups: DATA.groups,
  types: DATA.types,
  official: DATA.official,
};
const cardsJson = JSON.stringify(data) + '\n';

// --- UI strings: the object literal `const S = { key:[en, de], ... };`
const start = lineStarting('const S = {');
let end = start;
while (!lines[end].startsWith('};')) end++;
const S = eval('(' + lines.slice(start, end + 1).join('\n').replace(/^const S = /, '').replace(/;\s*$/, '') + ')');
// game-mode names and descriptions: `const MODES = { id: {n:[en, de], d:[en, de], …}, … };` → mode.<id>.n / mode.<id>.d
const mStart = lineStarting('const MODES = {');
let mEnd = mStart;
while (!lines[mEnd].startsWith('};')) mEnd++;
const MODES = eval('(' + lines.slice(mStart, mEnd + 1).join('\n').replace(/^const MODES = /, '').replace(/;\s*$/, '') + ')');
for (const [id, m] of Object.entries(MODES)) { S['mode.' + id + '.n'] = m.n; S['mode.' + id + '.d'] = m.d; }
const app = fs.existsSync(APP_STRINGS) ? JSON.parse(fs.readFileSync(APP_STRINGS, 'utf8')) : {};
for (const k of Object.keys(app)) if (S[k]) throw new Error(`ios/AppStrings.json: "${k}" already exists in index.html – use that one`);
const all = { ...S, ...app };
const unit = value => ({ stringUnit: { state: 'translated', value } });
const strings = {};
for (const k of Object.keys(all).sort()) {
  const [en, de] = all[k];
  strings[k] = { extractionState: 'manual', localizations: { de: unit(de), en: unit(en) } };
}
const xcstrings = JSON.stringify({ sourceLanguage: 'de', strings, version: '1.0' }, null, 2) + '\n';

// --- write or check
const outputs = [[OUT_CARDS, cardsJson], [OUT_STRINGS, xcstrings]];
if (process.argv.includes('--check')) {
  // line endings are ignored: git may check files out with CRLF on Windows
  const stale = outputs.filter(([f, text]) => !fs.existsSync(f) || fs.readFileSync(f, 'utf8').replace(/\r\n/g, '\n') !== text);
  stale.forEach(([f]) => console.error('out of date: ' + path.relative(ROOT, f)));
  if (stale.length) { console.error('run: node tools/export_data.js'); process.exit(1); }
  console.log('export up to date');
} else {
  fs.mkdirSync(RES, { recursive: true });
  outputs.forEach(([f, text]) => fs.writeFileSync(f, text));
  console.log(`exported ${Object.keys(cards).length} cards, ${data.boxes.length} boxes, ${Object.keys(strings).length} strings`);
}
