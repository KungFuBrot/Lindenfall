// Helden und Dorfbewohner: Aussehen, Posen und Blätter.
// Jede Aktion besteht aus Phasen (ansetzen, ausholen, zuschlagen, nachschwingen,
// zurück). Das Spiel fährt sie über BattleFx._clip einzeln an, damit Bild und
// Bewegung zusammenpassen.
import { Body, V, mat, rotX, rotY, lerp, smooth, clamp, enlarge, big } from './engine.mjs';
import { REST, keyed, mixPose, skeleton, boot, cape, spikes, ribbon } from './rig.mjs';
import { head, locks } from './head.mjs';

const TAU = Math.PI * 2, sin = Math.sin, cos = Math.cos;
export const M = {
  skin: mat('#6c3438 #a8665a #d8a084 #f2caa8 #fde6cc', { lift: 0.26, rim: 0.25 }),
  pale: mat('#5c4a66 #94809a #cbb8c4 #ece0e4 #fffaf6', { lift: 0.36, rim: 0.25 }),
  blond: mat('#3e241a #7c5030 #b88a4c #e0bc7c #f6e6bc', { hair: 1, strand: 0.18, lift: 0.04 }),
  auburn: mat('#2a0e12 #5a221e #8e4028 #bc6c3c #e4a470', { hair: 1, strand: 0.18 }),
  raven: mat('#07060f #14122a #28264a #4a4a78 #9098c8', { hair: 1, strand: 0.18 }),
  white: mat('#4a5078 #8088b0 #bcc4de #e6eaf6 #ffffff', { hair: 1, strand: 0.22 }),
  steel: mat('#141830 #2c3658 #526488 #8498b8 #bccce0 #f2f8ff', { metal: 0.55 }), edge: mat('#9cc4dc #d4ecf8 #ffffff', { glow: 1 }),
  gun: mat('#0a141c #18303c #2c5260 #4c808a #8cb8ba #dcf4ee', { metal: 0.6 }),
  dark: mat('#07080f #121524 #232a3e #3a445c #5e6c84', { metal: 0.3 }),
  gold: mat('#4a2008 #8a4c10 #cc8a24 #f4c44c #fff0a8', { metal: 0.45 }),
  leather: mat('#1c0e10 #3c2220 #64382a #8e5a3c #bc8658', { cloth: 0.20 }),
  night: mat('#0a0a24 #18194a #2a2e74 #4450a4 #7488d4', { cloth: 0.42 }),
  violet: mat('#120822 #291542 #46276e #6b4498 #9c7cc4', { cloth: 0.42 }),
  wine: mat('#2a0414 #600c22 #a01c30 #d63c44 #f88068', { cloth: 0.42 }),
  moss: mat('#10201c #24402e #3e6442 #648e58 #98bc7c', { cloth: 0.42 }),
  cream: mat('#5c5470 #9890a8 #ccc4d0 #f0eaec #ffffff', { cloth: 0.42 }),
  black: mat('#05050c #0e0e1c #1b1b2e #2e2f48 #4a4c6c', { cloth: 0.42 }),
  ivory: mat('#3e3c4a #6e6a76 #9f9997 #c6beb2 #e2dac9', { cloth: 0.42 }), silver: mat('#4e4756 #867e88 #b9b1ab #dad1c2 #f2ebdd', { hair: 1, strand: 0.16, lift: 0.05 }), halo: mat('#e8a83c #ffdc84 #fff8dc', { glow: 1 }),
  porcelain: mat('#5a3a48 #966878 #cfa4a0 #efd4c8 #fdeee2', { lift: 0.30, rim: 0.25 }),
  silverware: mat('#2c2e40 #585c74 #9498ae #ccd0de #ffffff', { metal: 0.5 }),
  paper: mat('#8a7660 #c0ac8c #e8dab8 #fbf4dc #ffffff', { lift: 0.2, rim: 0.2 }),
  cyan: mat('#2fb8f0 #8cecff #eaffff', { glow: 1 }), arcane: mat('#9a50ff #cf9cff #f8eeff', { glow: 1 }),
  ember: mat('#ff6a1c #ffb648 #fff2b8', { glow: 1 }), flash: mat('#ffa030 #ffe070 #ffffff', { glow: 1 }),
  runeB: mat('#2487cc #48c0f4', { glow: 1 }), runeV: mat('#7038c8 #a868f8', { glow: 1 }), seal: mat('#c01424 #f0303c', { glow: 1 }),
  wood: mat('#1c1014 #3e2420 #643e2c #8e6242 #bc9264'), rope: mat('#5c4428 #947446 #ccac70 #f0dca4'),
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
const downOf = g => [[0, hitOf(g)[1][1]], [0.45, { ...kneel, lean: 0.58 }], [1, { hip: [0, -26, -5], lean: 1.34, headP: 0.55, headR: 0.3, fR: [-7, 0, -17], fL: [7, 0, -15], toeR: 1.1, toeL: 1.1, hR: [-17, 25, 24], hL: [15, 25, 26], wep: [-0.9, 0, 0.5], eye: 0 }]];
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
  leap: { n: 8, c: 192, keys: AIR.leap }, dive: { n: 3, c: 192, pose: sway(dive, 4), loop: 1 }, land: { n: 10, c: 192, keys: AIR.land },
  focus: { n: 6, c: 192, pose: t => ({ ...guard, hip: [0, -8, 0], lean: 0.02, twist: -0.2, fR: [-10, 0, -7], fL: [10, 0, 7], hR: [-3, 46, 17], wep: [0, 1, 0.05], up: 0.36 + 0.06 * sin(t * TAU), wind: 2, eye: 0.55, a: 1 }), loop: 1 },
  aim: { n: 4, c: 192, pose: t => breath({ ...guard, hip: [0, -8, -5], twist: -0.75, hR: [-9, 48, 4], wep: [0.05, 0.10, 1] }, t), loop: 1 }, block: { n: 4, c: 192, pose: t => breath({ ...guard, hip: [0, -9, -4], lean: -0.02, two: 0, hR: [-11, 56, 21], hL: [12, 55, 21], wep: [0.96, 0.22, 0.05], eye: 0.8 }, t), loop: 1 },
  cheer: { n: 6, c: 192, pose: cheerOf(guard), loop: 1 }, hit: { n: 5, c: 192, keys: hitOf(guard) }, down: { n: 8, c: 192, keys: downOf(guard) }, weak: { n: 6, pose: t => breath(kneel, t), loop: 1 },
};

// ---------- Zauberposen ----------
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
  cheer: { n: 6, c: 192, pose: cheerOf(calm), loop: 1 }, hit: { n: 5, c: 192, keys: hitOf(calm) }, down: { n: 8, c: 192, keys: downOf(calm) }, weak: { n: 6, pose: t => breath(kneel, t), loop: 1 },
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
const npcSheets = k => ({ stand: k.stand, walk: k.walk });

// ---------- Bauteile ----------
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
/** Papiertalisman (Ofuda) mit rotem Schriftzug; d = lange Achse, n = Blickrichtung */
export function ofuda(b, c, d, n, s = 1, m = M.paper) {
  d = V.norm(d); const x = V.norm(V.cross(d, n)), z = V.cross(x, d);
  b.g().box(m, c, [2.5 * s, 5.4 * s, 0.5], { ax: [x, d, z], rd: 0.3 });
  const at = (u, v) => V.add(c, V.add(V.add(V.mul(x, u * s), V.mul(d, v * s)), V.mul(z, 0.8)));
  b.g().cap(M.seal, at(0, 3.8), at(0, -3.8), 0.5 * s).cap(M.seal, at(-1.4, 2.0), at(1.4, 2.3), 0.45 * s).cap(M.seal, at(-1.5, -0.4), at(1.5, -0.1), 0.45 * s).cap(M.seal, at(-1.1, -2.6), at(1.2, -2.2), 0.45 * s);
}
/** Katana: langer Griff mit Rautenwicklung, kleines rundes Stichblatt, schmale, deutlich gebogene
 *  Klinge (Sori) mit heller Härtelinie an der Schneide. L = Länge ab der rechten Hand */
const SORI = 9.5;
const tsuka = (b, at, from, to) => b.g().cap(M.night, at(from), at(to), 1.25, 1.15, { bands: [[0.0, 0.05, M.gold], [0.12, 0.19, M.cream], [0.26, 0.33, M.cream], [0.40, 0.47, M.cream], [0.54, 0.61, M.cream], [0.68, 0.75, M.cream], [0.82, 0.89, M.cream]] });
function katana(b, h, d, edge, L = 58) {
  const at = f => V.add(h, V.mul(d, f));
  tsuka(b, at, -13, 3.6); b.g().cap(M.gold, at(3.7), at(4.7), 2.7, 2.7).cap(M.gold, at(4.7), at(6.4), 1.5, 1.3);
  b.g().blade(M.steel, at(5.4), at(L), edge, 1.65, 0.8, { tip: 11, curve: -SORI }); b.g().blade(M.edge, V.add(at(6.4), V.mul(edge, 0.95)), V.add(at(L - 1.5), V.mul(edge, 0.75)), edge, 0.55, 0.75, { tip: 11, curve: -SORI });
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
/** Helen: Ronin in Nachtblau, Katana, Fuchsmaske am Haar, rotes Band */
function helen(b, p) {
  const { sk, mouth, sd, d } = swordRig(p); const R = HS.head, wind = p.wind, up = p.up;
  // Haori: offener Mantel mit Wellensaum
  cape(b, M.night, sk, { w: 8.8, flare: 0.70, len: 50, r: 3.3, n: 7, wind: wind + 3, up, t: p.t, torn: 0.10, back: 4.5, bands: [[0.80, 0.86, M.cream], [0.90, 0.94, M.runeB]] });
  // Hakama: weite, geteilte Hose; darunter Schienbeinplatten
  leg(b, sk, 'R', M.black, M.steel, M.black, { r0: 5.2, r1: 4, r2: 3 }); leg(b, sk, 'L', M.black, M.steel, M.black, { r0: 5.2, r1: 4, r2: 3 });
  for (const [h, k, a] of [[sk.hipR, sk.knR, sk.anR], [sk.hipL, sk.knL, sk.anL]]) b.g().cone(M.wine, V.add(h, [0, 3, 0]), V.add(V.mix(k, a, 0.30), [0, 0, -wind * 0.12]), 5.6, 8.0, { n: 5, amp: 0.13, k: 2, pow: 0.8 });
  // Oberkörper: weißer Kimono, dunkler Brustpanzer, Obi mit Schleife
  b.g().ell(M.cream, sk.up([0, 17, 0]), [8.2, 9, 6], { ax: sk.tx }).ell(M.cream, sk.up([0, 7, 0]), [6.2, 7.5, 5], { ax: sk.tx, k: 3 });
  // Revers: laufen vom Nacken über die Schultern und kreuzen auf der Brust
  for (const [i, q] of [[[-3.4, 26.4, -3.4], [-5.8, 23.6, 2.4], [-2.6, 16, 6.0], [2.8, 8.6, 6.0]], [[3.4, 26.4, -3.4], [5.8, 23.6, 2.4], [2.8, 16.6, 6.6], [-1.6, 10.6, 6.8]]].entries()) b.g().chain(M.night, q.map(sk.up), 1.9 - i * 0.1, 1.5, { k: 0.8 });
  b.g().ell(M.night, sk.up([0, 22.6, -1.6]), [10.6, 3.6, 5.0], { ax: sk.tx });
  b.g().cone(M.wine, sk.up([0, 9, 0]), sk.up([0, 2, 0]), 6.6, 7.0).ring(M.gold, sk.up([0, 5.5, 0]), sk.tx[1], 6.9, 0.8); ribbon(b.g(), M.wine, sk.up([-5, 4, -5]), 26, p.t, { wind: wind + 2, up, r: 2.2 }); ribbon(b, M.wine, sk.up([-3, 4, -6]), 20, p.t, { wind: wind + 3, up, r: 2.0, ph: 1.4 });
  // Scheide an der linken Hüfte
  const saya = [0, 0.33, 0.67, 1].map(f => V.add(V.add(mouth, V.mul(sd, 52 * f)), V.mul(V.norm(sk.tilt([0, 1, -0.24])), SORI * f * f)));
  b.g().chain(M.black, saya, 1.9, 1.4, { bands: [[0, 0.04, M.gold], [0.13, 0.17, M.wine], [0.20, 0.23, M.wine], [0.95, 1.01, M.gold]] });
  for (const s of ['L', 'R']) {
    const e = s === 'R' ? sk.elR : sk.elL, h = arm(b, sk, s, M.cream, M.black, M.skin, { r0: 3.6, r1: 3, r2: 2.5, hand: 2.5, bands: [[0.35, 0.82, M.steel]] }), S1 = s === 'R' ? sk.shR : sk.shL;
    b.g().ball(M.night, V.add(S1, [0, 0.4, 0]), 4.7).cone(M.night, S1, V.add(V.mix(S1, e, 1.05), [0, -2.4, -wind * 0.10]), 4.4, 6.6, { k: 1.5, n: 4, amp: 0.10, bands: [[0.84, 0.95, M.cream]] });
  }
  // Schulterpanzer aus Lamellen (links, zum Betrachter)
  for (let i = 0; i < 3; i++) b.g().box(i % 2 ? M.steel : M.black, V.add(sk.shL, sk.tilt([3.4 + i * 1.0, 2.6 - i * 3.6, 0.6])), [1.5, 2.1, 5.2 - i * 0.3], { ax: [sk.tilt(V.norm([1, 0.35, 0])), sk.tilt(V.norm([-0.35, 1, 0])), sk.tx[2]], rd: 0.8 });
  b.g().ring(M.cream, sk.up([0, 24, -0.5]), sk.tilt([0, 1, 0.3]), 4.4, 1.6);
  // Kopf
  const kopf = b.begin();
  head(b, M.skin, sk, { wide: 0.95, jaw: 0.98, chinW: 0.85, cheek: 1.12, noseO: 1.08, noseW: 0.86, ew: 0.176, eh: 0.092, tilt: 0.20, brow: '#7a5426', browW: 0.036, browT: 0.20, iris: ['#0e3462', '#2a72b4', '#8ccdf0'], full: 1.05, smile: -0.15, scar: [0.30, -0.20, 0.52, -0.42, 0.010], mouth: p.mouth, eye: p.eye });
  b.g().ell(M.blond, V.add(sk.head, sk.hf([0, 2.0, -2.6])), [R * 0.90, R * 0.90, R * 0.88], { ax: sk.ax });
  const H = { t: p.t, wind, up, sway: 1 };
  locks(b, M.blond, sk, [
    // Scheitel links: Pony fällt nach rechts, einzelne Strähnen ins Gesicht
    [[0.24, 0.98, 0.26], [-0.10, 0.92, 0.88], [-0.52, 0.20, 0.96], 0.25], [[0.22, 0.99, 0.18], [-0.40, 0.98, 0.70], [-0.78, 0.10, 0.70], 0.27], [[0.26, 0.97, 0.30], [0.16, 0.80, 0.96], [-0.10, 0.24, 1.04], 0.20], [[0.24, 0.96, 0.32], [0.30, 0.72, 0.96], [0.16, 0.06, 1.05], 0.14],
    [[0.28, 0.96, 0.24], [0.60, 0.86, 0.66], [0.70, 0.12, 0.76], 0.24], [[0.30, 0.95, 0.16], [0.82, 0.70, 0.40], [0.80, -0.30, 0.56], 0.22], [[0.76, 0.40, 0.30], [0.98, -0.20, 0.46], [0.74, -1.02, 0.50], 0.17], [[-0.74, 0.40, 0.30], [-0.98, -0.20, 0.46], [-0.78, -1.10, 0.48], 0.18], [[-0.70, 0.50, 0.10], [-1.00, 0.0, 0.18], [-0.86, -0.78, 0.22], 0.20], [[0.70, 0.50, 0.10], [1.00, 0.0, 0.18], [0.88, -0.70, 0.22], 0.20],
    // zurückgekämmtes Deckhaar
    [[0.1, 1.02, 0.2], [-0.2, 1.10, -0.40], [-0.12, 0.66, -0.98], 0.30], [[0.36, 0.95, 0.16], [0.52, 0.98, -0.40], [0.14, 0.64, -0.98], 0.28], [[-0.30, 0.95, 0.2], [-0.66, 0.90, -0.36], [-0.20, 0.60, -0.96], 0.28], [[0.20, 1.0, 0.1], [0.34, 1.16, 0.0], [0.60, 1.10, -0.20], 0.10], [[-0.1, 1.0, 0.0], [-0.22, 1.18, -0.20], [-0.50, 1.10, -0.44], 0.10]], H);
  // Pferdeschwanz mit rotem Band
  const tail = V.add(sk.head, sk.hf([0, R * 0.62, -R * 1.0])); b.g().ball(M.wine, tail, 3.0);
  for (let i = -1; i <= 1; i++) { const pts = []; for (let j = 0; j <= 6; j++) { const f = j / 6, w = sin(p.t * TAU - f * 3 + i) * 2.2 * f; pts.push(V.add(tail, [i * 3.4 * f + w * 0.6, (5 * sin(f * 2.2) - 60 * f * f) * (1 - Math.min(wind * 0.034, 0.75)) + up * 58 * f, -(6 + 9 * f + wind * 1.5) * f - w])); } b.g().chain(M.blond, pts, 4.2, 0.7, { k: 1.4 }); }
  ribbon(b.g(), M.wine, V.add(tail, [1, 0, -1]), 22, p.t, { wind: wind + 4, up, r: 1.4, ph: 2 }); ribbon(b, M.wine, V.add(tail, [-1, 0, -1]), 26, p.t, { wind: wind + 3, up, r: 1.4 });
  // Fuchsmaske seitlich am Kopf
    const f0 = V.add(sk.head, sk.hf([R * 0.88, 5.4, -1.6])), fx = [sk.hf(V.norm([0.2, 0, -1])), sk.hf([0, 1, 0]), sk.hf(V.norm([1, 0.1, 0.2]))]; const F = v => V.add(f0, V.add(V.add(V.mul(fx[0], v[0]), V.mul(fx[1], v[1])), V.mul(fx[2], v[2])));
  b.g().ell(M.cream, F([0, 0, 0]), [5.2, 5.6, 2.2], { ax: fx }).cap(M.cream, F([0, -2, 1.5]), F([0, -4.6, 3.6]), 2.4, 0.9, { k: 1 }).cap(M.cream, F([-3.4, 3.4, 0]), F([-5, 9.4, -0.4]), 1.9, 0.4, { k: 1 }).cap(M.cream, F([3.4, 3.4, 0]), F([5, 9.4, -0.4]), 1.9, 0.4, { k: 1 });
  b.g().cap(M.seal, F([-3.4, 1, 2]), F([-1.2, 0, 2.6]), 0.7).cap(M.seal, F([3.4, 1, 2]), F([1.2, 0, 2.6]), 0.7).cap(M.seal, F([0, 4.2, 2.2]), F([0, 2.0, 2.7]), 0.7);
  b.resize(kopf, sk.neck, HS.k);
  // Waffe
  if (p.sheath > 0.6) { const g = V.mul(sd, -1); const gr = f => V.add(mouth, V.mul(g, f)); tsuka(b, gr, 17.5, 1.6); b.g().cap(M.gold, gr(0.6), gr(1.6), 2.7, 2.7); b.mark('tip', mouth); }
  else { const h = sk.haR, L = 58, e = edgeOf(d); katana(b, h, d, e, L); b.light(V.add(h, V.mul(d, 28)), '#8cc8e8', 16 + p.a * 20, 0.18 + p.a * 0.65).mark('tip', V.add(V.add(h, V.mul(d, L)), V.mul(e, -SORI))).mark('hilt', V.add(h, V.mul(d, 8))); }
}
helen.blade = p => { const { sk, d } = swordRig(p); return p.sheath > 0.5 ? null : [V.add(sk.haR, V.mul(d, 16)), V.add(V.add(sk.haR, V.mul(d, 58)), V.mul(edgeOf(d), -SORI))]; };

const JS = { leg: 45, torso: 28.5, ref: 24, sh: 10.4, head: 12.4, arm: 16.6, hipw: 5, k: 0.735 };
/** Janosch: Dämonenjäger im hellen Mantel. Silbernes Haar, goldene Augen, ein Stab mit
 *  großem Ring. Nichts an ihm ist überirdisch, und doch: Mantelbahnen wie Schwungfedern,
 *  der Ring steht oft genau hinter seinem Kopf. Er sagt nie, was er ist. */
function janosch(b, p) {
  const sk = skeleton(p, JS), R = JS.head, wind = p.wind, up = p.up;
  // Mantelschöße: lange, spitze Bahnen in zwei Lagen, wie angelegte Schwingen
  for (const [lay, n, len, wide, tilt] of [[0, 7, 58, 8.6, 0], [1, 5, 40, 7.4, 1.6]]) for (let i = 0; i < n; i++) {
    const u = i / (n - 1) * 2 - 1, L = len * (1 - 0.20 * Math.abs(u) + 0.05 * sin(i * 2.4)), pts = []; const open = 0.55 + up * 1.7 + wind * 0.012;
    for (let j = 0; j <= 6; j++) { const f = j / 6, w = sin(p.t * TAU - f * 3 + i * 0.8 + lay) * (0.8 + wind * 0.08) * f * 2, out = wind * 1.05 * Math.pow(f, 1.25);
      pts.push(V.add(sk.up([u * wide * (1 + open * f), 22 - lay * 1.5, -4.4 - (1 - u * u) * 1.8 - tilt]), [w * 0.5 + u * up * 26 * f, -Math.sqrt(Math.max(1 - Math.min(out / L, 0.95) ** 2, 0.05)) * L * f * (1 - 1.25 * up), -out - w - f * 3.2 - up * 8 * f])); }
b.g().curl(M.ivory, pts[0], V.add(V.mul(pts[3], 2), V.mul(V.add(pts[0], pts[6]), -0.5)), pts[6], 3.1, { root: 0.9, full: 0.5, end: 0.05, bands: [[0.88, 1.01, lay ? M.gold : M.night]] });
  }
  // Jägerkluft: dunkle Hose, hohe Stiefel, Beinriemen
  const lo = { r0: 4.8, r1: 4.0, r2: 3.5, size: 1.02, bands: [[0.08, 0.16, M.leather], [0.44, 0.52, M.silverware]] }; leg(b, sk, 'R', M.black, M.leather, M.leather, lo); leg(b, sk, 'L', M.black, M.leather, M.leather, lo);
  // Rumpf: nachtblaue Weste mit Silberschließen, Schärpe wie Helens Obi
  b.g().ell(M.night, sk.up([0, 16.5, 0]), [8.2, 9.4, 5.9], { ax: sk.tx }).ell(M.night, sk.up([0, 7, 0]), [6.2, 7.5, 5], { ax: sk.tx, k: 3 });
  for (let i = 0; i < 4; i++) b.g().cap(M.silverware, sk.up([-1.8, 11 + i * 3.1, 5.6 + sin(i) * 0.2]), sk.up([1.8, 11 + i * 3.1, 5.6 + sin(i) * 0.2]), 0.55);
  b.g().cone(M.wine, sk.up([0, 8, 0]), sk.up([0, 2.4, 0]), 6.4, 6.9).ring(M.gold, sk.up([0, 5.2, 0]), sk.tx[1], 6.7, 0.7); ribbon(b.g(), M.wine, sk.up([4.5, 4, 3.5]), 24, p.t, { wind: wind * 0.6, up, r: 1.7, x: 1.5 });
  // Mantelvorderseiten: offen, fallen bis übers Knie, hoher Kragen
  for (const s of [-1, 1]) {
    const hemk = V.add(V.mix(s < 0 ? sk.hipR : sk.hipL, s < 0 ? sk.knR : sk.knL, 0.95), [s * 3.6, -4, 1.4 - wind * 0.55]);
    const mid = sk.up([s * 8.2, 7, 6.6]); b.g().curl(M.ivory, sk.up([s * 5.2, 24.5, 1.4]), mid, hemk, 3.2, { root: 0.8, full: 0.62, end: 0.35, bands: [[0.93, 1.01, M.gold]] }).curl(M.ivory, sk.up([s * 7.0, 23.5, 0.4]), V.add(mid, [s * 1.6, 0, -3]), V.add(hemk, [s * 2.2, 1, -3.4]), 3.4, { k: 1.5, root: 0.8, full: 0.6, end: 0.35, bands: [[0.93, 1.01, M.gold]] });
    b.g().chain(M.night, [sk.up([s * 2.6, 27.6, -2.6]), sk.up([s * 5.2, 25.4, 1.0]), sk.up([s * 4.6, 18.5, 5.8])], 1.5, 0.8, { k: 0.6 });
    b.g().ell(M.ivory, sk.up([s * 4.6, 26.2, -1.6]), [2.8, 3.6, 4.2], { ax: sk.tx });
  }
  // Ärmel: am Oberarm eine Lage federförmiger Zungen, Handschuhe
  for (const s of ['L', 'R']) {
    const e = s === 'R' ? sk.elR : sk.elL, S1 = s === 'R' ? sk.shR : sk.shL, q = s === 'R' ? -1 : 1, h = arm(b, sk, s, M.ivory, M.ivory, M.leather, { r0: 4.2, r1: 3.6, r2: 3.0, hand: 2.6, bands: [[0.60, 0.66, M.gold], [0.80, 1.01, M.leather]] });
    b.g().ball(M.ivory, V.add(S1, [0, 0.3, 0]), 4.7).cap(M.ivory, S1, V.mix(S1, e, 0.8), 4.6, 4.4, { k: 1 });
    for (let i = 0; i < 4; i++) { const a = -0.9 + i * 0.6, d0 = V.norm(V.sub(e, S1)); const o0 = V.add(S1, sk.tilt([q * (2.4 + cos(a) * 1.6), 2.6, sin(a) * 3.6])); const o1 = V.add(V.add(o0, V.mul(d0, 13.5 - Math.abs(a) * 1.6)), sk.tilt([q * (1.4 + up * 5), up * 5, -wind * 0.10])); b.g().curl(i % 2 ? M.ivory : M.cream, o0, V.add(V.mix(o0, o1, 0.5), sk.tilt([q * 1.6, 0.5, 0])), o1, 2.5, { root: 0.95, full: 0.45 }); }
    b.g().ring(M.gold, V.mix(e, h, 0.62), V.sub(h, e), 3.5, 0.6);
  }
  if (p.b > 0.5) { const h = sk.haL; b.g().cap(M.leather, h, V.add(h, [0.6, 6.4, 0.6]), 1.1, 0.8).cap(M.leather, h, V.add(h, [-1.0, 6.2, 0.8]), 1.1, 0.8); }   // Schwertfinger
  // Bannzettel am Gürtel
  for (const x of [-6.2, -3.4]) ofuda(b, sk.up([x, -1.5, 5.4]), [0.05, 1, 0.12 + wind * 0.02], [-0.2, 0, 1], 0.72);
  const kopf = b.begin();
  head(b, M.porcelain, sk, { wide: 0.93, jaw: 0.96, chin: 1.10, chinW: 0.92, cheek: 1.18, gaunt: 0.15, ridge: 0.6, noseL: 1.25, noseO: 1.05, noseW: 0.84, hook: 0.25, ew: 0.180, eh: 0.080, tilt: 0.12, lid: 1.2, lash: 0.9, iris: ['#7a4406', '#e8a020', '#fff0a0'], ink: '#2c1c2c', white: '#f4f0ec', brow: '#93868c', browW: 0.028, browT: -0.10, browY: 0.012, browL: 1.02, full: 0.9, mw: 0.150, smile: 0.45, lip: '#a65654', lipL: '#cf8880', mouth: p.mouth, eye: p.eye * 0.86 + 0.02 });
  b.g().ell(M.silver, V.add(sk.head, sk.hf([0, 2.2, -2.6])), [R * 0.89, R * 0.90, R * 0.88], { ax: sk.ax });
  const H = { t: p.t, wind, up, sway: 1 };
  locks(b, M.silver, sk, [
    // Mittelscheitel, fällt weich um das Gesicht bis auf die Schultern
    [[-0.02, 1.02, 0.36], [-0.56, 0.92, 0.86], [-0.62, 0.06, 0.82], 0.22], [[0.02, 1.02, 0.36], [0.56, 0.92, 0.86], [0.64, 0.10, 0.80], 0.21], [[-0.04, 1.02, 0.28], [-0.88, 0.86, 0.66], [-0.76, -0.62, 0.66], 0.22], [[0.04, 1.02, 0.28], [0.88, 0.86, 0.66], [0.78, -0.52, 0.66], 0.22],
    [[-0.10, 1.02, 0.12], [-1.08, 0.74, 0.34], [-0.86, -1.18, 0.46], 0.25], [[0.10, 1.02, 0.12], [1.08, 0.74, 0.34], [0.88, -1.12, 0.46], 0.25], [[-0.16, 1.0, -0.10], [-1.16, 0.60, 0.02], [-0.90, -1.62, 0.02], 0.30], [[0.16, 1.0, -0.10], [1.16, 0.60, 0.02], [0.92, -1.56, 0.02], 0.30],
    [[-0.10, 1.0, -0.30], [-1.02, 0.60, -0.62], [-0.72, -1.95, -0.62], 0.36], [[0.10, 1.0, -0.30], [1.02, 0.60, -0.62], [0.74, -1.90, -0.62], 0.36], [[0.0, 1.0, -0.40], [-0.40, 0.90, -1.18], [-0.28, -2.10, -1.02], 0.38], [[0.0, 1.0, -0.40], [0.40, 0.90, -1.18], [0.30, -2.05, -1.02], 0.38],
    [[-0.52, 0.80, 0.40], [-0.86, 1.02, 0.20], [-1.06, 0.52, 0.10], 0.09]], H);
  // Ohrring: eine einzelne kleine Feder
  { const e0 = V.add(sk.head, sk.hf([R * 0.80, -R * 0.30, 0.6])); b.g().ball(M.gold, e0, 0.8).blade(M.cream, V.add(e0, [0, -0.8, 0]), V.add(e0, [0.6 + sin(p.t * TAU) * 0.5, -8.5 + up * 6, -wind * 0.12]), sk.hf([0, 0, 1]), 1.5, 0.5, { tip: 2.2, curve: 1.2 }); }
  b.resize(kopf, sk.neck, JS.k);
  // Ringstab: schlanker, dunkler Schaft, großer Ring mit Lichtfaden und zwei losen Ringen
  const h = sk.haR, d = V.norm(p.wep), at = f => V.add(h, V.mul(d, f)), sd = V.norm(V.cross(d, [0.3, 0, 1])), n = V.cross(sd, d); const foot = Math.max(-38, -(h[1] - 1) / Math.max(d[1], 0.2));
  b.g().cap(M.night, at(foot), at(23), 1.2, 1.35, { bands: [[0.0, 0.05, M.gold], [0.52, 0.56, M.gold], [0.94, 1.01, M.gold]] }).cap(M.gold, at(22), at(25), 2.0, 1.2, { k: 0.5 });
  const mid = at(35), arcR = 10.4; b.g(); for (let i = 0; i < 20; i++) { const a0 = 0.34 + i / 20 * (TAU - 0.68), a1 = 0.34 + (i + 1) / 20 * (TAU - 0.68), q = a => V.add(mid, V.add(V.mul(sd, sin(a) * arcR), V.mul(d, cos(a) * arcR))), r = a => 0.75 + 0.85 * sin((a - 0.34) / (TAU - 0.68) * Math.PI); b.cap(M.gold, q(a0), q(a1), r(a0), r(a1), { k: 0.3 }); }
  const lit = 0.55 + (p.a + p.c) * 0.5; b.g().ring(M.halo, mid, n, arcR - 2.3, 0.45 + 0.35 * (p.a + p.c));
  for (const s of [-1, 1]) b.g().ring(M.gold, V.add(mid, V.add(V.mul(sd, s * (arcR - 1.2)), V.add(V.mul(d, -arcR * 0.55), [sin(p.t * TAU + s) * 0.6, -2.2, 0]))), n, 2.6, 0.6);
  b.light(mid, '#ffcc70', 30 + (p.a + p.c) * 14, lit).mark('tip', mid).mark('hand', V.add(sk.haL, [0, 5, 2]));
  // Beim Zaubern kreisen Bannzettel, dazwischen einzelne Federn
  if (p.a > 0.05) for (let i = 0; i < 6; i++) { const a = p.t * TAU + i / 6 * TAU, r = 29 * p.a, c = V.add(sk.chest, [cos(a) * r, 4 + sin(a * 2 + i) * 3, sin(a) * r]); if (i % 2) ofuda(b, c, [sin(a) * 0.12, 1, 0.1], [cos(a), 0, sin(a)], 0.95 * smooth(p.a)); else { b.g().blade(M.cream, V.add(c, [0, 5 * p.a, 0]), V.add(c, [sin(a) * 2, -5 * p.a, 0]), [cos(a), 0.2, sin(a)], 1.8 * p.a + 0.2, 0.5, { tip: 2.0, curve: 1.5 }); b.light(V.add(c, [cos(a) * 3, 0, sin(a) * 3]), '#ffcc70', 12, 0.5); } }
}
janosch.blade = p => { const sk = skeleton(p, JS), d = V.norm(p.wep); return [V.add(sk.haR, V.mul(d, 25)), V.add(sk.haR, V.mul(d, 45))]; };

const FS = { leg: 37, torso: 29, ref: 26, sh: 13.6, head: 11, arm: 16.4, hipw: 7, k: 0.84 };
/** Finni: Mecha-Samurai mit Kabuto-Hörnern, Herzkern und verwandelbarem Waffenarm */
function finni(b, p, o) {
  const gear = o.gear, c = smooth(clamp(p.c)); const hs = { ...FS }; let q = p;
  const d = V.norm(p.wep); if ((gear === 'gun' || gear === 'rifle') && c > 0.4) { const s0 = skeleton(p, hs); q = { ...p, hLabs: V.mix(s0.haL, V.add(s0.haR, V.mul(d, gear === 'gun' ? 19 : 22)).map((v, i) => v + (i === 1 ? (gear === 'gun' ? 7 : -2) : 0)), c) }; }
  const sk = skeleton(q, hs), wind = p.wind, up = p.up;
  cape(b, M.wine, sk, { w: 6.5, flare: 0.5, len: 27, r: 2.7, n: 5, wind: wind + 4, up, t: p.t, torn: 0.35, back: 7, bands: [[0.86, 0.92, M.gold]] });
  const lo = { r0: 4.6, r1: 5.2, r2: 6.0, size: 1.5, bands: [[0.10, 0.20, M.wine], [0.55, 0.62, M.runeB], [0.86, 1.01, M.gold]] };
  leg(b, sk, 'R', M.dark, M.gun, M.gun, lo); leg(b, sk, 'L', M.dark, M.gun, M.gun, lo); for (const k of [sk.knR, sk.knL]) b.g().ell(M.gold, V.add(k, [0, 0, 2.8]), [3.8, 4, 3.2]);
  if (o.jet) for (const a of [sk.anR, sk.anL]) b.g().cap(M.cyan, V.add(a, [0, 1, -6]), V.add(a, [0, 1, -15 - sin(p.t * TAU * 2) * 3]), 2.6, 0.4);
  // Kusazuri: Panzerschürzen mit roten Schnüren
  b.g().ell(M.dark, sk.up([0, 2, 0]), [9, 6, 7], { ax: sk.tx }); for (const a of [-1.25, -0.42, 0.42, 1.25, 2.4, -2.4]) for (let i = 0; i < 2; i++) { const e = [sk.tilt([cos(a), 0, -sin(a)]), sk.tilt(V.norm([sin(a) * 0.32, 1, cos(a) * 0.32])), sk.tilt([sin(a), 0, cos(a)])]; b.g().box(i ? M.gun : M.wine, sk.up([sin(a) * (10 + i * 1.6), -1.6 - i * 5, cos(a) * (8 + i * 1.6)]), [3.6, 2.9, 0.9], { ax: e, rd: 0.7 }); }
  b.g().ell(M.gun, sk.up([0, 17, 0.6]), [12.6, 11.2, 9.4], { ax: sk.tx }).ell(M.gun, sk.up([0, 7, 0]), [8.4, 6, 7], { ax: sk.tx, k: 2 }); b.g().ring(M.wine, sk.up([0, 9, 0]), sk.tx[1], 9.2, 1.5);
  b.g().ring(M.gold, sk.up([0, 17.5, 9.2]), sk.tx[2], 4.6, 1.3).ball(M.cyan, sk.up([0, 17.5, 7.8]), 3.6); b.g(); for (const s of [-1, 1]) b.cap(M.cyan, sk.up([s * 6.6, 21, 7.6]), sk.up([s * 9.2, 13, 6.2]), 0.8); b.light(sk.up([0, 17, 16]), '#38d8e8', 22, 0.9);
  // Rückentornister, aus dem die Waffen kommen
  b.g().box(M.dark, sk.up([0, 15, -11.5]), [9, 8.6, 4], { ax: sk.tx, rd: 2 }).box(M.gold, sk.up([0, 21, -11.5]), [9.4, 1, 4.4], { ax: sk.tx }); for (const s of [-1, 1]) b.g().ball(M.cyan, sk.up([s * 5, 11, -15.6]), 1.6);
  const ao = { r0: 4.2, r1: 4.6, r2: 5.4, hand: 4.0, bands: [[0.15, 0.25, M.gold], [0.6, 0.68, M.runeB]] }; arm(b, sk, 'L', M.dark, M.gun, M.dark, ao); arm(b, sk, 'R', M.dark, M.gun, M.dark, ao);
  const h = sk.haR, side = V.norm(V.cross(Math.abs(d[1]) > 0.9 ? [0, 0, 1] : [0, 1, 0], d)), upv = V.cross(d, side), at = (f, u = 0, v = 0) => V.add(h, V.add(V.mul(d, f), V.add(V.mul(side, u), V.mul(upv, v))));
  let tip = V.add(h, V.mul(V.norm(V.sub(h, sk.elR)), 6));
  if (gear === 'gun' && c > 0.05) {          // Gatling: Trommel, sechs Läufe, Tragegriff, Patronengurt
    const L = 34 * c; b.g().box(M.dark, at(1, 0, 1), [5.4, 5.0, 8], { ax: [side, upv, d], rd: 1.6 }).box(M.gold, at(-4, 0, 1), [5.8, 5.4, 1.4], { ax: [side, upv, d] }).cap(M.gun, at(7), at(12), 5.6, 5.6); b.g().cap(M.dark, at(3, 0, 6), at(3, 0, 9.4), 1.2).cap(M.dark, at(3, 0, 9.4), at(15, 0, 9.4), 1.4).cap(M.dark, at(15, 0, 9.4), at(15, 0, 5), 1.2);
    b.g(); for (let i = 0; i < 6; i++) { const a = p.b + i / 6 * TAU; b.cap(M.steel, at(11, cos(a) * 3.5, sin(a) * 3.5), at(12 + L, cos(a) * 3.5, sin(a) * 3.5), 1.35, 1.25, { bands: [[0.95, 1.01, M.dark]] }); }
    b.g().ring(M.gold, at(12 + L * 0.45), d, 4.6, 1.0).ring(M.gold, at(12 + L * 0.90), d, 4.6, 1.1); b.g().cap(M.cyan, at(-1, 5.6, 1), at(6, 5.6, 1), 0.9);
    const belt = [at(0, -5, -1), at(-6, -8, -9), sk.up([-9, 2, -8]), sk.up([-7, 9, -13])]; b.g(); for (let i = 0; i < 12; i++) { const f = i / 11 * 3, k = Math.min(Math.floor(f), 2), e = V.mix(belt[k], belt[k + 1], f - k); b.cap(M.gold, V.add(e, [-1.6, 0, 0]), V.add(e, [1.8, 0, 0.4]), 1.1, 0.8); }
    tip = at(14 + L);
    if (p.a > 0) { const k = p.a, z = 7 + 10 * k; b.g().cap(M.flash, tip, V.add(tip, V.mul(d, z * 1.7)), 4.2 * k + 1, 0.4); for (let i = 0; i < 6; i++) { const a = p.b * 2 + i / 6 * TAU; b.cap(M.flash, V.add(tip, V.mul(d, 1)), V.add(at(16 + L + z * 0.55), V.add(V.mul(side, cos(a) * z * 0.75), V.mul(upv, sin(a) * z * 0.75))), 2.0 * k, 0.3, { k: 1 }); } b.light(V.add(tip, V.mul(d, 4)), '#ffb040', 64 * k + 16, 1.0 * k);
      const e = at(4, -7 - p.b * 7, 6 + sin(p.b * 3) * 6); b.g().cap(M.gold, e, V.add(e, [-2, 1.4, 0.6]), 1.0, 0.8); }
    if (o.smoke) for (let i = 0; i < 4; i++) { const f = (p.t * 1.4 + i / 4) % 1; b.g().ball(M.cream, V.add(tip, [sin(f * 5 + i) * 2.5, 4 + f * 26, 0]), 2.6 * sin(f * Math.PI) * c); }
  }
  if (gear === 'rifle' && c > 0.05) {        // Strahlgewehr: zwei Schienen, dazwischen sammelt sich das Licht
    const L = 44 * c; b.g().box(M.gun, at(0, 0, 0.6), [3, 4.4, 11], { ax: [side, upv, d], rd: 1.4 }).box(M.dark, at(-12, 0, -0.6), [2.4, 5.4, 5], { ax: [side, upv, d], rd: 1.4 }).box(M.gold, at(9, 0, 0.6), [3.4, 4.9, 1.2], { ax: [side, upv, d] }); b.g().cap(M.dark, at(-2, 0, 7), at(8, 0, 7), 1.7).ball(M.cyan, at(9, 0, 7), 1.5);
    for (const s of [-1, 1]) b.g().blade(M.steel, at(9, 0, s * 3.2), at(9 + L, 0, s * 2.8), upv, 2.0, 1.7, { tip: 9 }); const k = p.a; b.g().cap(M.cyan, at(9), at(9 + L * 0.94), 0.7 + k * 0.9, 0.5 + k * 0.9); for (let i = 0; i < 3; i++) b.g().ring(M.gold, at(15 + i * 11 * c), d, 4.2, 0.9);
    tip = at(12 + L); b.g().ball(M.cyan, tip, 1 + k * 4.2); if (k > 0.5) for (let i = 0; i < 3; i++) b.g().ring(M.cyan, at(12 + L - i * 3), V.norm(V.add(d, V.mul(side, sin(p.b + i * 2) * 0.5))), 5 + i * 2 + k * 2, 0.5); b.light(tip, '#40e0ff', 26 + k * 34, 0.5 + k * 0.6);
  }
  if (gear === 'pod' && c > 0.05) {          // Raketenkästen klappen über beide Schultern
    for (const s of [-1, 1]) { const a = lerp(-1.9, 0.42, c), f = v => rotX(-a)(v), o0 = sk.up([s * 15.5, 26, -4]), B = v => V.add(o0, sk.tilt(f(v))), ax = [sk.tilt([1, 0, 0]), sk.tilt(f([0, 1, 0])), sk.tilt(f([0, 0, 1]))]; b.g().cap(M.dark, sk.up([s * 9, 20, -9]), o0, 2.4); b.g().box(M.gun, B([0, 5, 4]), [6.6, 6.6, 11], { ax, rd: 1.4 }).box(M.gold, B([0, 5, 13.6]), [7, 7, 1.2], { ax }).box(M.wine, B([0, 11.8, 2]), [3, 0.7, 8], { ax });
      for (let i = 0; i < 4; i++) { const t0 = B([(i % 2 ? 3 : -3), 2 + (i > 1 ? 6 : 0), 14.8]); b.g().ball(M.hole ?? M.black, t0, 2.3).cap(M.ember, V.add(t0, V.mul(ax[2], 0.2)), V.add(t0, V.mul(ax[2], 1.8)), 1.3, 0.3); const n = Math.floor(p.a); if (n > 0 && (i + (s > 0 ? 4 : 0)) % 6 === (n - 1) % 6) { b.g().cap(M.flash, t0, V.add(t0, V.mul(ax[2], 16)), 4.6, 0.6); b.light(V.add(t0, V.mul(ax[2], 6)), '#ffb040', 44, 1); } }
      if (s > 0) tip = B([0, 5, 18]); }
  }
  if (gear === 'spear' && c > 0.05) {        // Naginata aus gebündeltem Licht
    const L = 50 * c; b.g().cap(M.arcane, at(-L * 0.9), at(L * 0.72), 1.3, 1.3); b.g().blade(M.arcane, at(L * 0.70), at(L * 1.12), upv, 4.6 * c, 1.6, { tip: 2.4, curve: 4 }); b.g().ring(M.gold, at(L * 0.70), d, 2.6, 0.9); for (let i = 0; i < 3; i++) b.g().ring(M.runeV, at(L * (0.2 - i * 0.35)), d, 3.4 + sin(p.t * TAU + i) * 0.8, 0.5); tip = at(L * 1.1); b.light(at(L * 0.6), '#a860ff', 40, 0.9 * c).light(at(0), '#a860ff', 22, 0.6 * c);
  }
  if (gear === 'call') { tip = V.add(h, [0, 9, 0]); b.g().cone(M.dark, h, V.add(h, [0, 6, 0]), 4.2, 5).ring(M.gold, V.add(h, [0, 6, 0]), [0, 1, 0], 4.6, 1); if (p.a > 0) { b.g().ball(M.cyan, tip, 2.4 + p.a * 1.8); for (let i = 0; i < 3; i++) b.g().ring(M.cyan, V.add(tip, [0, i * 4 - 2, 0]), [0.2 * sin(p.t * TAU + i), 1, 0.2], 6 + i * 2, 0.6); b.light(tip, '#40e0ff', 46, p.a * 0.8); } }
  if (gear === 'mend' && p.a > 0) { const m0 = V.mul(V.add(sk.haR, sk.haL), 0.5); tip = V.add(m0, [0, 0, 5]); b.g().ball(M.cyan, tip, 1.5 + p.a * 2.6); for (let i = 0; i < 2; i++) b.g().ring(M.cyan, tip, V.norm([sin(p.t * TAU + i * 2), 1, cos(p.t * TAU + i * 2)]), 7 + i * 3, 0.6); b.light(tip, '#40e0ff', 38, p.a * 0.7); }
  b.mark('tip', tip).mark('hilt', gear === 'gun' || gear === 'rifle' ? at(0) : h);
  // Sode: große Schulterplatten aus drei Lagen
  for (const s of [-1, 1]) { const S1 = V.add(s < 0 ? sk.shR : sk.shL, sk.tilt([s * 2.6, 2.4, 0])); b.g().ell(M.gun, S1, [7, 5.6, 7], { ax: sk.tx }); for (let i = 0; i < 3; i++) b.g().box(i === 1 ? M.wine : M.gun, V.add(S1, sk.tilt([s * (4.6 + i * 1.5), 0.4 - i * 4.2, 0])), [1.5, 2.5, 7.4 - i * 0.3], { ax: [sk.tilt(V.norm([1, s * 0.42, 0])), sk.tilt(V.norm([-s * 0.42, 1, 0])), sk.tx[2]], rd: 0.8 }); b.g().ball(M.cyan, V.add(S1, sk.tilt([s * 1.5, 2.2, 6])), 1.5); }
  // Kabuto: Helmglocke, Nackenschutz, goldene Hörner, Menpo mit Reißzähnen
  const R = FS.head, H = v => V.add(sk.head, sk.hf(v)); b.head = sk.head; const kopf = b.begin();
  b.g().ell(M.gun, H([0, 0.5, 0]), [R * 0.96, R * 1.02, R * 1.0], { ax: sk.ax }); b.g().cone(M.gun, H([0, 1, -1]), H([0, -8.5, -3.4]), R * 0.98, R * 1.42, { bands: [[0.30, 0.42, M.wine], [0.66, 0.78, M.wine], [0.92, 1.01, M.gold]] }).cap(M.black, H([0, -4, 9]), H([0, -4, 22]), 9.4, 11, { neg: 1 });
  b.g().ell(M.black, H([0, 0.2, 4.2]), [R * 0.80, 4.0, R * 0.70], { ax: sk.ax }); b.g(); for (const s of [-1, 1]) b.ell(M.cyan, H([s * 3.9, 0.6 , 10.7]), [2.5, 1.5 * Math.max(p.eye, 0.25), 1.4], { ax: [sk.hf(V.norm([1, s * 0.25, 0])), sk.hf(V.norm([-s * 0.25, 1, 0])), sk.ax[2]] }); b.light(H([0, 0, 17]), '#38d8e8', 13, 0.7);
  b.g().ell(M.wine, H([0, -6.2, 4.4]), [7, 4.6, 6.6], { ax: sk.ax }).cap(M.wine, H([0, -4.4, 10]), H([0, -5.4, 12.2]), 1.7, 1.2, { k: 1 }); b.g(); for (const s of [-1, 1]) b.cap(M.cream, H([s * 3, -8.6, 9.6]), H([s * 3.4, -5.4, 11.2]), 0.9, 0.3);
  b.g().ell(M.gun, H([0, 5.2, 7]), [8.6, 2, 5], { ax: sk.ax }).ball(M.gold, H([0, 7.6, 10.4]), 2.4); for (const s of [-1, 1]) b.g().chain(M.gold, [H([s * 1.4, 8, 10.4]), H([s * 7, 12, 9.6]), H([s * 11.4, 18.5, 7.4]), H([s * 12.4, 26, 4.6])], 2.0, 0.5, { k: 0.8 });
  b.resize(kopf, sk.neck, FS.k);
}

// ---------- Dorf ----------
/** Älteste Theobald: gebeugter Schreinhüter mit Laterne und langem Bart */
function elder(b, p) {
  p = { ...p, lean: p.lean + 0.24, headP: p.headP - 0.12, hR: [-15, 44, 12], wep: [0, 1, 0] }; const sk = skeleton(p, { leg: 32, torso: 26, ref: 24, sh: 9.6, head: 11.5, arm: 14, k: 0.80 }), H = v => V.add(sk.head, sk.hf(v));
  boot(b.g(), M.leather, sk.anR, p.toeR); boot(b, M.leather, sk.anL, p.toeL);
  b.g().cone(M.cream, sk.up([0, 10, 0]), [sk.hip[0], 2.6, sk.hip[2]], 7, 11.5, { n: 7, amp: 0.10 }); b.g().cone(M.moss, sk.up([0, 11, 0.6]), [sk.hip[0], 9, sk.hip[2] + 0.6], 7.4, 11.8, { n: 5, amp: 0.10, bands: [[0.86, 0.93, M.gold]] }).ell(M.moss, sk.up([0, 15, 0]), [9, 10, 7], { ax: sk.tx, k: 3 });
  b.g().ring(M.rope, sk.up([0, 7, 0]), sk.tx[1], 7.4, 1.7); for (const x of [-4, 3]) ofuda(b, sk.up([x, 1, 8.6]), [0.05, 1, 0.1], [0, 0, 1], 0.8);
  arm(b, sk, 'L', M.moss, M.moss, M.pale, { r1: 4, r2: 4.6, hand: 2.6 }); arm(b, sk, 'R', M.moss, M.moss, M.pale, { r1: 4, r2: 4.6, hand: 2.6 });
  const kopf = b.begin();
  head(b, M.pale, sk, { wide: 0.96, jaw: 0.92, chinW: 0.9, cheek: 1.25, gaunt: 1.0, ridge: 1.3, noseL: 1.5, noseW: 1.15, noseO: 1.35, hook: 0.8, eye: 0.62, eh: 0.074, tilt: -0.14, bags: 1, lash: 0.6, age: 1, iris: ['#2c2014', '#5a4028', '#947450'], brow: '#e4e2ea', browW: 0.060, browT: -0.12, browY: -0.02, full: 0.4, smile: -0.5, lip: '#8a5a5a', lipL: '#b08888' });
  b.g().ell(M.moss, H([0, 1.8, -2.8]), [12, 12, 10.4], { ax: sk.ax }).cap(M.moss, H([0, 8, -7]), H([0, 4, -15]), 5, 2, { k: 3 }).ring(M.moss, sk.up([0, 21, 0]), sk.tx[1], 7, 3.4, { k: 3 });
  b.g().chain(M.white, [H([0, -7, 7.6]), H([0, -13, 9.4]), H([0, -20, 8.6]), H([0, -28, 6])], 4.4, 1.0).cap(M.white, H([-3.4, -5.6, 9.4]), H([-7.6, -9.6, 7]), 1.6, 0.6, { k: 1 }).cap(M.white, H([3.4, -5.6, 9.4]), H([7.6, -9.6, 7]), 1.6, 0.6, { k: 1 });
  b.resize(kopf, sk.neck, 0.80);
  // Stab mit Papierlaterne
  const h = sk.haR, at = f => V.add(h, [0, f, 0]); b.g().cap(M.wood, [h[0], 1, h[2]], at(24), 1.5, 1.6).chain(M.wood, [at(24), V.add(h, [0, 30, 2]), V.add(h, [0, 31, 7]), V.add(h, [0, 28, 10])], 1.6, 1.2);
  const l = V.add(h, [sin(p.t * TAU) * 0.8, 17.5, 10]); b.g().ell(M.ember, l, [4.6, 5.8, 4.6]).cap(M.black, V.add(l, [0, 5.6, 0]), V.add(l, [0, 6.8, 0]), 2.4).cap(M.black, V.add(l, [0, -5.6, 0]), V.add(l, [0, -6.8, 0]), 2.4); for (const y of [-2.4, 0, 2.4]) b.g().ring(M.leather, V.add(l, [0, y, 0]), [0, 1, 0], 4.7 - Math.abs(y) * 0.12, 0.35); b.light(l, '#ff9838', 38, 0.9);
}
/** Pia: Kind im roten Kapuzenmantel, Katzenmaske auf dem Hinterkopf */
function kid(b, p) {
  const sk = skeleton(p, { leg: 22, torso: 18.5, ref: 17, sh: 7.2, head: 12.4, arm: 10.4, hipw: 4, neck: 2, k: 0.86 }), lo = { r0: 3.6, r1: 3, r2: 2.6, size: 0.85 }, H = v => V.add(sk.head, sk.hf(v)), R = 12.4;
  leg(b, sk, 'R', M.black, M.cream, M.leather, lo); leg(b, sk, 'L', M.black, M.cream, M.leather, lo);
  b.g().cone(M.wine, sk.up([0, 13, 0]), sk.up([0, -6.5, -p.wind * 0.3]), 5.2, 10, { n: 6, amp: 0.10, bands: [[0.84, 0.92, M.cream]] }); for (const q of [[[-2.0, 18.0, -2.4], [-3.9, 16.2, 1.8], [-1.6, 12, 4.8], [1.4, 8, 5.6]], [[2.0, 18.0, -2.4], [3.9, 16.2, 1.8], [1.8, 12.4, 5.2], [-1, 9, 5.8]]]) b.g().chain(M.cream, q.map(sk.up), 1.4, 1.2, { k: 0.8 }); b.g().ring(M.gold, sk.up([0, 6.4, 0]), sk.tx[1], 6.2, 1.5);
  const ao = { r0: 3.2, r1: 3.2, r2: 4.2, hand: 2.3 }; arm(b, sk, 'L', M.wine, M.wine, M.skin, ao); arm(b, sk, 'R', M.wine, M.wine, M.skin, ao);
  const kopf = b.begin();
  head(b, M.skin, sk, { wide: 1.06, jaw: 1.04, chin: 0.78, chinW: 0.95, cheek: 0.85, ridge: 0.3, noseL: 0.5, noseW: 0.80, noseO: 0.55, ex: 0.35, ey: -0.08, ew: 0.205, eh: 0.150, tilt: 0.04, iris: ['#4a2412', '#8a5230', '#d0a070'], brow: '#28264a', browW: 0.030, browT: -0.06, browY: 0.03, my: -0.545, mw: 0.12, full: 0.6, smile: 0.7, blush: '#e07060', freckles: 1 }); b.g().ell(M.raven, H([0, 1.8, -2.0]), [R * 0.98, R * 0.94, R * 0.92], { ax: sk.ax });
  spikes(b, M.raven, sk, [[[-0.35, 0.72, 0.5], [-0.42, 0.16, 0.96], 0.26], [[0, 0.76, 0.52], [0, 0.20, 1.02], 0.27], [[0.35, 0.72, 0.5], [0.42, 0.16, 0.96], 0.26], [[-0.80, 0.3, 0.25], [-0.84, -0.62, 0.42], 0.26], [[0.80, 0.3, 0.25], [0.84, -0.62, 0.42], 0.26]], { t: p.t, sway: 1 }); for (const s of [-1, 1]) { b.g().ball(M.wine, H([s * R * 0.86, 5.4, -4]), 2.3).ball(M.raven, H([s * R * 1.12, 3.4, -5]), 4.4, { k: 1 }); }
  b.resize(kopf, sk.neck, 0.86);
}
/** Greta: Händlerin im Kimono mit Haarnadeln und Talismanen */
function greta(b, p) {
  const sk = skeleton(p, { leg: 39, torso: 26, ref: 23, sh: 9, head: 12, arm: 14.8, k: 0.76 }), H = v => V.add(sk.head, sk.hf(v)), R = 12; boot(b.g(), M.leather, sk.anR, p.toeR); boot(b, M.leather, sk.anL, p.toeL);
  b.g().cone(M.wine, sk.up([0, 6, 0]), [sk.hip[0], 3.4, sk.hip[2]], 6.2, 9.4, { n: 5, amp: 0.07, pow: 0.7, bands: [[0.70, 0.75, M.gold], [0.90, 1.01, M.cream]] }).ell(M.wine, sk.up([0, 14, 0]), [7.4, 9.5, 5.8], { ax: sk.tx, k: 3 }); b.g().cone(M.gold, sk.up([0, 11, 0]), sk.up([0, 3, 0]), 7.0, 7.4, { bands: [[0.42, 0.58, M.wine]] }).box(M.gold, sk.up([0, 8, -7.6]), [5.4, 5.4, 2], { ax: sk.tx, rd: 1.4 });
  for (const q of [[[-2.6, 24.8, -3], [-5.0, 22.2, 2.2], [-2.0, 16.4, 5.6], [1.8, 11.6, 6.0]], [[2.6, 24.8, -3], [5.0, 22.2, 2.2], [2.2, 17.0, 6.0], [-0.9, 13.4, 6.4]]]) b.g().chain(M.cream, q.map(sk.up), 1.6, 1.4, { k: 0.8 });
  for (const s of ['L', 'R']) { const e = s === 'R' ? sk.elR : sk.elL, h = arm(b, sk, s, M.wine, M.wine, M.skin, { r1: 3.4, hand: 2.4 }); b.g().cap(M.wine, V.mix(e, h, 0.3), V.add(V.mix(e, h, 0.75), [0, -7, 0]), 3.6, 4.6, { k: 2 }).cap(M.cream, V.add(V.mix(e, h, 0.75), [0, -9, 0.6]), V.add(V.mix(e, h, 0.75), [0, -10.6, 0.6]), 3.6, 3.2); }
  const kopf = b.begin();
  head(b, M.skin, sk, { wide: 1.03, jaw: 1.06, chinW: 1.08, cheek: 1.15, noseL: 0.9, noseW: 1.15, noseO: 0.95, ew: 0.172, eh: 0.082, tilt: 0.05, bags: 0.35, age: 0.35, iris: ['#1c3c2c', '#3c7c54', '#90c8a0'], brow: '#5a221e', browW: 0.036, browT: 0.02, mw: 0.175, full: 1.35, smile: 0.9, lip: '#a02c34', lipL: '#c4545a', blush: '#d87868' }); b.g().ell(M.auburn, H([0, 1.8, -2.4]), [R * 0.99, R * 0.96, R * 0.92], { ax: sk.ax }).ball(M.auburn, H([0, 11, -7]), 5.8, { k: 2 }).ball(M.auburn, H([-5.4, 9, -8]), 3.6, { k: 1 }).ball(M.auburn, H([5.4, 9, -8]), 3.6, { k: 1 });
  spikes(b, M.auburn, sk, [[[-0.32, 0.72, 0.5], [-0.62, 0.10, 0.92], 0.27, [-0.55, 0.45, 0.84]], [[0.22, 0.76, 0.5], [0.60, 0.10, 0.92], 0.29, [0.48, 0.48, 0.86]], [[-0.8, 0.2, 0.25], [-0.84, -0.80, 0.42], 0.20], [[0.8, 0.2, 0.25], [0.84, -0.80, 0.42], 0.20]], { t: p.t, sway: 1 });
  for (const s of [-1, 1]) b.g().cap(M.gold, H([s * 3, 9, -5]), H([s * 12, 15.6, -9]), 0.8).ball(s < 0 ? M.seal : M.gold, H([s * 12, 15.6, -9]), 1.8); b.g().ball(M.cream, H([8.6, 7.6, 3]), 2.4).ball(M.gold, H([9.6, 7.8, 4.6]), 1.1); b.resize(kopf, sk.neck, 0.76); ofuda(b, sk.up([7.2, -3, 4]), [0, 1, 0.1], [0.4, 0, 1], 0.8);
}

// ---------- Die Vier aus dem Langen Winter ----------
/** Papierlaterne am Henkel, brennt mit p.lamp (0 = erloschen) */
function handLamp(b, h, p, r = 3.6) {
  const l = V.add(h, [sin(p.t * TAU) * 0.7, -8.4, 2.4]); b.g().cap(M.wood, V.add(h, [0, 1, 0]), V.add(l, [0, r + 1.6, 0]), 0.7, 0.6);
  b.g().ell(M.ember, l, [r, r * 1.25, r]); for (const s of [-1, 1]) b.g().cap(M.black, V.add(l, [0, s * r * 1.2, 0]), V.add(l, [0, s * (r * 1.2 + 1), 0]), r * 0.5); for (const y of [-1.6, 0, 1.6]) b.g().ring(M.leather, V.add(l, [0, y, 0]), [0, 1, 0], r * 1.02, 0.3); b.light(l, '#ff9838', 34, 0.9);
}
/** Mira: das Mädchen, das in den Schnee ging. Heller Wintermantel, roter Schal, Laterne */
function mira(b, p) {
  p = { ...p, hR: V.add(p.hR ?? REST.hR, [-1, 3, 5]) };
  const sk = skeleton(p, { leg: 21, torso: 18, ref: 17, sh: 7, head: 12.2, arm: 10.2, hipw: 4, neck: 2, k: 0.86 }), lo = { r0: 3.6, r1: 3, r2: 2.8, size: 0.85 }, H = v => V.add(sk.head, sk.hf(v)), R = 12.2;
  leg(b, sk, 'R', M.night, M.cream, M.leather, lo); leg(b, sk, 'L', M.night, M.cream, M.leather, lo);
  b.g().cone(M.cream, sk.up([0, 13, 0]), sk.up([0, -8.5, -p.wind * 0.4]), 5.4, 10.6, { n: 6, amp: 0.09, bands: [[0.84, 0.92, M.night]] }); b.g().ring(M.night, sk.up([0, 6, 0]), sk.tx[1], 6.4, 1.6);
  const ao = { r0: 3.3, r1: 3.4, r2: 4.4, hand: 2.3 }; arm(b, sk, 'L', M.cream, M.cream, M.skin, ao); arm(b, sk, 'R', M.cream, M.cream, M.skin, ao);
  // Schal: zweimal um den Hals, ein Ende weht
  b.g().ring(M.wine, sk.up([0, 17.4, 0.6]), sk.tx[1], 5.6, 2.6, { k: 1 }).chain(M.wine, [sk.up([3, 17, -4]), sk.up([5, 13, -9 - p.wind * 0.5]), sk.up([4 + sin(p.t * TAU) * 1.4, 7, -13 - p.wind])], 2.6, 1.5, { k: 1 });
  const kopf = b.begin();
  head(b, M.pale, sk, { wide: 1.04, jaw: 1.0, chin: 0.76, chinW: 0.88, cheek: 0.8, ridge: 0.2, noseL: 0.45, noseW: 0.74, noseO: 0.5, ex: 0.345, ey: -0.09, ew: 0.205, eh: 0.158, tilt: 0.05, iris: ['#123a66', '#2c74b0', '#90d0f0'], brow: '#a47838', browW: 0.026, browT: -0.16, browY: 0.04, my: -0.545, mw: 0.11, full: 0.6, smile: 0.5, blush: '#e88878' }); b.g().ell(M.blond, H([0, 1.8, -2.0]), [R * 0.98, R * 0.94, R * 0.92], { ax: sk.ax });
  spikes(b, M.blond, sk, [[[-0.35, 0.72, 0.5], [-0.40, 0.16, 0.96], 0.27], [[0, 0.76, 0.52], [0.04, 0.20, 1.02], 0.27], [[0.35, 0.72, 0.5], [0.44, 0.16, 0.96], 0.26], [[-0.80, 0.3, 0.25], [-0.86, -0.95, 0.36], 0.27], [[0.80, 0.3, 0.25], [0.86, -0.95, 0.36], 0.27], [[-0.5, 0.2, -0.7], [-0.6, -1.3, -0.8], 0.36], [[0.5, 0.2, -0.7], [0.6, -1.3, -0.8], 0.36], [[0, 0.2, -0.8], [0, -1.4, -0.95], 0.38]], { t: p.t, sway: 1.2 }); b.g().ball(M.wine, H([R * 0.72, 7.4, -3]), 2.6).ball(M.wine, H([R * 0.94, 8.8, -3.4]), 1.7);
  b.resize(kopf, sk.neck, 0.86); handLamp(b, sk.haR, p, 3.3);
}
/** Konrad: der Schmied. Breit, Lederschürze, Stirntuch, Hammer am Gürtel */
function smith(b, p) {
  const sk = skeleton(p, { leg: 37, torso: 29, ref: 24, sh: 13, head: 11.8, arm: 16, hipw: 5.4, k: 0.76 }), H = v => V.add(sk.head, sk.hf(v)), R = 11.8, lo = { r0: 5.4, r1: 4.8, r2: 4.6, size: 1.2 };
  leg(b, sk, 'R', M.dark, M.dark, M.leather, lo); leg(b, sk, 'L', M.dark, M.dark, M.leather, lo);
  b.g().ell(M.cream, sk.up([0, 14.5, 0]), [11.6, 11.4, 8.4], { ax: sk.tx }).ell(M.cream, sk.up([0, 5, 0]), [9, 6, 7.2], { ax: sk.tx, k: 3 }); b.g().cone(M.leather, sk.up([0, 17, 3.4]), [sk.hip[0], sk.hip[1] - 17, sk.hip[2] + 3.6], 6.4, 8.6, { n: 4, amp: 0.06 }); b.g().ring(M.rope, sk.up([0, 4.4, 0]), sk.tx[1], 8.8, 1.5).cap(M.leather, sk.up([-6, 23, 3]), sk.up([-5, 16, 7.4]), 1.3).cap(M.leather, sk.up([6, 23, 3]), sk.up([5, 16, 7.4]), 1.3);
  const ao = { r0: 5.0, r1: 4.8, r2: 4.8, hand: 3.5 }; arm(b, sk, 'L', M.cream, M.skin, M.skin, ao); arm(b, sk, 'R', M.cream, M.skin, M.skin, ao); for (const s of ['R', 'L']) { const e = s === 'R' ? sk.elR : sk.elL, h = s === 'R' ? sk.haR : sk.haL; b.g().cap(M.leather, V.mix(e, h, 0.55), V.mix(e, h, 0.85), 4.6, 4.4); }
  const kopf = b.begin();
  head(b, M.skin, sk, { wide: 1.08, jaw: 1.22, chin: 1.05, chinW: 1.35, cheek: 1.2, ridge: 1.7, noseL: 1.05, noseW: 1.55, noseO: 1.2, hook: 0.3, ew: 0.160, eh: 0.066, tilt: -0.02, bags: 0.8, lash: 0.7, age: 0.6, iris: ['#2c1810', '#6a3c20', '#b07848'], brow: '#5a221e', browW: 0.066, browT: 0.14, browY: -0.03, scar: [-0.46, 0.34, -0.20, 0.12, 0.010], full: 0.8, smile: -0.2, neckR: 5.2 }); b.g().ell(M.auburn, H([0, 1.6, -2.4]), [R * 0.98, R * 0.94, R * 0.90], { ax: sk.ax }).ell(M.auburn, H([0, 8.4, 2.6]), [R * 0.74, R * 0.40, R * 0.66], { ax: sk.ax, k: 1 });
  b.g().ring(M.wine, H([0, 4.6, 0]), sk.ax[1], R * 0.93, 1.9).chain(M.wine, [H([0, 4.4, -R]), H([2.5, 0, -R - 3]), H([3.4 + sin(p.t * TAU), -5, -R - 4 - p.wind * 0.3])], 1.6, 0.8); spikes(b, M.auburn, sk, [[[-0.3, 0.9, 0.2], [-0.35, 1.18, -0.3], 0.30], [[0.3, 0.9, 0.2], [0.35, 1.18, -0.3], 0.30], [[0, 0.95, -0.2], [0, 1.16, -0.7], 0.32]], { t: p.t, sway: 0.4 });
  b.g().ell(M.auburn, H([0, -7.6, 5.2]), [6.4, 5.0, 5.0], { ax: sk.ax, k: 2 }).ell(M.auburn, H([-7, -4.4, 3]), [2.6, 4.6, 3.4], { ax: sk.ax, k: 2 }).ell(M.auburn, H([7, -4.4, 3]), [2.6, 4.6, 3.4], { ax: sk.ax, k: 2 });
  b.resize(kopf, sk.neck, 0.76);
  const g = sk.up([9.6, 2, -1]); b.g().cap(M.wood, V.add(g, [0, 5, 0]), V.add(g, [1, -12, 1]), 1.2).box(M.steel, V.add(g, [0, 6, 0]), [3.2, 2.7, 5.2], { rd: 0.8 });
}
/** Aldric: der Kornhändler. Langer Mantel, Kappe, Rechnungsbuch unter dem Arm */
function trader(b, p) {
  p = { ...p, hL: [9, 44, 9] };
  const sk = skeleton(p, { leg: 40, torso: 26, ref: 23, sh: 9, head: 11.6, arm: 15, k: 0.76 }), H = v => V.add(sk.head, sk.hf(v)), R = 11.6; boot(b.g(), M.leather, sk.anR, p.toeR); boot(b, M.leather, sk.anL, p.toeL);
  b.g().cone(M.black, sk.up([0, 8, 0]), [sk.hip[0], 3.4, sk.hip[2]], 6.0, 8.6, { n: 6, amp: 0.08 }); b.g().cone(M.violet, sk.up([0, 13, -0.6]), [sk.hip[0], 10, sk.hip[2] - 1.4], 7.0, 10.8, { n: 5, amp: 0.10, bands: [[0.88, 0.95, M.gold]] }).ell(M.violet, sk.up([0, 15, 0]), [8.4, 9.6, 6.4], { ax: sk.tx, k: 3 }); b.g().cap(M.gold, sk.up([-3.8, 22, 3.6]), sk.up([-1.6, 2, 7.4]), 1.2).cap(M.gold, sk.up([3.8, 22, 3.6]), sk.up([1.6, 2, 7.4]), 1.2); b.g().ring(M.cream, sk.up([0, 22, 0]), sk.tx[1], 6, 2.2);
  for (const s of ['L', 'R']) { const e = s === 'R' ? sk.elR : sk.elL, h = arm(b, sk, s, M.violet, M.violet, M.pale, { r1: 3.6, hand: 2.4 }); b.g().cap(M.violet, V.mix(e, h, 0.3), V.add(V.mix(e, h, 0.75), [0, -5, 0]), 3.6, 4.4, { k: 2 }); }
  b.g().box(M.wine, V.add(sk.haL, [-1.5, 2, 2.4]), [5.2, 6.8, 1.8], { ax: sk.tx, rd: 0.6 }).box(M.paper, V.add(sk.haL, [-1.2, 2, 2.4]), [5.0, 6.3, 1.3], { ax: sk.tx });
  const kopf = b.begin();
  head(b, M.pale, sk, { wide: 0.90, jaw: 0.84, chin: 1.25, chinW: 0.74, cheek: 1.30, gaunt: 1.0, ridge: 1.1, noseL: 1.7, noseW: 0.84, noseO: 1.4, hook: 0.9, ew: 0.168, eh: 0.060, tilt: 0.16, bags: 0.9, age: 0.45, iris: ['#3c3010', '#9a7820', '#e8cc60'], brow: '#28264a', browW: 0.030, browT: 0.18, browL: 0.95, full: 0.5, mw: 0.165, smile: -0.35 }); b.g().ell(M.raven, H([0, 1.6, -2.4]), [R * 0.97, R * 0.94, R * 0.90], { ax: sk.ax }).chain(M.raven, [H([0, -2, -R * 0.9]), H([0, -9, -R]), H([sin(p.t * TAU), -17, -R - 1])], 2.8, 1.2);
  b.g().cone(M.violet, H([0, 13.6, -1.4]), H([0, 5.6, -1.2]), R * 0.64, R * 0.96, { bands: [[0.72, 0.94, M.gold]] }); spikes(b, M.raven, sk, [[[-0.4, 0.5, 0.7], [-0.62, 0.0, 0.88], 0.20], [[0.4, 0.5, 0.7], [0.62, 0.0, 0.88], 0.20]], { t: p.t, sway: 0.5 }); b.g().cap(M.raven, H([-1.8, -4.4, 10.6]), H([-5.4, -6, 8.8]), 0.8, 0.3).cap(M.raven, H([1.8, -4.4, 10.6]), H([5.4, -6, 8.8]), 0.8, 0.3);
  b.resize(kopf, sk.neck, 0.76);
}
/** Wendel: der Torwächter. Strohhut, Wachmantel, Spieß */
function warden(b, p) {
  p = { ...p, hR: [-15, 42, 10], wep: [0, 1, 0] };
  const sk = skeleton(p, { leg: 41, torso: 27, ref: 23, sh: 10.6, head: 11.4, arm: 15.4, k: 0.76 }), H = v => V.add(sk.head, sk.hf(v)), R = 11.4, lo = { r0: 4.4, r1: 4.2, r2: 4.2, size: 1.05 };
  leg(b, sk, 'R', M.black, M.night, M.leather, lo); leg(b, sk, 'L', M.black, M.night, M.leather, lo);
  b.g().cone(M.night, sk.up([0, 12, 0]), [sk.hip[0], sk.hip[1] - 16, sk.hip[2] - 0.6 - p.wind * 0.2], 7, 10.4, { n: 5, amp: 0.10, bands: [[0.86, 0.94, M.wine]] }).ell(M.night, sk.up([0, 15, 0]), [9.6, 10, 7], { ax: sk.tx, k: 3 }); b.g().ell(M.dark, sk.up([0, 14, 2.2]), [7.4, 8, 5.8], { ax: sk.tx }).ring(M.rope, sk.up([0, 5.4, 0]), sk.tx[1], 7.8, 1.6);
  const ao = { r0: 4.4, r1: 4.2, r2: 4.6, hand: 2.9 }; arm(b, sk, 'L', M.night, M.night, M.skin, ao); arm(b, sk, 'R', M.night, M.night, M.skin, ao);
  const kopf = b.begin();
  head(b, M.skin, sk, { wide: 0.98, jaw: 1.12, chinW: 1.12, cheek: 1.2, gaunt: 0.6, ridge: 1.5, noseL: 1.2, noseW: 1.2, noseO: 1.15, hook: 0.6, ew: 0.162, eh: 0.062, tilt: -0.08, bags: 0.8, lash: 0.6, age: 1, iris: ['#1c2c3c', '#4c7490', '#a0c4dc'], brow: '#8088b0', browW: 0.058, browT: 0.04, browY: -0.02, scar: [-0.10, 0.30, -0.52, -0.36, 0.012], stubble: '#8088b0', full: 0.6, smile: -0.4 }); b.g().ell(M.white, H([0, 1.4, -2.4]), [R * 0.96, R * 0.92, R * 0.90], { ax: sk.ax }).ell(M.white, H([0, -8.4, 4.6]), [5, 3.4, 4.2], { ax: sk.ax, k: 2 });
  b.g().cone(M.rope, H([0, 14.6, -0.6]), H([0, 4.6, -0.2]), 1.4, R * 1.62, { n: 14, amp: 0.02, bands: [[0.93, 1.01, M.leather]] }); for (const s of [-1, 1]) b.g().cap(M.wine, H([s * 8.6, 4, 4]), H([s * 2.4, -10, 7]), 0.6);
  b.resize(kopf, sk.neck, 0.76);
  const h = sk.haR; b.g().cap(M.wood, [h[0], 1, h[2]], V.add(h, [0, 48, 0]), 1.3, 1.2).blade(M.steel, V.add(h, [0, 48, 0]), V.add(h, [0, 62, 0]), [0, 0, 1], 2.6, 1.1, { tip: 6 }); b.g().ring(M.wine, V.add(h, [0, 47, 0]), [0, 1, 0], 2.0, 1.2);
}

const YAW = { side: 0.86, down: 0.16, up: Math.PI + 0.10 }, DIRS = ['side', 'down', 'up'];
const CAST = { serena: [helen, swordSheets, '#8cc8ff'], milo: [janosch, mageSheets, '#ffe0a8'], rax: [finni, botSheets, '#88f0ff'],
  npc_elder: [elder, npcSheets(mageSheets), '#8cc0d8'], npc_kid: [kid, npcSheets(botSheets), '#8cb0ff'], npc_shop: [greta, npcSheets(mageSheets), '#a0a8ff'],
  npc_mira: [mira, npcSheets(botSheets), '#ffd0a0'], npc_smith: [smith, npcSheets(mageSheets), '#ffb080'], npc_trader: [trader, npcSheets(mageSheets), '#ffe0a0'], npc_warden: [warden, npcSheets(mageSheets), '#a0b8ff'] };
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
