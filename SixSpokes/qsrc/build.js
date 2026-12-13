// Builds the question packs from qsrc/<category>-<level><n>.txt and writes them into index.html
// (between the QPACKS markers, as window.QX), so the game stays a single file.
// Each line: Question | Right answer | Wrong 1 | Wrong 2 | Wrong 3   (blank lines and # comments ignored)
// Usage: node qsrc/build.js [--check]   (--check validates without writing)
const fs = require('fs'), path = require('path');
const dir = __dirname, page = path.join(dir, '..', 'index.html');
const START = '<script id="qpacks">', END = '</script><!-- /qpacks -->';
const full = fs.readFileSync(page, 'utf8');
const a = full.indexOf(START), b = full.indexOf(END);
if (a < 0 || b < a) { console.error('QPACKS markers missing in index.html'); process.exit(1); }
const html = full.slice(0, a) + full.slice(b + END.length); // the game's own questions, without the packs
const CATS = ['places', 'screen', 'past', 'arts', 'science', 'sport'];
const norm = t => t.toLowerCase().replace(/[^a-z0-9]+/g, ' ').trim();

// questions already inside index.html
const have = new Set();
for (const m of html.matchAll(/\["((?:[^"\\]|\\.)+\?)",\s*"/g)) have.add(norm(m[1]));
for (const m of html.matchAll(/\['((?:[^'\\]|\\.)+\?)',\s*'/g)) have.add(norm(m[1]));

const seen = new Map(), packs = {}, problems = [];
for (const c of CATS) packs[c] = { e: [], m: [], h: [] };
for (const f of fs.readdirSync(dir).filter(f => /^[a-z]+-[emh]\d*\.txt$/.test(f)).sort()) {
  const [, c, lv] = f.match(/^([a-z]+)-([emh])/);
  if (!packs[c]) { problems.push(`${f}: unknown category`); continue; }
  fs.readFileSync(path.join(dir, f), 'utf8').split('\n').forEach((line, n) => {
    line = line.trim(); if (!line || line.startsWith('#')) return;
    const at = `${f}:${n + 1}`, p = line.split('|').map(s => s.trim());
    if (p.length !== 5 || p.some(x => !x)) return problems.push(`${at}: needs 5 parts`);
    const lower = p.slice(1).map(x => x.toLowerCase());
    if (new Set(lower).size !== 4) return problems.push(`${at}: repeated option`);
    const k = norm(p[0]);
    if (have.has(k)) return problems.push(`${at}: already in game: ${p[0]}`);
    if (seen.has(k)) return problems.push(`${at}: duplicate of ${seen.get(k)}`);
    seen.set(k, at);
    packs[c][lv].push(p);
  });
}
// the Christmas pack (xmas.txt: category | level | question | right | wrong | wrong | wrong), used only when switched on
const xmas = {};
for (const c of CATS) xmas[c] = { e: [], m: [], h: [] };
let xn = 0;
fs.readFileSync(path.join(dir, 'xmas.txt'), 'utf8').split('\n').forEach((line, n) => {
  line = line.trim(); if (!line || line.startsWith('#')) return;
  const at = `xmas.txt:${n + 1}`, p = line.split('|').map(s => s.trim());
  if (p.length !== 7 || p.some(x => !x)) return problems.push(`${at}: needs 7 parts`);
  const [c, lv, ...q] = p;
  if (!xmas[c] || !xmas[c][lv]) return problems.push(`${at}: bad category or level`);
  if (new Set(q.slice(1).map(x => x.toLowerCase())).size !== 4) return problems.push(`${at}: repeated option`);
  const k = norm(q[0]);
  if (have.has(k)) return problems.push(`${at}: already in game: ${q[0]}`);
  if (seen.has(k)) return problems.push(`${at}: duplicate of ${seen.get(k)}`);
  seen.set(k, at); xmas[c][lv].push(q); xn++;
});
console.log('christmas', xn);
let total = 0;
for (const c of CATS) {
  const k = packs[c]; total += k.e.length + k.m.length + k.h.length;
  console.log(c.padEnd(8), 'e', k.e.length, 'm', k.m.length, 'h', k.h.length);
}
if (!process.argv.includes('--check')) {
  const js = 'window.QX=' + JSON.stringify(packs).replace(/<\//g, '<\\/') + ';window.QXMAS=' + JSON.stringify(xmas).replace(/<\//g, '<\\/') + ';';
  fs.writeFileSync(page, full.slice(0, a) + START + js + END + full.slice(b + END.length));
  console.log('wrote packs into index.html');
}
console.log('new questions', total, '| problems', problems.length);
problems.slice(0, 60).forEach(p => console.log('  ' + p));
