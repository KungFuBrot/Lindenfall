// Köpfe im Anime-Stil, aber mit Charakter: glatte Schädel mit schmalem Kinn, kleine Nase, große
// Augen mit kräftigem Lidstrich. Form ist nur, was die Umrisse prägt, der Rest ist Malerei.
// Maße in Kopfradien (1 = R), +y oben, +z Blickrichtung.
import { V, clamp, lerp, smooth } from './engine.mjs';

const hex = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16) / 255);
const FACE = {
  // Schädel: jaw Kieferbreite, chin Kinnlänge, chinW Kinnbreite, puff volle Wangen, gaunt eingefallene
  wide: 1, jaw: 1, chin: 1, chinW: 1, cheek: 1, ridge: 1, gaunt: 0, puff: 0.35,
  // Nase: Länge, Breite, wie weit sie vorspringt, Höcker
  noseL: 1, noseW: 1, noseO: 1, hook: 0,
  // Augen: Abstand, Höhe, Breite, Öffnung, Neigung (+ = außen hoch), Lidfalte, Schatten darunter, Wimpern;
  // big: wie stark sie für den Anime-Stil wachsen (Kinder und Frauen 1, alte Männer um 0,4)
  big: 1, ex: 0.345, ey: -0.09, ew: 0.170, eh: 0.082, tilt: 0.10, lid: 1, bags: 0, lash: 1,
  iris: ['#123a66', '#2c6ca8', '#6cb0d8'], halo: null, ink: '#1a0e18', white: '#eceaf0',
  // Brauen: Farbe, Dicke, Höhe, Neigung (+ = Zorn), Länge
  brow: '#5c3c20', browW: 0.040, browY: 0, browT: 0.10, browL: 1,
  // Mund: Höhe, Breite, Fülle, Mundwinkel (+ = Lächeln), smirk: ein Winkel höher, Farbe
  my: -0.575, mw: 0.155, full: 1, smile: 0, smirk: 0, lip: '#9a4648', lipL: '#c4736c',
  // Haut: Farbe der weichen Schatten und der durchbluteten Stellen
  shadow: '#7a3a34', warm: '#d8705c', blush: null, age: 0, stubble: null, scar: null, freckles: 0,
  mouth: 0, eye: 1,
};

/** Kopf samt Hals. o überschreibt FACE. */
export function head(b, m, sk, o = {}) {
  const F = { ...FACE, ...o }; F.ew *= 1 + 0.16 * F.big; F.eh += 0.052 * F.big;
  const R = sk.S.head, at = v => V.add(sk.head, sk.hf(V.mul(v, R))), ax = sk.ax, w = F.wide, K = k => ({ k: R * k }), E = k => ({ ax, k: R * k }), S = [-1, 1], low = -0.89 - 0.18 * (F.chin - 1);
  // Schädel, Stirn, Wangen; das Gesicht läuft glatt auf ein schmales Kinn zu
  b.g().ell(m, at([0, 0.17, -0.10]), [R * 0.77 * w, R * 0.81, R * 0.86], { ax }); b.ell(m, at([0, 0.14, 0.24]), [R * 0.62 * w, R * 0.54, R * 0.58], E(0.22));
  b.ell(m, at([0, -0.22, 0.27]), [R * 0.56 * w, R * 0.42, R * 0.53], E(0.22)); b.ell(m, at([0, -0.52, 0.29]), [R * 0.33 * w * F.jaw, R * 0.31 * F.chin, R * 0.40], E(0.20));
  for (const s of S) {
    const corner = [s * 0.44 * w * F.jaw, -0.38, 0.06], jawl = [s * (0.25 * w * F.jaw + 0.02 * F.chinW), low + 0.21, 0.32];
    b.cap(m, at(corner), at(jawl), R * 0.095, R * 0.090, K(0.24)); b.cap(m, at(jawl), at([s * 0.055 * F.chinW, low + 0.055, 0.51]), R * 0.090, R * 0.080, K(0.18));   // Kieferlinie
    b.cap(m, at([s * 0.60 * w, -0.04, 0.12]), at(corner), R * 0.080, R * 0.090, K(0.24));
    if (F.cheek > 1.05) b.cap(m, at([s * 0.38, -0.20, 0.62]), at([s * 0.62 * w, -0.06, 0.26]), R * 0.066 * F.cheek, R * 0.060 * F.cheek, K(0.18));   // Jochbein nur bei markanten Köpfen
    if (F.ridge > 0.8) b.cap(m, at([s * 0.10, F.ey + 0.245, 0.79]), at([s * 0.50, F.ey + 0.255, 0.57]), R * 0.044 * F.ridge, R * 0.036, K(0.12));
    if (F.puff) b.ball(m, at([s * 0.33, -0.36, 0.50]), R * (0.13 + 0.08 * F.puff), K(0.28));
  }
  b.ball(m, at([0, low + 0.05, 0.55]), R * 0.092 * F.chinW, K(0.13));
  for (const s of S) {   // flache Augenmulden, darin die leicht gewölbten Augen
    b.ell(m, at([s * F.ex, F.ey + 0.02, 1.03]), [R * (F.ew + 0.06), R * (F.eh + 0.06), R * 0.205], { ...E(0.14), neg: 1 });
    if (F.gaunt) b.ell(m, at([s * 0.51, -0.42, 0.78]), [R * 0.17, R * 0.22, R * 0.22 * Math.sqrt(F.gaunt)], { ...E(0.22), neg: 1 });
    b.ell(m, at([s * F.ex, F.ey, 0.66 - 0.05 * (w - 1)]), [R * (F.ew + 0.012), R * (F.eh + 0.035), R * 0.150], E(0.05));
  }
  // Nase: kurzer, feiner Rücken und eine kleine Spitze
  const tip = -0.315 - 0.05 * (F.noseL - 1), out = 0.905 + 0.09 * (F.noseO - 1), nw = 0.62 + 0.38 * F.noseW * F.noseW, midN = at([0, lerp(0.02, tip, 0.5), 0.826 + 0.05 * F.hook + 0.045 * (F.noseO - 1)]);
  b.cap(m, at([0, 0.06, 0.775]), midN, R * 0.028 * nw, R * 0.032 * nw, K(0.07)); b.cap(m, midN, at([0, tip, out]), R * 0.034 * nw, R * 0.036 * nw, K(0.05));
  if (F.noseW > 1.05) for (const s of S) b.ball(m, at([s * 0.062 * F.noseW, tip - 0.018, 0.842]), R * 0.036 * F.noseW, K(0.035));
  const my = F.my, f = 0.4 + 0.4 * F.full; b.cap(m, at([-F.mw * 0.45, my - 0.040, 0.760]), at([F.mw * 0.45, my - 0.040, 0.760]), R * 0.020 * f, R * 0.020 * f, K(0.06));   // Unterlippe
  for (const s of S) b.g().ell(m, at([s * 0.785 * w, -0.10, -0.04]), [R * 0.070, R * 0.180, R * 0.115], { ax });
  if (o.neck !== 0) {
    b.g().cap(m, V.add(sk.neck, [0, -2, 0]), V.add(sk.head, sk.hf([0, -R * 0.35, -R * 0.12])), (o.neckR ?? 3.6), (o.neckR ?? 3.6) * 0.92);
    for (const s of S) b.cap(m, sk.up([s * 0.9, 24.5 * (sk.S.ref ? sk.S.ref / 25 : 1), 2.6]), V.add(sk.head, sk.hf([s * R * 0.50, -R * 0.42, -R * 0.10])), 0.7, 0.9, { k: 1.2 });
  }
  b.paint(m, sk.head, sk.ax, R, paint(F)); b.head = sk.head;
}
/** Augenform: Oberlid kräftig gewölbt mit Scheitel innen, Unterlid flacher und schmaler */
const archOf = u => Math.max(1 - Math.abs(u + 0.08) ** 2.5 / 1.18, 0), sagOf = u => Math.max(1 - Math.abs(u - 0.06) ** 2.6, 0);

/** Malerei auf dem Gesicht: legt durchscheinende Schichten übereinander, liefert [r, g, b, Deckkraft]. */
function paint(F) {
  const [i0, i1, i2] = F.iris.map(hex), ink = hex(F.ink), white = hex(F.white), brow = hex(F.brow), lip = hex(F.lip), lipL = hex(F.lipL), dim = hex(F.shadow), blush = hex(F.blush ?? F.warm), stub = F.stubble && hex(F.stubble), halo = F.halo && hex(F.halo);
  const S = 0.014, edge = (d, soft = S) => clamp(0.5 - d / (soft * 2)), line = V.mix(dim, ink, 0.45);   // edge: weiche Kante, 1 innen, 0 außen
  let C = [0, 0, 0], A = 0; const lay = (c, a) => { a = clamp(a); if (a < 0.004) return; const n = a + A * (1 - a), k = A * (1 - a); C = [(c[0] * a + C[0] * k) / n, (c[1] * a + C[1] * k) / n, (c[2] * a + C[2] * k) / n]; A = n; };
  /** Weicher Fleck: 1 in der Mitte, 0 am Rand */
  const blob = (x, y, cx, cy, rx, ry) => { const q = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2; return q < 1 ? (1 - q) ** 1.5 : 0; };
  /** Strich von a nach c, zu den Enden hin dünner */
  const dash = (x, y, a, c, r) => { const dx = c[0] - a[0], dy = c[1] - a[1], t = clamp(((x - a[0]) * dx + (y - a[1]) * dy) / (dx * dx + dy * dy)); return edge(Math.hypot(x - a[0] - dx * t, y - a[1] - dy * t) - r * (0.35 + 0.65 * Math.sin(Math.PI * clamp(t * 0.9 + 0.05))), 0.008); };
  const my = F.my, tipY = -0.315 - 0.05 * (F.noseL - 1);
  return (x, y, z) => {
    if (z < 0.05 || Math.abs(x) > 1.1 || Math.abs(y) > 1.3) return null;
    A = 0; const s = x < 0 ? -1 : 1, X = x * s, dx = X - F.ex, u = dx / F.ew, yy = y - F.ey - F.tilt * dx;
    if (F.marks) { const c = F.marks(x, y, z); if (c) return c; }
    // Hauch von Rouge, Schatten der hohlen Wange, kleiner Schattenkeil unter der Nase, Glanzpunkt auf der Spitze
    lay(blush, (F.blush ? 0.34 : 0.13) * blob(X, y, F.ex + 0.06, F.ey - F.eh - 0.12, 0.20, 0.09)); if (F.gaunt) lay(dim, 0.30 * F.gaunt * blob(X, y, 0.50, -0.38, 0.20, 0.16));
    lay(dim, 0.62 * edge(Math.max(Math.abs(x - 0.012) - (y - tipY + 0.085) * 0.85, Math.abs(y - tipY + 0.052) - 0.022) - 0.002, 0.012)); lay([1, 0.98, 0.95], 0.55 * edge(Math.hypot(x + 0.012, (y - tipY - 0.026) * 0.8) - 0.013, 0.010));
    lay(line, 0.30 * dash(x, y, [0.050 * F.noseW, 0.02 + F.ey * 0.5], [0.038 * F.noseW, tipY + 0.06], 0.004) * (F.ridge > 0.8 ? 1.4 : 0.6));
    if (F.noseW > 1.05) lay(line, 0.45 * dash(X, y, [0.105 * F.noseW, tipY + 0.012], [0.088 * F.noseW, tipY - 0.040], 0.006));
    if (F.scar) { const [x0, y0, x1, y1, wd] = F.scar; lay([0.62, 0.26, 0.26], 0.85 * dash(x, y, [x0, y0], [x1, y1], wd * 1.1)); lay([1, 0.84, 0.76], 0.8 * dash(x - 0.008, y - 0.006, [x0, y0], [x1, y1], wd * 0.4)); }
    if (Math.abs(u) < 1.75 && Math.abs(yy) < 0.42) {
      const open = F.eye, top = F.eh * (0.06 + 0.94 * open) * archOf(u), bot = -F.eh * 0.74 * (0.35 + 0.65 * open) * sagOf(u);
      if (F.lid && Math.abs(u) < 0.98) { const cr = yy - top - 0.058 * F.lid - 0.014 * u; lay(line, edge(Math.abs(cr) - 0.004, 0.008) * 0.72 * clamp((0.98 - Math.abs(u)) * 5)); }
      if (Math.abs(u) < 1 && open > 0.10 && yy <= top + S && yy >= bot - S) {
        const inn = edge(yy - top, 0.007) * edge(bot - yy, 0.007), rx = Math.min(F.ew * 0.60, F.eh * 0.98), ry = Math.max(F.eh * 0.92, rx * 0.94), px = dx + 0.010, py = yy - F.eh * 0.10, r = Math.hypot(px / rx, py / ry), t = py / ry;
        lay(white, inn); lay([0.52, 0.48, 0.66], inn * 0.62 * edge(top - yy - F.eh * 0.34, 0.014));                       // Schatten des Oberlids als klare Fläche
        if (r < 1.08) {
          let c = V.mix(i1, i2, smooth(clamp(0.30 - t * 0.95))); c = V.mix(c, V.mul(i0, 0.62), smooth((t - 0.02) / 0.30) * 0.88);      // oben dunkel, unten hell
          c = V.mix(c, V.mix(i2, [1, 1, 1], 0.35), 0.80 * edge(Math.hypot(px / rx, (py / ry + 0.40) * 1.35) - 0.46, 0.10) * (t < 0 ? 1 : 0));   // heller Bogen am unteren Rand
          lay(c, inn * edge(r - 1, 0.045)); lay(V.mul(i0, 0.40), inn * edge(Math.abs(r - 0.95) - 0.055, 0.04)); lay(V.mix(ink, i0, 0.25), inn * edge(Math.hypot(px / rx, (py / ry) * 0.86) - 0.40, 0.05));
          if (halo) lay(halo, inn * 0.85 * edge(Math.abs(r - 0.66) - 0.030, 0.04)); }   // feiner Lichtring in der Iris
        const gx = (x - s * F.ex + rx * 0.36) / rx, gy = (py - ry * 0.40) / ry; lay([1, 1, 1], inn * edge(Math.hypot(gx, gy * 0.88) - 0.29, 0.05)); lay([1, 1, 1], inn * 0.92 * edge(Math.hypot(gx - 0.74, gy + 0.86) - 0.14, 0.05));
      }
      // Lidstrich: kräftig, innen spitz, außen in einen klaren Schwung gezogen
      const far = F.lash < 0.35 ? 1.14 : 1.50;   // ohne Wimpern endet der Strich am Augenwinkel
      if (u > -1.10 && u < far) {
        const thick = (0.012 + 0.034 * smooth((u + 1.05) / 1.5)) * (0.45 + 0.55 * F.lash), wing = u > 0.66 ? (u - 0.66) ** 1.3 * 0.17 * F.lash : 0, d = yy - top - wing;
        lay(ink, Math.min(edge(-d - thick * 0.30, 0.007), edge(d - thick * (u > 0.92 ? clamp((far - u) / (far - 0.92)) : 1), 0.007)) * clamp((u + 1.10) * 7));
        if (F.lash > 0.8) for (const [k, L, bend] of [[0.60, 0.050, 0.75], [0.92, 0.062, 1.2]]) { const h = yy - F.eh * (0.06 + 0.94 * open) * archOf(k) - thick * 0.7, q = h / (L * F.lash); if (q > -0.2 && q < 1) lay(ink, edge(Math.abs(dx - k * F.ew - h * bend) - 0.013 * (1 - Math.max(q, 0)), 0.007)); }
      }
      if (u > -0.35 && u < 1.02) { const db = yy - bot; lay(line, edge(Math.abs(db + 0.004) - 0.0055, 0.008) * smooth((u + 0.35) / 0.8) * clamp((1.02 - u) * 8)); }
      if (F.bags) lay(line, 0.55 * F.bags * edge(Math.abs(yy - bot + 0.050 + 0.02 * u * u) - 0.003, 0.009) * clamp((0.7 - Math.abs(u)) * 4));
    }
    // Brauen: ein klarer Strich, innen am breitesten, außen spitz
    { const bu = (X - 0.12) / (0.44 * F.browL); if (bu > -0.06 && bu < 1.05) {
      const mid = F.ey + F.eh + 0.150 + F.browY - F.browT * (0.40 - bu) * 0.62 + 0.050 * Math.sin(clamp(bu) * Math.PI), wd = F.browW * 0.86 * (bu < 0.10 ? 0.60 + bu * 4 : 1 - 0.90 * Math.max(bu - 0.16, 0) / 0.84); lay(brow, edge(Math.abs(y - mid) - wd, 0.009) * clamp((bu + 0.06) * 14)); } }
    // Mund: feine Linie mit betonten Winkeln, bei vollen Lippen ein Hauch Farbe
    const mx = x / F.mw, amx = Math.abs(mx), curve = F.smile * 0.055 * mx * mx + F.smirk * 0.050 * Math.max(mx, 0) ** 1.6, tint = clamp((F.full - 0.55) * 1.5) * 0.62;
    if (F.mouth > 0.08) {
      const M = F.mouth, c = (y - my + 0.070 * M) / (0.04 + 0.110 * M), wide = F.mw * (0.62 + 0.26 * M) * (1 - 0.22 * clamp(-c)), q = (x / wide) ** 2 + (c > 0 ? c ** 4 : c * c);   // oben gerade, unten rund
      if (q < 1.6) { lay(line, edge(q - 1.14, 0.08)); lay([0.42, 0.10, 0.14], edge(q - 0.92, 0.06)); if (c > 0.42 && M > 0.35) lay([1, 0.98, 0.98], edge(q - 0.84, 0.05)); if (c < -0.20) lay([0.88, 0.42, 0.44], edge((x / (wide * 0.7)) ** 2 + ((c + 0.75) / 0.52) ** 2 - 1, 0.10) * edge(q - 0.88, 0.05)); }
    } else if (amx < 1.2) {
      const c = y - my - curve + 0.010;
      if (tint) { lay(lip, tint * edge(c - 0.030 * clamp(1 - mx * mx) * (1 - 0.3 * Math.exp(-((mx * 6) ** 2))), 0.008) * edge(-c, 0.008)); lay(lipL, tint * edge(-c - 0.044 * clamp(1 - mx * mx * 1.2), 0.010) * edge(c, 0.008)); lay([1, 0.94, 0.92], tint * 0.8 * edge(Math.hypot((x + 0.012) / 0.030, (c + 0.024) / 0.007) - 1, 0.3)); }
      lay(line, edge(Math.abs(c) - 0.0062 * (0.75 + 0.55 * amx), 0.007) * clamp((1.04 - amx) * 12)); lay(line, 0.55 * dash(x, y, [-F.mw * 0.26, my - 0.072 - 0.014 * F.full], [F.mw * 0.26, my - 0.072 - 0.014 * F.full], 0.005));
    }
    // Alter: wenige klare Falten
    if (F.age) {
      lay(line, 0.62 * F.age ** 1.5 * dash(X, y, [0.125 * F.noseW, tipY - 0.01], [0.235, my + 0.06], 0.007)); if (F.age > 0.5) for (const k of [-1, 1]) lay(line, 0.55 * F.age * dash(X, y, [F.ex + F.ew * 1.16, F.ey + k * 0.028], [F.ex + F.ew * 1.16 + 0.085, F.ey + k * 0.062], 0.005));
      for (const [fy, fw] of [[0.44, 0.24], [0.53, 0.17]]) lay(line, 0.48 * F.age ** 1.7 * dash(x, y - 0.012 * Math.sin(x * 12), [-fw, fy], [fw, fy], 0.005));
    }
    if (stub) lay(stub, 0.30 * clamp((-y - 0.44) * 6)); if (F.freckles) for (const [fx, fy] of [[0.17, -0.27], [0.25, -0.31], [0.33, -0.28], [0.22, -0.235], [0.40, -0.325], [0.30, -0.355], [0.06, -0.24]]) lay([0.62, 0.34, 0.24], 0.60 * edge(Math.hypot(X - fx, y - fy) - 0.010, 0.008));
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
