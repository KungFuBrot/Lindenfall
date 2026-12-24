// Baukasten für alles, was hager und gestaffelt gebaut ist statt aus Kugeln: Platten,
// Säulen, Klauen, Totenmasken, Gewänder, Haar. Wird von bosses, foes und finni benutzt.
import { V, mat, rotX, rotY, rotZ, lerp, clamp } from './engine.mjs';

const TAU = Math.PI * 2, sin = Math.sin, cos = Math.cos, abs = Math.abs, max = Math.max;
export const P = {
  hole: mat('#020208 #05040c #0a0814', { rim: 0 }),
  plate: mat('#07070c #14151d #282a37 #444858 #757a8e #c2c8d8', { metal: 0.20, edge: 0.30, line: 2 }), rust: mat('#100508 #2a0e12 #56211e #8e4028 #cc7840', { edge: 0.32, line: 2 }),
  char: mat('#070406 #160c10 #2e1a1a #523029 #84594a', { edge: 0.45, line: 2 }), ash: mat('#1c1214 #43302c #7a5e50 #b0917a #e2cdb2', { edge: 0.42, line: 2, lift: 0.06 }), bronze: mat('#160a06 #3a1c0c #6e3c14 #a86a24 #dca850', { metal: 0.25, edge: 0.35, line: 2 }), bone: mat('#241820 #55423e #94795f #ceb68a #f4e8c8', { edge: 0.40, line: 2 }),
  steam: mat('#5c6274 #8c92a4 #babfce #e2e5ee', { lift: 0.16, line: 3, rim: 0.3 }), soot: mat('#0a0910 #1a1822 #2e2b3a #4a4658 #6e697e', { hair: 1, strand: 0.22, line: 1.6 }), rag: mat('#0e0308 #260710 #4c0e18 #7e1c20 #a83c30', { cloth: 0.8, line: 1.8 }), ragB: mat('#06050a #100e18 #201c2c #383248 #5a526c', { cloth: 0.8, line: 1.8 }),
  gold: mat('#241004 #56300a #9a6616 #d8a030 #ffe890', { metal: 0.30, edge: 0.35, line: 2 }), white: mat('#4e4a62 #8480a0 #c0bcd2 #e8e6f0 #ffffff', { lift: 0.10, edge: 0.35, line: 2.2, rim: 0.4 }), pale: mat('#3a3444 #766c80 #b0a4ae #d8d0d0 #f6f2ee', { lift: 0.06, edge: 0.35, line: 1.8 }),
  silk: mat('#06041a #100c30 #1e1850 #342c78 #5a52a8', { cloth: 0.5, edge: 0.25, line: 2 }), blood: mat('#1a040a #440a14 #7e1420 #b8242c #e8584c', { edge: 0.45, line: 2 }), ivory: mat('#5c5870 #9894ae #cfccdc #f0eef4 #ffffff', { lift: 0.12, edge: 0.32, line: 2, rim: 0.4 }),
  skin: mat('#1c0408 #46101a #7e2024 #b43c34 #e0705a', { edge: 0.45, line: 2 }), hairW: mat('#54506a #8a88a6 #bebcd2 #e6e6f2 #ffffff', { hair: 1, strand: 0.18, line: 1.8 }), hairB: mat('#040308 #0c0a14 #1a1626 #302a42 #544c6a', { hair: 1, strand: 0.18, line: 1.8 }),
};
export const mir = (s, pts) => pts.map(p => [p[0] * s, p[1], p[2]]);
/** Örtliches Achsenkreuz: at([x, y, z]) in Vielfachen von r um o, gedreht mit f */
export const local = (o, f, r = 1) => v => V.add(o, f(V.mul(v, r)));
/** Achsenkreuz längs einer Strecke: x quer, y von a nach c (0..1 -> Länge), z nach vorn */
export function along(a, c, front = [0, 0, 1]) { const d = V.sub(c, a), y = V.norm(d); let z = V.sub(front, V.mul(y, V.dot(front, y))); z = V.len(z) < 0.05 ? [1, 0, 0] : V.norm(z); const x = V.cross(y, z); return v => V.add(V.add(a, V.mul(d, v[1])), V.add(V.mul(x, v[0]), V.mul(z, v[2]))); }
export const spike = (b, m, a, c, r, o = {}) => b.prism(m, a, c, r, 0.25, { n: 4, ...o });
export const plate = (b, m, at, pts, o) => b.hull(m, pts.map(at), o);
/** Zahnreihe: spitze Zähne zwischen zwei Punktreihen; from(u), to(u) für u = 0..1 */
export function teeth(b, m, n, from, to, r) { for (let i = 0; i < n; i++) { const u = n > 1 ? i / (n - 1) : 0.5, a = from(u), c = to(u, i); b.g().prism(m, a, V.mix(a, c, 0.55 + 0.45 * abs(sin(i * 2.7 + 1))), r, 0.15, { n: 3 }); } }
/** Klauenhand: vier lange Klingenfinger und Daumen. dir Zeigerichtung, up Handrücken */
export function talons(b, m, mt, h, dir, up, size, o = {}) {
  const d = V.norm(dir), s = V.norm(V.cross(d, up)), u = V.cross(s, d), sp = o.spread ?? 0.42, bent = o.bent ?? 0.75;
  b.g().hull(m, [[-0.42, 0.16, -0.1], [0.42, 0.16, -0.1], [-0.52, 0.10, 0.55], [0.52, 0.10, 0.55], [-0.36, -0.20, 0], [0.36, -0.20, 0], [-0.40, -0.16, 0.5], [0.40, -0.16, 0.5]].map(q => V.add(h, V.mul(V.add(V.add(V.mul(s, q[0]), V.mul(u, q[1])), V.mul(d, q[2])), size))));
  for (let i = 0; i < 5; i++) { const th = i === 4, x = th ? -0.55 : (i - 1.5) * 0.30, a = th ? -1.1 : (i - 1.5) * sp, root = V.add(h, V.mul(V.add(V.mul(s, x), V.mul(d, th ? 0.05 : 0.5)), size)), q = V.norm(V.add(V.mul(d, cos(a)), V.mul(s, sin(a)))), L = (th ? 0.55 : [0.8, 1, 0.96, 0.78][i]) * size;
    const k = V.add(root, V.add(V.mul(q, L * 0.8), V.mul(u, L * 0.32))), tip = V.add(k, V.mul(V.norm(V.sub(q, V.mul(u, bent))), L * 1.5)); b.g().prism(m, root, k, size * 0.15, size * 0.12, { n: 4, up: u }).prism(mt, V.mix(root, k, 0.86), tip, size * 0.14, 0.15, { n: 3, up: u }); }
}
/** Zerfetzter Umhang aus flachen, spitz auslaufenden Bahnen */
export function shroud(b, mats, sk, o) {
  for (let i = 0; i < o.n; i++) { const u = i / (o.n - 1) * 2 - 1, len = o.len * (0.70 + 0.30 * abs(sin(i * 2.9 + 0.6))), pts = [], seg = 5; b.g();
    for (let j = 0; j <= seg; j++) { const f = j / seg, w = sin(o.t * TAU - f * 3 + i * 1.7) * (1.5 + o.wind * 0.10) * f * 2.4, out = o.wind * f ** 1.2; pts.push(V.add(sk.up([u * o.w * (1 + (o.flare ?? 0.5) * f), sk.S.torso * 0.92, -(o.back ?? 6) - (1 - u * u) * 3]), [w * 0.6, -Math.sqrt(max(1 - Math.min(out / o.len, 0.95) ** 2, 0.05)) * len * f, -out - w - f * 3])); }
    const r = (o.w / o.n) * (o.fat ?? 1.7); for (let j = 0; j < seg; j++) b.prism(mats[i % mats.length], pts[j], V.add(pts[j + 1], V.mul(V.norm(V.sub(pts[j + 1], pts[j])), j < seg - 1 ? 1.5 : 0)), r * (1 - j * 0.07), j === seg - 1 ? 0.3 : r * (1 - (j + 1) * 0.07), { n: 4, flat: 0.16, up: [1, 0, u * 0.5], k: 0.6 }); }
}
/** Rauchfahne: eine züngelnde Schwade, die spitz abreißt, daneben lose Fetzen */
export function fumes(b, c, t, n, len, r, seed = 0, m = P.soot) {
  const at = (v, k) => V.add(c, [sin(v * 6.4 - t * TAU + seed * 9 + k * 2.1) * 8 * v ** 0.8 - v * 16 + k * 6 * v, v * len * 1.35 * (1 - k * 0.22), -v * 9]), N = 12; b.g();
  for (let i = 0; i < N; i++) { const q = v => r * (0.62 + 0.55 * sin(Math.PI * Math.min(v * 1.25, 1)) + 0.16 * sin(v * 11 - t * TAU * 2)) * (1 - v ** 1.6 * 0.95); b.cap(m, at(i / N, 0), at((i + 1) / N, 0), q(i / N), i === N - 1 ? 0.2 : q((i + 1) / N), { k: r * 0.8 }); }
  for (let i = 1; i < n; i++) { const f = (t + i / n + seed) % 1, k = i % 2 ? 1 : -1.3; b.g().curl(m, at(0.25 + f * 0.55, k), at(0.38 + f * 0.6, k * 1.4), at(0.55 + f * 0.65, k), r * 0.75 * sin(Math.PI * f) * 0.7 + 0.3, { root: 0.1, full: 0.3 }); }
}
/** Glühende Splitter */
export const shard = (b, m, c, r, turn = 0) => b.g().hull(m, [[r, 0, 0], [-r, 0, 0], [0, r * 1.5, 0], [0, -r * 1.5, 0], [0, 0, r * 0.6], [0, 0, -r * 0.6]].map(q => V.add(c, rotY(turn)(rotZ(turn * 0.6)(q)))));

/** Totenmaske aus Platten: Stirn, zornige Brauen, Jochbögen, Nasenloch, Fletschgebiss.
 *  o: m Knochen, tooth, eye, jaw 0..1, len Länge der Zähne, side nur eine Hälfte (-1/1) */
export function deathMask(b, at, o) {
  const m = o.m, j = o.jaw ?? 0, S = o.side ? [o.side] : [-1, 1], J = v => { const q = rotX(j * 0.55)([v[0], v[1] + 0.30, v[2] - 0.05]); return at([q[0], q[1] - 0.30, q[2] + 0.05]); }, L = o.len ?? 0.26, mid = o.side ? 0.02 * o.side : 0;
  b.g(); for (const s of S) b.hull(P.hole, [[mid, 0.45, 0.55], [s * 0.62, 0.40, 0.38], [s * 0.60, -0.45, 0.30], [mid, -0.62, 0.58], [mid, 0.3, -0.2], [s * 0.5, 0, -0.2], [mid, -0.5, -0.1]].map(at));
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
export function limb(b, sk, side, o) {
  const R = side === 'R', h = R ? sk.hipR : sk.hipL, k = R ? sk.knR : sk.knL, a = R ? sk.anR : sk.anL, g = R ? -1 : 1, r = o.r ?? 8, T = along(h, k), S = along(k, a);
  b.g().prism(o.flesh, h, k, r, r * 0.66, { n: 5 }).prism(o.flesh, k, a, r * 0.62, r * 0.5, { n: 5 });
  b.g().hull(o.plate, [[-r * 1.1, 0.02, r * 0.5], [r * 1.1, 0.02, r * 0.5], [-r * 0.95, 0.72, r * 0.6], [r * 0.95, 0.72, r * 0.6], [0, 0.05, r * 1.6], [0, 0.86, r * 1.35], [g * r * 1.3, 0.3, -r * 0.4]].map(T));
  b.g().hull(o.plate, [[-r * 0.95, 0.06, r * 0.1], [r * 0.95, 0.06, r * 0.1], [0, 0.0, r * 1.5], [-r * 0.8, 0.86, r * 0.1], [r * 0.8, 0.86, r * 0.1], [0, 0.96, r * 1.0], [0, 0.35, r * 1.75]].map(S));
  spike(b.g(), o.trim, V.add(k, [0, -2, r * 0.7]), V.add(k, [g * r * 0.3, r * 1.5, r * 2.3]), r * 0.62); if (o.trim2) b.g().hull(o.trim2, [[-r * 1.05, 0.80, -r * 0.4], [r * 1.05, 0.80, -r * 0.4], [-r * 1.05, 0.90, -r * 0.4], [r * 1.05, 0.90, -r * 0.4], [0, 0.78, r * 1.5], [0, 0.92, r * 1.4]].map(S));
  const toe = R ? sk.p.toeR : sk.p.toeL, F = v => V.add(a, rotX(-toe)(V.mul(v, r / 8))); b.g().hull(o.plate, [[-6, 5, -6], [6, 5, -6], [-8, -3.4, -9], [8, -3.4, -9], [-9, -3.4, 11], [9, -3.4, 11], [-4, 4, 9], [4, 4, 9]].map(F)); for (const x of [-6, 0, 6]) spike(b.g(), o.claw, F([x, -0.5, 9]), F([x * 1.25, -3.2, 21 - abs(x) * 0.4]), r * 0.34);
}

/** Schweif aus überlappenden Klingenschuppen entlang der Punkte, am Ende eine weiße Hakenklinge */
export function bladeTail(b, pts, m, hook, size = 1) {
  const n = pts.length - 1; for (let j = 0; j < n - 1; j++) {
    const q = j / n, e = V.sub(pts[j + 1], pts[j]), dn = V.norm(e), sd = V.norm(V.cross(dn, [0, 0.12, 1])), fr = V.cross(sd, dn), w = (2.2 + 5.2 * sin(Math.PI * (0.06 + q * 0.80))) * size, at = (x, l, z) => V.add(pts[j], V.add(V.mul(sd, x), V.add(V.mul(e, l), V.mul(fr, z * size))));
    if (j === n - 2) { b.g().hull(P.white, [at(-w, -0.1, 0), at(w, -0.1, 0), at(0, 0, 2.6), at(0, 0, -2), at(hook * w * 0.9, 1.0, 0), at(-hook * w * 0.4, 1.3, 0), at(hook * 9 * size, 2.5, 0)]); continue; }
    b.g().hull(m, [at(-w * 0.7, -0.25, -0.5), at(w * 0.7, -0.25, -0.5), at(-w * 1.1, 0.75, 1.0), at(w * 1.1, 0.75, 1.0), at(0, 0.1, 3.0), at(0, 1.55, 3.0), at(0, 0.5, -2.4)]); for (const s of [-1, 1]) b.hull(m, [at(s * w * 0.6, 0.1, 0), at(s * w * 0.9, 0.85, 1), at(s * w * 0.5, 0.8, 1.8), at(s * w * 0.6, 0.6, -1), at(s * w * 1.75, 1.35, 0.4)]);
  }
}

/** Gewand aus gestaffelten, ausgefransten Bahnen. rings: je Lage zwei Stoffe, außen zuletzt */
export function robe(b, B, hip, o) {
  b.g().prism(P.hole, B([0, o.y0 - 1, 0]), [hip[0], o.y1 + 3, hip[2] - 1.5], o.r0 * 0.75, o.r1 * 0.72, { n: 8 }); const n = o.n ?? 8;
  o.rings.forEach((mats, r) => { for (let i = 0; i < n; i++) {
    const a = (i + r * 0.5) / n * TAU, w = Math.PI / n * 1.12, R0 = o.r0 + r * 0.7, R1 = o.r1 * (1 - r * 0.07), Y = o.y1 + r * (o.step ?? 8.5), tip = Y + o.rag * 0.55 * abs(sin(i * 2.3 + r)), sway = sin(o.t * TAU + i * 1.4 + r) * 1.3, top = (da, q) => B([sin(a + da) * q, o.y0, cos(a + da) * q * 0.9]), low = (da, q, y) => [hip[0] + sin(a + da) * q + sway, y, hip[2] + cos(a + da) * q - o.wind * 0.35];
    b.g().hull(mats[i % mats.length], [top(-w * 0.9, R0), top(w * 0.9, R0), top(0, R0 + 1), low(-w, R1, Y + o.rag * 0.8), low(w, R1, Y + o.rag * 0.8), low(0, R1 * 1.07, Y + o.rag * 0.7), low(0.1, R1, tip), low(0, R1 - 2, Y + o.rag * 0.9)]);
  } });
}
/** Weiter, unten spitz ausgefranster Ärmel zwischen Ellbogen und Hand */
export function sleeve(b, m, trim, e, h, o) {
  const w = o.w ?? 5, fl = -(o.wind ?? 0) * 0.8, at = (u, x, y, z) => V.add(V.mix(e, h, u), [x, y, z]);
  b.g().hull(m, [at(-0.10, 0, w * 0.7, 0), at(0.72, 0, w * 0.6, 0), at(0.74, 0, -1, w * 0.7), at(0.74, 0, -1, -w * 0.7), at(0, 0, -o.drop * 0.45, fl * 0.4), at(0.66, 0, -o.drop, w * 0.3 + fl), at(0.28, 0, -o.drop * 1.18, fl)]);
  b.g().hull(trim, [at(0.70, 0, w * 0.45, 0), at(0.78, 0, -2, w * 0.76), at(0.78, 0, -2, -w * 0.76), at(0.70, 0, -o.drop * 1.03, w * 0.4 + fl), at(0.62, 0, -o.drop * 1.08, fl), at(0.60, 0, -o.drop, w * 0.2 + fl)]);
}
/** Strähniges Haar samt Hinterkopf; Winkel 0 = hinten, ab etwa 2 fällt es vors Gesicht */
export function tresses(b, m, c, f, r, t, o) {
  b.g().hull(m, [[-0.72, 0.55, 0.1], [0.72, 0.55, 0.1], [0, 1.0, 0.15], [-0.85, -0.1, -0.3], [0.85, -0.1, -0.3], [0, 0.35, -0.95], [0, -0.55, -0.7], [0, 0.85, -0.6]].map(q => V.add(c, f(V.mul(q, r)))));
  for (let i = 0; i < o.n; i++) { const a = lerp(o.from ?? -1.95, o.to ?? 1.95, o.n > 1 ? i / (o.n - 1) : 0.5), w = sin(t * TAU + i * 0.9) * 2.6, L = o.len * (0.78 + 0.22 * abs(sin(i * 2.7 + 1))), lift = 1 - (o.up ?? 0) * 1.7, p0 = V.add(c, f([sin(a) * r * 0.72, r * 0.72, -cos(a) * r * 0.66])), p1 = V.add(c, f([sin(a) * (r + o.flare * 0.75), -r * 0.1, -cos(a) * r * 1.05 - o.back * 0.35])), p2 = V.add(c, V.add(f([sin(a) * (r + o.flare * 0.55), 0, -cos(a) * r - o.back * 0.6]), [w, -L * lift, -o.back * 0.5]));
    b.g().curl(m, p0, V.add(p1, [w * 0.4, -L * 0.18 * lift, 0]), p2, o.r ?? 2.6, { root: 0.9, full: 0.18 }); }
}
/** Masken des Nô-Theaters: 'onna' lächelnde Frau, 'hannya' Dämonin, 'oni', 'kitsune'. a: Grad der Raserei 0..1 */
export function maskPaint(kind, a = 0, o = {}) {
  const eye = o.eye ?? '#ffd040', skin2 = o.shade;
  return (x, y, z, v) => {
    if (z < 0.05) return null; const s = x < 0 ? -1 : 1, X = abs(x), d = (cx, cy, rx, ry) => ((X - cx) / rx) ** 2 + ((y - cy) / ry) ** 2;
    if (o.crack && abs(x - 0.18 - sin(y * 9) * 0.09) < 0.030 && y > -0.35) return o.crack;
    if (kind === 'onna') {
      if (y > 0.70 - X * 0.15) return '#0c0a16'; if (d(0.32, 0.52, 0.15, 0.075) < 1) return '#4a4460'; if (d(0.35, 0.10, 0.19, 0.055 + a * 0.10) < 1) return d(0.35, 0.09, 0.075, 0.055 + a * 0.08) < 1 ? (a > 0.3 ? '#ff3020' : '#06040c') : '#06040c';
      if (y > 0.10 && d(0.35, 0.10, 0.23, 0.13) < 1) return '#1a1020'; const m = 0.075 + a * 0.20; if (((x) / (0.20 + a * 0.12)) ** 2 + ((y + 0.52) / m) ** 2 < 1) return ((x) / (0.13 + a * 0.10)) ** 2 + ((y + 0.52) / (m * 0.55)) ** 2 < 1 ? '#12060c' : '#c41c30'; if (d(0.52, -0.22, 0.15, 0.10) < 1) return '#c4a4b4'; if (X < 0.05 && abs(y + 0.20) < 0.03) return '#9490b8'; return null;
    }
    if (kind === 'kitsune') { if (abs(y - 0.12 - (X - 0.34) * 0.45) < 0.045 && abs(X - 0.34) < 0.20) return '#06040c'; if (abs(y - 0.03 - (X - 0.34) * 0.5) < 0.05 && abs(X - 0.36) < 0.22) return '#e02838'; if (X > 0.42 && (abs(y + 0.22 - X * 0.2) < 0.035 || abs(y + 0.36 - X * 0.2) < 0.035)) return '#e02838'; if (X < 0.09 && y > 0.36 && y < 0.72) return '#e02838'; return null; }
    // Hannya und Oni: glühende Augen unter zornigen Wülsten, aufgerissenes Maul
    const br = y - 0.33 + (0.34 - X) * 0.55; if (X > 0.06 && X < 0.62 && abs(br) < 0.075) return skin2 ?? '#2a0810'; if (d(0.33, 0.12, 0.17, 0.13) < 1) return d(0.31, 0.11, 0.055, 0.07) < 1 ? '#1a0408' : d(0.33, 0.12, 0.13, 0.095) < 1 ? eye : '#2a0408';
    const w = 0.50, m = 0.14 + a * 0.22, c = (x / w) ** 2 + ((y + 0.50 - X * X * 0.35) / m) ** 2; if (c < 1) { const edge = abs((y + 0.50 - X * X * 0.35) / m); if (edge > 0.46 && c < 0.84) return Math.floor((x + 5) * 9) % 2 || edge > 0.62 ? '#fff4d0' : '#5a2018'; if (abs(X - 0.32) < 0.05 && edge > 0.1) return '#fffbe8'; return c > 0.84 ? '#c01828' : '#1a0408'; }
    if (X < 0.13 && y < 0.02 && y > -0.16 && abs(y + 0.12) < 0.035) return '#2a0810'; if (X > 0.42 && abs(y + 0.16 + (X - 0.42) * 0.9) < 0.028) return skin2 ?? '#2a0810'; return null;
  };
}
/** Nô-Maske: glatt gewölbt, bemalt; 'onna', 'kitsune', 'hannya', 'oni' */
export function noh(b, m, c, f, r, kind, a = 0, o = {}) {
  const mm = { ...m }, ax = [f([1, 0, 0]), f([0, 1, 0]), f([0, 0, 1])].map(V.norm), at = local(c, f, r), q = pts => pts.map(at), K = { k: r * 0.16, soft: r * 0.6 };
  b.g().hull(mm, q([[-0.50, 0.95, 0.08], [0.50, 0.95, 0.08], [0, 1.06, 0.14], [-0.80, 0.35, 0.06], [0.80, 0.35, 0.06], [-0.74, -0.22, 0.08], [0.74, -0.22, 0.08], [-0.40, -0.84, 0.12], [0.40, -0.84, 0.12], [0, -1.04, 0.26], [0, 0.55, 0.62], [-0.46, 0.20, 0.52], [0.46, 0.20, 0.52], [-0.42, -0.42, 0.46], [0.42, -0.42, 0.46], [0, -0.78, 0.56], [0, -0.1, 0.70], [0, 0, -0.2]]), K);
  if (kind === 'kitsune') { b.hull(mm, q([[-0.24, 0.02, 0.5], [0.24, 0.02, 0.5], [0, -0.16, 1.16], [0, -0.40, 1.08], [-0.2, -0.45, 0.5], [0.2, -0.45, 0.5]]), K); for (const s of [-1, 1]) b.hull(mm, q(mir(s, [[0.24, 0.85, 0.1], [0.74, 0.62, 0.05], [0.5, 0.7, -0.15], [0.78, 1.56, -0.05]])), { k: r * 0.05 }); }
  else b.hull(mm, q([[0, 0.24, 0.62], [0, -0.17, 0.90], [-0.11, -0.21, 0.66], [0.11, -0.21, 0.66], [0, 0, 0.4]]), { k: r * 0.08 });
  if (kind === 'hannya' || kind === 'oni') for (const s of [-1, 1]) { b.hull(mm, q(mir(s, [[0.04, 0.26, 0.74], [0.62, 0.56, 0.40], [0.60, 0.40, 0.44], [0.04, 0.16, 0.72], [0.3, 0.3, 0.3]])), { k: r * 0.08 }); b.g().curl(o.horn ?? P.gold, at([s * 0.40, 0.80, 0.22]), at([s * 0.98, 1.10, 0.30]), at([s * 0.76, 1.80, 0.20]), r * 0.16, { root: 1, full: 0.06 }); }
  b.paint(mm, c, ax, r, maskPaint(kind, a, o));
}
/** Freiliegende Rippen mit Wirbelsäule. at: Rumpfmaße -> Welt */
export function ribs(b, m, at, o) {
  b.g().prism(m, at([0, o.y0 + 2, -o.z * 0.6]), at([0, o.y0 - o.n * o.dy, -o.z * 0.5]), o.r * 1.5, o.r * 1.1, { n: 5 });
  for (const s of [-1, 1]) for (let i = 0; i < o.n; i++) { const y = o.y0 - i * o.dy, w = o.w * (1 - i * 0.09), g = 0.30 + (o.open ?? 0) * 0.6, q = [[0, y + 1.5, -o.z * 0.6], [s * w, y + 0.6, -o.z * 0.1], [s * w * (0.9 + g * 0.1), y - 1.6, o.z * 0.62], [s * w * g, y - 3.0, o.z * (1 - i * 0.05)]].map(at); b.g().prism(m, q[0], q[1], o.r * 0.9, o.r, { n: 4 }).prism(m, q[1], q[2], o.r, o.r, { n: 4, k: 0.4 }).prism(m, q[2], q[3], o.r, 0.3, { n: 4, k: 0.4 }); }
}
