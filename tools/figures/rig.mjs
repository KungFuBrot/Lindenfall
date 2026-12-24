// Menschengestalt mit Gelenken: Posen geben Hüfte, Hände, Füße und Neigung vor,
// Ellbogen und Knie rechnet die Kinematik aus.
import { V, rotX, rotY, rotZ, lerp, smooth } from './engine.mjs';

export const REST = {
  hip: [0, 0, 0], lean: 0, side: 0, twist: 0, headP: 0, headY: 0, headR: 0,
  hR: [-15, 34, 5], hL: [15, 34, 5], fR: [-6, 0, 0], fL: [6, 0, 0], toeR: 0, toeL: 0,
  wep: [0, 1, 0], wind: 0, lift: 0, glow: 1, t: 0,
  // two: linke Hand am Griff | sheath: Klinge in der Scheide | mouth/eye: Mund auf, Lider | up: Haar und Stoff steigen
  two: 0, sheath: 0, mouth: 0, eye: 1, up: 0, yaw: 0, a: 0, b: 0, c: 0,
};
/** Waffenrichtung drehen statt schrumpfen; Halbkreise gehen über den Kopf */
function swing(a, b, t, deep = 0) {
  a = V.norm(a); b = V.norm(b); const c = V.dot(a, b); if (c < -0.25 && deep < 2) { const m = V.norm(V.add(V.add(a, b), [0.01, 1.6, 0.02])); return t < 0.5 ? swing(a, m, t * 2, deep + 1) : swing(m, b, t * 2 - 1, deep + 1); }
  const w = Math.acos(Math.max(Math.min(c, 1), -0.999)), s = Math.sin(w); return s < 1e-3 ? b : V.add(V.mul(a, Math.sin((1 - t) * w) / s), V.mul(b, Math.sin(t * w) / s));
}
export function mixPose(a, b, t) {
  const o = {};
  for (const k in REST) { const x = a[k] ?? REST[k], y = b[k] ?? REST[k]; o[k] = k === 'wep' ? swing(x, y, t) : Array.isArray(x) ? V.mix(x, y, t) : lerp(x, y, t); }
  return o;
}
/** Schlüsselposen [[zeit, pose, 'snap'?], ...] -> Pose zur Zeit t; "snap" schnellt */
export function keyed(keys, t) {
  let i = 0; while (i < keys.length - 2 && t > keys[i + 1][0]) i++;
  const [t0, a] = keys[i], [t1, b, how] = keys[i + 1];
  let u = Math.min(Math.max((t - t0) / (t1 - t0 || 1), 0), 1); u = how === 'snap' ? 1 - (1 - u) ** 3 : smooth(u);
  return mixPose({ ...REST, ...a }, { ...REST, ...b }, u);
}
export function bend(a, c, l1, l2, pole) {   // Gelenkpunkt zwischen a und c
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
  // Kleidung ist für einen Rumpf der Höhe "ref" gezeichnet und streckt sich mit.
  const fit = S.torso / (S.ref ?? S.torso), raw = v => V.add(hip, tilt(v)), up = v => raw([v[0], v[1] * fit, v[2]]);
  const chest = raw([0, S.torso * 0.72, 0]), neck = raw([0, S.torso, 0]);
  const hf = v => tilt(rotY(p.headY)(rotZ(p.headR)(rotX(p.headP - p.lean * 0.6)(v))));
  const head = V.add(neck, hf([0, S.neck + S.head * 0.86, 0.8]));
  const shR = raw([-S.sh, S.torso * 0.88, 0]), shL = raw([S.sh, S.torso * 0.88, 0]);
  const hipR = V.add(hip, rotY(p.twist * 0.4)([-S.hipw, 0, 0])), hipL = V.add(hip, rotY(p.twist * 0.4)([S.hipw, 0, 0]));
  // Hände sind relativ zu den Füßen angegeben und folgen der Hüfte.
  const k = (S.leg + S.torso) / 57;
  const [elR, haR] = bend(shR, p.hRabs ?? V.add(V.mul(p.hR, k), p.hip), S.arm, S.arm, tilt([-0.7, -0.5, -1]));
  const [elL, haL] = bend(shL, p.hLabs ?? V.add(V.mul(p.hL, k), p.hip), S.arm, S.arm, tilt([0.7, -0.5, -1]));
  const ank = f => [f[0] * S.hipw / 5.5, f[1] + 3.5, f[2]];
  const [knR, anR] = bend(hipR, ank(p.fR), S.leg / 2, S.leg / 2, [-0.15, 0, 1]);
  const [knL, anL] = bend(hipL, ank(p.fL), S.leg / 2, S.leg / 2, [0.15, 0, 1]);
  return { S, p, hip, chest, neck, head, hf, tilt, up, shR, shL, elR, elL, haR, haL, hipR, hipL, knR, knL, anR, anL,
    ax: [hf([1, 0, 0]), hf([0, 1, 0]), hf([0, 0, 1])], tx: [tilt([1, 0, 0]), tilt([0, 1, 0]), tilt([0, 0, 1])] };
}
/** Wehendes Band aus flachen Gliedern (Schärpe, Stirnband, Haarschleife) */
export function ribbon(b, m, from, len, t, o = {}) {
  const pts = [], n = o.n ?? 5; const wind = o.wind ?? 3, up = o.up ?? 0;
  for (let j = 0; j <= n; j++) { const f = j / n, w = Math.sin(t * Math.PI * 2 - f * 4 + (o.ph ?? 0)) * (1.2 + wind * 0.10) * f;
    pts.push(V.add(from, [w * 0.7 + (o.x ?? 0) * f, -len * f * Math.max(1 - wind * 0.045, 0.15) * (1 - 1.9 * up) + w * 0.5, -(2 + wind * 1.15) * f - w])); }
  b.chain(m, pts, o.r ?? 1.7, (o.r ?? 1.7) * 0.75, { k: 0.8, bands: o.bands });
}
