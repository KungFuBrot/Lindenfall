// Köpfe mit Charakter: Schädel, Kiefer, Wangenknochen, Brauenbogen, Augenhöhlen,
// Nase und Lippen sind Form; Iris, Lider, Brauen und Falten sind Malerei darauf.
// Maße in Kopfradien (1 = R), +y oben, +z Blickrichtung.
import { V, clamp, lerp, smooth } from './engine.mjs';

const hex = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16) / 255);
const FACE = {
  // Schädel
  wide: 1, jaw: 1, chin: 1, chinW: 1, cheek: 1, ridge: 1, gaunt: 0,
  // Nase: Länge, Breite, wie weit sie vorspringt, Höcker
  noseL: 1, noseW: 1, noseO: 1, hook: 0,
  // Augen: Abstand, Höhe, Breite, Öffnung, Neigung (+ = außen hoch), Lidfalte, Schatten darunter
  ex: 0.335, ey: -0.02, ew: 0.170, eh: 0.082, tilt: 0.10, lid: 1, bags: 0, lash: 1,
  iris: ['#123a66', '#2c6ca8', '#6cb0d8'], ink: '#1a0e18', white: '#e4e2ea',
  // Brauen: Farbe, Dicke, Höhe, Neigung (+ = Zorn), Länge
  brow: '#5c3c20', browW: 0.040, browY: 0, browT: 0.10, browL: 1,
  // Mund: Höhe, Breite, Fülle, Mundwinkel (+ = Lächeln), Farbe
  my: -0.575, mw: 0.155, full: 1, smile: 0, lip: '#9a4648', lipL: '#c4736c',
  blush: null, age: 0, stubble: null, scar: null, freckles: 0,
  mouth: 0, eye: 1,
};

/** Kopf samt Hals. o überschreibt FACE. */
export function head(b, m, sk, o = {}) {
  const F = { ...FACE, ...o }, R = sk.S.head, at = v => V.add(sk.head, sk.hf(V.mul(v, R))), ax = sk.ax, w = F.wide;
  const low = -0.86 - 0.16 * (F.chin - 1);
  b.g().ell(m, at([0, 0.16, -0.08]), [R * 0.77 * w, R * 0.82, R * 0.86], { ax });
  b.ell(m, at([0, -0.20, 0.24]), [R * 0.60 * w, R * 0.60, R * 0.56], { ax, k: R * 0.26 });
  b.ell(m, at([0, -0.54, 0.25]), [R * 0.37 * w * F.jaw, R * 0.38 * F.chin, R * 0.44], { ax, k: R * 0.20 });
  for (const s of [-1, 1]) {
    b.cap(m, at([s * 0.53 * w * F.jaw, -0.36, 0.0]), at([s * 0.13 * F.chinW, low + 0.03, 0.50]), R * 0.135, R * 0.105, { k: R * 0.16 });
    b.cap(m, at([s * 0.43, -0.15, 0.58]), at([s * 0.62 * w, -0.05, 0.28]), R * 0.080 * F.cheek, R * 0.085 * F.cheek, { k: R * 0.22 });
    b.cap(m, at([s * 0.10, 0.165, 0.80]), at([s * 0.52, 0.17, 0.56]), R * 0.055 * F.ridge, R * 0.05, { k: R * 0.10 });
  }
  for (const s of [-1, 1]) b.ball(m, at([s * 0.36, -0.35, 0.47]), R * 0.21 * (1 - 0.35 * F.gaunt), { k: R * 0.26 });
  b.ball(m, at([0, low, 0.54]), R * 0.125 * F.chinW, { k: R * 0.12 });
  // Abzüge: Augenhöhlen, bei Hageren die Wangen
  for (const s of [-1, 1]) {
    b.ell(m, at([s * 0.335, 0.00, 0.99]), [R * 0.21, R * 0.125, R * 0.17], { ax, neg: 1, k: R * 0.12 });
    if (F.gaunt) b.ell(m, at([s * 0.50, -0.44, 0.72]), [R * 0.18, R * 0.24, R * 0.22 * F.gaunt], { ax, neg: 1, k: R * 0.16 });
  }
  // Nase: Rücken, Spitze, Flügel
  const tip = -0.30 - 0.06 * (F.noseL - 1), out = 0.955 + 0.10 * (F.noseO - 1);
  b.cap(m, at([0, 0.10, 0.80]), at([0, lerp(0.10, tip, 0.5), 0.865 + 0.05 * F.hook + 0.05 * (F.noseO - 1)]), R * 0.040 * F.noseW, R * 0.048 * F.noseW, { k: R * 0.06 });
  b.cap(m, at([0, lerp(0.10, tip, 0.5), 0.865 + 0.05 * F.hook + 0.05 * (F.noseO - 1)]), at([0, tip, out]), R * 0.048 * F.noseW, R * 0.062 * F.noseW, { k: R * 0.05 });
  for (const s of [-1, 1]) b.ball(m, at([s * 0.075 * F.noseW, tip - 0.035, 0.865]), R * 0.046 * F.noseW, { k: R * 0.04 });
  // Lippen
  const my = F.my, mw = F.mw * 0.80;
  b.cap(m, at([-mw * 0.7, my - 0.056, 0.745]), at([mw * 0.7, my - 0.056, 0.745]), R * 0.028 * F.full, R * 0.028 * F.full, { k: R * 0.06 });
  // Ohren und Hals
  for (const s of [-1, 1]) b.g().ell(m, at([s * 0.785 * w, -0.10, -0.04]), [R * 0.075, R * 0.175, R * 0.11], { ax });
  if (o.neck !== 0) {
    b.g().cap(m, V.add(sk.neck, [0, -2, 0]), V.add(sk.head, sk.hf([0, -R * 0.35, -R * 0.12])), (o.neckR ?? 3.9), (o.neckR ?? 3.9) * 0.92);
    for (const s of [-1, 1]) b.cap(m, sk.up([s * 0.9, 24.5 * (sk.S.ref ? sk.S.ref / 25 : 1), 2.6]), V.add(sk.head, sk.hf([s * R * 0.50, -R * 0.42, -R * 0.10])), 0.8, 1.0, { k: 1.2 });
  }
  b.paint(m, sk.head, sk.ax, R, paint(F)); b.head = sk.head;
}

/** Malerei auf dem Gesicht: liefert Farbe oder [r, g, b, Deckkraft]. */
function paint(F) {
  const iris = F.iris.map(hex), ink = hex(F.ink), white = hex(F.white), brow = hex(F.brow), lip = hex(F.lip), lipL = hex(F.lipL);
  const open = F.eye, line = (c, a) => [c[0], c[1], c[2], clamp(a)];
  const edge = (d, soft) => clamp(0.5 - d / soft);   // weiche Kante: 1 innen, 0 außen
  const S = 0.016;
  return (x, y, z, v) => {
    if (z < 0.05) return null;
    if (F.marks) { const c = F.marks(x, y, z); if (c) return c; }
    const s = x < 0 ? -1 : 1, dx = x * s - F.ex, u = dx / F.ew, yy = y - F.ey - F.tilt * dx;
    // Augenform: oberes Lid gewölbt mit Scheitel innen, unteres flacher
    const arch = Math.max(1 - Math.abs(u + 0.12) ** 2.2 / 1.18, 0), sag = Math.max(1 - Math.abs(u - 0.10) ** 2.4, 0);
    const top = F.eh * (0.12 + 0.88 * open) * arch, bot = -F.eh * 0.62 * (0.5 + 0.5 * open) * sag;
    if (Math.abs(u) < 1.45) {
      // Oberer Lidstrich, außen dicker, mit Wimpernzug
      const thick = (0.020 + 0.020 * clamp(u * 0.6 + 0.6)) * F.lash, d = yy - top;
      const flick = u > 0.80 ? (u - 0.80) * 0.075 : 0;
      if (u > -1.02 && u < 1.26 && d > -thick * 0.5 - S && d < thick + flick + S) { const a = Math.min(edge(-d - thick * 0.4, S * 2), edge(d - thick - flick, S * 2)) * clamp((1.26 - u) * 6) * clamp((u + 1.02) * 8); if (a > 0.05) return line(ink, a); }
      if (Math.abs(u) < 1 && open > 0.10 && yy <= top && yy >= bot) {
        const ri = Math.min(F.ew * 0.56, F.eh * 1.02), px = dx + 0.010, py = yy - F.eh * 0.12, r = Math.hypot(px, py * 0.94) / ri;
        const gx = x - s * F.ex + ri * 0.36, gy = py - ri * 0.40; if (Math.hypot(gx, gy) < ri * 0.26) return [1, 1, 1, 0.96];
        if (r < 1.03) {
          if (r < 0.40) return ink; if (r > 0.88) return line(V.mul(iris[0], 0.55), 1);
          const t = clamp(0.5 - py / ri * 0.62), c = t < 0.5 ? V.mix(iris[0], iris[1], t * 2) : V.mix(iris[1], iris[2], t * 2 - 1); return c;
        }
        const sh = smooth(clamp((yy - top + F.eh * 0.75) / (F.eh * 0.8))); return V.mul(V.mix(white, [0.42, 0.40, 0.54], clamp(sh * 0.85 + Math.abs(u) ** 3 * 0.35)), 1);
      }
      // Unteres Lid, Lidfalte, Tränensack
      const db = yy - bot; if (Math.abs(u - 0.15) < 0.80 && db < S && db > -0.020 - S) return line(V.mix(ink, [0.62, 0.36, 0.34], 0.45), edge(-db - 0.014, S * 2) * edge(db, S * 2) * 0.72 * (0.5 + 0.5 * clamp(u + 0.6)));
      const cr = yy - top - 0.062 * F.lid; if (F.lid && Math.abs(u) < 0.95 && Math.abs(cr) < 0.022) return line([0.40, 0.20, 0.20], edge(Math.abs(cr) - 0.006, S) * 0.55 * (1 - u * u * 0.8));
      if (F.bags) { const bg = yy - bot + 0.062 + 0.02 * u * u; if (Math.abs(u) < 0.85 && Math.abs(bg) < 0.030) return line([0.42, 0.24, 0.30], edge(Math.abs(bg) - 0.008, 0.02) * 0.6 * F.bags * (1 - u * u)); }
    }
    // Brauen: innen kräftig, nach außen spitz; einzelne Härchen am Rand
    { const bu = (x * s - 0.10) / (0.44 * F.browL); if (bu > -0.03 && bu < 1.04) {
      const mid = F.ey + 0.205 + F.browY - F.browT * (0.40 - bu) * 0.62 + 0.085 * Math.sin(Math.min(bu, 1) * Math.PI) * 0.55, wd = F.browW * (bu < 0.12 ? 0.72 + bu * 2.3 : 1 - 0.80 * Math.max(bu - 0.35, 0) / 0.65);
      const d = Math.abs(y - mid) - wd; if (d < S) return line(brow, edge(d, S * 1.6) * 0.95); } }
    // Mund
    const my = F.my, mx = x / F.mw, curve = F.smile * 0.05 * mx * mx + 0.010 * Math.cos(mx * 5) * 0.6;
    if (F.mouth > 0.08) {
      const M = F.mouth, a = x / (F.mw * (0.72 + 0.25 * M)), c = (y - my + 0.075 * M) / (0.04 + 0.115 * M), q = a * a + c * c;
      if (q < 1) return c > 0.52 && M > 0.35 ? [0.95, 0.93, 0.94] : c < -0.30 ? [0.70, 0.28, 0.32] : [0.22, 0.05, 0.08];
      if (q < 1.30) return line(lip, 0.8 * clamp((1.30 - q) / 0.2));
    } else if (Math.abs(mx) < 1.12) {
      const c = y - my - curve + 0.016, k = 1 - mx * mx * 0.72;
      const ln = Math.abs(c) - 0.008 * (1.2 - 0.5 * Math.abs(mx)); if (ln < S * 0.7) return line(V.mul(lip, 0.45), edge(ln, S) * clamp((1.12 - Math.abs(mx)) * 6));
      if (F.full > 0) { const up = 0.052 * k * F.full * (1 - 0.22 * Math.exp(-((mx * 7) ** 2))), dn = -0.070 * k * F.full;
        if (c > 0 && c < up) return line(lip, 0.72 * clamp((up - c) / 0.012)); if (c < 0 && c > dn) return line(lipL, 0.62 * clamp((c - dn) / 0.018)); }
      const un = c + 0.105 * F.full; if (Math.abs(mx) < 0.55 && Math.abs(un) < 0.02) return line([0.45, 0.24, 0.24], 0.30 * edge(Math.abs(un) - 0.004, 0.02));
    }
    // Nasenlöcher und Schatten unter der Spitze
    { const nx = Math.abs(x) - 0.060 * F.noseW, ny = y + 0.362 + 0.06 * (F.noseL - 1); const q = (nx / 0.030) ** 2 + (ny / 0.014) ** 2; if (q < 1.6) return line([0.30, 0.13, 0.14], clamp((1.6 - q) * 1.2) * 0.85); }
    // Alter: Nasolabialfalten, Krähenfüße, Stirn
    if (F.age) {
      const ax = Math.abs(x), n1 = ax - (0.135 + (-0.33 - y) * 0.42); if (y < -0.34 && y > -0.62 && Math.abs(n1) < 0.020) return line([0.36, 0.18, 0.18], edge(Math.abs(n1) - 0.004, 0.018) * 0.62 * F.age);
      for (const k of [-1, 0, 1]) { const cx = ax - (F.ex + F.ew * 1.15), cy = y - F.ey - k * (0.022 + cx * 0.42); if (cx > 0 && cx < 0.10 && Math.abs(cy) < 0.010) return line([0.36, 0.18, 0.18], 0.45 * F.age * (1 - cx * 9)); }
      for (const [fy, fw] of [[0.40, 0.30], [0.49, 0.24]]) { const q = y - fy - 0.015 * Math.sin(x * 12); if (ax < fw && Math.abs(q) < 0.011) return line([0.40, 0.22, 0.20], 0.42 * F.age * (1 - ax / fw)); }
    }
    if (F.scar) { const [x0, y0, x1, y1, wd] = F.scar, L = Math.hypot(x1 - x0, y1 - y0), t = ((x - x0) * (x1 - x0) + (y - y0) * (y1 - y0)) / (L * L); if (t > 0 && t < 1) { const d = Math.abs((x - x0) * (y1 - y0) - (y - y0) * (x1 - x0)) / L - wd * Math.sin(Math.PI * Math.max(t, 0.05)); if (d < 0.014) return line(d < -0.004 ? [0.93, 0.70, 0.62] : [0.55, 0.26, 0.26], edge(d, 0.014) * 0.85); } }
    if (F.stubble) { const jaw = clamp((-y - 0.40) * 5) * clamp(1.4 - Math.abs(my - y + 0.02) * 0); const g = Math.sin(x * 210) * Math.sin(y * 190 + x * 70); if (jaw > 0) return line(hex(F.stubble), jaw * (0.26 + 0.12 * g)); }
    if (F.freckles && Math.abs(y + 0.22) < 0.09 && Math.abs(x) < 0.45) { const g = Math.sin(x * 61 + 1.7) * Math.sin(y * 83 + x * 23); if (g > 0.78) return line([0.62, 0.34, 0.24], 0.55); }
    if (F.blush) { const q = ((x * s - F.ex - 0.04) / 0.20) ** 2 + ((y - F.ey + 0.25) / 0.10) ** 2; if (q < 1) return line(hex(F.blush), (1 - q) * 0.42); }
    return null;
  };
}

/** Haarsträhnen als flache, spitz zulaufende, gebogene Bänder.
 *  list = [Wurzel, Mitte, Spitze, Breite] in Kopfmaßen; o: t, wind, up, sway */
export function locks(b, m, sk, list, o = {}) {
  const R = sk.S.head, at = v => V.add(sk.head, sk.hf(V.mul(v, R)));
  for (const [i, [a, c, e, w]] of list.entries()) {
    const sw = o.sway ? Math.sin((o.t ?? 0) * Math.PI * 2 + i * 0.9) * 0.035 * o.sway : 0;
    const E = [e[0] + sw, e[1] + (o.up ?? 0) * 0.55, e[2] - (o.wind ?? 0) * 0.022], C = [c[0] + sw * 0.4, c[1] + (o.up ?? 0) * 0.16, c[2] - (o.wind ?? 0) * 0.007];
    b.curl(m, at(a), at(C), at(E), R * w * (o.flat ?? 0.62));
    if (o.apart !== false) b.g();
  }
}
