// Dorf Lindenhain: der Älteste, Pia, Greta und die Vier aus dem Langen Winter (Mira, Konrad,
// Aldric, Wendel). Köpfe aus head.mjs, Kleidung aus clothes.mjs, Schritte aus people.mjs.
import { V } from './engine.mjs';
import { REST, skeleton } from './rig.mjs';
import { head, locks } from './head.mjs';
import { M, ofuda } from './people.mjs';
import { mir } from './parts.mjs';
import { C, band, hand, limb, panel, sash, shoe, sleeve, tails, trunk } from './clothes.mjs';

const TAU = Math.PI * 2, sin = Math.sin, cos = Math.cos;
const both = (sk, pts) => [...pts, ...mir(-1, pts)].map(sk.up), Hd = sk => v => V.add(sk.head, sk.hf(v));

/** Langes Gewand aus einem Stück: Rock mit gelegten Falten vom Gürtel bis knapp über den Boden */
function gown(b, m, sk, o) {
  const top = sk.up([0, o.y0, o.z ?? 0]), low = [sk.hip[0] + sin((o.t ?? 0) * TAU) * 0.4, o.y1, sk.hip[2] + (o.z ?? 0) - (o.wind ?? 0) * 0.25];
  b.g().hose(m, top, V.add(V.mix(top, low, 0.45), [0, 0, 0.8]), low, sk.tx[0], o.r0, o.r1, { n: o.n ?? 11, amp: o.amp ?? 0.07, amp0: 0.25, ph: o.ph ?? 0.2, bands: o.bands });
}
/** Gekreuzter Kragen: zwei Bahnen vom Nacken über die Brust, rechts unten, links oben */
function collar(b, m, sk, o = {}) {
  const k = (sk.S.ref ?? 25) / 25, w = o.w ?? 1.3, d = o.d ?? 6, x = o.x ?? 3.2;
  for (const s of [-1, 1]) panel(b, m, [[s * x * 0.8, 26.2 * k, -2.6], [s * x * 1.05, 23 * k, d * 0.42], [-s * (s < 0 ? 0.4 : 1.4), (s < 0 ? 15 : 12.5) * k, d * (s < 0 ? 0.98 : 1.05)]].map(sk.up), w, w * 0.9, sk.tx[2], { n: 1, w: 0.25 });
}
/** Beide Arme: Ärmel in zwei Stücken, Hände. o: m, trim, r0, r1 (Öffnung), drop, skin, hand, roll (hochgekrempelt), grip, bare */
function arms(b, sk, p, o) {
  const k = (sk.S.ref ?? 25) / 25, sx = sk.S.sh / 10;
  for (const side of ['L', 'R']) {
    const r = side === 'R', q = r ? -1 : 1, S1 = r ? sk.shR : sk.shL, e = r ? sk.elR : sk.elL, h = r ? sk.haR : sk.haL, neck = [[q * 3.4 * sx, 25 * k, -1.6], [q * 5.2 * sx, 19 * k, -2.8], [q * 5.4 * sx, 19 * k, 1.8]].map(sk.up), front = sk.tx[2];
    if (o.roll) { b.g().prism(o.skin, V.mix(S1, e, 0.6), e, o.r0 * 0.74, o.r0 * 0.70, { n: 6 }).prism(o.skin, e, V.mix(e, h, 0.45), o.r0 * 0.72, o.r0 * 0.80, { n: 6, k: 1.5 }).prism(o.skin, V.mix(e, h, 0.45), h, o.r0 * 0.80, o.r0 * 0.50, { n: 6, k: 1.5 }); sleeve(b, o.m, V.add(S1, [0, 0.3, 0]), V.mix(S1, e, 0.92), o.r0, o.r0 * 1.02, { neck, y0: -0.10, n: 6, front, trim: o.trim, band: 0.16 }); }
    else {
      sleeve(b, o.m, V.add(S1, [0, 0.3, 0]), e, o.r0, o.r0 * 0.94, { neck, y0: -0.10, y1: 1.06, n: 6, front });
      sleeve(b, o.m, V.mix(e, h, -0.12), V.mix(e, h, o.end ?? 0.80), o.r0 * 0.92, o.r1, { n: 6, trim: o.trim, band: o.band ?? 0.12, drop: o.drop ?? 0, square: o.square, wind: p.wind, front });
      b.g().prism(o.skin, V.mix(e, h, 0.6), h, o.hand * 0.72, o.hand * 0.62, { n: 6 });
    }
    hand(b, o.skin, e, h, { size: o.hand, grip: o.grip?.(side) ?? null, thumb: q, back: sk.tilt([q, 0.4, 0.2]) });
  }
}
const feet = (b, sk, p, m, sole, z) => { shoe(b, m, sole, sk.anR, p.toeR, z); shoe(b, m, sole, sk.anL, p.toeL, z); };

/** Papierlaterne: gefaltetes Papier zwischen zwei Holzreifen. l Mitte, r Halbmesser */
function lantern(b, l, r, reach) {
  const y = (f, d = 0) => V.add(l, [0, (f + d) * r * 1.2, 0]); b.g(); for (const [f, g, u, w] of [[-1, -0.35, 0.72, 1.06], [-0.35, 0.35, 1.06, 1.06], [0.35, 1, 1.06, 0.72]]) b.prism(M.ember, y(f), y(g), r * u, r * w, { n: 8, soft: 0.4 });
  for (const s of [-1, 1]) b.g().prism(C.black, y(s), y(s, s * 0.22), r * 0.62, r * 0.46, { n: 6 }); for (const f of [-0.45, 0, 0.45]) b.g().prism(C.leather, y(f, -0.05), y(f, 0.05), r * (1.12 - Math.abs(f) * 0.10), r * (1.12 - Math.abs(f) * 0.10), { n: 8 }); b.light(l, '#ff9838', reach, 0.9);
}
/** Laterne am Henkel in der Hand */
function handLamp(b, h, p, r = 3.6) { const l = V.add(h, [sin(p.t * TAU) * 0.7, -8.4, 2.4]); b.g().prism(C.leather, V.add(h, [0, 0.4, 0]), V.add(l, [0, r * 1.4, 0]), 0.6, 0.5, { n: 4 }); lantern(b, l, r, 34); }

/** Älteste Theobald: gebeugter Schreinhüter mit Laterne und langem Bart */
export function elder(b, p) {
  p = { ...p, lean: p.lean + 0.24, headP: p.headP - 0.12, hR: [-15, 44, 12], wep: [0, 1, 0] }; const sk = skeleton(p, { leg: 32, torso: 26, ref: 24, sh: 9.6, head: 11.5, arm: 14, k: 0.80 }), H = Hd(sk);
  feet(b, sk, p, C.leather, C.black, 0.92); trunk(b, C.cream, sk, { w: 7.4, d: 5.2, waist: 5.8 });
  gown(b, C.cream, sk, { y0: 9, y1: 2.6, r0: 6.4, r1: 9.6, t: p.t, wind: p.wind }); gown(b, C.moss, sk, { y0: 10, y1: 9.5, r0: 6.9, r1: 11.0, n: 9, t: p.t, wind: p.wind, ph: 0.5, bands: [[0.84, 0.90, C.gold], [0.95, 1.01, C.mossD]] });
  b.g().hull(C.moss, both(sk, [[3.6, 25, -2.6], [8.8, 22, -0.8], [8.2, 14, -4.8], [7.0, 7, -4.6], [3, 16, -6.8], [3, 7, -6]]), { soft: 4 });
  for (const s of [-1, 1]) panel(b, C.moss, [[s * 5.4, 24, 0.4], [s * 6.0, 15, 5.0], [s * 5.4, 5, 6.6]].map(sk.up), 2.8, 2.8, sk.tilt([s * 0.6, 0, 1]), { n: 2 });
  collar(b, C.cream, sk, { d: 5.6 }); sash(b, C.rope, sk, 8.0, 6.2, 7.5, 6.8); sash(b, C.rope, sk, 6.2, 4.6, 7.4, 6.7); for (const x of [-4, 3]) ofuda(b, sk.up([x, 1, 8.4]), [0.05, 1, 0.1], [0, 0, 1], 0.8);
  // Schulterkragen eines Priesters, darunter weite Ärmel
  b.g().hull(C.mossD, both(sk, [[3.4, 25.6, -3.4], [8.6, 22.6, -2.4], [7.0, 17.6, -6.4], [0, 13.5, -7.6], [2, 25, -5]]), { soft: 3 });
  arms(b, sk, p, { m: C.moss, trim: C.gold, r0: 4.1, r1: 4.8, drop: 5, skin: M.pale, hand: 2.3, grip: s => s === 'R' ? [0, 1, 0] : null });
  const kopf = b.begin();
  head(b, M.pale, sk, { wide: 0.96, jaw: 0.92, chinW: 0.9, cheek: 1.25, gaunt: 1.0, ridge: 1.3, noseL: 1.5, noseW: 1.15, noseO: 1.35, hook: 0.8, eye: 0.8, eh: 0.074, big: 0.35, tilt: -0.14, bags: 1, lash: 0.6, age: 1, iris: ['#2c2014', '#5a4028', '#947450'], brow: '#e4e2ea', browW: 0.060, browT: -0.12, browY: -0.02, full: 0.4, smile: -0.5, lip: '#8a5a5a', lipL: '#b08888' });
  // Kapuze: gefaltete Platten um das Gesicht, hinten spitz
  const k = { k: 1.6, soft: 5 }; b.g(); for (const s of [-1, 1]) b.hull(C.moss, [[0, 13.2, 7.4], [s * 7, 11.2, 6.8], [s * 10.4, 3, 4.2], [s * 10.0, -6, 1.6], [s * 7.2, -11.5, -1], [0, 13.6, -4], [s * 9, 7, -7], [0, 5, -14], [s * 6, -9, -9], [0, -10, -10], [s * 8.2, 2, 2]].map(H), k); b.hull(C.moss, [[-6.4, 8.6, 8.0], [6.4, 8.6, 8.0], [0, 9.2, 10.4], [0, 13.6, 7.6], [-6.4, 12, 2], [6.4, 12, 2], [0, 14, 1]].map(H), k); b.hull(C.moss, [[-4, 10, -8], [4, 10, -8], [0, 13, -8], [0, 3, -13], [0, 4, -19], [-3, 2, -11], [3, 2, -11]].map(H), k);
  for (const s of [-1, 1]) panel(b, C.gold, [[0, 9.6, 10.6], [s * 9.8, 7.4, 6.8], [s * 9.0, -7.4, 3.4]].map(H), 0.7, 0.7, sk.hf([0, 0, 1]), { w: 0.1, th: 0.4 });
  for (let i = 0; i < 7; i++) { const x = (i - 3) / 3, w = sin(p.t * TAU + i) * 0.5; b.g().curl(M.white, H([x * 4.2, -5.6 - (1 - x * x) * 1.6, 8.8 - x * x * 1.6]), H([x * 5.2, -14, 10.4 - x * x * 2]), H([x * 2.0 + w, -28 + Math.abs(x) * 9, 6]), 1.9, { root: 0.7, full: 0.35 }); }
  for (const s of [-1, 1]) b.g().curl(M.white, H([s * 0.8, -4.4, 11.4]), H([s * 4.4, -4.6, 11.4]), H([s * 7.8, -11.5, 7.6]), 1.1, { root: 0.8 });
  b.resize(kopf, sk.neck, 0.80);
  // Stab mit Papierlaterne
  const h = sk.haR, at = f => V.add(h, [0, f, 0]); b.g().prism(M.wood, [h[0], 1, h[2]], at(24), 1.4, 1.5, { n: 5 }).prism(M.wood, at(23), V.add(h, [0, 30, 3]), 1.5, 1.3, { n: 5, k: 0.8 }).prism(M.wood, V.add(h, [0, 29.6, 2.4]), V.add(h, [0, 28, 11]), 1.3, 0.8, { n: 5, k: 0.8 });
  const l = V.add(h, [sin(p.t * TAU) * 0.8, 17, 10]); b.g().prism(C.leather, V.add(h, [0, 28.4, 10]), V.add(l, [0, 6.4, 0]), 0.4, 0.4, { n: 4 }); lantern(b, l, 4.6, 38);
}
/** Pia: Kind im roten Kurzkimono, Haarknoten mit Bändern */
export function kid(b, p) {
  const sk = skeleton(p, { leg: 22, torso: 18.5, ref: 17, sh: 7.2, head: 12.4, arm: 10.4, hipw: 4, neck: 2, k: 0.86 }), H = Hd(sk), R = 12.4;
  for (const s of ['R', 'L']) limb(b, sk, s, { up: C.black, low: C.cream, r: 3.5, r1: 2.8, r2: 2.2, shoe: C.leather, sole: C.black, size: 0.76 });
  trunk(b, C.wine, sk, { w: 5.6, d: 4.2, waist: 4.6, hips: 5.0 }); const top = sk.up([0, 7, 0]), low = V.add(sk.up([0, -7, -p.wind * 0.3]), [sin(p.t * TAU) * 0.3, 0, 0]);
  b.g().hose(C.wine, top, V.add(V.mix(top, low, 0.5), [0, 0, 0.6]), low, sk.tx[0], 5.0, 8.8, { n: 9, amp: 0.08, bands: [[0.80, 0.94, C.cream]] }); collar(b, C.cream, sk, { w: 1.0, d: 4.8, x: 2.3 });
  sash(b, C.gold, sk, 7.8, 4.8, 5.4, 4.9); for (const s of [-1, 1]) b.g().hull(C.gold, [[0, 7, -4.6], [0, 5, -4.6], [s * 5.4, 9.4, -6.4], [s * 6.0, 4.8, -6.2], [s * 3, 7, -8]].map(sk.up), { soft: 2 });
  arms(b, sk, p, { m: C.wine, trim: C.cream, r0: 3.1, r1: 3.7, drop: 3.2, end: 0.84, skin: M.skin, hand: 1.9 });
  const kopf = b.begin();
  head(b, M.skin, sk, { wide: 1.04, jaw: 0.86, chin: 0.78, chinW: 0.90, puff: 1.1, cheek: 0.85, ridge: 0.3, noseL: 0.5, noseW: 0.80, noseO: 0.55, ex: 0.35, ey: -0.08, ew: 0.205, eh: 0.150, tilt: 0.04, iris: ['#4a2412', '#8a5230', '#d0a070'], brow: '#28264a', browW: 0.030, browT: -0.06, browY: 0.03, my: -0.545, mw: 0.12, full: 0.6, smile: 0.7, blush: '#e07060', freckles: 1 }); b.g().ell(M.raven, H([0, 1.8, -2.4]), [R * 0.95, R * 0.99, R * 0.92], { ax: sk.ax });
  locks(b, M.raven, sk, [...[-0.62, -0.40, -0.20, 0, 0.20, 0.40, 0.62].map((x, i) => [[x * 0.5, 0.96, 0.10], [x * 1.05, 0.98, 0.92], [x * 1.12, 0.18 - (i % 2) * 0.10, 1.00 - x * x * 0.35], 0.20]), ...[-1, 1].flatMap(s => [[[s * 0.6, 0.72, 0.2], [s * 1.02, 0.1, 0.46], [s * 0.80, -0.78, 0.50], 0.20], [[s * 0.66, 0.7, 0.0], [s * 1.06, 0.1, 0.20], [s * 0.90, -0.52, 0.20], 0.20], [[s * 0.3, 1.0, 0.0], [s * 0.9, 0.98, -0.1], [s * 0.96, 0.36, -0.34], 0.24], [[s * 0.1, 0.94, 0.0], [s * 0.5, 1.12, -0.6], [s * 0.90, 0.40, -0.44], 0.24]])], { t: p.t, wind: p.wind, sway: 1 });
  // Zwei gewickelte Haarknoten mit abstehenden Spitzen, rote Bänder
  for (const s of [-1, 1]) { const c = [s * R * 1.10, 4.4, -4.6], o = (x, y, z) => H([c[0] + s * x, c[1] + y, c[2] + z]); b.g(); for (let i = 0; i < 5; i++) { const a = i / 5 * TAU + 0.4; b.curl(M.raven, o(-3.4, 0, 0), o(1.6 + cos(a) * 1.6, sin(a) * 6.4, cos(a) * 6.0), o(3.8, sin(a + 0.9) * 3.4, cos(a + 0.9) * 3.4), 2.1, { root: 0.8, full: 0.5, end: 0.2, k: 0.6 }); } for (const [y, z] of [[4.6, 2.4], [-3.4, 3.4]]) b.g().curl(M.raven, o(1, y * 0.5, z * 0.4), o(3.4, y, z), o(6.0, y * 1.7, z * 0.6), 0.9); b.g().prism(C.wine, o(-3.6, 0, 0), o(-1.8, 0, 0), 2.6, 2.4, { n: 6 }); band(b, C.wine, o(-2.4, -1.6, 0), 9, p.t, { wind: p.wind, r: 1.0, ph: s }); }
  b.resize(kopf, sk.neck, 0.86);
}
/** Greta: Händlerin im Kimono mit Haarnadeln und Talismanen */
export function greta(b, p) {
  const sk = skeleton(p, { leg: 39, torso: 26, ref: 23, sh: 9, head: 12, arm: 14.8, k: 0.76 }), H = Hd(sk), R = 12; feet(b, sk, p, C.black, C.rope, 0.84);
  trunk(b, C.wine, sk, { w: 7.0, d: 5.0, waist: 5.4, hips: 6.0 }); gown(b, C.cream, sk, { y0: 4, y1: 3.0, r0: 5.8, r1: 7.8, n: 6, amp: 0.04, t: p.t, wind: p.wind }); gown(b, C.wine, sk, { y0: 6, y1: 5.6, r0: 6.3, r1: 8.6, n: 7, amp: 0.055, t: p.t, wind: p.wind, bands: [[0.72, 0.76, C.gold], [0.80, 0.82, C.gold], [0.92, 1.01, C.wineD]] });
  panel(b, C.wine, [sk.up([2.6, 6, 6.2]), V.add(V.mix(sk.up([2.6, 6, 6.2]), [sk.hip[0] + 1, 6, sk.hip[2] + 8.4], 0.5), [0, 0, 1]), [sk.hip[0] + 0.4, 6.4, sk.hip[2] + 8.8 - p.wind * 0.2]], 2.6, 3.8, [0.3, 0, 1], { n: 1, w: 0.4, bands: [[0.72, 0.76, C.gold], [0.80, 0.82, C.gold], [0.92, 1.01, C.wineD]] });   // übergeschlagene Vorderbahn
  sash(b, C.gold, sk, 12.4, 3.2, 6.8, 5.9); sash(b, C.wineD, sk, 8.6, 7.0, 7.1, 6.2); b.g().hull(C.gold, [[-1.4, 7.8, 6.0], [1.4, 7.8, 6.0], [0, 9.6, 6.6], [0, 6, 6.6], [0, 7.8, 7.6]].map(sk.up), { soft: 1 });
  b.g().hull(C.gold, both(sk, [[5.0, 12.6, -5.6], [5.4, 3.4, -5.6], [4.6, 12, -9.4], [5, 4.2, -9.2], [0, 13.4, -7]]), { soft: 3 }); band(b, C.gold, sk.up([2, 3, -8]), 15, p.t, { wind: p.wind, r: 2.0 });
  collar(b, C.cream, sk, { d: 5.4, w: 1.5 }); collar(b, C.wine, sk, { d: 5.7, w: 0.8, x: 4.3 });
  arms(b, sk, p, { m: C.wine, trim: C.cream, r0: 3.7, r1: 4.0, drop: 9.5, square: 1, end: 0.84, band: 0.09, skin: M.skin, hand: 2.1 });
  const kopf = b.begin();
  head(b, M.skin, sk, { wide: 1.03, jaw: 0.98, chinW: 1.05, puff: 0.7, cheek: 1.15, noseL: 0.9, noseW: 1.15, noseO: 0.95, ew: 0.172, eh: 0.082, tilt: 0.05, bags: 0.35, age: 0.35, iris: ['#1c3c2c', '#3c7c54', '#90c8a0'], brow: '#5a221e', browW: 0.036, browT: 0.02, mw: 0.175, full: 1.35, smile: 0.9, lip: '#a02c34', lipL: '#c4545a', blush: '#d87868' }); b.g().ell(M.auburn, H([0, 1.8, -2.4]), [R * 0.92, R * 0.92, R * 0.90], { ax: sk.ax });
  locks(b, M.auburn, sk, [[[0.16, 1.0, 0.28], [-0.36, 0.98, 0.84], [-0.86, 0.10, 0.74], 0.26], [[0.18, 1.0, 0.26], [-0.62, 0.96, 0.60], [-0.94, 0.04, 0.42], 0.26], [[0.20, 1.0, 0.28], [0.56, 0.92, 0.84], [0.88, 0.08, 0.72], 0.24], [[0.22, 1.0, 0.24], [0.80, 0.88, 0.56], [0.96, 0.04, 0.40], 0.24], [[-0.78, 0.2, 0.40], [-0.98, -0.3, 0.50], [-0.78, -1.05, 0.46], 0.12], [[0.80, 0.2, 0.40], [0.98, -0.3, 0.50], [0.80, -0.95, 0.46], 0.12],
    ...[-0.8, -0.5, -0.2, 0.1, 0.4, 0.7].map(x => [[x * 0.9, 0.96 - x * x * 0.4, 0.24], [x * 1.3, 1.08 - x * x * 0.3, -0.30], [x * 0.35, 1.00, -0.62], 0.20]), ...[-1, 1].flatMap(s => [[[s * 0.90, 0.0, 0.1], [s * 1.06, 0.2, -0.5], [s * 0.24, 0.92, -0.80], 0.22], [[s * 0.70, -0.4, -0.4], [s * 0.80, 0.0, -0.98], [s * 0.14, 0.86, -0.88], 0.24]])], { t: p.t, sway: 0.3 });
  // Hochgesteckter Knoten: drei ineinander gelegte Schlaufen
  for (const [x, y, z, w, h] of [[0, 14.4, -7.4, 6.4, 3.6], [-3.8, 11.6, -9.2, 4.6, 3.0], [3.8, 11.6, -9.2, 4.6, 3.0]]) { b.g(); for (const s of [-1, 1]) b.curl(M.auburn, H([x - s * w, y - 1.6, z]), H([x, y + s * h * 1.3 + 0.8, z + s * 3.6]), H([x + s * w, y - 1.0, z]), 2.5, { root: 0.55, full: 0.5, end: 0.4, k: 0.6 }); }
  for (const s of [-1, 1]) { b.g().prism(C.gold, H([s * 2, 10.4, -6]), H([s * 12.4, 17, -8]), 0.55, 0.7, { n: 4 }); b.g().hull(s < 0 ? M.seal : C.gold, [[0, 0, 0], [2.4, 0.6, 0], [0.6, 2.4, 0], [2.6, 2.8, 0], [1.4, 1.4, 1.2], [1.4, 1.4, -1.2]].map(v => H([s * (12 + v[0]), 16.6 + v[1], -8 + v[2]])), { soft: 1 }); b.g().prism(C.gold, H([s * 13, 16.8, -7.6]), H([s * 13, 12.6, -7.4]), 0.35, 0.3, { n: 4 }); }
  for (let i = 0; i < 5; i++) { const a = i / 5 * TAU; b.g().hull(C.cream, [[0, 0, 0], [cos(a) * 3.2 - sin(a) * 1.2, sin(a) * 3.2 + cos(a) * 1.2, 0.5], [cos(a) * 3.2 + sin(a) * 1.2, sin(a) * 3.2 - cos(a) * 1.2, 0.5], [cos(a) * 4.0, sin(a) * 4.0, 0.2], [cos(a) * 1.8, sin(a) * 1.8, 1.2]].map(v => H([9.0 + v[2] * 0.9, 8.4 + v[1], 4.0 - v[0]])), { soft: 1 }); }   // Blüte
  b.resize(kopf, sk.neck, 0.76); ofuda(b, sk.up([7.2, -3, 4.6]), [0, 1, 0.1], [0.4, 0, 1], 0.8);
}

// ---------- Die Vier aus dem Langen Winter ----------
/** Mira: das Mädchen, das in den Schnee ging. Heller Wintermantel, roter Schal, Laterne */
export function mira(b, p) {
  p = { ...p, hR: V.add(p.hR ?? REST.hR, [-1, 3, 5]) };
  const sk = skeleton(p, { leg: 21, torso: 18, ref: 17, sh: 7, head: 12.2, arm: 10.2, hipw: 4, neck: 2, k: 0.86 }), H = Hd(sk), R = 12.2;
  for (const s of ['R', 'L']) limb(b, sk, s, { up: C.night, low: C.cream, r: 3.5, r1: 2.8, r2: 2.3, shoe: C.leather, sole: C.black, size: 0.76 });
  trunk(b, C.cream, sk, { w: 5.6, d: 4.4, waist: 4.8, hips: 5.2 }); const top = sk.up([0, 7, 0]), low = V.add(sk.up([0, -9, -p.wind * 0.4]), [sin(p.t * TAU) * 0.3, 0, 0]);
  b.g().hose(C.cream, top, V.add(V.mix(top, low, 0.5), [0, 0, 0.6]), low, sk.tx[0], 5.2, 9.2, { n: 9, amp: 0.08, bands: [[0.82, 0.92, C.night]] }); sash(b, C.night, sk, 7.2, 4.8, 5.5, 5.0);
  panel(b, C.cream, [[0.8, 15.5, 3.4], [1.0, 9, 5.2], [1.2, -8, 9.0]].map(sk.up), 1.2, 1.8, sk.tx[2], { n: 1, w: 0.3, bands: [[0.82, 0.92, C.night]] }); for (const y of [12.6, 9.6]) b.g().prism(C.leather, sk.up([-0.4, y, 5.2]), sk.up([2.2, y, 5.4]), 0.55, 0.55, { n: 5 });
  arms(b, sk, p, { m: C.cream, trim: C.night, r0: 3.1, r1: 3.6, drop: 1.0, end: 0.84, skin: M.skin, hand: 1.9, grip: s => s === 'R' ? [0, 0.2, 1] : null });
  // Schal: zweimal um den Hals gelegt, ein Ende weht
  for (const [y, r, z, q] of [[14.8, 5.9, 0.9, 1], [16.6, 5.4, 0.4, -1], [18.0, 4.8, 0, 0.6]]) { const c = sk.up([0, y, z]); b.g().cone(C.wine, V.add(c, V.add(V.mul(sk.tx[1], -1.1), [0.35 * q, 0, -0.35])), V.add(c, V.add(V.mul(sk.tx[1], 1.1), [-0.35 * q, 0, 0.35])), r, r * 0.84, { n: 5, amp: 0.12, amp0: 1, ph: y, crisp: 1, x: sk.tx[0] }); }
  panel(b, C.wine, [sk.up([3, 17, -4]), sk.up([5, 13, -9 - p.wind * 0.5]), sk.up([4 + sin(p.t * TAU) * 1.4, 5, -13 - p.wind])], 1.8, 2.6, [0.6, 0.3, -1], { n: 2, w: 0.5, bands: [[0.88, 0.94, C.cream]] });
  const kopf = b.begin();
  head(b, M.pale, sk, { wide: 1.02, jaw: 0.84, chin: 0.78, chinW: 0.86, puff: 1.1, cheek: 0.8, ridge: 0.2, noseL: 0.45, noseW: 0.74, noseO: 0.5, ex: 0.345, ey: -0.09, ew: 0.205, eh: 0.158, tilt: 0.05, iris: ['#123a66', '#2c74b0', '#90d0f0'], brow: '#a47838', browW: 0.026, browT: -0.16, browY: 0.04, my: -0.545, mw: 0.11, full: 0.6, smile: 0.5, blush: '#e88878' }); b.g().ell(M.blond, H([0, 1.8, -2.4]), [R * 0.95, R * 0.99, R * 0.92], { ax: sk.ax });
  locks(b, M.blond, sk, [...[-0.60, -0.36, -0.12, 0.12, 0.36, 0.60].map((x, i) => [[x * 0.5, 0.96, 0.10], [x * 1.05, 0.98, 0.92], [x * 1.15 + 0.05, 0.20 - (i % 2) * 0.10, 1.00 - x * x * 0.35], 0.21]), ...[-1, 1].flatMap(s => [[[s * 0.6, 0.76, 0.2], [s * 1.02, 0.1, 0.44], [s * 0.82, -1.05, 0.46], 0.20], [[s * 0.5, 0.86, 0.0], [s * 1.10, 0.2, 0.10], [s * 0.94, -1.25, 0.06], 0.26], [[s * 0.4, 0.94, -0.1], [s * 1.08, 0.4, -0.40], [s * 0.84, -1.45, -0.44], 0.30], [[s * 0.2, 1.0, -0.2], [s * 0.72, 0.7, -1.02], [s * 0.50, -1.60, -0.86], 0.34]]), [[0, 1.0, -0.2], [0.05, 0.8, -1.16], [0.04, -1.66, -1.02], 0.36]], { t: p.t, wind: p.wind, sway: 1.2 });
  for (const [y, z, w] of [[9.6, -1.6, 1], [5.6, -4.4, 0.8]]) b.g().hull(C.wine, [[0, 0, 0], [1.4, y - 7.6 + 2.6 * w, z + 1.4 - 0.6], [2.6, y - 7.6 - 0.8, z], [3.0, y - 7.6 + 1.6, z + 2.6], [1.2, y - 7.6 - 1, z + 3]].map(v => H([R * 0.80 + v[0], 7.6 + v[1], v[2]])), { soft: 1.5 });   // Schleife
  b.resize(kopf, sk.neck, 0.86); handLamp(b, sk.haR, p, 3.3);
}
/** Konrad: der Schmied. Breit, Lederschürze, Stirntuch, Hammer am Gürtel */
export function smith(b, p) {
  const sk = skeleton(p, { leg: 37, torso: 29, ref: 24, sh: 13, head: 11.8, arm: 16, hipw: 5.4, k: 0.76 }), H = Hd(sk), R = 11.8;
  for (const s of ['R', 'L']) limb(b, sk, s, { up: C.black, r: 5.8, r1: 4.6, r2: 3.6, shaft: C.leather, cuff: C.leather, shaftY: 0.36, straps: [0.70], strap: C.black, buckle: C.steel, shoe: C.leather, sole: C.black, size: 1.14 });
  trunk(b, C.cream, sk, { w: 11.0, d: 7.4, waist: 8.4, hips: 8.4 }); b.g().hull(C.black, both(sk, [[8.2, 5, 5.4], [8.4, 5, -5.6], [7.6, -4, 5], [7.6, -4, -5.4]]), { soft: 4 });
  // Schürze: Latz und Schurz aus dickem Leder, Träger, Tasche
  panel(b, C.leather, [[0, 19.5, 7.0], [0, 11, 8.6], [0, 3.6, 8.2]].map(sk.up), 5.2, 7.2, sk.tx[2], { n: 1, w: 0.4, th: 0.7 }); const a0 = sk.up([0, 5.4, 8.0]), a1 = [sk.hip[0], sk.hip[1] - 19, sk.hip[2] + 7.4 - p.wind * 0.2]; panel(b, C.leather, [a0, V.add(V.mix(a0, a1, 0.5), [0, 0, 1.6]), a1], 7.6, 8.6, [0, 0, 1], { n: 3, w: 0.7, th: 0.6, bands: [[0.93, 1.01, C.black]] });
  for (const s of [-1, 1]) panel(b, C.leather, [[s * 4.6, 25.4, -3], [s * 6.2, 23.6, 3.4], [s * 4.6, 18.6, 7.6]].map(sk.up), 1.2, 1.2, sk.tx[2], { n: 1, w: 0.2 }); b.g().hull(C.black, both(sk, [[2.6, 13.4, 9.0], [2.6, 9.4, 9.4], [2.2, 13, 9.8], [2.2, 9.8, 10.2]]), { soft: 1 });
  sash(b, C.rope, sk, 6.0, 4.0, 9.0, 8.4, { z: 0.3 });
  arms(b, sk, p, { m: C.cream, trim: C.cream, r0: 5.2, skin: M.skin, hand: 3.1, roll: 1 }); for (const s of ['R', 'L']) { const e = s === 'R' ? sk.elR : sk.elL, h = s === 'R' ? sk.haR : sk.haL; b.g().prism(C.leather, V.mix(e, h, 0.52), V.mix(e, h, 0.88), 4.4, 3.4, { n: 7 }); for (const f of [0.60, 0.78]) b.g().prism(C.black, V.mix(e, h, f - 0.02), V.mix(e, h, f + 0.02), 4.7 - f, 4.7 - f, { n: 7 }); }
  const kopf = b.begin();
  head(b, M.skin, sk, { wide: 1.08, jaw: 1.22, chin: 1.05, chinW: 1.35, cheek: 1.2, ridge: 1.7, noseL: 1.05, noseW: 1.55, noseO: 1.2, hook: 0.3, ew: 0.160, eh: 0.066, big: 0.6, tilt: -0.02, bags: 0.8, lash: 0.7, age: 0.6, iris: ['#2c1810', '#6a3c20', '#b07848'], brow: '#5a221e', browW: 0.066, browT: 0.14, browY: -0.03, scar: [-0.46, 0.34, -0.20, 0.12, 0.010], full: 0.8, smile: -0.2, neckR: 5.2 }); b.g().ell(M.auburn, H([0, 1.6, -2.4]), [R * 0.90, R * 0.90, R * 0.86], { ax: sk.ax });
  // Stirntuch, darüber kurzes, wirres Haar; Vollbart in Strähnen
  b.g().cone(C.wine, H([0, 4.2, -0.6]), H([0, 7.8, -1.2]), R * 0.94, R * 0.88, { n: 5, amp: 0.03, amp0: 1, crisp: 1, x: sk.ax[0] }); for (const x of [0, 1]) band(b, C.wine, H([1 + x * 2, 4.4, -R * 0.94]), 11 + x * 3, p.t, { wind: p.wind * 0.6, r: 1.3, x: 1 + x * 2, ph: x });
  locks(b, M.auburn, sk, [...Array.from({ length: 9 }, (_, i) => { const a = i / 9 * TAU + 0.35; return [[sin(a) * 0.30, 0.96, cos(a) * 0.30 - 0.05], [sin(a) * 0.78, 1.16, cos(a) * 0.78 - 0.05], [sin(a) * 1.02, 0.72 + (i % 2) * 0.14, cos(a) * 0.98 - 0.05], 0.24]; }), [[0, 0.9, 0.1], [0.1, 1.28, 0.1], [0.34, 1.26, -0.2], 0.16], [[-0.2, 0.9, -0.2], [-0.2, 1.26, -0.3], [-0.42, 1.18, -0.6], 0.16]], { t: p.t, sway: 0.3 });
  const bart = Array.from({ length: 9 }, (_, i) => (i - 4) / 4); locks(b, M.auburn, sk, [...bart.map((x, i) => [[x * 0.62, -0.56 + x * x * 0.44, 0.72 - x * x * 0.52], [x * 0.70, -0.80 + x * x * 0.30, 0.98 - x * x * 0.62], [x * 0.42, -1.22 + x * x * 0.42 + (i % 2) * 0.06, 0.72 - x * x * 0.36], 0.20]), [[0.04, -0.42, 0.94], [0.26, -0.42, 0.94], [0.42, -0.72, 0.70], 0.10], [[-0.04, -0.42, 0.94], [-0.26, -0.42, 0.94], [-0.42, -0.72, 0.70], 0.10]], { t: p.t, sway: 0.2 });
  b.resize(kopf, sk.neck, 0.76);
  const g = sk.up([10.4, 2, -1]); b.g().prism(M.wood, V.add(g, [0, 5, 0]), V.add(g, [1, -12, 1]), 1.1, 1.0, { n: 5 }); b.g().hull(C.steel, [[-2.6, 8.6, 5.4], [2.6, 8.6, 5.4], [-2.6, 3.8, 5.4], [2.6, 3.8, 5.4], [-2.2, 8, -3], [2.2, 8, -3], [-2.2, 4.4, -3], [2.2, 4.4, -3], [0, 6.2, -6.4]].map(v => V.add(g, v)), { soft: 1.5 });
}
/** Aldric: der Kornhändler. Langer Mantel, Kappe, Rechnungsbuch unter dem Arm */
export function trader(b, p) {
  p = { ...p, hL: [9, 44, 9] };
  const sk = skeleton(p, { leg: 40, torso: 26, ref: 23, sh: 9, head: 11.6, arm: 15, k: 0.76 }), H = Hd(sk), R = 11.6; feet(b, sk, p, C.black, C.leather, 0.9);
  trunk(b, C.black, sk, { w: 7.0, d: 5.0, waist: 5.4, hips: 6.0 }); gown(b, C.black, sk, { y0: 6, y1: 3.2, r0: 5.6, r1: 7.8, t: p.t, wind: p.wind });
  // Mantel: hinten Bahnen bis zur Wade, vorn zwei Schöße mit Goldborte
  tails(b, sk, { n: 5, w: 7.0, flare: 0.34, top: 20, back: 4.6, wind: p.wind, t: p.t, len: () => 45, mats: () => C.violet, bands: [[0.88, 0.93, C.gold]], r0: 2.8, r1: 3.8 });
  b.g().hull(C.violet, both(sk, [[3.6, 24, -2.4], [8.6, 21, -0.8], [8.2, 14, -4.6], [6.6, 5, -4.6], [3, 15, -6.6], [3, 5, -6]]), { soft: 4 });
  for (const s of [-1, 1]) { const a = sk.up([s * 5.6, 22.6, 0.6]), c = [sk.hip[0] + s * 6.4, 10, sk.hip[2] + 5.4 - p.wind * 0.3]; panel(b, C.violet, [a, V.add(V.mix(a, c, 0.5), [s * 0.6, 0, 3.0]), c], 2.8, 4.0, [s * 0.8, 0, 1], { n: 2, w: 0.8, bands: [[0.88, 0.93, C.gold]] }); const g0 = sk.up([s * 3.4, 22, 3.6]), g1 = [sk.hip[0] + s * 3.0, 10.4, sk.hip[2] + 8.4 - p.wind * 0.3]; panel(b, C.gold, [g0, V.add(V.mix(g0, g1, 0.5), [0, 0, 1.6]), g1], 0.8, 0.9, [s * 0.4, 0, 1], { n: 1, w: 0.15 }); }
  sash(b, C.violet, sk, 6.4, 3.8, 6.0, 5.6); b.g().hull(C.gold, [[-1.5, 6.6, 5.6], [1.5, 6.6, 5.6], [-1.5, 3.8, 5.6], [1.5, 3.8, 5.6], [0, 5.2, 6.8]].map(sk.up), { soft: 1 });
  for (let i = 0; i < 8; i++) { const a = i / 8 * TAU, c = q => sk.up([sin(a + q) * 5.4, 21.6, cos(a + q) * 5.0 - 0.4]); b.g().hull(C.cream, [c(-0.42), c(0.42), sk.up([sin(a) * 7.4, 20.4, cos(a) * 6.8 - 0.4]), sk.up([sin(a) * 4.4, 24.6, cos(a) * 4.2 - 0.8]), sk.up([sin(a) * 3, 21, cos(a) * 3])], { soft: 1.5, k: 0.4 }); }   // Pelzkragen
  arms(b, sk, p, { m: C.violet, trim: C.gold, r0: 3.8, r1: 4.2, drop: 3.4, end: 0.82, skin: M.sallow, hand: 2.1 });
  const bk = V.add(sk.haL, [-1.5, 2, 2.4]), B = (x, y, z) => V.add(bk, V.add(V.add(V.mul(sk.tx[0], x), V.mul(sk.tx[1], y)), V.mul(sk.tx[2], z))); b.g().hull(M.paper, [-1, 1].flatMap(s => [B(-4.4, s * 6.0, 1.2), B(4.9, s * 6.0, 1.2), B(-4.4, s * 6.0, -1.2), B(4.9, s * 6.0, -1.2)]), { soft: 0.5 }); for (const z of [-1.6, 1.6]) b.g().hull(C.wineD, [-1, 1].flatMap(s => [B(-5.2, s * 6.8, z - 0.35), B(5.2, s * 6.8, z - 0.35), B(-5.2, s * 6.8, z + 0.35), B(5.2, s * 6.8, z + 0.35)]), { soft: 0.5 }); b.g().hull(C.wineD, [-1, 1].flatMap(s => [B(-5.4, s * 6.8, 1.9), B(-5.4, s * 6.8, -1.9), B(-4.6, s * 6.8, 1.9), B(-4.6, s * 6.8, -1.9)]), { soft: 1 }); for (const y of [-1, 1]) b.g().hull(C.gold, [B(3.4, y * 4.6, 2.0), B(5.5, y * 4.6, 2.0), B(5.5, y * 7.0, 2.0), B(5.2, y * 6.6, 2.5), B(5.2, y * 6.6, 1.2)], { soft: 0.4 });
  const kopf = b.begin();
  head(b, M.sallow, sk, { wide: 0.90, jaw: 0.84, chin: 1.25, chinW: 0.74, cheek: 1.30, gaunt: 1.0, ridge: 1.1, noseL: 1.7, noseW: 0.84, noseO: 1.4, hook: 0.9, ew: 0.168, eh: 0.060, big: 0.65, tilt: 0.16, bags: 0.9, age: 0.45, iris: ['#3c3010', '#9a7820', '#e8cc60'], brow: '#28264a', browW: 0.030, browT: 0.18, browL: 0.95, full: 0.5, mw: 0.165, smile: -0.35 }); b.g().ell(M.raven, H([0, 1.6, -2.4]), [R * 0.90, R * 0.90, R * 0.86], { ax: sk.ax });
  locks(b, M.raven, sk, [...[-1, 1].flatMap(s => [[[s * 0.30, 0.76, 0.66], [s * 0.72, 0.52, 0.78], [s * 0.66, -0.10, 0.84], 0.15], [[s * 0.5, 0.7, 0.4], [s * 0.98, 0.3, 0.46], [s * 0.80, -0.42, 0.54], 0.20], [[s * 0.6, 0.6, 0.0], [s * 1.02, 0.1, 0.1], [s * 0.62, -0.50, -0.56], 0.26], [[s * 0.5, 0.6, -0.4], [s * 0.86, 0.1, -0.76], [s * 0.20, -0.52, -0.86], 0.28]]), [[0, -0.3, -0.84], [0.06, -0.9, -1.10], [sin(p.t * TAU) * 0.08, -1.9, -0.98], 0.20]], { t: p.t, sway: 0.5 }); b.g().prism(C.gold, H([0, -5.2, -R * 0.86]), H([0, -7.6, -R * 0.94]), 2.0, 1.8, { n: 6 });
  // Kappe: achteckig, mit Goldrand und Quaste
  b.g().prism(C.violet, H([0, 5.4, -1.2]), H([0, 14, -1.8]), R * 0.94, R * 0.70, { n: 8, soft: 0.35 }); b.g().prism(C.gold, H([0, 5.2, -1.2]), H([0, 7.4, -1.3]), R * 0.98, R * 0.95, { n: 8, soft: 0.35 }); b.g().prism(C.gold, H([0, 13.6, -1.8]), H([0, 15.6, -2]), 1.4, 0.4, { n: 5 }); panel(b, C.gold, [H([0, 14.8, -2]), H([8.6, 14.6, -2]), H([10.4 + sin(p.t * TAU) * 0.6, 4, -2.4])], 0.4, 0.9, sk.hf([1, 0.4, 0]), { n: 1, w: 0.1 });
  for (const s of [-1, 1]) b.g().curl(M.raven, H([s * 0.6, -4.2, 11.0]), H([s * 4.6, -3.8, 11.0]), H([s * 6.6, -6.8, 8.6]), 0.7, { root: 0.8 }); b.g().curl(M.raven, H([0, -9.0, 8.2]), H([0, -11.4, 9.4]), H([0.4, -15, 7.8]), 1.2, { root: 0.8 });
  b.resize(kopf, sk.neck, 0.76);
}
/** Wendel: der Torwächter. Strohhut, Wachmantel, Spieß */
export function warden(b, p) {
  p = { ...p, hR: [-15, 42, 10], wep: [0, 1, 0] };
  const sk = skeleton(p, { leg: 41, torso: 27, ref: 23, sh: 10.6, head: 11.4, arm: 15.4, k: 0.76 }), H = Hd(sk), R = 11.4;
  for (const s of ['R', 'L']) { const S = limb(b, sk, s, { up: C.black, r: 4.8, r1: 3.8, r2: 2.8, shaft: C.night, cuff: C.night, shaftY: 0.16, shoe: C.leather, sole: C.rope, size: 0.98 }); for (const g of [-1, 1]) for (let i = 0; i < 3; i++) b.g().prism(C.rope, S([g * 3.4, 0.36 + i * 0.18, 1.6]), S([-g * 3.0, 0.54 + i * 0.18, 2.2]), 0.4, 0.4, { n: 4 }); }   // geschnürte Gamaschen
  trunk(b, C.night, sk, { w: 8.0, d: 5.6, waist: 6.2, hips: 6.8 }); gown(b, C.night, sk, { y0: 6, y1: sk.hip[1] - 17, r0: 6.4, r1: 9.6, n: 9, t: p.t, wind: p.wind, bands: [[0.84, 0.92, C.wine]] }); collar(b, C.cream, sk, { d: 5.4, w: 1.1 });
  // Brustpanzer aus geschnürten Platten, Schulterstücke
  for (let i = 0; i < 4; i++) { const y = 17.6 - i * 3.1, w = 6.2 - i * 0.2; b.g().hull(i % 2 ? C.lacquer : C.steel, both(sk, [[w, y + 1.7, 3.8], [w, y - 1.7, 4.2], [0, y + 1.9, 7.0], [0, y - 1.7, 7.6], [w * 0.7, y, 3]]), { soft: 2 }); if (i < 3) for (const x of [-3.6, 0, 3.6]) b.g().prism(C.wine, sk.up([x, y - 0.6, 7.2 - Math.abs(x) * 0.42]), sk.up([x, y - 2.6, 7.7 - Math.abs(x) * 0.42]), 0.5, 0.5, { n: 4 }); }
  for (const s of [-1, 1]) panel(b, C.leather, [[s * 4.4, 23.6, -3], [s * 5.8, 22, 3], [s * 4.8, 18.4, 5.6]].map(sk.up), 1.0, 1.0, sk.tx[2], { n: 1, w: 0.2 });
  sash(b, C.rope, sk, 7.0, 5.4, 7.4, 6.8); sash(b, C.rope, sk, 5.4, 3.8, 7.3, 6.7); band(b, C.rope, sk.up([3.4, 4.6, 6.6]), 12, p.t, { wind: p.wind * 0.3, r: 0.9, fwd: 1, out: [0, 0, 1] });
  arms(b, sk, p, { m: C.night, trim: C.wine, r0: 4.2, r1: 4.4, drop: 3.0, end: 0.78, skin: M.skin, hand: 2.5, grip: s => s === 'R' ? [0, 1, 0] : null });
  for (const s of ['R', 'L']) for (let i = 2; i >= 0; i--) { const q = s === 'R' ? -1 : 1, o = V.add(s === 'R' ? sk.shR : sk.shL, sk.tilt([q * (2.2 + i * 1.0), 3.4 - i * 2.6, 0.2])), w = 4.4 + i * 0.2; b.g().hull(i % 2 ? C.steel : C.lacquer, [[0, 1.5, -w], [0, 1.5, w], [q * 1.6, 1.3, -w * 0.6], [q * 1.6, 1.3, w * 0.6], [q * 0.4, -1.7, -w], [q * 0.4, -1.7, w], [q * 2.4, -1.7, -w * 0.6], [q * 2.4, -1.7, w * 0.6], [-q, 0, 0]].map(v => V.add(o, sk.tilt(v))), { soft: 2 }); }
  const kopf = b.begin();
  head(b, M.skin, sk, { wide: 0.98, jaw: 1.12, chinW: 1.12, cheek: 1.2, gaunt: 0.6, ridge: 1.5, noseL: 1.2, noseW: 1.2, noseO: 1.15, hook: 0.6, ew: 0.162, eh: 0.062, big: 0.45, tilt: -0.08, bags: 0.8, lash: 0.6, age: 1, iris: ['#1c2c3c', '#4c7490', '#a0c4dc'], brow: '#8088b0', browW: 0.058, browT: 0.04, browY: -0.02, scar: [-0.10, 0.30, -0.52, -0.36, 0.012], stubble: '#8088b0', full: 0.6, smile: -0.4 }); b.g().ell(M.white, H([0, 1.4, -2.4]), [R * 0.90, R * 0.88, R * 0.86], { ax: sk.ax });
  locks(b, M.white, sk, [...[-1, 1].flatMap(s => [[[s * 0.6, 0.5, 0.3], [s * 0.96, 0.1, 0.44], [s * 0.78, -0.50, 0.56], 0.16], [[s * 0.6, 0.5, 0.0], [s * 1.0, 0.0, 0.06], [s * 0.84, -0.66, 0.0], 0.24], [[s * 0.5, 0.5, -0.4], [s * 0.86, 0.0, -0.74], [s * 0.56, -0.86, -0.66], 0.28], [[s * 0.03, -0.44, 0.94], [s * 0.26, -0.44, 0.92], [s * 0.44, -0.80, 0.70], 0.09]]), [[0, 0.5, -0.6], [0, 0, -1.02], [0.1, -0.92, -0.82], 0.30], ...[-0.8, -0.4, 0, 0.4, 0.8].map(x => [[x * 0.34, -0.80 + x * x * 0.16, 0.76 - x * x * 0.16], [x * 0.40, -1.00 + x * x * 0.16, 0.86 - x * x * 0.2], [x * 0.18, -1.42 + x * x * 0.36, 0.66], 0.13])], { t: p.t, sway: 0.4 });
  // Strohhut: Lagen aus Halmen mit ausgefranstem Rand, Kinnschnur
  b.g().hose(C.straw, H([0, 4.2, -0.2]), H([0.1, 10.8, -0.4]), H([0, 15.4, -0.6]), sk.ax[0], R * 1.66, 0.8, { n: 26, amp: 0.035, amp0: 1, bands: [[0.0, 0.05, C.leather], [0.30, 0.33, C.leather], [0.62, 0.65, C.leather]] }); for (let i = 0; i < 18; i++) { const a = i / 18 * TAU, r = R * 1.62, L = 1.8 + 1.4 * Math.abs(sin(i * 2.7)); b.g().prism(C.straw, H([sin(a) * r, 4.6, cos(a) * r]), H([sin(a + 0.06) * (r + L), 4.0 - L * 0.5, cos(a + 0.06) * (r + L)]), 0.6, 0.1, { n: 3 }); }
  for (const s of [-1, 1]) panel(b, C.wine, [H([s * 8.6, 4, 4]), H([s * 8.0, -4, 6]), H([s * 1.6, -11.4, 7])], 0.5, 0.5, sk.hf([s, 0, 0.5]), { n: 1, w: 0.1, th: 0.3 });
  b.resize(kopf, sk.neck, 0.76);
  const h = sk.haR; b.g().prism(M.wood, [h[0], 1, h[2]], V.add(h, [0, 48, 0]), 1.2, 1.1, { n: 6 }).blade(M.steel, V.add(h, [0, 48, 0]), V.add(h, [0, 63, 0]), [0, 0, 1], 2.6, 1.1, { tip: 5 }); b.g().prism(C.gold, V.add(h, [0, 46.6, 0]), V.add(h, [0, 48.6, 0]), 1.9, 1.6, { n: 6 }); for (let i = 0; i < 5; i++) { const a = i / 5 * TAU; b.g().curl(C.wine, V.add(h, [0, 46.8, 0]), V.add(h, [cos(a) * 3.2, 45.6, sin(a) * 3.2]), V.add(h, [cos(a) * 2.2 + sin(p.t * TAU) * 0.5, 40.6, sin(a) * 2.2]), 0.9); }
}
