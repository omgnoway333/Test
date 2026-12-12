// Builds q/<category>.js from qsrc/<category>-<level><n>.txt
// Each line: Question | Right answer | Wrong 1 | Wrong 2 | Wrong 3   (blank lines and # comments ignored)
// Usage: node qsrc/build.js [--check]   (--check validates without writing)
const fs = require('fs'), path = require('path');
const dir = __dirname, out = path.join(dir, '..', 'q');
const html = fs.readFileSync(path.join(dir, '..', 'index.html'), 'utf8');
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
let total = 0;
for (const c of CATS) {
  const k = packs[c]; total += k.e.length + k.m.length + k.h.length;
  console.log(c.padEnd(8), 'e', k.e.length, 'm', k.m.length, 'h', k.h.length);
  if (!process.argv.includes('--check') && (k.e.length + k.m.length + k.h.length)) {
    fs.mkdirSync(out, { recursive: true });
    fs.writeFileSync(path.join(out, c + '.js'), `(window.QX=window.QX||{}).${c}=${JSON.stringify(k)};\n`);
  }
}
console.log('new questions', total, '| problems', problems.length);
problems.slice(0, 60).forEach(p => console.log('  ' + p));
