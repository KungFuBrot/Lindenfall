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
const MAX_WIDTH = 2048, LIMIT = 4096;   // mehr als LIMIT Bildpunkte je Seite können viele Handys nicht

/** Kleinstes Rechteck [x, y, w, h] um alles Gemalte, mit einem Pixel Rand gegen
 *  Durchscheinen der Nachbarn. Leere Bilder werden 2 x 2 groß. */
function bounds(d, w, h) {
  let l = w, r = -1, t = h, b = -1;
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) if (d[(y * w + x) * 4 + 3] > 2) {
    if (x < l) l = x; if (x > r) r = x; if (y < t) t = y; b = y;
  }
  if (r < 0) return [0, 0, 2, 2];
  l = Math.max(l - 1, 0); t = Math.max(t - 1, 0);
  return [l, t, Math.min(r + 2, w) - l, Math.min(b + 2, h) - t];
}

/** Ordnet die Rechtecke in Regalen an, hohe zuerst. Liefert Plätze und Blattgröße. */
function pack(rects, wide = MAX_WIDTH) {
  const widest = Math.max(...rects.map(r => r[2])), area = rects.reduce((a, r) => a + (r[2] + 1) * (r[3] + 1), 0);
  const W = Math.min(Math.max(widest, Math.ceil(Math.sqrt(area * 1.15))), Math.max(wide, widest)), at = [];
  let x = 0, y = 0, tall = 0, right = 0;
  for (const i of rects.map((_, i) => i).sort((a, b) => rects[b][3] - rects[a][3])) {
    const [, , w, h] = rects[i]; if (x + w > W) { x = 0; y += tall + 1; tall = 0; }
    at[i] = [x, y]; x += w + 1; right = Math.max(right, x - 1); tall = Math.max(tall, h);
  }
  if (y + tall > LIMIT && wide < LIMIT) return pack(rects, LIMIT);
  return [at, right, y + tall];
}

/** Lässt Godot das Blatt verlustbehaftet packen (WebP): ein Fünftel der Größe, ohne
 *  sichtbaren Unterschied. Den Rest der Datei ergänzt der Editor. */
function importLossy(file) {
  const want = { 'compress/mode': 1, 'compress/lossy_quality': 0.8 };
  let s = fs.existsSync(file) ? fs.readFileSync(file, 'utf8') : '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\n';
  for (const k in want) { const line = `${k}=${want[k]}`, old = new RegExp(`^${k}=.*$`, 'm'); s = old.test(s) ? s.replace(old, line) : s + line + '\n'; }
  fs.writeFileSync(file, s);
}

/** Zeichnet ein Blatt und liefert seine Angaben für FigureSheets.gd. */
function bakeSheet(j) {
  const pics = [], marks = {};
  for (let r = 0; r < j.rows; r++) for (let f = 0; f < j.m; f++) {
    const [body, cfg] = j.mod.frame(j.id, j.anim, f / j.sub, r), pic = render(body, { ...cfg, res: j.res, ss: j.ss });
    pics.push({ ...pic, foot: cfg.oy - j.h / 2 });
    if (r === 0) for (const k in pic.marks) (marks[k] ??= []).push(pic.marks[k]);
  }
  const cuts = pics.map(p => bounds(p.data, p.w, p.h)), [at, W, H] = pack(cuts), buf = new Uint8Array(W * H * 4);
  const table = new Int16Array(pics.length * 6);   // je Bild: Platz im Blatt, Größe, Lage im ganzen Bild
  pics.forEach((p, i) => {
    const [cx, cy, cw, ch] = cuts[i], [ax, ay] = at[i]; table.set([ax, ay, cw, ch, cx, cy], i * 6);
    for (let y = 0; y < ch; y++) { const from = ((cy + y) * p.w + cx) * 4; buf.set(p.data.subarray(from, from + cw * 4), ((ay + y) * W + ax) * 4); }
  });
  // Feinste Abstufungen fallen weg: sieht niemand, halbiert aber die Dateien
  for (let i = 0; i < buf.length; i += 4) { const a = buf[i + 3]; if (a < 6) { buf[i] = buf[i + 1] = buf[i + 2] = buf[i + 3] = 0; continue; } for (let k = 0; k < 3; k++) buf[i + k] = Math.min(buf[i + k] + 2, 255) & 0xfc; buf[i + 3] = a > 249 ? 255 : a & 0xf8; }
  writePng(path.join(OUT, `${j.id}_${j.anim}.png`), W, H, buf);
  importLossy(path.join(OUT, `${j.id}_${j.anim}.png.import`));
  const at64 = Buffer.from(table.buffer).toString('base64');
  return { n: j.n, ...(j.sub > 1 ? { sub: j.sub, m: j.m } : {}), w: j.w, h: j.h, foot: pics[0].foot, res: j.res, size: [W, H], at: at64, ...marks };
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
## Bildes in Spielpixeln, gezeichnet mit "res" Bildpunkten je Spielpixel; size =
## Größe des Blatts, at = je Bild sechs 16-Bit-Zahlen (Platz x, y, Breite, Höhe im
## Blatt, Lage x, y im ganzen Bild), foot = Fußlinie unter der Bildmitte,
## tip/face/... = Waffenspitze, Augen usw. je Bild, ab der Bildmitte.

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
  list.sort((a, b) => b.m * b.rows * b.w * b.h * (b.res * b.ss) ** 2 - a.m * a.rows * a.w * a.h * (a.res * a.ss) ** 2);   // große zuerst
  const t0 = Date.now(), lanes = Math.min(Math.max(os.cpus().length - 2, 1), list.length);
  let next = 0, done = 0;
  if (!list.length && !TRIAL) writeIndex(data);
  for (let k = 0; k < lanes; k++) {
    const w = new Worker(SELF);
    const feed = () => next < list.length ? w.postMessage(list[next++].i) : w.terminate();
    w.on('message', r => {
      // Frisch lesen: läuft versehentlich ein zweiter Lauf, gehen dessen Angaben nicht verloren.
      const all = fs.existsSync(info) ? JSON.parse(fs.readFileSync(info)) : {};
      (all[r.id] ??= {})[r.anim] = r.info; Object.assign(data, all);
      fs.writeFileSync(info, JSON.stringify(all) + '\n');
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
