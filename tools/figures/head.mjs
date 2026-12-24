// Köpfe mit Charakter: Schädel, Kieferlinie, Wangenknochen, Brauenbogen, Augäpfel mit Lidern,
// Nase und Lippen sind Form; Iris, Wimpern, Brauen, Falten und weiche Schatten sind Malerei.
// Maße in Kopfradien (1 = R), +y oben, +z Blickrichtung.
import { V, clamp, lerp, smooth } from './engine.mjs';

const hex = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16) / 255);
const FACE = {
  // Schädel: jaw Kieferbreite, chin Kinnlänge, chinW Kinnbreite, puff volle Wangen, gaunt eingefallene
  wide: 1, jaw: 1, chin: 1, chinW: 1, cheek: 1, ridge: 1, gaunt: 0, puff: 0.35,
  // Nase: Länge, Breite, wie weit sie vorspringt, Höcker
  noseL: 1, noseW: 1, noseO: 1, hook: 0,
  // Augen: Abstand, Höhe, Breite, Öffnung, Neigung (+ = außen hoch), Lidfalte, Schatten darunter, Wimpern
  ex: 0.335, ey: -0.02, ew: 0.170, eh: 0.082, tilt: 0.10, lid: 1, bags: 0, lash: 1,
  iris: ['#123a66', '#2c6ca8', '#6cb0d8'], ink: '#1a0e18', white: '#eceaf0',
  // Brauen: Farbe, Dicke, Höhe, Neigung (+ = Zorn), Länge
  brow: '#5c3c20', browW: 0.040, browY: 0, browT: 0.10, browL: 1,
  // Mund: Höhe, Breite, Fülle, Mundwinkel (+ = Lächeln), Farbe
  my: -0.575, mw: 0.155, full: 1, smile: 0, lip: '#9a4648', lipL: '#c4736c',
  // Haut: Farbe der weichen Schatten und der durchbluteten Stellen
  shadow: '#7a3a34', warm: '#d8705c', blush: null, age: 0, stubble: null, scar: null, freckles: 0,
  mouth: 0, eye: 1,
};
const BALL = 0.158;   // Halbmesser des Augapfels samt Lid

/** Kopf samt Hals. o überschreibt FACE. */
export function head(b, m, sk, o = {}) {
  const F = { ...FACE, ...o }, R = sk.S.head, at = v => V.add(sk.head, sk.hf(V.mul(v, R))), ax = sk.ax, w = F.wide, K = k => ({ k: R * k }), E = k => ({ ax, k: R * k }), S = [-1, 1];
  const low = -0.87 - 0.16 * (F.chin - 1);
  // Schädel, Stirn, Mittelgesicht, Unterkiefer
  b.g().ell(m, at([0, 0.17, -0.10]), [R * 0.77 * w, R * 0.81, R * 0.86], { ax }); b.ell(m, at([0, 0.20, 0.24]), [R * 0.59 * w, R * 0.50, R * 0.57], E(0.20));
  b.ell(m, at([0, -0.22, 0.27]), [R * 0.53 * w, R * 0.46, R * 0.53], E(0.20)); b.ell(m, at([0, -0.56, 0.26]), [R * 0.32 * w * F.jaw, R * 0.31 * F.chin, R * 0.41], E(0.17));
  for (const s of S) {
    const corner = [s * 0.465 * w * F.jaw, -0.38, 0.03];
    const jawl = [s * (0.27 * w * F.jaw + 0.03 * F.chinW), low + 0.19, 0.30]; b.cap(m, at(corner), at(jawl), R * 0.100, R * 0.100, K(0.22)); b.cap(m, at(jawl), at([s * 0.11 * F.chinW, low + 0.05, 0.50]), R * 0.100, R * 0.092, K(0.18));   // Kieferlinie
    b.cap(m, at([s * 0.60 * w, -0.04, 0.10]), at(corner), R * 0.085, R * 0.095, K(0.20));                                   // Kaumuskel
    b.cap(m, at([s * 0.36, -0.19, 0.64]), at([s * 0.635 * w, -0.04, 0.24]), R * 0.082 * F.cheek, R * 0.074 * F.cheek, K(0.16));   // Jochbein
    b.cap(m, at([s * 0.10, 0.175, 0.80]), at([s * 0.51, 0.185, 0.57]), R * 0.055 * F.ridge, R * 0.046, K(0.10));            // Brauenbogen
    if (F.puff) b.ball(m, at([s * 0.34, -0.36, 0.50]), R * (0.13 + 0.09 * F.puff), K(0.26));
  }
  b.ell(m, at([0, -0.55, 0.59]), [R * 0.19, R * 0.17, R * 0.18], E(0.22)); b.ball(m, at([0, low + 0.045, 0.555]), R * 0.112 * F.chinW, K(0.11));   // Mundpartie, Kinn
  // Abzüge: Augenhöhlen, bei Hageren die Wangen
  for (const s of S) {
    b.ell(m, at([s * F.ex, F.ey + 0.03, 1.00]), [R * 0.215, R * 0.130, R * 0.200], { ...E(0.13), neg: 1 });
    if (F.gaunt) b.ell(m, at([s * 0.51, -0.42, 0.78]), [R * 0.17, R * 0.23, R * 0.26 * Math.sqrt(F.gaunt)], { ...E(0.20), neg: 1 });
  }
  // Augäpfel, darüber die Lider als schmale Wülste auf der Kugel
  const EZ = 0.655 - 0.05 * (w - 1), F1 = F.eye, lid = (s, u, up) => {
    const dx = u * F.ew, y = F.ey + F.tilt * dx + (up ? F.eh * (0.10 + 0.90 * F1) * archOf(u) + 0.018 : -F.eh * 0.60 * (0.5 + 0.5 * F1) * sagOf(u) - 0.014), dy = y - F.ey; return at([s * (F.ex + dx), y, EZ + Math.sqrt(Math.max((BALL + 0.004) ** 2 - dx * dx * 0.72 - dy * dy, 0.0009))]);
  };
  for (const s of S) {
    b.ell(m, at([s * F.ex, F.ey, EZ]), [R * BALL * 1.16, R * BALL, R * BALL], E(0.030));
    for (const [up, r] of [[1, 0.020 * F.lid ** 0.5], [0, 0.013]]) for (let i = 0; i < 4; i++) { const u0 = -1.02 + i * 0.53, u1 = u0 + 0.53; b.cap(m, lid(s, u0, up), lid(s, u1, up), R * r * (i ? 1 : 0.6), R * r * (i < 3 ? 1 : 0.7), K(0.022)); }
  }
  // Nase: Rücken, Spitze, Flügel
  const tip = -0.30 - 0.06 * (F.noseL - 1), out = 0.925 + 0.10 * (F.noseO - 1), midN = at([0, lerp(0.10, tip, 0.5), 0.862 + 0.05 * F.hook + 0.05 * (F.noseO - 1)]);
  b.cap(m, at([0, 0.12, 0.795]), midN, R * 0.046 * F.noseW, R * 0.050 * F.noseW, K(0.07)); b.cap(m, midN, at([0, tip, out]), R * 0.052 * F.noseW, R * 0.066 * F.noseW, K(0.06));
  for (const s of S) b.ball(m, at([s * 0.078 * F.noseW, tip - 0.030, 0.862]), R * 0.047 * F.noseW, K(0.035));
  // Lippen: geschwungene Oberlippe, vollere Unterlippe
  const my = F.my, mw = F.mw, cy = F.smile * 0.03, f = F.full, open = F.mouth * 0.05;
  for (const s of S) { b.cap(m, at([s * 0.022, my + 0.022, 0.800]), at([s * mw * 0.92, my + cy, 0.715]), R * 0.020 * f, R * 0.007, K(0.035)); b.cap(m, at([0, my - 0.050 * f - open, 0.785]), at([s * mw * 0.62, my - 0.030 * f + cy * 0.6 - open, 0.745]), R * 0.029 * f, R * 0.012 * f, K(0.040)); }
  // Ohren und Hals
  for (const s of S) b.g().ell(m, at([s * 0.785 * w, -0.08, -0.04]), [R * 0.070, R * 0.180, R * 0.115], { ax });
  if (o.neck !== 0) {
    b.g().cap(m, V.add(sk.neck, [0, -2, 0]), V.add(sk.head, sk.hf([0, -R * 0.35, -R * 0.12])), (o.neckR ?? 3.9), (o.neckR ?? 3.9) * 0.92);
    for (const s of S) b.cap(m, sk.up([s * 0.9, 24.5 * (sk.S.ref ? sk.S.ref / 25 : 1), 2.6]), V.add(sk.head, sk.hf([s * R * 0.50, -R * 0.42, -R * 0.10])), 0.8, 1.0, { k: 1.2 });
  }
  b.paint(m, sk.head, sk.ax, R, paint(F)); b.head = sk.head;
}
/** Augenform: Oberlid mit Scheitel innen, Unterlid flacher, tiefster Punkt außen */
const archOf = u => Math.max(1 - Math.abs(u + 0.12) ** 2.2 / 1.18, 0), sagOf = u => Math.max(1 - Math.abs(u - 0.10) ** 2.4, 0);

/** Malerei auf dem Gesicht: legt durchscheinende Schichten übereinander, liefert [r, g, b, Deckkraft]. */
function paint(F) {
  const [i0, i1, i2] = F.iris.map(hex), ink = hex(F.ink), white = hex(F.white), brow = hex(F.brow), lip = hex(F.lip), lipL = hex(F.lipL), dim = hex(F.shadow), warm = hex(F.warm), blush = F.blush && hex(F.blush), stub = F.stubble && hex(F.stubble);
  const S = 0.015, edge = (d, soft = S) => clamp(0.5 - d / (soft * 2)), fold = V.mix(dim, ink, 0.25);   // edge: weiche Kante, 1 innen, 0 außen
  let C = [0, 0, 0], A = 0; const lay = (c, a) => { a = clamp(a); if (a < 0.004) return; const n = a + A * (1 - a), k = A * (1 - a); C = [(c[0] * a + C[0] * k) / n, (c[1] * a + C[1] * k) / n, (c[2] * a + C[2] * k) / n]; A = n; };
  /** Weicher Fleck: 1 in der Mitte, 0 am Rand */
  const blob = (x, y, cx, cy, rx, ry) => { const q = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2; return q < 1 ? (1 - q) ** 1.5 : 0; };
  const my = F.my, tipY = -0.30 - 0.06 * (F.noseL - 1);
  return (x, y, z) => {
    if (z < 0.05 || Math.abs(x) > 1.1 || Math.abs(y) > 1.3) return null;
    A = 0; const s = x < 0 ? -1 : 1, X = x * s, dx = X - F.ex, u = dx / F.ew, yy = y - F.ey - F.tilt * dx;
    if (F.marks) { const c = F.marks(x, y, z); if (c) return c; }
    // Weiche Schatten modellieren die Form, durchblutete Stellen nehmen ihr das Wächserne
    lay(dim, 0.20 * blob(X, y, F.ex - 0.05, F.ey + 0.115, F.ew * 1.5, 0.15) + 0.10 * blob(X, y, 0.095 * F.noseW, 0.02, 0.07, 0.22));
    lay(dim, 0.10 * blob(X, y, F.ex, F.ey - 0.12, F.ew * 1.25, 0.09) + (0.09 * (1 - Math.min(F.puff, 1)) + 0.28 * F.gaunt) * blob(X, y, 0.50, -0.36, 0.22, 0.17));
    lay(dim, 0.18 * blob(x, y, 0, tipY - 0.085, 0.11, 0.055) + 0.20 * blob(x, y, 0, my - 0.115 - 0.02 * F.full, 0.12, 0.05) + 0.10 * blob(x, y, 0, (tipY + my) / 2 - 0.02, 0.022, 0.07));
    lay(warm, 0.17 * blob(X, y, 0.42, -0.24, 0.24, 0.15) + 0.20 * blob(x, y, 0, tipY + 0.02, 0.09, 0.08) + 0.10 * blob(x, y, 0, -0.80, 0.14, 0.10));
    if (blush) lay(blush, 0.42 * blob(X, y, F.ex + 0.05, F.ey - 0.25, 0.22, 0.12));
    lay([1, 0.97, 0.92], 0.20 * blob(x, y, 0.006, tipY + 0.030, 0.030, 0.034) + 0.10 * blob(x, y, -0.004, -0.06, 0.022, 0.20));
    if (Math.abs(u) < 1.6 && Math.abs(yy) < 0.34) {
      const open = F.eye, top = F.eh * (0.10 + 0.90 * open) * archOf(u), bot = -F.eh * 0.60 * (0.5 + 0.5 * open) * sagOf(u);
      // Lidfalte und Schatten zwischen Falte und Wimpern
      if (F.lid && Math.abs(u) < 1.05) { const cr = yy - top - 0.052 * F.lid - 0.012 * u, fade = 1 - (Math.abs(u) / 1.05) ** 3; lay(fold, edge(Math.abs(cr) - 0.004, 0.012) * 0.62 * fade); if (cr < 0 && yy > top) lay(dim, 0.16 * fade); }
      if (Math.abs(u) < 1 && open > 0.10 && yy <= top + S && yy >= bot - S) {
        const inn = edge(yy - top, 0.008) * edge(bot - yy, 0.008), ri = Math.min(F.ew * 0.60, F.eh * 1.10), px = dx + 0.012, py = yy - F.eh * 0.10, r = Math.hypot(px, py * 0.95) / ri, a = Math.atan2(py, px), sh = smooth(clamp((yy - top + F.eh * 0.70) / (F.eh * 0.75)));
        lay(V.mix(white, [0.50, 0.42, 0.52], clamp(sh * 0.80 + Math.abs(u) ** 3 * 0.42)), inn); lay([0.80, 0.42, 0.40], inn * 0.7 * blob(u, yy, -0.98, 0, 0.18, 0.05));
        if (r < 1.06) {
          const t = clamp(0.52 - py / ri * 0.62), ray = 0.10 * (Math.sin(a * 11 + 0.6) * 0.6 + Math.sin(a * 23) * 0.4) * clamp((r - 0.42) * 5), base = t < 0.5 ? V.mix(i0, i1, t * 2) : V.mix(i1, i2, t * 2 - 1);
          let c = base.map(v => clamp(v * (1 + ray) + ray * 0.2)); c = V.mix(c, V.mul(i0, 0.35), smooth((r - 0.80) / 0.16) * 0.85); c = V.mix(c, V.mul(i0, 0.30), clamp((py / ri - 0.10) * 0.9)); c = V.mix(c, i2, 0.65 * clamp(1 - Math.abs(r - 0.66) / 0.18) * clamp(-py / ri * 1.6 - 0.25));
          lay(c, inn * edge(r - 1, 0.05)); lay(ink, inn * edge(r - 0.40, 0.06)); }
        const gx = x - s * F.ex + ri * 0.34, gy = py - ri * 0.36; lay([1, 1, 1], inn * edge(Math.hypot(gx, gy * 1.1) / ri - 0.25, 0.05)); lay([1, 1, 1], inn * 0.55 * edge(Math.hypot(gx - ri * 0.72, gy + ri * 0.80) / ri - 0.12, 0.05));
      }
      // Oberer Wimpernkranz: innen fein, außen kräftig, läuft in einen Schwung aus
      if (u > -1.06 && u < 1.42) {
        const thick = (0.010 + 0.024 * smooth((u + 1) / 1.7)) * (0.55 + 0.45 * F.lash), wing = u > 0.72 ? (u - 0.72) ** 1.4 * 0.13 * F.lash : 0, d = yy - top - wing; lay(ink, Math.min(edge(-d - thick * 0.45, 0.009), edge(d - thick * (u > 0.95 ? clamp((1.42 - u) / 0.47) : 1), 0.009)) * clamp((u + 1.06) * 6));
        if (F.lash > 0.8) for (const [k, L, bend] of [[0.42, 0.040, 0.35], [0.66, 0.052, 0.6], [0.88, 0.058, 0.95]]) { const h = yy - F.eh * (0.10 + 0.90 * open) * archOf(k) - thick * 0.6, q = h / (L * F.lash); if (q > 0 && q < 1) lay(ink, 0.85 * edge(Math.abs(dx - k * F.ew - h * bend) - 0.008 * (1 - q), 0.008)); }
      }
      if (u > -0.75 && u < 1.05) { const db = yy - bot; lay(V.mix(ink, dim, 0.45), edge(Math.abs(db + 0.006) - 0.004, 0.010) * (0.18 + 0.62 * smooth((u + 0.3) / 1.1)) * clamp((1.05 - u) * 6)); lay([1, 0.90, 0.84], 0.16 * edge(Math.abs(db + 0.026) - 0.005, 0.012) * (1 - u * u * 0.8)); }
      if (F.bags) { const bg = yy - bot + 0.066 + 0.022 * u * u; if (Math.abs(u) < 0.95) { lay(fold, edge(Math.abs(bg) - 0.003, 0.012) * 0.55 * F.bags * (1 - u * u)); if (bg > 0 && yy < bot) lay(dim, 0.20 * F.bags * (1 - u * u)); } }
    }
    // Brauen: innen kräftig, nach außen spitz, aus schrägen Härchen
    { const bu = (X - 0.10) / (0.44 * F.browL); if (bu > -0.06 && bu < 1.05) {
      const mid = F.ey + 0.205 + F.browY - F.browT * (0.40 - bu) * 0.62 + 0.050 * Math.sin(Math.min(Math.max(bu, 0), 1) * Math.PI), wd = F.browW * (bu < 0.12 ? 0.66 + bu * 2.8 : 1 - 0.84 * Math.max(bu - 0.30, 0) / 0.70), d = Math.abs(y - mid) - wd;
      lay(brow, edge(d, 0.012) * (0.88 + 0.12 * Math.sin((X * 0.8 - y * (0.6 - bu)) * 170 + 3 * Math.sin(X * 37)) * Math.sin(X * 53 + 1)) * clamp((bu + 0.06) * 12)); } }
    // Mund
    const mx = x / F.mw, amx = Math.abs(mx), curve = F.smile * 0.05 * mx * mx + 0.008 * Math.cos(mx * 5) * 0.6, strong = 0.42 + 0.42 * Math.min(F.full, 1);
    if (F.mouth > 0.08) {
      const M = F.mouth, q = (x / (F.mw * (0.72 + 0.25 * M))) ** 2 + ((y - my + 0.075 * M) / (0.04 + 0.115 * M)) ** 2, c = (y - my + 0.075 * M) / (0.04 + 0.115 * M);
      lay(lip, strong * clamp((1.55 - q) / 0.35)); if (q < 1.1) { lay([0.20, 0.05, 0.08], edge(q - 1, 0.05)); if (c > 0.46 && M > 0.35) lay([0.95, 0.93, 0.94], edge(q - 0.86, 0.05)); if (c < -0.25) lay([0.70, 0.28, 0.32], 0.9 * edge(q - 0.80, 0.08)); }
    } else if (amx < 1.25) {
      const c = y - my - curve + 0.012, k = clamp(1 - mx * mx * 0.80), up = 0.050 * k * F.full * (1 - 0.26 * Math.exp(-((mx * 6) ** 2))), dn = 0.066 * clamp(1 - mx * mx * 1.05) * F.full;
      if (F.full > 0) { lay(lip, strong * edge(c - up, 0.010) * edge(-c, 0.010)); lay(lipL, strong * 0.90 * edge(-c - dn, 0.012) * edge(c, 0.010)); lay([1, 0.88, 0.84], 0.30 * F.full * blob(x, c, -0.012, -dn * 0.52, F.mw * 0.34, 0.016)); }
      const ln = Math.abs(c) - 0.0065 * (1.3 - 0.6 * amx); lay(V.mul(lip, 0.40), edge(ln, 0.009) * clamp((1.12 - amx) * 7)); lay(fold, 0.42 * blob(X, y, F.mw * 1.05, my + curve + 0.012 * F.smile, 0.028, 0.022));
    }
    // Nase: Löcher, Flügelfalte
    { const nx = X - 0.058 * F.noseW, ny = y - tipY + 0.062, q = (nx / 0.030) ** 2 + ((ny - nx * 0.35) / 0.012) ** 2; lay([0.36, 0.15, 0.15], 0.72 * clamp((1.5 - q) / 1.2)); const w = Math.hypot((X - 0.082 * F.noseW) / 1.0, (y - tipY + 0.028) / 1.15) - 0.052 * F.noseW; if (X > 0.10 * F.noseW) lay(fold, 0.26 * edge(Math.abs(w) - 0.002, 0.012) * clamp((tipY + 0.03 - y) * 14 + 0.5)); }
    // Alter: Nasolabialfalten, Krähenfüße, Stirn
    if (F.age) {
      const n1 = X - (0.135 + (-0.33 - y) * 0.42); if (y < -0.33 && y > -0.64) lay(fold, edge(Math.abs(n1) - 0.004, 0.014) * 0.62 * F.age * clamp((y + 0.64) * 9));
      for (const k of [-1, 0, 1]) { const cx = X - (F.ex + F.ew * 1.15), cy = y - F.ey - k * (0.022 + cx * 0.42); if (cx > 0 && cx < 0.12) lay(fold, 0.50 * F.age * (1 - cx * 8) * edge(Math.abs(cy) - 0.003, 0.008)); }
      for (const [fy, fw] of [[0.38, 0.32], [0.47, 0.26]]) { const q = y - fy - 0.015 * Math.sin(x * 12); if (X < fw) lay(fold, 0.42 * F.age * (1 - X / fw) * edge(Math.abs(q) - 0.003, 0.010)); }
    }
    if (F.scar) { const [x0, y0, x1, y1, wd] = F.scar, L = Math.hypot(x1 - x0, y1 - y0), t = ((x - x0) * (x1 - x0) + (y - y0) * (y1 - y0)) / (L * L); if (t > 0 && t < 1) { const d = ((x - x0) * (y1 - y0) - (y - y0) * (x1 - x0)) / L, r = wd * Math.sin(Math.PI * Math.max(t, 0.05)); lay([0.52, 0.22, 0.22], 0.75 * edge(Math.abs(d) - r, 0.007)); lay([0.97, 0.78, 0.70], 0.70 * edge(Math.abs(d + 0.007) - r * 0.35, 0.005)); } }
    if (stub) { const jaw = clamp((-y - 0.40) * 5), g = Math.sin(x * 210) * Math.sin(y * 190 + x * 70); lay(stub, jaw * (0.24 + 0.12 * g)); }
    if (F.freckles && Math.abs(y + 0.21) < 0.10 && X < 0.48) { const g = Math.sin(x * 61 + 1.7) * Math.sin(y * 83 + x * 23); lay([0.62, 0.34, 0.24], 0.55 * smooth((g - 0.66) / 0.18) * (1 - Math.abs(y + 0.21) * 8)); }
    return A > 0.004 ? [C[0], C[1], C[2], A] : null;
  };
}

/** Haarsträhnen als flache, spitz zulaufende Bänder, die sich um den Kopf legen.
 *  list = [Wurzel, Mitte, Spitze, Breite] in Kopfmaßen; o: t, wind, up, sway, n Rillen je Strähne,
 *  tip Anteil der Spitze, th Dicke (glatt anliegendes Haar: klein) */
export function locks(b, m, sk, list, o = {}) {
  const R = sk.S.head, at = v => V.add(sk.head, sk.hf(V.mul(v, R)));
  for (const [i, [a, c, e, w]] of list.entries()) {
    const sw = o.sway ? Math.sin((o.t ?? 0) * Math.PI * 2 + i * 0.9) * 0.035 * o.sway : 0;
    const E = [e[0] + sw, e[1] + (o.up ?? 0) * 0.55, e[2] - (o.wind ?? 0) * 0.022], Q = [c[0] + sw * 0.4, c[1] + (o.up ?? 0) * 0.16, c[2] - (o.wind ?? 0) * 0.007];
    const mid = V.mix(V.mix(a, E, 0.5), Q, 0.5), out = V.norm([mid[0] * 0.75, mid[1] - 0.1, mid[2] + 0.30]), side = sk.hf(V.cross(V.norm(V.sub(E, a)), out)), r = R * w;
    b.g().cloth(m, at(a), at(Q), at(E), side, r * 0.78, r * 1.10, { th: r * (o.th ?? 0.18), w: r * (o.th ?? 0.18) * 0.7, n: o.n ?? 2, tip: o.tip ?? 0.62, k: 0 });
  }
}
