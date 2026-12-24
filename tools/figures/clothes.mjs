// Kleidung und Gliedmaßen für Menschen: Stoff fällt in Bahnen mit klaren Falten, Hände
// haben Finger, Schuhe eine Sohle. Wird von helen, janosch und village benutzt.
import { V, mat, rotX, lerp } from './engine.mjs';
import { along, mir } from './parts.mjs';

const TAU = Math.PI * 2, sin = Math.sin, cos = Math.cos, abs = Math.abs, max = Math.max;
const CLOTH = { cloth: 0.30, edge: 0.26, line: 1.8 };
export const C = {
  night: mat('#080820 #141542 #262a68 #3e4a9a #7084cc', CLOTH), black: mat('#05050c #0d0d1a #1a1a2c #2d2e46 #4c4e6e', CLOTH), wine: mat('#26040f #560c1e #94192c #ca3a40 #f07c64', CLOTH), wineD: mat('#1c030c #430916 #741322 #a82c34 #d85c50', CLOTH),
  cream: mat('#565070 #918ba6 #c8c0ce #eee8ea #ffffff', CLOTH), ivory: mat('#383644 #66626e #98928f #c2bab0 #e4ddcd', CLOTH), moss: mat('#0c1a18 #1c3428 #335638 #56804e #8cb272', CLOTH), mossD: mat('#09130f #14271e #264130 #41633f #6b9058', CLOTH),
  violet: mat('#10071e #24123a #3f226a #62408e #9474bc', CLOTH), straw: mat('#46341c #7a6034 #ae9050 #d8bc78 #f4e2ac', { edge: 0.35, line: 1.6 }), rope: mat('#4a3620 #7c6038 #b0925a #dcc48c', { edge: 0.3, line: 1.6 }),
  leather: mat('#160a0c #321c1a #573024 #825036 #b48058', { edge: 0.34, line: 1.8, cloth: 0.10 }), steel: mat('#10142a #28324e #4c5e80 #7e92b2 #b8c8dc #f2f8ff', { metal: 0.42, edge: 0.30, line: 1.8 }), lacquer: mat('#06060e #12131e #222534 #3a3f54 #666c86', { metal: 0.35, edge: 0.34, line: 1.8 }),
  gold: mat('#3c1a06 #7c440e #c08020 #eebc44 #fff0a8', { metal: 0.40, edge: 0.25, line: 1.6 }), silver: mat('#282a3c #545870 #9094ac #cacede #ffffff', { metal: 0.45, edge: 0.25 }), hole: mat('#030308 #08070e #100e1a', { rim: 0 }),
};

const arc = pts => { const n = pts.length - 1, a = pts[0], b = pts[n], mid = n % 2 ? V.mix(pts[(n - 1) / 2], pts[(n + 1) / 2], 0.5) : pts[n / 2]; return [a, n < 2 ? V.mix(a, b, 0.5) : V.sub(V.mul(mid, 2), V.mul(V.add(a, b), 0.5)), b]; };
/** Stoffbahn entlang der Punkte (Anfang, Mitte, Ende zählen). w0/w1 halbe Breite oben/unten, out
 *  Seite, auf der die Falten liegen; o: n Falten, w ihre Höhe, tip, th, bands (Borten), k, join */
export function panel(b, m, pts, w0, w1, out, o = {}) {
  const [a, e, c] = arc(pts); if (!o.join) b.g(); return b.cloth(m, a, e, c, V.cross(V.norm(V.sub(c, a)), out), w0, w1, { k: 0.7, ...o });
}
/** Mantelschöße: Bahnen hängen vom Rücken, wehen nach hinten (wind) und steigen (up).
 *  mats(i) Stoff, len(u, i) Länge, r0/r1 halbe Breite, sonst wie panel */
export function tails(b, sk, o) {
  const wind = o.wind ?? 0, up = o.up ?? 0; b.g();
  for (let i = 0; i < o.n; i++) {
    const u = o.n > 1 ? i / (o.n - 1) * 2 - 1 : 0, L = o.len(u, i);
    const pts = [0, 0.5, 1].map(f => { const w = sin(o.t * TAU - f * 3.2 + i * 0.6 + (o.ph ?? 0)) * (0.8 + wind * 0.08) * f * 2, out = wind * Math.pow(f, 1.25);
      return V.add(sk.up([u * o.w * (1 + o.flare * f), o.top, -o.back - (1 - u * u) * 2]), [w * 0.5 + up * u * (o.lift ?? 14) * f, -Math.sqrt(max(1 - Math.min(out / L, 0.95) ** 2, 0.05)) * L * f * (1 - 1.3 * up), -out - w - f * 2.8 - up * 8 * f]); });
    panel(b, o.mats(i), pts, o.r0, o.r1, [u * 1.1, 0, -1], { join: o.join ?? 1, k: 1, n: o.folds ?? 2, w: o.fold ?? 0.7, tip: o.tip ?? 0, bands: o.bands, th: 0.6 });
  }
}
/** Rumpf unter der Kleidung: Brustkorb und Taille, ineinander übergehend. w Schulterbreite,
 *  d Tiefe, waist, hips. Höhen gelten für eine Rumpfhöhe von 25 und passen sich an. */
export function trunk(b, m, sk, o = {}) {
  const w = o.w ?? 8.2, d = o.d ?? 5.4, t = o.waist ?? 5.8, h = o.hips ?? 6.4, Y = (sk.S.ref ?? sk.S.torso) / 25, at = pts => [...pts, ...mir(-1, pts)].map(q => sk.up([q[0], q[1] * Y, q[2]])), K = { k: 2.4 };
  b.g().hull(m, at([[w * 0.42, 25.4, -1.2], [w * 0.98, 22.6, 0], [w * 0.98, 21, -d * 0.55], [w * 0.88, 16.5, d * 0.70], [w * 0.92, 16, -d * 0.70], [w * 0.42, 18.4, d * 1.05], [w * 0.40, 22, -d * 0.95], [t, 10, d * 0.60], [t, 10, -d * 0.60]]), K);
  b.hull(m, at([[t * 1.02, 12, d * 0.62], [t * 1.02, 12, -d * 0.60], [t * 0.5, 12, d * 0.95], [h, 1, d * 0.62], [h, 1, -d * 0.72], [h * 0.5, 0, d * 0.92]]), K);
}
/** Ärmel von a nach c mit weiter Öffnung, unten hängt der Stoff als Spitze über.
 *  o: drop Überhang, neck Punkte der Schulter zum Hals hin, square hängt eckig (Kimono), trim Borte, y0/y1 Anfang und Ende (0..1), wind */
export function sleeve(b, m, a, c, r0, r1, o = {}) {
  const f = along(a, c, o.front ?? [0, 0, 1]), y0 = o.y0 ?? -0.10, y1 = o.y1 ?? 1, drop = o.drop ?? 0;
  const ring = (y, r, q) => Array.from({ length: 5 }, (_, i) => f([sin(i / 5 * TAU + q) * r, y, cos(i / 5 * TAU + q) * r])), hang = (y, k) => V.add(f([0, y, 0]), [0, -(r1 + drop) * k, -(o.wind ?? 0) * 0.22 * k]);
  b.g().hull(m, [...ring(y0, r0 * 0.62, 0), ...ring(y0 + 0.16, r0, 0.6), ...ring((y0 + y1) / 2, lerp(r0, r1, 0.6), 0.6), ...ring(y1, r1, 0), ...(o.neck ?? []), ...(drop ? [hang(y1 - 0.04, 1), hang(lerp(y0, y1, o.square ? 0.45 : 0.62), o.square ? 0.98 : 0.72)] : [])], { k: 0.8, soft: 4 });
  b.hose(m, f([0, y0 + 0.30, 0]), f([0.6, (y0 + y1) / 2 + 0.1, 0.4]), f([0, y1, 0]), V.sub(f([1, 0, 0]), f([0, 0, 0])), r0 * 0.96, r1 * 0.98, { n: o.n ?? 7, amp: o.fold ?? 0.075, amp0: 0, ph: o.ph ?? 0.3, k: 0.8 });
  if (o.trim) { const y = y1 - (o.band ?? 0.07); b.g().hull(o.trim, [...ring(y, lerp(r0, r1, 0.97) + 0.25, 0), ...ring(y1 + 0.02, r1 + 0.25, 0), ...(drop ? [hang(y1 - 0.03, 1.06), hang(y - 0.02, 0.98)] : [])], { soft: 3 }); }
  b.g().hull(C.hole, [...ring(y1 - 0.02, r1 * 0.80, 0.3), ...ring(y1 + 0.035, r1 * 0.80, 0.3), ...(drop ? [hang(y1 - 0.01, o.square ? 0.62 : 0.80), hang(y1 + 0.03, o.square ? 0.62 : 0.80)] : [])], { soft: 1 });
}
/** Hand am Ende des Unterarms e -> h. o: size, grip Achse eines gehaltenen Schafts (Faust),
 *  sign Schwertfinger, sonst locker geöffnet; back Richtung des Handrückens */
export function hand(b, m, e, h, o = {}) {
  const z = o.size ?? 2.5, d = V.norm(V.sub(h, e)), fist = !!o.grip; let s = V.sub(o.grip ?? [0.15, 0, 1], V.mul(d, V.dot(o.grip ?? [0.15, 0, 1], d))); s = V.len(s) < 0.1 ? V.norm(V.cross(d, [1, 0, 0])) : V.norm(s);
  let u = V.cross(d, s); if (V.dot(u, o.back ?? [0, 0.3, 1]) < 0) u = V.mul(u, -1); const at = (x, y, l) => V.add(h, V.mul(V.add(V.add(V.mul(s, x), V.mul(u, y)), V.mul(d, l)), z));
  b.g().hull(m, [at(0.62, 0.25, -0.95), at(-0.62, 0.25, -0.95), at(0.55, -0.35, -0.95), at(-0.55, -0.35, -0.95), at(0.92, 0.34, 0.35), at(-0.92, 0.34, 0.35), at(0.85, -0.42, 0.35), at(-0.85, -0.42, 0.35), at(0, 0.5, 0.1)], { soft: 2, k: 0.4 });
  for (let i = 0; i < 4; i++) {
    const x = (i - 1.5) * 0.46, long = [0.86, 1, 0.95, 0.76][i], out = o.sign && i < 2, k = fist || (o.sign && !out);
    if (k) b.prism(m, at(x, 0.26, 0.30), at(x, 0.10, 0.98), z * 0.24, z * 0.22, { n: 5, k: 0.25 }).prism(m, at(x, 0.10, 0.98), at(x, -0.72, 0.62), z * 0.23, z * 0.18, { n: 5, k: 0.25 });
    else { const c = out ? 0 : 0.30, q = at(x * 1.12, 0.06 - c * 0.3, 0.35 + long * 0.82); b.prism(m, at(x, 0.05, 0.25), q, z * 0.23, z * 0.20, { n: 5, k: 0.25 }).prism(m, q, at(x * 1.10, -c - 0.15, 0.35 + long * (out ? 1.7 : 1.45)), z * 0.20, z * 0.11, { n: 5, k: 0.2 }); }
  }
  const t = o.thumb ?? 1; b.prism(m, at(t * 0.72, -0.10, -0.35), at(t * (fist ? 0.80 : 1.18), -0.42, 0.35), z * 0.27, z * 0.22, { n: 5, k: 0.4 }).prism(m, at(t * (fist ? 0.80 : 1.18), -0.42, 0.35), at(t * (fist ? 0.15 : 1.20), fist ? -0.72 : -0.40, fist ? 0.70 : 0.95), z * 0.22, z * 0.13, { n: 5, k: 0.3 });
}
/** Schuh mit Absatz, Spann und Sohle; toe hebt die Ferse. m2 Sohle */
export function shoe(b, m, m2, an, toe, z = 1, o = {}) {
  const F = v => V.add(an, rotX(-toe)(V.mul([v[0], v[1], v[2]], z))), both = pts => [...pts, ...mir(-1, pts)].map(F), L = o.long ?? 8.2;
  b.g().hull(m, both([[2.3, 2.8, -2.7], [2.3, 2.8, 2.0], [2.6, -2.7, -4.3], [1.3, -0.6, -4.7], [3.0, -2.7, 4.4], [1.8, 0.4, 4.0], [1.5, -2.7, L], [1.2, -1.2, L - 0.6]]), { soft: 3 });
  b.g().hull(m2, both([[2.6, -2.5, -4.4], [2.6, -3.45, -4.3], [3.1, -2.5, 4.2], [3.1, -3.45, 4.2], [1.5, -2.5, L + 0.3], [1.5, -3.45, L + 0.1]]), { soft: 1 });
}
/** Bein: Schenkel und Wade mit Muskel, darauf wahlweise ein Stiefelschaft.
 *  o: up, low Stoffe; r Schenkel, r1 Knie, r2 Knöchel; shaft, cuff, strap; shoe, sole, size */
export function limb(b, sk, side, o) {
  const R = side === 'R', h = R ? sk.hipR : sk.hipL, k = R ? sk.knR : sk.knL, a = R ? sk.anR : sk.anL, r = o.r ?? 5, r1 = o.r1 ?? 3.8, r2 = o.r2 ?? 2.7, T = along(h, k), S = along(k, a), both = (f, pts) => [...pts, ...mir(-1, pts)].map(f);
  b.g().hull(o.up, both(T, [[r * 0.75, -0.06, r * 0.7], [r * 0.95, 0.05, -r * 0.6], [r * 0.85, 0.45, r * 0.75], [r * 0.80, 0.55, -r * 0.70], [r1 * 0.95, 1.02, r1 * 0.80], [r1 * 0.90, 1.0, -r1 * 0.82]]), { k: 1.6, soft: 5 });
  b.hull(o.low ?? o.up, both(S, [[r1 * 0.90, -0.04, r1 * 0.90], [r1 * 0.90, 0.0, -r1 * 0.78], [r1 * 0.95, 0.30, -r1 * 0.95], [r1 * 0.7, 0.32, r1 * 0.62], [r2 * 0.8, 1.0, r2 * 0.75], [r2 * 0.75, 1.0, -r2 * 0.8]]), { k: 1.6, soft: 5 });
  if (o.shaft) {
    const y = o.shaftY ?? 0.18, q = r1 * 1.16, ring = (f, r, z = 0) => Array.from({ length: 6 }, (_, i) => S([sin(i / 6 * TAU) * r, f, cos(i / 6 * TAU) * r + z])); b.g().hull(o.shaft, [...ring(y, q), ...ring(0.34, q * 1.03, -0.6), ...ring(0.84, r2 * 1.16), ...ring(1.05, r2 * 1.12, 0.4)], { soft: 5 });
    b.g().hull(o.cuff ?? o.shaft, [...ring(y - 0.07, q * 1.10), ...ring(y + 0.06, q * 1.20, -0.2), S([0, y - 0.12, q * 1.1]), S([0, y + 0.13, q * 1.15])], { soft: 3 });
    for (const f of o.straps ?? []) { const rr = lerp(q, r2, (f - 0.3) / 0.6) * 1.06; b.g().prism(o.strap, S([0, f - 0.022, 0]), S([0, f + 0.022, 0]), rr, rr, { n: 7 }); if (o.buckle) b.g().hull(o.buckle, [[-1, f - 0.035, rr], [1, f - 0.035, rr], [-1, f + 0.035, rr], [1, f + 0.035, rr], [0, f, rr + 0.9]].map(S), { soft: 1 }); }
  }
  if (o.shoe) shoe(b, o.shoe, o.sole ?? C.black, a, R ? sk.p.toeR : sk.p.toeL, o.size ?? 1, o); return S;
}
/** Weites Hosenbein (Hakama) mit gelegten Falten, folgt Schenkel und Schienbein; down: wie weit es
 *  übers Schienbein reicht, bands Borten */
export function wide(b, m, sk, side, o) {
  const R = side === 'R', h = R ? sk.hipR : sk.hipL, k = R ? sk.knR : sk.knL, a = R ? sk.anR : sk.anL, g = R ? -1 : 1, low = V.add(V.mix(k, a, o.down), [g * 0.5 + sin((o.t ?? 0) * TAU) * 0.3, 0, -(o.wind ?? 0) * 0.16]);
  const top = V.add(h, [g * 0.2, 2.8, 0]); b.g().hose(m, top, V.add(k, V.mul(V.sub(k, V.mix(top, low, 0.6)), 0.25)), low, [1, 0, 0], o.r0, o.r1, { n: o.n ?? 9, amp: o.amp ?? 0.08, ph: o.ph ?? 0.1, bands: o.bands });
}
/** Gürtel, Schärpe: kantiger Ring aus Lagen. y0, y1 Höhe im Rumpf, r Halbmesser */
export const sash = (b, m, sk, y0, y1, rx, rz, o = {}) => b.g().prism(m, sk.up([0, y0, o.z ?? 0]), sk.up([0, y1, o.z ?? 0]), rx, o.r1 ?? rx, { n: o.n ?? 8, flat: rz / rx, up: sk.tx[0], soft: 0.6 });
/** Wehendes Band aus einer flachen Bahn */
export function band(b, m, from, len, t, o = {}) {
  const wind = o.wind ?? 3, up = o.up ?? 0, pts = [0, 0.5, 1].map(f => { const w = sin(t * TAU - f * 4 + (o.ph ?? 0)) * (1.2 + wind * 0.10) * f; return V.add(from, [w * 0.7 + (o.x ?? 0) * f, -len * f * max(1 - wind * 0.045, 0.15) * (1 - 1.9 * up) + w * 0.5, -(2 + wind * 1.15) * f * (o.fwd ? -0.3 : 1) - w]); });
  panel(b, m, pts, (o.r ?? 1.6) * 0.75, (o.r ?? 1.6) * 1.15, o.out ?? [0.8, 0, -0.6], { w: 0.25, th: 0.35, tip: 0.10, bands: o.bands });
}
