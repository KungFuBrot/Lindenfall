// Finni: Konrads Ofen auf Beinen, als Mecha-Samurai gerüstet. In der Brust glüht hinter
// einem Gitter das Feuer, das nie ausgeht, auf dem Rücken raucht das Rohr. Der rechte Arm
// trägt die Waffen (gear); "tip" ist die Mündung, daran hängen im Spiel Schüsse und Strahlen.
import { V, mat, rotX, lerp, clamp, smooth } from './engine.mjs';
import { skeleton } from './rig.mjs';
import { M } from './people.mjs';
import { P, mir, local, along, shroud, fumes, shard, spike } from './parts.mjs';

const TAU = Math.PI * 2, sin = Math.sin, cos = Math.cos;
const G = {
  gun: mat('#081016 #142a34 #264a56 #447480 #80b2b4 #d2eee8', { metal: 0.26, edge: 0.34, line: 2 }), dark: mat('#05060c #0f121e #1c2232 #343e56 #586682', { metal: 0.14, edge: 0.26, line: 2 }),
  wine: mat('#22030e #520a1d #8c182b #c2363b #ee7a62', { edge: 0.30, line: 2 }),
};
const FS = { leg: 38, torso: 29, ref: 26, sh: 13.4, head: 11, arm: 17, hipw: 6.6, k: 0.86 };

function leg(b, sk, s) {
  const R = s < 0, h = R ? sk.hipR : sk.hipL, k = R ? sk.knR : sk.knL, a = R ? sk.anR : sk.anL, S = along(k, a), K = v => V.add(k, v), toe = R ? sk.p.toeR : sk.p.toeL, F = v => V.add(a, rotX(-toe)(v));
  b.g().prism(G.dark, h, k, 5.0, 4.0, { n: 6 }); b.g().hull(G.gun, [[-5.0, 0.08, 1.4], [5.0, 0.08, 1.4], [0, 0.04, 6.8], [-4.4, 0.74, 1.4], [4.4, 0.74, 1.4], [0, 0.82, 6.0], [s * 6, 0.32, -2]].map(along(h, k)));
  b.g().prism(G.dark, k, a, 3.2, 3.0, { n: 6 }); b.g().hull(G.gun, [[-5.4, 0.10, 0.4], [5.4, 0.10, 0.4], [0, 0.02, 6.2], [-5.6, 0.86, 0.6], [5.6, 0.86, 0.6], [0, 0.94, 6.0], [0, 0.42, 7.4], [-4.8, 0.5, -4.6], [4.8, 0.5, -4.6], [0, 0.88, -5.4]].map(S));
  for (const [m, u, w] of [[G.wine, 0.20, 0.05], [M.runeB, 0.60, 0.03]]) b.g().hull(m, [u - w, u + w].flatMap(y => [[-5.7, y, 0.6], [5.7, y, 0.6], [0, y, 7.6], [-4.4, y, -4.4], [4.4, y, -4.4]]).map(S), { soft: 0.6 });
  b.g().hull(P.gold, [[-3.6, 2.8, 2], [3.6, 2.8, 2], [0, 5.4, 4.6], [-3, -3.6, 3], [3, -3.6, 3], [0, -4.8, 5.4], [0, 0.4, 7.6]].map(K));
  b.g().hull(G.gun, [[-4, 2.8, -4.6], [4, 2.8, -4.6], [-4.8, -3.5, -6], [4.8, -3.5, -6], [-5.3, -3.5, 8], [5.3, -3.5, 8], [-3.2, 1.2, 8.6], [3.2, 1.2, 8.6], [0, 3.8, 3], [0, -3.5, 12]].map(F)); b.g().hull(P.gold, [[-5.5, -3.6, 6.4], [5.5, -3.6, 6.4], [0, -3.6, 12.8], [-3.5, 1.4, 7.4], [3.5, 1.4, 7.4], [0, 1.9, 9.8], [0, -1, 5]].map(F));
}
function arm(b, sk, s) {
  const R = s < 0, S = R ? sk.shR : sk.shL, e = R ? sk.elR : sk.elL, h = R ? sk.haR : sk.haL, d = V.norm(V.sub(h, e)), at = u => V.mix(e, h, u), T = along(e, h, sk.tilt([0, 0.3, 1]));
  b.g().prism(G.dark, S, e, 3.9, 3.2, { n: 6 }); b.g().prism(G.gun, at(-0.06), at(0.86), 3.8, 5.0, { n: 6, bands: [[0.10, 0.20, P.gold], [0.58, 0.66, M.runeB]] }); b.g().hull(G.gun, [[-3.6, 0.26, 2.5], [3.6, 0.26, 2.5], [0, 0.16, 5.6], [-4.8, 0.84, 3], [4.8, 0.84, 3], [0, 0.94, 6.4]].map(T)); b.g().prism(P.gold, at(0.82), at(0.92), 5.5, 5.5, { n: 6 });
  // Faust mit eingeschlagenen Fingern
  const sd = V.norm(V.cross(d, Math.abs(d[1]) > 0.85 ? [0, 0, 1] : [0, 1, 0])), u = V.cross(sd, d), q = (x, y, z) => V.add(h, V.add(V.mul(sd, x), V.add(V.mul(u, y), V.mul(d, z)))); b.g().hull(G.dark, [q(-3.2, 2, -1), q(3.2, 2, -1), q(-3.2, -2, -1), q(3.2, -2, -1), q(-3.6, 2.4, 3), q(3.6, 2.4, 3), q(-3, -2.4, 3.4), q(3, -2.4, 3.4)]);
  for (let i = 0; i < 4; i++) { const x = (i - 1.5) * 1.75; b.g().prism(G.gun, q(x, 2.2, 2.4), q(x, 1.6, 5), 0.95, 0.9, { n: 4 }).prism(G.gun, q(x, 1.6, 5), q(x * 0.94, -1.8, 4.6), 0.9, 0.8, { n: 4, k: 0.4 }); }
}

export function finni(b, p, o) {
  const gear = o.gear, c = smooth(clamp(p.c)); const hs = { ...FS }; let q = p;
  const d = V.norm(p.wep); if ((gear === 'gun' || gear === 'rifle') && c > 0.4) { const s0 = skeleton(p, hs); q = { ...p, hLabs: V.mix(s0.haL, V.add(s0.haR, V.mul(d, gear === 'gun' ? 19 : 22)).map((v, i) => v + (i === 1 ? (gear === 'gun' ? 7 : -2) : 0)), c) }; }
  const sk = skeleton(q, hs), wind = p.wind, U = sk.up;
  shroud(b, [G.wine], sk, { w: 7, n: 4, len: 28, wind: wind + 4, t: p.t, back: 7, flare: 0.5, fat: 1.5 });
  for (const s of [-1, 1]) leg(b, sk, s); if (o.jet) for (const a of [sk.anR, sk.anL]) b.g().curl(M.cyan, V.add(a, [0, 1, -5]), V.add(a, [0, 2, -10]), V.add(a, [0, 1, -17 - sin(p.t * TAU * 2) * 3]), 2.8, { root: 1, full: 0.1 });
  // Panzerschürze: zwei Reihen spitz zulaufender Platten
  b.g().prism(G.dark, U([0, -2, 0]), U([0, 8, 0]), 7.6, 7.2, { n: 8 }); for (const a of [-1.30, -0.44, 0.44, 1.30, 2.35, -2.35]) for (let i = 0; i < 2; i++) { const ex = sk.tilt([cos(a), 0, -sin(a)]), ey = sk.tilt(V.norm([sin(a) * 0.34, 1, cos(a) * 0.34])), ez = sk.tilt([sin(a), 0, cos(a)]), c0 = U([sin(a) * (9.6 + i * 1.8), -1.2 - i * 4.8, cos(a) * (7.8 + i * 1.8)]), Q = (x, y, z) => V.add(c0, V.add(V.mul(ex, x), V.add(V.mul(ey, y), V.mul(ez, z)))); b.g().hull(i ? G.gun : G.wine, [Q(-3.5, 3, 0), Q(3.5, 3, 0), Q(-3.9, -2.6, 0.4), Q(3.9, -2.6, 0.4), Q(0, -3 - i * 1.8, 1), Q(0, 1, 1.8), Q(0, 0, -1)]); }
  // Harnisch: schmale Taille, kantige Brust mit der Ofenklappe
  b.g().hull(G.gun, [[-8, 5, -5.4], [8, 5, -5.4], [-8.2, 5, 4.6], [8.2, 5, 4.6], [0, 5, 7.6], [-11, 13, -6], [11, 13, -6], [-10.4, 13, 7], [10.4, 13, 7], [0, 12, 10.4]].map(U)); b.g().hull(G.gun, [[-13, 24.4, -5.6], [13, 24.4, -5.6], [-12.6, 24.6, 4], [12.6, 24.6, 4], [-11, 11.4, 7.4], [11, 11.4, 7.4], [0, 25, 8.4], [0, 11, 11], [-11.6, 13, -7], [11.6, 13, -7]].map(U)); b.g().prism(G.wine, U([0, 6.4, 0]), U([0, 9, 0]), 8.8, 9.2, { n: 8 });
  for (const s of [-1, 1]) b.g().hull(P.gold, mir(s, [[4.4, 25.4, 8.4], [13, 25, 3], [12.4, 22.8, 4.2], [5, 23, 9.4], [8, 24, 5]]).map(U));
  const hot = 1 + 0.12 * sin(p.t * TAU * 2), z = v => U([v[0], 16.6 + v[1], v[2]]); b.g().prism(P.gold, z([0, 0, 7]), z([0, 0, 11.6]), 5.6, 5.4, { n: 8, up: sk.tx[1] }); b.g().prism(M.ember, z([0, 0, 10]), z([0, 0, 12.0]), 4.2 * hot, 4.1 * hot, { n: 8, up: sk.tx[1] }); for (const y of [-2.2, 0, 2.2]) b.g().prism(G.dark, z([-4.4, y, 12.3]), z([4.4, y, 12.3]), 0.62, 0.62, { n: 4 }); b.g().prism(G.dark, z([4.9, 1.6, 12]), z([4.9, -1.6, 12]), 0.9, 0.9, { n: 4 }); b.light(z([0, 0, 18]), '#ff9a3c', 22, 0.85);
  // Tornister mit Ofenrohr
  b.g().hull(G.dark, [[-9, 23, -7], [9, 23, -7], [-9.4, 7, -6.5], [9.4, 7, -6.5], [-7.6, 22, -15.4], [7.6, 22, -15.4], [-8, 9, -14.6], [8, 9, -14.6]].map(U)); b.g().prism(P.gold, U([-9.6, 20.6, -11]), U([9.6, 20.6, -11]), 1.0, 1.0, { n: 4 }); for (const s of [-1, 1]) shard(b, M.cyan, U([s * 4.6, 12, -15.4]), 1.7); const pipe = [U([6, 20, -12]), U([7.4, 30, -13]), U([10, 35.4, -14])]; b.g().prism(G.dark, pipe[0], pipe[1], 2.3, 2.2, { n: 6 }).prism(G.dark, pipe[1], pipe[2], 2.2, 2.3, { n: 6, k: 0.6 }); b.g().prism(P.gold, V.mix(pipe[1], pipe[2], 0.72), V.mix(pipe[1], pipe[2], 0.98), 2.9, 3.0, { n: 6 }); fumes(b, pipe[2], p.t, 2, 8, 0.9, 0.2, P.steam);
  for (const s of [1, -1]) arm(b, sk, s);
  const h = sk.haR, side = V.norm(V.cross(Math.abs(d[1]) > 0.9 ? [0, 0, 1] : [0, 1, 0], d)), upv = V.cross(d, side), at = (f, u = 0, v = 0) => V.add(h, V.add(V.mul(d, f), V.add(V.mul(side, u), V.mul(upv, v)))), slab = (m, f0, f1, u, v0, v1, e = 0.8) => b.hull(m, [f0, f1].flatMap(f => [[-u, v0], [u, v0], [-u, v1], [u, v1]].map(([x, y]) => at(f, x, y))).concat([at((f0 + f1) / 2, u + e, (v0 + v1) / 2), at((f0 + f1) / 2, -u - e, (v0 + v1) / 2)]), { soft: 2 });
  let tip = V.add(h, V.mul(V.norm(V.sub(h, sk.elR)), 6));
  if (gear === 'gun' && c > 0.05) {          // Gatling: Trommel, sechs Läufe, Tragegriff, Patronengurt
    const L = 34 * c; b.g(); slab(G.dark, -7, 8, 4.6, -4, 6); b.g(); slab(P.gold, -5.2, -3, 5.2, -4.5, 6.4, 0.2); b.g().prism(G.gun, at(6.6), at(12), 5.8, 5.6, { n: 8 }); b.g().prism(G.dark, at(3, 0, 5), at(3, 0, 9.4), 1.1, 1.1, { n: 4 }).prism(G.dark, at(2.4, 0, 9.4), at(15.6, 0, 9.4), 1.3, 1.3, { n: 4 }).prism(G.dark, at(15, 0, 9.4), at(15, 0, 4), 1.1, 1.1, { n: 4 });
    b.g(); for (let i = 0; i < 6; i++) { const a = p.b + i / 6 * TAU; b.cap(M.steel, at(11, cos(a) * 3.5, sin(a) * 3.5), at(12 + L, cos(a) * 3.5, sin(a) * 3.5), 1.3, 1.2, { bands: [[0.95, 1.01, M.dark]] }); }
    b.g().ring(P.gold, at(12 + L * 0.45), d, 4.6, 0.9).ring(P.gold, at(12 + L * 0.90), d, 4.6, 1.0); b.g().prism(M.cyan, at(-1, 5.6, 1), at(6, 5.6, 1), 0.7, 0.7, { n: 4 });
    const belt = [at(0, -5, -1), at(-6, -8, -9), U([-9, 2, -8]), U([-7, 9, -13])]; b.g(); for (let i = 0; i < 12; i++) { const f = i / 11 * 3, k = Math.min(Math.floor(f), 2), e = V.mix(belt[k], belt[k + 1], f - k); b.prism(P.gold, V.add(e, [-1.8, 0, 0]), V.add(e, [2.2, 0, 0.4]), 1.0, 0.5, { n: 5 }); }
    tip = at(14 + L);
    if (p.a > 0) { const k = p.a, z = 7 + 10 * k; b.g().cap(M.flash, tip, V.add(tip, V.mul(d, z * 1.7)), 4.2 * k + 1, 0.4); for (let i = 0; i < 6; i++) { const a = p.b * 2 + i / 6 * TAU; b.cap(M.flash, V.add(tip, V.mul(d, 1)), V.add(at(16 + L + z * 0.55), V.add(V.mul(side, cos(a) * z * 0.75), V.mul(upv, sin(a) * z * 0.75))), 2.0 * k, 0.3, { k: 1 }); } b.light(V.add(tip, V.mul(d, 4)), '#ffb040', 64 * k + 16, 1.0 * k);
      const e = at(4, -7 - p.b * 7, 6 + sin(p.b * 3) * 6); b.g().prism(P.gold, e, V.add(e, [-2.4, 1.6, 0.6]), 0.9, 0.7, { n: 5 }); }
    if (o.smoke) fumes(b, tip, p.t, 2, 22 * c, 1.6 * c, 0.4, P.steam);
  }
  if (gear === 'rifle' && c > 0.05) {        // Strahlgewehr: zwei Schienen, dazwischen sammelt sich das Licht
    const L = 44 * c; b.g(); slab(G.gun, -10, 11, 2.6, -3.6, 4.8); b.g().hull(G.dark, [at(-17, -1.8, -6), at(-17, 1.8, -6), at(-17, -1.8, 3.6), at(-17, 1.8, 3.6), at(-7, -2, -3), at(-7, 2, -3), at(-7, -2, 4), at(-7, 2, 4)]); b.g(); slab(P.gold, 7.8, 10.2, 3.2, -4.2, 5.4, 0.2); b.g().prism(G.dark, at(-2, 0, 7), at(8, 0, 7), 1.6, 1.6, { n: 6 }); shard(b, M.cyan, at(9, 0, 7), 1.5);
    for (const s of [-1, 1]) b.g().blade(M.steel, at(9, 0, s * 3.2), at(9 + L, 0, s * 2.8), upv, 2.0, 1.7, { tip: 9 }); const k = p.a; b.g().cap(M.cyan, at(9), at(9 + L * 0.94), 0.7 + k * 0.9, 0.5 + k * 0.9); for (let i = 0; i < 3; i++) b.g().prism(P.gold, at(14.2 + i * 11 * c), at(15.8 + i * 11 * c), 4.6, 4.6, { n: 6 });
    tip = at(12 + L); b.g().ball(M.cyan, tip, 1 + k * 4.2); if (k > 0.5) for (let i = 0; i < 3; i++) b.g().ring(M.cyan, at(12 + L - i * 3), V.norm(V.add(d, V.mul(side, sin(p.b + i * 2) * 0.5))), 5 + i * 2 + k * 2, 0.5); b.light(tip, '#40e0ff', 26 + k * 34, 0.5 + k * 0.6);
  }
  if (gear === 'pod' && c > 0.05) {          // Raketenkästen klappen über beide Schultern
    for (const s of [-1, 1]) { const a = lerp(-1.9, 0.42, c), f = v => rotX(-a)(v), o0 = U([s * 15.5, 26, -4]), B = v => V.add(o0, sk.tilt(f(v))), az = sk.tilt(f([0, 0, 1])), box = (m, x, y0, y1, z0, z1) => b.g().hull(m, [z0, z1].flatMap(z => [[-x, y0, z], [x, y0, z], [-x, y1, z], [x, y1, z]].map(B)), { soft: 2.4 }); b.g().prism(G.dark, U([s * 9, 20, -9]), o0, 2.3, 2.3, { n: 6 }); box(G.gun, 6.8, -1.8, 11.8, -7.4, 15); box(P.gold, 7.3, -2.3, 12.3, 12.4, 14.8); box(G.wine, 3, 11.6, 12.8, -6, 10);
      for (let i = 0; i < 4; i++) { const t0 = B([(i % 2 ? 3 : -3), 2 + (i > 1 ? 6 : 0), 14.8]); b.g().prism(P.hole, V.sub(t0, V.mul(az, 1)), V.add(t0, V.mul(az, 0.8)), 2.3, 2.3, { n: 8 }); spike(b.g(), M.ember, t0, V.add(t0, V.mul(az, 2.6)), 1.4); const n = Math.floor(p.a); if (n > 0 && (i + (s > 0 ? 4 : 0)) % 6 === (n - 1) % 6) { b.g().cap(M.flash, t0, V.add(t0, V.mul(az, 16)), 4.6, 0.6); b.light(V.add(t0, V.mul(az, 6)), '#ffb040', 44, 1); } }
      if (s > 0) tip = B([0, 5, 18]); }
  }
  if (gear === 'spear' && c > 0.05) {        // Naginata aus gebündeltem Licht
    const L = 50 * c; b.g().cap(M.arcane, at(-L * 0.9), at(L * 0.72), 1.3, 1.3); b.g().blade(M.arcane, at(L * 0.70), at(L * 1.12), upv, 4.6 * c, 1.6, { tip: 2.4, curve: 4 }); b.g().prism(P.gold, at(L * 0.68), at(L * 0.72), 3.2, 3.2, { n: 6 }); for (let i = 0; i < 3; i++) b.g().ring(M.runeV, at(L * (0.2 - i * 0.35)), d, 3.4 + sin(p.t * TAU + i) * 0.8, 0.5); tip = at(L * 1.1); b.light(at(L * 0.6), '#a860ff', 40, 0.9 * c).light(at(0), '#a860ff', 22, 0.6 * c);
  }
  if (gear === 'call') { tip = V.add(h, [0, 9, 0]); b.g().prism(G.dark, h, V.add(h, [0, 6, 0]), 3.8, 4.8, { n: 6 }).prism(P.gold, V.add(h, [0, 5.4, 0]), V.add(h, [0, 7, 0]), 5.2, 5.2, { n: 6 }); if (p.a > 0) { b.g().ball(M.cyan, tip, 2.4 + p.a * 1.8); for (let i = 0; i < 3; i++) b.g().ring(M.cyan, V.add(tip, [0, i * 4 - 2, 0]), [0.2 * sin(p.t * TAU + i), 1, 0.2], 6 + i * 2, 0.6); b.light(tip, '#40e0ff', 46, p.a * 0.8); } }
  if (gear === 'mend' && p.a > 0) { const m0 = V.mul(V.add(sk.haR, sk.haL), 0.5); tip = V.add(m0, [0, 0, 5]); b.g().ball(M.cyan, tip, 1.5 + p.a * 2.6); for (let i = 0; i < 2; i++) b.g().ring(M.cyan, tip, V.norm([sin(p.t * TAU + i * 2), 1, cos(p.t * TAU + i * 2)]), 7 + i * 3, 0.6); b.light(tip, '#40e0ff', 38, p.a * 0.7); }
  b.mark('tip', tip).mark('hilt', gear === 'gun' || gear === 'rifle' ? at(0) : h);
  // Sode: drei übereinandergeschobene Schulterplatten
  for (const s of [-1, 1]) { const X = local(V.add(s < 0 ? sk.shR : sk.shL, sk.tilt([s * 1.4, 2.2, 0])), sk.tilt); for (let i = 0; i < 3; i++) { const u = i * 4.1, o0 = i * 1.5, w = 7.2 - i * 0.3; b.g().hull(i === 1 ? G.wine : G.gun, mir(s, [[-3 + o0, 5.4 - u, -w * 0.8], [-3 + o0, 5.4 - u, w * 0.8], [4.6 + o0, 5.0 - u, -w], [4.6 + o0, 5.0 - u, w], [7.4 + o0, -0.4 - u, -w - 0.4], [7.4 + o0, -0.4 - u, w + 0.4], [3.2 + o0, -0.6 - u, w + 0.6], [3.2 + o0, -0.6 - u, -w - 0.6], [8 + o0, 0.2 - u, 0]]).map(X)); } b.g().prism(P.gold, X([s * 4.4, 5.6, -7]), X([s * 4.4, 5.6, 7]), 0.9, 0.9, { n: 4 }); }
  // Kabuto: Helmglocke mit Graten, gestaffelter Nackenschutz, Hörner, rote Halbmaske
  const H = v => V.add(sk.head, sk.hf(v)); b.head = sk.head; const kopf = b.begin(), dome = [H([0, 12.6, -1])];
  for (let i = 0; i < 9; i++) { const a = i / 9 * TAU, x = sin(a), y = cos(a); dome.push(H([x * 10.6, 1.4, y * 11 - 0.4]), H([x * 8.6, 7.8, y * 9 - 0.6])); } b.g().hull(G.gun, dome); for (const a of [-0.55, 0.55, 1.5, -1.5]) b.g().curl(P.gold, H([sin(a) * 1.4, 12.6, cos(a) * 1.4 - 1]), H([sin(a) * 9, 11, cos(a) * 9 - 0.6]), H([sin(a) * 11, 3, cos(a) * 11.4 - 0.4]), 0.6, { root: 1, full: 0.5, end: 0.8 });
  for (let i = 2; i >= 0; i--) for (let j = -3; j <= 3; j++) { const a = j * 0.60, w = 0.33, r0 = 10 + i * 1.8, r1 = 12.8 + i * 2.1, y0 = 2.4 - i * 3.3, y1 = -2.2 - i * 3.4, e = (t, r, y) => H([sin(t) * r, y, -cos(t) * r - 0.6]); b.g().hull(i === 1 ? G.wine : G.gun, [e(a - w, r0, y0), e(a + w, r0, y0), e(a - w, r1, y1), e(a + w, r1, y1), e(a, r1 + 0.8, y1 - 0.4), e(a, r0 + 1.4, y0), e(a, r0 - 1, y0 - 1.6)]); }
  for (const s of [-1, 1]) b.g().hull(P.gold, mir(s, [[9.4, 3.4, 5.4], [14.6, 2.6, 3.6], [13.8, -2.8, 3.0], [9.8, -2.6, 4.6], [12, 0, 1.6]]).map(H));
  b.g().hull(P.hole, [[-7.6, 3.6, 6], [7.6, 3.6, 6], [-7.2, -4.4, 7], [7.2, -4.4, 7], [0, 3.6, 9.6], [0, -4.6, 10], [-6, 0, -2], [6, 0, -2]].map(H)); const lid = Math.max(p.eye, 0.22); b.g(); for (const s of [-1, 1]) b.hull(M.cyan, mir(s, [[1.5, 0.2 + 0.7 * lid, 10.3], [5.9, 0.4 + 1.5 * lid, 8.9], [6.0, 0.3 - 1.0 * lid, 8.8], [2.0, 0.1 - 1.3 * lid, 10.3], [4, 0.2, 7.4], [3.8, 0.2, 10.6]]).map(H), { soft: 1.4 }); b.light(H([0, 0, 17]), '#38d8e8', 13, 0.65);
  b.g().hull(G.wine, [[-8, -2.6, 5], [8, -2.6, 5], [-6.6, -9.6, 4], [6.6, -9.6, 4], [0, -3.0, 11.2], [-3.4, -11.2, 7], [3.4, -11.2, 7], [0, -6, 11.8], [-5.4, -3, 9.4], [5.4, -3, 9.4], [0, -8, 0]].map(H)).hull(G.wine, [[0, -1.8, 11.8], [-1.9, -4.8, 11.2], [1.9, -4.8, 11.2], [0, -4.6, 13.6], [0, -3, 9]].map(H), { k: 1.2 }); b.g().hull(P.hole, [[-4.4, -6.6, 9.8], [4.4, -6.6, 9.8], [-3, -8.4, 10], [3, -8.4, 10], [0, -6.4, 12.1], [0, -8.6, 11.4], [0, -7, 7]].map(H)); for (const s of [-1, 1]) spike(b.g(), P.bone, H([s * 2.9, -8.8, 10.6]), H([s * 3.3, -5.6, 12]), 0.9);
  b.g().hull(G.gun, [[-9.6, 3.2, 5.6], [9.6, 3.2, 5.6], [-7.6, 5.6, 7.6], [7.6, 5.6, 7.6], [0, 3.4, 14], [0, 6.4, 11.6], [-10, 4.6, 1], [10, 4.6, 1]].map(H)); b.g().prism(P.gold, H([0, 7.6, 9.4]), H([0, 8.0, 12.6]), 2.7, 2.3, { n: 6 }); for (const s of [-1, 1]) b.g().curl(P.gold, H([s * 1.4, 7.8, 11.2]), H([s * 15, 9.4, 10.4]), H([s * 12.2, 28, 4.4]), 2.1, { root: 1, full: 0.06 });
  b.resize(kopf, sk.neck, FS.k);
}
