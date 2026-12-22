// node tools/figures/bake.mjs [id[/anim] ...]   ohne Angabe: alles
// KEEP=<Dateizeit in ms>: Blätter, die jünger sind, behalten (nach einem Abbruch)
// Schreibt assets/figures/<id>_<anim>.png sowie Bildzahlen, Bildgrößen und
// Ankerpunkte (z. B. Stabspitze) nach scripts/sprites/FigureSheets.gd.
import { Worker, isMainThread, parentPort } from 'node:worker_threads';
import os from 'node:os'; import fs from 'node:fs'; import path from 'node:path'; import { fileURLToPath } from 'node:url';
import { render, writePng } from './engine.mjs';
const here = path.dirname(fileURLToPath(import.meta.url)); const OUT = process.env.FIGOUT ?? path.join(here, '../../assets/figures');
const mods = [await import('./people.mjs')]; mods.push(await import('./monsters.mjs'), await import('./faces.mjs'), await import('./summons.mjs'), await import('./props.mjs'));
const all = mods.flatMap(m => m.jobs().map(j => ({ ...j, mod: m })));
if (isMainThread) {
  fs.mkdirSync(OUT, { recursive: true });
  const want = process.argv.slice(2); const list = all.map((j, i) => ({ i, ...j })).filter(j => !want.length || want.some(w => w === j.id || w === `${j.id}/${j.anim}`));
  const info = path.join(here, 'sheets.json'); const data = fs.existsSync(info) ? JSON.parse(fs.readFileSync(info)) : {};
  list.sort((a, b) => b.n * b.rows * b.w * b.h - a.n * a.rows * a.w * a.h);
  let next = 0, done = 0; const t0 = Date.now(); const lanes = Math.min(Math.max(os.cpus().length - 2, 1), list.length);
  for (let k = 0; k < lanes; k++) {
    const w = new Worker(fileURLToPath(import.meta.url)); const feed = () => next < list.length ? w.postMessage(list[next++].i) : w.terminate();
    w.on('message', r => { (data[r.id] ??= {})[r.anim] = r.info; if (++done === list.length) {
      const sorted = Object.fromEntries(Object.keys(data).sort().map(k => [k, data[k]]));
      fs.writeFileSync(info, JSON.stringify(sorted) + '\n');
      const rows = Object.entries(sorted).map(([id, a]) => `\t"${id}": {\n` + Object.entries(a).sort(([x], [y]) => x < y ? -1 : 1).map(([k, v]) => `\t\t"${k}": ${JSON.stringify(v)},\n`).join('') + '\t},\n').join('');
      if (!process.env.FIGOUT) fs.writeFileSync(path.join(here, '../../scripts/sprites/FigureSheets.gd'), `class_name FigureSheets\nextends RefCounted\n## Erzeugt von tools/figures/bake.mjs, nicht von Hand ändern.\n## n Bilder zu w x h Pixeln, foot = Fußlinie unter der Bildmitte,\n## tip/face = Waffenspitze und Augen je Bild, ab der Bildmitte.\n\nconst DATA := {\n${rows}}\n`); console.log(`${done} Blätter in ${((Date.now() - t0) / 1000).toFixed(1)} s`); } feed(); });
    w.on('error', e => { console.error(e); process.exit(1); }); feed();
  }
} else parentPort.on('message', i => {
  const j = all[i]; const cols = Math.min(j.n, Math.max(Math.floor(4096 / j.w), 1)), wrap = cols < j.n;   // breite Folgen in mehrere Zeilen (Texturgrenze)
  const W = j.w * cols, H = j.h * (wrap ? Math.ceil(j.n / cols) : j.rows); const file = path.join(OUT, `${j.id}_${j.anim}.png`), keep = process.env.KEEP && fs.existsSync(file) && fs.statSync(file).mtimeMs > +process.env.KEEP; const buf = new Uint8Array(W * H * 4); const mk = {}; let foot = 0;
  for (let r = 0; r < j.rows; r++) for (let f = 0; f < j.n; f++) {
    const [b, cfg] = j.mod.frame(j.id, j.anim, f, r); const o = render(b, { ...cfg, marksOnly: keep }); foot = cfg.oy - j.h / 2;
    if (!keep) for (let y = 0; y < j.h; y++) buf.set(o.data.subarray(y * j.w * 4, (y + 1) * j.w * 4), (((r + Math.floor(f / cols)) * j.h + y) * W + (f % cols) * j.w) * 4);
    if (r === 0) for (const k in o.marks) (mk[k] ??= []).push(o.marks[k]);
  }
  if (!keep) writePng(file, W, H, buf);
  parentPort.postMessage({ id: j.id, anim: j.anim, info: { n: j.n, w: j.w, h: j.h, ...(wrap ? { cols } : {}), foot, ...mk } });
});
