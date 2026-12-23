// node tools/figures/bake.mjs [id[/anim] ...]   ohne Angabe: alles
// KEEP=<Dateizeit in ms>: Blätter, die jünger sind, behalten (nach einem Abbruch)
// FIGOUT=<ordner>: Probelauf, schreibt nur dorthin
// Schreibt assets/figures/<id>_<anim>.png sowie Bildzahlen, Bildgrößen und
// Ankerpunkte (z. B. Stabspitze) nach scripts/sprites/FigureSheets.gd.
import { Worker, isMainThread, parentPort } from 'node:worker_threads';
import os from 'node:os';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { render, writePng } from './engine.mjs';
import { sheets } from './modules.mjs';

const SELF = fileURLToPath(import.meta.url), HERE = path.dirname(SELF);
const TRIAL = process.env.FIGOUT;
const OUT = TRIAL ?? path.join(HERE, '../../assets/figures');
const MAX_WIDTH = 4096;   // Texturgrenze: breitere Folgen brechen in mehrere Zeilen um

/** Zeichnet ein Blatt und liefert seine Angaben für FigureSheets.gd. */
function bakeSheet(j) {
  const cols = Math.min(j.n, Math.max(Math.floor(MAX_WIDTH / j.w), 1)), wrap = cols < j.n;
  const W = j.w * cols, H = j.h * (wrap ? Math.ceil(j.n / cols) : j.rows);
  const file = path.join(OUT, `${j.id}_${j.anim}.png`);
  const keep = process.env.KEEP && fs.existsSync(file) && fs.statSync(file).mtimeMs > +process.env.KEEP;
  const buf = new Uint8Array(W * H * 4), marks = {};
  let foot = 0;
  for (let r = 0; r < j.rows; r++) for (let f = 0; f < j.n; f++) {
    const [body, cfg] = j.mod.frame(j.id, j.anim, f, r);
    const pic = render(body, { ...cfg, marksOnly: keep });
    foot = cfg.oy - j.h / 2;
    const top = (r + Math.floor(f / cols)) * j.h, left = (f % cols) * j.w;
    if (!keep) for (let y = 0; y < j.h; y++) buf.set(pic.data.subarray(y * j.w * 4, (y + 1) * j.w * 4), ((top + y) * W + left) * 4);
    if (r === 0) for (const k in pic.marks) (marks[k] ??= []).push(pic.marks[k]);
  }
  if (!keep) writePng(file, W, H, buf);
  return { n: j.n, w: j.w, h: j.h, ...(wrap ? { cols } : {}), foot, ...marks };
}

/** Schreibt sheets.json (Gedächtnis zwischen zwei Läufen) und FigureSheets.gd. */
function writeIndex(info, data) {
  const sorted = Object.fromEntries(Object.keys(data).sort().map(k => [k, data[k]]));
  fs.writeFileSync(info, JSON.stringify(sorted) + '\n');
  const byName = ([a], [b]) => a < b ? -1 : 1;
  const rows = Object.entries(sorted).map(([id, anims]) => `\t"${id}": {\n`
    + Object.entries(anims).sort(byName).map(([k, v]) => `\t\t"${k}": ${JSON.stringify(v)},\n`).join('') + '\t},\n').join('');
  fs.writeFileSync(path.join(HERE, '../../scripts/sprites/FigureSheets.gd'), `class_name FigureSheets
extends RefCounted
## Erzeugt von tools/figures/bake.mjs, nicht von Hand ändern.
## n Bilder zu w x h Pixeln, foot = Fußlinie unter der Bildmitte,
## tip/face = Waffenspitze und Augen je Bild, ab der Bildmitte.

const DATA := {
${rows}}
`);
}

if (isMainThread) {
  fs.mkdirSync(OUT, { recursive: true });
  const want = process.argv.slice(2);
  const list = sheets.map((j, i) => ({ i, ...j })).filter(j => !want.length || want.some(w => w === j.id || w === `${j.id}/${j.anim}`));
  list.sort((a, b) => b.n * b.rows * b.w * b.h - a.n * a.rows * a.w * a.h);   // große zuerst
  const info = path.join(HERE, 'sheets.json'), data = fs.existsSync(info) ? JSON.parse(fs.readFileSync(info)) : {};
  const t0 = Date.now(), lanes = Math.min(Math.max(os.cpus().length - 2, 1), list.length);
  let next = 0, done = 0;
  for (let k = 0; k < lanes; k++) {
    const w = new Worker(SELF);
    const feed = () => next < list.length ? w.postMessage(list[next++].i) : w.terminate();
    w.on('message', r => {
      (data[r.id] ??= {})[r.anim] = r.info;
      if (++done === list.length) {
        if (!TRIAL) writeIndex(info, data);
        console.log(`${done} Blätter in ${((Date.now() - t0) / 1000).toFixed(1)} s`);
      }
      feed();
    });
    w.on('error', e => { console.error(e); process.exit(1); });
    feed();
  }
} else {
  parentPort.on('message', i => {
    const { id, anim } = sheets[i];
    parentPort.postMessage({ id, anim, info: bakeSheet(sheets[i]) });
  });
}
