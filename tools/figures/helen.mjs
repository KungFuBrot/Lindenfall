// Helen: Dämonenjägerin im nachtblauen Haori, weite rote Hakama, Armschienen, Katana.
// Fuchsmaske am Haar, roter Obi. Ihre Posen stehen in people.mjs (swordSheets).
import { V, smooth } from './engine.mjs';
import { REST, skeleton } from './rig.mjs';
import { head, locks } from './head.mjs';
import { M } from './people.mjs';
import { along, mir, noh } from './parts.mjs';
import { C, band, hand, limb, panel, sash, sleeve, tails, trunk, wide } from './clothes.mjs';

const TAU = Math.PI * 2, sin = Math.sin;
/** Katana: langer Griff mit Rautenwicklung, kleines Stichblatt, schmale, deutlich gebogene
 *  Klinge (Sori) mit heller Härtelinie an der Schneide. L = Länge ab der rechten Hand;
 *  kürzer als 58 heißt: sie steckt im Boden */
const SORI = 9.5;
const tsuka = (b, at, from, to) => b.g().prism(C.night, at(from), at(to), 1.25, 1.15, { n: 6, bands: [[0.0, 0.05, C.gold], [0.12, 0.19, M.cream], [0.26, 0.33, M.cream], [0.40, 0.47, M.cream], [0.54, 0.61, M.cream], [0.68, 0.75, M.cream], [0.82, 0.89, M.cream]] });
function katana(b, h, d, edge, L = 58) {
  const at = f => V.add(h, V.mul(d, f));
  tsuka(b, at, -13, 3.6); b.g().prism(C.gold, at(3.8), at(4.6), 2.7, 2.7, { n: 8, soft: 0.8 }).prism(C.gold, at(4.6), at(6.4), 1.4, 1.1, { n: 4 });
  const o = { tip: L < 57 ? 400 : 11, curve: -SORI * (L / 58) ** 2 }; b.g().blade(M.steel, at(5.4), at(L), edge, 1.65, 0.8, o); b.g().blade(M.edge, V.add(at(6.4), V.mul(edge, 0.95)), V.add(at(L < 57 ? L : L - 1.5), V.mul(edge, 0.75)), edge, 0.55, 0.75, o);
}
const edgeOf = d => { const s = V.cross([1, 0, 0], d); return V.len(s) < 0.35 ? [0, -1, 0] : V.mul(V.norm(s), d[1] > 0.0 || d[2] > 0 ? 1 : -1); };

// ref: Rumpfhöhe, für die die Kleidung gezeichnet ist; k: Kopfgröße gegenüber der Zeichnung
const HS = { leg: 44, torso: 28.5, ref: 25, sh: 10.2, head: 12.4, arm: 16.4, hipw: 5.2, k: 0.735 }, HK = (HS.leg + HS.torso) / 57;
/** Gelenke samt Griff: Hand an der Scheide, linke Hand am Heft */
function swordRig(p) {
  let sk = skeleton(p, HS); const mouth = sk.up([9.5, 5, 7]), sd = V.norm(sk.tilt([0.16, -0.24, -1])); const o = {};
  if (p.sheath > 0 && !p.idleHand) { const g = V.add(mouth, V.mul(sd, -7)); o.hRabs = V.mix(V.add(V.mul(p.hR ?? REST.hR, HK), p.hip), g, smooth(p.sheath)); o.hLabs = V.mix(V.add(V.mul(p.hL, HK), p.hip), V.add(mouth, V.mul(sd, 2)), smooth(p.sheath)); }
  const d = V.norm(p.wep); if (p.two > 0) o.hLabs = V.mix(V.add(V.mul(p.hL, HK), p.hip), V.add(sk.haR, V.mul(d, -7)), p.two);
  if (o.hRabs || o.hLabs) sk = skeleton({ ...p, ...o }, HS); return { sk, mouth: sk.up([9.5, 5, 7]), sd: V.norm(sk.tilt([0.16, -0.24, -1])), d };
}

/** Beine: Tabi, Strohsandalen, Beinschienen aus Stahl, darüber die weite Hakama */
function legs(b, sk, p) {
  for (const s of ['R', 'L']) {
    const S = limb(b, sk, s, { up: C.black, r: 4.6, r1: 3.5, r2: 2.5, shoe: C.black, sole: C.rope, size: 0.90, long: 7.6 }), an = s === 'R' ? sk.anR : sk.anL;
    b.g().hull(C.steel, [...[[2.8, 0.26, 0.8], [2.4, 0.92, 0.6]].flatMap(q => mir(1, [q]).concat(mir(-1, [q]))), [0, 0.22, 4.2], [0, 0.50, 4.7], [0, 0.98, 3.3]].map(S), { soft: 3 });
    for (const y of [0.52, 0.84]) b.g().prism(C.wine, S([0, y - 0.014, 0.4]), S([0, y + 0.014, 0.4]), 3.5 - y * 0.9, 3.5 - y * 0.9, { n: 7 });
    for (const x of [-1, 1]) b.g().prism(C.straw, V.add(an, [x * 2.6, -2.2, -1]), V.add(an, [0, 0.2, 4.4]), 0.55, 0.5, { n: 4 });
    wide(b, C.wine, sk, s, { r0: 5.6, r1: 8.4, down: 0.40, t: p.t, wind: p.wind });
  }
  b.g().hull(C.wineD, [...mir(1, [[6.6, 5, 4.4], [6.8, 5, -4.6], [7.4, -3, 4.4], [7.4, -3, -4.8]]), ...mir(-1, [[6.6, 5, 4.4], [6.8, 5, -4.6], [7.4, -3, 4.4], [7.4, -3, -4.8]])].map(sk.up), { soft: 4 });
}
/** Helen: p ist die Haltung (siehe REST in rig.mjs) */
export function helen(b, p) {
  const { sk, mouth, sd, d } = swordRig(p), R = HS.head, wind = p.wind, up = p.up;
  // Haorischöße: sechs Bahnen mit weißem Saum und einem leuchtenden Faden darüber
  tails(b, sk, { n: 5, w: 7.0, flare: 0.70, top: 21.5, back: 5.2, wind: wind + 3, up, t: p.t, len: (u, i) => 50 - 4 * Math.abs(sin(i * 2.7 + 1)), mats: () => C.night, bands: [[0.80, 0.82, M.runeB], [0.86, 0.94, C.cream]], r0: 3.2, r1: 5.6, tip: 0.04 });
  legs(b, sk, p);
  // Rumpf: weißer Kimono, darüber der offene Haori
  trunk(b, C.cream, sk, { w: 7.6, d: 5.2, waist: 5.6, hips: 6.2 });
  b.g().hull(C.night, [...mir(1, [[4.4, 26.2, -2.4], [9.8, 23.4, -0.6], [9.2, 17, -4.8], [7.0, 5.5, -4.6], [3.4, 5.5, -6.2], [3, 18, -7]]), ...mir(-1, [[4.4, 26.2, -2.4], [9.8, 23.4, -0.6], [9.2, 17, -4.8], [7.0, 5.5, -4.6], [3.4, 5.5, -6.2], [3, 18, -7]])].map(sk.up), { soft: 4 });
  for (const s of [-1, 1]) {
    panel(b, C.night, [[s * 5.6, 25.6, -1.6], [s * 7.2, 20, 3.4], [s * 7.0, 12, 4.8], [s * 7.4, 1, 5.0 - wind * 0.1]].map(sk.up), 2.9, 2.6, sk.tilt([s * 0.7, 0, 1]), { n: 2, tip: 0.10 });
    panel(b, C.cream, [[s * 3.4, 26.6, -2.6], [s * 4.6, 24.2, 2.2], [s * 3.6, 16, 5.7], [s * 4.4, 6, 6.2]].map(sk.up), 1.0, 0.8, sk.tilt([s * 0.4, 0, 1]), { w: 0.2 });   // Schalkragen
  }
  // Kimonokragen: kreuzt links über rechts, darunter ein roter Saum
  panel(b, C.wine, [[-2.4, 26.4, -2.6], [-3.4, 23.6, 2.6], [0.4, 15, 5.9]].map(sk.up), 0.8, 0.8, sk.tx[2], { w: 0.2 }); panel(b, M.cream, [[2.8, 26.4, -2.6], [3.4, 23.4, 2.8], [-0.8, 13.6, 6.4], [-3.4, 9, 5.9]].map(sk.up), 1.3, 1.2, sk.tx[2], { w: 0.25 }); panel(b, C.cream, [[-3.2, 26.2, -2.6], [-4.2, 23, 2.6], [-0.4, 14.6, 5.7]].map(sk.up), 1.0, 1.0, sk.tx[2], { w: 0.2 });
  // Obi mit Goldkordel, hinten zwei lange Enden
  sash(b, C.wine, sk, 9.8, 5.4, 6.6, 5.7); sash(b, C.wineD, sk, 5.6, 2.2, 6.9, 6.0); sash(b, C.gold, sk, 6.6, 5.6, 7.0, 6.1); b.g().hull(C.gold, [[-1.5, 6.1, 5.6], [1.5, 6.1, 5.6], [0, 7.8, 6.2], [0, 4.4, 6.2], [0, 6.1, 7.4]].map(sk.up), { soft: 1 });
  band(b, C.wine, sk.up([-4.6, 4, -6]), 28, p.t, { wind: wind + 2, up, r: 2.1 }); band(b, C.wineD, sk.up([-2.4, 4, -6.6]), 21, p.t, { wind: wind + 3, up, r: 1.9, ph: 1.4 });
  // Scheide an der linken Hüfte
  const saya = [0, 0.33, 0.67, 1].map(f => V.add(V.add(mouth, V.mul(sd, 52 * f)), V.mul(V.norm(sk.tilt([0, 1, -0.24])), SORI * f * f)));
  b.g().chain(C.lacquer, saya, 1.8, 1.3, { bands: [[0, 0.04, C.gold], [0.13, 0.17, C.wine], [0.20, 0.23, C.wine], [0.95, 1.01, C.gold]] });
  // Arme: Armschienen mit Stahlplatten, weite Ärmel bis zum Ellbogen
  for (const s of ['L', 'R']) {
    const r = s === 'R', q = r ? -1 : 1, S1 = r ? sk.shR : sk.shL, e = r ? sk.elR : sk.elL, h = r ? sk.haR : sk.haL, F = along(e, h, sk.tilt([q, 0.5, 0.25]));
    b.g().prism(C.cream, S1, e, 3.0, 2.7, { n: 6 }); b.g().prism(C.black, V.mix(e, h, -0.04), V.mix(e, h, 0.90), 2.8, 2.0, { n: 6 });
    b.g().hull(C.steel, [[-2.4, 0.10, 0.9], [2.4, 0.10, 0.9], [0, 0.04, 3.7], [-1.9, 0.84, 0.7], [1.9, 0.84, 0.7], [0, 0.92, 2.9], [0, 0.4, 3.6]].map(F), { soft: 3 });
    for (const y of [0.30, 0.66]) b.g().prism(C.wine, F([0, y - 0.025, 0]), F([0, y + 0.025, 0]), 3.25 - y * 0.8, 3.2 - y * 0.8, { n: 7 });
    const hold = r ? p.sheath < 0.5 : p.two > 0.5; hand(b, M.skin, e, h, { size: 2.35, grip: hold ? d : p.sheath > 0.5 && !p.idleHand ? sd : null, thumb: q, back: sk.tilt([q, 0.4, 0.2]) });
    sleeve(b, C.night, V.add(S1, [0, 0.4, 0]), V.mix(S1, e, 1.02), 4.3, 5.4, { drop: 4.6, trim: C.cream, wind, front: sk.tx[2], y0: -0.16, neck: [[q * 3.6, 26.0, -1.4], [q * 5.4, 22, -3.4], [q * 5.8, 22, 2.4]].map(sk.up) });
  }
  // Schulterpanzer aus geschnürten Platten (links, zum Betrachter)
  for (let i = 3; i >= 0; i--) {
    const at = q => V.add(sk.shL, sk.tilt([q[0] + 3.0 + i * 1.05, q[1] + 3.8 - i * 3.0, q[2]])), w = 5.0 + i * 0.25;
    b.g().hull(i % 2 ? C.lacquer : C.steel, [[0, 1.6, -w], [0, 1.6, w], [1.7, 1.5, -w * 0.6], [1.7, 1.5, w * 0.6], [0.4, -1.9, -w], [0.4, -1.9, w], [2.5, -1.9, -w * 0.6], [2.5, -1.9, w * 0.6], [-1, 0, 0]].map(at), { soft: 2 });
    if (i < 3) for (const z of [-2.9, 0, 2.9]) b.g().prism(C.wine, at([1.9, -0.6, z]), at([3.0, -2.8, z]), 0.55, 0.5, { n: 4 });
  }
  // Kopf
  const kopf = b.begin();
  head(b, M.skin, sk, { wide: 0.95, jaw: 0.88, chinW: 0.88, puff: 0.5, cheek: 1.12, noseO: 1.08, noseW: 0.86, ew: 0.178, eh: 0.100, tilt: 0.12, brow: '#8a6230', browW: 0.032, browT: -0.04, browY: 0.012, iris: ['#0e3462', '#2a72b4', '#8ccdf0'], full: 1.05, smile: 0.8, scar: [0.36, -0.30, 0.50, -0.45, 0.010], mouth: p.mouth, eye: p.eye });
  b.g().ell(M.blond, V.add(sk.head, sk.hf([0, 2.2, -3.4])), [R * 0.92, R * 0.94, R * 0.90], { ax: sk.ax, comb: V.add(sk.head, sk.hf([0, R * 0.74, -R * 1.22])) });
  const H = { t: p.t, wind, up, sway: 1 };
  locks(b, M.blond, sk, [
    // Scheitel links: Pony fällt nach rechts, einzelne Strähnen ins Gesicht
    [[0.24, 0.98, 0.26], [-0.10, 0.92, 0.88], [-0.52, 0.20, 0.96], 0.23], [[0.22, 0.99, 0.18], [-0.40, 0.98, 0.70], [-0.80, 0.02, 0.72], 0.25], [[0.26, 0.97, 0.30], [0.16, 0.80, 0.96], [-0.12, 0.18, 1.04], 0.18], [[0.24, 0.96, 0.32], [0.30, 0.72, 0.96], [0.14, 0.02, 1.05], 0.12], [[0.23, 0.98, 0.28], [-0.24, 0.90, 0.88], [-0.36, 0.06, 1.00], 0.12],
    [[0.28, 0.96, 0.24], [0.60, 0.86, 0.66], [0.72, 0.06, 0.78], 0.22], [[0.30, 0.95, 0.16], [0.82, 0.70, 0.40], [0.82, -0.36, 0.56], 0.20], [[0.76, 0.40, 0.30], [0.98, -0.20, 0.46], [0.72, -1.10, 0.52], 0.15], [[-0.74, 0.40, 0.30], [-0.98, -0.20, 0.46], [-0.76, -1.20, 0.50], 0.16], [[-0.70, 0.50, 0.10], [-1.00, 0.0, 0.18], [-0.90, -0.86, 0.20], 0.18], [[0.70, 0.50, 0.10], [1.00, 0.0, 0.18], [0.92, -0.78, 0.20], 0.18], [[-0.76, 0.30, 0.36], [-0.92, -0.1, 0.56], [-0.66, -0.70, 0.66], 0.09], [[0.76, 0.30, 0.36], [0.92, -0.1, 0.56], [0.64, -0.62, 0.68], 0.09]], H);
  // Einzelne Strähnen über dem glatt zurückgekämmten Haar, ein paar stehen ab
  locks(b, M.blond, sk, [...[-0.62, -0.30, 0.34, 0.66].map(x => [[x * 0.80 + 0.03, 1.0 - x * x * 0.42, 0.30 - x * x * 0.2], [x * 1.20, 1.03 - x * x * 0.55, -0.40], [x * 0.24, 0.62, -0.98], 0.15]), ...[-1, 1].flatMap(s => [[[s * 0.78, 0.44, 0.22], [s * 0.98, 0.10, 0.34], [s * 0.84, -0.46, 0.32], 0.22], [[s * 0.74, 0.55, 0.16], [s * 0.98, 0.40, -0.40], [s * 0.20, 0.50, -0.98], 0.13]])], { ...H, n: 3, th: 0.10 });
  locks(b, M.blond, sk, [[[0.20, 1.0, 0.1], [0.34, 1.18, 0.0], [0.64, 1.14, -0.24], 0.08], [[-0.1, 1.0, 0.0], [-0.22, 1.20, -0.20], [-0.56, 1.14, -0.50], 0.08], [[0.5, 0.9, -0.2], [0.80, 1.0, -0.5], [0.92, 0.72, -0.9], 0.08]], H);
  // Pferdeschwanz: ein Bündel spitzer Strähnen, mit rotem Band umwickelt
  const root = V.add(sk.head, sk.hf([0, R * 0.58, -R * 0.92])), tie = V.add(sk.head, sk.hf([0, R * 0.74, -R * 1.22]));
  for (let i = 0; i < 6; i++) {
    const x = (i - 2.5) / 2.5, L = 1 - 0.16 * Math.abs(sin(i * 2.3)), at = f => { const w = sin(p.t * TAU - f * 3 + i * 0.7) * 2.2 * f; return V.add(tie, [x * 5.6 * f * (1 - f * 0.4) + w * 0.6, ((5 * sin(f * 2.2) - 60 * f * f) * (1 - Math.min(wind * 0.034, 0.75)) + up * 58 * f) * L, -(6 + 9 * f + wind * 1.5) * f * L - w - (i % 2) * 1.6 * f]); };
    b.g().curl(M.blond, tie, V.sub(V.mul(at(0.5), 2), V.mul(V.add(tie, at(1)), 0.5)), at(1), 3.0 - (i % 2) * 0.5, { root: 0.6, full: 0.40 });
  }
  b.g().prism(C.wine, root, V.mix(root, tie, 1.25), 3.0, 2.6, { n: 6 }); band(b, C.wine, tie, 24, p.t, { wind: wind + 4, up, r: 1.4, ph: 2, x: 1.5 }); band(b, C.wineD, tie, 29, p.t, { wind: wind + 3, up, r: 1.4, x: -1.5 });
  // Fuchsmaske seitlich am Kopf
  const fx = [sk.hf(V.norm([0.2, 0, -1])), sk.hf([0, 1, 0]), sk.hf(V.norm([1, 0.1, 0.2]))];
  noh(b, C.cream, V.add(sk.head, sk.hf([R * 0.86, 5.2, -1.8])), v => V.add(V.add(V.mul(fx[0], v[0]), V.mul(fx[1], v[1])), V.mul(fx[2], v[2])), 6.2, 'kitsune');
  b.resize(kopf, sk.neck, HS.k);
  // Waffe
  if (p.sheath > 0.6) { const g = V.mul(sd, -1); const gr = f => V.add(mouth, V.mul(g, f)); tsuka(b, gr, 17.5, 1.6); b.g().prism(C.gold, gr(0.7), gr(1.5), 2.7, 2.7, { n: 8, soft: 0.8 }); b.mark('tip', mouth); }
  else { const h = sk.haR, L = d[1] < -0.4 ? Math.max(Math.min(58, (h[1] + 1.5) / -d[1]), 14) : 58, e = edgeOf(d); katana(b, h, d, e, L); b.light(V.add(h, V.mul(d, 28)), '#8cc8e8', 16 + p.a * 20, 0.18 + p.a * 0.65).mark('tip', V.add(V.add(h, V.mul(d, L)), V.mul(e, -SORI * (L / 58) ** 2))).mark('hilt', V.add(h, V.mul(d, 8))); }
}
helen.blade = p => { const { sk, d } = swordRig(p); return p.sheath > 0.5 ? null : [V.add(sk.haR, V.mul(d, 16)), V.add(V.add(sk.haR, V.mul(d, 58)), V.mul(edgeOf(d), -SORI))]; };
