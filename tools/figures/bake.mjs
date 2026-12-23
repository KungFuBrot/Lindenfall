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

/** Kleinstes Rechteck [x, y, w, h], das in allen Bildern alles Gemalte enthält.
 *  Ein Pixel Rand gegen Durchscheinen der Nachbarn; die Bildmitte liegt immer
 *  darin, weil der Figuren-Shader von dort nach außen rechnet. */
function trim(pics, w, h) {
  let l = w / 2 - 2, r = w / 2 + 2, t = h / 2 - 2, b = h / 2 + 2;
  for (const d of pics) for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) if (d[(y * w + x) * 4 + 3]) {
    if (x < l) l = x; if (x >= r) r = x + 1; if (y < t) t = y; if (y >= b) b = y + 1;
  }
  l = Math.max(l - 1, 0); t = Math.max(t - 1, 0);
  return [l, t, Math.min(r + 1, w) - l, Math.min(b + 1, h) - t];
}

/** Zeichnet ein Blatt und liefert seine Angaben für FigureSheets.gd. */
function bakeSheet(j) {
  const pics = [], marks = {}; let foot = 0;
  for (let r = 0; r < j.rows; r++) for (let f = 0; f < j.m; f++) {
    const [body, cfg] = j.mod.frame(j.id, j.anim, f / j.sub, r);
    const pic = render(body, cfg);
    foot = cfg.oy - j.h / 2;
    pics.push(pic.data);
    if (r === 0) for (const k in pic.marks) (marks[k] ??= []).push(pic.marks[k]);
  }
  // Einzelbilder (Porträts, Augenbänder) behalten ihre volle Fläche.
  const cut = j.m > 1 ? trim(pics, j.w, j.h) : [0, 0, j.w, j.h], [cx, cy, cw, ch] = cut;
  const cols = j.rows > 1 ? j.m : Math.min(j.m, Math.max(Math.floor(MAX_WIDTH / cw), 1));
  const W = cw * cols, H = ch * Math.ceil(pics.length / cols), buf = new Uint8Array(W * H * 4);
  pics.forEach((d, i) => {
    const top = Math.floor(i / cols) * ch, left = (i % cols) * cw;
    for (let y = 0; y < ch; y++) {
      const from = ((cy + y) * j.w + cx) * 4;
      buf.set(d.subarray(from, from + cw * 4), ((top + y) * W + left) * 4);
    }
  });
  writePng(path.join(OUT, `${j.id}_${j.anim}.png`), W, H, buf);
  return { n: j.n, ...(j.sub > 1 ? { sub: j.sub, m: j.m } : {}), w: j.w, h: j.h, foot, ...(j.m > 1 ? { cut } : {}), ...(cols < j.m ? { cols } : {}), ...marks };
}

/** Schreibt FigureSheets.gd, das Verzeichnis für das Spiel. */
function writeIndex(data) {
  const byName = ([a], [b]) => a < b ? -1 : 1;
  const rows = Object.entries(data).sort(byName).map(([id, anims]) => `\t"${id}": {\n`
    + Object.entries(anims).sort(byName).map(([k, v]) => `\t\t"${k}": ${JSON.stringify(v)},\n`).join('') + '\t},\n').join('');
  fs.writeFileSync(path.join(HERE, '../../scripts/sprites/FigureSheets.gd'), `class_name FigureSheets
extends RefCounted
## Erzeugt von tools/figures/bake.mjs, nicht von Hand ändern.
## n Bildnummern, je Nummer "sub" gebackene Bilder, zusammen m; w x h Größe eines
## Bildes, cut = [x, y, b, h] der im Blatt gespeicherte Ausschnitt davon,
## cols Bilder je Zeile, foot = Fußlinie unter der Bildmitte, tip/face/... =
## Waffenspitze, Augen usw. je gebackenem Bild, ab der Bildmitte.

const DATA := {
${rows}}
`);
}

if (isMainThread) {
  fs.mkdirSync(OUT, { recursive: true });
  // sheets.json ist das Gedächtnis zwischen zwei Läufen und wächst mit jedem Blatt.
  const info = path.join(TRIAL ?? HERE, 'sheets.json'), data = fs.existsSync(info) ? JSON.parse(fs.readFileSync(info)) : {};
  const want = process.argv.slice(2), wanted = j => !want.length || want.includes(j.id) || want.includes(`${j.id}/${j.anim}`);
  const fresh = j => { const f = path.join(OUT, `${j.id}_${j.anim}.png`); return process.env.KEEP && data[j.id]?.[j.anim] && fs.existsSync(f) && fs.statSync(f).mtimeMs > +process.env.KEEP; };
  const list = sheets.map((j, i) => ({ i, ...j })).filter(j => wanted(j) && !fresh(j));
  list.sort((a, b) => b.m * b.rows * b.w * b.h - a.m * a.rows * a.w * a.h);   // große zuerst
  const t0 = Date.now(), lanes = Math.min(Math.max(os.cpus().length - 2, 1), list.length);
  let next = 0, done = 0;
  if (!list.length && !TRIAL) writeIndex(data);
  for (let k = 0; k < lanes; k++) {
    const w = new Worker(SELF);
    const feed = () => next < list.length ? w.postMessage(list[next++].i) : w.terminate();
    w.on('message', r => {
      (data[r.id] ??= {})[r.anim] = r.info;
      fs.writeFileSync(info, JSON.stringify(data) + '\n');
      if (++done === list.length) {
        if (!TRIAL) writeIndex(data);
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
