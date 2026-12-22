// Helden und Dorfbewohner: Aussehen, Posen und Blätter.
import { Body, V, mat, rotX, rotY, lerp } from './engine.mjs';
import { REST, keyed, mixPose, skeleton, boot, cape, locks, eyes } from './rig.mjs';

const TAU = Math.PI * 2;
export const M = {
  skin: mat('#4a2230 #84443e #bd7657 #e0a67c #f6d6ac', { lift: 0.33, rim: 0.4 }),
  pale: mat('#3a2c40 #6a5262 #9c808a #ccb0ac #f0e0d4', { lift: 0.33, rim: 0.4 }),
  blond: mat('#2c1a1e #5c3a22 #98682c #d3a447 #f7e08e', { strand: 0.22 }),
  auburn: mat('#1e0a10 #441a1c #7a3326 #b05a36 #df9458', { strand: 0.22 }),
  raven: mat('#07060e #15121f #2a2236 #473a54 #6e5f7c', { strand: 0.22 }),
  white: mat('#23263c #4a5070 #8088a8 #b8c0d6 #eef2fa', { strand: 0.28 }),
  steel: mat('#0b0d18 #1c2236 #35405c #5d6d8c #98abc6 #dbe8f5', { metal: 0.55 }),
  gun: mat('#070c12 #14202b #263c48 #42626c #74979a #c2dcd6', { metal: 0.6 }),
  dark: mat('#05060b #0d1019 #1a202e #2c3648 #475468', { metal: 0.3 }),
  gold: mat('#2a1408 #5c3412 #9a6420 #d39c3c #f8dc84', { metal: 0.45 }),
  leather: mat('#120a0c #2a1818 #4a2c24 #704836 #97694c'),
  night: mat('#070614 #110f2a #201b46 #362e6a #544a92'),
  violet: mat('#0f0620 #240f42 #3f1d6a #633096 #8c50c0'),
  wine: mat('#12040c #2e0a1a #561428 #842338 #b2404c'),
  moss: mat('#0a100e #17241c #2a3e2c #45603e #6d8658'),
  cream: mat('#2a2230 #564a56 #8c7e80 #c0b4a8 #ece4d2'),
  black: mat('#04040a #0a0a14 #14141f #20202e #2f3040'),
  cyan: mat('#2fb8f0 #8cecff #eaffff', { glow: 1 }),
  arcane: mat('#9a50ff #cf9cff #f8eeff', { glow: 1 }),
  ember: mat('#ff6a1c #ffb648 #fff2b8', { glow: 1 }),
  runeB: mat('#2487cc #48c0f4', { glow: 1 }),
  runeV: mat('#7038c8 #a868f8', { glow: 1 }),
  eyeW: mat('#6c7490 #aab2c8 #e8ecf6', { lift: 0.3, rim: 0 }),
  shine: mat('#ffffff #ffffff', { glow: 1 }),
  lip: mat('#4a1c26 #8a3c40 #b8605a', { lift: 0.1, rim: 0 }),
  brown: mat('#1c0e0c #50301c #8a5a30', { lift: 0.25, rim: 0 }),
  blue: mat('#0c3560 #2478b4 #58c8f4', { lift: 0.25, rim: 0 }),
  violetI: mat('#301058 #6a34b0 #b080f4', { lift: 0.25, rim: 0 }),
  green: mat('#0e2c1c #2c6a40 #70b070', { lift: 0.25, rim: 0 }),
  irisB: mat('#4cc4f8', { glow: 1 }),
  irisV: mat('#b478ff', { glow: 1 }),
  wood: mat('#140c10 #2c1a1a #4a3026 #6e4c36 #94704c'),
};
const eyeInk = mat('#0a0814 #120f20 #1a1730', { rim: 0 });

// ---------- Posen ----------
const stance = { hip: [0, -3, -1], lean: 0.10, twist: -0.25, fR: [-7, 0, -8], fL: [6, 0, 7], hR: [-15, 35, 7], hL: [13, 36, 9], wep: [-0.25, -0.35, 0.9] };
const breath = (p, t, amp = 1) => mixPose(p, { ...p, hip: V.add(p.hip ?? REST.hip, [0, -1.3 * amp, 0]), lean: (p.lean ?? 0) + 0.035 * amp, hR: V.add(p.hR ?? REST.hR, [-0.4, -1.4 * amp, 0]), hL: V.add(p.hL ?? REST.hL, [0.4, -1.4 * amp, 0]) }, 0.5 - 0.5 * Math.cos(t * TAU));
const stride = (t, len, high, o = {}) => {
  const s = Math.sin(t * TAU), c = Math.cos(t * TAU);
  return { fR: [-5, Math.max(-s, 0) * high, c * len], fL: [5, Math.max(s, 0) * high, -c * len], toeR: c * 0.35, toeL: -c * 0.35,
    hR: [-14, 35 + Math.abs(c) * 1.5, 3 - c * len * 0.85], hL: [14, 35 + Math.abs(c) * 1.5, 3 + c * len * 0.85],
    hip: [s * 0.8, -1.2 - Math.abs(c) * 1.8, 0], twist: c * 0.16, ...o };
};
const HIT = [[0, stance], [0.35, { ...stance, lean: -0.42, headP: -0.35, hip: [0, -4, -6], hR: [-20, 44, 10], hL: [19, 46, 12], wind: 9 }, 'snap'], [1, { ...stance, lean: 0.05, hip: [0, -4, -3] }]];
const kneel = { hip: [0, -15, -3], lean: 0.42, headP: 0.30, fR: [-7, 0, -13], fL: [7, 0, 9], toeR: 0.9, hR: [-11, 44, 15], hL: [12, 36, 13], wep: [0, -1, 0.05] };
const DOWN = [[0, HIT[1][1]], [0.45, { ...kneel, lean: 0.55 }], [1, { hip: [0, -24, -5], lean: 1.32, headP: 0.55, headR: 0.3, fR: [-7, 0, -17], fL: [7, 0, -15], toeR: 1.1, toeL: 1.1, hR: [-17, 25, 24], hL: [15, 25, 26], wep: [-0.9, 0, 0.5] }]];
const CHEER = t => ({ ...stance, lean: -0.08, headP: -0.18, hip: [0, -2 + Math.abs(Math.sin(t * TAU)) * 4, 0], fR: [-7, Math.abs(Math.sin(t * TAU)) * 2, -3], fL: [7, Math.abs(Math.sin(t * TAU)) * 2, 4], hR: [-15, 88, 5], hL: [16, 40, 9], wep: [0.05, 1, 0.12] });

const swordPoses = {
  attack: [[0, stance], [0.34, { ...stance, hip: [0, -4, -5], twist: -0.85, lean: -0.04, hR: [-19, 66, -9], hL: [13, 48, 15], wep: [-0.35, 0.75, -0.75], wind: 3 }],
    [0.52, { ...stance, hip: [0, -6, 6], twist: 0.35, lean: 0.30, fL: [6, 0, 16], hR: [0, 48, 25], hL: [17, 38, -4], wep: [0.35, 0.05, 1], wind: 13 }, 'snap'],
    [0.70, { ...stance, hip: [0, -7, 7], twist: 0.75, lean: 0.34, fL: [6, 0, 16], hR: [14, 32, 18], hL: [18, 36, -8], wep: [0.95, -0.45, 0.15], wind: 9 }, 'snap'], [1, stance]],
  attack2: [[0, stance], [0.32, { ...stance, hip: [0, -6, -7], twist: -0.75, hR: [-17, 47, -11], hL: [9, 50, 20], wep: [0.05, 0.05, 1] }],
    [0.50, { ...stance, hip: [0, -9, 10], twist: 0.40, lean: 0.42, fL: [6, 0, 21], fR: [-7, 0, -13], toeR: 0.4, hR: [-2, 47, 34], hL: [18, 42, -10], wep: [0, 0.02, 1], wind: 15 }, 'snap'],
    [0.74, { ...stance, hip: [0, -9, 9], twist: 0.35, lean: 0.38, fL: [6, 0, 21], fR: [-7, 0, -13], hR: [-3, 46, 31], hL: [18, 42, -10], wep: [0, 0.02, 1], wind: 10 }], [1, stance]],
  attack3: [[0, stance], [0.30, { ...stance, hip: [0, 2, -3], twist: -0.3, lean: -0.22, headP: -0.2, hR: [-7, 90, -3], hL: [4, 86, -1], wep: [0.05, 0.35, -1], wind: 2 }],
    [0.42, { ...stance, hip: [0, 6, 2], fR: [-7, 5, -8], fL: [6, 7, 8], lean: -0.10, hR: [-5, 92, 4], hL: [5, 88, 5], wep: [0, 1, -0.3], wind: -3 }],
    [0.58, { ...stance, hip: [0, -13, 8], lean: 0.62, twist: 0.1, fL: [6, 0, 17], fR: [-7, 0, -12], hR: [-3, 31, 27], hL: [5, 33, 25], wep: [0, -0.45, 1], wind: 17 }, 'snap'],
    [0.78, { ...stance, hip: [0, -13, 8], lean: 0.58, fL: [6, 0, 17], fR: [-7, 0, -12], hR: [-3, 30, 26], hL: [5, 32, 24], wep: [0, -0.5, 1], wind: 8 }], [1, stance]],
  aim: { ...stance, hip: [0, -8, -5], twist: -0.7, hR: [-18, 50, -8], hL: [8, 50, 19], wep: [0.1, 0.12, 1] },
  block: { ...stance, hip: [0, -7, -4], lean: 0.02, hR: [-6, 48, 19], hL: [5, 57, 18], wep: [0.75, 0.75, 0.1] },
};
const magePoses = {
  stance: { ...stance, hip: [0, -1, 0], lean: 0.05, twist: -0.15, fR: [-6, 0, -4], fL: [6, 0, 4], hR: [-17, 41, 11], hL: [14, 37, 9], wep: [0, 1, 0.06] },
  cast: { hip: [0, 0, 0], lean: -0.10, headP: -0.22, fR: [-7, 0, -5], fL: [7, 0, 5], hR: [-17, 72, 12], hL: [17, 74, 13], wep: [-0.05, 1, 0.18], wind: 7 },
};
magePoses.attack = [[0, magePoses.stance], [0.35, { ...magePoses.stance, twist: -0.7, lean: -0.08, hR: [-19, 62, -6], wep: [-0.2, 0.9, -0.45] }],
  [0.55, { ...magePoses.stance, hip: [0, -5, 7], twist: 0.5, lean: 0.34, fL: [6, 0, 14], hR: [-3, 46, 26], hL: [17, 40, -4], wep: [0.05, 0.42, 1], wind: 11 }, 'snap'],
  [0.75, { ...magePoses.stance, hip: [0, -5, 7], twist: 0.45, lean: 0.32, fL: [6, 0, 14], hR: [-3, 45, 25], hL: [17, 40, -4], wep: [0.05, 0.42, 1], wind: 6 }], [1, magePoses.stance]];
const gunAim = { ...stance, hip: [0, -4, -2], lean: 0.04, twist: -0.12, hR: [-7, 52, 25], hL: [5, 47, 23], wep: [0, 0, 1] };
const gunPoses = {
  attack: [[0, stance], [0.25, gunAim], [0.42, gunAim], [0.50, { ...gunAim, hip: [0, -4, -6], lean: -0.14, hR: [-7, 57, 18], glow: 3 }, 'snap'], [0.70, gunAim], [1, stance]],
  aim: gunAim, block: { ...stance, hip: [0, -7, -3], lean: 0.16, hR: [-7, 54, 17], hL: [7, 50, 18] },
  cast: { ...stance, hip: [0, 0, 0], lean: -0.10, headP: -0.2, hR: [-20, 66, 10], hL: [20, 66, 10], glow: 2 },
};

/** Posen je Blatt: [Bilder, Bildgröße, Richtungen, t -> Pose] */
function sheets(kind) {
  const P = kind === 'sword' ? swordPoses : kind === 'staff' ? { ...swordPoses, ...magePoses } : { ...swordPoses, ...gunPoses };
  const base = kind === 'staff' ? magePoses.stance : stance;
  const easy = kind === 'staff' ? { ...magePoses.stance, twist: 0 } : { hR: [-15, 34, 5], hL: [15, 34, 5], wep: [-0.12, -0.55, 0.8] };
  const loop = p => t => breath(p, t);
  const atk = k => t => keyed(P[k], t);
  const stick = kind === 'staff' ? { hR: [-17, 42, 9], wep: [0, 1, 0.05] } : {};
  const walk = t => ({ ...stride(t, 10, 5), wep: easy.wep, wind: 4, ...stick });
  const run = t => ({ ...stride(t, 16, 10), lean: 0.40, headP: -0.1, hip: [0, -4 + Math.abs(Math.sin(t * TAU)) * 4, 0], wep: [-0.3, 0.15, -0.95], wind: 17, ...(kind === 'staff' ? { hR: [-16, 44, 6], wep: [0, 0.75, 0.65] } : {}) });
  const castUp = P.cast ?? { ...stance, hip: [0, -5, -2], hR: [-6, 56, 16], hL: [5, 60, 15], wep: [0, 1, 0.1], wind: 6 };
  return {
    idle: [6, 128, ['side'], loop(base)], stand: [6, 128, ['side', 'down', 'up'], loop(easy)], walk: [9, 128, ['side', 'down', 'up'], walk], run: [8, 128, ['side'], run],
    attack: [9, 192, ['side'], atk('attack')], attack2: [9, 192, ['side'], atk(P.attack2 && kind === 'sword' ? 'attack2' : 'attack')], attack3: [10, 192, ['side'], atk(kind === 'sword' ? 'attack3' : 'attack')],
    cast: [8, 192, ['side'], t => keyed([[0, base], [0.45, castUp], [0.8, castUp], [1, base]], t)], cast_hold: [6, 192, ['side'], loop(castUp)],
    aim: [4, 192, ['side'], loop(P.aim ?? base)], block: [4, 192, ['side'], loop(P.block)], cheer: [6, 192, ['side'], CHEER],
    hit: [4, 128, ['side'], t => keyed(HIT, t)], down: [7, 128, ['side'], t => keyed(DOWN, t)], weak: [6, 128, ['side'], loop(kneel)],
  };
}

// ---------- Figuren ----------
/** Feines Gesicht für Porträts: Augen mit Weiß, Iris und Glanz, Brauen, Nase, Mund */
function visage(b, sk, o) {
  const R = sk.S.head, F = (x, y, z) => V.add(sk.head, sk.hf([x * R, y * R, z * R])), ax = sk.ax;
  const X = o.x ?? 0.33, Y = o.y ?? -0.14, Z = o.z ?? 0.80, w = o.w ?? 1;
  for (const s of [-1, 1]) {
    const n = sk.hf(V.norm([s * 0.35, 0, 1])), t = sk.hf(V.norm([1, 0, -s * 0.35])), A = [t, ax[1], n];
    b.g().ell(o.white ?? M.eyeW, F(s * X, Y, Z - 0.05), [1.75 * w, 1.55 * w, 0.7], { ax: A });
    b.g().ell(o.iris, F(s * X * 0.99, Y - 0.005, Z - 0.012), [1.12 * w, 1.42 * w, 0.6], { ax: A });
    b.g().ell(eyeInk, F(s * X * 0.99, Y + 0.0, Z + 0.016), [0.55 * w, 0.8 * w, 0.45], { ax: A });
    b.g().ball(M.shine, F(s * X - 0.045, Y + 0.055, Z + 0.05), 0.34 * w);
    b.g().cap(eyeInk, F(s * (X - 0.17), Y + 0.105, Z + 0.015), F(s * X, Y + 0.155, Z + 0.005), 0.26, 0.34, { k: 0.2 }).cap(eyeInk, F(s * X, Y + 0.155, Z + 0.005), F(s * (X + 0.19), Y + 0.07, Z - 0.11), 0.34, 0.2, { k: 0.2 });
    b.g().cap(o.brow, F(s * (X - 0.17), Y + 0.31 - (o.stern ?? 0.01), Z + 0.03), F(s * (X + 0.19), Y + 0.32, Z - 0.09), 0.42, 0.24);
  }
  b.g().cap(o.skin, F(0, Y - 0.05, 0.86), F(0, Y - 0.23, 0.93), 0.35, 0.62).ell(o.skin, F(0, Y - 0.30, 0.78), [2.6, 1.4, 1.2], { ax, k: 1 });
  if (!o.beard) { b.g().cap(M.lip, F(-0.13, Y - 0.445, 0.775), F(0, Y - 0.455, 0.80), 0.25, 0.32, { k: 0.2 }).cap(M.lip, F(0, Y - 0.455, 0.80), F(0.13, Y - 0.44, 0.775), 0.32, 0.25, { k: 0.2 }); }
}
export function arm(b, sk, side, up, low, hand, o = {}) {
  const R = side === 'R'; const s = R ? sk.shR : sk.shL, e = R ? sk.elR : sk.elL, h = R ? sk.haR : sk.haL;
  b.g().cap(up, s, e, o.r0 ?? 4.0, o.r1 ?? 3.3).cap(low, e, h, o.r1 ?? 3.4, o.r2 ?? 2.9, { k: 1.2, bands: o.bands });
  b.g().ball(hand, h, o.hand ?? 3.0);
  return h;
}
export function leg(b, sk, side, up, low, shoe, o = {}) {
  const R = side === 'R'; const h = R ? sk.hipR : sk.hipL, k = R ? sk.knR : sk.knL, a = R ? sk.anR : sk.anL;
  b.g().cap(up, h, k, o.r0 ?? 4.8, o.r1 ?? 3.8).cap(low, k, a, o.r1 ?? 3.9, o.r2 ?? 3.0, { k: 1.5, bands: o.bands });
  boot(b, shoe, a, R ? sk.p.toeR : sk.p.toeL, o.size ?? 1, { k: 2 });
}

/** Helen: Runenritterin mit zerschlissenem Nachtmantel */
function helen(b, p) {
  const sk = skeleton(p, { leg: 33, torso: 25, sh: 10.5, head: 11.5 });
  const rune = [[0.90, 0.95, M.runeB]];
  cape(b, M.night, sk, { w: 9, flare: 0.75, len: 47, r: 3.6, wind: p.wind + 3, t: p.t, torn: 0.28, bands: rune });
  leg(b, sk, 'R', M.black, M.steel, M.steel); leg(b, sk, 'L', M.black, M.steel, M.steel);
  for (const k of [sk.knR, sk.knL]) b.g().ell(M.gold, V.add(k, [0, 0, 1.8]), [3, 3.6, 2.6]);
  // Rock aus Panzerschürzen
  b.g().cone(M.night, sk.up([0, 5, 0]), sk.up([0, -13, 0]), 7.2, 11.5, { n: 7, amp: 0.10, bands: [[0.88, 1.01, M.gold]] });
  b.g(); for (const a of [-0.75, 0.75]) b.ell(M.steel, sk.up([Math.sin(a) * 9, -3, Math.cos(a) * 6.5]), [4.6, 7, 2.6], { ax: sk.tx, k: 0.5 });
  // Brustpanzer
  b.g().ell(M.steel, sk.up([0, 17, 0.5]), [9.4, 8.8, 6.9], { ax: sk.tx }).ell(M.steel, sk.up([0, 7, 0]), [7.2, 7.5, 5.8], { ax: sk.tx, k: 3 });
  b.g().ring(M.gold, sk.up([0, 4, 0]), sk.tx[1], 6.8, 1.3).ball(M.cyan, sk.up([0, 17, 7.5]), 1.8);
  b.light(sk.up([0, 17, 13]), '#3fc8ff', 15, 0.8);
  b.g().cap(M.black, sk.neck, V.add(sk.neck, sk.hf([0, 5, 0])), 3.4, 3.2);
  arm(b, sk, 'L', M.black, M.steel, M.leather); arm(b, sk, 'R', M.black, M.steel, M.leather);
  for (const s of [-1, 1]) {
    const c = V.add(s < 0 ? sk.shR : sk.shL, sk.tilt([s * 1.6, 1.2, 0]));
    b.g().ell(M.steel, c, [5.6, 4.6, 5.6], { ax: sk.tx }).ell(M.gold, V.add(c, sk.tilt([s * 1.6, -2.6, 0])), [4.9, 1.7, 5.2], { ax: sk.tx, k: 0.4 });
    b.blade(M.steel, V.add(c, sk.tilt([s * 2, 2, 0])), V.add(c, sk.tilt([s * 7.5, 8.5, -2])), sk.tx[2], 2.4, 1.3, { k: 1 });
  }
  // Kragen des Mantels
  b.g().ring(M.night, sk.up([0, 23, -1.2]), sk.tilt([0, 1, 0.25]), 6.4, 2.6);
  // Kopf, Haar, Stirnreif
  const R = 11.5;
  b.g().ell(M.skin, sk.head, [R * 0.84, R * 0.92, R * 0.86], { ax: sk.ax });
  b.g().ell(M.blond, V.add(sk.head, sk.hf([0, 1.8, -2.4])), [R * 0.99, R * 0.98, R * 0.94], { ax: sk.ax });
  for (const [x, y, z, r] of [[-7.8, -3, 5.0, 3.0], [7.8, -3, 5.0, 3.0], [-4.6, 7.4, 7.4, 3.7], [3.6, 8.0, 7.6, 3.9], [0, 10.4, 3, 4.4]]) b.ell(M.blond, V.add(sk.head, sk.hf([x, y, z])), [r, r * (Math.abs(x) > 7 ? 1.9 : 0.85), r * 0.8], { ax: sk.ax, k: 2.2 });
  locks(b.g(), M.blond, sk, { n: 5, len: 25, wind: p.wind * 0.6 + 2, t: p.t, spread: 0.7, r: 3.6 });
  b.g().ring(M.gold, V.add(sk.head, sk.hf([0, 4.4, 0])), sk.hf([0, 1, 0.12]), R * 0.92, 0.9).ball(M.cyan, V.add(sk.head, sk.hf([0, 5.2, R * 0.97])), 1.5);
  b.head = sk.head; if (b.detail) visage(b, sk, { iris: M.blue, brow: M.blond, skin: M.skin, stern: 0.07 }); else {
  eyes(b.g(), eyeInk, sk, { w: 1.35, h: 2.3, x: 0.34, y: -0.12, z: 0.80 }); eyes(b.g(), M.irisB, sk, { w: 1.0, h: 1.1, x: 0.34, y: -0.17, z: 0.87 }); }
  // Runenschwert
  const h = sk.haR, d = V.norm(p.wep), sd = Math.abs(d[0]) > 0.8 ? [0, 1, 0] : V.norm(V.cross(d, [1, 0, 0]));
  b.g().cap(M.leather, V.add(h, V.mul(d, -6)), V.add(h, V.mul(d, 3)), 1.3).ball(M.gold, V.add(h, V.mul(d, -7)), 1.9);
  b.g().cap(M.gold, V.add(V.add(h, V.mul(d, 4)), V.mul(sd, -6)), V.add(V.add(h, V.mul(d, 4)), V.mul(sd, 6)), 1.4);
  b.g().blade(M.steel, V.add(h, V.mul(d, 4)), V.add(h, V.mul(d, 46)), sd, 3.6, 1.4, { tip: 5 });
  b.g().blade(M.runeB, V.add(h, V.mul(d, 6)), V.add(h, V.mul(d, 40)), sd, 1.3, 1.9, { tip: 5 });
  b.light(V.add(h, V.mul(d, 22)), '#3fc8ff', 26, 0.55).mark('tip', V.add(h, V.mul(d, 46)));
}

/** Janosch: Sternenmagier mit geknicktem Hut und Kristallstab */
function janosch(b, p) {
  const sk = skeleton(p, { leg: 28, torso: 24, sh: 9.5, head: 12, arm: 12.5 });
  const hem = [[0.80, 0.86, M.gold], [0.90, 0.94, M.runeV]];
  cape(b, M.violet, sk, { w: 8, flare: 0.8, len: 40, r: 3.4, wind: p.wind + 2, t: p.t, torn: 0.15, bands: [[0.88, 0.94, M.gold]] });
  boot(b.g(), M.leather, sk.anR, p.toeR); boot(b, M.leather, sk.anL, p.toeL);
  // Robe: folgt Hüfte und Schrittweite
  const mid = V.mul(V.add(sk.anR, sk.anL), 0.5); const wide = 11.5 + Math.abs(sk.anR[2] - sk.anL[2]) * 0.30;
  b.g().cone(M.night, sk.up([0, 8, 0]), [mid[0] * 0.6 + sk.hip[0] * 0.4, 3, mid[2] * 0.7 + sk.hip[2] * 0.3 - p.wind * 0.35], 6.8, wide, { n: 8, amp: 0.13, ph: p.t * TAU, pow: 0.9, bands: hem });
  b.ell(M.night, sk.up([0, 15, 0]), [8.4, 10, 6.4], { ax: sk.tx, k: 3 });
  b.g().ring(M.gold, sk.up([0, 5.5, 0]), sk.tx[1], 6.6, 1.5).ball(M.arcane, sk.up([0, 5.5, 7.2]), 2.0);
  b.g(); for (const s of [-1, 1]) b.cap(M.violet, sk.up([s * 5.5, 22, 3]), sk.up([s * 2.4, 1, 6.6]), 2.4, 2.2, { bands: [[0.9, 1.01, M.gold]] });
  // Weite Ärmel
  for (const s of ['L', 'R']) {
    const h = arm(b, sk, s, M.night, M.night, M.skin, { r0: 4, r1: 3.8, r2: 3.6, hand: 2.9 }); const e = s === 'R' ? sk.elR : sk.elL;
    b.g().cone(M.night, V.mix(e, h, 0.15), V.add(V.mix(e, h, 0.92), [0, -1.4, 0]), 3.4, 6.2, { bands: [[0.82, 0.96, M.gold]] });
  }
  b.g().ring(M.violet, sk.up([0, 22, 0]), sk.tx[1], 6.8, 3.0, {}).ball(M.gold, sk.up([0, 19.5, 7]), 1.8);
  const R = 12;
  b.g().ell(M.skin, sk.head, [R * 0.84, R * 0.9, R * 0.86], { ax: sk.ax });
  b.g().ell(M.blond, V.add(sk.head, sk.hf([0, 1.4, -2.6])), [R * 1.0, R * 0.92, R * 0.92], { ax: sk.ax });
  for (const [x, y, z, r] of [[-8.4, -2, 4.4, 3.4], [8.4, -2, 4.4, 3.4], [-4, 4.4, 9.2, 3], [2, 4.8, 9.6, 3.1], [-7, -8, -3, 3.6], [7, -8, -3, 3.6]]) b.ell(M.blond, V.add(sk.head, sk.hf([x, y, z])), [r * 0.9, r * 1.35, r * 0.8], { ax: sk.ax, k: 2 });
  b.head = sk.head; if (b.detail) visage(b, sk, { iris: M.violetI, brow: M.blond, skin: M.skin, y: -0.18 }); else {
  eyes(b.g(), eyeInk, sk, { w: 1.4, h: 2.3, x: 0.35, y: -0.16, z: 0.80 }); eyes(b.g(), M.irisV, sk, { w: 1.0, h: 1.1, x: 0.35, y: -0.21, z: 0.87 }); }
  // Hut: breite, geschwungene Krempe, Spitze knickt nach hinten
  const H = v => V.add(sk.head, sk.hf(v)); const sw = Math.sin(p.t * TAU) * 1.2;
  b.g().ell(M.violet, H([0, 6.6, -0.6]), [R * 1.62, 1.7, R * 1.5], { ax: [sk.hf([1, 0, 0]), sk.hf([0, 1, 0.12]), sk.hf([0, -0.12, 1])] });
  b.cone(M.violet, H([0, 6, -0.6]), H([0, 21, -3]), R * 0.92, 5.4, { k: 3, pow: 0.8 });
  b.chain(M.violet, [H([0, 20, -2.8]), H([1.5, 28, -6]), H([3 + sw, 33, -12]), H([5 + sw * 1.6, 31.5, -18])], 5.4, 1.4, { k: 3 });
  b.g().cone(M.gold, H([0, 7.2, -0.6]), H([0, 10.6, -1.1]), R * 0.95, R * 0.86).ball(M.arcane, H([0, 9.4, R * 0.86]), 2.2);
  b.g().ball(M.arcane, H([5.4 + sw * 1.6, 28.5, -18.4]), 1.9);
  // Stab: gewundenes Holz, Kristall in einer Mondsichel
  const h = sk.haR, d = V.norm(p.wep); const at = f => V.add(h, V.mul(d, f)); const sd = V.norm(V.cross(d, [0.3, 0, 1]));
  const foot = Math.max(-34, -(h[1] - 1) / Math.max(d[1], 0.2));
  b.g().cap(M.wood, at(foot), at(24), 1.5, 1.8);
  for (let i = 0; i < 8; i++) { const a0 = -1.15 + i * 0.62, a1 = a0 + 0.62; const q = a => V.add(at(33), V.add(V.mul(sd, Math.cos(a) * 8), V.mul(d, Math.sin(a) * 8))); if (i < 7) b.cap(M.gold, q(a0 - 0.75), q(a1 - 0.75), 1.5 - Math.abs(i - 1) * 0.12, 1.4 - Math.abs(i - 1) * 0.12, { k: 0.8 }); }
  const g = p.glow;
  b.g().ell(M.arcane, at(34), [3.0, 4.6, 3.0], { ax: [sd, d, V.cross(sd, d)] });
  b.light(at(34), '#a860ff', 34, 0.7 + g * 0.2).mark('tip', at(34));
}

/** Finni: alter Kriegsgolem mit Visierglut, Herzkern und Armkanone */
function finni(b, p) {
  const sk = skeleton(p, { leg: 29, torso: 26, sh: 13, head: 11, arm: 13.5, hipw: 7 });
  cape(b, M.wine, sk, { w: 7, flare: 0.5, len: 26, r: 2.8, n: 5, wind: p.wind + 4, t: p.t, torn: 0.4, back: 7 });
  const o = { r0: 4.6, r1: 5.2, r2: 6.0, size: 1.5, bands: [[0.55, 0.62, M.runeB], [0.86, 1.01, M.gold]] };
  leg(b, sk, 'R', M.dark, M.gun, M.gun, o); leg(b, sk, 'L', M.dark, M.gun, M.gun, o);
  for (const k of [sk.knR, sk.knL]) b.g().ell(M.gold, V.add(k, [0, 0, 2.6]), [4, 4, 3.4]);
  b.g().ell(M.dark, sk.up([0, 2, 0]), [9, 6, 7], { ax: sk.tx });
  b.g().ell(M.gun, sk.up([0, 17, 0.6]), [13, 11.5, 9.6], { ax: sk.tx }).ell(M.gun, sk.up([0, 7, 0]), [8.6, 6, 7.2], { ax: sk.tx, k: 2 });
  b.g().ring(M.gold, sk.up([0, 17.5, 9.4]), sk.tx[2], 4.6, 1.3).ball(M.cyan, sk.up([0, 17.5, 8.0]), 3.6);
  b.g(); for (const s of [-1, 1]) b.cap(M.cyan, sk.up([s * 6.6, 21, 7.8]), sk.up([s * 9.4, 13, 6.4]), 0.8);
  b.light(sk.up([0, 17, 16]), '#38d8e8', 22, 0.9);
  arm(b, sk, 'L', M.dark, M.gun, M.dark, { r0: 4, r1: 4.6, r2: 5.6, hand: 4.2, bands: [[0.6, 0.68, M.runeB]] });
  // Rechter Arm: Kanone mit glühender Mündung
  const f = V.norm(V.sub(sk.haR, sk.elR)); const aim = p.wep[2] > 0.95 ? V.norm(p.wep) : f; const mz = V.add(sk.haR, V.mul(aim, 9));
  b.g().cap(M.dark, sk.shR, sk.elR, 4, 4.4); b.g().cap(M.gun, sk.elR, V.add(sk.haR, V.mul(aim, 2)), 5.0, 5.8, { bands: [[0.5, 0.6, M.gold]] });
  b.g().cone(M.dark, sk.haR, mz, 5.2, 4.6, { bands: [[0.35, 0.5, M.cyan]] }).ring(M.gold, mz, aim, 4.4, 1.2).ball(M.cyan, mz, 2.8 + (p.glow - 1) * 1.6);
  b.light(V.add(mz, V.mul(aim, 3)), '#38d8e8', 14 + p.glow * 7, 0.5 + p.glow * 0.3).mark('tip', V.add(mz, V.mul(aim, 3)));
  for (const s of [-1, 1]) {
    const c = V.add(s < 0 ? sk.shR : sk.shL, sk.tilt([s * 2.2, 2, 0]));
    b.g().ell(M.gun, c, [7.6, 6.4, 7.6], { ax: sk.tx }).ell(M.gold, V.add(c, sk.tilt([s * 1.4, -3.4, 0])), [6.8, 2, 7], { ax: sk.tx, k: 0.4 });
    b.ell(M.cyan, V.add(c, sk.tilt([s * 3, 1, 5.8])), [1.6, 1.6, 1.6]);
  }
  // Helm mit Visierschlitz, Kamm und Fühlern
  const R = 11, H = v => V.add(sk.head, sk.hf(v)); b.head = sk.head;
  b.g().ell(M.gun, H([0, 0.5, 0]), [R * 0.98, R * 1.02, R * 1.0], { ax: sk.ax }).ell(M.gun, H([0, -6.4, 3.4]), [6.6, 4.4, 6.6], { ax: sk.ax, k: 2 });
  b.g().ell(M.black, H([0, 0.6, 4.4]), [R * 0.84, 3.4, R * 0.72], { ax: sk.ax });
  b.g(); for (const s of [-1, 1]) b.ell(M.cyan, H([s * 4, 0.7, 11.2]), [2.5, 1.5, 1.4], { ax: sk.ax });
  b.light(H([0, 0, 17]), '#38d8e8', 13, 0.7);
  b.g(); for (let i = 0; i < 6; i++) { const a = -0.5 + i * 0.42; b.ell(M.gold, H([0, Math.cos(a) * R * 1.06, Math.sin(-a) * R * 1.02 + 1]), [1.5, 2.6, 2.6], { ax: sk.ax, k: 1.5 }); }
  const sw = Math.sin(p.t * TAU) * 0.8;
  for (const s of [-1, 1]) { b.g().ball(M.gold, H([s * R * 0.96, 1.5, 0]), 3.2).cap(M.dark, H([s * R, 3, -1]), H([s * (R + 3.4) + sw, 15, -4]), 1.1, 0.7); b.g().ball(M.cyan, H([s * (R + 3.5) + sw, 16, -4.2]), 1.5); }
}

/** Älteste Theobald: gebeugter Hüter mit Laterne und Bart */
function elder(b, p) {
  p = { ...p, lean: p.lean + 0.24, headP: p.headP - 0.12, hR: [-15, 44, 12], wep: [0, 1, 0] };
  const sk = skeleton(p, { leg: 25, torso: 24, sh: 9, head: 11.5, arm: 12 });
  boot(b.g(), M.leather, sk.anR, p.toeR); boot(b, M.leather, sk.anL, p.toeL);
  b.g().cone(M.moss, sk.up([0, 10, 0]), [sk.hip[0], 2.6, sk.hip[2]], 7.4, 12.5, { n: 7, amp: 0.12, bands: [[0.86, 0.93, M.gold]] }).ell(M.moss, sk.up([0, 15, 0]), [9, 10, 7], { ax: sk.tx, k: 3 });
  b.g().ring(M.leather, sk.up([0, 6, 0]), sk.tx[1], 7.2, 1.5);
  arm(b, sk, 'L', M.moss, M.moss, M.pale, { r1: 4, r2: 4.4, hand: 2.8 }); arm(b, sk, 'R', M.moss, M.moss, M.pale, { r1: 4, r2: 4.4, hand: 2.8 });
  const H = v => V.add(sk.head, sk.hf(v));
  b.g().cap(M.pale, sk.neck, sk.head, 4, 4).ell(M.pale, sk.head, [9.4, 10, 9.6], { ax: sk.ax });
  b.g().ell(M.moss, H([0, 1.5, -2.6]), [12, 12, 10.6], { ax: sk.ax }).cap(M.moss, H([0, 8, -7]), H([0, 4, -15]), 5, 2, { k: 3 }).ring(M.moss, sk.up([0, 21, 0]), sk.tx[1], 7, 3.4, { k: 3 });
  b.g().chain(M.white, [H([0, -4.5, 8]), H([0, -11, 10]), H([0, -18, 9]), H([0, -25, 6.5])], 4.8, 1.4).ell(M.white, H([-5, -3, 7.4]), [3, 4, 2.4], { ax: sk.ax, k: 2 }).ell(M.white, H([5, -3, 7.4]), [3, 4, 2.4], { ax: sk.ax, k: 2 });
  b.g(); for (const s of [-1, 1]) b.ell(M.white, H([s * 3.8, 2.8, 9.6]), [2.8, 1.2, 1.4], { ax: sk.ax });
  b.g().ell(M.pale, H([0, -1, 10.4]), [1.7, 2.2, 1.8], { ax: sk.ax });
  b.head = sk.head; if (b.detail) visage(b, sk, { iris: M.brown, brow: M.white, skin: M.pale, x: 0.31, y: 0.0, z: 0.80, w: 0.85, beard: 1 }); else eyes(b.g(), eyeInk, sk, { w: 1.1, h: 1.3, x: 0.33, y: 0.03, z: 0.86 });
  // Hirtenstab mit Laterne
  const h = sk.haR, at = f => V.add(h, [0, f, 0]);
  b.g().cap(M.wood, [h[0], 1, h[2]], at(24), 1.6, 1.7).chain(M.wood, [at(24), V.add(h, [0, 30, 2]), V.add(h, [0, 31, 7]), V.add(h, [0, 27, 10])], 1.7, 1.3);
  const l = V.add(h, [Math.sin(p.t * TAU) * 0.8, 18.5, 10]);
  b.g().cone(M.gold, V.add(l, [0, 5.5, 0]), V.add(l, [0, 2.6, 0]), 0.8, 3.4).box(M.gold, V.add(l, [0, -4, 0]), [3, 0.9, 3]); b.g().ell(M.ember, l, [2.3, 3, 2.3]);
  b.light(l, '#ff9838', 34, 0.9);
}
/** Pia: Kind im roten Kapuzenmantel */
function kid(b, p) {
  const sk = skeleton(p, { leg: 18, torso: 17, sh: 7.5, head: 11.5, arm: 9.2, hipw: 4, neck: 2 });
  leg(b, sk, 'R', M.black, M.night, M.leather, { r0: 3.6, r1: 3, r2: 2.6, size: 0.85 }); leg(b, sk, 'L', M.black, M.night, M.leather, { r0: 3.6, r1: 3, r2: 2.6, size: 0.85 });
  b.g().cone(M.wine, sk.up([0, 13, 0]), sk.up([0, -6.5, -p.wind * 0.3]), 5.4, 10.5, { n: 6, amp: 0.10, bands: [[0.84, 0.92, M.gold]] });
  arm(b, sk, 'L', M.wine, M.wine, M.skin, { r0: 3.2, r1: 3, r2: 3.2, hand: 2.4 }); arm(b, sk, 'R', M.wine, M.wine, M.skin, { r0: 3.2, r1: 3, r2: 3.2, hand: 2.4 });
  const H = v => V.add(sk.head, sk.hf(v));
  b.g().cap(M.skin, sk.neck, sk.head, 4, 4).ell(M.skin, sk.head, [9.6, 10.2, 9.8], { ax: sk.ax });
  b.g().ell(M.raven, H([0, 2, -1.8]), [10.8, 10.6, 9.8], { ax: sk.ax });
  for (const [x, y, z, r] of [[-4, 6.4, 7.6, 3.4], [1, 7, 8, 3.4], [5, 5.8, 6.8, 3.0], [-9, -2, 4, 2.8], [9, -2, 4, 2.8], [2, 13, 0, 3]]) b.ell(M.raven, H([x, y, z]), [r, r * 1.2, r], { ax: sk.ax, k: 2 });
  b.g().ring(M.wine, sk.up([0, 15.5, -1]), sk.tilt([0, 1, 0.35]), 7, 3.6).ball(M.gold, sk.up([0, 14, 6.4]), 1.5);
  b.head = sk.head; if (b.detail) visage(b, sk, { iris: M.brown, brow: M.raven, skin: M.skin, w: 1.15, stern: 0 }); else eyes(b.g(), eyeInk, sk, { w: 1.45, h: 2.4, x: 0.33, y: -0.14, z: 0.80 });
}
/** Greta: Händlerin mit Schultertuch, Kräuterbeutel und Talisman */
function greta(b, p) {
  const sk = skeleton(p, { leg: 29, torso: 23, sh: 9, head: 11.5, arm: 12.5 });
  boot(b.g(), M.leather, sk.anR, p.toeR); boot(b, M.leather, sk.anL, p.toeL);
  b.g().cone(M.wine, sk.up([0, 6, 0]), [sk.hip[0], 4, sk.hip[2]], 6.4, 13, { n: 9, amp: 0.10, pow: 0.8, bands: [[0.88, 0.94, M.gold]] });
  b.g().ell(M.cream, sk.up([0, -8, 7.4]), [6, 15, 3.4], { ax: [[1, 0, 0], V.norm([0, 1, -0.24]), V.norm([0, 0.24, 1])] });
  b.g().ell(M.leather, sk.up([0, 13, 0]), [7.8, 9.5, 6.2], { ax: sk.tx }).ell(M.leather, sk.up([0, 16, 3]), [7, 4.4, 4.6], { ax: sk.tx, k: 2 });
  arm(b, sk, 'L', M.cream, M.skin, M.skin, { r1: 3.2, hand: 2.6 }); arm(b, sk, 'R', M.cream, M.skin, M.skin, { r1: 3.2, hand: 2.6 });
  b.g().ring(M.moss, sk.up([0, 20, 0]), sk.tx[1], 7.4, 3.2).cap(M.moss, sk.up([-3, 19, 6]), sk.up([1, 9, 7.6]), 3.2, 1.4, { k: 3 });
  b.g().ball(M.arcane, sk.up([0, 17.5, 8.4]), 1.7).cap(M.leather, sk.up([9, 3, 3]), sk.up([9.6, -2, 3]), 3.4, 4);
  const H = v => V.add(sk.head, sk.hf(v));
  b.g().cap(M.skin, sk.up([0, 16, 0]), sk.head, 3.8, 3.6).ell(M.skin, sk.head, [9.6, 10.4, 9.8], { ax: sk.ax });
  b.g().ell(M.auburn, H([0, 2, -2.2]), [11.2, 11, 10.2], { ax: sk.ax }).ball(M.auburn, H([0, 10.5, -7]), 5.4, { k: 2 });
  for (const [x, y, z, r] of [[-5, 6.4, 7.4, 3.4], [4, 6.8, 7.4, 3.8], [-9, -3, 4, 2.8], [9, -3, 4, 2.8]]) b.ell(M.auburn, H([x, y, z]), [r, r * 1.2, r], { ax: sk.ax, k: 2 });
  b.g().ring(M.gold, H([0, 9, -5.6]), sk.hf([0, 1, -0.7]), 4.6, 1);
  b.head = sk.head; if (b.detail) visage(b, sk, { iris: M.green, brow: M.auburn, skin: M.skin }); else eyes(b.g(), eyeInk, sk, { w: 1.3, h: 2.1, x: 0.34, y: -0.13, z: 0.81 });
}

const YAW = { side: 0.98, down: 0.18, up: Math.PI + 0.10 };
const DIR_ROW = ['side', 'down', 'up'];
const CAST = { serena: [helen, 'sword', '#78b8ff'], milo: [janosch, 'staff', '#b08cff'], rax: [finni, 'gun', '#6fe0f0'],
  npc_elder: [elder, 'staff', '#8cc0d8'], npc_kid: [kid, 'sword', '#8cb0ff'], npc_shop: [greta, 'sword', '#a0a8ff'] };

export function jobs() {
  const out = [];
  for (const id in CAST) {
    const all = sheets(CAST[id][1]);
    for (const a in all) {
      if (id.startsWith('npc') && a !== 'stand' && a !== 'walk') continue;
      const [n, cell, dirs] = all[a];
      out.push({ id, anim: a, n, w: cell, h: cell, rows: dirs.length });
    }
  }
  return out;
}
export function frame(id, anim, i, row) {
  const [draw, kind, rim] = CAST[id]; const [n, cell, dirs, pose] = sheets(kind)[anim];
  const loop = ['idle', 'stand', 'walk', 'run', 'cast_hold', 'aim', 'block', 'cheer', 'weak'].includes(anim);
  const t = loop ? i / n : i / (n - 1);
  const p = { ...REST, ...pose(t) }; p.t = i / n;
  const b = new Body(); draw(b, p);
  // Füße liegen 56 Bildpunkte unter der Bildmitte (Figure3D.FOOT, BattleStage)
  return [b, { w: cell, h: cell, ox: cell / 2, oy: cell / 2 + 56, yaw: YAW[dirs[row]], rim }];
}

/** Brustbild: Haltung ruhig, Gesicht mit Brauen, Nase, Mund und klaren Augen */
export function portrait(b, id, p) {
  const [draw, , rim] = CAST[id]; const q = { ...p, lean: 0.02, headY: -0.05, hR: [-17, 32, 4], hL: [17, 32, 4], wep: id === 'milo' ? [-0.12, 1, 0] : [0, -1, 0.1], wind: 3 };
  if (id === 'milo') q.hR = [-27, 40, 4];
  b.detail = 1; draw(b, q); return [b.head, rim];
}
