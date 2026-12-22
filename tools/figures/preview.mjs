// node preview.mjs <bild.png> <Vergrößerung> <Spalten> id/anim/bild[/reihe] ...  – Einzelbilder groß ansehen
import { render, writePng } from './engine.mjs'; 
const mods = [await import('./people.mjs')]; mods.push(await import('./monsters.mjs'), await import('./faces.mjs'), await import('./summons.mjs'));
const [out, sc, cols, ...want] = process.argv.slice(2); const S = +sc, C = +cols; const pics = [];
for (const w of want) { const [id, anim, f, r] = w.split('/'); const m = mods.find(m => m.jobs().some(j => j.id === id && j.anim === anim)); const [b, cfg] = m.frame(id, anim, +f, +(r ?? 0)); pics.push({ ...render(b, cfg), w: cfg.w, h: cfg.h }); }
const cw = Math.max(...pics.map(p => p.w)), ch = Math.max(...pics.map(p => p.h)), rows = Math.ceil(pics.length / C), W = cw * C * S, H = ch * rows * S; const buf = new Uint8Array(W * H * 4);
for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { const cx = Math.floor(x / S / cw), cy = Math.floor(y / S / ch), p = pics[cy * C + cx]; let c = [38, 42, 62];
  if (p) { const px = Math.floor(x / S) - cx * cw - ((cw - p.w) >> 1), py = Math.floor(y / S) - cy * ch - (ch - p.h); if (px >= 0 && py >= 0 && px < p.w && py < p.h) { const o = (py * p.w + px) * 4; if (p.data[o + 3]) c = p.data.subarray(o, o + 3); } }
  const o = (y * W + x) * 4; buf[o] = c[0]; buf[o + 1] = c[1]; buf[o + 2] = c[2]; buf[o + 3] = 255; }
writePng(out, W, H, buf);
