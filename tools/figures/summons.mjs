// Beschwörungen: Ifrit, Bahamut und Leviathan (Kopf, Glied und Schwanz einzeln,
// das Spiel reiht sie entlang einer Kurve auf).
import { Body, V, mat, rotX, clamp } from './engine.mjs';
import { M as H, horn, claw } from './monsters.mjs';
const TAU = Math.PI * 2, sin = Math.sin, cos = Math.cos;
const glow = r => mat(r, { glow: 1 });
const M = { ...H,
  ash: mat('#0a0406 #1c0a0c #38120e #5e1e12 #8e341a #c25a2a', { bump: 0.25, freq: 0.6 }), obs: mat('#050308 #120c14 #241a22 #40303a #6a5258', { metal: 0.4 }),
  lava: glow('#ff5a18 #ffae38 #fff2b0'), lavaD: glow('#c82a10 #ff6a20'),
  scale: mat('#04040c #0a0c1c #131832 #20284e #384674 #707fb0', { bump: 0.3, freq: 0.55, metal: 0.35 }), wing: mat('#08060e #16102a #281c48 #40306c #5f4a92', { bump: 0.1, freq: 0.3 }), belly: mat('#2a1c14 #5c4026 #94703c #ccaa60 #f4dc9c', { metal: 0.35 }),
  sea: mat('#020a14 #06182c #0c2e4a #165070 #2c809c #74c4d0', { bump: 0.3, freq: 0.6, metal: 0.45 }), foam: mat('#1c4458 #3c7c90 #7cbcc8 #c0ecec #f4ffff'), fin: mat('#0a1a3c #143a68 #2068a0 #40a4d0 #98e8f4', { lift: 0.12 }),
  abyss: glow('#28b8e8 #80f0ff #f0ffff'),
};

function ifrit(b, d) {
  const y = 92 + d.br * 3, T = v => V.add([0, y, d.act * 12], rotX(d.act * 0.35 - 0.05)(v)), up = d.act;
  // Leib läuft in einen Feuerwirbel aus
  b.g(); for (let i = 0; i < 16; i++) { const f = i / 15, a = f * 9 + d.t * TAU, r = 28 * (1 - f) + 6 + sin(f * Math.PI) * 13; b.ball(f < 0.35 ? M.ash : f < 0.6 ? M.lavaD : M.lava, [sin(a) * r * 0.5, (y - 4) * (1 - f) + 4, cos(a) * r * 0.4], 18 * (1 - f * 0.72), { k: 8 }); }
  for (let i = 0; i < 9; i++) { const a = i / 9 * TAU, p = (d.t + i * 0.37) % 1, r = 19 + 6 * sin(i * 2); b.g().chain(i % 2 ? M.lava : M.lavaD, [[sin(a) * r, y - 22 - (i % 3) * 14, cos(a) * r], [sin(a + 0.5) * (r + 8), y - 6 + p * 18, cos(a + 0.5) * r], [sin(a + 0.9) * (r + 3), y + 16 + p * 26, cos(a + 0.9) * r]], 5 * (1 - p * 0.5), 0.6, { k: 3 }); }
  b.g().ell(M.ash, T([0, 14, 0]), [23, 24, 17]).ell(M.ash, T([0, 52, 0]), [39, 27, 25], { k: 10 }).ell(M.ash, T([-17, 58, 17]), [18, 13, 12], { k: 5 }).ell(M.ash, T([17, 58, 17]), [18, 13, 12], { k: 5 });
  // glühende Risse und Herz
  b.g(); for (const p of [[[0, 74, 23], [-3, 60, 29], [3, 46, 27], [-2, 30, 21], [2, 12, 18]], [[-3, 58, 29], [-16, 50, 29], [-26, 54, 24]], [[3, 46, 27], [15, 42, 26], [24, 34, 18]], [[-2, 30, 21], [-13, 24, 17]]]) b.chain(M.lava, p.map(T), 2.8, 1.1, { k: 1 });
  b.g().ball(M.lava, T([0, 56, 27]), 6.5); b.light(T([0, 54, 46]), '#ff8020', 70, 1.2 + up * 0.6).light([0, 26, 30], '#ff6010', 74, 1.1);
  for (const s of [-1, 1]) {
    const sh = T([s * 37, 64, 0]), h = V.mix(T([s * 60, 14 + d.br * 3, 30]), T([s * 52, 112, 26]), up), e = V.add(V.mix(sh, h, 0.5), [s * 17, -4, -10]);
    b.g().cap(M.ash, sh, e, 17, 13).cap(M.obs, e, h, 14, 15, { k: 4 }); b.g().ring(M.gilt, V.mix(e, h, 0.35), V.sub(h, e), 15, 3).ring(M.gilt, V.mix(e, h, 0.8), V.sub(h, e), 15.5, 3); b.g().chain(M.lava, [V.add(sh, [s * 4, 8, 14]), V.add(V.mix(sh, e, 0.6), [0, 2, 14])], 2.2, 1);
    claw(b.g(), M.obs, V.add(h, [s * 2, up * 12 - 8 * (1 - up), 4]), [s * 0.15, up * 1.6 - 0.8, 0.8], 11, 0.8);
    b.g().ell(M.obs, V.add(sh, [s * 4, 9, 0]), [19, 13, 19]); for (let i = -1; i <= 1; i++) horn(b.g(), M.obs, [V.add(sh, [s * 9, 16, i * 10]), V.add(sh, [s * 19, 30, i * 13 - 3]), V.add(sh, [s * 20, 44 - Math.abs(i) * 7, i * 14 - 8])], 6);
  }
  // Schädelhelm mit Widderhörnern und Feuermähne
  const f = rotX(0.2 - up * 0.75), c = T([0, 88, 14]), F = v => V.add(c, f(v)), ax = [f([1, 0, 0]), f([0, 1, 0]), f([0, 0, 1])];
  for (let i = 0; i < 13; i++) { const a = -1.9 + i / 12 * 3.8, w = sin(d.t * TAU + i * 1.4) * 5, L = 38 + (i % 3) * 9 + up * 14; b.g().chain(i % 2 ? M.lava : M.lavaD, [F([sin(a) * 13, cos(a) * 12, -8]), F([sin(a) * 24 + w * 0.4, 8 + cos(a) * L * 0.55, -16]), F([sin(a) * 26 + w, 14 + cos(a) * L, -22 - i % 2 * 5])], 8, 0.9, { k: 3 }); }
  b.g().ell(M.obs, F([0, 2, 0]), [18, 17, 19], { ax }).ell(M.obs, F([0, -5, 16]), [12, 9, 14], { ax, k: 5 }); b.g().ell(M.obs, F([0, -14 - up * 8, 10]), [11.5, 5, 14], { ax }); b.g().ell(M.lava, F([0, -10 - up * 3, 12]), [9, 2 + up * 5, 12], { ax });
  b.g(); for (let i = -3; i <= 3; i++) b.cap(M.bone, F([i * 3, -9, 27 - Math.abs(i) * 2]), F([i * 3, -14, 27 - Math.abs(i) * 2]), 1.6, 0.4).cap(M.bone, F([i * 3, -13 - up * 8, 23 - Math.abs(i) * 2]), F([i * 3, -8 - up * 8, 24 - Math.abs(i) * 2]), 1.5, 0.4);
  for (const s of [-1, 1]) { b.g().ell(M.lava, F([s * 7.5, 4, 17]), [4.4, 2.4, 3], { ax: [f(V.norm([1, s * 0.5, 0])), f(V.norm([-s * 0.5, 1, 0])), ax[2]] }).cap(M.obs, F([s * 2, 4.5, 21]), F([s * 15, 12.5, 14]), 3, 2.2); horn(b.g(), M.bone, [F([s * 14, 11, 0]), F([s * 32, 24, -8]), F([s * 45, 15, -4]), F([s * 45, -4, 8]), F([s * 34, -11, 18]), F([s * 27, -3, 25])], 9.5, { bands: [[0.15, 0.2, M.obs], [0.32, 0.37, M.obs], [0.5, 0.55, M.obs]] }); }
  b.light(F([0, -8, 34]), '#ff9030', 34, 0.5 + up);
}

function bahamut(b, d) {
  const fl = sin(d.t * TAU), y = 150 - fl * 4, jaw = d.act;
  for (const s of [-1, 1]) {
    const sh = [s * 24, y + 26, -14], el = [s * 74, y + 62 + fl * 20, -26], wr = [s * 122, y + 88 + fl * 40, -20];
    const tips = [[214, 58 + fl * 62, -30], [206, 2 + fl * 48, -28], [170, -40 + fl * 32, -26], [122, -58 + fl * 20, -24], [74, -48 + fl * 10, -22]].map(p => [s * p[0], y + p[1], p[2]]);
    b.g().cap(M.scale, sh, el, 12, 8).cap(M.scale, el, wr, 8, 6, { k: 3 }); horn(b.g(), M.belly, [wr, V.add(wr, [s * 5, 17, 6]), V.add(wr, [s * 13, 27, 12])], 5);
    b.g(); for (let i = 0; i < 4; i++) for (let j = 0; j < 4; j++) { const q = (j + 0.5) / 4, base = i > 2 ? V.mix(wr, el, (i - 2) * 0.4) : wr, tp = V.mix(tips[i], tips[i + 1], q), end = V.mix(base, tp, 0.98 - 0.42 * q * (1 - q)); b.blade(M.wing, end, base, V.sub(tips[i], tips[i + 1]), V.len(V.sub(tips[i], tips[i + 1])) * 0.17, 1.6, { tip: 1, k: 1.5 }); }
    b.blade(M.wing, [s * 34, y - 22, -20], el, [1, 0, 0], 17, 1.6, { tip: 1, k: 1.5 }).blade(M.wing, [s * 58, y - 34 + fl * 8, -21], el, [1, 0.2, 0], 15, 1.6, { tip: 1, k: 1.5 }).blade(M.wing, [s * 26, y - 6, -20], [s * 60, y + 54 + fl * 16, -24], [1, -0.4, 0], 16, 1.6, { tip: 1.4, k: 1.5 }).blade(M.wing, [s * 76, y - 38 + fl * 9, -22], V.mix(wr, el, 0.75), [1, 0.1, 0], 17, 1.6, { tip: 1.2, k: 1.5 });
    b.g(); tips.forEach((t, i) => b.chain(M.scale, [i > 3 ? V.mix(wr, el, 0.5) : wr, V.add(V.mix(wr, t, 0.55), [0, 7, 5]), t], 4, 1.2, { k: 1 }));
    // Arme und Beine
    const h = [s * 38, y - 26 + fl * 2, 34]; b.g().cap(M.scale, [s * 27, y + 14, 6], [s * 47, y - 8, 10], 13, 9).cap(M.scale, [s * 47, y - 8, 10], h, 9, 7, { k: 3 }); claw(b.g(), M.belly, h, [0, -0.7, 1], 6.5, 0.9);
    const k = [s * 34, y - 54, 14], a = [s * 28, y - 84, -4]; b.g().ell(M.scale, [s * 22, y - 38, 0], [18, 24, 19]).cap(M.scale, k, a, 11, 7, { k: 6 }); claw(b.g(), M.belly, a, [s * 0.1, -1, 0.5], 6.5, 0.9);
  }
  b.g().chain(M.scale, [[0, y - 40, -14], [12 + fl * 5, y - 78, -26], [-6 + fl * 11, y - 110, -20], [-32 + fl * 15, y - 128, -8]], 17, 2.4, { k: 4 }); horn(b.g(), M.belly, [[-32 + fl * 15, y - 128, -8], [-46 + fl * 17, y - 130, 0]], 5);
  b.g().ell(M.scale, [0, y + 12, 0], [35, 33, 27]).ell(M.scale, [0, y - 24, 0], [25, 28, 21], { k: 12 }); b.g(); for (let i = 0; i < 7; i++) b.ell(M.belly, [0, y + 32 - i * 12, 22 - Math.abs(i - 2) * 1.6], [21 - i * 1.6, 7.4, 8], { ax: [[1, 0, 0], rotX(0.4)([0, 1, 0]), rotX(0.4)([0, 0, 1])] });
  b.g().ball(M.goldG, [0, y + 20, 30], 6.4); b.light([0, y + 20, 50], '#ffb040', 50, 1 + jaw);
  // Hals schwingt nach vorn, der Kopf blickt hinab
  const hd = [0, y + 50 - jaw * 6, 54], f = rotX(0.55 + jaw * 0.25), F = v => V.add(hd, f(v)), ax = [f([1, 0, 0]), f([0, 1, 0]), f([0, 0, 1])];
  b.g().chain(M.scale, [[0, y + 30, 4], [0, y + 56, 12], [0, y + 66, 30], F([0, 2, -6])], 20, 13, { k: 5 }); for (let i = 0; i < 5; i++) horn(b.g(), M.belly, [[0, y + 48 + i * 7, -10 + i * 8], [0, y + 64 + i * 6, -22 + i * 9]], 4.4);
  b.g().ell(M.scale, F([0, 4, 0]), [18, 14, 18], { ax }).ell(M.scale, F([0, 0, 21]), [12, 8.5, 20], { ax, k: 6 }); b.g().ell(M.scale, F([0, -9 - jaw * 9, 16]), [11, 4, 20], { ax: [ax[0], f(rotX(jaw * 0.4)([0, 1, 0])), f(rotX(jaw * 0.4)([0, 0, 1]))] });
  if (jaw > 0) { b.g().ball(M.goldG, F([0, -5, 26]), 4 + jaw * 6); b.light(F([0, -8, 44]), '#ffd070', 60, 1.6 * jaw); }
  b.g(); for (const s of [-1, 1]) for (let i = 0; i < 4; i++) b.cap(M.bone, F([s * (9 - i * 1.6), -5, 18 + i * 6]), F([s * (9 - i * 1.6), -10.5, 19 + i * 6]), 1.7, 0.4);
  for (const s of [-1, 1]) { b.g().ell(M.goldG, F([s * 11, 8, 11]), [4, 2.6, 4], { ax }).cap(M.scale, F([s * 5, 12, 18]), F([s * 17, 13, 5]), 3.4, 2.6); horn(b.g(), M.belly, [F([s * 11, 13, -4]), F([s * 22, 27, -20]), F([s * 27, 48, -28]), F([s * 22, 66, -26])], 7, { bands: [[0.2, 0.25, M.scale], [0.45, 0.5, M.scale]] }); horn(b.g(), M.belly, [F([s * 16, 3, -4]), F([s * 30, 6, -15]), F([s * 40, 14, -22])], 5); }
}

// Seeschlange von der Seite: +z ist vorn, die Mitte des Bildes ist die Achse
function levHead(b, d) {
  const j = 0.45 + 0.35 * sin(d.t * TAU), f = rotX(-0.12), g = rotX(0.2 + j * 0.45);
  b.g().ell(M.sea, [0, 2, -26], [22, 25, 30]).ell(M.sea, [0, 8, 2], [20, 19, 25], { k: 8 }).ell(M.sea, [0, 6, 32], [13, 10, 26], { k: 8 }); const J = v => V.add([0, -4, -2], g(v)); b.g().ell(M.sea, J([0, -7, 24]), [11.5, 5.5, 30], { ax: [[1, 0, 0], g([0, 1, 0]), g([0, 0, 1])] }).ell(M.foam, J([0, -11, 20]), [9, 4, 25], { ax: [[1, 0, 0], g([0, 1, 0]), g([0, 0, 1])], k: 2 });
  b.g().ell(M.abyss, [0, -4, 14], [8, 4 + j * 3, 14]); b.light([0, -6, 34], '#40d0ff', 40, 0.9);
  b.g(); for (const s of [-1, 1]) for (let i = 0; i < 6; i++) { const z = 14 + i * 7; b.cap(M.bone, [s * (12 - i * 1.4), -1, z], [s * (12 - i * 1.4), -10 + i * 0.4, z + 2], 2, 0.4).cap(M.bone, J([s * (10 - i), -3, z]), J([s * (10 - i), 4.5, z + 1]), 1.8, 0.4); }
  for (const s of [-1, 1]) { b.g().ell(M.abyss, [s * 16.5, 15, 15], [4, 4, 6.4]).cap(M.sea, [s * 14, 20, 25], [s * 20, 23, 3], 3.6, 3); // Geweih mit Sprossen, wie beim Hirsch
    const an = [[s * 9, 23, 2], [s * 14, 38, -10], [s * 17, 50, -28], [s * 15, 60, -48]]; b.g().chain(M.bone, an, 4.2, 1.6); b.cap(M.bone, an[1], [s * 17, 54, 0], 2.8, 0.7).cap(M.bone, an[2], [s * 22, 66, -20], 2.4, 0.6).cap(M.bone, an[2], [s * 26, 50, -44], 2.2, 0.6);
    // Mähne: Strähnen, die nach hinten wehen
    for (let i = 0; i < 7; i++) { const a = 1.25 - i * 0.42, w = sin(d.t * TAU + i * 0.9) * 4; b.g().chain(i % 2 ? M.foam : M.fin, [[s * (13 + (i % 3) * 3), 5 + sin(a) * 15, -8], [s * (21 + (i % 2) * 4), 5 + sin(a) * 28 + w * 0.5, -30], [s * (19 + (i % 3) * 3), 4 + sin(a) * 34 + w, -50 - (i % 3) * 8]], 6.4, 0.7); }
    // Augenbrauen und lange Barteln
    b.g().chain(M.foam, [[s * 13, 21, 28], [s * 21, 28, 14], [s * 25, 32, -4]], 3.6, 0.7);
    b.g().chain(M.abyss, [[s * 9, 5, 54], [s * 19, 12 + sin(d.t * TAU) * 4, 66], [s * 26, -4 + sin(d.t * TAU + 1) * 5, 62], [s * 29, -26 + cos(d.t * TAU) * 5, 40], [s * 27, -36 + sin(d.t * TAU) * 6, 14]], 1.9, 0.6);
    b.g().chain(M.foam, [J([s * 5, -8, 40]), J([s * 7, -20, 38]), J([s * 5, -30, 26 + sin(d.t * TAU) * 4])], 2.8, 0.6); }
  b.g(); for (let i = 0; i < 6; i++) b.chain(i % 2 ? M.foam : M.fin, [[0, 20, 10 - i * 9], [sin(i) * 3, 36 + (i % 2) * 5, -6 - i * 10], [sin(i * 2) * 4, 38 + (i % 2) * 6 + sin(d.t * TAU + i) * 3, -26 - i * 9]], 6, 0.7);
}
function levSeg(b, d) {
  const w = sin(d.t * TAU); b.g().cap(M.sea, [0, 0, -30], [0, 0, 30], 24, 25); b.g(); for (let i = 0; i < 4; i++) b.ell(M.foam, [0, -14, -24 + i * 16], [17, 11, 9.4]);
  for (const s of [-1, 1]) { b.g(); for (let i = 0; i < 2; i++) b.ell(i ? M.abyss : M.abyss, [s * 24.4, 3, -14 + i * 26], [2, 3.4, 6]); b.g().blade(M.fin, [s * 21, -8, 6], [s * 34, -31 + w * 4, -24], [0, 0, 1], 10, 1.5, { tip: 1.6 }); }
  for (let i = 0; i < 4; i++) b.g().chain(i % 2 ? M.foam : M.fin, [[0, 17, 24 - i * 15], [2 - i, 36 + w * 2, 10 - i * 15], [i - 2, 41 + w * 3, -10 - i * 14]], 6.4, 0.7); b.light([0, 4, 40], '#40d0ff', 20, 0.3);
}
function levTail(b, d) {
  const w = sin(d.t * TAU) * 7; b.g().chain(M.sea, [[0, 0, 34], [0, w * 0.2, 8], [0, w * 0.6, -18], [0, w, -40]], 23, 6, { k: 3 });
  for (const s of [-1, 1]) for (let i = 0; i < 3; i++) b.g().blade(M.fin, [0, w * 0.8, -30], [s * 3, w + s * (40 - i * 13), -72 - i * 7], [0, 1, 0.4], 10, 1.5, { tip: 1.7 }).cap(M.foam, [0, w * 0.8, -30], [s * 4, w + s * (40 - i * 13), -72 - i * 7], 1.8, 0.6);
  b.g(); for (let i = 0; i < 3; i++) b.blade(M.fin, [0, 14 - i * 4, 22 - i * 17], [0, 36 - i * 7, 2 - i * 18], [0, 0, 1], 9, 1.6, { tip: 1.5 });
}
const CAST = {
  ifrit: { idle: [ifrit, 8, 256, 256], attack: [ifrit, 9, 256, 256] }, bahamut: { idle: [bahamut, 8, 472, 336], attack: [bahamut, 8, 472, 336] },
  leviathan: { head: [levHead, 4, 224, 184], seg: [levSeg, 4, 112, 128], tail: [levTail, 4, 136, 112] },
};
export const jobs = () => Object.keys(CAST).flatMap(id => Object.keys(CAST[id]).map(anim => ({ id, anim, n: CAST[id][anim][1], w: CAST[id][anim][2], h: CAST[id][anim][3], rows: 1, loop: true })));
export function frame(id, anim, i) {
  const [draw, n, w, h] = CAST[id][anim], b = new Body(), t = i / n; const act = anim !== 'attack' ? 0 : id === 'bahamut' ? 1 : clamp(Math.min(i / 3, (n - i) / 2));
  draw(b, { t, br: sin(t * TAU), act }); if (id === 'leviathan') return [b, { w, h, ox: w / 2 - (anim === 'head' ? 8 : anim === 'tail' ? -14 : 0), oy: h / 2, yaw: Math.PI / 2 - 0.12, pitch: 0.1, rim: '#90f0ff' }];
  return [b, id === 'ifrit' ? { w, h, ox: w / 2, oy: h - 14, yaw: 0.45, rim: '#ffb060' } : { w, h, ox: w / 2, oy: h - 24, yaw: 0.12, pitch: 0.05, rim: '#a0c0ff' }];
}
