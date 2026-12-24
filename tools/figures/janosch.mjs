// Janosch: Dämonenjäger im hellen Mantel. Silbernes Haar, goldene Augen, ein Stab mit
// großem Ring. Nichts an ihm ist überirdisch, und doch: Mantelbahnen wie Schwungfedern,
// der Ring steht oft genau hinter seinem Kopf. Er sagt nie, was er ist.
// Seine Posen stehen in people.mjs (mageSheets).
import { V, smooth } from './engine.mjs';
import { skeleton } from './rig.mjs';
import { head, locks } from './head.mjs';
import { M, ofuda } from './people.mjs';
import { along, mir } from './parts.mjs';
import { C, band, hand, limb, panel, sash, sleeve, tails, trunk } from './clothes.mjs';

const TAU = Math.PI * 2, sin = Math.sin, cos = Math.cos;
const JS = { leg: 45, torso: 28.5, ref: 24, sh: 10.4, head: 12.4, arm: 16.6, hipw: 5, k: 0.735 };

/** Mantel: hinten zwei Lagen spitzer Bahnen, vorn offen, Schulterlage aus Federzungen, hoher Kragen */
function coat(b, sk, p) {
  const { wind, up } = p, both = pts => [...pts, ...mir(-1, pts)].map(sk.up);
  tails(b, sk, { n: 7, w: 7.8, flare: 0.62, top: 20, back: 4.8, wind, up, t: p.t, lift: 26, len: u => 58 * (1 - 0.20 * Math.abs(u)), mats: () => C.ivory, bands: [[0.86, 1.01, C.night]], r0: 2.4, r1: 3.6, tip: 0.26, folds: 1, fold: 1.0 });
  tails(b, sk, { n: 6, w: 7.2, flare: 0.55, top: 20.5, back: 6.2, wind: wind * 1.1, up, t: p.t, ph: 0.8, lift: 24, len: u => 38 * (1 - 0.14 * Math.abs(u)), mats: () => C.ivory, bands: [[0.88, 1.01, C.gold]], r0: 2.2, r1: 3.4, tip: 0.28, folds: 1, fold: 0.9 });
  b.g().hull(C.ivory, both([[4.2, 25.6, -2.6], [9.6, 22.8, -0.8], [8.8, 16, -4.8], [6.8, 5, -4.8], [3.2, 4, -6.4], [3, 17, -7.2]]), { soft: 4 });
  for (const s of [-1, 1]) {
    const k = s < 0 ? [sk.hipR, sk.knR] : [sk.hipL, sk.knL], hem = V.add(V.mix(...k, 0.98), [s * 3.8, -3, 1.6 - wind * 0.55]);
    panel(b, C.ivory, [sk.up([s * 5.8, 24.6, -0.6]), V.add(sk.up([s * 7.6, 9, 6.0]), [0, 0, -wind * 0.1]), hem], 3.0, 4.4, sk.tilt([s * 0.75, 0, 1]), { n: 2, w: 0.9, tip: 0.14, bands: [[0.88, 1.01, C.gold]] });
    panel(b, C.ivory, [sk.up([s * 8.2, 22.6, -1.6]), V.add(sk.up([s * 9.4, 8, 1.6]), [0, 0, -wind * 0.15]), V.add(hem, [s * 2.4, 2, -5 - wind * 0.1])], 3.0, 4.2, sk.tilt([s, 0, 0.35]), { n: 2, w: 0.8, tip: 0.16, bands: [[0.88, 1.01, C.gold]] });
    // Aufschlag und Stehkragen, innen nachtblau
    panel(b, C.night, [[s * 4.0, 25.6, 0.8], [s * 5.0, 18.5, 5.6], [s * 5.4, 9, 6.6]].map(sk.up), 1.9, 0.9, sk.tilt([s * 0.35, 0, 1]), { n: 1, w: 0.3 });
    b.g().hull(C.ivory, [[s * 1.8, 24, -5.2], [s * 5.6, 23.6, -1.4], [s * 4.6, 23.2, 2.6], [s * 2.2, 29.6, -6.0], [s * 6.2, 30.2, -2.6], [s * 5.8, 27.2, 2.0], [s * 5.0, 24, -4.2]].map(sk.up), { soft: 1.5 });
    b.g().hull(C.night, [[s * 1.6, 25, -4.2], [s * 4.6, 24, -0.8], [s * 3.8, 23.6, 2.8], [s * 2.0, 29.2, -5.0], [s * 5.4, 29.8, -2.0], [s * 5.0, 27.0, 2.3], [s * 3, 25, -1]].map(sk.up), { soft: 1 });
  }
}
/** Arm: gefalteter Ärmel mit Aufschlag, Schulterlage aus drei Federzungen, Handschuh */
function arm(b, sk, p, side) {
  const r = side === 'R', q = r ? -1 : 1, S1 = r ? sk.shR : sk.shL, e = r ? sk.elR : sk.elL, h = r ? sk.haR : sk.haL, F = along(e, h, sk.tilt([q, 0.4, 0.2])), { wind, up } = p;
  sleeve(b, C.ivory, V.add(S1, [0, 0.3, 0]), e, 4.3, 3.9, { neck: [[q * 3.4, 25.0, -1.6], [q * 5.0, 19, -3.0], [q * 5.2, 19, 1.8]].map(sk.up), y0: -0.10, y1: 1.05, n: 6, front: sk.tx[2] });
  sleeve(b, C.ivory, V.mix(e, h, -0.10), V.mix(e, h, 0.66), 3.9, 4.3, { n: 6, trim: C.gold, band: 0.10, front: sk.tx[2], drop: 1.4, wind });
  b.g().prism(C.leather, V.mix(e, h, 0.58), V.mix(e, h, 0.95), 2.9, 2.2, { n: 6 }); b.g().prism(C.silver, F([0, 0.84, 0]), F([0, 0.88, 0]), 2.65, 2.6, { n: 7 });
  hand(b, C.leather, e, h, { size: 2.45, grip: r ? V.norm(p.wep) : null, sign: !r && p.b > 0.5, thumb: q, back: sk.tilt([q, 0.4, 0.2]) });
  const d0 = V.norm(V.sub(e, S1)); for (let i = 0; i < 5; i++) {
    const a = -1.0 + i * 0.5, o0 = V.add(S1, sk.tilt([q * (cos(a) * 2.2 - 2.6), 4.0 - Math.abs(a) * 0.5, sin(a) * 4.2])), o1 = V.add(V.add(o0, V.mul(d0, 15 - Math.abs(a) * 2.2)), sk.tilt([q * (5.4 + up * 6), up * 6, -wind * 0.12]));
    panel(b, i % 2 ? C.cream : C.ivory, [o0, V.add(V.mix(o0, o1, 0.5), sk.tilt([q * 2.0, 2.2, 0])), o1], 1.9, 2.3, sk.tilt([q, 0.35, sin(a) * 0.8]), { n: 1, w: 0.5, tip: 0.42, th: 0.45 });
  }
}
/** Ringstab: schlanker, dunkler Schaft, großer Ring mit Lichtfaden und zwei losen Ringen */
function staff(b, sk, p) {
  const h = sk.haR, d = V.norm(p.wep), at = f => V.add(h, V.mul(d, f)), sd = V.norm(V.cross(d, [0.3, 0, 1])), n = V.cross(sd, d), foot = Math.max(-38, -(h[1] - 1) / Math.max(d[1], 0.2)), glow = p.a + p.c;
  b.g().prism(C.night, at(foot), at(23), 1.15, 1.3, { n: 6, bands: [[0.0, 0.05, C.gold], [0.52, 0.56, C.gold], [0.94, 1.01, C.gold]] });
  b.g().hull(C.gold, [[1.6, 21, 0], [-1.6, 21, 0], [0, 21, 1.6], [0, 21, -1.6], [3.0, 24.5, 0], [-3.0, 24.5, 0], [0, 24, 1.3], [0, 24, -1.3], [0, 27, 0]].map(v => V.add(at(v[1]), V.add(V.mul(sd, v[0]), V.mul(n, v[2])))), { soft: 2 });
  // Der Ring ist zur Spitze hin offen und läuft dort dünn aus
  const mid = at(35), arcR = 10.4, N = 28, q = (a, r = arcR) => V.add(mid, V.add(V.mul(sd, sin(a) * r), V.mul(d, cos(a) * r))), thick = f => 0.55 + 0.95 * sin(f * Math.PI), ang = f => 0.34 + f * (TAU - 0.68); b.g();
  for (let i = 0; i < N; i++) b.cap(C.gold, q(ang(i / N)), q(ang((i + 1) / N)), thick(i / N), thick((i + 1) / N));
  for (const s of [-1, 1]) b.g().prism(C.gold, q(s * 2.2, arcR + 0.6), q(s * 2.36, arcR + 4.2), 0.9, 0.15, { n: 4, up: n });
  b.g().ring(M.halo, mid, n, arcR - 2.3, 0.45 + 0.35 * glow);
  for (const s of [-1, 1]) b.g().ring(C.gold, V.add(mid, V.add(V.mul(sd, s * (arcR - 1.2)), V.add(V.mul(d, -arcR * 0.55), [sin(p.t * TAU + s) * 0.6, -2.2, 0]))), n, 2.6, 0.5);
  b.light(mid, '#ffcc70', 30 + glow * 14, 0.55 + glow * 0.5).mark('tip', mid).mark('hand', V.add(sk.haL, [0, 5, 2]));
}
/** p ist die Haltung (siehe REST in rig.mjs) */
export function janosch(b, p) {
  const sk = skeleton(p, JS), R = JS.head, wind = p.wind, up = p.up;
  coat(b, sk, p);
  // Jägerkluft: dunkle Hose, hohe Stiefel mit Stulpe und Schnallen
  for (const s of ['R', 'L']) limb(b, sk, s, { up: C.black, r: 4.9, r1: 3.8, r2: 2.9, shaft: C.leather, cuff: C.leather, straps: [0.46, 0.72], strap: C.black, buckle: C.silver, shoe: C.leather, sole: C.black, size: 1.0 });
  b.g().hull(C.black, [...mir(1, [[6, 4, 4.2], [6.2, 4, -4.4], [6.4, -4, 3.6], [6.4, -4, -4.4]]), ...mir(-1, [[6, 4, 4.2], [6.2, 4, -4.4], [6.4, -4, 3.6], [6.4, -4, -4.4]])].map(sk.up), { soft: 4 });
  // Rumpf: nachtblaue Weste mit Silberschließen, Schärpe wie Helens Obi, Gurt quer darüber
  trunk(b, C.night, sk, { w: 7.8, d: 5.4, waist: 5.8, hips: 6.0 });
  for (let i = 0; i < 4; i++) { const y = 11 + i * 3.0, z = 5.5 + (i > 0 && i < 3 ? 0.4 : 0); b.g().hull(C.silver, [[-2.4, y + 0.5, z - 0.3], [2.4, y + 0.5, z - 0.3], [-2.4, y - 0.5, z - 0.3], [2.4, y - 0.5, z - 0.3], [0, y + 0.9, z + 0.4], [0, y - 0.9, z + 0.4]].map(sk.up), { soft: 0.6 }); }
  sash(b, C.wine, sk, 8.6, 5.0, 6.7, 5.8); sash(b, C.wineD, sk, 5.2, 2.0, 6.9, 6.0); sash(b, C.gold, sk, 5.8, 5.0, 7.0, 6.1); band(b, C.wine, sk.up([4.5, 4, 4.4]), 25, p.t, { wind: wind * 0.6, up, r: 1.8, x: 1.5, fwd: 1, out: [0.3, 0, 1] }); band(b, C.wineD, sk.up([3.2, 4, 5.2]), 18, p.t, { wind: wind * 0.6, up, r: 1.6, x: 0.4, ph: 1, fwd: 1, out: [0, 0, 1] });
  for (const s of ['L', 'R']) arm(b, sk, p, s);
  for (const x of [-6.2, -3.4]) ofuda(b, sk.up([x, -1.5, 6.2]), [0.05, 1, 0.12 + wind * 0.02], [-0.2, 0, 1], 0.72);   // Bannzettel am Gürtel
  const kopf = b.begin();
  head(b, M.porcelain, sk, { neckR: 4.9, wide: 0.95, jaw: 1.00, chin: 1.16, chinW: 1.20, cheek: 1.14, ridge: 1.0, puff: 0, gaunt: 0.30, noseL: 1.5, noseO: 1.16, noseW: 1.0, hook: 0.5, ex: 0.325, ey: -0.075, ew: 0.170, eh: 0.072, big: 0.36, tilt: 0.13, lid: 0.7, lash: 0.30, iris: ['#6a3404', '#e09a1c', '#ffe680'], halo: '#fffbe0', ink: '#241a2e', white: '#f4f0ec', brow: '#5a5266', browW: 0.043, browT: 0.09, browY: -0.062, browL: 1.0, warm: '#dcb0a4', my: -0.600, full: 0.3, mw: 0.155, smile: 0.05, smirk: 0.55, mouth: p.mouth, eye: p.eye * 0.90 + 0.02 });
  b.g().ell(M.silver, V.add(sk.head, sk.hf([0, R * 0.26, -R * 0.23])), [R * 0.90, R * 0.84, R * 0.88], { ax: sk.ax });
  // Kurz gestuft und wild: Pony vom Scheitel links in spitzen Strähnen über Stirn und Schläfen, die Seiten
  // enden über dem Kiefer, nur im Nacken bleibt es lang. Wurzeln liegen knapp unter der Haarkappe.
  const root = (x, z, d = 0.04) => [x, 0.26 - d + 0.84 * Math.sqrt(Math.max(1 - ((z + 0.23) ** 2 + x * x) / 0.80, 0)), z];
  const pony = [[0.20, 0.26, -0.58, 1.18, 0.76, -0.86, 0.02, 0.72, 0.30], [0.22, 0.32, -0.28, 1.22, 0.90, -0.58, 0.10, 0.90, 0.26], [0.24, 0.36, 0.02, 1.20, 0.92, -0.14, -0.02, 0.97, 0.18], [0.23, 0.34, -0.06, 1.12, 0.92, -0.32, 0.28, 0.93, 0.13], [0.14, 0.16, -0.98, 1.06, 0.46, -0.92, -0.42, 0.54, 0.26],
    [0.27, 0.34, 0.50, 1.18, 0.84, 0.46, 0.20, 0.90, 0.17], [0.28, 0.28, 0.76, 1.12, 0.70, 0.78, 0.00, 0.72, 0.25], [0.28, 0.16, 1.02, 0.98, 0.36, 0.94, -0.42, 0.36, 0.26]];
  const fall = [[0.10, 0.02, 1.20, 0.82, 0.26, 0.98, -0.50, 0.32, 0.26], [0.10, -0.04, 1.26, 0.74, 0.08, 1.02, -0.74, 0.06, 0.28], [0.16, -0.10, 1.30, 0.68, -0.14, 0.94, -0.96, -0.20, 0.32], [0.14, -0.18, 1.32, 0.66, -0.46, 0.82, -1.22, -0.50, 0.34], [0.10, -0.30, 1.18, 0.70, -0.88, 0.62, -1.46, -0.74, 0.38], [0.08, -0.36, 0.86, 0.80, -1.28, 0.40, -1.40, -0.94, 0.38], [0.02, -0.40, 0.40, 0.86, -1.54, 0.16, -1.70, -1.04, 0.42]];
  const H = { t: p.t, wind, up, sway: 1 };
  locks(b, M.silver, sk, [-1, 1].flatMap(s => fall.map((v, i) => [root(s * v[0], v[1], 0.12), [s * v[2], v[3], v[4]], [s * v[5], v[6] + 0.10 * sin(i * 2.3 + s), v[7]], v[8]])), H);
  // Oberkopf: vom Scheitel nach hinten gelegt, einzelne Spitzen stehen ab
  locks(b, M.silver, sk, [[0.24, 0.10, 0.10, -0.50], [0.22, 0.16, -0.36, -0.40], [0.18, 0.20, -0.74, -0.20], [0.28, 0.14, 0.52, -0.42], [0.30, 0.20, 0.84, -0.22]].map(([x, z, e, ez]) => [root(x, z, 0.12), [x * 0.4 + e * 0.6, 1.26 - e * e * 0.36, ez * 0.4], [e * 1.06, 0.58 - e * e * 0.4, ez * 1.75], 0.26]), { ...H, n: 3, th: 0.12, tip: 0.4 });
  locks(b, M.silver, sk, [[[-0.42, 0.06], [-0.86, 1.10, 0.02], [-1.08, 0.50, -0.06], 0.20], [[-0.30, -0.16], [-0.72, 1.22, -0.46], [-1.02, 0.70, -0.74], 0.22], [[0.04, -0.24], [0.04, 1.26, -0.80], [-0.14, 0.86, -1.22], 0.24], [[0.36, -0.16], [0.74, 1.22, -0.50], [1.00, 0.72, -0.78], 0.22], [[0.52, 0.06], [0.90, 1.06, 0.0], [1.10, 0.46, -0.10], 0.20]].map(([a, c, e, w]) => [root(...a, 0.16), c, e, w]), { ...H, n: 3, tip: 0.7 });
  locks(b, M.silver, sk, pony.map(v => [root(v[0], v[1]), v.slice(2, 5), v.slice(5, 8), v[8]]), { ...H, wind: wind * 0.3, n: 3, tip: 0.6 });   // Wind hebt den Pony kaum, sonst weht er in die Stirn
  // Ohrring: eine einzelne kleine Feder
  { const e0 = V.add(sk.head, sk.hf([R * 0.80, -R * 0.30, 0.6])); b.g().ball(C.gold, e0, 0.7).blade(M.cream, V.add(e0, [0, -0.8, 0]), V.add(e0, [0.6 + sin(p.t * TAU) * 0.5, -8.5 + up * 6, -wind * 0.12]), sk.hf([0, 0, 1]), 1.5, 0.5, { tip: 2.2, curve: 1.2 }); }
  b.resize(kopf, sk.neck, JS.k);
  staff(b, sk, p);
  // Beim Zaubern kreisen Bannzettel, dazwischen einzelne Federn
  if (p.a > 0.05) for (let i = 0; i < 6; i++) { const a = p.t * TAU + i / 6 * TAU, r = 29 * p.a, c = V.add(sk.chest, [cos(a) * r, 4 + sin(a * 2 + i) * 3, sin(a) * r]); if (i % 2) ofuda(b, c, [sin(a) * 0.12, 1, 0.1], [cos(a), 0, sin(a)], 0.95 * smooth(p.a)); else { b.g().blade(M.cream, V.add(c, [0, 5 * p.a, 0]), V.add(c, [sin(a) * 2, -5 * p.a, 0]), [cos(a), 0.2, sin(a)], 1.8 * p.a + 0.2, 0.5, { tip: 2.0, curve: 1.5 }); b.light(V.add(c, [cos(a) * 3, 0, sin(a) * 3]), '#ffcc70', 12, 0.5); } }
}
janosch.blade = p => { const sk = skeleton(p, JS), d = V.norm(p.wep); return [V.add(sk.haR, V.mul(d, 25)), V.add(sk.haR, V.mul(d, 45))]; };
