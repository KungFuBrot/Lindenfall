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
        [wave * 0.5 + (o.up ?? 0) * u * 10 * f, -Math.sqrt(Math.max(1 - Math.min(out / o.len, 0.95) ** 2, 0.05)) * len * f * (1 - 1.35 * (o.up ?? 0)), -out - wave - f * 2.5 - (o.up ?? 0) * 8 * f]));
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
      pts.push(V.add(V.add(sk.head, sk.hf([u * R * (o.spread ?? 0.75), R * 0.15 - f * 2, -R * 0.62])), [u * 2 * f + w * 0.6, -f * o.len * (1 - Math.min((o.wind ?? 0) * 0.03, 0.6)) * (1 - 1.7 * (o.up ?? 0)), -f * (2 + (o.wind ?? 0)) - w * 0.4]));
    }
    b.chain(m, pts, o.r ?? 3.2, 0.9, { k: 2.4 });
  }
}
/** Spitze Strähnen: list = [von, nach, Radius] in Kopfmaßen (1 = Kopfradius) */
export function spikes(b, m, sk, list, o = {}) {
  const R = sk.S.head, at = v => V.add(sk.head, sk.hf(V.mul(v, R)));
  for (const [a, z, r, mid] of list) {
    const w = o.sway ? [Math.sin((o.t ?? 0) * Math.PI * 2 + a[0] * 3) * 0.04, (o.up ?? 0) * 0.5, -(o.wind ?? 0) * 0.02] : [0, 0, 0]; const e = V.add(z, w);
    if (mid) b.cap(m, at(a), at(mid), r * R, r * R * 0.72, { k: 1.2 }).cap(m, at(mid), at(e), r * R * 0.72, 0.3, { k: 0.8 }); else b.cap(m, at(a), at(e), r * R, 0.3, { k: 1.2 });
  }
}
/** Wehendes Band aus flachen Gliedern (Schärpe, Stirnband, Haarschleife) */
export function ribbon(b, m, from, len, t, o = {}) {
  const pts = [], n = o.n ?? 5; const wind = o.wind ?? 3, up = o.up ?? 0;
  for (let j = 0; j <= n; j++) { const f = j / n, w = Math.sin(t * Math.PI * 2 - f * 4 + (o.ph ?? 0)) * (1.2 + wind * 0.10) * f;
    pts.push(V.add(from, [w * 0.7 + (o.x ?? 0) * f, -len * f * Math.max(1 - wind * 0.045, 0.15) * (1 - 1.9 * up) + w * 0.5, -(2 + wind * 1.15) * f - w])); }
  b.chain(m, pts, o.r ?? 1.7, (o.r ?? 1.7) * 0.75, { k: 0.8, bands: o.bands });
}
/** Gemaltes Anime-Gesicht (Body.paint). o: iris [dunkel, mittel, hell], brow, slant (Zorn), mouth, eye, blush, white,
 *  lash, ex/ey/ew/eh Lage und Größe der Augen, shape 'slit' für Masken und Kreaturen */
export function face(o) {
  const ex = o.ex ?? 0.36, ey = o.ey ?? -0.05, ew = o.ew ?? 0.185, eh = (o.eh ?? 0.128), open = o.eye ?? 1, sl = o.slant ?? 0.10; const lash = o.lash ?? '#160c1e';
  return (x, y, z, v) => {
    if (z < 0.10) return null; const s = x < 0 ? -1 : 1, dx = x * s - ex, yy = y - ey - sl * dx; const dark = v < 0.40;
    const u = dx / ew, top = eh * open, bot = eh * (0.35 + 0.65 * open);
    if (o.marks) { const c = o.marks(x, y, z); if (c) return c; }
    // Lidstrich oben, Wimpernspitze außen
    const arch = 1 - 0.55 * u * u;
    if (Math.abs(u) < 1.18 && yy > top * arch - 0.045 && yy < top * arch + (o.lid ?? 0.066) + (u > 0.6 ? 0.03 : 0)) return lash;
    if (open > 0.12 && Math.abs(u) < 1 && yy <= top * arch && yy > -bot * (1 - 0.35 * u * u)) {
      const px = x - s * ex, ri = o.ri ?? Math.min(ew * 0.64, eh * 1.02), iu = (dx + 0.010) / ri, iv = (yy - eh * 0.10) / (ri * 1.12);
      const hx = px + ri * 0.34, hy = yy - ri * 0.44; if (hx * hx + hy * hy < ri * ri * 0.085) return '#ffffff';
      const ir = iu * iu + iv * iv; if (ir < 1) { if (!o.nopupil && ir < 0.20) return lash; return iv > 0.30 ? o.iris[0] : iv > -0.30 ? o.iris[1] : o.iris[2]; }
      return dark || yy > top * arch - 0.10 ? (o.whiteD ?? '#8f8fa4') : (o.white ?? '#dcdce6');
    }
    if (open > 0.12 && Math.abs(u) < 0.62 && yy <= -bot * (1 - 0.35 * u * u) && yy > -bot * (1 - 0.35 * u * u) - 0.035) return o.under ?? '#8a4a50';
    if (o.brow) { const b = y - (ey + eh + 0.128 + (o.browY ?? 0)) - (sl * 1.6) * dx + 0.30 * dx * dx; if (Math.abs(dx - 0.01) < 0.25 && Math.abs(b) < (o.browW ?? 0.044) * (1 - 0.6 * Math.max(dx, 0) / 0.25)) return o.brow; }
    const my = o.my ?? -0.58, m = o.mouth ?? 0;
    if (m > 0.08) { const a = x / (0.10 + 0.05 * m), c = (y - my + 0.10 * m) / (0.05 + 0.13 * m); if (a * a + c * c < 1) return c > 0.45 && m > 0.4 ? '#f4eef0' : c < -0.35 ? '#c0505c' : '#4a1018'; }
    else if (Math.abs(x) < 0.145 && Math.abs(y - my + 0.30 * x * x) < 0.022) return o.lip ?? '#7a3a3c'; else if (Math.abs(x) < 0.075 && Math.abs(y - my + 0.085) < 0.018) return o.lipD ?? '#b47868';
    if (Math.abs(Math.abs(x) - 0.05) < 0.022 && Math.abs(y + 0.345) < 0.018) return o.nose ?? '#96584e';
    if (o.blush && Math.abs(dx - 0.06) < 0.15 && Math.abs(y - ey + 0.36) < 0.05) return o.blush;
    return null;
  };
}
