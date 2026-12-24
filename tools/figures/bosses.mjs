// Die drei Plagen: Schlotbaron, Monopolfürst, Spalter. Hager, kantig, zersplittert:
// gebaut aus Platten (hull), kantigen Säulen (prism) und Klingen statt aus Kugeln.
// Antrieb d wie in monsters.mjs (wind, str, cast, rel, rec, fall, roar, br, t).
import { V, mat, rotX, rotY, rotZ, lerp, clamp } from './engine.mjs';
import { skeleton } from './rig.mjs';
import { ofuda } from './people.mjs';
import { M, hum, mane, shimenawa } from './monsters.mjs';

const TAU = Math.PI * 2, sin = Math.sin, cos = Math.cos, abs = Math.abs, max = Math.max;
export const P = {
  plate: mat('#07070c #14151d #282a37 #444858 #757a8e #c2c8d8', { metal: 0.20, edge: 0.30, line: 2 }), rust: mat('#100508 #2a0e12 #56211e #8e4028 #cc7840', { edge: 0.32, line: 2 }),
  char: mat('#070406 #160c10 #2e1a1a #523029 #84594a', { edge: 0.45, line: 2 }), ash: mat('#1c1214 #43302c #7a5e50 #b0917a #e2cdb2', { edge: 0.42, line: 2, lift: 0.06 }), bronze: mat('#160a06 #3a1c0c #6e3c14 #a86a24 #dca850', { metal: 0.25, edge: 0.35, line: 2 }), bone: mat('#241820 #55423e #94795f #ceb68a #f4e8c8', { edge: 0.40, line: 2 }),
  soot: mat('#0a0910 #1a1822 #2e2b3a #4a4658 #6e697e', { hair: 1, strand: 0.22, line: 1.6 }), rag: mat('#0e0308 #260710 #4c0e18 #7e1c20 #a83c30', { cloth: 0.8, line: 1.8 }), ragB: mat('#06050a #100e18 #201c2c #383248 #5a526c', { cloth: 0.8, line: 1.8 }),
  gold: mat('#241004 #56300a #9a6616 #d8a030 #ffe890', { metal: 0.30, edge: 0.35, line: 2 }), white: mat('#4e4a62 #8480a0 #c0bcd2 #e8e6f0 #ffffff', { lift: 0.10, edge: 0.35, line: 2.2, rim: 0.4 }), pale: mat('#3a3444 #766c80 #b0a4ae #d8d0d0 #f6f2ee', { lift: 0.06, edge: 0.35, line: 1.8 }),
  silk: mat('#06041a #100c30 #1e1850 #342c78 #5a52a8', { cloth: 0.5, edge: 0.25, line: 2 }), blood: mat('#1a040a #440a14 #7e1420 #b8242c #e8584c', { edge: 0.45, line: 2 }), ivory: mat('#5c5870 #9894ae #cfccdc #f0eef4 #ffffff', { lift: 0.12, edge: 0.32, line: 2, rim: 0.4 }),
  skin: mat('#1c0408 #46101a #7e2024 #b43c34 #e0705a', { edge: 0.45, line: 2 }), hairW: mat('#54506a #8a88a6 #bebcd2 #e6e6f2 #ffffff', { hair: 1, strand: 0.18, line: 1.8 }), hairB: mat('#040308 #0c0a14 #1a1626 #302a42 #544c6a', { hair: 1, strand: 0.18, line: 1.8 }),
};
const mir = (s, pts) => pts.map(p => [p[0] * s, p[1], p[2]]);
/** Örtliches Achsenkreuz: at([x, y, z]) in Vielfachen von r um o, gedreht mit f */
const local = (o, f, r = 1) => v => V.add(o, f(V.mul(v, r)));
/** Achsenkreuz längs einer Strecke: x quer, y von a nach c (0..1 -> Länge), z nach vorn */
function along(a, c, front = [0, 0, 1]) { const d = V.sub(c, a), y = V.norm(d); let z = V.sub(front, V.mul(y, V.dot(front, y))); z = V.len(z) < 0.05 ? [1, 0, 0] : V.norm(z); const x = V.cross(y, z); return v => V.add(V.add(a, V.mul(d, v[1])), V.add(V.mul(x, v[0]), V.mul(z, v[2]))); }
const spike = (b, m, a, c, r, o = {}) => b.prism(m, a, c, r, 0.25, { n: 4, ...o });
const plate = (b, m, at, pts, o) => b.hull(m, pts.map(at), o);
/** Zahnreihe: spitze Zähne zwischen zwei Punktreihen; from(u), to(u) für u = 0..1 */
function teeth(b, m, n, from, to, r) { for (let i = 0; i < n; i++) { const u = n > 1 ? i / (n - 1) : 0.5, a = from(u), c = to(u, i); b.g().prism(m, a, V.mix(a, c, 0.55 + 0.45 * abs(sin(i * 2.7 + 1))), r, 0.15, { n: 3 }); } }
/** Klauenhand: vier lange Klingenfinger und Daumen. dir Zeigerichtung, up Handrücken */
function talons(b, m, mt, h, dir, up, size, o = {}) {
  const d = V.norm(dir), s = V.norm(V.cross(d, up)), u = V.cross(s, d), sp = o.spread ?? 0.42, bent = o.bent ?? 0.75;
  b.g().hull(m, [[-0.42, 0.16, -0.1], [0.42, 0.16, -0.1], [-0.52, 0.10, 0.55], [0.52, 0.10, 0.55], [-0.36, -0.20, 0], [0.36, -0.20, 0], [-0.40, -0.16, 0.5], [0.40, -0.16, 0.5]].map(q => V.add(h, V.mul(V.add(V.add(V.mul(s, q[0]), V.mul(u, q[1])), V.mul(d, q[2])), size))));
  for (let i = 0; i < 5; i++) { const th = i === 4, x = th ? -0.55 : (i - 1.5) * 0.30, a = th ? -1.1 : (i - 1.5) * sp, root = V.add(h, V.mul(V.add(V.mul(s, x), V.mul(d, th ? 0.05 : 0.5)), size)), q = V.norm(V.add(V.mul(d, cos(a)), V.mul(s, sin(a)))), L = (th ? 0.55 : [0.8, 1, 0.96, 0.78][i]) * size;
    const k = V.add(root, V.add(V.mul(q, L * 0.8), V.mul(u, L * 0.32))), tip = V.add(k, V.mul(V.norm(V.sub(q, V.mul(u, bent))), L * 1.5)); b.g().prism(m, root, k, size * 0.15, size * 0.12, { n: 4, up: u }).prism(mt, V.mix(root, k, 0.86), tip, size * 0.14, 0.15, { n: 3, up: u }); }
}
/** Zerfetzter Umhang aus flachen, spitz auslaufenden Bahnen */
function shroud(b, mats, sk, o) {
  for (let i = 0; i < o.n; i++) { const u = i / (o.n - 1) * 2 - 1, len = o.len * (0.70 + 0.30 * abs(sin(i * 2.9 + 0.6))), pts = [], seg = 5; b.g();
    for (let j = 0; j <= seg; j++) { const f = j / seg, w = sin(o.t * TAU - f * 3 + i * 1.7) * (1.5 + o.wind * 0.10) * f * 2.4, out = o.wind * f ** 1.2; pts.push(V.add(sk.up([u * o.w * (1 + (o.flare ?? 0.5) * f), sk.S.torso * 0.92, -(o.back ?? 6) - (1 - u * u) * 3]), [w * 0.6, -Math.sqrt(max(1 - Math.min(out / o.len, 0.95) ** 2, 0.05)) * len * f, -out - w - f * 3])); }
    const r = (o.w / o.n) * (o.fat ?? 1.7); for (let j = 0; j < seg; j++) b.prism(mats[i % mats.length], pts[j], V.add(pts[j + 1], V.mul(V.norm(V.sub(pts[j + 1], pts[j])), j < seg - 1 ? 1.5 : 0)), r * (1 - j * 0.07), j === seg - 1 ? 0.3 : r * (1 - (j + 1) * 0.07), { n: 4, flat: 0.16, up: [1, 0, u * 0.5], k: 0.6 }); }
}
/** Rauchfahne: eine züngelnde Schwade, die spitz abreißt, daneben lose Fetzen */
function fumes(b, c, t, n, len, r, seed = 0) {
  const at = (v, k) => V.add(c, [sin(v * 6.4 - t * TAU + seed * 9 + k * 2.1) * 8 * v ** 0.8 - v * 16 + k * 6 * v, v * len * 1.35 * (1 - k * 0.22), -v * 9]), N = 12; b.g();
  for (let i = 0; i < N; i++) { const q = v => r * (0.62 + 0.55 * sin(Math.PI * Math.min(v * 1.25, 1)) + 0.16 * sin(v * 11 - t * TAU * 2)) * (1 - v ** 1.6 * 0.95); b.cap(P.soot, at(i / N, 0), at((i + 1) / N, 0), q(i / N), i === N - 1 ? 0.2 : q((i + 1) / N), { k: r * 0.8 }); }
  for (let i = 1; i < n; i++) { const f = (t + i / n + seed) % 1, k = i % 2 ? 1 : -1.3; b.g().curl(P.soot, at(0.25 + f * 0.55, k), at(0.38 + f * 0.6, k * 1.4), at(0.55 + f * 0.65, k), r * 0.75 * sin(Math.PI * f) * 0.7 + 0.3, { root: 0.1, full: 0.3 }); }
}
/** Glühende Splitter */
const shard = (b, m, c, r, turn = 0) => b.g().hull(m, [[r, 0, 0], [-r, 0, 0], [0, r * 1.5, 0], [0, -r * 1.5, 0], [0, 0, r * 0.6], [0, 0, -r * 0.6]].map(q => V.add(c, rotY(turn)(rotZ(turn * 0.6)(q)))));

/** Totenmaske aus Platten: Stirn, zornige Brauen, Jochbögen, Nasenloch, Fletschgebiss.
 *  o: m Knochen, tooth, eye, jaw 0..1, len Länge der Zähne, side nur eine Hälfte (-1/1) */
function deathMask(b, at, o) {
  const m = o.m, j = o.jaw ?? 0, S = o.side ? [o.side] : [-1, 1], J = v => { const q = rotX(j * 0.55)([v[0], v[1] + 0.30, v[2] - 0.05]); return at([q[0], q[1] - 0.30, q[2] + 0.05]); }, L = o.len ?? 0.26, mid = o.side ? 0.02 * o.side : 0;
  b.g(); for (const s of S) b.hull(M.hole, [[mid, 0.45, 0.55], [s * 0.62, 0.40, 0.38], [s * 0.60, -0.45, 0.30], [mid, -0.62, 0.58], [mid, 0.3, -0.2], [s * 0.5, 0, -0.2], [mid, -0.5, -0.1]].map(at));
  // Stirn, Brauen, Jochbögen, Nase und Oberkiefer wachsen ineinander, die Höhlen bleiben offen
  const K = { k: o.r * 0.20 }; b.g();
  for (const s of S) {
    const bone = pts => b.hull(m, mir(s, pts).map(at), K);
    bone([[0, 0.98, 0.30], [0.46, 0.92, 0.12], [0.76, 0.52, 0.05], [0.68, 0.36, 0.46], [0, 0.40, 0.82], [0, 0.80, 0.58], [0, 0.7, -0.3], [0.5, 0.6, -0.4]]);
    bone([[0.02, 0.18, 0.98], [0.02, 0.44, 0.84], [0.34, 0.40, 0.86], [0.84, 0.64, 0.40], [0.78, 0.40, 0.44], [0.34, 0.20, 0.88], [0.70, 0.5, 0.1]]);   // zornige Braue
    bone([[0.14, 0.00, 0.86], [0.44, -0.04, 0.76], [0.88, 0.18, 0.26], [0.84, -0.08, 0.20], [0.54, -0.36, 0.50], [0.18, -0.28, 0.84], [0.6, 0.0, -0.1]]);   // Jochbogen
    bone([[0, 0.26, 0.96], [0, -0.06, 1.14], [0.12, -0.10, 0.96], [0.09, 0.24, 0.86], [0, 0.1, 0.6]]);
    bone([[0, -0.22, 0.96], [0, -0.40, 0.95], [0.22, -0.24, 0.88], [0.24, -0.40, 0.83], [0.58, -0.22, 0.42], [0.55, -0.36, 0.36], [0, -0.3, 0.5]]);
  }
  b.g(); for (const s of S) b.hull(m, [[0, -0.72, 0.92], [0, -1.02, 0.80], [0.20, -0.72, 0.84], [0.22, -1.00, 0.68], [0.60, -0.52, 0.28], [0.52, -0.80, 0.22], [0.62, -0.30, 0.06], [0, -0.8, 0.4]].map(v => J([v[0] * s, v[1], v[2]])), K);
  for (const s of S) {
    const arc = (y, k = 1) => u => [s * lerp(0.05, 0.52, u) * k, y + u * u * 0.06, lerp(0.95, 0.44, u ** 1.4)], n = o.n ?? 6;
    teeth(b, o.tooth, n, u => at(arc(-0.34)(u)), (u, i) => at(V.add(arc(-0.34)(u), [0, -L * (i === 2 ? 1.7 : 1), 0.03])), (o.tr ?? 0.055) * o.r); teeth(b, o.tooth, n, u => J(arc(-0.76, 0.96)(u + 0.06)), (u, i) => J(V.add(arc(-0.76, 0.96)(u + 0.06), [0, L * (i === 1 ? 1.8 : 1), 0.02])), (o.tr ?? 0.055) * o.r);
    b.g().curl(o.eye, at([s * 0.20, 0.03, 0.72]), at([s * 0.36, 0.09, 0.70]), at([s * 0.56, 0.24, 0.52]), o.r * (o.pupil ?? 0.075), { root: 0.35, full: 0.35 });
  }
}
/** Kantiges Bein: Schenkel, Schiene mit Grat, Kniedorn, Klauenstiefel */
function limb(b, sk, side, o) {
  const R = side === 'R', h = R ? sk.hipR : sk.hipL, k = R ? sk.knR : sk.knL, a = R ? sk.anR : sk.anL, g = R ? -1 : 1, r = o.r ?? 8, T = along(h, k), S = along(k, a);
  b.g().prism(o.flesh, h, k, r, r * 0.66, { n: 5 }).prism(o.flesh, k, a, r * 0.62, r * 0.5, { n: 5 });
  b.g().hull(o.plate, [[-r * 1.1, 0.02, r * 0.5], [r * 1.1, 0.02, r * 0.5], [-r * 0.95, 0.72, r * 0.6], [r * 0.95, 0.72, r * 0.6], [0, 0.05, r * 1.6], [0, 0.86, r * 1.35], [g * r * 1.3, 0.3, -r * 0.4]].map(T));
  b.g().hull(o.plate, [[-r * 0.95, 0.06, r * 0.1], [r * 0.95, 0.06, r * 0.1], [0, 0.0, r * 1.5], [-r * 0.8, 0.86, r * 0.1], [r * 0.8, 0.86, r * 0.1], [0, 0.96, r * 1.0], [0, 0.35, r * 1.75]].map(S));
  spike(b.g(), o.trim, V.add(k, [0, -2, r * 0.7]), V.add(k, [g * r * 0.3, r * 1.5, r * 2.3]), r * 0.62); if (o.trim2) b.g().hull(o.trim2, [[-r * 1.05, 0.80, -r * 0.4], [r * 1.05, 0.80, -r * 0.4], [-r * 1.05, 0.90, -r * 0.4], [r * 1.05, 0.90, -r * 0.4], [0, 0.78, r * 1.5], [0, 0.92, r * 1.4]].map(S));
  const toe = R ? sk.p.toeR : sk.p.toeL, F = v => V.add(a, rotX(-toe)(V.mul(v, r / 8))); b.g().hull(o.plate, [[-6, 5, -6], [6, 5, -6], [-8, -3.4, -9], [8, -3.4, -9], [-9, -3.4, 11], [9, -3.4, 11], [-4, 4, 9], [4, 4, 9]].map(F)); for (const x of [-6, 0, 6]) spike(b.g(), o.claw, F([x, -0.5, 9]), F([x * 1.25, -3.2, 21 - abs(x) * 0.4]), r * 0.34);
}

/** Schlotbaron: verkohlter Eisen-Oni. Sein Brustkorb ist ein offener Ofen, die Rippen sind das Maul */
export function baron(b, d) {
  const p = hum(d, { hip: [0, -7, -4], lean: 0.28, headP: -0.10, fR: [-10, 0, -8], fL: [10, 0, 9], hR: [-28, 23, 15], hL: [28, 25, 17] }, { W: { twist: -0.75, lean: -0.06, hip: [0, -5, -10], hR: [-24, 72, -14], hL: [22, 34, 28] }, S: { twist: 0.62, lean: 0.62, hip: [0, -12, 11], fL: [10, 0, 19], hR: [-2, 27, 46], hL: [28, 36, -8] }, C: { lean: 0.58, headP: 0.1, hip: [0, -14, 0], hR: [-19, 24, 29], hL: [19, 24, 29] }, X: { lean: -0.24, headP: -0.30, hip: [0, -4, 0], hR: [-37, 60, 4], hL: [37, 60, 4] }, R: { lean: -0.12, headP: -0.34, hip: [0, -5, -2], hR: [-36, 58, 8], hL: [36, 58, 8] } });
  const sk = skeleton(p, { leg: 58, torso: 66, sh: 35, head: 22, arm: 47, hipw: 14, neck: 9 }), B = sk.up, heat = 1 + d.go * 0.6 + d.roar * 0.8 + d.cast * 0.7, open = d.roar * 0.9 + d.go * 0.5 + d.cast * 0.6 + (d.br * 0.5 + 0.5) * 0.12;
  shroud(b, [P.rag, P.ragB, P.rag], sk, { w: 34, n: 11, len: 104, wind: p.wind + 9, t: d.t, back: 20, flare: 0.45 });
  for (const s of ['R', 'L']) limb(b, sk, s, { flesh: P.char, plate: P.plate, trim: P.rust, trim2: P.rust, claw: P.bone, r: 9.5 });
  // Becken, Wirbelsäule, Rückwand des Ofens
  b.g().hull(P.plate, [[-21, 8, -10], [21, 8, -10], [-23, 6, 9], [23, 6, 9], [-13, -10, 11], [13, -10, 11], [0, -19, 12], [0, -8, -12], [0, 10, 14]].map(B)); for (const s of [-1, 1]) b.g().hull(P.rust, mir(s, [[10, 5, 12], [26, 7, 5], [30, -16, 9], [18, -26, 15], [9, -14, 17], [20, 0, 2]]).map(B));
  b.g().prism(P.char, B([0, 0, -7]), B([0, 62, -14]), 7, 8, { n: 5 }); b.g().hull(P.char, [[-30, 60, -12], [30, 60, -12], [-31, 38, -14], [31, 38, -14], [-14, 12, -10], [14, 12, -10], [0, 58, -26], [0, 20, -18], [-22, 60, -4], [22, 60, -4]].map(B));
  // Glut und eine gefangene Seele
  for (const [x, y, z, r] of [[-13, 28, 0, 8], [12, 30, -1, 9], [0, 18, 3, 9], [-6, 42, -3, 8], [9, 46, -4, 7], [0, 30, 0, 11]]) shard(b, r > 8 ? M.ember : M.rageD, B([x, y + sin(d.t * TAU + x) * 1.4, z]), r * (0.86 + heat * 0.14), x + y);
  deathMask(b, local(B([0, 35 + d.br, 11 + open * 5]), v => sk.tilt(rotX(-0.1)(v)), 12), { m: P.char, tooth: P.bone, eye: M.goldG, jaw: 0.5 + open * 0.8, r: 12, n: 4, pupil: 0.12 }); b.light(B([0, 30, 34]), '#ff6a18', 56, 0.8 * heat);
  // Rippen: greifen von beiden Seiten wie Zähne ineinander
  for (const s of [-1, 1]) for (let i = 0; i < 5; i++) { const y = 57 - i * 10.5, w = 33 - i * 2.6 - (i === 0 ? 2 : 0), q = [[5, y + 5, -16], [w, y + 3, -9], [w + 2 + open * 6, y - 4, 10], [lerp(9 + i * 0.8, 25, open), y - 10 + (s > 0 ? 2.5 : 0), 27 - i * 1.6 + open * 5]].map(v => B([v[0] * s, v[1], v[2]])), up = sk.tilt([0, 1, 0.1]); b.g().prism(P.plate, q[0], q[1], 3.6, 4.6, { n: 4, up, flat: 0.62 }).prism(P.plate, q[1], q[2], 4.8, 4.6, { n: 4, up, flat: 0.62, k: 0.8 }).prism(P.plate, q[2], q[3], 4.6, 0.4, { n: 4, up, flat: 0.62, k: 0.8 }); }
  b.g().hull(P.plate, [[-33, 62, -14], [33, 62, -14], [-27, 70, 0], [27, 70, 0], [-15, 61, 20], [15, 61, 20], [0, 50, 25], [0, 66, -20]].map(B)); b.g().hull(P.rust, [[-11, 62, 19], [11, 62, 19], [-6, 55, 24], [6, 55, 24], [0, 44, 28], [0, 58, 16]].map(B));
  shimenawa(b, B([0, 9, 0]), sk.tx, 23, 15, 2.6, d.t, 3);
  // Schiefe Schlote mit gezackten Rändern
  for (const [x, z, h, r, lean, seed] of [[-25, -18, 52, 7.4, -0.20, 0.1], [-12, -25, 30, 5.4, -0.05, 0.35], [24, -20, 40, 6.8, 0.26, 0.6], [10, -26, 58, 5.8, 0.10, 0.8]]) { const g = u => B([x + lean * u * h + sin(u * 4 + seed * 9) * 3, 56 + u * h, z - 5 * u]), top = g(1); b.g().prism(P.rust, g(0), g(0.42), r, r * 1.08, { n: 6 }).prism(P.plate, g(0.40), g(0.74), r * 0.92, r * 0.86, { n: 6, bands: [[0.3, 0.42, M.rageD]] }).prism(P.rust, g(0.72), top, r, r * 1.2, { n: 6 }); for (let i = 0; i < 5; i++) { const a = i / 5 * TAU + seed, o = sk.tilt([sin(a) * r * 1.05, -1, cos(a) * r * 1.05]); spike(b.g(), P.rust, V.add(top, o), V.add(V.add(top, V.mul(o, 1.3)), sk.tilt([0, 5 + (i % 3) * 3, 0])), r * 0.42); } b.g().prism(M.ember, V.add(top, [0, -1, 0]), V.add(top, [0, 1.2, 0]), r * 0.86, r * 0.7, { n: 6 }); b.light(V.add(top, [0, 4, 0]), '#ff7a20', 18, 0.7); fumes(b, V.add(top, [0, 2, 0]), d.t, 3, 34 * (0.9 + heat * 0.1), r * 0.72, seed); }
  for (const s of ['L', 'R']) {
    const g = s === 'R' ? -1 : 1, S = s === 'R' ? sk.shR : sk.shL, e = s === 'R' ? sk.elR : sk.elL, h = s === 'R' ? sk.haR : sk.haL, X = local(S, sk.tilt), q = V.norm(V.sub(h, e)), wr = V.sub(h, V.mul(q, 4)), G = along(e, wr, sk.tilt([0, 0.3, 1]));
    b.g().prism(P.char, S, e, 8, 6, { n: 5 }); spike(b.g(), P.rust, e, V.add(e, V.add(V.mul(q, -17), [g * 6, 0, -8])), 6);
    // Kesselarm mit Glutschlitzen
    b.g().prism(P.plate, V.mix(e, wr, 0.06), V.mix(e, wr, 0.56), 9, 13, { n: 6, bands: [[0.62, 0.74, M.rageD]] }).prism(P.rust, V.mix(e, wr, 0.54), V.mix(e, wr, 0.70), 14.4, 13.6, { n: 6 }).prism(P.plate, V.mix(e, wr, 0.68), wr, 12.4, 9.6, { n: 6, bands: [[0.34, 0.50, M.rageD]] }); for (let i = 0; i < 3; i++) spike(b.g(), P.plate, G([g * 10, 0.20 + i * 0.22, 2]), G([g * (25 - i * 3), 0.02 + i * 0.20, 2]), 4);
    talons(b, P.char, P.bone, h, V.add(q, [0, -0.12, 0.10]), V.norm(V.add([g * 0.2, 0.5, 0.8], V.mul(q, -0.2))), 19, { bent: 0.7 });
    // Schulter: übereinandergeschobene, gerissene Platten mit Dornen
    for (let i = 0; i < 4; i++) { const o = i * 6.4, w = 19 - i * 1.6; plate(b.g(), i % 2 ? P.rust : P.plate, X, mir(g, [[-9 + o * 0.8, 15 - o * 1.0, -w * 0.7], [-9 + o * 0.8, 15 - o * 1.0, w * 0.7], [10 + o * 0.7, 19 - o * 1.25, 0], [22 + o * 0.55, 6 - o * 1.35, -w * 0.8], [24 + o * 0.55, 1 - o * 1.35, w * 0.55], [30 + o * 0.5, -7 - o * 1.3, -w * 0.1], [12 + o * 0.5, -5 - o * 1.0, w * 1.25], [2 + o * 0.6, 4 - o * 0.9, w * 1.0], [6 + o * 0.5, 0 - o * 0.9, -w * 1.15]])); }
    for (const [x, z, L] of g < 0 ? [[4, 6, 24], [14, -2, 32], [20, 8, 18]] : [[6, 4, 12], [15, 0, 28]]) spike(b.g(), P.bone, X([g * x, 15, z]), X([g * (x + L * 0.62), 15 + L, z - 6]), 4.6);
  }
  // Kopf: Totenmaske unter einem krummen, geborstenen Zylinder
  const f = sk.hf, R = 25, F = local(sk.head, f), jaw = 0.12 + d.go * 0.7 + d.roar * 1.1 + d.cast * 0.4, ash = { ...P.ash }; b.paint(ash, sk.head, sk.ax, R, (x, y, z) => { if (z < 0.1) return null; for (const [a, k, lo, hi] of [[0.22, 0.10, 0.30, 1.0], [-0.52, 0.12, -0.3, 0.75], [0.60, -0.14, -0.5, 0.1]]) { const e = abs(x - a - k * (y - lo) - sin(y * 13 + a * 7) * 0.035); if (y > lo && y < hi && e < 0.030) return e < 0.013 ? '#ffb050' : '#a83210'; } return null; });
  for (let i = 0; i < 15; i++) { const a = lerp(-2.5, 2.5, i / 14), w = sin(d.t * TAU + i) * 3; b.g().curl(P.hairB, F([sin(a) * 15, 13, -cos(a) * 13 - 1]), F([sin(a) * 26 + w, -8, -cos(a) * 20 - 6]), V.add(F([sin(a) * 27, -26, -cos(a) * 22 - 8]), [w * 2, -14 - (i % 3) * 7, -p.wind * 0.6]), 4.6, { root: 0.9, full: 0.2 }); }
  deathMask(b, local(V.add(sk.head, f([0, -1, 4])), f, R), { m: ash, tooth: P.bone, eye: M.ember, jaw, r: R, n: 7, len: 0.34, pupil: 0.095 }); for (const s of [-1, 1]) b.g().curl(P.bone, F([s * 11, -16, 21]), F([s * 22, -17, 27]), F([s * 20, 5, 30]), 3.0, { root: 1, full: 0.1 }); for (const s of [-1, 1]) for (let i = 0; i < 2; i++) b.g().curl(P.hairB, F([s * (15 + i * 5), 18, 14 - i * 5]), F([s * (24 + i * 4), 4, 20 - i * 6]), F([s * (19 + i * 6), -20 - i * 9, 17 - i * 6]), 2.0, { root: 1, full: 0.1 });
  const brim = []; for (let i = 0; i < 11; i++) { const a = i / 11 * TAU, r = 27 + sin(i * 4.1) * 5; brim.push(F([sin(a) * r, 22 + sin(a * 2 + 1) * 1.8, cos(a) * r - 3]), F([sin(a) * r * 0.8, 25, cos(a) * r * 0.8 - 3])); } b.g().hull(P.plate, brim);
  const hat = [[0, 23, -3], [1.5, 36, -4], [-4, 50, -6], [4, 69, -13]].map(F); b.g().prism(P.plate, hat[0], hat[1], 14.6, 13.4, { n: 7, bands: [[0.12, 0.40, M.rageD]] }); b.g().prism(P.plate, V.add(hat[1], f([0, 5 + jaw * 2, 0])), hat[2], 13.6, 12.6, { n: 7 }).prism(P.plate, hat[2], hat[3], 12.4, 15.4, { n: 7, bands: [[0.80, 1.01, P.rust]] }); b.g().prism(M.ember, hat[1], V.add(hat[1], f([0, 6 + jaw * 2, 0])), 10.5, 10.5, { n: 7 });
  for (let i = 0; i < 9; i++) { const a = -1.9 + i / 8 * 3.8, u = f([sin(a) * 13, 0, cos(a) * 13]); spike(b.g(), P.bone, V.add(V.add(hat[1], u), f([0, 6.4 + jaw * 2, 0])), V.add(V.add(hat[1], V.mul(u, 1.04)), f([0, 0.6, 0])), 1.7, { n: 3 }); }
  for (let i = 0; i < 6; i++) { const a = i / 6 * TAU, o = f([sin(a) * 14, -1, cos(a) * 14]); spike(b.g(), P.rust, V.add(hat[3], o), V.add(V.add(hat[3], V.mul(o, 1.22)), f([0, 5 + (i % 3) * 4, 0])), 5); } b.g().prism(M.ember, hat[3], V.add(hat[3], f([0, 1, 0])), 12.6, 12, { n: 7 }); b.light(V.add(hat[3], [0, 6, 0]), '#ff7a20', 24, 0.7); fumes(b, V.add(hat[3], [0, 2, 0]), d.t, 4, 40 * (0.9 + heat * 0.1), 8, 0.45);
  ofuda(b, F([10, 31, 12]), f([0.15, 1, 0]), f([0.3, 0, 1]), 1.5); b.light(F([0, 0, 30]), '#ff6a18', 24, 0.6).mark('face', F([0, 3, 17]));
}

/** Schweif aus überlappenden Klingenschuppen entlang der Punkte, am Ende eine weiße Hakenklinge */
export function bladeTail(b, pts, m, hook, size = 1) {
  const n = pts.length - 1; for (let j = 0; j < n - 1; j++) {
    const q = j / n, e = V.sub(pts[j + 1], pts[j]), dn = V.norm(e), sd = V.norm(V.cross(dn, [0, 0.12, 1])), fr = V.cross(sd, dn), w = (2.2 + 5.2 * sin(Math.PI * (0.06 + q * 0.80))) * size, at = (x, l, z) => V.add(pts[j], V.add(V.mul(sd, x), V.add(V.mul(e, l), V.mul(fr, z * size))));
    if (j === n - 2) { b.g().hull(P.white, [at(-w, -0.1, 0), at(w, -0.1, 0), at(0, 0, 2.6), at(0, 0, -2), at(hook * w * 0.9, 1.0, 0), at(-hook * w * 0.4, 1.3, 0), at(hook * 9 * size, 2.5, 0)]); continue; }
    b.g().hull(m, [at(-w * 0.7, -0.25, -0.5), at(w * 0.7, -0.25, -0.5), at(-w * 1.1, 0.75, 1.0), at(w * 1.1, 0.75, 1.0), at(0, 0.1, 3.0), at(0, 1.55, 3.0), at(0, 0.5, -2.4)]); for (const s of [-1, 1]) b.hull(m, [at(s * w * 0.6, 0.1, 0), at(s * w * 0.9, 0.85, 1), at(s * w * 0.5, 0.8, 1.8), at(s * w * 0.6, 0.6, -1), at(s * w * 1.75, 1.35, 0.4)]);
  }
}

/** Monopolfürst: Fuchsdämon in Hoftracht. Weiße Schnauzenmaske voller Goldnadeln, neun Klingenschweife */
export function prinz(b, d) {
  const y = 6 + d.br * 2 - d.fall * 6, p = hum(d, { hip: [0, y, 0], lean: 0.10, headP: 0.06, headY: 0.10, fR: [-5, y * 0.6, -3], fL: [5, y * 0.6, 5], hR: [-17, 40, 20], hL: [23, 45, 15], wep: [-0.35, 1, 0.25], wind: 2 }, { W: { twist: -0.9, lean: -0.06, hip: [0, y, -7], hR: [-24, 66, -16], hL: [18, 50, 22], wep: [-0.7, 0.6, -0.6] }, S: { twist: 0.75, lean: 0.42, hip: [0, y - 4, 10], fL: [6, 0, 20], hR: [4, 44, 38], hL: [26, 42, -10], wep: [0.8, 0.1, 0.8] }, C: { lean: -0.06, headP: -0.12, hR: [-15, 55, 20], hL: [18, 86, 8], wep: [-0.2, 1, 0.2] }, X: { lean: 0.26, hR: [-26, 52, 6], hL: [8, 54, 38], wep: [-0.9, 0.5, 0] }, R: { lean: -0.10, headP: -0.2, hR: [-33, 64, 8], hL: [33, 64, 8], wep: [-0.6, 1, 0] } });
  const sk = skeleton(p, { leg: 66, torso: 50, sh: 17, head: 19, arm: 37, hipw: 9, neck: 13 }), B = sk.up, f = sk.hf, R = 21, F = local(sk.head, f), jaw = 0.10 + d.roar * 1.0 + d.go * 0.6 + d.cast * 0.3 + (d.br * 0.5 + 0.5) * 0.05;
  // Neun Schweife aus Klingengliedern, an der Spitze ein Haken
  for (let i = 0; i < 9; i++) {
    const a = (i - 4) * 0.33 * (1 + d.up * 0.18), L = 112 - abs(i - 4) * 6, pts = [], n = 8; for (let j = 0; j <= n; j++) { const q = j / n, w = sin(d.t * TAU - q * 3.4 + i * 0.8) * 6 * q, bow = a * (0.45 + q * 0.75) + (i === 4 ? 0.2 : Math.sign(i - 4) * 0.22) * q ** 3; pts.push(V.add(sk.up([0, -2, -9]), [sin(bow) * L * q + w, cos(bow) * L * q * 0.98 - 12 * q * (1 - q), -15 - q * 12 - abs(i % 2) * 7])); }
    bladeTail(b, pts, i % 2 ? P.bronze : P.gold, Math.sign(i - 3.9));
  }
  // Gewand: harte Bahnen mit ausgefransten Enden, dazwischen Dunkel
  b.g().prism(M.hole, B([0, 10, 0]), [sk.hip[0], 6, sk.hip[2] - 2], 9, 20, { n: 8 });
  for (let ring = 0; ring < 3; ring++) for (let i = 0; i < 9; i++) { const a = (i + ring * 0.5) / 9 * TAU, c = cos(a), s = sin(a), w = 0.40, sway = sin(d.t * TAU + i * 1.4) * 1.6, r0 = 9.5 + ring * 2, r1 = 27 - ring * 2.6, y0 = 13, y1 = [5, 15, 27][ring] + y * 0.4 + abs(sin(i * 2.3)) * 9, top = (da, r) => B([sin(a + da) * r, y0, cos(a + da) * r]), low = (da, r, yy) => [sk.hip[0] + sin(a + da) * r + sway, yy, sk.hip[2] + cos(a + da) * r - p.wind * 0.35];
    b.g().hull([i % 3 ? P.white : P.blood, P.silk, i % 2 ? P.silk : P.blood][ring], [top(-w * 0.9, r0), top(w * 0.9, r0), top(0, r0 + 1.6), low(-w, r1, y1 + 7), low(w, r1, y1 + 7), low(0, r1 + 3, y1 + 6), low(0.1, r1 + 1, y1 - 6), low(0, r1 - 3, y1 + 8)]); if (ring === 2) b.g().prism(P.gold, low(0, r1 + 3.2, y1 + 6), low(0.1, r1 + 1.6, y1 - 7), 1.3, 0.3, { n: 4 }); }
  b.g().hull(P.silk, [[-15, 47, -7], [15, 47, -7], [-16, 42, 5], [16, 42, 5], [-8, 14, 7], [8, 14, 7], [-8, 14, -7], [8, 14, -7], [0, 40, 12], [0, 16, 10]].map(B)); b.g().prism(P.gold, B([0, 8, 0]), B([0, 18, 0]), 12, 10.5, { n: 8, bands: [[0.40, 0.60, P.blood]] }); b.g().hull(P.gold, [[-7, 20, 10], [7, 20, 10], [-5, 6, 12], [5, 6, 12], [0, 13, 18], [0, 13, 8]].map(B));
  for (const s of [-1, 1]) { b.g().prism(P.white, B([s * 10, 49, 3]), B([-s * 2, 19, 11]), 3, 2.2, { n: 4, flat: 0.5, up: sk.tilt([1, 0, 0]) }); b.g().prism(P.blood, B([s * 13.5, 48, 3]), B([s * 1.6, 18, 11.4]), 2.6, 1.8, { n: 4, flat: 0.5, up: sk.tilt([1, 0, 0]) }); }
  // Steife Schulterflügel wie auf der Kabukibühne
  for (const s of [-1, 1]) { const lift = d.up * 5 + d.roar * 4; b.g().hull(P.silk, mir(s, [[7, 51, 7], [7, 49, -7], [44, 62 + lift, 2], [47, 57 + lift, -5], [35, 38 + lift * 0.4, 6], [15, 27, 11], [30, 40, -5]]).map(B)); b.g().prism(P.gold, B([s * 7, 52, 5]), B([s * 45, 63 + lift, 0]), 1.8, 1.4, { n: 4 }).prism(P.gold, B([s * 45, 63 + lift, 0]), B([s * 35, 38 + lift * 0.4, 6]), 1.6, 1.4, { n: 4 }); spike(b.g(), P.gold, B([s * 43, 61 + lift, 0]), B([s * 57, 73 + lift, -3]), 2.8); }
  for (let i = 0; i < 9; i++) { const a = -1.5 + i / 8 * 3, c = B([sin(a) * 15, 41 - cos(a) * 17, 8 + cos(a) * 8]); b.g().hull(i === 4 ? M.goldG : P.gold, [[-1.7, 3, 0], [1.7, 3, 0], [-2.1, -2, 0], [2.1, -2, 0], [0, -4, 0], [0, 0, 1.4], [0, 0, -1.4]].map(q => V.add(c, sk.tilt(q)))); }
  for (const s of ['L', 'R']) {
    const g = s === 'R' ? -1 : 1, S = s === 'R' ? sk.shR : sk.shL, e = s === 'R' ? sk.elR : sk.elL, h = s === 'R' ? sk.haR : sk.haL, q = V.norm(V.sub(h, e)), dn = 34 - d.go * 10, fl = -p.wind * 0.9; b.g().prism(P.silk, S, e, 6.4, 6, { n: 5 }); b.g().prism(P.pale, V.mix(e, h, 0.3), h, 3, 2.1, { n: 5 });
    b.g().hull(P.silk, [V.add(V.mix(S, e, 0.75), [0, 5, 0]), V.add(V.mix(e, h, 0.66), [0, 5, 0]), V.add(V.mix(e, h, 0.70), [0, -4, 4]), V.add(V.mix(e, h, 0.70), [0, -4, -4]), V.add(e, [g * 2, -dn * 0.6, fl]), V.add(V.mix(e, h, 0.62), [0, -dn, 3 + fl]), V.add(V.mix(e, h, 0.30), [0, -dn * 1.18, fl])]); b.g().hull(P.blood, [V.add(V.mix(e, h, 0.68), [0, 3, 0]), V.add(V.mix(e, h, 0.74), [0, -6, 4.4]), V.add(V.mix(e, h, 0.74), [0, -6, -4.4]), V.add(V.mix(e, h, 0.66), [0, -dn * 1.02, 4 + fl]), V.add(V.mix(e, h, 0.60), [0, -dn * 1.08, fl]), V.add(V.mix(e, h, 0.58), [0, -dn, 2 + fl])]);
    talons(b, P.pale, P.gold, h, s === 'L' ? [0.15, 0.9, 0.5] : V.norm(V.add(V.norm(p.wep), V.mul(q, 0.6))), s === 'L' ? [g * 0.2, -0.3, 1] : [0, 0.6, 0.8], 10.5, { spread: 0.34, bent: 0.35 });
  }
  // Hals und Haar
  b.g().prism(P.pale, B([0, 46, 0]), V.add(sk.head, f([0, -6, -2])), 3.8, 3.4, { n: 5 }); for (let i = 0; i < 17; i++) { const a = lerp(-1.75, 1.75, i / 16), w = sin(d.t * TAU + i * 0.9) * 3; b.g().curl(P.hairW, F([sin(a) * 11, 13, -cos(a) * 11 + 1]), V.add(F([sin(a) * 20, -12, -cos(a) * 17 - 4]), [w, 0, 0]), V.add(F([sin(a) * 20, -40, -cos(a) * 18 - 6]), [w * 2.2, -22 - (i % 4) * 8, -p.wind * 1.4]), 4.4, { root: 0.9, full: 0.16 }); }
  // Fuchsmaske: Stirn, Wangen, lange Schnauze, Kiefer voller Nadeln
  const A = local(sk.head, f, R), J = v => { const q = rotX(jaw * 0.5)([v[0], v[1] + 0.34, v[2] - 0.1]); return A([q[0], q[1] - 0.34, q[2] + 0.1]); }, mk = { ...P.ivory }; b.head = sk.head;
  b.g().hull(M.hole, [[-0.6, 0.4, 0.2], [0.6, 0.4, 0.2], [-0.5, -0.5, 0.2], [0.5, -0.5, 0.2], [0, 0.4, 0.62], [0, -0.45, 1.2], [0, 0, -0.4]].map(A));
  for (const s of [-1, 1]) {
    const X = pts => mir(s, pts).map(A);
    b.g().hull(mk, X([[0, 0.98, 0.10], [0.50, 0.84, 0.0], [0.80, 0.44, 0.0], [0.60, 0.36, 0.44], [0, 0.26, 0.88], [0, 0.66, 0.62], [0.5, 0.6, -0.4], [0, 0.7, -0.4]]), { k: 4 }).hull(mk, X([[0.56, 0.12, 0.46], [0.84, 0.36, 0.0], [0.94, -0.10, -0.10], [0.62, -0.52, 0.10], [0.22, -0.26, 0.86], [0.24, 0.02, 0.88], [0.5, -0.2, -0.2]]), { k: 4 });
    b.hull(mk, X([[0, 0.24, 0.90], [0.24, 0.10, 0.84], [0.26, -0.24, 0.80], [0.08, -0.06, 1.86], [0, -0.02, 1.88], [0.11, -0.24, 1.82], [0, -0.28, 1.4], [0, 0, 0.6]]), { k: 4 });
    b.g().hull(mk, [[0.22, -0.44, 0.76], [0, -0.44, 0.8], [0.08, -0.42, 1.66], [0, -0.42, 1.70], [0, -0.62, 1.50], [0.20, -0.70, 0.66], [0.44, -0.44, 0.12], [0.36, -0.72, 0.10], [0, -0.74, 0.5]].map(v => J([v[0] * s, v[1], v[2]])));
    teeth(b, M.gilt, 8, u => A([s * lerp(0.25, 0.09, u), -0.22, lerp(0.84, 1.76, u)]), (u, i) => A([s * lerp(0.27, 0.10, u), -0.22 - (i === 6 ? 0.42 : 0.26), lerp(0.86, 1.76, u)]), 0.85); teeth(b, M.gilt, 7, u => J([s * lerp(0.21, 0.07, u), -0.46, lerp(0.84, 1.60, u)]), (u, i) => J([s * lerp(0.23, 0.08, u), -0.46 + (i === 6 ? 0.36 : 0.22), lerp(0.86, 1.62, u)]), 0.75);
    // Augen: schwarze Schlitze, darin ein Funke
    b.g().hull(M.hole, X([[0.15, 0.08, 0.92], [0.19, 0.17, 0.90], [0.62, 0.44, 0.52], [0.72, 0.36, 0.40], [0.50, 0.16, 0.62], [0.4, 0.2, 0.4]])); b.g().curl(M.goldG, A([s * 0.24, 0.15, 0.93]), A([s * 0.36, 0.20, 0.86]), A([s * 0.52, 0.32, 0.68]), 1.25 + d.roar * 0.4, { root: 0.3, full: 0.4 });
    // Ohren: lang, eingerissen
    b.g().hull(mk, X([[0.26, 0.86, 0.08], [0.74, 0.62, 0.0], [0.50, 0.70, -0.24], [0.60, 0.80, 0.18], [s > 0 ? 0.70 : 0.92, s > 0 ? 1.60 : 2.05, -0.18]])); if (s > 0) b.g().hull(mk, X([[0.62, 0.84, 0.04], [0.76, 0.64, -0.02], [0.70, 0.7, -0.2], [1.04, 1.92, -0.20]])); b.g().hull(P.blood, X([[0.38, 0.88, 0.18], [0.64, 0.74, 0.14], [0.52, 0.8, 0.0], [s > 0 ? 0.66 : 0.84, s > 0 ? 1.44 : 1.78, -0.06]]));
    b.g().curl(P.hairW, A([s * 0.52, 0.94, 0.20]), A([s * 1.22, 0.50, 0.36]), A([s * 1.10, -1.6, 0.30]), 2.6, { root: 0.9, full: 0.15 }); b.g().prism(P.blood, A([s * 1.0, -0.2, 0.0]), A([s * 1.04, -1.9 + sin(d.t * TAU) * 0.04, 0.05]), 1.2, 1.2, { n: 4 }); spike(b.g(), P.gold, A([s * 1.04, -1.85, 0.05]), A([s * 1.05, -2.5, 0.05]), 2);
  }
  b.g().hull(M.hole, [[-0.09, -0.02, 1.86], [0.09, -0.02, 1.86], [0, 0.04, 1.80], [0, -0.14, 1.92], [-0.07, -0.13, 1.84], [0.07, -0.13, 1.84]].map(A));
  b.paint(mk, sk.head, sk.ax, R, (x, yy, z) => { const X = abs(x), q = yy - 0.02 - 0.55 * (X - 0.3); if (abs(x - 0.10 - sin(yy * 8) * 0.07 - yy * 0.2) < 0.022 && yy > 0.25) return '#1a0c18'; if (z > 0.1 && X > 0.24 && X < 0.92 && q < -0.05 && q > -0.13 && yy < 0.36) return '#b01424'; if (X > 0.42 && z < 0.7 && (abs(yy + 0.16 + X * 0.1) < 0.035 || abs(yy + 0.32 + X * 0.1) < 0.03)) return '#b01424'; if (X < 0.06 + (yy - 0.36) * 0.12 && yy > 0.40 && yy < 0.78) return '#b01424'; if (z > 0.95 && abs(yy - 0.02 - (1.9 - z) * 0.08) < 0.03 && X > 0.10) return '#b01424'; return null; });
  for (let i = -3; i <= 3; i++) spike(b.g(), P.gold, A([i * 0.17, 0.92 - abs(i) * 0.05, 0.42 - abs(i) * 0.08]), A([i * 0.34, 1.72 - abs(i) * 0.20 + (i % 2) * 0.12, 0.30 - abs(i) * 0.08]), 2.4); b.g().prism(P.gold, A([-0.70, 0.74, 0.18]), A([0, 0.90, 0.56]), 1.9, 1.9, { n: 4 }).prism(P.gold, A([0, 0.90, 0.56]), A([0.70, 0.74, 0.18]), 1.9, 1.9, { n: 4 }); shard(b, M.rage, A([0, 0.96, 0.62]), 2.4);
  b.light(F([0, 0, 34]), '#ffb040', 20, 0.35).mark('face', F([0, 2, 14]));
  // Fächer aus Messern
  const h = sk.haR, w = V.norm(p.wep), sd = V.norm(V.cross(w, sk.tilt([0.3, 0.1, 1]))), at = (a, r) => V.add(h, V.add(V.mul(w, cos(a) * r), V.mul(sd, sin(a) * r))); for (let i = -4; i <= 4; i++) { b.g().blade(i % 2 ? P.gold : P.blood, at(i * 0.21, 6), at(i * 0.21, 41), V.norm(V.add(V.mul(w, -sin(i * 0.21)), V.mul(sd, cos(i * 0.21)))), 5.6, 1.0, { tip: 14 }); b.g().blade(P.white, at(i * 0.21, 36), at(i * 0.21, 53), V.norm(V.add(V.mul(w, -sin(i * 0.21)), V.mul(sd, cos(i * 0.21)))), 2.8, 0.9, { tip: 1.4 }); } shard(b, P.gold, at(0, 3), 3); b.mark('hilt', at(0, 12)).mark('blade', at(0, 50));
  // Münzgestirn über der linken Hand
  const o = V.add(sk.haL, [0, 25 + d.cast * 8, 5]); shard(b, M.goldG, o, 4.6 + d.cast * 5 - d.rel * 3, d.t * TAU); for (let i = 0; i < 8; i++) { const a = d.t * TAU + i / 8 * TAU, r = 12 + d.cast * 11 + d.rel * 20; b.g().prism(P.gold, V.add(o, [cos(a) * (r - 0.8), sin(a * 2) * 3, sin(a) * (r - 0.8) * 0.8]), V.add(o, [cos(a) * (r + 0.8), sin(a * 2) * 3, sin(a) * (r + 0.8) * 0.8]), 3.6, 3.6, { n: 6 }); } b.light(o, '#ffc040', 34 + d.cast * 30, 0.8 + d.cast * 0.5).mark('orb', o);
}

/** Der Spalter: ein Rüstungsdämon, den ein senkrechtes Maul in zwei Hälften reißt */
export function spalter(b, d) {
  const p = hum(d, { hip: [0, -6, -3], lean: 0.20, headP: -0.05, fR: [-12, 0, -9], fL: [12, 0, 10], hR: [-29, 32, 12], hL: [28, 30, 16], wep: [-0.55, 0.62, 0.75] }, { W: { twist: -0.55, lean: -0.10, hip: [0, -4, -8], hR: [-20, 78, -8], hL: [20, 78, -8], wep: [-0.25, 0.75, -0.8] }, S: { twist: 0.2, lean: 0.62, hip: [0, -13, 10], fL: [12, 0, 19], hR: [-12, 38, 36], hL: [12, 40, 36], wep: [0.05, -0.26, 1] }, C: { lean: -0.04, headP: -0.15, hR: [-11, 54, 24], hL: [11, 54, 24], wep: [0.55, 0.85, 0.1] }, X: { lean: 0.36, hip: [0, -11, 5], hR: [-36, 34, 12], hL: [36, 34, 12], wep: [-1, 0.1, 0.35] }, R: { lean: -0.20, headP: -0.35, hR: [-38, 58, 4], hL: [38, 58, 4], wep: [-0.5, 0.8, 0.2] } });
  const sk = skeleton(p, { leg: 68, torso: 56, sh: 27, head: 19, arm: 41, hipw: 12, neck: 8 }), B = sk.up, gap = 5.4 + d.br * 0.8 + d.roar * 9 + d.str * 3 + d.cast * 6 + d.fall * 7, off = s => sk.tilt([s * gap, 0, 0]);
  const SET = { '-1': { flesh: P.char, plate: P.plate, lace: P.blood, face: P.skin, hair: P.hairB, trim: P.gold }, 1: { flesh: P.pale, plate: P.ivory, lace: P.white, face: P.ivory, hair: P.hairW, trim: P.gold } };
  shroud(b, [P.rag, P.ragB], sk, { w: 27, n: 11, len: 118, wind: p.wind + 8, t: d.t, back: 14, flare: 0.8 });
  for (const s of [-1, 1]) {   // zerrissene Banner auf dem Rücken
    const a = B([s * 13, 40, -17]), z = V.add(a, sk.tilt([s * 30, 92, -14])), sw = sin(d.t * TAU + s) * 4; b.g().prism(P.char, a, z, 1.8, 1.3, { n: 4 }); spike(b.g(), P.gold, z, V.add(z, sk.tilt([s * 4, 13, -2])), 2.6); for (let i = 0; i < 4; i++) { const u0 = V.mix(z, a, 0.03 + i * 0.145), u1 = V.mix(z, a, 0.15 + i * 0.145), L = (26 - i * 3 + (i % 2) * 5); b.g().hull(s < 0 ? P.ragB : P.white, [u0, u1, V.add(V.mix(u0, u1, 0.5), [0, 0, 1.4]), V.add(u0, [s * L * 0.7 + sw, -2 - i, -4 - p.wind]), V.add(u1, [s * L * 1.1 + sw * 1.4, -9 - i * 2, -7 - p.wind * 1.4])]); }
  }
  for (const s of [-1, 1]) {
    const T = SET[s], S = s < 0 ? 'R' : 'L', o = off(s), A = v => V.add(B(v), o); limb(b, sk, S, { flesh: T.flesh, plate: T.plate, trim: T.trim, trim2: T.lace, claw: s < 0 ? P.bone : P.ivory, r: 8.6 });
    // Schurz aus Lamellen
    for (let r = 0; r < 4; r++) for (let i = 0; i < 3; i++) { const a = s * (0.30 + i * 0.72), rr = 14 + r * 3.4, ax = [sk.tilt([cos(a), 0, -sin(a)]), sk.tilt(V.norm([sin(a) * 0.32, 1, cos(a) * 0.32])), sk.tilt([sin(a), 0, cos(a)])], c = A([sin(a) * rr, 3 - r * 8.4, cos(a) * (rr - 2)]); b.g().hull(r % 2 ? T.plate : T.lace, [[-6.4, 4.6, 0], [6.4, 4.6, 0], [-6.8, -4.6, 1], [6.8, -4.6, 1], [0, -4.8 - (r === 3 ? 7 : 0), 1.6], [0, 3, 2.6], [0, 0, -1.2]].map(q => V.add(c, V.add(V.add(V.mul(ax[0], q[0]), V.mul(ax[1], q[1])), V.mul(ax[2], q[2]))))); }
    // Halber Harnisch: kantige Brustplatte, Bauchreifen, Rückenplatte
    b.g().hull(T.plate, mir(s, [[1, 54, 12], [1, 34, 20], [22, 55, 6], [28, 46, 4], [24, 32, 10], [2, 26, 16], [26, 46, -9], [18, 28, -9], [1, 52, -12], [1, 28, -12], [13, 42, 20]]).map(A)); for (let i = 0; i < 3; i++) b.g().hull(i % 2 ? T.plate : T.lace, mir(s, [[1, 29 - i * 8, 15 - i], [18 - i * 1.4, 30 - i * 8, 7], [17 - i * 1.4, 21 - i * 8, 6], [1, 20 - i * 8, 13 - i], [16 - i, 29 - i * 8, -8], [15 - i, 20 - i * 8, -8], [1, 25 - i * 8, -9], [9, 25 - i * 8, 15 - i]]).map(A));
    b.g().prism(T.trim, A([s * 3, 50, 14]), A([s * 21, 53, 8]), 1.5, 1.2, { n: 4 }); b.g().prism(T.trim, A([s * 14, 41, 20.4]), A([s * 24, 33, 11.4]), 1.4, 1, { n: 4 });
    // Wundrand: Zahnreihe längs des Risses
    b.g(); for (let i = 0; i < 9; i++) { const yy = 53 - i * 6, z = i < 4 ? 13 + i * 2 : 20 - (i - 4) * 1.7; b.g().prism(P.bone, A([s * 2, yy + (s > 0 ? 3 : 0), z]), A([-s * (5.6 + (i % 3) * 1.8), yy - 2 + (s > 0 ? 3 : 0), z + 3]), 2.1, 0.15, { n: 3 }); }
    // Arme und Schultern: breite, schräg gestaffelte Platten
    const S0 = V.add(s < 0 ? sk.shR : sk.shL, o), e = V.add(s < 0 ? sk.elR : sk.elL, V.mul(o, 0.5)), h = s < 0 ? sk.haR : sk.haL, G = along(e, h, [0, 1, 0.4]), X = local(S0, sk.tilt); b.g().prism(T.flesh, S0, e, 6.6, 5, { n: 5 }).prism(T.flesh, e, h, 5, 4, { n: 5 }); b.g().hull(T.plate, [[-7, 0.10, 0], [7, 0.10, 0], [0, 0.0, 8], [-6, 0.82, 0], [6, 0.82, 0], [0, 0.90, 6], [0, 0.4, 9], [0, 0.4, -5]].map(G)); spike(b.g(), T.trim, G([0, 0.10, 6]), G([0, -0.38, 15]), 4); b.g().prism(T.trim, V.mix(e, h, 0.78), V.mix(e, h, 0.86), 7, 7.4, { n: 6 });
    for (let i = 0; i < 5; i++) { const u = i * 6.6, w = 15 - i * 0.5; plate(b.g(), i % 2 ? T.lace : T.plate, X, mir(s, [[-3 + i * 3.2, 11 - u, -w], [-3 + i * 3.2, 11 - u, w], [12 + i * 3.0, 9 - u, -w], [12 + i * 3.0, 9 - u, w], [15 + i * 3.2, 1 - u, -w - 1], [15 + i * 3.2, 1 - u, w + 1], [9 + i * 3, 2 - u, w + 1], [9 + i * 3, 2 - u, -w - 1], [16 + i * 3.2, 2.4 - u, 0]])); }
    for (const [x, z, L] of s < 0 ? [[2, 5, 24], [9, -5, 34], [12, 8, 17]] : [[6, 0, 38]]) b.g().curl(s < 0 ? P.bone : P.gold, X([s * x, 9, z]), X([s * (x + L * 0.55), 14, z]), X([s * (x + L * 0.42), 12 + L, z - 5]), 4, { root: 1, full: 0.05 });
    // Zweites Armpaar: dürr, greift in den Riss und zieht ihn auf
    const s2 = A([s * 21, 32, 4]), pull = 7 + gap * 0.5, g2 = V.mix(V.mix(A([s * pull, 31 - s * 5, 26]), A([s * 42, 60, 10]), max(d.wind * 0.5, d.roar * 0.8)), A([s * 5, 34, 36]), d.cast), e2 = V.add(V.mix(s2, g2, 0.5), sk.tilt([s * 17, -9, 6])); b.g().prism(T.flesh, s2, e2, 4, 3, { n: 5 }).prism(T.flesh, e2, g2, 3.2, 2.2, { n: 5 }); spike(b.g(), T.flesh, e2, V.add(e2, sk.tilt([s * 8, -5, -5])), 2.6); talons(b, T.face, s < 0 ? P.bone : P.pale, g2, d.cast > 0.5 ? [-s * 0.2, 1, 0.2] : sk.tilt([-s, 0.15, 0.25]), sk.tilt([0, 0.3, 1]), 7.6, { bent: 0.8 });
    // Schwert
    const w = V.norm([s < 0 ? p.wep[0] : -p.wep[0], p.wep[1], p.wep[2]]), at = k => V.add(h, V.mul(w, k)), sd = V.norm(V.cross(w, [1, 0.15, 0])); talons(b, T.face, s < 0 ? P.bone : P.pale, at(-1), V.norm(V.add(V.mul(w, 0.3), [0, -0.7, 0.8])), sk.tilt([s, 0.3, 0.2]), 7.4, { bent: 1.3, spread: 0.2 }); b.g().prism(M.black, at(-20), at(8), 2.4, 2.4, { n: 6, bands: [[0.15, 0.22, M.gilt], [0.42, 0.50, M.gilt], [0.70, 0.78, M.gilt]] }); b.g().hull(P.gold, [[-7, 0, -2], [7, 0, -2], [0, 0, 6], [0, 0, -7], [0, 1.6, 0], [0, -1.6, 0]].map(q => V.add(at(9), V.add(V.mul(sd, q[0]), V.add(V.mul(w, q[1]), V.mul(V.cross(w, sd), q[2]))))));
    b.g().blade(s < 0 ? P.plate : M.steel, at(10), at(96), V.mul(sd, -1), 5.4, 1.8, { tip: 6, curve: 8 }); b.g().blade(M.rageD, at(13), at(86), V.mul(sd, -1), 1.5, 2.3, { tip: 7, curve: 8 }); if (s < 0) for (let i = 0; i < 5; i++) spike(b.g(), P.plate, V.add(at(26 + i * 12), V.mul(sd, 2)), V.add(at(20 + i * 12), V.mul(sd, 8.6)), 2.2); b.light(at(46), '#ff3a18', 30, 0.5); if (s < 0) b.mark('hilt', at(30)).mark('blade', at(94)); else b.mark('hilt2', at(30)).mark('blade2', at(94));
    // Halber Schädel: links Oni, rechts eine weiße Frau mit leeren Augen
    const fo = V.add(sk.head, V.mul(o, 0.72)), tw = v => sk.hf(rotY(-s * (0.10 + gap * 0.014))(rotZ(-s * gap * 0.018)(v))), F = local(fo, tw, 1.2), N = local(fo, tw, 22), jaw = 0.25 + d.go * 0.6 + d.roar * 1.1 + d.cast * 0.3;
    if (s < 0) deathMask(b, N, { m: P.skin, tooth: P.bone, eye: M.goldG, jaw, r: 22, n: 6, len: 0.34, side: -1, pupil: 0.10 });
    else {
      const fm = { ...P.ivory }, X = pts => pts.map(N); b.g().hull(fm, X([[0, 1.02, 0.42], [0.54, 0.90, 0.20], [0.76, 0.40, 0.14], [0.62, 0.10, 0.52], [0, 0.10, 0.90], [0, 0.62, 0.78], [0, 0.6, -0.3], [0.6, 0.3, -0.3]]), { k: 4 }).hull(fm, X([[0, 0.12, 0.90], [0.62, 0.12, 0.52], [0.76, 0.30, 0.10], [0.66, -0.34, 0.16], [0.36, -0.40, 0.66], [0, -0.30, 0.90], [0, 0, 0], [0.5, 0, -0.3]]), { k: 4 }).hull(fm, X([[0, 0.20, 0.92], [0, -0.14, 1.06], [0.09, -0.16, 0.92], [0.05, 0.18, 0.88], [0, 0, 0.6]]), { k: 4 });
      b.g().hull(fm, [[0, -0.74 - jaw * 0.35, 0.78], [0.30, -0.70 - jaw * 0.30, 0.60], [0.60, -0.36, 0.14], [0.44, -0.86 - jaw * 0.3, 0.24], [0, -1.12 - jaw * 0.35, 0.62], [0, -0.8, 0.1]].map(N)); b.g().hull(M.hole, [[0, -0.30, 0.80], [0.34, -0.40, 0.58], [0, -0.80 - jaw * 0.35, 0.68], [0.28, -0.74 - jaw * 0.30, 0.50], [0, -0.5, 0.2], [0.4, -0.5, 0.1]].map(N)); teeth(b, P.ivory, 5, u => N([lerp(0.03, 0.34, u), -0.32 - u * 0.06, lerp(0.86, 0.60, u)]), (u, i) => N([lerp(0.03, 0.34, u), -0.52 - u * 0.06, lerp(0.86, 0.60, u)]), 0.8);
      // Leere Augenhöhle, aus der es schwarz rinnt
      b.paint(fm, fo, [tw([1, 0, 0]), tw([0, 1, 0]), tw([0, 0, 1])], 22, (x, yy, z) => { if (z < 0.1) return null; const q = ((x - 0.34) / 0.20) ** 2 + ((yy - 0.16) / 0.13) ** 2; if (q < 1) return q < 0.05 ? '#ff3020' : '#050308'; if (yy < 0.10 && yy > -0.52 && (abs(x - 0.30 - sin(yy * 9) * 0.015) < 0.022 + (0.1 - yy) * 0.02 || (yy > -0.2 && abs(x - 0.44) < 0.016))) return '#0a0610'; if (q < 1.7 && yy > 0.16) return '#8c88a4'; if (((x - 0.32) / 0.13) ** 2 + ((yy - 0.56) / 0.05) ** 2 < 1) return '#4a4460'; if (abs(x - 0.52 - sin(yy * 14) * 0.05) < 0.014 && yy > 0.24) return '#4a4460'; return null; });
    }
    b.g().hull(s < 0 ? P.plate : P.ivory, mir(s, [[0.5, 14, 12], [1, 24, 0], [15, 15, 8], [19, 8, -4], [21, -6, -10], [2, 18, -16], [14, 2, -18], [12, 20, -2]]).map(F)); b.g().hull(T.lace, mir(s, [[16, 6, 6], [30, -4, 0], [28, -14, -6], [15, -5, -2], [20, 2, -10]]).map(F)); b.g().hull(T.plate, mir(s, [[15, -4, 4], [33, -15, -2], [30, -24, -8], [15, -14, -4], [20, -8, -12]]).map(F));
    // Hörner: links ein zersplittertes Geweih, rechts eine glatte Sichel
    if (s < 0) { const c = [[-6, 16, 9], [-20, 26, 9], [-31, 46, 5], [-27, 68, 0]].map(F); b.g().prism(P.bone, c[0], c[1], 4.6, 4, { n: 5 }).prism(P.bone, c[1], c[2], 4, 2.8, { n: 5, k: 0.6 }).prism(P.bone, c[2], c[3], 2.8, 0.3, { n: 5, k: 0.6 }); for (const [u, v] of [[[-21, 27, 9], [-38, 34, 12]], [[-29, 42, 6], [-46, 56, 6]], [[-30, 50, 4], [-18, 62, 6]]]) spike(b, P.bone, F(u), F(v), 2.6); }
    else b.g().curl(P.gold, F([6, 16, 9]), F([40, 26, 10]), F([22, 74, 0]), 5, { root: 0.9, full: 0.15 });
    for (let i = 0; i < 7; i++) { const w1 = sin(d.t * TAU + i * 1.1) * 3; b.g().curl(T.hair, F([s * (9 + i * 1.4), 6 - i * 2, -8 - i]), V.add(F([s * (23 + i), -16, -14]), [w1, 0, 0]), V.add(F([s * (22 + i * 2), -36, -16]), [w1 * 2, -20 - (i % 3) * 9, -p.wind]), 3.8, { root: 0.9, full: 0.15 }); } b.light(F([s * 6, 0, 28]), '#ff3a18', 18, 0.4);
  }
  // Im Riss: Glut, Sehnen, die ihn noch halten
  b.g().hull(M.rageD, [[-gap, 4, -4], [gap, 4, -4], [-gap - 1, 52, -6], [gap + 1, 52, -6], [0, 2, 6], [0, 54, 6], [0, 30, 10]].map(B)); for (let i = 0; i < 4; i++) shard(b, i % 2 ? M.rage : M.rageD, B([sin(i * 2.4 + d.t * TAU) * 1.5, 12 + i * 12, 9]), 3 + gap * 0.35, i + d.t * TAU); for (let i = 0; i < 5; i++) { const yy = 10 + i * 10, sg = sin(d.t * TAU + i) * 1.2; b.g().prism(P.blood, B([-gap - 4, yy + 3, 8]), B([0, yy - 1 + sg, 12]), 1.3, 0.7, { n: 4 }).prism(P.blood, B([0, yy - 1 + sg, 12]), B([gap + 4, yy + 2, 8]), 0.7, 1.3, { n: 4 }); }
  b.g().prism(M.rageD, sk.neck, V.add(sk.head, sk.hf([0, 14, -4])), 3 + gap * 0.3, 2.4 + gap * 0.3, { n: 5 }); b.light(B([0, 38, 30]), '#ff4a1c', 54, 0.9 + d.cast * 0.4).mark('face', V.add(sk.head, sk.hf([0, 1.4, 14]))); for (let i = 0; i < 9; i++) { const f = (d.t + i / 9) % 1; shard(b, i % 2 ? M.rage : M.rageD, B([sin(i * 3 + f * 3) * (5 + gap), 6 + f * 96, 18 - f * 5]), 1.7 * (1 - f) + 0.5, i + f * 6); }
}
