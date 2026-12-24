// Helden und Dorfbewohner: Aussehen, Posen und Blätter.
// Jede Aktion besteht aus Phasen (ansetzen, ausholen, zuschlagen, nachschwingen,
// zurück). Das Spiel fährt sie über BattleFx._clip einzeln an, damit Bild und
// Bewegung zusammenpassen.
import { finni } from './finni.mjs';
import { helen } from './helen.mjs';
import { janosch } from './janosch.mjs';
import { elder, greta, kid, mira, smith, trader, warden } from './village.mjs';
import { Body, V, mat, rotY, clamp, enlarge, big } from './engine.mjs';
import { REST, keyed, mixPose } from './rig.mjs';

const TAU = Math.PI * 2, sin = Math.sin, cos = Math.cos;
export const M = {
  skin: mat('#7a3a40 #b66c60 #e2a690 #f9d2b4 #ffecd8', { skin: 1, rim: 0.25 }), pale: mat('#6a4654 #aa7e82 #deb2aa #f8dcd0 #fff3ea', { skin: 1, rim: 0.25 }),
  sallow: mat('#544050 #927a7a #ccb4a4 #ecdac6 #fbf0e2', { skin: 1, rim: 0.25 }),
  blond: mat('#4a2a1c #8e5c34 #cc9a50 #f0cc80 #fff2c8', { hair: 1, strand: 0.12, gloss: 0.26, lift: 0.04 }),
  auburn: mat('#300f14 #682622 #a2462c #d07842 #f4b47c', { hair: 1, strand: 0.12, gloss: 0.24 }),
  raven: mat('#07060f #151330 #2b2954 #50528a #a0a8dc', { hair: 1, strand: 0.12, gloss: 0.30 }),
  white: mat('#4a5078 #8088b0 #bcc4de #e6eaf6 #ffffff', { hair: 1, strand: 0.14, gloss: 0.18 }),
  steel: mat('#141830 #2c3658 #526488 #8498b8 #bccce0 #f2f8ff', { metal: 0.55 }), edge: mat('#9cc4dc #d4ecf8 #ffffff', { glow: 1 }),
  dark: mat('#07080f #121524 #232a3e #3a445c #5e6c84', { metal: 0.3 }),
  wine: mat('#2a0414 #600c22 #a01c30 #d63c44 #f88068', { cloth: 0.42 }),
  cream: mat('#5c5470 #9890a8 #ccc4d0 #f0eaec #ffffff', { cloth: 0.42 }),
  black: mat('#05050c #0e0e1c #1b1b2e #2e2f48 #4a4c6c', { cloth: 0.42 }),
  silver: mat('#524c62 #8c8698 #c2bcc0 #e4ded6 #ffffff', { hair: 1, strand: 0.11, gloss: 0.18, lift: 0.05 }), halo: mat('#e8a83c #ffdc84 #fff8dc', { glow: 1 }),
  porcelain: mat('#664254 #a67a88 #dcb2b2 #f6dcd4 #fff2ea', { skin: 1, rim: 0.25 }),
  paper: mat('#8a7660 #c0ac8c #e8dab8 #fbf4dc #ffffff', { lift: 0.2, rim: 0.2 }),
  cyan: mat('#2fb8f0 #8cecff #eaffff', { glow: 1 }), arcane: mat('#9a50ff #cf9cff #f8eeff', { glow: 1 }),
  ember: mat('#ff6a1c #ffb648 #fff2b8', { glow: 1 }), flash: mat('#ffa030 #ffe070 #ffffff', { glow: 1 }),
  runeB: mat('#2487cc #48c0f4', { glow: 1 }), runeV: mat('#7038c8 #a868f8', { glow: 1 }), seal: mat('#c01424 #f0303c', { glow: 1 }),
  wood: mat('#1c1014 #3e2420 #643e2c #8e6242 #bc9264'),
};

// ---------- Schwertposen ----------
// Grundhaltung: Seitstand, Katana beidhändig vor der Hüfte, Spitze zum Gegner.
const guard = { hip: [0, -5, -2], lean: 0.10, twist: -0.42, headY: 0.30, fR: [-8, 0, -11], fL: [7, 0, 9], hR: [-3, 36, 17], hL: [4, 34, 14], wep: [0.02, 0.62, 0.78], two: 1, wind: 2 };
const breath = (p, t, amp = 1) => mixPose(p, { ...p, hip: V.add(p.hip ?? REST.hip, [0, -1.3 * amp, 0]), lean: (p.lean ?? 0) + 0.03 * amp, hR: V.add(p.hR ?? REST.hR, [-0.3, -1.3 * amp, 0]), hL: V.add(p.hL ?? REST.hL, [0.3, -1.3 * amp, 0]) }, 0.5 - 0.5 * cos(t * TAU));
const stride = (t, len, high, o = {}) => {
  const s = sin(t * TAU), c = cos(t * TAU);
  return { fR: [-5, Math.max(-s, 0) * high, c * len], fL: [5, Math.max(s, 0) * high, -c * len], toeR: c * 0.35, toeL: -c * 0.35,
    hR: [-14, 35 + Math.abs(c) * 1.5, 3 - c * len * 0.85], hL: [14, 35 + Math.abs(c) * 1.5, 3 + c * len * 0.85],
    hip: [s * 0.8, -1.2 - Math.abs(c) * 1.8, 0], twist: c * 0.16, ...o };
};
const hitOf = g => [[0, g], [0.3, { ...g, lean: -0.46, headP: -0.40, hip: [0, -4, -8], fL: [7, 3, 4], hR: [-19, 46, 10], hL: [18, 48, 12], two: 0, wep: [-0.3, 0.8, 0.5], wind: -9, eye: 0.15, mouth: 0.6 }, 'snap'], [0.65, { ...g, lean: -0.20, hip: [0, -7, -6], two: 0, hR: [-16, 40, 10], eye: 0.4, wind: -3 }], [1, { ...g, hip: [0, -5, -3] }]];
const kneel = { hip: [0, -17, -3], lean: 0.44, headP: 0.26, fR: [-7, 0, -15], fL: [7, 0, 9], toeR: 0.9, hR: [-8, 40, 18], hL: [12, 34, 13], wep: [0, -1, 0.05], eye: 0.55, mouth: 0.35 };
const downOf = (g, k = kneel) => [[0, hitOf(g)[1][1]], [0.45, { ...k, lean: 0.58 }], [1, { hip: [0, -26, -5], lean: 1.34, headP: 0.55, headR: 0.3, fR: [-7, 0, -17], fL: [7, 0, -15], toeR: 1.1, toeL: 1.1, hR: [-17, 25, 24], hL: [15, 25, 26], wep: [-0.9, 0, 0.5], eye: 0 }]];
const cheerOf = g => t => ({ ...g, two: 0, lean: -0.10, headP: -0.18, twist: 0, hip: [0, -2 + Math.abs(sin(t * TAU)) * 4, 0], fR: [-7, Math.abs(sin(t * TAU)) * 2, -3], fL: [7, Math.abs(sin(t * TAU)) * 2, 4], hR: [-15, 90, 5], hL: [16, 40, 9], wep: [0.05, 1, 0.12], mouth: 0.9, eye: 1 });

const S = {
  // Kesa-giri: Klinge über die rechte Schulter, Ausfallschritt, schräg herab, Nachhall
  attack: [[0, guard], [0.16, { ...guard, hip: [0, -7, -5], twist: -0.7, hR: [-8, 44, 4], wep: [-0.1, 0.95, 0.1] }], [0.36, { ...guard, hip: [0, -6, -8], twist: -1.05, lean: -0.10, hR: [-14, 66, -10], wep: [-0.25, 0.55, -0.80], wind: -2, eye: 0.8 }],
    [0.48, { ...guard, hip: [0, -5, -6], twist: -1.0, lean: -0.06, fL: [6, 5, 14], hR: [-13, 70, -8], wep: [-0.25, 0.75, -0.62] }],
    [0.60, { ...guard, hip: [0, -10, 9], twist: 0.30, lean: 0.36, fL: [6, 0, 22], hR: [-2, 50, 31], wep: [0.20, 0.10, 1], wind: 15, mouth: 1, eye: 0.9 }, 'snap'],
    [0.70, { ...guard, hip: [0, -12, 11], twist: 0.78, lean: 0.48, fL: [6, 0, 22], toeR: 0.5, hR: [9, 36, 24], wep: [0.70, -0.42, 0.50], wind: 13, mouth: 0.8 }, 'snap'],
    [0.86, { ...guard, hip: [0, -12, 11], twist: 0.80, lean: 0.46, fL: [6, 0, 22], toeR: 0.5, hR: [10, 35, 22], wep: [0.74, -0.42, 0.42], wind: 6 }], [1, guard]],
  // Kiriage: aus der Tiefe quer nach oben
  attack2: [[0, S0()], [0.30, { ...S0(), hip: [0, -14, 4], twist: 0.95, hR: [12, 34, 14], wep: [0.80, -0.42, -0.10] }],
    [0.48, { ...guard, hip: [0, -6, 10], twist: -0.10, lean: 0.10, fL: [6, 0, 21], hR: [2, 44, 32], wep: [0.35, -0.05, 1], wind: 10, mouth: 1 }, 'snap'],
    [0.62, { ...guard, hip: [0, -2, 9], twist: -0.75, lean: -0.16, headP: -0.12, fL: [6, 0, 20], hR: [-12, 74, 16], wep: [-0.45, 0.85, 0.05], wind: 14, mouth: 0.9 }, 'snap'],
    [0.84, { ...guard, hip: [0, -2, 8], twist: -0.78, lean: -0.16, fL: [6, 0, 20], hR: [-12, 75, 14], wep: [-0.5, 0.85, -0.05], wind: 5 }], [1, guard]],
  // Tsuki: Klinge zurückziehen, waagerechter Stich mit gestrecktem Bein
  attack3: [[0, guard], [0.34, { ...guard, hip: [0, -9, -9], twist: -0.95, lean: 0.06, hR: [-13, 47, -10], wep: [0.10, 0.04, 1], eye: 0.7 }], [0.46, { ...guard, hip: [0, -10, -9], twist: -1.0, lean: 0.06, hR: [-13, 47, -11], wep: [0.10, 0.04, 1], fL: [6, 4, 13] }],
    [0.58, { ...guard, hip: [0, -13, 13], twist: 0.45, lean: 0.46, fL: [6, 0, 26], fR: [-7, 0, -16], toeR: 0.7, hR: [-1, 43, 41], wep: [0, 0.02, 1], wind: 19, mouth: 1 }, 'snap'],
    [0.82, { ...guard, hip: [0, -13, 13], twist: 0.42, lean: 0.44, fL: [6, 0, 26], fR: [-7, 0, -16], toeR: 0.7, hR: [-1, 43, 40], wep: [0, 0.02, 1], wind: 9 }], [1, guard]],
};
function S0() { return { ...guard, hip: [0, -12, 10], twist: 0.78, lean: 0.46, fL: [6, 0, 22], toeR: 0.5, hR: [10, 35, 22], wep: [0.74, -0.42, 0.42], wind: 5 }; }
const sheathed = { ...guard, sheath: 1, two: 0, hip: [0, -15, -2], lean: 0.56, twist: 0.42, headP: -0.16, headY: -0.20, fR: [-9, 0, -16], fL: [8, 0, 13], toeR: 0.5, hL: [13, 31, 8], wep: [0.2, 0.3, 1], wind: 2, eye: 0.75 };
const IAI = {
  set: [[0, guard], [0.35, { ...guard, two: 0, hip: [0, -7, -2], twist: 0.1, hR: [2, 40, 20], hL: [12, 33, 8], wep: [0.6, 0.5, 0.5] }], [0.62, { ...sheathed, hip: [0, -9, -2], lean: 0.3 }], [1, sheathed]],
  cut: [[0, sheathed], [0.16, { ...sheathed, sheath: 0, hip: [0, -15, 6], twist: 0.30, lean: 0.55, hR: [10, 32, 24], wep: [0.85, -0.42, 0.45], mouth: 0.8, wind: 12 }, 'snap'], [0.30, { ...sheathed, sheath: 0, hip: [0, -16, 13], twist: -0.35, lean: 0.52, fL: [8, 0, 25], fR: [-9, 0, -19], hR: [-4, 46, 38], wep: [0.10, 0.30, 1], mouth: 1, wind: 20 }, 'snap'],
    [0.44, { ...sheathed, sheath: 0, hip: [0, -16, 14], twist: -1.0, lean: 0.46, fL: [8, 0, 26], fR: [-9, 0, -19], hR: [-23, 70, 16], wep: [-0.66, 0.85, -0.10], mouth: 0.9, wind: 18 }, 'snap'], [1, { ...sheathed, sheath: 0, hip: [0, -16, 14], twist: -1.02, lean: 0.44, fL: [8, 0, 26], fR: [-9, 0, -19], hR: [-24, 72, 12], wep: [-0.70, 0.82, -0.22], wind: 6 }]],
  // Noto: Blut abschlagen, Klinge über den Handrücken führen, einrasten
  noto: [[0, { ...sheathed, sheath: 0, hip: [0, -10, 6], twist: -0.9, lean: 0.25, hR: [-24, 66, 10], wep: [-0.75, 0.75, -0.2] }], [0.18, { ...guard, two: 0, hip: [0, -5, 0], twist: -0.5, lean: 0.05, hR: [-20, 42, 18], hL: [12, 33, 8], wep: [-0.6, -0.55, 0.55] }, 'snap'], [0.45, { ...guard, two: 0, hip: [0, -3, 0], twist: 0.2, lean: 0.04, headP: 0.12, hR: [6, 40, 25], hL: [11, 33, 9], wep: [0.80, 0.25, -0.1], eye: 0.35 }],
    [0.72, { ...guard, hip: [0, -3, 0], sheath: 0, two: 0, twist: 0.35, headP: 0.2, hR: [10, 38, 30], hL: [12, 33, 9], wep: [0.05, -0.28, -1], eye: 0.1 }], [0.88, { ...guard, sheath: 1, two: 0, hip: [0, -3, 0], twist: 0.35, headP: 0.22, hL: [12, 33, 9], eye: 0.05 }], [1, { ...guard, sheath: 1, two: 0, hip: [0, -4, 0], twist: 0.35, headP: 0.24, hL: [12, 33, 9], eye: 0.05 }]],
};
const airUp = { ...guard, two: 1, hip: [0, 0, 0], lean: -0.10, headP: -0.16, fR: [-6, 9, -11], fL: [6, 17, 7], toeR: 0.9, toeL: 0.5, hR: [-5, 92, 0], wep: [0.05, 0.62, -0.78], up: -0.05, wind: 5 };
const dive = { ...guard, two: 1, hip: [0, 0, 0], lean: 0.22, headP: 0.20, twist: 0, fR: [-7, 19, -13], fL: [6, 26, 1], toeR: 1.0, toeL: 0.6, hR: [-2, 52, 17], wep: [0, -1, 0.10], up: 0.55, wind: 3, mouth: 1 };
const impact = { ...guard, two: 1, hip: [0, -21, 0], lean: 0.50, headP: 0.12, twist: 0, fR: [-10, 0, -15], fL: [10, 0, 11], toeR: 0.9, hR: [-1, 36, 20], wep: [0, -1, 0.12], wind: 4 };
const AIR = {
  leap: [[0, guard], [0.30, { ...guard, hip: [0, -17, -2], lean: 0.46, hR: [-6, 24, 6], wep: [0.1, -0.35, -0.9], wind: -3 }], [0.48, { ...guard, hip: [0, 4, 3], lean: -0.05, headP: -0.25, fR: [-7, 1, -10], fL: [6, 6, 4], toeR: 1.1, toeL: 0.9, hR: [-6, 70, 14], wep: [0, 0.9, 0.3], wind: 6, mouth: 0.7 }, 'snap'], [0.74, airUp], [1, { ...airUp, lean: -0.20, wep: [0.05, 0.35, -0.95] }]],
  land: [[0, { ...impact, hip: [0, -25, 0], lean: 0.62, up: 0.35, mouth: 0.9 }], [0.22, { ...impact, hip: [0, -26, 0], lean: 0.60, wind: 10 }], [0.55, { ...impact, eye: 0.5 }], [0.72, { ...impact, hip: [0, -14, 0], lean: 0.3 }], [0.85, { ...guard, hip: [0, -7, 0], hR: [-6, 46, 18], wep: [-0.1, 0.1, 1] }], [1, guard]],
};
const sway = (p, amp = 2) => t => ({ ...p, wind: (p.wind ?? 0) + sin(t * TAU) * amp });
const spinPose = { ...guard, two: 0, hip: [0, -11, 2], lean: 0.12, twist: 0.10, headY: 0, fR: [-11, 0, -5], fL: [12, 0, 7], hR: [-29, 45, 9], hL: [24, 47, -5], wep: [-1, 0.03, 0.22], wind: 13, mouth: 0.7 };
const run = (t, o) => ({ ...stride(t, 21, 13), lean: 0.62, headP: -0.12, hip: [0, -8 + Math.abs(sin(t * TAU)) * 5, 0], wind: 20, ...o });
const swordSheets = {
  idle: { n: 6, pose: t => breath(guard, t), loop: 1 }, stand: { n: 6, dirs: 3, pose: t => breath({ hR: [-14, 35, 4], hL: [13, 34, 7], sheath: 1, idleHand: 1, wep: [0, 1, 0], wind: 2 }, t), loop: 1 }, walk: { n: 9, dirs: 3, pose: t => ({ ...stride(t, 10, 5), sheath: 1, idleHand: 1, wind: 4 }), loop: 1 },
  run: { n: 8, c: 192, pose: t => run(t, { hR: [-17, 36, -17], hL: [13, 38, -9], wep: [-0.25, -0.12, -1] }), loop: 1 },
  attack: { n: 13, c: 256, keys: S.attack, trail: 1 }, attack2: { n: 11, c: 256, keys: S.attack2, trail: 1 }, attack3: { n: 11, c: 256, keys: S.attack3, trail: 1 },
  iai_set: { n: 7, c: 192, keys: IAI.set }, iai_cut: { n: 9, c: 256, keys: IAI.cut, trail: 1 }, noto: { n: 12, c: 192, keys: IAI.noto },
  dash: { n: 4, c: 192, pose: t => run(t, { lean: 0.86, hip: [0, -13 + Math.abs(sin(t * TAU)) * 3, 0], hR: [-19, 33, -21], hL: [14, 36, -13], wep: [-0.35, 0.02, -1], wind: 27, eye: 0.8 }), loop: 1 },
  lunge: { n: 3, c: 256, pose: sway({ ...S.attack3[3][1] }, 3), loop: 1 }, spin: { n: 10, c: 256, pose: () => spinPose, yaw: t => -t * TAU, loop: 1, trail: 2 },
  leap: { n: 8, c: 224, keys: AIR.leap }, dive: { n: 3, c: 192, pose: sway(dive, 4), loop: 1 }, land: { n: 10, c: 192, keys: AIR.land },
  focus: { n: 6, c: 192, pose: t => ({ ...guard, hip: [0, -8, 0], lean: 0.02, twist: -0.2, fR: [-10, 0, -7], fL: [10, 0, 7], hR: [-3, 46, 17], wep: [0, 1, 0.05], up: 0.36 + 0.06 * sin(t * TAU), wind: 2, eye: 0.55, a: 1 }), loop: 1 },
  aim: { n: 4, c: 192, pose: t => breath({ ...guard, hip: [0, -8, -5], twist: -0.75, hR: [-9, 48, 4], wep: [0.05, 0.10, 1] }, t), loop: 1 }, block: { n: 4, c: 192, pose: t => breath({ ...guard, hip: [0, -9, -4], lean: -0.02, two: 0, hR: [-11, 56, 21], hL: [12, 55, 21], wep: [0.96, 0.22, 0.05], eye: 0.8 }, t), loop: 1 },
  cheer: { n: 6, c: 192, pose: cheerOf(guard), loop: 1 }, hit: { n: 5, c: 192, keys: hitOf(guard) }, down: { n: 8, c: 192, keys: downOf(guard) }, weak: { n: 6, pose: t => breath(kneel, t), loop: 1 },
};

// ---------- Zauberposen ----------
const lean = { ...kneel, hR: [-13, 44, 17], wep: [0.02, 1, 0.03] };   // auf den Stab gestützt
const calm = { hip: [0, -1, 0], lean: 0.04, twist: -0.25, headY: 0.15, fR: [-6, 0, -4], fL: [6, 0, 5], hR: [-20, 40, -2], hL: [13, 37, 11], wep: [0, 1, 0.05], wind: 2 };
const signUp = { ...calm, twist: -0.10, hR: [-21, 44, -4], hL: [2, 53, 21], wep: [-0.10, 1, -0.05], b: 1 };          // zwei Finger vor dem Gesicht
const lifted = { ...signUp, hip: [0, 0, 0], fR: [-4, 5, -5], fL: [5, 9, -1], toeR: 1.0, toeL: 0.8, up: 0.34, wind: 4, eye: 0.12, a: 1 };
const MAGE = {
  attack: [[0, calm], [0.34, { ...calm, hip: [0, -4, -5], twist: -0.9, lean: -0.08, hR: [-20, 58, -8], hL: [12, 46, 18], wep: [-0.2, 0.55, -0.8] }], [0.56, { ...calm, hip: [0, -8, 9], twist: 0.6, lean: 0.36, fL: [6, 0, 18], hR: [-1, 42, 30], hL: [17, 40, -5], wep: [0.35, 0.02, 1], wind: 12, mouth: 0.9 }, 'snap'], [0.80, { ...calm, hip: [0, -8, 9], twist: 0.75, lean: 0.34, fL: [6, 0, 18], hR: [4, 38, 27], hL: [17, 40, -5], wep: [0.6, -0.1, 0.8], wind: 6 }], [1, calm]],
  // Fingerzeichen -> Talismane kreisen -> Arm schleudert den Bann nach vorn
  sign: [[0, calm], [0.4, { ...signUp, hL: [5, 44, 19] }], [0.7, { ...signUp, up: 0.12, a: 0.5 }], [1, { ...lifted, a: 1 }]],
  release: [[0, lifted], [0.28, { ...calm, hip: [0, 1, -5], twist: 0.6, lean: -0.16, headP: -0.1, fR: [-5, 3, -8], fL: [5, 8, 4], hR: [-19, 50, 2], hL: [20, 58, -12], wep: [-0.2, 0.9, -0.3], up: 0.2, a: 1, b: 1 }],
    [0.46, { ...calm, hip: [0, -6, 9], twist: -0.55, lean: 0.32, fL: [6, 0, 18], fR: [-7, 0, -10], hR: [-22, 44, -4], hL: [6, 53, 33], wep: [-0.35, 0.85, -0.35], wind: 16, mouth: 1, a: 0 }, 'snap'], [0.78, { ...calm, hip: [0, -6, 9], twist: -0.55, lean: 0.30, fL: [6, 0, 18], fR: [-7, 0, -10], hR: [-22, 44, -4], hL: [6, 53, 32], wep: [-0.35, 0.85, -0.35], wind: 8, mouth: 0.6 }], [1, calm]],
  // Beschwörung: Stab hoch, dreht über dem Kopf, rammt ihn in den Boden
  summon: [[0, calm], [0.25, { ...calm, hip: [0, -4, -2], lean: 0.12, hR: [-16, 30, 6] }], [0.45, { ...calm, hip: [0, 3, 0], lean: -0.14, headP: -0.25, fR: [-6, 3, -4], fL: [6, 3, 4], hR: [-9, 84, 9], hL: [6, 80, 11], wep: [0.02, 1, 0.05], up: 0.3, mouth: 0.8, a: 1 }], [0.60, { ...calm, hip: [0, 3, 0], lean: -0.16, headP: -0.25, hR: [-9, 85, 9], hL: [6, 81, 11], up: 0.35, mouth: 0.9, a: 1, wep: [0.02, 1, 0.05] }],
    [0.70, { ...calm, hip: [0, -11, 3], lean: 0.32, fR: [-9, 0, -7], fL: [9, 0, 10], hR: [-19, 34, 9], hL: [20, 50, 6], wep: [0, 1, 0.02], wind: 12, mouth: 1, c: 1 }, 'snap'], [1, { ...calm, hip: [0, -10, 3], lean: 0.24, fR: [-9, 0, -7], fL: [9, 0, 10], hR: [-19, 36, 8], hL: [21, 54, 6], wep: [0, 1, 0.02], up: 0.15, wind: 5, c: 0.6 }]],
};
const mageSheets = {
  idle: { n: 6, pose: t => breath(calm, t), loop: 1 }, stand: { n: 6, dirs: 3, pose: t => breath({ ...calm, twist: 0, headY: 0 }, t), loop: 1 }, walk: { n: 9, dirs: 3, pose: t => ({ ...stride(t, 9, 4), hR: [-17, 42, 9], wep: [0, 1, 0.05], wind: 4 }), loop: 1 },
  run: { n: 8, c: 192, pose: t => ({ ...stride(t, 14, 8), lean: 0.36, headP: -0.1, hip: [0, -3 + Math.abs(sin(t * TAU)) * 3, 0], hR: [-16, 42, 2], wep: [-0.1, 0.5, -0.85], wind: 15 }), loop: 1 },
  attack: { n: 10, c: 192, keys: MAGE.attack, trail: 3 }, sign: { n: 7, c: 192, keys: MAGE.sign }, float: { n: 8, c: 192, pose: t => ({ ...lifted, hip: [0, sin(t * TAU) * 1.5, 0], up: 0.34 + 0.05 * sin(t * TAU), mouth: 0.25 + 0.25 * sin(t * TAU * 3) }), loop: 1 },
  release: { n: 11, c: 192, keys: MAGE.release }, summon: { n: 13, c: 192, keys: MAGE.summon }, chant: { n: 6, c: 192, pose: t => ({ ...MAGE.summon[5][1], up: 0.22 + 0.06 * sin(t * TAU), wind: 5 + sin(t * TAU) * 2, mouth: 0.35 + 0.3 * sin(t * TAU * 2), eye: 0.7, c: 0.8, a: 1 }), loop: 1 },
  aim: { n: 4, c: 192, pose: t => breath({ ...calm, hL: [6, 50, 26], twist: -0.45, wep: [-0.1, 1, 0.1] }, t), loop: 1 }, block: { n: 4, c: 192, pose: t => breath({ ...calm, hip: [0, -6, -3], hR: [-6, 48, 21], hL: [9, 48, 20], wep: [0.45, 0.9, 0.05], eye: 0.7, a: 1 }, t), loop: 1 },
  cheer: { n: 6, c: 192, pose: cheerOf(calm), loop: 1 }, hit: { n: 5, c: 192, keys: hitOf(calm) }, down: { n: 8, c: 192, keys: downOf(calm, lean) }, weak: { n: 6, pose: t => breath(lean, t), loop: 1 },
};

// ---------- Roboterposen ----------
const idleBot = { hip: [0, -4, -1], lean: 0.10, twist: -0.25, headY: 0.18, fR: [-9, 0, -8], fL: [8, 0, 8], hR: [-19, 33, 8], hL: [18, 33, 9], wep: [0, 0, 1], wind: 2 };
const hold = { ...idleBot, hip: [0, -9, -3], lean: 0.06, twist: -0.55, headY: 0.42, fR: [-11, 0, -13], fL: [10, 0, 12], hR: [-11, 35, 8], hL: [4, 41, 27], wep: [0.02, 0.02, 1] };  // schwere Waffe an der Hüfte
const kick = (p, k) => ({ ...p, hip: V.add(p.hip, [0, 0.4 * k, -2.4 * k]), lean: p.lean - 0.05 * k, hR: V.add(p.hR, [0, 0.8 * k, -2.6 * k]), hL: V.add(p.hL, [0, 0.8 * k, -2.6 * k]) });
const shoulder = { ...idleBot, hip: [0, -6, -2], lean: 0.12, twist: -0.75, headY: 0.60, headR: 0.10, fR: [-10, 0, -13], fL: [9, 0, 11], hR: [-10, 52, 9], hL: [2, 53, 30], wep: [0.02, 0.0, 1] };
/** Schwere Waffe um k Stufen (je rund 7 Grad im Bild) nach oben richten: Oberkörper lehnt mit, Knie federn */
const lift = (p, k) => { const a = k * 0.1; return { ...p, wep: [0.02, sin(a), cos(a)], lean: p.lean - a * 0.42, headP: (p.headP ?? 0) - a * 0.30, hip: V.add(p.hip, [0, -a * 3, -a * 4]), hR: V.add(p.hR, [0, -a * 5, -a * 2]) }; };
const crouch = { ...idleBot, hip: [0, -19, -2], lean: 0.22, twist: 0, headP: -0.10, fR: [-11, 0, -16], fL: [11, 0, 12], toeR: 0.9, hR: [-15, 36, 20], hL: [15, 36, 20] };
const BOT = {
  gun_on: [[0, idleBot], [0.30, { ...idleBot, twist: 0.30, hip: [0, -6, -2], hR: [-14, 40, -14], hL: [16, 38, 10] }], [0.55, { ...hold, hip: [0, -6, -3], hR: [-14, 48, -2], hL: [6, 50, 20], c: 0.45, wep: [0, 0.4, 1] }], [0.80, { ...hold, hip: [0, -11, -3], c: 1 }, 'snap'], [1, { ...hold, c: 1 }]],
  rifle_on: [[0, idleBot], [0.35, { ...idleBot, twist: 0.25, hR: [-13, 44, -14] }], [0.7, { ...shoulder, hR: [-12, 44, 6], hL: [4, 46, 24], c: 0.7, wep: [0, -0.25, 1] }], [1, { ...shoulder, c: 1 }]],
  pod_on: [[0, idleBot], [0.35, { ...crouch, hip: [0, -13, -1], lean: 0.35 }], [0.55, { ...crouch, lean: 0.34, c: 0.2 }], [0.85, { ...crouch, c: 1.0 }], [1, { ...crouch, c: 1 }]],
  // Energie-Naginata formen, Anlaufschritt, Speerwurf aus der Hüfte über die Schulter
  spear_on: [[0, idleBot], [0.4, { ...idleBot, hR: [-20, 58, 12], hL: [16, 44, 14], wep: [0.1, 0.3, 1], c: 0.2 }], [1, { ...idleBot, hip: [0, -5, -4], twist: -0.7, hR: [-22, 66, -4], hL: [10, 50, 25], wep: [0.06, 0.10, 1], c: 1 }]],
  spear_throw: [[0, { ...idleBot, hip: [0, -5, -4], twist: -0.7, hR: [-22, 66, -4], hL: [10, 50, 25], wep: [0.06, 0.10, 1], c: 1 }], [0.36, { ...idleBot, hip: [0, -8, -10], twist: -1.15, lean: -0.24, fL: [8, 7, 14], hR: [-19, 68, -19], hL: [8, 58, 27], wep: [0.06, 0.18, 1], c: 1, wind: -4 }],
    [0.56, { ...idleBot, hip: [0, -9, 12], twist: 0.55, lean: 0.46, fL: [8, 0, 25], fR: [-9, 0, -14], toeR: 0.8, hR: [-6, 62, 34], hL: [19, 38, -8], wep: [0, -0.1, 1], c: 0, wind: 17 }, 'snap'], [0.80, { ...idleBot, hip: [0, -12, 13], twist: 0.95, lean: 0.62, fL: [8, 0, 25], fR: [-9, 0, -14], toeR: 0.8, hR: [8, 32, 34], hL: [19, 38, -10], wep: [0.4, -0.7, 0.6], c: 0, wind: 8 }], [1, idleBot]],
  call: [[0, idleBot], [0.35, { ...idleBot, hip: [0, -7, 0], hR: [-16, 34, 14] }], [0.6, { ...idleBot, hip: [0, 0, 0], lean: -0.12, headP: -0.38, hR: [-12, 92, 5], hL: [18, 32, -4], wep: [0.05, 1, 0.05], a: 1, wind: 8 }, 'snap'], [1, { ...idleBot, hip: [0, -1, 0], lean: -0.12, headP: -0.38, hR: [-12, 92, 5], hL: [18, 32, -4], wep: [0.05, 1, 0.05], a: 1.4, wind: 4 }]],
  mend: [[0, idleBot], [0.4, { ...idleBot, hip: [0, -6, 0], twist: 0, hR: [-8, 44, 20], hL: [8, 44, 20], a: 0.6 }], [0.65, { ...idleBot, hip: [0, -3, 3], twist: 0, lean: 0.14, hR: [-14, 52, 28], hL: [14, 52, 28], wep: [0, 0.2, 1], a: 1.6, wind: 6 }], [1, { ...idleBot, hip: [0, -3, 3], twist: 0, lean: 0.12, hR: [-14, 52, 28], hL: [14, 52, 28], wep: [0, 0.2, 1], a: 1.2, wind: 4 }]],
};
const botSheets = {
  idle: { n: 6, pose: t => breath(idleBot, t), loop: 1 }, stand: { n: 6, dirs: 3, pose: t => breath({ ...idleBot, twist: 0, headY: 0, hip: [0, -3, 0] }, t), loop: 1 }, walk: { n: 9, dirs: 3, pose: t => ({ ...stride(t, 10, 5), wep: [0, -0.3, 1], wind: 3 }), loop: 1 },
  run: { n: 8, c: 192, pose: t => ({ ...stride(t, 16, 9), lean: 0.42, headP: -0.1, hip: [0, -6 + Math.abs(sin(t * TAU)) * 4, 0], wep: [0, -0.2, 1], wind: 15, jet: 1 }), loop: 1 },
  gun_on: { n: 9, c: 224, keys: BOT.gun_on, gear: 'gun' }, gun_off: { n: 9, c: 224, keys: BOT.gun_on, rev: 1, gear: 'gun', smoke: 1 },
  rifle_on: { n: 8, c: 224, keys: BOT.rifle_on, gear: 'rifle' }, rifle_off: { n: 7, c: 224, keys: BOT.rifle_on, rev: 1, gear: 'rifle' },
  pod_on: { n: 9, c: 224, keys: BOT.pod_on, gear: 'pod' }, pod_fire: { n: 6, c: 224, pose: t => ({ ...kick(crouch, 0.6 + 0.6 * cos(t * TAU * 3)), c: 1, a: Math.floor(t * 6) + 1, wind: 8 }), loop: 1, gear: 'pod' }, pod_off: { n: 8, c: 224, keys: BOT.pod_on, rev: 1, gear: 'pod' },
  spear_on: { n: 8, c: 256, keys: BOT.spear_on, gear: 'spear' }, spear_throw: { n: 12, c: 256, keys: BOT.spear_throw, gear: 'spear' }, call: { n: 9, c: 192, keys: BOT.call, gear: 'call' }, mend: { n: 9, c: 192, keys: BOT.mend, gear: 'mend' },
  aim: { n: 4, c: 224, pose: t => breath({ ...hold, c: 1 }, t), loop: 1, gear: 'gun' },
  // Waffe heben: Bild k zielt k Stufen nach oben; dazu Feuer und Laden in jeder Neigung (unten)
  gun_aim: { n: 8, c: 256, pose: t => ({ ...lift(hold, t * 8), c: 1 }), loop: 1, gear: 'gun' }, rifle_aim: { n: 8, c: 256, pose: t => ({ ...lift(shoulder, t * 8), c: 1 }), loop: 1, gear: 'rifle' }, block: { n: 4, c: 192, pose: t => breath({ ...idleBot, hip: [0, -9, -3], lean: 0.18, twist: 0, headP: 0.1, hR: [5, 50, 21], hL: [-5, 53, 23], wep: [0.7, 0.7, 0.1] }, t), loop: 1 },
  attack: { n: 10, c: 192, keys: [[0, idleBot], [0.35, { ...idleBot, twist: -0.9, hip: [0, -5, -6], hR: [-20, 44, -16] }], [0.55, { ...idleBot, twist: 0.6, hip: [0, -8, 9], lean: 0.34, fL: [8, 0, 20], hR: [-3, 46, 38], hL: [18, 38, -4], wind: 14 }, 'snap'], [0.8, { ...idleBot, twist: 0.6, hip: [0, -8, 9], lean: 0.32, fL: [8, 0, 20], hR: [-3, 46, 36], hL: [18, 38, -4] }], [1, idleBot]] },
  cheer: { n: 6, c: 192, pose: cheerOf(idleBot), loop: 1 }, hit: { n: 5, c: 192, keys: hitOf(idleBot) }, down: { n: 8, c: 192, keys: downOf(idleBot) }, weak: { n: 6, pose: t => breath(kneel, t), loop: 1 },
};
for (let k = 0; k < 8; k++) {
  const g = lift(hold, k), r = lift(shoulder, k), back = (p, q) => ({ ...p, hip: V.add(p.hip, [0, -0.3 * q, -2.4 * q]), lean: p.lean - 0.05 * q });
  botSheets[`gun_fire${k}`] = { n: 4, c: 256, pose: t => ({ ...back(g, 0.5 + 0.5 * cos(t * TAU * 2)), c: 1, a: Math.floor(t * 4 + 0.01) % 2 === 0 ? 1 : 0.45, b: t * TAU / 3, wind: 7 }), loop: 1, gear: 'gun' };
  botSheets[`rifle_charge${k}`] = { n: 4, c: 256, pose: t => ({ ...r, hR: V.add(r.hR, [0, sin(t * TAU) * 0.4, 0]), c: 1, a: 0.6 + 0.4 * t, b: t * TAU, wind: 5 }), loop: 1, gear: 'rifle' };
  botSheets[`rifle_fire${k}`] = { n: 7, c: 256, keys: [[0, { ...r, c: 1, a: 1 }], [0.16, { ...back(r, 3.4), headP: r.headP - 0.08, c: 1, a: 2, wind: 14 }, 'snap'], [0.5, { ...back(r, 2.2), c: 1, a: 0.4, wind: 8 }], [1, { ...r, c: 1, a: 0 }]], gear: 'rifle' };
}
// Dorfleute: Hände hängen locker neben dem Körper, kleine Schritte
const npcSheets = {
  stand: { n: 6, dirs: 3, pose: t => breath({ hR: [-12.5, 30, 3], hL: [12.5, 30, 3], hip: [0, -0.6, 0], fR: [-5.5, 0, -1.5], fL: [5.5, 0, 2], wind: 2 }, t), loop: 1 },
  walk: { n: 9, dirs: 3, pose: t => { const s = stride(t, 9.5, 4.5); return { ...s, hR: V.add(s.hR, [1.5, -4, 0]), hL: V.add(s.hL, [-1.5, -4, 0]), wind: 3.5 }; }, loop: 1 },
};

/** Papiertalisman (Ofuda) mit rotem Schriftzug; d = lange Achse, n = Blickrichtung */
export function ofuda(b, c, d, n, s = 1, m = M.paper) {
  d = V.norm(d); const x = V.norm(V.cross(d, n)), z = V.cross(x, d);
  b.g().box(m, c, [2.5 * s, 5.4 * s, 0.5], { ax: [x, d, z], rd: 0.3 });
  const at = (u, v) => V.add(c, V.add(V.add(V.mul(x, u * s), V.mul(d, v * s)), V.mul(z, 0.8)));
  b.g().cap(M.seal, at(0, 3.8), at(0, -3.8), 0.5 * s).cap(M.seal, at(-1.4, 2.0), at(1.4, 2.3), 0.45 * s).cap(M.seal, at(-1.5, -0.4), at(1.5, -0.1), 0.45 * s).cap(M.seal, at(-1.1, -2.6), at(1.2, -2.2), 0.45 * s);
}
const YAW = { side: 0.86, down: 0.16, up: Math.PI + 0.10 }, DIRS = ['side', 'down', 'up'];
const CAST = { serena: [helen, swordSheets, '#8cc8ff'], milo: [janosch, mageSheets, '#ffe0a8'], rax: [finni, botSheets, '#88f0ff'],
  npc_elder: [elder, npcSheets, '#8cc0d8'], npc_kid: [kid, npcSheets, '#8cb0ff'], npc_shop: [greta, npcSheets, '#a0a8ff'],
  npc_mira: [mira, npcSheets, '#ffd0a0'], npc_smith: [smith, npcSheets, '#ffb080'], npc_trader: [trader, npcSheets, '#ffe0a0'], npc_warden: [warden, npcSheets, '#a0b8ff'] };
const TRAIL = { serena: ['#41618c', '#a4c6de', '#ffffff'], milo: ['#a8742c', '#ffdc94', '#ffffff'] };

export const jobs = () => Object.entries(CAST).flatMap(([id, [, all]]) => Object.entries(all).map(([anim, s]) => ({ id, anim, n: s.n, w: s.dirs ? 128 : big(s.c ?? 128), h: s.dirs ? 128 : big(s.c ?? 128), rows: s.dirs ?? 1, loop: !!s.loop })));
export function frame(id, anim, i, row) {
  const [draw, all, rim] = CAST[id], s = all[anim], cell = s.c ?? 128; const time = i => { const t = s.loop ? i / s.n : i / (s.n - 1); return s.rev ? 1 - t : t; };
  const at = t => ({ ...REST, ...(s.keys ? keyed(s.keys, clamp(t)) : s.pose(t)) }); const t = time(i), p = at(t); p.t = i / s.n; if (id.startsWith('npc')) p.sheath = 0;
  const b = new Body(); draw(b, p, s); const turn = s.yaw ? s.yaw(t) : 0;
  const cfg = { w: cell, h: cell, ox: cell / 2, oy: cell / 2 + 56, yaw: YAW[DIRS[row]] + turn, rim };
  if (s.trail && draw.blade) {               // Weg der Klinge in den letzten anderthalb Bildern
    const N = 14, back = (s.trail === 2 ? 3.4 : 1.7) / (s.loop ? s.n : s.n - 1), pts = []; let way = 0;
    for (let k = 0; k <= N; k++) { const u = t - back * (1 - k / N); const q = at(s.loop ? u : Math.max(u, 0)), e = draw.blade(q); if (!e) continue; const f = s.yaw ? rotY((s.yaw(u)) - turn) : v => v; const n = e.map(f); if (pts.length) way += V.len(V.sub(n[1], pts[pts.length - 1][1])); pts.push(n); }
    if (way > 26 && pts.length > 2) cfg.trails = [{ pts, ramp: TRAIL[id], fade: s.trail === 2 ? 1.1 : 1.5, inner: 0.15 }];
  }
  return [b, s.dirs ? cfg : enlarge(cfg)];
}
/** Brustbild: ruhige Haltung, Blick zum Betrachter */
export function portrait(b, id, p) {
  const [draw, , rim] = CAST[id]; const q = { ...REST, ...p, lean: 0.02, headY: -0.05, hR: [-17, 32, 4], hL: [17, 32, 4], wep: id === 'milo' ? [-0.12, 1, 0] : [0, -1, 0.1], wind: 3, idleHand: 1, sheath: id === "serena" ? 1 : 0 }; if (p.wind > 9) q.wind = p.wind;
  if (id === 'milo') q.hR = [-27, 40, 4]; draw(b, q, {}); return [b.head, rim];
}
