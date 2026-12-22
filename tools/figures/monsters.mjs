// Gegner und Bosse. Jede Zeichenfunktion bekommt den Antrieb d:
//   br  Atem -1..1 | wind Ausholen 0..1 | str Schlag 0..1 | rec Rückstoß 0..1
//   fall Zusammenbruch 0..1 | roar Aufbäumen 0..1 | t Zeit 0..1 (für Wellen)
import { Body, V, mat, rotX, rotY, rotZ, lerp, smooth, clamp } from './engine.mjs';
import { REST, mixPose, skeleton, boot, cape, eyes } from './rig.mjs';
import { M as H, arm, leg } from './people.mjs';

const TAU = Math.PI * 2, sin = Math.sin, cos = Math.cos;
const glow = r => mat(r, { glow: 1 });
const M = { ...H,
  ooze: mat('#0a1210 #14261a #244524 #3f6d2c #6ea03a #b4d860', { metal: 0.5 }),
  tox: glow('#58c020 #a8f040 #f0ffb0'), toxD: glow('#3f9a24 #78d838'),
  smog: mat('#0c0c18 #1a1a2a #2e2e40 #48495a #6c6e78', { bump: 0.9, freq: 0.42 }),
  bone: mat('#1e1620 #46383c #7c6a5e #b4a084 #e6d8b4', { lift: 0.10 }),
  iron: mat('#08080e #14151e #272a36 #434754 #6e7480 #a8b0b8', { metal: 0.45, bump: 0.18, freq: 0.8 }),
  rust: mat('#12080a #2a1212 #4c2218 #7a3c20 #a8642e', { bump: 0.25, freq: 0.9 }),
  brass: mat('#201008 #4a2a10 #84581c #bc8a34 #f0cc74', { metal: 0.6 }),
  gilt: mat('#241006 #5a300c #a46a18 #e0a834 #ffe68c', { metal: 0.6, lift: 0.12 }),
  coal: mat('#040408 #0b0a12 #15131f #242030 #3a3348'),
  hide: mat('#0e080c #221218 #3e2024 #623430 #8c5444', { bump: 0.25, freq: 0.7 }),
  fur: mat('#050508 #0e0d16 #1b1926 #2e2a3a #494254', { bump: 0.45, freq: 0.9 }),
  paper: mat('#2a2028 #5c4a48 #94806a #ccb890 #f2e6c0'),
  blood: mat('#0e0206 #26060e #4c0c18 #7e1a24 #b43434'),
  rage: glow('#ff3018 #ff8c30 #ffe890'), rageD: glow('#c81c18 #ff4a28'),
  goldG: glow('#ffa020 #ffd860 #fff6c8'), goldD: glow('#d88418 #ffc040'),
  void: mat('#030208 #08061a #100c28 #1e173e #342860'),
  shade: mat('#0c0e18 #1c2030 #343a4c #565e70 #8a94a4'),
  stone: mat('#0c0c16 #1c1d2c #343648 #54576a #80859a', { bump: 0.35, freq: 0.6 }),
  porcelain: mat('#2c2a42 #57557a #8c8bb0 #bcbcd6 #ececfa'),
  hole: mat('#020106 #04020c #070414', { rim: 0 }),
  vio: glow('#7a34e8 #b87cff #f0e0ff'), vioD: glow('#5a28b0 #8c54f0'),
  pale: glow('#88a8d8 #cce4ff #ffffff'), flesh: mat('#1c0a14 #48182a #842c40 #bc5458 #e88c80'),
};
M.palH = H.pale;

function drive(anim, i, n) {
  const d = { br: 0, wind: 0, str: 0, rec: 0, fall: 0, roar: 0, t: i / n }; const t = i / Math.max(n - 1, 1);
  const pulse = (a, b, c, e) => t < a ? 0 : t < b ? smooth((t - a) / (b - a)) : t < c ? 1 : 1 - smooth((t - c) / (e - c));
  if (anim === 'idle') d.br = sin(i / n * TAU);
  if (anim === 'attack') { d.wind = pulse(0, 0.36, 0.40, 0.52); d.str = pulse(0.42, 0.55, 0.72, 1.001); }
  if (anim === 'hit') d.rec = [0.7, 1, 0.6, 0.2][i];
  if (anim === 'down') d.fall = Math.pow(t, 0.85);
  if (anim === 'roar') { d.roar = pulse(0, 0.35, 0.72, 1.001); d.br = sin(t * TAU * 3) * d.roar * 0.6; }
  return d;
}
/** Menschliche Pose aus Grund-, Ausholer-, Schlag- und Brüllhaltung */
function hum(d, base, W, S, R) {
  let p = { ...REST, ...base };
  const mv = (q, a) => { if (a > 0) p = mixPose(p, { ...REST, ...base, ...q }, a); };
  p = mixPose(p, { ...p, hip: V.add(p.hip, [0, -1.6, 0]), lean: p.lean + 0.05, hR: V.add(p.hR, [-1, -2, 0]), hL: V.add(p.hL, [1, -2, 0]) }, d.br * 0.5 + 0.5);
  mv(W, d.wind); mv(S, d.str); mv(R ?? W, d.roar);
  mv({ lean: (base.lean ?? 0) - 0.40, headP: -0.3, hip: [0, -4, -6], hR: [-22, 44, 8], hL: [22, 46, 8] }, d.rec);
  if (d.fall > 0) p = mixPose(p, { ...p, hip: [0, -24, -4], lean: 1.15, headP: 0.6, headR: 0.35, fR: [-8, 0, -16], fL: [9, 0, -6], toeR: 1, hR: [-17, 26, 20], hL: [16, 26, 22], wep: [-0.95, 0.05, 0.4] }, d.fall);
  p.t = d.t; p.wind = (p.wind ?? 0) + d.br * 1.5 + d.str * 8; return p;
}
/** Herabhängende, wehende Fetzen im Kreis */
function rags(b, m, c, r, len, n, t, o = {}) {
  for (let i = 0; i < n; i++) {
    const a = i / n * TAU + (o.ph ?? 0); const L = len * (0.72 + 0.28 * sin(i * 2.4 + 1)); const pts = [];
    for (let j = 0; j <= 4; j++) { const f = j / 4, w = sin(t * TAU - f * 3 + i * 1.3) * 2.4 * f; const rr = r * (1 + (o.flare ?? 0.2) * f) * (1 - (o.taper ?? 0) * f * f);
      pts.push(V.add(c, [sin(a) * rr + w, -L * f, cos(a) * rr - (o.back ?? 0) * f * f + w * 0.5])); }
    b.chain(m, pts, o.r0 ?? 4, o.r1 ?? 1, { k: o.k ?? 3, bands: o.bands });
  }
}
const horn = (b, m, pts, r, o) => b.chain(m, pts, r, 0.7, { k: 1.5, ...o });
/** Krallenhand */
function claw(b, m, h, dir, size, spread = 0.6) {
  const d = V.norm(dir), s = V.norm(V.cross(d, [0, 0.4, 1])), u = V.cross(d, s);
  b.ball(m, h, size, { k: 1.5 });
  for (let i = -1; i <= 2; i++) { const a = (i - 0.5) * spread; const q = V.norm(V.add(d, V.mul(s, a))); const k = V.add(V.add(h, V.mul(q, size * 1.7)), V.mul(u, size * 0.5)); b.cap(m, h, k, size * 0.55, size * 0.4, { k: 1 }).cap(m, k, V.add(k, V.mul(V.norm(V.sub(q, V.mul(u, 0.7))), size * 1.8)), size * 0.4, 0.5, { k: 0.8 }); }
}
function skull(b, m, c, r, f, eye, jaw = 0) { // f: Drehung des Kopfes (v -> v)
  const at = (x, y, z) => V.add(c, f([x * r, y * r, z * r])); const ax = [f([1, 0, 0]), f([0, 1, 0]), f([0, 0, 1])];
  b.g().ell(m, at(0, 0.15, -0.05), [r * 0.88, r * 0.85, r * 0.95], { ax }).ell(m, at(0, -0.42, 0.42), [r * 0.56, r * 0.42, r * 0.5], { ax, k: r * 0.3 });
  for (const s of [-1, 1]) b.ell(M.hole, at(s * 0.36, 0.04, 0.86), [r * 0.27, r * 0.27, r * 0.4], { ax, neg: 1, paint: 1 });
  b.ell(M.hole, at(0, -0.26, 0.98), [r * 0.10, r * 0.15, r * 0.3], { ax, neg: 1, paint: 1 });
  b.g().ell(m, at(0, -0.82 - jaw * 0.45, 0.38), [r * 0.46, r * 0.2, r * 0.44], { ax });
  b.g(); for (let i = -2; i <= 2; i++) b.ell(m, at(i * 0.16, -0.68, 0.82 - Math.abs(i) * 0.05), [r * 0.06, r * 0.14, r * 0.08], { ax });
  if (eye) { b.g(); for (const s of [-1, 1]) b.ball(eye, at(s * 0.36, 0.04, 0.74), r * 0.17); }
}

// ---------- Giftland ----------
function schleim(b, d) {
  const sq = 1 + d.br * 0.06 - d.wind * 0.28 + d.str * 0.30 + d.rec * -0.18 - d.fall * 0.72, wd = 1 / Math.sqrt(Math.max(sq, 0.3));
  const fw = d.str * 13 - d.wind * 6 - d.rec * 8; const h = 46 * sq;
  b.g().ell(M.ooze, [0, 9 * sq, 0], [33 * wd, 11 * Math.max(sq, 0.5), 27 * wd]).ell(M.ooze, [0, h * 0.42, fw * 0.4], [25 * wd, h * 0.48, 21 * wd], { k: 9 }).ell(M.ooze, [0, h * 0.78, fw], [16 * wd, h * 0.34, 15 * wd], { k: 10 });
  for (let i = 0; i < 7; i++) { const a = i / 7 * TAU, w = sin(d.t * TAU + i * 1.9) * 2; b.ell(M.ooze, [sin(a) * 34 * wd, 4, cos(a) * 28 * wd + 2], [8 + w, 4.5, 7 + w], { k: 7 }); }
  // Schlund mit Zähnen
  const my = h * 0.66, mz = fw + 14 * wd, op = 6 + d.str * 7 + d.br * 0.8 + d.rec * 3;
  if (d.fall < 0.6) {
    b.ell(M.hole, [0, my, mz + 3], [12 * wd, op, 13], { neg: 1, paint: 1 });
    b.g(); for (let i = -2; i <= 2; i++) { b.cap(M.bone, [i * 4 * wd, my + op * 0.9, mz - Math.abs(i)], [i * 4 * wd, my + op * 0.9 - 4, mz + 1 - Math.abs(i)], 1.4, 0.4); if (i < 2) b.cap(M.bone, [i * 4 * wd + 2, my - op * 0.9, mz + 1 - Math.abs(i)], [i * 4 * wd + 2, my - op * 0.9 + 3.4, mz + 2 - Math.abs(i)], 1.3, 0.4); }
  }
  const ey = h * 0.96;
  b.g(); for (const [x, s] of [[-7, 2.6], [6, 3.3], [0, 1.8]]) b.ball(M.tox, [x * wd, ey + (x === 0 ? 5 : 0), fw + 11 * wd - Math.abs(x) * 0.2], s * (1 - d.fall * 0.7));
  // verschluckter Schädel und Blasen
  skull(b, M.bone, [14 * wd, 14 * sq + 3, 17 * wd], 7, rotZ(-0.5), null);
  b.g(); for (let i = 0; i < 6; i++) { const f = (d.t + i / 6) % 1; b.ball(M.toxD, [sin(i * 2.3) * 23 * wd, 6 + f * h * 0.8, cos(i * 2.3) * 8 + 15 * wd - f * 7], 1.2 + (i % 3) * 0.6); }
  b.light([0, h * 0.7, fw + 26], '#80e030', 32, 0.6).light([-20, 4, 26], '#58c020', 20, 0.5);
}
function qualm(b, d) {
  const y = 20 + d.br * 2 - d.fall * 16, fw = d.str * 14 - d.wind * 7 - d.rec * 8, sz = 1 - d.fall * 0.5; const c = [0, y + 42 * sz, fw];
  b.g(); for (let i = 0; i < 9; i++) { const f = i / 8, a = i * 2.1 + d.t * TAU; b.ball(M.smog, [sin(a) * 6 * (1 - f * 0.4) * sz, lerp(y + 26 * sz, y - 14, f), cos(a) * 5 + fw * (1 - f) - f * f * 16], lerp(16, 3.5, f) * sz, { k: 6 }); }
  for (let i = 0; i < 6; i++) { const f = (d.t + i / 6) % 1; b.ball(M.smog, [sin(i * 2.6) * 17, c[1] + 4 + f * 32, -8 - f * 12 + fw], 7 * (1 - f) + 1.5, { k: 4 }); }
  b.g().ell(M.smog, V.add(c, [0, 12, 0]), [15 * sz, 17 * sz, 14 * sz], {}).ell(M.hole, V.add(c, [0, 10, 15 * sz]), [11 * sz, 12 * sz, 13], { neg: 1, paint: 1 });
  skull(b, M.shade, V.add(c, [0, 10, 5]), 9.5 * sz, rotX(-d.str * 0.2), M.ember, d.str + d.roar);
  for (const s of [-1, 1]) {
    const sh = V.add(c, [s * 13, -2, 0]); const h = V.add(c, V.mix(V.mix([s * 23, -14 + d.br * 2, 15], [s * 26, 20, -4], d.wind), [s * 12, -8, 33], d.str)); const e = V.add(V.mix(sh, h, 0.5), [s * 5, -5, -5]);
    b.g().cap(M.smog, sh, e, 5 * sz, 3.6).cap(M.smog, e, h, 3.6, 2.6, { k: 3 }); claw(b.g(), M.coal, h, [0, -0.5 + d.wind, 1], 2.8);
  }
  b.g(); for (let i = 0; i < 5; i++) { const f = (d.t * 2 + i / 5) % 1; b.ball(M.ember, [sin(i * 2 + f * 3) * 19, c[1] - 26 + f * 58, 6 + fw], 0.9); }
  b.light(V.add(c, [0, 6, 20]), '#ff7a28', 26, 0.8);
}
function gnom(b, d) {
  const p = hum(d, { hip: [0, -4, -2], lean: 0.42, headP: -0.1, fR: [-9, 0, -5], fL: [9, 0, 6], hR: [-20, 38, 12], hL: [18, 28, 14], wep: [-0.25, 0.9, 0.35] },
    { twist: -0.5, lean: 0.05, hR: [-20, 74, -10], hL: [16, 40, 20], wep: [-0.2, 0.6, -0.9] }, { twist: 0.4, lean: 0.7, hip: [0, -9, 6], hR: [-4, 27, 30], hL: [18, 36, -4], wep: [0.1, -0.25, 1] });
  const sk = skeleton(p, { leg: 17, torso: 24, sh: 13, head: 13, arm: 13, hipw: 7, neck: 0 });
  leg(b, sk, 'R', M.leather, M.leather, M.rust, { r0: 6, r1: 5, r2: 5, size: 1.5 }); leg(b, sk, 'L', M.leather, M.leather, M.rust, { r0: 6, r1: 5, r2: 5, size: 1.5 });
  b.g().ell(M.moss, sk.up([0, 9, 1]), [13, 13, 11], { ax: sk.tx }).ell(M.moss, sk.up([0, 19, 0]), [13, 8, 9], { ax: sk.tx, k: 4 });
  b.g().ring(M.leather, sk.up([0, 5, 1]), sk.tx[1], 12.4, 1.8).ball(M.brass, sk.up([0, 5, 13]), 2.6);
  // Schrottberg auf dem Rücken
  const B = v => sk.up(v);
  b.g().ell(M.rust, B([0, 16, -14]), [14, 15, 9], { ax: sk.tx }); b.g().cap(M.iron, B([-8, 20, -14]), B([-13, 44, -18]), 3.6).ring(M.brass, B([-13, 44, -18]), sk.tilt([-0.2, 1, -0.1]), 3.6, 1.4);
  b.g().ring(M.iron, B([7, 32, -15]), sk.tilt([0.3, 0.2, 1]), 7, 2).box(M.rust, B([4, 25, -20]), [6, 5, 3], { ax: sk.tx }); for (let i = 0; i < 8; i++) { const a = i / 8 * TAU; b.ball(M.iron, B([7 + cos(a) * 9, 32 + sin(a) * 9, -15 - cos(a) * 2.6]), 1.9); }
  b.g().cap(M.brass, B([-1, 26, -16]), B([1, 38, -14]), 4.4, 3.4).ball(M.tox, B([1, 41, -14]), 3.4); b.light(B([1, 44, -10]), '#80e030', 24, 0.7);
  arm(b, sk, 'L', M.moss, M.leather, M.leather, { r0: 5, r1: 4.6, r2: 5, hand: 5 }); arm(b, sk, 'R', M.moss, M.leather, M.leather, { r0: 5, r1: 4.6, r2: 5, hand: 5 });
  // Gasmaske, spitze Kapuze
  const F = v => V.add(sk.head, sk.hf(v));
  b.g().ell(M.moss, F([0, 2, -2]), [13, 13, 12], { ax: sk.ax }).chain(M.moss, [F([0, 10, -4]), F([0, 20, -9]), F([sin(d.t * TAU) * 2, 24, -18])], 8, 1.6, { k: 4 });
  b.g().ell(M.leather, F([0, -2, 5]), [9.4, 9.4, 8.6], { ax: sk.ax }); b.g().cap(M.iron, F([0, -6, 11]), F([0, -8, 18]), 4.2, 4.8).ring(M.brass, F([0, -8, 18]), sk.hf([0, -0.3, 1]), 4, 1.1);
  for (const s of [-1, 1]) { b.g().ring(M.brass, F([s * 4.6, 0.6, 12]), sk.hf([s * 0.35, 0, 1]), 3.4, 1.2); b.ball(M.tox, F([s * 4.5, 0.6, 11]), 3); b.g().cap(M.skin, F([s * 11, 1, 0]), F([s * 21, 5, -4]), 3.4, 0.8); }
  b.light(F([0, 0, 18]), '#80e030', 14, 0.6);
  const h = sk.haR, w = V.norm(p.wep), at = f => V.add(h, V.mul(w, f)), sd = V.norm(V.cross(w, [0.2, 0.1, 1]));
  b.g().cap(M.wood, at(-10), at(24), 2, 2.2); b.g().box(M.iron, at(26), [10, 6.4, 6], { ax: [sd, w, V.cross(sd, w)], rd: 1.6 }).box(M.rust, at(26), [6, 7.4, 7], { ax: [sd, w, V.cross(sd, w)] }); b.g().ball(M.toxD, V.add(at(26), V.mul(V.cross(sd, w), 7)), 1.8);
}
function baron(b, d) {
  const p = hum(d, { hip: [0, -5, -2], lean: 0.18, fR: [-10, 0, -6], fL: [10, 0, 7], hR: [-28, 26, 12], hL: [28, 27, 14] },
    { twist: -0.6, lean: -0.1, hip: [0, -3, -6], hR: [-24, 72, -8], hL: [24, 34, 22] }, { twist: 0.55, lean: 0.55, hip: [0, -11, 8], fL: [10, 0, 15], hR: [-4, 22, 40], hL: [28, 36, -4] },
    { lean: -0.25, headP: -0.3, hip: [0, -5, -2], hR: [-34, 62, 6], hL: [34, 62, 6] });
  const sk = skeleton(p, { leg: 56, torso: 74, sh: 42, head: 20, arm: 41, hipw: 19, neck: 0 }); const B = sk.up; const heat = 1 + d.str * 0.6 + d.roar * 0.8;
  cape(b, M.wine, sk, { w: 34, flare: 0.35, len: 96, r: 7, n: 11, wind: p.wind + 8, t: d.t, torn: 0.4, back: 26, bands: [[0.9, 0.95, M.rageD]] });
  for (const s of ['R', 'L']) { leg(b, sk, s, M.coal, M.iron, M.iron, { r0: 14, r1: 13, r2: 15, size: 3.4, bands: [[0.42, 0.5, M.brass], [0.86, 1.01, M.brass]] }); const k = s === 'R' ? sk.knR : sk.knL; b.g().ell(M.brass, V.add(k, [0, 1, 9]), [9, 10, 7]).ball(M.ember, V.add(k, [0, 1, 15]), 2.6); }
  b.g().ell(M.coal, B([0, 4, 0]), [30, 15, 22], { ax: sk.tx }).ell(M.iron, B([0, 40, 2]), [41, 38, 31], { ax: sk.tx, k: 8 }).ell(M.hole, B([0, 36, 38]), [18, 16, 17], { ax: sk.tx, neg: 1, paint: 1 });
  b.g().ring(M.brass, B([0, 12, 0]), sk.tx[1], 31, 3.6).ring(M.brass, B([0, 62, 0]), sk.tx[1], 33, 3);
  // Ofenbauch: glühende Tür mit Gitter
  b.g().ell(M.rust, B([0, 36, 22]), [23, 21, 14], { ax: sk.tx }).ell(M.hole, B([0, 36, 37]), [18, 16, 17], { ax: sk.tx, neg: 1, paint: 1 });
  b.g().ell(M.ember, B([0, 34, 24]), [16, 13, 5], { ax: sk.tx }); b.g(); for (let i = -2; i <= 2; i++) b.cap(M.iron, B([i * 6.2, 49 - Math.abs(i) * 2, 35 - Math.abs(i)]), B([i * 6.2, 23 + Math.abs(i) * 2, 35 - Math.abs(i)]), 1.5);
  b.g().ring(M.brass, B([0, 36, 33]), sk.tilt([0, 0, 1]), 18, 2.4); b.light(B([0, 32, 48]), '#ff7a20', 62, 0.9 * heat);
  b.g(); for (let i = 0; i < 10; i++) { const a = i / 10 * TAU; b.ball(M.brass, B([sin(a) * 31, 62, cos(a) * 24 + 4]), 2.4); }
  // Schlote auf den Schultern
  for (const [x, z, h, r] of [[-28, -16, 46, 8], [28, -16, 40, 8], [-13, -24, 58, 6.6], [14, -24, 54, 6.6]]) {
    const top = B([x * 1.1, 66 + h, z - 6]); b.g().cone(M.iron, B([x, 60, z]), top, r, r * 1.15, { bands: [[0.55, 0.66, M.rust], [0.88, 1.01, M.brass]] }); b.g().ell(M.ember, top, [r * 0.8, 2, r * 0.8]); b.light(V.add(top, [0, 3, 0]), '#ff7a20', 18, 0.6);
    b.g(); for (let i = 0; i < 4; i++) { const f = (d.t + i / 4 + x * 0.01 + 1) % 1; b.ball(M.smog, V.add(top, [sin(f * 5 + x) * 4 - f * 9, 4 + f * 30 * heat, -f * 10]), 3 + 7 * sin(f * Math.PI), { k: 4 }); }
  }
  for (const s of ['L', 'R']) {
    const g = s === 'R' ? -1 : 1, S = s === 'R' ? sk.shR : sk.shL, h = arm(b, sk, s, M.coal, M.iron, M.iron, { r0: 13, r1: 13, r2: 17, hand: 17, bands: [[0.35, 0.42, M.brass], [0.6, 0.66, M.rageD], [0.86, 0.95, M.brass]] }); const e = s === 'R' ? sk.elR : sk.elL; const q = V.norm(V.sub(h, e));
    b.g(); for (let i = 0; i < 4; i++) { const k = V.add(V.add(h, V.mul(q, 11)), [(i - 1.5) * 7.4, 0, 3]); b.ball(M.brass, k, 5.2); }
    b.g().ell(M.iron, V.add(S, sk.tilt([g * 5, 7, 0])), [21, 17, 20], { ax: sk.tx }).ring(M.brass, V.add(S, sk.tilt([g * 6, 1, 0])), sk.tilt([g * 0.4, 1, 0]), 20, 2.6);
    for (let i = -1; i <= 1; i++) horn(b.g(), M.brass, [V.add(S, sk.tilt([g * 10, 20, i * 10])), V.add(S, sk.tilt([g * 17, 29, i * 13])), V.add(S, sk.tilt([g * 19, 38, i * 14]))], 4.4);
  }
  // Kopf: eiserne Maske, Backenbart aus Rauch, Zylinder als Schlot
  const F = v => V.add(sk.head, sk.hf(v));
  b.g().ell(M.iron, F([0, 0, 2]), [17, 18, 17], { ax: sk.ax }).ell(M.iron, F([0, -10 - d.roar * 5, 8]), [13, 8, 12], { ax: sk.ax, k: 2 });
  b.g(); for (const s of [-1, 1]) { b.ell(M.ember, F([s * 6.8, 2, 17]), [4, 2.1, 3], { ax: [sk.hf(V.norm([1, s * -0.35, 0])), sk.hf(V.norm([s * 0.35, 1, 0])), sk.ax[2]] }); b.cap(M.brass, F([s * 2, 5, 19]), F([s * 13, 9.5, 14]), 2, 1.2); }
  b.mark('face', F([0, 2, 18]));
  b.g(); for (let i = -2; i <= 2; i++) b.cap(M.ember, F([i * 3.6, -6 - d.roar * 3, 20 - Math.abs(i)]), F([i * 3.6, -11 - d.roar * 6, 19 - Math.abs(i)]), 1.1);
  b.g(); for (const s of [-1, 1]) for (let i = 0; i < 3; i++) b.cap(M.shade, F([s * 13, -2 - i * 5, 8]), F([s * (23 + i * 1.5), -7 - i * 6, 5 + sin(d.t * TAU + i) * 1.5]), 4.6, 1.2, { k: 3 });
  b.g().cone(M.iron, F([0, 14, 1]), F([0, 17, 1]), 25, 24).cone(M.iron, F([0, 15, 1]), F([0, 42, -1]), 14.5, 17, { bands: [[0.06, 0.24, M.rageD], [0.28, 0.36, M.brass], [0.92, 1.01, M.brass]] });
  b.g().ell(M.ember, F([0, 42.4, -1]), [14, 1.6, 14], { ax: sk.ax }); b.light(F([0, 46, 0]), '#ff7a20', 26, 0.7).light(F([0, 0, 30]), '#ff7a20', 24, 0.6);
  b.g(); for (let i = 0; i < 4; i++) { const f = (d.t + i / 4) % 1; b.ball(M.smog, V.add(F([0, 44, -2]), [sin(f * 4 + i) * 5 - f * 6, f * 26 * heat, -f * 6]), 4 + 8 * sin(f * Math.PI), { k: 5 }); }
}

// ---------- Goldstadt ----------
function gier(b, d) {
  const sq = 1 + d.br * 0.03 - d.fall * 0.5, op = clamp(0.35 + d.br * 0.08 + d.wind * 0.65 + d.str * -0.25 + d.rec * 0.3 - d.fall * 0.3), fw = d.str * 14 - d.wind * 5 - d.rec * 7, y = 30 * sq + d.wind * 5;
  for (const [x, z] of [[-23, 12], [23, 12], [-19, -15], [19, -15]]) { b.g().ell(M.hide, [x, 8, z + fw * 0.3], [9, 11, 10]).ell(M.hide, [x * 1.1, 3, z + 7 + fw * 0.3], [8, 4, 9], { k: 4 }); for (let i = -1; i <= 1; i++) b.cap(M.gilt, [x * 1.1 + i * 5, 3, z + 13 + fw * 0.3], [x * 1.1 + i * 5.6, 1, z + 19 + fw * 0.3], 1.9, 0.5); }
  b.g().ell(M.hide, [0, y - 4, fw * 0.5], [33, 22 * sq, 29]).ell(M.hide, [0, y + 10 + op * 9, fw * 0.6 - 7], [30, 19 * sq, 24], { k: 8 });
  b.ell(M.hole, [0, y + 5 + op * 6, 30 + fw * 0.6], [25, 4 + op * 15, 28], { neg: 1, paint: 1 });
  // Münzhort im Schlund, Goldzähne, Zunge
  b.g(); for (let i = 0; i < 26; i++) { const a = i * 2.4, r = Math.sqrt(i / 26) * 20; b.ell(i % 5 ? M.gilt : M.goldD, [sin(a) * r, y - 5 + (i % 4) * 1.2, 11 + cos(a) * r * 0.55 + fw * 0.6], [3.4, 1.3, 3.4], { ax: [rotZ(a)([1, 0, 0]), rotZ(a * 0.3)([0, 1, 0]), [0, 0, 1]] }); }
  b.g(); for (let i = -4; i <= 4; i++) { const x = i * 5.4, z = 27 - i * i * 0.55 + fw * 0.6; b.cap(M.gilt, [x, y + 9 + op * 19, z - 5], [x, y + 1 + op * 17, z - 1], 2.5, 0.5).cap(M.gilt, [x + 2, y - 3, z + 1], [x + 2, y + 5.5, z + 2], 2.3, 0.5); }
  b.g().chain(M.flesh, [[0, y - 2, 14 + fw * 0.6], [3, y + 1, 27 + fw], [6 + sin(d.t * TAU) * 3, y - 7, 36 + fw * 1.3], [9 + sin(d.t * TAU) * 5, y - 13 + d.str * 12, 41 + fw * 1.6]], 5.6, 2.4, { k: 3 });
  for (const s of [-1, 1]) { const e = [s * 14, y + 25 + op * 11, 9 + fw * 0.6]; b.g().ball(M.hide, V.add(e, [0, 0, -2]), 7).ball(M.goldG, V.add(e, [0, -0.6, 3.4]), 3.9); b.g().ell(M.hole, V.add(e, [0, 0, 7.4]), [0.9, 3, 1.4]).cap(M.hide, V.add(e, [-s * 6, 1.4, 6]), V.add(e, [s * 6, 6, 4]), 2.6); horn(b.g(), M.gilt, [[s * 21, y + 22 + op * 9, -5], [s * 33, y + 31 + op * 9, -7], [s * 33, y + 43 + op * 9, 1]], 5); }
  b.g(); for (let i = 0; i < 5; i++) horn(b, M.gilt, [[0, y + 26 + op * 8 - i * 5, -10 - i * 6], [0, y + 34 + op * 8 - i * 5.6, -16 - i * 6.4]], 3.6);
  b.light([0, y + 2, 26 + fw], '#ffb030', 38, 0.9);
}
function paragraf(b, d) {
  const y = 14 + d.br * 2.4 - d.fall * 12, fw = d.str * 10 - d.wind * 5 - d.rec * 8, z = 1 - d.fall * 0.45; const c = v => [v[0], y + v[1] * z, v[2] + fw];
  b.g().cone(M.paper, c([0, 66, 0]), c([0, 24, -3]), 8, 15, { n: 7, amp: 0.12, ph: d.t * TAU }); rags(b, M.paper, c([0, 34, -2]), 11, 38 * z, 9, d.t, { r0: 5, r1: 1.4, flare: 0.5, back: 12 });
  // umlaufende Schriftrolle mit Siegeln
  const pts = []; for (let i = 0; i <= 16; i++) { const f = i / 16, a = f * TAU * 1.35 + 0.6; pts.push(c([sin(a) * (17 + f * 11), 58 - f * 34 + sin(a + d.t * TAU) * 1.6, cos(a) * (15 + f * 9)])); }
  b.g(); for (let i = 0; i < 16; i++) { const q = V.norm(V.sub(pts[i + 1], pts[i])); b.box(M.paper, V.mix(pts[i], pts[i + 1], 0.5), [V.len(V.sub(pts[i + 1], pts[i])) * 0.62, 4.6, 0.8], { ax: [q, V.norm(V.cross(V.cross(q, [0, 1, 0]), q)), V.norm(V.cross(q, [0, 1, 0]))], rd: 0.6 }); }
  b.g(); for (let i = 1; i < 15; i += 1) { const o = V.norm([pts[i][0], 0, pts[i][2] - fw]); b.cap(M.coal, V.add(V.add(pts[i], V.mul(o, 1.2)), [0, 2, 0]), V.add(V.add(pts[i], V.mul(o, 1.2)), [0, -2, 0]), 0.7); }
  // Paragraf als Rune auf der Brust
  const P = (x, yy) => c([x, 48 + yy, 13.6]); const S = [[3.4, 9], [0, 11], [-3.4, 8.5], [0, 5], [4, 1.6], [1.8, -1.8], [-1.8, 1.8], [-4, -1.6], [0, -5], [3.4, -8.5], [0, -11], [-3.4, -9]];
  b.g(); for (let i = 0; i < S.length - 1; i++) if (i !== 5) b.cap(M.rageD, P(...S[i]), P(...S[i + 1]), 1.15);
  b.light(P(0, 0).map((v, i) => i === 2 ? v + 9 : v), '#ff4a28', 24, 0.7);
  // Kapuze, leerer Blick, Richterhut
  const hd = c([0, 78, 1]), f = rotX(0.1 - d.rec * 0.4 + d.fall * 0.7);
  const F = v => V.add(hd, V.mul(f(v), z));
  b.g().ell(M.paper, F([0, 0, -1]), [12 * z, 14 * z, 12 * z]).cone(M.paper, F([0, -8, 0]), F([0, -19, -2]), 9, 14, { k: 4 }).ell(M.hole, F([0, -1, 11]), [8.6 * z, 10 * z, 8], { neg: 1, paint: 1 });
  b.g(); for (const s of [-1, 1]) b.ell(M.goldG, F([s * 3.6, 0.5, 6]), [2.1, 1.3, 1.6]); b.light(F([0, 0, 15]), '#ffb030', 16, 0.6);
  b.g().box(M.coal, F([0, 14, -1]), [15 * z, 1.5, 15 * z], { ax: [f([0.71, 0, 0.71]), f([0, 1, 0]), f([-0.71, 0, 0.71])] }).cap(M.gilt, F([0, 15, -1]), F([14, 12, 3]), 0.9).cap(M.gilt, F([14, 12, 3]), F([15, 3, 3 + sin(d.t * TAU)]), 1.4, 2);
  // Arme, Feder als Speer
  const hR = V.mix(V.mix(c([-24, 46, 14]), c([-22, 74, -12]), d.wind), c([-5, 50, 32]), d.str), hL = V.mix(c([23, 50 + d.br * 2, 14]), c([20, 64, 22]), d.wind + d.str);
  for (const [s, h] of [[-1, hR], [1, hL]]) { const sh = c([s * 9, 62, 0]); b.g().cap(M.paper, sh, V.add(V.mix(sh, h, 0.5), [s * 2, -3, 0]), 5, 5).cone(M.paper, V.mix(sh, h, 0.45), V.mix(sh, h, 0.95), 4, 7.6, { k: 2 }); claw(b.g(), M.bone, h, [0, -0.2, 1], 2.4); }
  const w = V.norm(V.mix(V.mix([0.05, 1, 0.25], [-0.1, 0.7, -0.8], d.wind), [0.05, 0.02, 1], d.str)), at = q => V.add(hR, V.mul(w, q)), sd = V.norm(V.cross(w, [0.3, 0.2, 1]));
  b.g().cap(M.bone, at(-26), at(28), 1.2, 1).blade(M.rageD, at(26), at(38), sd, 2.6, 1.2, { tip: 1.4 }); b.g(); for (let i = 0; i < 9; i++) for (const s of [-1, 1]) b.cap(M.coal, at(-25 + i * 3.6), V.add(at(-31 + i * 3.6), V.mul(sd, s * (9 - i * 0.55))), 1.6, 0.7, { k: 1 });
}
function hund(b, d) {
  const cr = d.wind * 7 + d.fall * 25, fw = d.str * 13 - d.wind * 8 - d.rec * 7, y = 44 + d.br * 1.2 - cr; const ch = [0, y, 17 + fw], hp = [0, y - 1 + d.wind * 4, -22 + fw * 0.4];
  const legs = [[-9, 24, 0], [9, 24, 0.3], [-9, -25, 0.1], [9, -25, 0.4]];
  legs.forEach(([x, z, q], i) => { const front = z > 0, r = front ? ch : hp; const top = [x, r[1] - 5, r[2] + (front ? 3 : -3)]; const lift = front ? d.str * 15 : 0; const ft = [x * 1.2 + d.fall * x, 3 + lift * (i ? 0.7 : 1), z + (front ? d.str * 24 + d.wind * 5 + d.fall * 14 : -d.str * 7 - d.fall * 9) + fw * 0.2 + (i % 2) * 5];
    const kn = V.add(V.mix(top, ft, 0.5), [d.fall * x * 0.8, 0, front ? -4 - cr * 0.3 : 6 + cr * 0.3]), an = V.add(V.mix(kn, ft, 0.6), [0, 0, front ? 0 : -6]);
    b.g().cap(M.fur, top, kn, front ? 8 : 10, 5).cap(M.fur, kn, an, 5, 3.6, { k: 3 }).cap(M.fur, an, ft, 3.6, 3.4, { k: 2 }).cap(M.fur, ft, V.add(ft, [0, -0.6, 6]), 3.8, 3, { k: 2 }); for (let j = -1; j <= 1; j++) b.cap(M.gilt, V.add(ft, [j * 2.6, 0, 7]), V.add(ft, [j * 3, -2, 12]), 1.3, 0.4); });
  b.g().ell(M.fur, ch, [14, 17, 18]).ell(M.fur, V.mix(ch, hp, 0.6), [10, 11, 17], { k: 8 }).ell(M.fur, hp, [12, 13, 14], { k: 6 });
  // glühende Rippen
  b.g(); for (let i = 0; i < 5; i++) for (const s of [-1, 1]) { const z = ch[2] + 5 - i * 7, r = 14.4 - i * 0.9; const q = a => [s * sin(a) * r, y + cos(a) * r * 1.1, z - a * 1.5]; b.cap(M.goldD, q(1.0), q(1.55), 1.0).cap(M.goldD, q(1.55), q(2.1), 1.0); }
  b.light([-24, y, ch[2] - 6], '#ffb030', 26, 0.7).light([24, y, ch[2] - 6], '#ffb030', 26, 0.7);
  b.g(); for (let i = 0; i < 8; i++) { const f = i / 7, q = V.mix(V.add(ch, [0, 15, 7]), V.add(hp, [0, 11, -6]), f); b.cap(M.fur, q, V.add(q, [sin(d.t * TAU + i) * 0.8, 9 - f * 3 + d.wind * 4, -5]), 4, 0.7, { k: 2 }); }
  b.g().chain(M.fur, [V.add(hp, [0, 6, -11]), V.add(hp, [2, 14, -20]), V.add(hp, [3 + sin(d.t * TAU) * 3, 25, -23]), V.add(hp, [2 + sin(d.t * TAU) * 5, 34, -19])], 4.4, 1.4, { bands: [[0.82, 1.01, M.goldD]] });
  // drei Köpfe: Zins und Zinseszins
  for (const [x, dy, dz, s, tw] of [[-13, 7, 4, 0.8, -0.5], [13, 6, 4, 0.8, 0.5], [0, 15, 10, 1, 0]]) {
    const n = V.add(ch, [x, dy + 5 + d.br - d.str * 9 + d.wind * 3 - d.fall * 7, 14 + dz + d.str * 7]), f = v => rotY(tw)(rotX(0.18 - d.wind * 0.3 + d.str * 0.1 + d.fall * 0.5)(V.mul(v, s))), F = v => V.add(n, f(v)); const jaw = 1.5 + d.str * 5.5 + d.wind * 2 + d.br * 0.6; const ax = [f([1, 0, 0]), f([0, 1, 0]), f([0, 0, 1])].map(V.norm);
    b.g().cap(M.fur, V.add(ch, [x * 0.5, 6, 7]), F([0, 0, -2]), 9.5 * s, 8 * s).ell(M.fur, F([0, 1, 1]), [9 * s, 8.4 * s, 10 * s], { ax, k: 3 }).cap(M.fur, F([0, 0, 7]), F([0, -1.5, 18]), 5.4 * s, 3.4 * s, { k: 2 }); b.g().cap(M.fur, F([0, -5, 5]), F([0, -5.5 - jaw, 15]), 3.6 * s, 2.2 * s);
    b.g(); for (const q of [-1, 1]) { for (let i = 0; i < 3; i++) b.cap(M.bone, F([q * (3.4 - i * 0.4), -3.4, 10 + i * 3.4]), F([q * (3.4 - i * 0.4), -6.6, 10.6 + i * 3.4]), 1 * s, 0.4); b.cap(M.fur, F([q * 5.5, 7, -2]), F([q * 9, 17, -6]), 3.4 * s, 0.8); }
    b.g(); for (const q of [-1, 1]) b.ell(M.goldG, F([q * 4.6, 3, 8.2]), [1.9 * s, 1.5 * s, 1.9 * s], { ax }); b.ball(M.ember, F([0, -4.6, 7]), 2.2 * s); b.light(F([0, -2, 22]), '#ffb030', 15 * s, 0.7);
    b.g().ring(M.gilt, V.mix(V.add(ch, [x * 0.5, 6, 7]), F([0, 0, -2]), 0.5), V.sub(F([0, 0, 0]), ch), 9.6 * s, 1.9 * s);
  }
  b.g(); for (let i = 0; i < 5; i++) b.ring(M.gilt, V.add(ch, [2 + i, -7 - i * 4.6, 17 - i * 0.5 + sin(d.t * TAU + i) * 0.8]), i % 2 ? [1, 0, 0.3] : [0, 0, 1], 2.4, 0.9);
}
function prinz(b, d) {
  const y = 12 + d.br * 3 - d.fall * 10;
  const p = hum(d, { hip: [0, y, 0], lean: 0.02, fR: [-4, 0, 0], fL: [4, 0, 0], hR: [-24, 46, 14], hL: [22, 40, 16], wep: [0, 1, 0.05] }, { twist: -0.5, lean: -0.12, hR: [-24, 78, -4], hL: [24, 60, 18], wep: [-0.2, 0.85, -0.4] }, { twist: 0.4, lean: 0.32, hR: [-6, 52, 34], hL: [24, 52, 12], wep: [0.05, 0.35, 1] }, { lean: -0.18, headP: -0.25, hR: [-30, 80, 8], hL: [30, 78, 8] });
  const sk = skeleton(p, { leg: 60, torso: 52, sh: 21, head: 16, arm: 31, hipw: 9, neck: 6 }); const B = sk.up;
  // Scheibe aus Münzen: der Zins-Heiligenschein
  const hc = B([0, 62, -20]); b.g(); for (let i = 0; i < 16; i++) { const a = i / 16 * TAU + d.t * TAU / 16; b.ell(i % 4 ? M.gilt : M.goldG, V.add(hc, [cos(a) * 45, sin(a) * 45, 0]), [6.4, 6.4, 1.8]); } b.ring(M.gilt, hc, [0, 0, 1], 35, 1.8);
  for (let i = 0; i < 8; i++) { const a = i / 8 * TAU - d.t * TAU / 8; b.g().blade(M.gilt, V.add(hc, [cos(a) * 52, sin(a) * 52, 0]), V.add(hc, [cos(a) * 67, sin(a) * 67, 0]), [-sin(a), cos(a), 0], 3.6, 1.4, { tip: 1.3 }); }
  cape(b, M.wine, sk, { w: 21, flare: 1.0, len: 116, r: 7, n: 17, wind: p.wind + 6, t: d.t, torn: 0.18, back: 11, bands: [[0.84, 0.88, M.gilt], [0.9, 1.01, M.cream]] });
  b.g().cone(M.void, B([0, 10, 0]), V.add([0, 8, -4], [0, y * 0.4, -p.wind * 0.5]), 12, 27, { n: 9, amp: 0.13, ph: d.t * TAU, bands: [[0.84, 0.88, M.goldD], [0.92, 1.01, M.gilt]] }); b.cone(M.wine, B([0, 9, 1.5]), V.add([0, 14, 6], [0, y * 0.4, -p.wind * 0.4]), 9, 15, { n: 5, amp: 0.10, bands: [[0.9, 0.96, M.gilt]], k: 0.6 });
  b.g().ell(M.gilt, B([0, 34, 1]), [19, 18, 13], { ax: sk.tx }).ell(M.gilt, B([0, 16, 0]), [12, 13, 9.6], { ax: sk.tx, k: 5 }); b.g(); for (let i = 0; i < 4; i++) b.cap(M.wine, B([-9 + i, 12 + i * 7, 9 + i]), B([9 - i, 12 + i * 7, 9 + i]), 1.4);
  b.g().ball(M.rage, B([0, 38, 13]), 4.4).ring(M.gilt, B([0, 38, 13]), sk.tx[2], 5.6, 1.4); b.light(B([0, 38, 24]), '#ff5028', 28, 0.8);
  // Hermelinkragen
  b.g(); for (let i = 0; i < 12; i++) { const a = i / 12 * TAU; b.ball(M.cream, B([sin(a) * 19, 49 - cos(a) * 2, cos(a) * 11]), 5.6, { k: 3 }); } b.g(); for (let i = 0; i < 9; i++) { const a = i / 9 * TAU + 0.3; b.ball(M.coal, B([sin(a) * 23.5, 47, cos(a) * 15.4]), 1.5); }
  // zwei zusätzliche, geisterhafte Arme halten Waage und Siegel
  for (const s of [-1, 1]) { const sh = B([s * 17, 34, -3]), h = B([s * (44 + d.br), 26 + d.br * 3 + d.roar * 24 + d.str * 7, 12]), e = V.add(V.mix(sh, h, 0.5), [s * 2, -9, -6]); b.g().cap(M.gilt, sh, e, 4.4, 3.6).cap(M.bone, e, h, 3, 2.2, { k: 1 }); claw(b.g(), M.bone, h, [s * 0.3, 0.8, 0.5], 3.2);
    if (s > 0) { const o = V.add(h, [0, 13, 3]); b.g().cap(M.gilt, V.add(o, [-12, 1, 0]), V.add(o, [12, -1, 0]), 1.1).ball(M.gilt, o, 2.4); for (const q of [-1, 1]) { b.cap(M.gilt, V.add(o, [q * 12, 0, 0]), V.add(o, [q * 12, -10, 0]), 0.6).cone(M.gilt, V.add(o, [q * 12, -10, 0]), V.add(o, [q * 12, -13, 0]), 6, 3); } b.g().ball(M.goldG, V.add(o, [12, -8, 0]), 2.6); }
    else { const o = V.add(h, [0, 14, 3]); b.g().ball(M.goldG, o, 5.4 + d.br * 0.6); b.g().ring(M.gilt, o, [sin(d.t * TAU), 1, cos(d.t * TAU)], 10, 1).ring(M.gilt, o, [1, 0.4, sin(d.t * TAU)], 8, 0.9); b.light(o, '#ffc040', 30, 0.9); } }
  arm(b, sk, 'L', M.wine, M.gilt, M.bone, { r0: 6.4, r1: 5.4, r2: 5, hand: 4 }); claw(b.g(), M.bone, sk.haL, [0.1, 0.1, 1], 3.6); arm(b, sk, 'R', M.wine, M.gilt, M.bone, { r0: 6.4, r1: 5.4, r2: 5, hand: 4.6 });
  for (const s of [-1, 1]) { const S = s < 0 ? sk.shR : sk.shL; b.g().ell(M.gilt, V.add(S, sk.tilt([s * 3, 3, 0])), [11, 8, 11], { ax: sk.tx }); for (let i = 0; i < 3; i++) b.blade(M.gilt, V.add(S, sk.tilt([s * (4 + i * 4), 7 - i * 2, 0])), V.add(S, sk.tilt([s * (11 + i * 8), 24 - i * 8, -3])), sk.tx[2], 4, 1.6, { k: 1, tip: 1.6 }); }
  const F = v => V.add(sk.head, sk.hf(v)); b.g().ell(M.coal, F([0, 0, -3]), [15, 17, 14], { ax: sk.ax }); skull(b, M.gilt, F([0, 0, 1]), 14, sk.hf, M.rage, d.roar + d.str * 0.5);
  b.g().ring(M.gilt, F([0, 10, 0]), sk.hf([0, 1, 0.1]), 13.4, 2.4); for (let i = 0; i < 9; i++) { const a = i / 9 * TAU, h = i % 3 ? 11 : 20; b.g().blade(M.gilt, F([sin(a) * 13.4, 11, cos(a) * 13.4]), F([sin(a) * 17, 11 + h, cos(a) * 17]), sk.hf([cos(a), 0, -sin(a)]), 4, 1.5, { tip: 1.5 }); if (i % 3 === 0) b.g().ball(M.rage, F([sin(a) * 15.6, 13, cos(a) * 15.6]), 2.1); }
  b.light(F([0, 0, 26]), '#ff5028', 20, 0.6).mark('face', F([0, 1, 12]));
  const h = sk.haR, w = V.norm(p.wep), at = q => V.add(h, V.mul(w, q)), sd = V.norm(V.cross(w, [0.2, 0.1, 1])), n2 = V.cross(sd, w); b.g().cap(M.void, at(-40), at(34), 2, 2.2, { bands: [[0.5, 0.6, M.gilt], [0.95, 1.01, M.gilt]] }); b.g().ball(M.goldG, at(44), 6.6); b.g().ring(M.gilt, at(44), n2, 11, 1.8).ring(M.gilt, at(44), sd, 9, 1.3);
  for (const a of [0, 1, -1]) b.g().blade(M.gilt, V.add(at(44), V.add(V.mul(w, cos(a) * 11), V.mul(sd, sin(a) * 11))), V.add(at(44), V.add(V.mul(w, cos(a) * 24), V.mul(sd, sin(a) * 24))), V.cross(V.add(V.mul(w, cos(a)), V.mul(sd, sin(a))), n2), 4, 1.5, { tip: 1.4 }); b.light(at(44), '#ffc040', 46, 0.9);
}

// ---------- Hassfestung ----------
function robe(b, m, sk, d, o) { b.g().cone(m, sk.up([0, 8, 0]), [sk.hip[0], o.y ?? 3, sk.hip[2] - d.str * 5], o.r0, o.r1, { n: 8, amp: 0.12, ph: d.t * TAU, bands: o.bands }).ell(m, sk.up([0, sk.S.torso * 0.6, 0]), [o.r0 * 1.25, sk.S.torso * 0.5, o.r0], { ax: sk.tx, k: 4 }); }
function hetzer(b, d) {
  const p = hum(d, { hip: [0, -2, 0], lean: 0.12, hR: [-19, 50, 15], hL: [20, 30, 8], wep: [0, 0.15, 1] }, { twist: -0.4, lean: -0.22, headP: -0.2, hR: [-20, 58, 4], hL: [22, 62, 4], wep: [-0.1, 0.4, 1] }, { twist: 0.25, lean: 0.36, hip: [0, -5, 5], hR: [-9, 62, 22], hL: [24, 68, 10], wep: [0, 0.1, 1] });
  const sk = skeleton(p, { leg: 34, torso: 30, sh: 12, head: 12, arm: 16 }); const F = v => V.add(sk.head, sk.hf(v));
  // Banner auf dem Rücken
  const q = v => sk.up(v); b.g().cap(M.wood, q([7, 4, -9]), q([10, 74, -13]), 1.6).cap(M.wood, q([-8, 70, -13]), q([26, 70, -13]), 1.4); b.g(); for (let i = 0; i < 5; i++) { const pts = []; for (let j = 0; j <= 4; j++) pts.push(V.add(q([-5 + i * 7, 69, -13]), [sin(d.t * TAU + j + i * 0.7) * 1.4, -j * (8 + (i % 2) * 1.6), -j * 1.4 + sin(d.t * TAU + i) * j * 0.6])); b.chain(M.blood, pts, 4.2, 3.2, { k: 4 }); }
  b.g().ring(M.rageD, q([9, 53, -9]), sk.tilt([0, 0, 1]), 6, 1.3).cap(M.rageD, q([9, 60, -9]), q([9, 46, -9]), 1.1);
  cape(b, M.coal, sk, { w: 10, len: 54, r: 4, wind: p.wind + 3, t: d.t, torn: 0.35 }); boot(b.g(), M.coal, sk.anR, p.toeR, 1.2); boot(b, M.coal, sk.anL, p.toeL, 1.2);
  robe(b, M.blood, sk, d, { r0: 8.5, r1: 16, bands: [[0.86, 0.9, M.rageD]] }); b.g(); for (const s of [-1, 1]) b.cap(M.brass, sk.up([s * 8, 27, 4]), sk.up([-s * 6, 8, 9]), 1.5);
  for (const s of ['L', 'R']) { const h = arm(b, sk, s, M.blood, M.blood, M.coal, { r0: 5, r1: 4.6, r2: 4.6, hand: 3.6 }); b.g().cone(M.blood, V.mix(s === 'R' ? sk.elR : sk.elL, h, 0.2), V.add(V.mix(s === 'R' ? sk.elR : sk.elL, h, 0.9), [0, -1.5, 0]), 4, 7.4); } claw(b.g(), M.coal, sk.haL, [0, 1, 0.3], 3);
  // Rabenmaske
  b.g().ell(M.coal, F([0, 1, -1]), [13, 13.6, 12.6], { ax: sk.ax }).chain(M.coal, [F([0, 10, -5]), F([0, 15, -13])], 7, 2, { k: 3 }).ring(M.coal, sk.up([0, 28, 0]), sk.tx[1], 8, 4, { k: 3 }); b.g().ell(M.bone, F([0, -1, 6]), [8.6, 9.4, 7.6], { ax: sk.ax }).chain(M.bone, [F([0, -2, 11]), F([0, -4, 19]), F([0, -9, 25])], 5, 1, { k: 3 });
  b.g(); for (const s of [-1, 1]) b.ell(M.rage, F([s * 4.4, 2, 12.4]), [2.6, 1.9, 1.8], { ax: sk.ax }); b.light(F([0, 0, 20]), '#ff4020', 18, 0.7); for (const s of [-1, 1]) for (let i = 0; i < 3; i++) b.g().cap(M.coal, F([s * 9, 9 - i * 5, -2]), F([s * (18 - i), 19 - i * 8, -9]), 2.6, 0.7);
  // Flüstertrichter
  const h = sk.haR, w = V.norm(p.wep), at = f => V.add(h, V.mul(w, f)); b.g().cone(M.brass, at(-6), at(15), 2.4, 10, { pow: 1.8, bands: [[0.93, 1.01, M.gilt]] }); b.g().ell(M.rage, at(14.6), [7, 7, 2.4], { ax: [V.norm(V.cross(w, [0, 1, 0.1])), V.norm(V.cross(V.cross(w, [0, 1, 0.1]), w)), w] }); b.light(at(24), '#ff4020', 24 + d.str * 24, 0.9);
  if (d.str > 0.05) for (let i = 1; i <= 3; i++) b.g().ring(M.rageD, at(16 + i * 8 * d.str), w, 7 + i * 4, 0.9);
}
function wut(b, d) {
  const y = 22 + d.br * 2.5 - d.fall * 18, fw = d.str * 16 - d.wind * 8 - d.rec * 8, z = 1 - d.fall * 0.5; const c = [0, y + 36 * z, fw]; const fl = M.rage;
  b.g(); for (let i = 0; i < 7; i++) { const f = i / 6; b.ball(M.blood, [sin(d.t * TAU + f * 5) * 5 * f, lerp(c[1], y - 16, f), fw * (1 - f) - f * f * 12], lerp(14, 3, f) * z, { k: 5 }); }
  for (let i = 0; i < 13; i++) { const f = (d.t * 2 + i * 0.37) % 1, a = i * 2.4; const r = 14 * (1 - f * 0.6); b.g().cap(f < 0.55 ? M.rageD : M.blood, [sin(a) * r, c[1] - 22 + f * 46, cos(a) * r * 0.8 - 4 + fw], [sin(a) * r * 0.8, c[1] - 10 + f * 58, cos(a) * r * 0.5 - 9 + fw], 4.6 * (1 - f), 0.6); }
  b.g(); for (let i = 0; i < 4; i++) b.cap(M.bone, [-11 + i, c[1] - 1 - i * 5, 10 + fw - i], [11 - i, c[1] - 1 - i * 5, 10 + fw - i], 1.6); b.ball(fl, [0, c[1] - 7, 8 + fw], 5.6);
  const f = rotX(-d.wind * 0.5 + d.str * 0.15 + d.fall * 0.6), hd = V.add(c, [0, 20 * z, 7]); skull(b, M.bone, hd, 14 * z, f, fl, 0.5 + d.str * 1.6 + d.wind); b.ball(fl, V.add(hd, f([0, -8, 4])), 3.4);
  for (const s of [-1, 1]) { horn(b.g(), M.coal, [V.add(hd, f([s * 9, 7, 0])), V.add(hd, f([s * 20, 12, -3])), V.add(hd, f([s * 22, 24, 3]))], 4.4); const sh = V.add(c, [s * 13, 4, 0]), h = V.add(c, V.mix(V.mix([s * 27, -8 + d.br * 3, 16], [s * 25, 32, -8], d.wind), [s * 10, -4, 36], d.str)), e = V.add(V.mix(sh, h, 0.5), [s * 6, -4, -5]); b.g().cap(M.blood, sh, e, 6, 4).cap(M.blood, e, h, 4, 3.4, { k: 2, bands: [[0.4, 0.55, M.rageD]] }); claw(b.g(), M.coal, h, [0, -0.3 + d.wind, 1], 4); }
  b.g(); for (let i = 0; i < 6; i++) { const q = (d.t * 2 + i / 6) % 1; b.cap(q < 0.5 ? fl : M.rageD, V.add(hd, [sin(i * 2.6) * 9, 8 + q * 12, -5]), V.add(hd, [sin(i * 2.6) * 7, 18 + q * 20, -10]), 4.4 * (1 - q), 0.6); }
  b.light(V.add(c, [0, 0, 18]), '#ff4a1c', 44, 0.9);
}
function schlaeger(b, d) {
  const p = hum(d, { hip: [0, -5, -2], lean: 0.30, fR: [-10, 0, -7], fL: [10, 0, 7], hR: [-25, 24, 14], hL: [25, 26, 14] }, { twist: -0.2, lean: -0.22, headP: -0.2, hR: [-12, 88, -4], hL: [12, 88, -4] }, { lean: 0.85, hip: [0, -12, 6], hR: [-9, 19, 34], hL: [9, 19, 34] });
  const sk = skeleton(p, { leg: 34, torso: 42, sh: 23, head: 12, arm: 25, hipw: 11, neck: -2 }); const F = v => V.add(sk.head, sk.hf(v)), B = sk.up;
  for (const s of ['R', 'L']) leg(b, sk, s, M.leather, M.hide, M.iron, { r0: 9.5, r1: 8, r2: 7.6, size: 2.1, bands: [[0.4, 0.95, M.iron]] });
  b.g().cone(M.leather, B([0, 6, 0]), B([0, -13, 0]), 15, 20, { n: 8, amp: 0.13 }).ring(M.iron, B([0, 5, 0]), sk.tx[1], 15.4, 2.6); skull(b, M.bone, B([0, 4, 17]), 6, sk.tilt, M.rageD);
  b.g().ell(M.hide, B([0, 28, 0]), [25, 19, 17], { ax: sk.tx }).ell(M.hide, B([0, 13, 1]), [16.5, 13, 13], { ax: sk.tx, k: 7 }).ell(M.hide, B([-10, 30, 11]), [11, 9, 7], { ax: sk.tx, k: 3 }).ell(M.hide, B([10, 30, 11]), [11, 9, 7], { ax: sk.tx, k: 3 });
  // Ketten und Hassrunen
  b.g(); for (let i = 0; i < 9; i++) { const f = i / 8; b.ring(M.iron, B([lerp(-20, 14, f), lerp(41, 8, f), 14 + sin(f * 3.1) * 7]), sk.tilt(i % 2 ? [0.6, 0.8, 0] : [0, 0, 1]), 3, 1.1); } b.g(); for (const [x, y0, x1, y1] of [[6, 38, 12, 31], [12, 31, 6, 26], [6, 26, 13, 21]]) b.cap(M.rageD, B([x, y0, 18]), B([x1, y1, 18.4 - (31 - y1) * 0.12]), 1.2);
  b.light(B([10, 30, 28]), '#ff3a18', 22, 0.6);
  for (const s of ['L', 'R']) { const g = s === 'R' ? -1 : 1, e = s === 'R' ? sk.elR : sk.elL, h = arm(b, sk, s, M.hide, M.hide, M.stone, { r0: 10.5, r1: 8.4, r2: 9, hand: 10, bands: [[0.35, 0.9, M.iron]] }); const S = s === 'R' ? sk.shR : sk.shL; b.g().box(M.stone, V.add(h, V.mul(V.norm(V.sub(h, e)), 4)), [11, 10, 11], { rd: 4 }); b.g().ball(M.rageD, V.add(h, [g * 2, 0, 14]), 2.8).ball(M.rageD, V.add(h, [g * 11, 2, 5]), 2.2); b.light(V.add(h, [0, 0, 18]), '#ff3a18', 18, 0.7);
    b.g().ell(M.iron, V.add(S, sk.tilt([g * 4, 4, 0])), [13, 10, 13], { ax: sk.tx }); for (let i = -1; i <= 1; i++) horn(b.g(), M.bone, [V.add(S, sk.tilt([g * 7, 11, i * 7])), V.add(S, sk.tilt([g * 12, 22, i * 9]))], 3.4); }
  b.g().ell(M.iron, F([0, 0, 2]), [11, 12, 11.6], { ax: sk.ax }).ell(M.hide, F([0, -7, 6]), [9, 6, 8], { ax: sk.ax, k: 2 }); b.g().box(M.hole, F([0, 1, 11]), [8, 1.8, 3], { ax: sk.ax }); b.g(); for (const s of [-1, 1]) { b.ball(M.rage, F([s * 4, 1, 12.6]), 1.7); b.cap(M.bone, F([s * 5, -9, 12]), F([s * 6, -2, 15]), 1.8, 0.5); }
  for (const s of [-1, 1]) horn(b.g(), M.bone, [F([s * 9, 6, 0]), F([s * 20, 9, 2]), F([s * 25, 18, 9]), F([s * 22, 25, 15])], 5); b.light(F([0, 0, 20]), '#ff3a18', 15, 0.7);
}
function prediger(b, d) {
  const p = hum(d, { hip: [0, 0, 0], lean: 0.05, hR: [-17, 54, 16], hL: [15, 40, 17], wep: [0, 1, 0] }, { lean: -0.2, headP: -0.2, hR: [-24, 82, 2], hL: [16, 56, 18] }, { twist: 0.2, lean: 0.28, hip: [0, -3, 5], hR: [-7, 60, 32], hL: [19, 44, 14] });
  const sk = skeleton(p, { leg: 40, torso: 34, sh: 12, head: 11.5, arm: 17.5, neck: 3 }); const F = v => V.add(sk.head, sk.hf(v));
  cape(b, M.blood, sk, { w: 12, flare: 0.7, len: 68, r: 4.6, n: 8, wind: p.wind + 3, t: d.t, torn: 0.3, bands: [[0.9, 0.94, M.gilt]] }); robe(b, M.coal, sk, d, { r0: 8.5, r1: 17.5, bands: [[0.84, 0.88, M.gilt], [0.92, 0.95, M.rageD]] });
  b.g().cap(M.blood, sk.up([0, 27, 7]), [sk.hip[0], 9, sk.hip[2] + 16], 4, 5.4); b.g(); for (let i = 0; i < 4; i++) { const c = V.mix(sk.up([0, 20, 11]), [sk.hip[0], 14, sk.hip[2] + 20], i / 3.2); b.cap(M.rageD, V.add(c, [-2.4, 2.4, 0]), V.add(c, [2.4, 0, 0]), 0.8).cap(M.rageD, V.add(c, [2.4, 0, 0]), V.add(c, [-2.4, -2.4, 0]), 0.8); }
  for (const s of ['L', 'R']) { const e = s === 'R' ? sk.elR : sk.elL, h = arm(b, sk, s, M.coal, M.coal, M.bone, { r0: 5, r1: 4.6, r2: 4, hand: 3 }); b.g().cone(M.coal, V.mix(e, h, 0.1), V.add(V.mix(e, h, 0.9), [0, -2.5, 0]), 4, 9, { bands: [[0.86, 0.96, M.gilt]] }); } claw(b.g(), M.bone, sk.haR, [0, 0.5, 1], 2.8);
  // tiefe Kutte, ein einziges Auge, eiserner Dornenkranz
  b.g().ell(M.coal, F([0, 1.5, -2]), [13, 14.5, 13], { ax: sk.ax }).chain(M.coal, [F([0, 11, -6]), F([0, 12, -17])], 7.4, 2.4, { k: 4 }).cone(M.blood, F([0, -8, -1]), F([0, -17, -1]), 10, 17, { k: 2, bands: [[0.82, 1.01, M.gilt]] }).ell(M.hole, F([0, -0.5, 12]), [9, 11, 11], { ax: sk.ax, neg: 1, paint: 1 });
  b.g().ell(M.bone, F([0, -0.5, 4]), [7.4, 10, 6], { ax: sk.ax }); b.g().ell(M.hole, F([0, 1.6, 9]), [4.6, 3.4, 1.8], { ax: sk.ax }).ball(M.rage, F([0, 1.6, 10.2]), 2.6); b.light(F([0, 0, 22]), '#ff3018', 24, 0.9);
  b.g().ring(M.iron, F([0, 8, -2]), sk.hf([0, 1, 0.16]), 14.4, 1.9); for (let i = 0; i < 9; i++) { const a = i / 9 * TAU, q = i % 3 ? 11 : 19; b.g().cap(M.iron, F([sin(a) * 14.4, 8, cos(a) * 14.4 - 2]), F([sin(a + 0.25) * 19, 8 + q, cos(a + 0.25) * 19 - 4]), 2, 0.5); }
  // offenes Buch und schwebende Flammenrunen
  const k = V.add(sk.haL, [0, 5, 4]); for (const s of [-1, 1]) { const ax = [V.norm([1, s * 0.35, 0]), V.norm([-s * 0.35, 1, 0.5]), V.norm([0, -0.45, 1])]; b.g().box(M.blood, V.add(k, [s * 7, 0, 0]), [8, 1.2, 9], { ax }); b.box(M.paper, V.add(k, [s * 7, 1.6, 0.6]), [7, 1.2, 8], { ax }); b.g(); for (let i = -1; i <= 1; i++) b.cap(M.rageD, V.add(k, [s * 3.6, 2.2 + i * 1.2, -i * 4 + 2]), V.add(k, [s * 11, 4.8 + i * 1.2, -i * 4 + 2]), 0.7); } b.light(V.add(k, [0, 9, 3]), '#ff4a20', 28, 0.9);
  b.g(); for (let i = 0; i < 5; i++) { const a = d.t * TAU + i / 5 * TAU, r = 22 + d.str * 5; const o = V.add(sk.haR, [cos(a) * r * 0.45, 9 + sin(a) * 8 + d.wind * 3, sin(a) * 5 + 4]); b.cap(M.rage, o, V.add(o, [0, 5, -1]), 1.9, 0.4); }
}
function spalter(b, d) {
  const p = hum(d, { hip: [0, -5, -2], lean: 0.14, fR: [-10, 0, -8], fL: [10, 0, 8], hR: [-27, 38, 12], hL: [26, 36, 14], wep: [-0.62, 0.42, 0.75] }, { twist: -0.5, lean: -0.15, hip: [0, -4, -6], hR: [-20, 80, -8], hL: [20, 78, -6], wep: [-0.2, 0.9, -0.6] }, { twist: 0.2, lean: 0.55, hip: [0, -11, 8], fL: [10, 0, 16], hR: [-14, 30, 32], hL: [14, 30, 32], wep: [0.05, -0.3, 1], wind: 10 }, { lean: -0.28, headP: -0.35, hR: [-36, 62, 2], hL: [36, 62, 2], wep: [-0.5, 0.8, 0.2] });
  const sk = skeleton(p, { leg: 66, torso: 58, sh: 29, head: 16, arm: 35, hipw: 13, neck: 4 }); const B = sk.up; const gap = 3 + d.br * 0.8 + d.roar * 6 + d.str * 2 + d.fall * 7;
  const off = s => sk.tilt([s * gap, 0, 0]); const m = { '-1': [M.coal, M.iron, M.blood, M.rageD], 1: [M.bone, M.porcelain, M.cream, M.rageD] };
  cape(b, M.blood, sk, { w: 24, flare: 0.8, len: 118, r: 6.6, n: 17, wind: p.wind + 7, t: d.t, torn: 0.38, back: 15, bands: [[0.93, 0.97, M.rageD]] });
  // zwei Hälften, dazwischen klafft die Glut
  for (const s of [-1, 1]) {
    const [bd, ar, cl, gl] = m[s], S = s < 0 ? 'R' : 'L', o = off(s), A = v => V.add(B(v), o); const cut = V.add(B([-s * 60, 30, 0]), o); const neg = { neg: 1, paint: 1, ax: sk.tx, rd: 0.1 };
    leg(b, sk, S, bd, ar, ar, { r0: 10.5, r1: 9, r2: 8, size: 2.3, bands: [[0.45, 0.5, gl]] }); const kn = s < 0 ? sk.knR : sk.knL; b.g().ell(ar, V.add(kn, [0, 2, 6]), [7.4, 9, 6]); horn(b, ar, [V.add(kn, [0, 6, 10]), V.add(kn, [0, 15, 15])], 3.4);
    b.g().cone(cl, A([s * 7, 8, 0]), A([s * 13, -30, -d.str * 6]), 13, 16, { n: 6, amp: 0.16, bands: [[0.9, 1.01, gl]] });
    b.g().ell(ar, A([s * 4, 38, 2]), [26, 22, 18], { ax: sk.tx }).ell(ar, A([s * 2, 16, 0]), [17, 16, 13.5], { ax: sk.tx, k: 6 }).box(M.rageD, cut, [60, 70, 40], neg);
    b.g(); for (let i = 0; i < 3; i++) b.cap(gl, A([s * 5, 46 - i * 9, 19 - i * 1.6]), A([s * 19, 50 - i * 10, 14.5 - i * 2]), 1.3);
    const h = arm(b, sk, S, bd, ar, bd, { r0: 9.4, r1: 8, r2: 8.4, hand: 7, bands: [[0.3, 0.36, gl], [0.84, 1.01, s < 0 ? M.brass : M.gilt]] }); const sh = V.add(s < 0 ? sk.shR : sk.shL, o);
    b.g().ell(ar, V.add(sh, sk.tilt([s * 4, 5, 0])), [16, 13, 16], { ax: sk.tx }); for (let i = 0; i < 3; i++) horn(b.g(), ar, [V.add(sh, sk.tilt([s * (5 + i * 5), 13 - i * 4, -2])), V.add(sh, sk.tilt([s * (15 + i * 9), 27 - i * 9, -4])), V.add(sh, sk.tilt([s * (17 + i * 11), 42 - i * 13, -2]))], 5.4 - i);
    const w = V.norm([s < 0 ? p.wep[0] : -p.wep[0], p.wep[1], p.wep[2]]), at = f => V.add(h, V.mul(w, f)), sd = V.norm(V.cross(w, [1, 0.15, 0])); b.g().cap(M.leather, at(-11), at(9), 2.6).ball(gl, at(-13), 3.4).cap(ar, V.add(at(9), V.mul(sd, -12)), V.add(at(9), V.mul(sd, 12)), 2.8); b.g().blade(ar, at(9), at(82), sd, 7.4, 2.2, { tip: 4.5 }); b.g().blade(M.rageD, at(12), at(72), sd, 2.4, 3, { tip: 4 }); b.light(at(42), '#ff3a18', 30, 0.55);
    // halber Kopf
    const fo = V.add(sk.head, V.mul(o, 0.8)), F = v => V.add(fo, sk.hf(v)), hx = { ax: sk.ax }; b.g().ell(ar, F([0, 0, 0]), [15, 17, 16], hx).ell(ar, F([0, -11 - d.roar * 3, 5]), [11, 7, 11], { ...hx, k: 3 }).box(M.rageD, F([-s * 40, 0, 0]), [40, 40, 40], { ...neg, ax: sk.ax });
    b.g().ell(M.rage, F([s * 6.4, 1.4, 14.4]), [4, 1.9, 2.4], { ax: [sk.hf(V.norm([1, s * 0.4, 0])), sk.hf(V.norm([-s * 0.4, 1, 0])), sk.ax[2]] }); b.g(); for (let i = 0; i < 3; i++) b.cap(M.bone, F([s * (2.4 + i * 3), -7, 15 - i]), F([s * (2.4 + i * 3), -12, 15 - i]), 1.2, 0.5);
    horn(b.g(), bd, [F([s * 12, 9, -1]), F([s * 27, 16, -5]), F([s * 33, 33, -1]), F([s * 27, 47, 7])], 6.4); b.light(F([s * 6, 0, 26]), '#ff3a18', 18, 0.6);
  }
  b.g().cap(M.rage, B([0, 6, 0]), B([0, 56, 0]), 2.6 + gap * 0.4, 3.4 + gap * 0.4).ball(M.rage, B([0, 38, 5]), 6 + gap * 0.5).cap(M.rage, sk.neck, V.add(sk.head, sk.hf([0, 12, 0])), 3, 2.4); b.light(B([0, 38, 30]), '#ff4a1c', 52, 1).light(V.add(sk.head, sk.hf([0, 0, 24])), '#ff4a1c', 26, 0.7).mark('face', V.add(sk.head, sk.hf([0, 1.4, 14])));
  b.g(); for (let i = 0; i < 7; i++) { const f = (d.t + i / 7) % 1; b.ball(i % 2 ? M.rage : M.rageD, B([sin(i * 3 + f * 3) * (5 + gap), 6 + f * 88, 16 - f * 5]), 1.5 * (1 - f) + 0.6); }
}

// ---------- Leere ----------
function hohl(b, d) {
  const p = hum(d, { hip: [0, -4, -2], lean: 0.16, fR: [-8, 0, -8], fL: [8, 0, 6], hR: [-20, 38, 10], hL: [18, 32, 12], wep: [-0.2, -0.35, 1] }, { twist: -0.7, lean: 0, hR: [-20, 74, -10], hL: [16, 50, 16], wep: [-0.3, 0.8, -0.7] }, { twist: 0.6, lean: 0.42, hip: [0, -8, 8], fL: [8, 0, 17], hR: [6, 34, 28], hL: [22, 38, -6], wep: [0.5, -0.3, 1] });
  const sk = skeleton(p, { leg: 39, torso: 34, sh: 16, head: 11, arm: 19, hipw: 8, neck: 5 }); const B = sk.up, F = v => V.add(sk.head, sk.hf(v));
  cape(b, M.void, sk, { w: 13, flare: 0.6, len: 60, r: 4.4, n: 7, wind: p.wind + 5, t: d.t, torn: 0.5, back: 8 });
  for (const s of ['R', 'L']) leg(b, sk, s, M.hole, M.steel, M.steel, { r0: 5.4, r1: 5.4, r2: 5, size: 1.4, bands: [[0.4, 0.46, M.vioD]] });
  b.g().cone(M.steel, B([0, 7, 0]), B([0, -10, 0]), 9, 14, { n: 8, amp: 0.1 }).ell(M.steel, B([0, 21, 0]), [16, 14, 11], { ax: sk.tx, k: 2 }).cap(M.hole, B([0, 20, 30]), B([0, 20, -30]), 8, 8, { neg: 1, paint: 1 });
  b.g().ring(M.vio, B([0, 20, 10]), sk.tx[2], 8.6, 1.3).ring(M.vioD, B([0, 20, -9]), sk.tx[2], 8, 1); b.g(); for (let i = 0; i < 5; i++) { const a = d.t * TAU + i / 5 * TAU; b.ball(M.vio, B([cos(a) * 4.6, 20 + sin(a) * 4.6, 3]), 1.1); } b.light(B([0, 20, 20]), '#9850ff', 30, 0.9);
  arm(b, sk, 'L', M.hole, M.steel, M.steel, { r0: 4.4, r1: 5, r2: 5.2, hand: 4 }); arm(b, sk, 'R', M.hole, M.steel, M.steel, { r0: 4.4, r1: 5, r2: 5.2, hand: 4 }); for (const s of [-1, 1]) { const S = s < 0 ? sk.shR : sk.shL; b.g().ell(M.steel, V.add(S, sk.tilt([s * 3, 2, 0])), [9, 7.4, 9], { ax: sk.tx }); horn(b, M.steel, [V.add(S, sk.tilt([s * 7, 7, 0])), V.add(S, sk.tilt([s * 13, 17, -2]))], 3); }
  // kein Kopf: schwebender, geborstener Helm über violetter Flamme
  b.g().ring(M.steel, sk.neck, sk.tx[1], 6.4, 2.2); b.g(); for (let i = 0; i < 6; i++) { const f = (d.t * 2 + i / 6) % 1; b.cap(f < 0.5 ? M.vio : M.vioD, V.add(sk.neck, [sin(i * 2.4) * 3, f * 16, 0]), V.add(sk.neck, [sin(i * 2.4 + f * 3) * 4, 8 + f * 24, -3]), 5 * (1 - f), 0.6); }
  const up = 6 + sin(d.t * TAU) * 1.5 - d.fall * 8; b.g().ell(M.steel, F([0, up, 0]), [11.4, 12, 12], { ax: sk.ax }).ell(M.hole, F([0, up - 7, 7]), [8, 10, 9], { ax: sk.ax, neg: 1, paint: 1 }).box(M.hole, F([7, up + 9, 5]), [2, 9, 9], { ax: [sk.hf(rotZ(0.5)([1, 0, 0])), sk.hf(rotZ(0.5)([0, 1, 0])), sk.ax[2]], neg: 1, paint: 1 }); for (const s of [-1, 1]) horn(b.g(), M.steel, [F([s * 9, up + 6, -2]), F([s * 17, up + 13, -5]), F([s * 17, up + 24, -8])], 3.4); b.g(); for (const s of [-1, 1]) b.ell(M.vio, F([s * 4, up - 1, 6]), [2, 1.3, 1.6], { ax: sk.ax }); b.light(F([0, 0, 16]), '#9850ff', 20, 0.8);
  const h = sk.haR, w = V.norm(p.wep), at = f => V.add(h, V.mul(w, f)), sd = V.norm(V.cross(w, [1, 0.1, 0])); b.g().cap(M.leather, at(-9), at(5), 1.7).cap(M.steel, V.add(at(5), V.mul(sd, -8)), V.add(at(5), V.mul(sd, 8)), 1.9); b.g().blade(M.steel, at(5), at(54), sd, 5.4, 1.7, { tip: 4 }); b.g().blade(M.vioD, at(8), at(46), sd, 1.5, 2.2, { tip: 4 }); b.light(at(28), '#9850ff', 22, 0.5);
}
function schemen(b, d) {
  const y = 16 + d.br * 2.6 - d.fall * 14, fw = d.str * 14 - d.wind * 7 - d.rec * 9, z = 1 - d.fall * 0.5, c = v => [v[0], y + v[1] * z, v[2] + fw];
  b.g().chain(M.shade, [c([0, 72, 0]), c([0, 54, -2]), c([0, 38, -3]), c([0, 20, -7])], 8, 9.5, { k: 5 }); rags(b, M.shade, c([0, 44, -3]), 7, 52 * z, 10, d.t, { r0: 4.4, r1: 0.9, flare: 0.9, back: 20, k: 3 });
  b.g(); for (let i = 0; i < 4; i++) for (const s of [-1, 1]) b.cap(M.void, c([s * 1.5, 63 - i * 6, 8.6]), c([s * 8, 60 - i * 6, 5]), 1.1);
  const f = rotZ(0.16 + d.br * 0.05), hd = c([1, 88, 5 - d.wind * 3]), F = v => V.add(hd, V.mul(f(v), z)), ax = [f([1, 0, 0]), f([0, 1, 0]), [0, 0, 1]];
  b.g().ell(M.shade, F([0, 0, 0]), [10, 14, 11], { ax }).ell(M.hole, F([0, -7 - d.str * 2, 11]), [3.4, 3 + d.str * 6 + d.wind * 3 + d.rec * 2, 5], { ax, neg: 1, paint: 1 }); b.g(); for (const s of [-1, 1]) b.ell(M.pale, F([s * 4.3, 2, 9.6]), [2.2, 3, 1.8], { ax }); b.light(F([0, 0, 18]), '#a8c8ff', 24, 0.7);
  // Schleier und langes Haar
  for (let i = 0; i < 9; i++) { const a = -1.8 + i / 8 * 3.6; const pts = []; for (let j = 0; j <= 4; j++) { const q = j / 4; pts.push(V.add(F([sin(a) * 9.5, 9 - q * 4, -cos(a) * 8]), [sin(a) * 6 * q + sin(d.t * TAU - q * 3 + i) * 2 * q, -44 * q * z, -(6 + d.str * 12) * q])); } b.g().chain(M.void, pts, 3.6, 0.8); } b.g().ell(M.void, F([0, 5, -3]), [11, 11, 10.6], { ax });
  // überlange Arme, die nach Wärme greifen
  for (const s of [-1, 1]) { const sh = c([s * 9, 68, 0]), h = V.mix(V.mix(c([s * 22, 22 + d.br * 3 * s, 18]), c([s * 33, 84, 0]), d.wind), c([s * 9, 54, 42]), d.str), e = V.add(V.mix(sh, h, 0.48), [s * 9, -5, -6]); b.g().cap(M.shade, sh, e, 3.6, 2.8).cap(M.shade, e, h, 2.8, 2.2, { k: 2 }); claw(b.g(), M.shade, h, [0, -0.7 + d.wind + d.str * 0.6, 1], 3, 0.7); }
  b.g(); for (let i = 0; i < 6; i++) { const q = (d.t + i / 6) % 1; b.ball(M.pale, c([sin(i * 2.2) * 25, 18 + q * 74, cos(i * 2.2) * 9]), 1.3 * sin(q * Math.PI) + 0.2); }
}
function namenlos(b, d) {
  const p = hum(d, { hip: [0, -2, 0], lean: 0.10, hR: [-23, 36, 13], hL: [23, 36, 13] }, { twist: -0.3, lean: -0.18, hR: [-27, 80, 0], hL: [25, 50, 16] }, { twist: 0.35, lean: 0.45, hip: [0, -6, 6], hR: [-7, 34, 36], hL: [24, 40, 8] });
  const sk = skeleton(p, { leg: 44, torso: 44, sh: 20, head: 14, arm: 25, hipw: 9, neck: 2 }); const B = sk.up, F = v => V.add(sk.head, sk.hf(v));
  b.g().cone(M.stone, B([0, 10, 0]), [sk.hip[0], 3, sk.hip[2] - d.str * 4], 14, 27, { n: 11, amp: 0.13, ph: 0.4 }).ell(M.stone, B([0, 28, 0]), [21, 19, 15], { ax: sk.tx, k: 5 }); b.g().cone(M.void, B([0, 41, -2]), B([0, 14, -4]), 14, 26, { n: 9, amp: 0.13, bands: [[0.88, 0.94, M.vioD]] });
  // ausgelöschte Namensreihen auf der Brust
  b.g(); for (let i = 0; i < 4; i++) { const yy = 8 - i * 9; b.cap(M.vioD, B([-7, yy, 18 + i * 2.4]), B([5 - (i % 2) * 6, yy, 18 + i * 2.4]), 1); }
  for (const s of ['L', 'R']) { const e = s === 'R' ? sk.elR : sk.elL, h = arm(b, sk, s, M.void, M.stone, M.stone, { r0: 8, r1: 7, r2: 7, hand: 6 }); b.g().cone(M.void, V.mix(e, h, 0), V.add(V.mix(e, h, 0.8), [0, -3, 0]), 7, 12, { n: 5, amp: 0.1 }); claw(b.g(), M.stone, h, [0, -0.4 + d.wind, 1], 5.6); }
  // Kapuze mit leerer Maske, ein Riss läuft hindurch
  b.g().ell(M.void, F([0, 2, -3]), [17, 19, 16], { ax: sk.ax }).chain(M.void, [F([0, 15, -8]), F([0, 20, -18])], 9, 2.4, { k: 4 }).ell(M.hole, F([0, 0, 13]), [12, 15, 11], { ax: sk.ax, neg: 1, paint: 1 }); b.g().ell(M.porcelain, F([0, 0, 5]), [9.6, 13, 6.6], { ax: sk.ax }); b.g(); for (const [x, y, x1, y1] of [[3, 13, 1, 6], [1, 6, 4, 2], [4, 2, 1, -4], [1, -4, 3, -11]]) b.cap(M.vio, F([x, y, 11.2 - Math.abs(y) * 0.16]), F([x1, y1, 11.2 - Math.abs(y1) * 0.16]), 0.9); b.light(F([0, 0, 22]), '#9850ff', 20, 0.6);
  // schwebende Maskensplitter und Runensteine
  for (let i = 0; i < 6; i++) { const a = i / 6 * TAU + d.t * TAU / 6, r = 37 - d.wind * 7 + d.str * 6 + d.rec * 6; const o = [cos(a) * r, 78 + sin(a * 2 + d.t * TAU) * 5 + (i % 2) * 17 - d.fall * 60, sin(a) * r * 0.7]; if (i % 2) b.g().ell(M.porcelain, o, [5.4, 7.4, 2.6], { ax: [rotY(-a)([1, 0, 0]), [0, 1, 0], rotY(-a)([0, 0, 1])] }); else b.g().box(M.stone, o, [4.6, 8.6, 3.4], { rd: 1.6, ax: [rotZ(0.3)([1, 0, 0]), rotZ(0.3)([0, 1, 0]), [0, 0, 1]] }).cap(M.vio, V.add(o, [1, 4, 3.4]), V.add(o, [-1, -4, 3.4]), 0.9); }
}
function stille(b, d) {
  const y = 62 + d.br * 3 + d.roar * 12 + d.wind * 7 - d.str * 10 - d.fall * 48, fw = d.str * 14 - d.wind * 8 - d.rec * 8; const c = [0, y, fw];
  // acht Beine aus Schwärze
  for (let i = 0; i < 8; i++) { const s = i < 4 ? -1 : 1, j = i % 4, a = [0.42, 1.12, 1.9, 2.6][j]; const st = j === 0 ? d.str * 1 + d.roar * 1.1 + d.wind * 1.2 : 0; const r = 82 - (j % 2) * 7 + d.fall * 14; const tap = Math.max(sin(d.t * TAU + i * 1.7), 0) * 2.5;
    const ft = [s * sin(a) * r, 1 + tap + st * 52 * (1 - d.str * 0.75), cos(a) * r * 0.62 + st * 24 + fw * 0.3], hp = V.add(c, [s * sin(a) * 15, -3, cos(a) * 16 - 7]), kn = V.add(V.mix(hp, ft, 0.44), [s * sin(a) * 7, 47 - d.fall * 22 + (j % 2) * 7, 0]), an = V.add(V.mix(kn, ft, 0.62), [s * sin(a) * 6, 5, cos(a) * 4]);
    b.g().cap(M.void, hp, kn, 6, 4.2).ball(M.void, kn, 5, { k: 2 }).cap(M.void, kn, an, 4, 3, { k: 1.5, bands: [[0.45, 0.52, M.vioD]] }).cap(M.porcelain, an, ft, 2.8, 0.6, { k: 1 }); horn(b, M.void, [kn, V.add(kn, [s * sin(a) * 5, 11, 0])], 2.6); }
  b.g().ell(M.void, V.add(c, [0, 2, -28]), [27, 25, 32]).ell(M.void, c, [19, 15, 19], { k: 8 }); b.g(); for (let i = 0; i < 6; i++) { const a = -1.1 + i * 0.44; b.ell(i % 2 ? M.vioD : M.vio, V.add(c, [sin(a) * 24, 14 + cos(a * 1.4) * 9, -24 + cos(a) * 7]), [2, 3.2, 2]); }
  // Neumond als Heiligenschein
  const T = v => V.add(c, rotX(-d.roar * 0.18 + d.str * 0.32 - d.rec * 0.3 + d.fall * 0.8)(v)), hc = T([0, 84, -15]); b.g().ring(M.porcelain, hc, [0, 0, 1], 33, 2.4); for (let i = 0; i < 24; i++) { const a = i / 24 * TAU; if (i % 2 === 0) b.g().blade(M.porcelain, V.add(hc, [cos(a) * 35, sin(a) * 35, 0]), V.add(hc, [cos(a) * (i % 6 ? 43 : 52), sin(a) * (i % 6 ? 43 : 52), 0]), [-sin(a), cos(a), 0], 2.8, 1.1, { tip: 1.4 }); } b.g().ring(M.vio, V.add(hc, [0, 0, -2]), [0, 0, 1], 28, 1.3); b.light(V.add(hc, [0, 0, 8]), '#9850ff', 42, 0.5);
  // verschleierter Oberkörper
  b.g().chain(M.porcelain, [T([0, 4, 5]), T([0, 22, 6]), T([0, 42, 4]), T([0, 55, 3])], 9.5, 12.5, { k: 5 }).cone(M.void, T([0, 22, 6]), T([0, -6, 10]), 9.6, 25, { n: 9, amp: 0.15, ph: d.t * TAU, k: 2, bands: [[0.9, 0.96, M.vioD]] }); b.g(); for (let i = 0; i < 4; i++) for (const s of [-1, 1]) b.cap(M.void, T([s * 1.5, 50 - i * 6.4, 16.4 - i]), T([s * 11, 53 - i * 7, 10]), 1.7); b.g().ball(M.vio, T([0, 43, 16.6]), 3.6); b.light(T([0, 43, 28]), '#9850ff', 28, 0.9);
  // zwei Armpaare
  for (const s of [-1, 1]) for (const k of [0, 1]) { const sh = T([s * 13, 54 - k * 13, 3]); let h = k ? T([s * 14, 27 + d.br * 1.5, 24]) : V.mix(T([s * 37, 48 + d.br * 3, 17]), T([s * 42, 100, 4]), Math.max(d.wind, d.roar)); h = V.mix(h, T([s * (k ? 26 : 9), k ? 42 : 48, k ? 34 : 50]), d.str); const e = V.add(V.mix(sh, h, 0.48), [s * 7, -9, -7]); b.g().cap(M.porcelain, sh, e, 4.4, 3.4).cap(M.porcelain, e, h, 3.4, 2.4, { k: 1.4, bands: [[0.3, 0.38, M.void], [0.5, 0.58, M.void]] }); claw(b.g(), k ? M.porcelain : M.void, h, k && !d.str ? [-s * 0.8, 0.8, 0.2] : [0, -0.3 + d.wind + d.roar, 1], 3.8, 0.7); }
  // Antlitz ohne Mund: vernäht, die Augen verbunden, eine Träne aus Licht
  const f = rotX(0.12 - d.roar * 0.4 - d.rec * 0.3 + d.fall * 0.5), hd = T([0, 77, 6]), F = v => V.add(hd, f(v)), ax = [f([1, 0, 0]), f([0, 1, 0]), f([0, 0, 1])];
  b.g().cap(M.porcelain, T([0, 56, 3]), hd, 4.6, 4.6).ell(M.porcelain, F([0, 0, 1]), [12.4, 16, 12.4], { ax, k: 2 }); b.g().ell(M.void, F([0, 6, -5]), [15, 16, 14], { ax }); for (let i = 0; i < 10; i++) { const a = -1.75 + i / 9 * 3.5; const pts = []; for (let j = 0; j <= 5; j++) { const q = j / 5; pts.push(V.add(F([sin(a) * 13, 6 - q * 4, -cos(a) * 11]), [sin(a) * 13 * q + sin(d.t * TAU - q * 3 + i) * 3 * q, -62 * q, -(9 + d.str * 16 + d.roar * 9) * q])); } b.g().chain(M.void, pts, 5, 1, { bands: [[0.93, 1.01, M.vioD]] }); }
  b.g().ring(M.void, F([0, 2.4, 1]), f([0, 1, 0]), 12.4, 2.8, {}).cap(M.void, F([-9, 3, 10.6]), F([9, 3, 10.6]), 3); b.g(); for (const s of [-1, 1]) b.ell(M.vio, F([s * 5, 2.8, 13.6]), [2.2, 1.1 + d.roar * 1.4, 1.6], { ax }).cap(M.vioD, F([s * 5.4, -1, 12.4]), F([s * 5, -10, 10]), 0.8, 0.5); b.g().cap(M.void, F([-5, -8, 11.4]), F([5, -8, 11.4]), 0.8); for (let i = -2; i <= 2; i++) b.cap(M.void, F([i * 2.2, -6, 12]), F([i * 2.2, -10, 11.4]), 0.6);
  for (let i = -2; i <= 2; i++) b.g().blade(M.porcelain, F([i * 5.5, 16 - Math.abs(i) * 1.6, 3]), F([i * 10, 37 - Math.abs(i) * 6, 0]), f([1, 0, 0]), 3, 1.4, { tip: 1.5 }); b.light(F([0, 0, 24]), '#9850ff', 24, 0.6).mark('face', F([0, 3, 13]));
}

/** id: [Zeichner, Breite, Höhe, Drehung, Randlicht, Boss, Mitte x] */
const CAST = {
  schlammschleim: [schleim, 128, 112, 0.6, '#a0f080'], qualmgeist: [qualm, 128, 140, 0.6, '#ffb080'], muellgnom: [gnom, 144, 132, 0.7, '#a0f080'], boss: [baron, 288, 288, 0.55, '#ffa060', 1],
  gierschlund: [gier, 152, 124, 0.6, '#ffd070'], paragraphengeist: [paragraf, 144, 144, 0.6, '#ffd890'], zinshund: [hund, 184, 132, 0.95, '#ffd070'], boss2: [prinz, 272, 288, 0.5, '#ffd070', 1],
  hetzer: [hetzer, 160, 152, 0.7, '#ff8070'], wutgeist: [wut, 144, 144, 0.6, '#ffa060'], schlaeger: [schlaeger, 184, 152, 0.65, '#ff8060'], hassprediger: [prediger, 144, 160, 0.6, '#ff8070'], boss3: [spalter, 320, 280, 0.5, '#ff8060', 1],
  hohlgaenger: [hohl, 176, 152, 0.7, '#b898ff'], grauschemen: [schemen, 144, 152, 0.6, '#b8d0ff'], namenlose: [namenlos, 160, 160, 0.6, '#b8a0ff'], boss4: [stille, 288, 272, 0.42, '#b898ff', 1],
};
const LEN = { idle: 8, attack: 9, hit: 4, down: 7, roar: 10 };
export const jobs = () => Object.keys(CAST).flatMap(id => Object.keys(LEN).filter(a => a !== 'roar' || CAST[id][5]).map(anim => ({ id, anim, n: LEN[anim], w: CAST[id][1], h: CAST[id][2], rows: 1 })));
export function frame(id, anim, i) {
  const [draw, w, h, yaw, rim] = CAST[id]; const b = new Body(); draw(b, drive(anim, i, LEN[anim]));
  return [b, { w, h, ox: w / 2 - 4, oy: h - (CAST[id][5] ? 24 : 14), yaw, rim }];
}

export function portrait(b, id) { const d = drive('idle', 1, 8); CAST[id][0](b, d); return [b.marks.face, CAST[id][4]]; }
export { M, horn, claw, skull };
