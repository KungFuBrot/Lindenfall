// Einzelbilder ansehen, in Sekunden statt Minuten:
//   node tools/figures/preview.mjs <bild.png> <Vergrößerung> <Spalten> id/anim/bild[/reihe] ...
// Statt einer Bildnummer zeigt "*" die ganze Folge. Leere Ränder werden abgeschnitten.
// RES=2 zeichnet feiner oder gröber als im Spiel, SS=1 schaltet die Überabtastung ab.
import { Worker, isMainThread, parentPort } from 'node:worker_threads';
import { fileURLToPath } from 'node:url';
import { render, writePng } from './engine.mjs';
import { sheets } from './modules.mjs';

const find = (id, anim) => sheets.find(j => j.id === id && j.anim === anim);
if (!isMainThread) parentPort.on('message', ([n, id, anim, f, r]) => {
  const j = find(id, anim), [body, cfg] = j.mod.frame(id, anim, f, r), res = +(process.env.RES ?? j.res);
  const pic = render(body, { ...cfg, res, ss: +(process.env.SS ?? j.ss) }); parentPort.postMessage([n, { ...pic, foot: cfg.oy * res }]);
});
else await main();

async function main() {
  const [out, zoom, columns, ...want] = process.argv.slice(2), S = +zoom, C = +columns, PAD = 4;
  const jobs = want.flatMap(w => {
    const [id, anim, f, r] = w.split('/'), j = find(id, anim);
    if (!j) throw new Error('unbekannt: ' + w);
    return (f === '*' ? [...Array(j.n).keys()] : [+f]).map(i => [id, anim, i, +(r ?? 0)]);
  });
  const pics = [], todo = jobs.map((j, n) => [n, ...j]);
  await Promise.all(Array.from({ length: Math.min(6, todo.length) }, () => new Promise((ok, no) => {
    const t = new Worker(fileURLToPath(import.meta.url)), next = () => { const j = todo.shift(); if (j) t.postMessage(j); else t.terminate().then(ok); };
    t.on('message', ([n, p]) => { pics[n] = p; next(); }); t.on('error', no); next();
  })));
  // Größter Platzbedarf um Bildmitte und Fußlinie, damit alle gleich stehen
  let left = 0, right = 0, up = 0, down = 0;
  for (const p of pics) for (let y = 0; y < p.h; y++) for (let x = 0; x < p.w; x++) {
    if (!p.data[(y * p.w + x) * 4 + 3]) continue;
    left = Math.max(left, p.w / 2 - x); right = Math.max(right, x - p.w / 2);
    up = Math.max(up, p.foot - y); down = Math.max(down, y - p.foot);
  }
  const cw = Math.ceil(left + right) + 2 * PAD, ch = Math.ceil(up + down) + 2 * PAD;
  const W = Math.round(cw * C * S), H = Math.round(ch * Math.ceil(pics.length / C) * S), buf = new Uint8Array(W * H * 4);
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const cx = Math.floor(x / S / cw), cy = Math.floor(y / S / ch), p = pics[cy * C + cx];
    let c = [58, 64, 88];
    if (p) {
      const px = Math.floor(Math.floor(x / S) - cx * cw - PAD - Math.ceil(left) + p.w / 2);
      const py = Math.floor(Math.floor(y / S) - cy * ch - PAD - Math.ceil(up) + p.foot);
      if (px >= 0 && py >= 0 && px < p.w && py < p.h) {
        const o = (py * p.w + px) * 4, a = p.data[o + 3] / 255;
        c = c.map((v, i) => v * (1 - a) + p.data[o + i] * a);
      }
    }
    buf.set([...c, 255], (y * W + x) * 4);
  }
  writePng(out, W, H, buf);
}
