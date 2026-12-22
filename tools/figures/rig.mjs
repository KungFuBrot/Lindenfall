// Menschengestalt mit Gelenken: Posen geben Hüfte, Hände, Füße und Neigung vor,
// Ellbogen und Knie rechnet die Kinematik aus.
import { V, rotX, rotY, rotZ, lerp, smooth } from './engine.mjs';

export const REST = {
  hip: [0, 0, 0], lean: 0, side: 0, twist: 0, headP: 0, headY: 0, headR: 0,
  hR: [-15, 34, 5], hL: [15, 34, 5], fR: [-6, 0, 0], fL: [6, 0, 0], toeR: 0, toeL: 0,
  wep: [0, 1, 0], wind: 0, lift: 0, glow: 1, t: 0,
};
export function mixPose(a, b, t) {
  const o = {};
  for (const k in REST) { const x = a[k] ?? REST[k], y = b[k] ?? REST[k]; o[k] = Array.isArray(x) ? V.mix(x, y, t) : lerp(x, y, t); }
  return o;
}
/** Schlüsselposen [[zeit, pose, 'snap'?], ...] -> Pose zur Zeit t; "snap" schnellt */
export function keyed(keys, t) {
  let i = 0; while (i < keys.length - 2 && t > keys[i + 1][0]) i++;
  const [t0, a] = keys[i], [t1, b, how] = keys[i + 1];
  let u = Math.min(Math.max((t - t0) / (t1 - t0 || 1), 0), 1); u = how === 'snap' ? 1 - (1 - u) ** 3 : smooth(u);
  return mixPose({ ...REST, ...a }, { ...REST, ...b }, u);
}
function bend(a, c, l1, l2, pole) {   // Gelenkpunkt zwischen a und c
  const d = V.sub(c, a); const L = Math.min(V.len(d), (l1 + l2) * 0.999); const n = V.norm(d);
  const x = (l1 * l1 - l2 * l2 + L * L) / (2 * L); const y = Math.sqrt(Math.max(l1 * l1 - x * x, 0));
  const side = V.norm(V.sub(pole, V.mul(n, V.dot(pole, n))));
  return [V.add(a, V.add(V.mul(n, x), V.mul(side, y))), V.add(a, V.mul(n, L))];
}
/** Gelenkpunkte. s: Maße {leg, torso, sh (Schulterbreite), arm, head (Kopfradius)} */
export function skeleton(p, s) {
  const S = { leg: 32, torso: 25, sh: 11, hipw: 5.5, arm: 13.5, head: 12, neck: 4, ...s };
  const tilt = v => rotY(p.twist)(rotZ(p.side)(rotX(p.lean)(v)));
  const hip = V.add([0, S.leg + 2, 0], p.hip);
  const up = v => V.add(hip, tilt(v));
  const chest = up([0, S.torso * 0.72, 0]), neck = up([0, S.torso, 0]);
  const hf = v => tilt(rotY(p.headY)(rotZ(p.headR)(rotX(p.headP - p.lean * 0.6)(v))));
  const head = V.add(neck, hf([0, S.neck + S.head * 0.86, 0.8]));
  const shR = up([-S.sh, S.torso * 0.88, 0]), shL = up([S.sh, S.torso * 0.88, 0]);
  const hipR = V.add(hip, rotY(p.twist * 0.4)([-S.hipw, 0, 0])), hipL = V.add(hip, rotY(p.twist * 0.4)([S.hipw, 0, 0]));
  // Hände sind relativ zu den Füßen angegeben und folgen der Hüfte.
  const k = (S.leg + S.torso) / 57;
  const [elR, haR] = bend(shR, V.add(V.mul(p.hR, k), p.hip), S.arm, S.arm, tilt([-0.7, -0.5, -1]));
  const [elL, haL] = bend(shL, V.add(V.mul(p.hL, k), p.hip), S.arm, S.arm, tilt([0.7, -0.5, -1]));
  const ank = f => [f[0] * S.hipw / 5.5, f[1] + 3.5, f[2]];
  const [knR, anR] = bend(hipR, ank(p.fR), S.leg / 2, S.leg / 2, [-0.15, 0, 1]);
  const [knL, anL] = bend(hipL, ank(p.fL), S.leg / 2, S.leg / 2, [0.15, 0, 1]);
  return { S, p, hip, chest, neck, head, hf, tilt, up, shR, shL, elR, elL, haR, haL, hipR, hipL, knR, knL, anR, anL,
    ax: [hf([1, 0, 0]), hf([0, 1, 0]), hf([0, 0, 1])], tx: [tilt([1, 0, 0]), tilt([0, 1, 0]), tilt([0, 0, 1])] };
}
/** Fuß/Stiefel */
export function boot(b, m, an, toe, size = 1, o = {}) {
  const f = rotX(-toe)([0, -1, 6 * size]);
  b.cap(m, V.add(an, [0, -1, -1.5]), V.add(an, f), 3.4 * size, 2.7 * size, { k: 2, ...o });
}
/** Umhang aus nebeneinander hängenden, weich verschmolzenen Bahnen.
 *  o: w (Breite oben), flare, len, r, wind (wie weit er nach hinten weht), t (Zeit 0..1), torn, bands */
export function cape(b, m, sk, o) {
  const n = o.n ?? 6, seg = 5; b.g();
  for (let i = 0; i < n; i++) {
    const u = i / (n - 1) * 2 - 1; const pts = [];
    const len = o.len * (1 - (o.torn ?? 0.12) * (0.5 + 0.5 * Math.sin(i * 2.7 + 1)) + (1 - Math.abs(u)) * 0.04);
    for (let j = 0; j <= seg; j++) {
      const f = j / seg; const wave = Math.sin(o.t * Math.PI * 2 - f * 3.2 + i * 0.9) * (0.8 + (o.wind ?? 0) * 0.09) * f * 2.2;
      const out = (o.wind ?? 0) * Math.pow(f, 1.25);
      pts.push(V.add(sk.up([u * o.w * (1 + (o.flare ?? 0.5) * f), sk.S.torso * 0.92, -(o.back ?? 5) - (1 - u * u) * 2.2]),
        [wave * 0.5, -Math.sqrt(Math.max(1 - Math.min(out / o.len, 0.95) ** 2, 0.05)) * len * f, -out - wave - f * 2.5]));
    }
    b.chain(m, pts, o.r ?? 3.4, (o.r ?? 3.4) * 0.75, { k: 3.2, bands: o.bands });
  }
}
/** Haarsträhnen vom Hinterkopf */
export function locks(b, m, sk, o) {
  for (let i = 0; i < o.n; i++) {
    const u = o.n > 1 ? i / (o.n - 1) * 2 - 1 : 0; const pts = []; const R = sk.S.head;
    for (let j = 0; j <= 4; j++) {
      const f = j / 4; const w = Math.sin(o.t * Math.PI * 2 - f * 2.6 + i) * 1.4 * f;
      pts.push(V.add(V.add(sk.head, sk.hf([u * R * (o.spread ?? 0.75), R * 0.15 - f * 2, -R * 0.62])), [u * 2 * f + w * 0.6, -f * o.len * (1 - (o.wind ?? 0) * 0.02), -f * (2 + (o.wind ?? 0)) - w * 0.4]));
    }
    b.chain(m, pts, o.r ?? 3.2, 0.9, { k: 2.4 });
  }
}
/** Augenpaar */
export function eyes(b, m, sk, o = {}) {
  const R = sk.S.head;
  for (const s of [-1, 1]) {
    const c = V.add(sk.head, sk.hf([s * R * (o.x ?? 0.36), R * (o.y ?? -0.06), R * (o.z ?? 0.90)]));
    b.ell(m, c, [o.w ?? 1.25, o.h ?? 2.0, 1.2], { ax: sk.ax });
  }
}
