// Gegner und Bosse als Yokai. Jede Zeichenfunktion bekommt den Antrieb d:
//   br  Atem -1..1 | wind Ausholen | str Schlag | cast Sammeln | rel Entladen
//   rec Rückstoß | fall Zusammenbruch | roar Aufbäumen (alle 0..1) | t Zeit 0..1
import { Body, V, mat, rotX, rotY, rotZ, lerp, smooth, clamp, enlarge, big, tab } from './engine.mjs';
import { REST, mixPose, skeleton, boot, cape, spikes, face } from './rig.mjs';
import { M as H, arm, leg, ofuda } from './people.mjs';
import { baron, prinz, spalter, stille } from './bosses.mjs';
import { maskPaint } from './parts.mjs';
import { schleim, qualm, gnom, gier, paragraf, hund, hetzer, wut, schlaeger, prediger, hohl, schemen, namenlos } from './foes.mjs';

const TAU = Math.PI * 2, sin = Math.sin, cos = Math.cos, abs = Math.abs, max = Math.max;
const glow = r => mat(r, { glow: 1 });
const M = { ...H,
  ooze: mat('#0c1c14 #1c4028 #34702c #64a834 #a8e04c #ecffa0', { metal: 0.5 }), tox: glow('#58c020 #a8f040 #f0ffb0'), toxD: glow('#3f9a24 #78d838'),
  smog: mat('#12101e #26233c #423e60 #686488 #9c98b8', { bump: 0.7, freq: 0.42 }), kappa: mat('#10241c #1e4a34 #347a48 #5cac58 #a0dc80'),
  bone: mat('#4a3440 #8c6c68 #ccb090 #f0e0b8 #fffbe8', { lift: 0.10 }), iron: mat('#0a0a14 #1c1d2e #343850 #565c78 #8890a8 #d0dae8', { metal: 0.45 }),
  rust: mat('#1c0a0c #44181a #7a3020 #b45a30 #e0944c', { bump: 0.2, freq: 0.9 }), brass: mat('#341808 #704010 #b47c20 #e8b840 #fff0a0', { metal: 0.6 }), gilt: mat('#4a1c04 #94500c #dc9820 #ffd04c #fff8c0', { metal: 0.6, lift: 0.10 }),
  coal: mat('#06050e #100e1e #1e1a32 #342e50 #585078'), fur: mat('#08070f #15132a #2a2648 #464070 #7068a0', { bump: 0.35, freq: 0.9 }), red: mat('#300410 #6e0c20 #b81c2c #ec4434 #ff9870'), redS: mat('#3a0818 #7c1424 #c4302c #f06048 #ffb088', { lift: 0.08 }),
  blood: mat('#1a0410 #440a1c #841428 #c42c38 #f06858'), rage: glow('#ff3018 #ff8c30 #ffe890'), rageD: glow('#c81c18 #ff4a28'), goldG: glow('#ffa020 #ffd860 #fff6c8'), goldD: glow('#d88418 #ffc040'),
  void: mat('#07051a #120e34 #221c58 #3c3488 #6c60bc'), stone: mat('#1a1a2c #34364e #585c78 #888ca4 #bcc0d0', { bump: 0.25, freq: 0.6 }), porcelain: mat('#5a567c #9490b8 #d0cce4 #f6f4ff #ffffff', { lift: 0.22, rim: 0.4 }),
  ghost: mat('#3c4a6c #7084a8 #a8bcd4 #dce8f4 #ffffff', { lift: 0.16 }), corpse: mat('#2c4454 #547884 #88b0b0 #bcdcd0 #ecfff4', { lift: 0.26, rim: 0.4 }), tiger: mat('#4a2408 #a05c14 #e8a02c #ffd060 #fff0b0'),
  flesh: mat('#4a0c20 #8c2038 #cc4858 #f48888'), hole: mat('#020208 #05040c #0a0814', { rim: 0 }), vio: glow('#8a40f0 #c088ff #f4e8ff'), vioD: glow('#5a24b0 #9458e8'), blueF: glow('#3070f0 #78c4ff #f0fbff'), blueD: glow('#2448b0 #4a88e8'),
  straw: mat('#4a3018 #8c6630 #c89c50 #ecd08c #fff4c8'),
};

// ---------- Antrieb ----------
const pulse = (t, a, b, c, e) => t <= a ? 0 : t < b ? smooth((t - a) / (b - a)) : t <= c ? 1 : t >= e ? 0 : 1 - smooth((t - c) / (e - c));
function drive(anim, i, n) {
  const t = n > 1 ? i / (n - 1) : 0; const d = { br: 0, wind: 0, str: 0, cast: 0, rel: 0, rec: 0, fall: 0, roar: 0, t: i / n, anim, i };
  if (anim === 'idle') d.br = sin(i / n * TAU);
  // Bild 4/5 voll ausgeholt, Bild 6 Treffer, 7/8 Nachschwung, dann zurück
  if (anim === 'attack') { d.wind = tab([0, 0.35, 0.75, 1, 1.06, 1.1, 0, 0, 0, 0, 0, 0], i); d.str = tab([0, 0, 0, 0, 0, 0, 1, 1.08, 1, 0.72, 0.32, 0], i); }
  // Bild 1-6 sammeln, Bild 7 entladen, dann zurück
  if (anim === 'special') { d.cast = tab([0, 0.4, 0.8, 1, 1.04, 1, 1.06, 0, 0, 0, 0, 0], i); d.rel = tab([0, 0, 0, 0, 0, 0, 0, 1, 1.06, 1, 0.6, 0], i); d.br = sin(t * TAU * 2) * 0.4; }
  if (anim === 'hit') d.rec = tab([0.75, 1, 0.8, 0.45, 0.1], i);
  if (anim === 'down') d.fall = Math.pow(t, 0.85);
  if (anim === 'roar') { d.roar = pulse(t, 0, 0.35, 0.72, 1.001); d.br = sin(t * TAU * 3) * d.roar * 0.6; }
  d.go = max(d.str, d.rel); d.up = max(d.wind, d.cast, d.roar); return d;
}
/** Menschliche Pose. o: base, W ausholen, S zuschlagen, C sammeln, X entladen, R brüllen */
function hum(d, base, o) {
  const B = { ...REST, ...base }; let p = B; const mv = (q, a) => { if (q && a > 0) p = mixPose(p, { ...B, ...q }, a); };
  p = mixPose(p, { ...p, hip: V.add(p.hip, [0, -1.6, 0]), lean: p.lean + 0.05, hR: V.add(p.hR, [-1, -2, 0]), hL: V.add(p.hL, [1, -2, 0]) }, d.br * 0.5 + 0.5);
  mv(o.W, d.wind); mv(o.S, d.str); mv(o.C ?? o.W, d.cast); mv(o.X ?? o.S, d.rel); mv(o.R ?? o.C ?? o.W, d.roar);
  mv({ lean: (base.lean ?? 0) - 0.42, headP: -0.3, hip: V.add(B.hip, [0, -2, -8]), hR: [-22, 44, 8], hL: [22, 46, 8] }, d.rec);
  if (d.fall > 0) p = mixPose(p, { ...p, hip: [0, -24, -4], lean: 1.15, headP: 0.6, headR: 0.35, fR: [-8, 0, -16], fL: [9, 0, -6], toeR: 1, hR: [-17, 26, 20], hL: [16, 26, 22], wep: [-0.95, 0.05, 0.4] }, d.fall);
  p.t = d.t; p.wind = (p.wind ?? 0) + d.br * 1.5 + d.go * 9; return p;
}
// ---------- Bauteile ----------
function rags(b, m, c, r, len, n, t, o = {}) {
  for (let i = 0; i < n; i++) { const a = i / n * TAU + (o.ph ?? 0), L = len * (0.72 + 0.28 * sin(i * 2.4 + 1)), pts = [];
    for (let j = 0; j <= 4; j++) { const f = j / 4, w = sin(t * TAU - f * 3 + i * 1.3) * 2.4 * f, rr = r * (1 + (o.flare ?? 0.2) * f) * (1 - (o.taper ?? 0) * f * f); pts.push(V.add(c, [sin(a) * rr + w, -L * f, cos(a) * rr - (o.back ?? 0) * f * f + w * 0.5])); }
    b.chain(m, pts, o.r0 ?? 4, o.r1 ?? 1, { k: o.k ?? 3, bands: o.bands }); }
}
const horn = (b, m, pts, r, o) => b.chain(m, pts, r, 0.6, { k: 1.5, ...o });
function claw(b, m, h, dir, size, spread = 0.6) {
  const d = V.norm(dir), s = V.norm(V.cross(d, [0, 0.4, 1])), u = V.cross(d, s); b.ball(m, h, size, { k: 1.5 });
  for (let i = -1; i <= 2; i++) { const a = (i - 0.5) * spread, q = V.norm(V.add(d, V.mul(s, a))), k = V.add(V.add(h, V.mul(q, size * 1.7)), V.mul(u, size * 0.5)); b.cap(m, h, k, size * 0.55, size * 0.4, { k: 1 }).cap(m, k, V.add(k, V.mul(V.norm(V.sub(q, V.mul(u, 0.7))), size * 1.8)), size * 0.4, 0.4, { k: 0.8 }); }
}
function skull(b, m, c, r, f, eye, jaw = 0) {
  const at = (x, y, z) => V.add(c, f([x * r, y * r, z * r])), ax = [f([1, 0, 0]), f([0, 1, 0]), f([0, 0, 1])];
  b.g().ell(m, at(0, 0.15, -0.05), [r * 0.88, r * 0.85, r * 0.95], { ax }).ell(m, at(0, -0.42, 0.42), [r * 0.56, r * 0.42, r * 0.5], { ax, k: r * 0.3 }); for (const s of [-1, 1]) b.ell(M.hole, at(s * 0.36, 0.04, 0.86), [r * 0.27, r * 0.27, r * 0.4], { ax, neg: 1, paint: 1 }); b.ell(M.hole, at(0, -0.26, 0.98), [r * 0.10, r * 0.15, r * 0.3], { ax, neg: 1, paint: 1 });
  b.g().ell(m, at(0, -0.82 - jaw * 0.45, 0.38), [r * 0.46, r * 0.2, r * 0.44], { ax }); b.g(); for (let i = -2; i <= 2; i++) b.ell(m, at(i * 0.16, -0.68, 0.82 - abs(i) * 0.05), [r * 0.06, r * 0.14, r * 0.08], { ax }); if (eye) { b.g(); for (const s of [-1, 1]) b.ball(eye, at(s * 0.36, 0.04, 0.74), r * 0.17); }
}
function mask(b, m, c, f, r, kind, a = 0, o = {}) {
  const mm = { ...m }, ax = [f([1, 0, 0]), f([0, 1, 0]), f([0, 0, 1])].map(V.norm), at = (x, y, z) => V.add(c, f([x * r, y * r, z * r])); const jaw = kind === 'onna' || kind === 'kitsune' ? 0 : a * 0.18;
  b.g().ell(mm, at(0, 0.02, 0), [r * 0.80, r * 1.0, r * 0.62], { ax }).ell(mm, at(0, -0.46 - jaw, 0.10), [r * 0.52, r * 0.50, r * 0.50], { ax, k: r * 0.35 }); if (kind !== 'onna') { b.cap(mm, at(0, 0.14, 0.52), at(0, -0.12, 0.76), r * 0.09, r * 0.15, { k: r * 0.12 }); for (const s of [-1, 1]) if (kind !== 'kitsune') b.ell(mm, at(s * 0.32, 0.36, 0.42), [r * 0.26, r * 0.10, r * 0.2], { ax, k: r * 0.12 }); }
  if (kind === 'kitsune') { b.cap(mm, at(0, -0.10, 0.5), at(0, -0.34, 0.98), r * 0.26, r * 0.12, { k: r * 0.2 }); for (const s of [-1, 1]) b.cap(mm, at(s * 0.52, 0.62, 0), at(s * 0.72, 1.42, -0.05), r * 0.26, r * 0.04, { k: r * 0.1 }); }
  if (kind === 'hannya' || kind === 'oni') for (const s of [-1, 1]) horn(b.g(), o.horn ?? M.gilt, [at(s * 0.42, 0.72, 0.15), at(s * 0.72, 1.16, 0.10), at(s * 0.78, 1.72, 0.30)], r * 0.17);
  b.paint(mm, c, ax, r, maskPaint(kind, a, o));
}
/** Langes, nasses Haar im Bogen um den Kopf. o: from/to Winkel, len, wave, back, front (Strähnen vors Gesicht) */
function mane(b, m, c, f, r, t, o) {
  for (let i = 0; i < o.n; i++) { const a = lerp(o.from ?? -2.2, o.to ?? 2.2, o.n > 1 ? i / (o.n - 1) : 0.5), pts = [], L = o.len * (0.86 + 0.14 * sin(i * 3.1)); for (let j = 0; j <= 6; j++) { const q = j / 6, w = sin(t * TAU - q * 3.4 + i * 1.1) * (o.wave ?? 2.4) * q; const k = j ? 1 : 0.30; pts.push(V.add(V.add(c, f([sin(a) * r * k, r * (j ? 0.72 - q * 0.6 * (1 - (o.up ?? 0)) : 0.98), -cos(a) * r * 0.86 * k])), [sin(a) * (o.flare ?? 6) * q + w, -L * q * (1 - (o.up ?? 0) * 1.6), -(o.back ?? 4) * q * q - w * 0.6])); } b.g().chain(m, pts, o.r0 ?? 3.6, o.r1 ?? 0.7, { k: 1.2 }); }
}
/** Irrlicht mit flackerndem Schweif */
function hitodama(b, c, s, t, m = M.blueF, m2 = M.blueD) { const w = sin(t * TAU) * s * 0.5; b.g().cap(m2, c, V.add(c, [-w, s * 3.6, -s * 1.4]), s * 1.35, 0.3).cap(m2, V.add(c, [s * 0.5, s, 0]), V.add(c, [s + w, s * 2.6, -s]), s * 0.7, 0.3, { k: 1 }); b.g().ball(m, c, s); }
/** Götterseil mit gezackten Papierstreifen */
function shimenawa(b, c, ax, rx, rz, r, t, n = 4) {
  const q = a => V.add(c, V.add(V.mul(ax[0], sin(a) * rx), V.add(V.mul(ax[2], cos(a) * rz), V.mul(ax[1], -abs(cos(a)) * 2)))); b.g(); for (let i = 0; i < 22; i++) b.cap(M.straw, q(i / 22 * TAU), q((i + 1) / 22 * TAU), r * (i % 2 ? 1 : 0.78), r * (i % 2 ? 0.78 : 1), { k: 0.4 });
  for (let i = 0; i < n; i++) { const a = n === 2 ? (i ? 0.95 : -0.95) : (i - (n - 1) / 2) * 0.62, o = q(a), w = sin(t * TAU + i) * 0.08; for (let j = 0; j < 3; j++) b.g().box(H.paper, V.add(o, [(j % 2 ? 1 : -1) * r * 0.5 + w * j * 8, -r * 1.3 - j * r * 1.9, r * 0.5]), [r * 0.85, r * 1.05, 0.5], { rd: 0.3 }); }
}
const wings = (b, m, S, s, t, spread, n = 7, len = 42) => { for (let i = 0; i < n; i++) { const f = i / (n - 1), a = lerp(0.95, -1.25, f) + spread * 0.55 - sin(t * TAU) * 0.06, L = len * (1 - f * 0.42), e = V.add(S, [s * cos(a) * L, sin(a) * L + 6 * spread, -12 - f * 5]); b.g().blade(m, V.add(S, [s * 5, -f * 4, -8]), e, [0, -1, 0.1], 5.2, 1.3, { tip: 2.2 }); } };

/** id: [Zeichner, Breite, Höhe, Drehung, Randlicht, Boss, Klingenspur] */
const CAST = {
  schlammschleim: [schleim, 144, 136, 0.62, '#c0ff90', 0], qualmgeist: [qualm, 136, 164, 0.62, '#ffc090', 0], muellgnom: [gnom, 168, 160, 0.72, '#c0ff90', 0, ['#58a020', '#b8f040', '#ffffff']], boss: [baron, 316, 352, 0.55, '#ffb070', 1],
  gierschlund: [gier, 152, 152, 0.60, '#ffe090', 0], paragraphengeist: [paragraf, 152, 160, 0.66, '#ffe0a0', 0], zinshund: [hund, 192, 160, 0.92, '#ffe090', 0], boss2: [prinz, 320, 288, 0.50, '#ffe0a0', 1, ['#c86810', '#ffd050', '#ffffff']],
  hetzer: [hetzer, 184, 168, 0.70, '#ffa080', 0], wutgeist: [wut, 152, 168, 0.62, '#ffc070', 0, ['#c02010', '#ff9030', '#fff4c0']], schlaeger: [schlaeger, 200, 240, 0.66, '#ffa080', 0, ['#a02010', '#ff8040', '#fff0c0']], hassprediger: [prediger, 152, 184, 0.62, '#ff9080', 0], boss3: [spalter, 352, 320, 0.50, '#ff9070', 1, ['#b01410', '#ff6028', '#fff0c0']],
  hohlgaenger: [hohl, 184, 184, 0.72, '#d0b0ff', 0, ['#5a24b0', '#b070ff', '#ffffff']], grauschemen: [schemen, 144, 168, 0.62, '#c8e0ff', 0], namenlose: [namenlos, 168, 184, 0.60, '#d0c0ff', 0], boss4: [stille, 304, 314, 0.42, '#d0b0ff', 1],
};
const FLOOR = { boss: 44, boss3: 38, boss4: 42, schlaeger: 54 };   // Platz unter der Fußlinie für Krallen und Fetzen
const LEN = { idle: 8, attack: 12, special: 12, hit: 5, down: 8, roar: 10 }, WIDE = { attack: [96, 48], special: [72, 48] };
export const jobs = () => Object.keys(CAST).flatMap(id => Object.keys(LEN).filter(a => a !== 'roar' || CAST[id][5]).map(anim => ({ id, anim, n: LEN[anim], w: big(CAST[id][1] + (WIDE[anim]?.[0] ?? 0)), h: big(CAST[id][2] + (WIDE[anim]?.[1] ?? 0)), rows: 1, loop: anim === 'idle' })));
export function frame(id, anim, i) {
  const [draw, w0, h0, yaw, rim, boss, trail] = CAST[id], [dw, dh] = WIDE[anim] ?? [0, 0], b = new Body(); draw(b, drive(anim, i, LEN[anim])); const cfg = { w: w0 + dw, h: h0 + dh, ox: (w0 + dw) / 2 - 4, oy: h0 - (FLOOR[id] ?? (boss ? 24 : 30)) + dh / 2, yaw, rim };
  if (trail && anim === 'attack' && i > 5 && i <= 8) {   // Bogen von der Ausholstellung bis hierher
    const A = new Body(), Z = new Body(); draw(A, drive(anim, 5, 12)); cfg.trails = []; for (const [h, t] of [['hilt', 'blade'], ['hilt2', 'blade2']]) if (A.marks[h]) { const pts = []; const from = Math.max(i - 6, 0) * 0.38, to = Math.min(i - 5, 1); for (let k = 0; k <= 16; k++) { const u = from + (to - from) * k / 16, d = drive(anim, 6, 12); d.wind = 1.1 * (1 - smooth(u)); d.str = d.go = smooth(u); d.up = d.wind; const q = new Body(); draw(q, d); pts.push([q.marks[h], q.marks[t]]); } cfg.trails.push({ pts, ramp: trail, fade: 1.4 + (i - 6) * 0.8, inner: 0.1 }); }
  }
  for (const k of ['hilt', 'blade', 'hilt2', 'blade2']) delete b.marks[k]; return [b, enlarge(cfg)];
}
export function portrait(b, id) { const d = drive('idle', 1, 8); CAST[id][0](b, d); return [b.head ?? b.marks.face, CAST[id][4]]; }
export { M, horn, claw, skull, hum, mane, shimenawa, wings, hitodama };
