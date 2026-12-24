// Yuki, Helens Wolf: groß, hell, mit einem ausgeblichenen roten Kinderschal um den
// Hals. Blick nach +z, Pfoten auf y = 0. Posen geben Rumpflage, vier Pfoten,
// Hals, Kiefer und Rute vor.
import { Body, V, mat, rotX, rotY, lerp, clamp, enlarge, big } from './engine.mjs';
import { bend, ribbon } from './rig.mjs';
import { M } from './people.mjs';

const TAU = Math.PI * 2, sin = Math.sin, cos = Math.cos;
const F = {
  fur: mat('#3a4058 #6e7a9a #a9b4ca #dde4ee #ffffff', { hair: 1, strand: 0.09, lift: 0.04 }),
  back: mat('#1e2234 #3c4562 #687694 #98a6c0 #c8d2e4', { hair: 1, strand: 0.10 }),
  nose: mat('#0a0a12 #1c1c28 #3a3a4c #6a6a80'), maw: mat('#2a0610 #6a1c28 #b04850 #d88880'), tooth: mat('#a8a08c #e8e2cc #ffffff'),
  eye: mat('#1c5c98 #3c94d8 #74c8f8', { glow: 1 }), scarf: mat('#3a0a12 #741c24 #a8383a #cc6058 #e89c88', { cloth: 0.5 }),
};
const REST = { y: 0, z: 0, pitch: 0, arch: 0, roll: 0, neck: 0.75, headP: 0, headY: 0, jaw: 0, tail: 0.15, wag: 0, bristle: 0, ear: 0, eye: 1, wind: 2, t: 0, a: 0,
  fr: [0, 0], fl: [0, 0], hr: [0, 0], hl: [0, 0] };   // Pfoten: [Höhe, Versatz nach vorn]
const mixP = (a, b, t) => { const o = {}; for (const k in REST) { const x = a[k] ?? REST[k], y = b[k] ?? REST[k]; o[k] = Array.isArray(x) ? [lerp(x[0], y[0], t), lerp(x[1], y[1], t)] : lerp(x, y, t); } return o; };
const keyed = (keys, t) => { let i = 0; while (i < keys.length - 2 && t > keys[i + 1][0]) i++; const [t0, a] = keys[i], [t1, b, how] = keys[i + 1]; let u = clamp((t - t0) / (t1 - t0 || 1)); u = how === 'snap' ? 1 - (1 - u) ** 3 : u * u * (3 - 2 * u); return mixP(a, b, u); };

function wolf(b, q) {
  const p = { ...REST, ...q }, H = 33, L = 15, mid = [0, H + p.y, p.z], tilt = v => rotX(-p.pitch)(v), at = v => V.add(mid, tilt(v));
  const sh = at([0, 0.5 + p.arch * 2, L]), hip = at([0, -0.5 + p.arch, -L]), back = at([0, 3 + p.arch * 7, 0]);
  // Rumpf: tiefer Brustkorb, schlanke Flanke, kräftige Keulen
  b.g().ell(F.fur, V.add(sh, tilt([0, -2.5, -3])), [7.6, 10.2, 11.5], { ax: [[1, 0, 0], tilt([0, 1, 0]), tilt([0, 0, 1])] }).ell(F.fur, V.mix(sh, hip, 0.55), [6.2, 7.0, 11], { k: 5 }).ell(F.fur, V.add(hip, tilt([0, -1, 1])), [6.8, 8.4, 8.6], { k: 5 });
  b.g().cap(F.back, V.add(sh, tilt([0, 5.2, -2])), V.add(back, tilt([0, 2.2, 0])), 5.0, 4.6, { k: 3 }).cap(F.back, V.add(back, tilt([0, 2.2, 0])), V.add(hip, tilt([0, 4.6, -1])), 4.6, 4.6, { k: 3 });
  // Beine
  for (const [s, k] of [[-1, 'fr'], [1, 'fl']]) {
    const foot = [s * 4.8, 2.0 + p[k][0], p.z * 0.35 + L + 0.5 + p[k][1]], s0 = V.add(sh, tilt([s * 5.2, -4, -1.5]));
    const [el, wr] = bend(s0, V.add(foot, [0, 3.5, -0.6]), 13.5, 13.5, [0, 0.1, -1]); b.g().cap(F.fur, V.add(s0, [0, 3, 0]), el, 5.0, 3.4, { k: 2 }).cap(F.fur, el, wr, 3.2, 2.1, { k: 1.2 }).cap(F.fur, wr, V.add(foot, [0, 0.6, 1.2]), 2.2, 2.4, { k: 1.4 }).ell(F.fur, V.add(foot, [0, -0.2, 2.2]), [2.7, 1.9, 3.6], { k: 1 });
    for (const x of [-1.2, 0, 1.2]) b.g().ball(F.nose, V.add(foot, [x, -0.9, 5.4]), 0.55);
    b.g().curl(F.fur, V.add(el, [0, 1, -1.5]), V.add(el, [0, -2, -4.4]), V.add(el, [0, -6, -3.4]), 1.5);
  }
  for (const [s, k] of [[-1, 'hr'], [1, 'hl']]) {
    const foot = [s * 5.0, 2.0 + p[k][0], p.z * 0.35 - L - 2.5 + p[k][1]], h0 = V.add(hip, tilt([s * 4.4, -2, 0])), hock = V.add(foot, [0, 9.5 + Math.min(p[k][0], 4) * 0.4, -4.6]);
    const [kn, hk] = bend(h0, hock, 13.0, 13.5, [0, 0.1, 1]); b.g().cap(F.fur, V.add(h0, [0, 1.5, -0.5]), kn, 6.4, 4.0, { k: 2 }).cap(F.fur, kn, hk, 3.8, 2.2, { k: 1.4 }).cap(F.fur, hk, V.add(foot, [0, 0.6, 0.4]), 2.2, 2.2, { k: 1.4 }).ell(F.fur, V.add(foot, [0, -0.2, 1.8]), [2.7, 1.9, 3.6], { k: 1 });
    for (const x of [-1.2, 0, 1.2]) b.g().ball(F.nose, V.add(foot, [x, -0.9, 5.0]), 0.55);
  }
  // Rute: buschig, dunkle Spitze
  const w = sin(p.t * TAU) * (1.2 + p.wag * 5), t0 = V.add(hip, tilt([0, 3.4, -7])), up = p.tail; const t1 = V.add(t0, tilt([w * 0.6, up * 9 - 3, -9])), t2 = V.add(t0, tilt([w * 1.6, up * 24 - 13 * (1 - up), -15 - 5 * (1 - Math.abs(up)) - p.wind * 0.3]));
  b.g().curl(F.back, t0, t1, t2, 5.4, { root: 0.45, full: 0.55, end: 0.10 }).curl(F.fur, V.add(t0, [0, -1.4, -0.5]), V.add(t1, [0, -2.4, 0]), V.add(t2, [0, -1.6, 1]), 4.4, { k: 2, root: 0.4, full: 0.6, end: 0.10 });
  // Hals mit Mähne
  const dir = tilt([0, sin(p.neck), cos(p.neck)]), nb = V.add(sh, tilt([0, 3, 3])), nt = V.add(nb, V.mul(dir, 14)), nup = tilt([0, cos(p.neck), -sin(p.neck)]);
  b.g().cap(F.fur, nb, nt, 8.4, 5.8, { k: 3 }).cap(F.back, V.add(nb, V.mul(nup, 3.6)), V.add(nt, V.mul(nup, 2.2)), 5.4, 4.4, { k: 2 });
  const puff = 1 + p.bristle * 0.7; b.g();
  for (let i = 0; i < 13; i++) { const a = i / 13 * TAU, side = [cos(a), 0, 0], out = V.add(side, V.mul(nup, sin(a))), base = V.add(V.mix(nb, nt, 0.55), V.mul(out, 5.6)); b.curl(sin(a) > 0.25 ? F.back : F.fur, base, V.add(base, V.add(V.mul(out, 3.4 * puff), V.mul(dir, -3))), V.add(base, V.add(V.mul(out, 3.6 * puff), V.add(V.mul(dir, -9.5), [0, -1.5 + p.bristle * 2, 0]))), 2.7); if (i % 3 === 2) b.g(); }
  for (let i = 0; i < 9; i++) { const f = i / 8, o = V.add(V.mix(V.add(sh, tilt([0, 7.4, 2])), V.add(hip, tilt([0, 7.4, 0])), f), tilt([0, p.arch * 6 * sin(f * Math.PI), 0])); b.g().curl(F.back, o, V.add(o, tilt([0, 1.2 + p.bristle * 1.6, -4])), V.add(o, tilt([0, -0.9 + p.bristle * 3.2, -8.5])), 2.7, { root: 0.9 }); }
  // Miras Schal: zweimal geschlungen, ausgefranstes Ende
  const sc = V.mix(nb, nt, 0.60); b.g().ring(F.scarf, sc, dir, 7.0, 2.3).ring(F.scarf, V.add(sc, V.mul(dir, 2.8)), V.norm(V.add(dir, [0.12, 0, 0])), 6.4, 1.9, { k: 1 }); ribbon(b.g(), F.scarf, V.add(sc, tilt([5.8, -1, 1])), 17, p.t, { wind: 2 + p.wind, r: 1.9, n: 5 }); ribbon(b, F.scarf, V.add(sc, tilt([5.4, 0, -1])), 12, p.t, { wind: 3 + p.wind, r: 1.7, ph: 1.4 });
  // Kopf
  const hr = v => tilt(rotY(p.headY)(rotX(p.headP)(v))), hc = V.add(nt, hr([0, 2.6, 3.6])), h = v => V.add(hc, hr(v)), ax = [hr([1, 0, 0]), hr([0, 1, 0]), hr([0, 0, 1])]; b.head = hc;
  b.g().ell(F.fur, h([0, 0, 0]), [6.0, 5.7, 6.6], { ax }).cap(F.fur, h([0, -0.8, 4]), h([0, -2.0, 11.6]), 3.7, 2.35, { k: 2.4 }).cap(F.back, h([0, 3.0, 2.0]), h([0, 0.4, 10.6]), 2.6, 1.3, { k: 1.8 }).ell(F.back, h([0, 2.4, -1.4]), [5.4, 4.2, 5.6], { ax, k: 1.5 });
  for (const s of [-1, 1]) b.cap(F.fur, h([s * 1.3, -2.9, 6]), h([s * 1.0, -3.1, 11.2]), 1.9, 1.5, { k: 1 });
  b.g().ell(F.nose, h([0, -0.7, 13.6]), [1.7, 1.3, 1.3], { ax });
  const j = rotX(p.jaw * 0.75), J = v => h(V.add([0, -3.2, 3.2], j(V.sub(v, [0, -3.2, 3.2])))); b.g().cap(F.fur, J([0, -4.3, 3.5]), J([0, -4.7, 10.4]), 2.4, 1.5, { k: 0.8 });
  if (p.jaw > 0.12) { b.g().cap(F.maw, h([0, -3.5, 4]), h([0, -3.8, 10.4]), 2.0, 1.5).cap(F.maw, J([0, -3.4, 5]), J([0, -3.7, 10.2]), 1.6, 1.1); b.g(); for (const s of [-1, 1]) { b.cap(F.tooth, h([s * 1.5, -4.0, 10.8]), h([s * 1.5, -7.0, 10.6]), 0.62, 0.12).cap(F.tooth, J([s * 1.2, -3.8, 10.0]), J([s * 1.2, -1.6, 10.0]), 0.5, 0.12); for (let i = 0; i < 3; i++) b.cap(F.tooth, h([s * 1.9, -4.3, 5.5 + i * 1.7]), h([s * 1.9, -5.8, 5.4 + i * 1.7]), 0.45, 0.1); } }
  for (const s of [-1, 1]) {
    // Augen: eisblau, dunkler Lidstrich; Ohren mit hellem Innenfell, eines eingerissen
    b.g().ell(F.nose, h([s * 3.25, 1.05, 5.0]), [2.0, 1.0, 0.9], { ax: [hr(V.norm([1, s * 0.42, -s * 0.5])), hr([0, 1, 0]), ax[2]] }); if (p.eye > 0.15) b.g().ell(F.eye, h([s * 3.35, 1.02, 5.6]), [1.12, 0.80 * p.eye, 0.60], { ax: [hr(V.norm([1, s * 0.34, -s * 0.5])), hr([0, 1, 0]), ax[2]] }).ball(F.nose, h([s * 3.42, 1.0, 6.0]), 0.46);
    b.g().curl(F.back, h([s * 1.0, 1.3, 6.9]), h([s * 3.0, 2.7, 6.2]), h([s * 5.6, 3.6, 3.0]), 1.05);
    const e0 = h([s * 3.6, 4.0, -1.0]), e1 = h([s * (4.6 + p.ear * 2.2), 11.6 - p.ear * 5.5, -2.0 - p.ear * 5]); b.g().curl(F.back, e0, V.add(V.mix(e0, e1, 0.5), hr([s * 0.5, 0, 0.3])), e1, 2.9, { root: 1, full: 0.12 }).curl(F.maw, V.add(V.mix(e0, e1, 0.16), hr([s * 0.9, 0, 1.5])), V.add(V.mix(e0, e1, 0.45), hr([s * 1.1, 0, 1.5])), V.add(V.mix(e0, e1, 0.82), hr([s * 0.2, 0, 0.6])), 1.6, { root: 0.9 });
    for (let i = 0; i < 3; i++) b.g().curl(F.fur, h([s * 4.8, 0.5 - i * 1.8, 0.5]), h([s * 7.4, -1 - i * 2, -0.6]), h([s * 7.6, -3.6 - i * 2.4 + p.bristle * 2, -3.2]), 1.8);
  }
  b.mark('tip', h([0, -3.4, 12])); if (p.a > 0) b.light(h([0, 0, 8]), '#78c8ff', 30, p.a);
}

const breath = t => 0.5 - 0.5 * cos(t * TAU);
const guard = { y: -2, neck: 0.42, headP: 0.10, tail: -0.05, bristle: 0.35, fr: [0, 1], fl: [0, -3], hr: [0, -2], hl: [0, 2] };
const trot = (t, len, high) => { const f = o => { const a = (t + o) * TAU; return [Math.max(-sin(a), 0) * high, cos(a) * len]; }; return { fr: f(0), hl: f(0.04), fl: f(0.5), hr: f(0.54), y: Math.abs(sin(t * TAU * 2)) * 0.8 - 0.6 }; };
const gallop = (t, k = 1) => { const f = (o, l) => { const a = (t + o) * TAU; return [Math.max(-sin(a), 0) * 9 * k, cos(a) * l * k]; }, s = sin(t * TAU); return { fr: f(0, 15), fl: f(0.10, 15), hr: f(0.55, 15), hl: f(0.64, 15), y: 1 + 3 * cos(t * TAU * 1), arch: 0.35 * s, pitch: 0.16 * cos(t * TAU + 0.9), neck: 0.26, headP: 0.02, tail: 0.10, ear: 0.6, wind: 12, jaw: 0.15, bristle: 0.2 }; };
const howl = { y: 0, pitch: 0.06, neck: 1.12, headP: -1.02, jaw: 0.42, tail: -0.1, ear: 0.7, eye: 0.1, fl: [0, 1], fr: [0, 1], bristle: 0.4, a: 0.9 };
const spring = { y: 10, z: 4, pitch: 0.42, neck: 0.50, headP: 0.0, jaw: 1, tail: 0.35, ear: 0.8, wind: 14, bristle: 0.8, fr: [24, 17], fl: [19, 15], hr: [9, -10], hl: [6, -13] };
const SHEETS = {
  idle: { n: 6, c: 160, pose: t => ({ ...guard, y: -2 - breath(t) * 0.9, wag: 0.1, headP: 0.10 + breath(t) * 0.04 }), loop: 1 },
  stand: { n: 6, dirs: 3, pose: t => ({ y: -breath(t) * 0.7, neck: 0.80, tail: -0.02, wag: 0.25, headY: 0 }), loop: 1 },
  walk: { n: 9, dirs: 3, pose: t => ({ ...trot(t, 7, 4.5), neck: 0.62, tail: 0.02, wag: 0.3, wind: 4 }), loop: 1 },
  run: { n: 8, c: 176, pose: t => gallop(t), loop: 1 },
  // Anschleichen, Sprung, Biss mit Kopfschütteln, zurück
  bite: { n: 12, c: 208, keys: [[0, guard], [0.24, { ...guard, y: -10, z: -6, pitch: -0.12, neck: 0.20, bristle: 1, jaw: 0.2, ear: 0.8, hr: [0, 4], hl: [0, 6], fr: [0, 4], fl: [0, 2] }], [0.42, spring, 'snap'], [0.52, { ...spring, y: 8, z: 12, pitch: 0.14, jaw: 0.95, neck: 0.32, headP: 0.12, fr: [12, 20], fl: [9, 18] }], [0.60, { ...spring, y: 1, z: 13, pitch: -0.10, neck: 0.30, headP: 0.30, jaw: 0.1, fr: [0, 14], fl: [0, 11], hr: [6, -2], hl: [3, -4], headY: 0.5 }, 'snap'], [0.72, { ...guard, y: -4, z: 11, neck: 0.25, headP: 0.32, jaw: 0.1, headY: -0.55, fr: [0, 13], fl: [0, 10], hr: [0, 6], hl: [0, 8] }], [0.84, { ...guard, y: -3, z: 8, headY: 0.35, headP: 0.2, fr: [0, 9], fl: [0, 6], hr: [0, 4], hl: [0, 6] }], [1, guard]] },
  howl: { n: 10, c: 176, keys: [[0, guard], [0.35, { ...guard, neck: 0.1, headP: 0.5, y: -4 }], [0.70, { ...howl, a: 0.5 }], [1, howl]] },
  sing: { n: 6, c: 176, pose: t => ({ ...howl, neck: 1.12 + 0.03 * sin(t * TAU), jaw: 0.42 + 0.10 * sin(t * TAU * 2), bristle: 0.45 + 0.15 * sin(t * TAU) }), loop: 1 },
  block: { n: 4, c: 160, pose: t => ({ ...guard, y: -8 - breath(t) * 0.6, z: -3, neck: 0.16, jaw: 0.35, bristle: 1, ear: 0.9, fr: [0, 6], fl: [0, 4], hr: [0, 4], hl: [0, 6] }), loop: 1 },
  hit: { n: 5, c: 176, keys: [[0, guard], [0.3, { ...guard, z: -9, y: -1, pitch: 0.16, neck: 0.9, headP: -0.2, headY: 0.7, jaw: 0.6, ear: 1, eye: 0.2, fr: [6, -3], fl: [2, -8] }, 'snap'], [0.65, { ...guard, z: -5, y: -5, ear: 0.8, headP: 0.2 }], [1, guard]] },
  down: { n: 8, c: 176, keys: [[0, { ...guard, z: -6, neck: 0.8, headY: 0.6, ear: 1, eye: 0.2, jaw: 0.5 }], [0.45, { ...guard, y: -15, pitch: -0.12, neck: 0.25, ear: 1, eye: 0.5 }], [1, { y: -23, neck: 0.02, headP: 0.28, tail: -0.35, ear: 1, eye: 0.05, fr: [0, 11], fl: [0, 9], hr: [0, 13], hl: [0, 11], bristle: 0 }]] },
  weak: { n: 6, c: 160, pose: t => ({ y: -11 - breath(t) * 1.2, neck: 0.14, headP: 0.32, tail: -0.35, ear: 0.9, eye: 0.6, jaw: 0.15 + 0.1 * breath(t), fr: [0, 7], fl: [0, 3], hr: [0, 8], hl: [0, 5] }), loop: 1 },
  cheer: { n: 6, c: 176, pose: t => ({ y: Math.abs(sin(t * TAU)) * 3, neck: 1.0, headP: -0.25, jaw: 0.4, tail: 0.6, wag: 1, fr: [Math.abs(sin(t * TAU)) * 5, 1], fl: [Math.abs(sin(t * TAU)) * 4, 0] }), loop: 1 },
};
const YAW = [0.98, 0.20, Math.PI + 0.20];
export const jobs = () => Object.entries(SHEETS).map(([anim, s]) => ({ id: 'wolf', anim, n: s.n, w: s.dirs ? 128 : big(s.c), h: s.dirs ? 128 : big(s.c), rows: s.dirs ?? 1, loop: !!s.loop }));
export function frame(_, anim, i, row) {
  const s = SHEETS[anim], cell = s.c ?? 128, t = s.loop ? i / s.n : i / (s.n - 1), p = s.keys ? keyed(s.keys, clamp(t)) : s.pose(t); p.t = i / s.n;
  const b = new Body(); wolf(b, p);
  const cfg = { w: cell, h: cell, ox: cell / 2, oy: s.dirs ? 116 : Math.round(cell * 0.80), yaw: s.dirs ? YAW[row] : 0.98, pitch: s.dirs ? 0.24 : 0.15, rim: '#a8d8ff' };
  return [b, s.dirs ? cfg : enlarge(cfg)];
}
/** Für Porträt und Augenband: Körper zeichnen, Kopfmitte und Randlicht liefern */
export function portrait(b, _, p, cut) { wolf(b, { neck: 0.9, headP: 0.05, bristle: cut ? 0.8 : 0.2, jaw: cut ? 0.5 : 0, wind: p.wind, t: 0.1 }); return [b.head, '#a8d8ff']; }
