// node preview.mjs <bild.png> <Vergrößerung> <Spalten> id/anim/bild[/reihe] ...  – Einzelbilder groß ansehen
// Statt einer Bildnummer zeigt "*" die ganze Folge. Leere Ränder werden abgeschnitten.
import { render, writePng } from './engine.mjs';
const mods = [await import('./people.mjs')]; mods.push(await import('./monsters.mjs'), await import('./faces.mjs'), await import('./summons.mjs'), await import('./props.mjs'));
const [out, sc, cols, ...want] = process.argv.slice(2); const S = +sc, C = +cols; const pics = [];
const list = want.flatMap(w => { const [id, anim, f, r] = w.split('/'); const m = mods.find(m => m.jobs().some(j => j.id === id && j.anim === anim)); if (!m) throw new Error('unbekannt: ' + w); const n = m.jobs().find(j => j.id === id && j.anim === anim).n; return (f === '*' ? [...Array(n).keys()] : [+f]).map(i => [m, id, anim, i, +(r ?? 0)]); });
for (const [m, id, anim, f, r] of list) { const [b, cfg] = m.frame(id, anim, f, r); pics.push({ ...render(b, cfg), w: cfg.w, h: cfg.h, foot: cfg.oy }); }
let L = 0, R = 0, T = 0, B = 0; for (const p of pics) for (let y = 0; y < p.h; y++) for (let x = 0; x < p.w; x++) if (p.data[(y * p.w + x) * 4 + 3]) { L = Math.max(L, p.w / 2 - x); R = Math.max(R, x - p.w / 2); T = Math.max(T, p.foot - y); B = Math.max(B, y - p.foot); }
const cw = Math.ceil(L + R) + 8, ch = Math.ceil(T + B) + 8, rows = Math.ceil(pics.length / C), W = cw * C * S, H = ch * rows * S; const buf = new Uint8Array(W * H * 4);
for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { const cx = Math.floor(x / S / cw), cy = Math.floor(y / S / ch), p = pics[cy * C + cx]; let c = [58, 64, 88];
  if (p) { const px = Math.floor(x / S) - cx * cw - 4 - Math.ceil(L) + p.w / 2, py = Math.floor(y / S) - cy * ch - 4 - Math.ceil(T) + p.foot; if (px >= 0 && py >= 0 && px < p.w && py < p.h) { const o = (Math.floor(py) * p.w + Math.floor(px)) * 4, a = p.data[o + 3] / 255; c = c.map((v, i) => v * (1 - a) + p.data[o + i] * a); } }
  const o = (y * W + x) * 4; buf[o] = c[0]; buf[o + 1] = c[1]; buf[o + 2] = c[2]; buf[o + 3] = 255; }
writePng(out, W, H, buf);
