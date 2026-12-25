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
  for (const f of ['c', 'p', 'dc', 'g', 'q']) if (c[f] !== undefined) o[f] = c[f];
  cards[key] = o;
}
const data = {
  cards,
  boxes: DATA.boxes.map(b => ({ id: b.id, n: enDe(b.n), e: b.e })),
  groups: DATA.groups,
  types: DATA.types,
  official: DATA.official,
};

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
// setup notes `const NOTES = { key:[en, de], … };` → note.<key>; mats and tokens `const MATS = { key:[en, de, kind, box], … };` → mat.<key>
const block = prefix => {
  const from = lineStarting(prefix);
  let to = from;
  while (!/^\};?\s*$|\};\s*$/.test(lines[to])) to++;
  return eval('(' + lines.slice(from, to + 1).join('\n').replace(/^const \w+ = /, '').replace(/;\s*$/, '') + ')');
};
for (const [key, text] of Object.entries(block('const NOTES = {'))) S['note.' + key] = text;
for (const [key, [en, de]] of Object.entries(block('const MATS = {'))) S['mat.' + key] = [en, de];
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

// --- box emblems: `const EMB = { id:['#colour', c => '<svg body>'], … };` → one vector image set per box, drawn like the web's emblem()
const eStart = lineStarting('const EMB = {');
let eEnd = eStart;
while (!lines[eEnd].startsWith('};')) eEnd++;
const W = '#fff'; // the emblem bodies' white, as in index.html
const EMB = eval('(' + lines.slice(eStart, eEnd + 1).join('\n').replace(/^const EMB = /, '').replace(/;\s*$/, '') + ')');
const EMBLEMS = path.join(RES, 'Emblems.xcassets');
const assetInfo = { author: 'tools/export_data.js', version: 1 };
const emblemFiles = [[path.join(EMBLEMS, 'Contents.json'), JSON.stringify({ info: assetInfo }, null, 2) + '\n']];
for (const [id, [colour, body, down = 0]] of Object.entries(EMB)) {
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 40 40" width="40" height="40">`
    + `<circle cx="20" cy="20" r="18" fill="${colour}"/><circle cx="20" cy="20" r="18" fill="none" stroke="#D6A032" stroke-width="2.5"/>`
    + `<circle cx="20" cy="20" r="14.6" fill="none" stroke="#fff" stroke-opacity=".35" stroke-width="1" stroke-dasharray="1.5 2"/>`
    + `<g transform="translate(8 ${8 + down})">${body(colour)}</g></svg>\n`;
  const set = path.join(EMBLEMS, `emblem-${id}.imageset`);
  const contents = { images: [{ filename: `emblem-${id}.svg`, idiom: 'universal' }], info: assetInfo,
    properties: { 'preserves-vector-representation': true } };
  emblemFiles.push([path.join(set, 'Contents.json'), JSON.stringify(contents, null, 2) + '\n'], [path.join(set, `emblem-${id}.svg`), svg]);
}

// --- fairground art: the web's backdrop, tab icons, raven and table props as vector image sets (Art.xcassets),
// with a dark variant where the web's colours change. Animated parts (clouds, sails) are drawn by the app.
const SRC = lines.join('\n');
const constLine = name => { const l = lines[lineStarting(`const ${name} = `)]; return eval(l.slice(l.indexOf('=') + 1).trim().replace(/;$/, '')); };
const RAVEN = constLine('RAVENSVG');
const grab = re => { const m = SRC.match(re); if (!m) throw new Error('index.html: art not found ' + re); return m[1]; };
const vm = require('vm');
const fn = name => { const i = lineStarting(`function ${name}(`); let j = i; while (!lines[j].startsWith('}')) j++; return lines.slice(i, j + 1).join('\n'); };
let sceneSvg = '';
vm.runInNewContext(`const RAVENSVG = ${JSON.stringify(RAVEN)};\n${fn('buildScene')}\nbuildScene();`,
  { document: { getElementById: () => ({ set innerHTML(v) { sceneSvg = v; } }) } });
const sails = (sceneSvg.match(/<g class="sails">.*?<\/g><circle[^>]*\/><\/g>/) || [])[0];
if (!sails) throw new Error("index.html: windmill sails not found");
sceneSvg = sceneSvg
  .replace(/<g class="cloud"[^>]*><g[^>]*>(?:<ellipse[^>]*\/>)+<\/g><\/g>/g, '')
  .replace(/<g class="bird".*?<\/g><\/g>/g, '')
  // the app's header already hangs a garland: the scene's two sky garlands would show it twice on a tall phone
  .replace(/<path d="M-20 [\d.]+Q720 [\d.]+ 1460 [\d.]+"[^>]*\/>/g, '')
  .replace(/<path class="bunt"[^>]*\/>/g, '')
  .replace(sails, '');
// …and the two ravens that perch on those garlands would sit on nothing: cut each whole group, nested <g>s included
for (let i; (i = sceneSvg.indexOf('<g class="sraven"')) >= 0;) {
  let depth = 0, j = i;
  do { const open = sceneSvg.indexOf('<g', j + 1), close = sceneSvg.indexOf('</g>', j + 1);
    if (open >= 0 && open < close) { depth++; j = open; } else { depth--; j = close; } } while (depth >= 0);
  sceneSvg = sceneSvg.slice(0, i) + sceneSvg.slice(j + 4);
}
const plain = svg => svg.replace(/ (class|style|aria-hidden)="[^"]*"/g, '').replace(/<svg /, '<svg xmlns="http://www.w3.org/2000/svg" ');
const sized = (svg, w, h) => plain(svg).replace(/<svg ([^>]*)>/, (_, attrs) => `<svg ${attrs.replace(/ (width|height)="[^"]*"/g, '')} width="${w}" height="${h}">`);
const LIGHT = { 'hill-far': '#A9C3A0', 'hill-near': '#7FA56E', grass: '#5E8A4E', castle: '#8FA3AE', ink: '#2B2118', muted: '#6B5A47' };
const DARK = { 'hill-far': '#2E3A48', 'hill-near': '#263329', grass: '#1E2A1F', castle: '#2A3346', ink: '#F1E8D6', muted: '#BBA98E' };
const paint = (svg, vars, current) => svg.replace(/var\(--([a-z-]+)\)/g, (_, v) => vars[v]).replace(/currentColor/g, current ? vars[current] : '#2B2118');
const ICONS = eval('(' + lines.slice(lineStarting('const ICONS = {'), lineStarting('function renderTabs(')).join('\n').replace(/^const ICONS = /, '').replace(/;\s*$/, '') + ')');
const sceneFixed = sceneSvg.replace(/<svg [^>]*>/, '<svg viewBox="0 0 1440 1000">');
const ART = {
  // [light svg, dark svg or null]
  scene: [sized(paint(sceneFixed, LIGHT), 1440, 1000), sized(paint(sceneFixed, DARK), 1440, 1000)],
  sails: [sized(`<svg viewBox="207 118 80 80">${sails}</svg>`, 80, 80), null],
  raven: [sized(RAVEN, 44, 40), null],
  lock: [sized(paint(constLine('LOCKSVG'), LIGHT, null).replace(/#2B2118/g, '#FFFFFF'), 24, 24), null],
  unlock: [sized(paint(constLine('UNLOCKSVG'), LIGHT, 'muted'), 24, 24), null],
  // the dark arrow turns light at night, as on the web (currentColor), or it vanishes on the dark stall
  reload: [sized(paint(constLine('RELOADSVG'), LIGHT, null).replace(/#2B2118/g, '#3A2618'), 24, 24),
    sized(paint(constLine('RELOADSVG'), DARK, 'ink'), 24, 24)],
  tankard: [sized(grab(/<div class="p-tank">(<svg.*?<\/svg>)/), 120, 60), null],
  puddle: [sized(grab(/<div class="p-puddle">(<svg.*?<\/svg>)/), 200, 40), null],
  coins: [sized(grab(/<div class="p-coins">(<svg.*?<\/svg>)/), 54, 40), null],
  candle: [sized(grab(/<div class="p-candle"><div class="glow"><\/div>(<svg.*?<\/svg>)/), 60, 90), null],
};
const LUTE = grab(/class="musicbtn"[^>]*>(<svg.*?<\/svg>)/);
ART.lute = [sized(paint(LUTE, LIGHT, 'ink'), 24, 24), sized(paint(LUTE, DARK, 'ink'), 24, 24)];
for (const id of ['kingdom', 'saved', 'scan', 'settings']) {
  ART[`tab-${id}`] = [sized(paint(ICONS[id], LIGHT, 'ink'), 24, 24), sized(paint(ICONS[id], DARK, 'ink'), 24, 24)];
  ART[`tab-${id}-off`] = [sized(paint(ICONS[id], LIGHT, 'muted'), 24, 24), sized(paint(ICONS[id], DARK, 'muted'), 24, 24)];
}
// the 20 title medals (web `BADGESVG`), drawn on the cream medal in #3A2618 like the web's `.badge svg`
for (const [id, svg] of Object.entries(JSON.parse(lines[lineStarting('const BADGESVG = ')].replace(/^const BADGESVG = /, '').replace(/;\s*$/, '')))) ART[`badge-${id}`] = [sized(svg.replace(/currentColor/g, '#3A2618'), 24, 24), null];
const ARTDIR = path.join(RES, 'Art.xcassets');
const artFiles = [[path.join(ARTDIR, 'Contents.json'), JSON.stringify({ info: assetInfo }, null, 2) + '\n']];
for (const [id, [light, dark]] of Object.entries(ART)) {
  const set = path.join(ARTDIR, `${id}.imageset`);
  const images = [{ filename: `${id}.svg`, idiom: 'universal' }];
  if (dark) images.push({ appearances: [{ appearance: 'luminosity', value: 'dark' }], filename: `${id}-dark.svg`, idiom: 'universal' });
  const contents = { images, info: assetInfo, properties: { 'preserves-vector-representation': true } };
  artFiles.push([path.join(set, 'Contents.json'), JSON.stringify(contents, null, 2) + '\n'], [path.join(set, `${id}.svg`), light + '\n']);
  if (dark) artFiles.push([path.join(set, `${id}-dark.svg`), dark + '\n']);
}

// box names in asset files ("seaside_2nd_edition", "cornucopia_and_guilds") → box ids, for the picture and rulebook import
data.expAlias = block('const EXP_ALIAS = {');
// the words and card labels behind "Describe a game"
data.wish = block('const WISH = {');
const cardsJson = JSON.stringify(data) + '\n';

// --- write or check
const outputs = [[OUT_CARDS, cardsJson], [OUT_STRINGS, xcstrings], ...emblemFiles, ...artFiles];
if (process.argv.includes('--check')) {
  // line endings are ignored: git may check files out with CRLF on Windows
  const stale = outputs.filter(([f, text]) => !fs.existsSync(f) || fs.readFileSync(f, 'utf8').replace(/\r\n/g, '\n') !== text);
  stale.forEach(([f]) => console.error('out of date: ' + path.relative(ROOT, f)));
  if (stale.length) { console.error('run: node tools/export_data.js'); process.exit(1); }
  console.log('export up to date');
} else {
  fs.mkdirSync(RES, { recursive: true });
  outputs.forEach(([f, text]) => { fs.mkdirSync(path.dirname(f), { recursive: true }); fs.writeFileSync(f, text); });
  console.log(`exported ${Object.keys(cards).length} cards, ${data.boxes.length} boxes, ${Object.keys(strings).length} strings, `
    + `${Object.keys(EMB).length} emblems`);
}
