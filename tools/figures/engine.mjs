// Figurenbäcker, Kern: Körper aus weich verschmolzenen Grundformen (Distanz-
// feldern) werden Bildpunkt für Bildpunkt abgetastet und mit wenigen Farbstufen
// je Material eingefärbt. Maße in Bildpunkten: Füße auf y = 0, Blick nach +z,
// die rechte Hand der Figur liegt bei -x.
import zlib from 'node:zlib';
import fs from 'node:fs';

export const V = {
  add: (a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]],
  sub: (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]],
  mul: (a, s) => [a[0] * s, a[1] * s, a[2] * s],
  dot: (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2],
  cross: (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]],
  len: a => Math.sqrt(a[0] * a[0] + a[1] * a[1] + a[2] * a[2]),
  norm: a => { const l = Math.sqrt(a[0] * a[0] + a[1] * a[1] + a[2] * a[2]) || 1; return [a[0] / l, a[1] / l, a[2] / l]; },
  mix: (a, b, t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t],
};
export const rotX = a => { const c = Math.cos(a), s = Math.sin(a); return p => [p[0], p[1] * c - p[2] * s, p[1] * s + p[2] * c]; };
export const rotY = a => { const c = Math.cos(a), s = Math.sin(a); return p => [p[0] * c + p[2] * s, p[1], -p[0] * s + p[2] * c]; };
export const rotZ = a => { const c = Math.cos(a), s = Math.sin(a); return p => [p[0] * c - p[1] * s, p[0] * s + p[1] * c, p[2]]; };
export const clamp = (x, a = 0, b = 1) => x < a ? a : x > b ? b : x;
export const lerp = (a, b, t) => a + (b - a) * t;
export const smooth = t => { t = clamp(t); return t * t * (3 - 2 * t); };
const hex = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16) / 255);

/** Farbreihe von dunkel nach hell; o: glow (leuchtet), metal, bump/freq (Rauheit), rim (Randlichtstärke),
 *  hair (Glanzband), gloss (klares Glanzband im Haar), skin (Haut in zwei klaren Flächen), edge (abgewetzte helle Kanten, dunkle Kehlen) */
export const mat = (ramp, o = {}) => ({ ramp: ramp.split(' ').map(hex).map(c => o.glow ? c : tone(c)), ...o });
/** Gedeckte Farben: weniger Sättigung, tiefere Schatten (Leuchtendes bleibt unberührt) */
function tone(c) {
  const g = c[0] * 0.30 + c[1] * 0.59 + c[2] * 0.11; return c.map(v => { const q = g + (v - g) * 0.80; return clamp(Math.pow(q, 1.12) * 0.985); });
}

/** Ebenen der konvexen Hülle um einige Punkte: [nx, ny, nz, Abstand vom Mittelpunkt, ...] */
function planes(pts, c) {
  const out = [], n = pts.length, P = pts.map(p => V.sub(p, c));
  for (let i = 0; i < n; i++) for (let j = i + 1; j < n; j++) for (let k = j + 1; k < n; k++) {
    let m = V.cross(V.sub(P[j], P[i]), V.sub(P[k], P[i])); if (V.len(m) < 1e-6) continue; m = V.norm(m); let d = V.dot(m, P[i]); if (d < 0) { m = V.mul(m, -1); d = -d; }
    if (P.some(q => V.dot(m, q) > d + 1e-4)) continue;
    let twin = false; for (let q = 0; q < out.length; q += 4) if (Math.abs(out[q] - m[0]) + Math.abs(out[q + 1] - m[1]) + Math.abs(out[q + 2] - m[2]) < 1e-3) { twin = true; break; }
    if (!twin) out.push(m[0], m[1], m[2], d);
  }
  return out;
}

/** Sammler für Grundformen. Formen derselben Gruppe verschmelzen weich (k). */
export class Body {
  constructor() { this.prims = []; this.group = 0; this.lights = []; this.marks = {}; this.paints = []; }
  g() { this.group++; return this; }
  _p(o, opt) { this.prims.push({ group: this.group, k: 0, ...o, ...opt, ...(o.soft === undefined ? null : { soft: o.soft }) }); return this; }
  /** Kapsel von a nach b, Radien ra -> rb */
  cap(m, a, b, ra, rb = ra, opt = {}) { return this._p({ t: 'c', m, a, b, ra, rb, c: V.mix(a, b, 0.5), R: V.len(V.sub(b, a)) / 2 + Math.max(ra, rb) }, opt); }
  ball(m, c, r, opt = {}) { return this.cap(m, c, c, r, r, opt); }
  /** Ellipsoid; ax = drei Achsen (Vorgabe: Weltachsen); comb: Punkt, auf den gekämmtes Haar zuläuft */
  ell(m, c, r, opt = {}) { return this._p({ t: 'e', m, a: c, c, r, ax: opt.ax, R: Math.max(...r) }, opt); }
  /** Quader mit gerundeten Kanten */
  box(m, c, h, opt = {}) { return this._p({ t: 'b', m, a: c, c, h, rd: opt.rd ?? 1, ax: opt.ax, R: V.len(h) + 1 }, opt); }
  /** Kantige Säule von a nach b mit n Seiten, läuft von ra nach rb zu. up: Richtung einer Kante,
   *  flat: Dicke quer dazu (0.3 = Brett), soft: 0 scharfkantig bis 1 rund */
  prism(m, a, b, ra, rb = ra, opt = {}) {
    const d = V.norm(V.sub(b, a)); let u = V.sub(opt.up ?? [0, 0, 1], V.mul(d, V.dot(opt.up ?? [0, 0, 1], d))); if (V.len(u) < 0.05) { u = V.sub([1, 0, 0], V.mul(d, d[0])); } u = V.norm(u);
    const len = V.len(V.sub(b, a)), n = opt.n ?? 6, far = 1 / Math.cos(Math.PI / n);
    return this._p({ t: 'p', m, a, b, d, s: u, u: V.cross(d, u), ra, rb, n, flat: opt.flat ?? 1, soft: opt.soft ?? 0.5, len, c: V.mix(a, b, 0.5), R: Math.hypot(len / 2, Math.max(ra, rb) * far * Math.max(opt.flat ?? 1, 1)) }, opt);
  }
  /** Platte, Keil, Splitter: die konvexe Hülle um einige Eckpunkte. soft rundet die Kanten
   *  ab, begrenzt durch die Dicke der Platte (0 = messerscharf) */
  hull(m, pts, opt = {}) {
    const c = V.mul(pts.reduce((s, q) => V.add(s, q), [0, 0, 0]), 1 / pts.length), pl = planes(pts, c); if (!pl.length) return this; let thin = 1e9; for (let i = 3; i < pl.length; i += 4) thin = Math.min(thin, pl[i]);
    return this._p({ t: 'h', m, a: c, c, pl, soft: Math.min(opt.soft ?? 6, thin * 1.5), swell: Math.min((opt.soft ?? 6) * 0.30, thin * 0.55), R: Math.max(...pts.map(q => V.len(V.sub(q, c)))) }, opt);
  }
  /** Rock/Hut/Mantel: Kegelstumpf a -> b mit Falten (n, amp), nach b hin tiefer. crisp: gelegte
   *  Falten mit scharfer Kante, zählen ab der Achse x; amp0: Tiefe der Falten schon am Anfang (0..1) */
  cone(m, a, b, ra, rb, opt = {}) {
    if (opt.crisp) { const d = V.norm(V.sub(b, a)), q = opt.x ?? [1, 0, 0], s = V.norm(V.sub(q, V.mul(d, V.dot(q, d)))); opt = { ...opt, d, s, u: V.cross(d, s) }; }
    const n = opt.n ?? 0; return this._p({ t: 'l', m, a, b, ra, rb, n, amp: opt.amp ?? 0, ph: opt.ph ?? 0, pow: opt.pow ?? 1, c: V.mix(a, b, 0.5), R: Math.hypot(V.len(V.sub(b, a)) / 2, Math.max(ra, rb) * (1 + (opt.amp ?? 0))) }, opt);
  }
  /** Reif: Mitte, Achse, großer/kleiner Radius */
  ring(m, c, axis, R0, r0, opt = {}) { return this._p({ t: 't', m, a: c, c, ax1: V.norm(axis), R0, r0, R: R0 + r0 }, opt); }
  /** Klinge: a -> b, Breite w in Richtung side, Dicke th, läuft spitz zu */
  blade(m, a, b, side, w, th, opt = {}) {
    const d = V.norm(V.sub(b, a)); const s = V.norm(V.sub(side, V.mul(d, V.dot(side, d))));
    return this._p({ t: 'k', m, a, b, d, s, u: V.cross(d, s), w, th, tip: opt.tip ?? 3, len: V.len(V.sub(b, a)), c: V.mix(a, b, 0.5), R: V.len(V.sub(b, a)) / 2 + w }, opt);
  }
  /** Strähne, Feder, Mantelbahn: Bogen von a über den Zugpunkt e nach b, läuft spitz zu.
   *  r größte Dicke, full = Stelle der größten Dicke, end = Dicke an der Spitze */
  curl(m, a, e, b, r, opt = {}) {
    const bow = V.len(V.sub(V.add(a, b), V.mul(e, 2))); if (bow < 0.2) e = V.add(e, [0.15, 0.1, 0.12]);
    const c = V.mix(V.mix(a, b, 0.5), e, 0.34), R = Math.max(V.len(V.sub(a, c)), V.len(V.sub(b, c)), V.len(V.sub(V.mix(V.mix(a, e, 0.5), V.mix(e, b, 0.5), 0.5), c))) + r;
    return this._p({ t: 'z', m, a, e, b, ra: r, full: opt.full ?? 0.25, root: opt.root ?? 0.72, end: opt.end ?? 0, c, R }, opt);
  }
  /** Stoffbahn: Bogen von a über den Zugpunkt e nach b, ohne Naht. s Richtung der Breite, ra/rb halbe
   *  Breite oben/unten; opt: th Dicke, w Höhe und n Zahl der gelegten Falten, tip Anteil, der spitz zuläuft */
  cloth(m, a, e, b, s, ra, rb, opt = {}) { return this._arc('s', m, a, e, b, s, ra, rb, { th: 0.5, w: 0.8, n: 1, tip: 0, ...opt }); }
  /** Weiter Schlauch (Hosenbein, Ärmel, Rock) um einen Bogen, mit n gelegten Falten der Tiefe amp;
   *  amp0: Tiefe am Anfang (0..1), ph verschiebt die Falten */
  hose(m, a, e, b, s, ra, rb, opt = {}) { return this._arc('o', m, a, e, b, s, ra, rb, { n: 8, amp: 0.08, amp0: 0.4, ph: 0.1, ...opt }); }
  _arc(t, m, a, e, b, s, ra, rb, opt) {
    if (V.len(V.sub(V.add(a, b), V.mul(e, 2))) < 0.3) e = V.add(e, [0.17, 0.12, 0.14]);
    const d = V.norm(V.sub(b, a)); s = V.sub(s, V.mul(d, V.dot(s, d))); s = V.len(s) < 0.05 ? V.norm(V.cross(d, [0.3, 1, 0.2])) : V.norm(s);
    const mid = V.mix(V.mix(a, e, 0.5), V.mix(e, b, 0.5), 0.5), c = V.mix(V.mix(a, b, 0.5), mid, 0.5), r = Math.max(ra, rb) * (1 + (opt.amp ?? 0)) + (opt.w ?? 0) + (opt.th ?? 0);
    return this._p({ t, m, a, e, b, d, s, u: V.cross(d, s), ra, rb, c, R: Math.max(...[a, b, mid, V.mix(a, e, 0.5), V.mix(e, b, 0.5)].map(q => V.len(V.sub(q, c)))) + r }, opt);
  }
  /** Weich verbundene Kette (Haare, Tentakel, Stoffbahn) */
  chain(m, pts, r0, r1, opt = {}) {
    for (let i = 0; i < pts.length - 1; i++) {
      const f = i / (pts.length - 1), g = (i + 1) / (pts.length - 1);
      this.cap(m, pts[i], pts[i + 1], lerp(r0, r1, f), lerp(r0, r1, g), { k: 1.5, ...opt, f0: f, f1: g });
    }
    return this;
  }
  light(p, color, reach, power = 1) { this.lights.push({ p, c: hex(color), reach, power }); return this; }
  mark(name, p) { this.marks[name] = p; return this; }
  /** Merkt den Stand, damit resize alles danach Gezeichnete als Gruppe verkleinern kann */
  begin() { return [this.prims.length, this.paints.length]; }
  resize([i, j], o, k) {
    const at = p => V.add(o, V.mul(V.sub(p, o), k));
    for (const q of this.prims.slice(i)) { const same = q.c === q.a; q.a = at(q.a); if (q.b) q.b = at(q.b); if (q.e) q.e = at(q.e); if (q.comb) q.comb = at(q.comb); q.c = same ? q.a : at(q.c); for (const f of ['ra', 'rb', 'R', 'R0', 'r0', 'w', 'th', 'len', 'rd', 'curve', 'k']) if (q[f]) q[f] *= k; if (q.r) q.r = q.r.map(v => v * k); if (q.h) q.h = q.h.map(v => v * k); if (q.pl) { q.pl = q.pl.map((v, i) => i % 4 === 3 ? v * k : v); q.soft *= k; q.swell *= k; } }
    for (const q of this.paints.slice(j)) { q.c = at(q.c); q.R *= k; } if (this.head) this.head = at(this.head); return this;
  }
  /** Bemalung: fn(x, y, z) in Kopfmaßen (1 = Radius R) liefert '#rrggbb' oder null; gilt nur auf Material m */
  paint(m, c, ax, R, fn) { this.paints.push({ m, c, ax, R, fn }); return this; }
}

// Rechenkern. Jede Form wird vor dem Zeichnen in eine flache Shape mit immer gleichen
// Zahlenfeldern übersetzt: der innere Schleifenkörper läuft viele Millionen Mal, und
// gleich gebaute Objekte ohne verschachtelte Felder sind dort um ein Vielfaches schneller.
const KIND = { c: 0, e: 1, b: 2, l: 3, t: 4, k: 5, z: 6, p: 7, h: 8, s: 9, o: 10 }, NONE = new Float64Array(0);
class Shape {
  constructor(q) {
    this.kind = KIND[q.t]; this.group = q.group; this.k = q.k || 0; this.neg = q.neg ? 1 : 0; this.solid = q.paint ? 1 : 0; this.q = q; this.pl = q.pl ? Float64Array.from(q.pl) : NONE; this.m = q.m; this.hair = q.m.hair ? 1 : 0;
    this.bump = q.m.bump || 0; this.freq = q.m.freq ?? 0.6; this.reach = q.R + this.k + 0.6 + this.bump; this.R = q.R; this.far = q.R + this.k + this.bump;
    [this.cx, this.cy, this.cz] = q.c; [this.ax, this.ay, this.az] = q.a;
    // u, v, w: Achsen; b*: Verbindung a -> b bzw. Bogenvorschub; r*: Radien oder halbe Kanten
    let u = [0, 0, 0], v = u, w = u, b = u, r = u; this.l = 0; this.e0 = this.e1 = this.e2 = this.e3 = this.e4 = 0;
    switch (q.t) {
      case 'c': b = V.sub(q.b, q.a); this.l = V.dot(b, b); this.e0 = q.ra; this.e1 = q.rb - q.ra; break;
      case 'e': [u, v, w] = q.ax; r = q.r; this.e0 = Math.min(...r); break;
      case 'b': [u, v, w] = q.ax; r = [q.h[0] - q.rd, q.h[1] - q.rd, q.h[2] - q.rd]; this.e0 = q.rd; this.e1 = q.h[1]; break;
      case 'l': b = V.sub(q.b, q.a); this.l = V.len(b); b = V.mul(b, 1 / this.l); this.e0 = q.ra; this.e1 = q.rb - q.ra; this.e2 = q.pow; this.e3 = q.n ? q.amp : 0; this.e4 = q.n; r = [q.ph, q.crisp ? 1 : 0, q.amp0 ?? 0]; if (q.crisp) { v = q.s; w = q.u; } break;
      case 't': u = q.ax1; this.e0 = q.R0; this.e1 = q.r0; break;
      case 'k': u = q.d; v = q.s; w = q.u; this.l = q.len; this.e0 = q.w; this.e1 = q.th; this.e2 = q.tip; this.e3 = q.curve || 0; break;
      case 'p': u = q.d; v = q.s; w = q.u; this.l = q.len; this.e0 = q.ra; this.e1 = q.rb - q.ra; this.e2 = 2 * Math.PI / q.n; this.e3 = q.flat; this.e4 = 1 / Math.sqrt(1 + ((q.rb - q.ra) / (q.len || 1)) ** 2); r = [q.soft, 0, 0]; break;
      case 'h': this.e0 = q.soft; this.e1 = q.swell; this.e2 = 1 / (q.R * q.R); break;
      case 'z': { u = V.sub(q.e, q.a); b = V.sub(V.sub(q.b, q.a), V.mul(u, 2)); this.l = 1 / V.dot(b, b); this.e0 = q.ra; this.e1 = q.full; this.e2 = q.root; this.e3 = q.end; r = [this.l * V.dot(u, b), 2 * V.dot(u, u), 0]; break; }
      case 's': case 'o': { u = V.sub(q.e, q.a); b = V.sub(V.sub(q.b, q.a), V.mul(u, 2)); v = q.s; this.l = 1 / V.dot(b, b); this.e0 = q.ra; this.e1 = q.rb - q.ra; this.e4 = q.n; const cut = q.t === 's'; this.e2 = cut ? q.th : q.amp; this.e3 = cut ? q.w : q.amp0; r = [this.l * V.dot(u, b), 2 * V.dot(u, u), cut ? q.tip : q.ph]; break; }
    }
    // Bögen: Sehne a -> b und wie weit die Form höchstens davon absteht, um Fernes billig auszuschließen
    this.gx = this.gy = this.gz = this.gl = this.pad = 0;
    if (q.e) { const g = V.sub(q.b, q.a); [this.gx, this.gy, this.gz] = g; this.gl = 1 / (V.dot(g, g) || 1); this.pad = V.len(V.sub(q.e, V.mix(q.a, q.b, 0.5))) * 0.5 + Math.max(q.ra, q.rb ?? 0) * (1 + (q.amp ?? 0)) + (q.w ?? 0) + (q.th ?? 0) + this.bump; }
    [this.ux, this.uy, this.uz] = u; [this.vx, this.vy, this.vz] = v; [this.wx, this.wy, this.wz] = w; [this.bx, this.by, this.bz] = b; [this.rx, this.ry, this.rz] = r;
  }
}
const FACE_SUN = V.norm([-0.52, 0.40, 0.76]);   // Gesichter bekommen mehr Licht von vorn
let CUT = 1e9;  // ab hier zählt ein Abstand nicht mehr: Platten brechen dann ab
let LT = 0;   // Lage entlang der zuletzt berechneten Form (0 = Anfang, 1 = Ende)
function dist(q, px, py, pz) {
  const x = px - q.ax, y = py - q.ay, z = pz - q.az;
  let d = 0;
  if (q.gl > 0 && CUT < 1e8) {
    let k = (x * q.gx + y * q.gy + z * q.gz) * q.gl; k = k < 0 ? 0 : k > 1 ? 1 : k; const ex = x - q.gx * k, ey = y - q.gy * k, ez = z - q.gz * k;
    d = (Math.sqrt(ex * ex + ey * ey + ez * ez) - q.pad) * 0.6; if (d > CUT) return d;
  }
  switch (q.kind) {
    case 0: {
      let t = q.l > 1e-9 ? (x * q.bx + y * q.by + z * q.bz) / q.l : 0;
      t = t < 0 ? 0 : t > 1 ? 1 : t; LT = t;
      const ex = x - q.bx * t, ey = y - q.by * t, ez = z - q.bz * t;
      d = Math.sqrt(ex * ex + ey * ey + ez * ez) - (q.e0 + q.e1 * t);
      break;
    }
    case 1: {
      const a = (x * q.ux + y * q.uy + z * q.uz) / q.rx, b = (x * q.vx + y * q.vy + z * q.vz) / q.ry, c = (x * q.wx + y * q.wy + z * q.wz) / q.rz;
      const k0 = Math.sqrt(a * a + b * b + c * c), aa = a / q.rx, bb = b / q.ry, cc = c / q.rz, k1 = Math.sqrt(aa * aa + bb * bb + cc * cc);
      d = k1 < 1e-6 ? -q.e0 : k0 * (k0 - 1) / k1; LT = 0.5 - b * 0.5;
      break;
    }
    case 2: {
      const v = x * q.vx + y * q.vy + z * q.vz, a = Math.abs(x * q.ux + y * q.uy + z * q.uz) - q.rx, b = Math.abs(v) - q.ry, c = Math.abs(x * q.wx + y * q.wy + z * q.wz) - q.rz;
      const m = a > b ? (a > c ? a : c) : (b > c ? b : c), A = a > 0 ? a : 0, B = b > 0 ? b : 0, C = c > 0 ? c : 0;
      d = Math.sqrt(A * A + B * B + C * C) + (m < 0 ? m : 0) - q.e0; LT = 0.5 - v / q.e1 * 0.5;
      break;
    }
    case 3: {
      const s = x * q.bx + y * q.by + z * q.bz; let t = s / q.l; t = t < 0 ? 0 : t > 1 ? 1 : t; LT = t;
      const ex = x - q.bx * s, ey = y - q.by * s, ez = z - q.bz * s;
      let r = q.e0 + q.e1 * (q.e2 === 1 ? t : Math.pow(t, q.e2));
      if (q.ry) {   // gelegte Falte: steigt flach an und bricht steil ab
        r *= 1 + q.e3 * (q.rz + (1 - q.rz) * t) * pleat(Math.atan2(ex * q.vx + ey * q.vy + ez * q.vz, ex * q.wx + ey * q.wy + ez * q.wz) * q.e4 / 6.2831853 + q.rx);
      } else if (q.e3) r *= 1 + q.e3 * t * Math.sin(Math.atan2(ex, ez) * q.e4 + q.rx);
      const a = (Math.sqrt(ex * ex + ey * ey + ez * ez) - r) * (q.ry ? 0.62 : 0.8), b = Math.abs(s - q.l / 2) - q.l / 2, A = a > 0 ? a : 0, B = b > 0 ? b : 0, m = a > b ? a : b;
      d = (m < 0 ? m : 0) + Math.sqrt(A * A + B * B);
      break;
    }
    case 4: {
      const s = x * q.ux + y * q.uy + z * q.uz, rr = x * x + y * y + z * z - s * s, r = Math.sqrt(rr > 0 ? rr : 0) - q.e0;
      d = Math.sqrt(r * r + s * s) - q.e1; LT = 0;
      break;
    }
    case 5: {
      const s = x * q.ux + y * q.uy + z * q.uz; let t = s / q.l; t = t < 0 ? 0 : t > 1 ? 1 : t; LT = t;
      const w0 = q.e0 * (1 - Math.pow(t, q.e2)), w = w0 > 0.8 ? w0 : 0.8;
      const a = Math.abs(x * q.vx + y * q.vy + z * q.vz - q.e3 * t * t), b = Math.abs(x * q.wx + y * q.wy + z * q.wz), f = a / w * q.e1 + b - q.e1, g = Math.abs(s - q.l / 2) - q.l / 2;
      d = f > g ? f : g;
      if (d > 0) { d *= 0.55; if (a - w > d) d = a - w; }
      break;
    }
    case 6: {   // quadratischer Bogen
      const t = near(q, x, y, z), sq = SQ;
      LT = t; const f = t < q.e1 ? q.e2 + (1 - q.e2) * t / q.e1 : 1 - (1 - q.e3) * Math.pow((t - q.e1) / (1 - q.e1), 1.7);
      d = (Math.sqrt(sq) - q.e0 * f - 0.05) * 0.94;
      break;
    }
    case 9: case 10: {   // Stoff um einen Bogen: X quer, Z zur Oberseite, Y über die Enden hinaus
      const t = near(q, x, y, z); LT = t; let tx = q.ux + q.bx * t, ty = q.uy + q.by * t, tz = q.uz + q.bz * t; const tl = 1 / (Math.sqrt(tx * tx + ty * ty + tz * tz) || 1); tx *= tl; ty *= tl; tz *= tl;
      const ox = x - (2 * q.ux + q.bx * t) * t, oy = y - (2 * q.uy + q.by * t) * t, oz = z - (2 * q.uz + q.bz * t) * t;
      const X = ox * q.vx + oy * q.vy + oz * q.vz, Z = ox * (ty * q.vz - tz * q.vy) + oy * (tz * q.vx - tx * q.vz) + oz * (tx * q.vy - ty * q.vx), Y = Math.abs(ox * tx + oy * ty + oz * tz); let r = q.e0 + q.e1 * t;
      if (q.kind === 9) {
        const f = t > 1 - q.rz ? Math.max((1 - t) / q.rz, 0.04) : 1, k = X / r, thin = q.hair ? 0.2 + 0.8 * f : 1; r *= f;
        const a = Math.abs(X) - r, c = Math.abs(Z - q.e3 * thin * (0.35 + 0.65 * t) * pleat(k * 0.5 * q.e4 + 0.5 * q.e4)) - q.e2 * thin, m = a > c ? (a > Y ? a : Y) : (c > Y ? c : Y), A = a > 0 ? a : 0, C = c > 0 ? c : 0, B = Y > 0.02 ? Y : 0;
        d = (m < 0 || (A === 0 && C === 0 && B === 0) ? (a > c ? a : c) : Math.sqrt(A * A + B * B + C * C)) * 0.62;
      } else {
        r *= 1 + q.e2 * (q.e3 + (1 - q.e3) * t) * pleat(Math.atan2(X, Z) * q.e4 / 6.2831853 + q.rz);
        const a = Math.sqrt(X * X + Z * Z) - r, A = a > 0 ? a : 0; d = (Y > 0.02 ? Math.sqrt(A * A + Y * Y) : a) * 0.62;
      }
      break;
    }
    case 7: {
      const s = x * q.ux + y * q.uy + z * q.uz; let t = s / q.l; t = t < 0 ? 0 : t > 1 ? 1 : t; LT = t;
      const a = x * q.vx + y * q.vy + z * q.vz, c = (x * q.wx + y * q.wy + z * q.wz) / q.e3, w = Math.round(Math.atan2(c, a) / q.e2) * q.e2;
      const r = q.e0 + q.e1 * t, side = a * Math.cos(w) + c * Math.sin(w), f = (side + (Math.sqrt(a * a + c * c) * 0.96 - side) * q.rx - r) * q.e4 * (q.e3 < 1 ? q.e3 : 1), g = Math.abs(s - q.l / 2) - q.l / 2, A = f > 0 ? f : 0, B = g > 0 ? g : 0, m = f > g ? f : g;
      d = (m < 0 ? m : 0) + Math.sqrt(A * A + B * B);
      break;
    }
    case 8: {
      // Nur die Kante zwischen den beiden vordersten Ebenen wird weich; die Flächen wölben sich leicht
      const P = q.pl; let far = -1e9; d = -1e9; for (let i = 0; i < P.length; i += 4) { const e = P[i] * x + P[i + 1] * y + P[i + 2] * z - P[i + 3]; if (e > d) { far = d; d = e; if (d > CUT + q.e1) break; } else if (e > far) far = e; }
      if (q.e0 > 0) { const h = q.e0 - d + far; if (h > 0) d += h * h / q.e0 * 0.25; d += q.e1 * ((x * x + y * y + z * z) * q.e2 - 0.45); } LT = 0;
      break;
    }
  }
  if (q.bump && d < 6) { const f = q.freq; d += q.bump * Math.sin(px * f + 1.3) * Math.sin(py * f * 1.1 + pz * 0.3) * Math.sin(pz * f + 2.1); }
  return d;
}
/** Nächster Punkt auf dem Bogen a + 2ut + bt² (nach Quilez): liefert t, das Abstandsquadrat steht in SQ */
let SQ = 0;
function near(q, x, y, z) {
  const kx = q.rx, ky = q.l * (q.ry - (x * q.bx + y * q.by + z * q.bz)) / 3, kz = -q.l * (x * q.ux + y * q.uy + z * q.uz);
  const P = ky - kx * kx, Q = kx * (2 * kx * kx - 3 * ky) + kz, H = Q * Q + 4 * P * P * P; let t, sq;
  if (H >= 0) { const h = Math.sqrt(H); t = Math.cbrt((h - Q) / 2) + Math.cbrt((-h - Q) / 2) - kx; t = t < 0 ? 0 : t > 1 ? 1 : t; sq = bow(q, t, x, y, z); }
  else {
    const s = Math.sqrt(-P), c = Q / (P * s * 2), v = Math.acos(c < -1 ? -1 : c > 1 ? 1 : c) / 3, m = Math.cos(v), n = Math.sin(v) * 1.7320508;
    let t1 = (m + m) * s - kx, t2 = (-n - m) * s - kx; t1 = t1 < 0 ? 0 : t1 > 1 ? 1 : t1; t2 = t2 < 0 ? 0 : t2 > 1 ? 1 : t2;
    const d1 = bow(q, t1, x, y, z), d2 = bow(q, t2, x, y, z); if (d1 < d2) { t = t1; sq = d1; } else { t = t2; sq = d2; }
  }
  SQ = sq; return t;
}
/** Höhe einer gelegten Falte an der Stelle f (in Falten gezählt): steigt flach an, bricht steil ab; -1..1 */
const pleat = f => { const u = f - Math.floor(f); return u < 0.80 ? u * 2.5 - 1 : 9 - u * 10; };
function bow(q, t, x, y, z) { const ex = (2 * q.ux + q.bx * t) * t - x, ey = (2 * q.uy + q.by * t) * t - y, ez = (2 * q.uz + q.bz * t) * t - z; return ex * ex + ey * ey + ez * ez; }

let HIT = null, HITLT = 0;   // vorderste Form am zuletzt mit want abgetasteten Punkt
function scene(list, px, py, pz, want) {
  let best = 1e9, bq = null, blt = 0, i = 0; const n = list.length;
  while (i < n) {
    const g = list[i].group; let d = 1e9, gq = null, glt = 0;
    for (; i < n; i++) {
      const q = list[i]; if (q.group !== g) break;
      if (!q.neg) {   // weiter weg als das bisher Nächste: überspringen
        const lim = (d < best ? d : best) + q.far, x = px - q.cx, y = py - q.cy, z = pz - q.cz; if (lim > 0 && x * x + y * y + z * z > lim * lim) continue; CUT = (d < best ? d : best) + q.k;
      } else CUT = 1e9;
      const e = dist(q, px, py, pz);
      if (q.neg) {
        if (q.k > 0) { const s = d + e, h = (q.k - (s < 0 ? -s : s)) / q.k; if (-e > d) d = -e; if (h > 0) d += h * h * q.k * 0.25; }
        else if (-e > d) { d = -e; if (q.solid) { gq = q; glt = LT; } }
        continue;
      }
      if (q.k > 0 && d < 1e8) {
        const s = d - e, h = (q.k - (s < 0 ? -s : s)) / q.k;
        if (e < d) { gq = q; glt = LT; d = e; }
        if (h > 0) d -= h * h * q.k * 0.25;
      } else if (e < d) { d = e; gq = q; glt = LT; }
    }
    if (d < best) { best = d; bq = gq; blt = glt; }
  }
  if (want) { HIT = bq; HITLT = blt; }
  return best;
}

/** Wert einer Tabelle zwischen den Einträgen: Bildnummern dürfen Zwischenbilder (3.5) sein */
export const tab = (list, i) => { const k = Math.min(Math.floor(i), list.length - 1), f = i - k; return f > 0 && k + 1 < list.length ? list[k] * (1 - f) + list[k + 1] * f : list[k]; };
/** Kampfbilder werden größer gezeichnet als Feldbilder: mehr Bildpunkte, gleiche Körper */
export const BATTLE_ZOOM = 1.3;
export function enlarge(cfg) {
  const w = Math.round(cfg.w * BATTLE_ZOOM / 2) * 2, h = Math.round(cfg.h * BATTLE_ZOOM / 2) * 2;
  return { ...cfg, w, h, ox: Math.round(w / 2 + (cfg.ox - cfg.w / 2) * BATTLE_ZOOM), oy: Math.round(h / 2 + (cfg.oy - cfg.h / 2) * BATTLE_ZOOM), zoom: BATTLE_ZOOM };
}
export const big = v => Math.round(v * BATTLE_ZOOM / 2) * 2;
/** Zeichnet einen Körper. cfg: w, h Bildgröße; ox, oy Lage der Füße im Bild;
 *  yaw Drehung (0 = zum Betrachter, 90° = nach rechts), rim Randlichtfarbe */
export function render(body, cfg) {
  // Feinheit: res Bildpunkte je Maßeinheit des Blatts, ss zusätzliche Überabtastung (Porträts)
  const res = cfg.res ?? 1, ss = cfg.ss ?? 1;
  if (ss > 1) return shrink(render(body, { ...cfg, ss: 1, res: res * ss }), ss);
  const w = Math.round(cfg.w * res), h = Math.round(cfg.h * res), ox = cfg.ox * res, oy = cfg.oy * res;
  const Z = (cfg.zoom ?? 1) * res;
  const pitch = cfg.pitch ?? 0.24;
  const cp = Math.cos(pitch), sp = Math.sin(pitch);
  const turn = rotY(cfg.yaw ?? 0);
  const view = p => { const q = turn(p); return [q[0], q[1] * cp - q[2] * sp, q[1] * sp + q[2] * cp]; }; // +z = zum Betrachter
  const dir = v => view(v);
  const anchors = () => { const marks = {}; for (const k in body.marks) { const q = view(body.marks[k]); marks[k] = [Math.round(q[0] * (cfg.zoom ?? 1) + cfg.ox - cfg.w / 2), Math.round(cfg.oy - q[1] * (cfg.zoom ?? 1) - cfg.h / 2)]; } return marks; };
  if (cfg.marksOnly) return { marks: anchors() };
  const prims = body.prims.map(p => {
    const q = { ...p, a: view(p.a), c: view(p.c) };
    if (p.b) q.b = view(p.b);
    if (p.e) q.e = view(p.e); if (p.comb) q.comb = view(p.comb);
    if (p.t === 'e' || p.t === 'b') q.ax = (p.ax ?? [[1, 0, 0], [0, 1, 0], [0, 0, 1]]).map(dir);
    if (p.ax1) q.ax1 = dir(p.ax1);
    if (p.d) { q.d = dir(p.d); q.s = dir(p.s); q.u = dir(p.u); }
    if (p.pl) { q.pl = []; for (let i = 0; i < p.pl.length; i += 4) q.pl.push(...dir([p.pl[i], p.pl[i + 1], p.pl[i + 2]]), p.pl[i + 3]); }
    if (p.t === 'k' && p.curve) q.R = p.R + Math.abs(p.curve);
    return new Shape(q);
  });
  const lights = body.lights.map(l => ({ ...l, p: view(l.p) }));
  const paints = body.paints.map(q => ({ ...q, c: view(q.c), ax: q.ax.map(dir) }));
  const T = 8, tw = Math.ceil(w / T), th = Math.ceil(h / T);
  const tiles = Array.from({ length: tw * th }, () => []);
  for (const q of prims) {
    const m = q.reach * Z, X = q.cx * Z, Y = q.cy * Z;
    const x0 = Math.floor((X + ox - m) / T), x1 = Math.floor((X + ox + m) / T);
    const y0 = Math.floor((oy - Y - m) / T), y1 = Math.floor((oy - Y + m) / T);
    for (let y = Math.max(y0, 0); y <= Math.min(y1, th - 1); y++) for (let x = Math.max(x0, 0); x <= Math.min(x1, tw - 1); x++) tiles[y * tw + x].push(q);
  }
  const zb = new Float32Array(w * h).fill(-1e9), out = new Uint8Array(w * h * 4);
  const mats = new Array(w * h), lts = new Float32Array(w * h), nrm = new Float32Array(w * h * 3), grain = new Float32Array(w * h);
  const p = [0, 0, 0], list = [];
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    const near = tiles[(y >> 3) * tw + (x >> 3)]; if (!near.length) continue;
    // Nur Formen, deren Hüllkugel dieser Sehstrahl trifft; los geht es an der vordersten
    let top = -1e9, bot = 1e9; list.length = 0; p[0] = (x + 0.5 - ox) / Z; p[1] = (oy - y - 0.5) / Z;
    for (const q of near) { const dx = p[0] - q.cx, dy = p[1] - q.cy, s = q.reach * q.reach - dx * dx - dy * dy; if (s <= 0) continue; list.push(q); if (q.neg) continue; const z = Math.sqrt(s); if (q.cz + z > top) top = q.cz + z; if (q.cz - z < bot) bot = q.cz - z; }
    if (top < -1e8) continue; p[2] = top;
    let ok = false;
    for (let s = 0; s < 140 && p[2] > bot; s++) { const d = scene(list, p[0], p[1], p[2], false); if (d < 0.12 / Z) { ok = true; break; } p[2] -= Math.max(d * 0.85, 0.12 / Z); }
    if (!ok) continue;
    const i = y * w + x; scene(list, p[0], p[1], p[2], true);
    zb[i] = p[2]; const q = HIT.q; let m = q.m, lt = HITLT; const along = lt; if (q.f0 !== undefined) lt = lerp(q.f0, q.f1, lt);
    if (q.bands) for (const b of q.bands) if (lt >= b[0] && lt < b[1]) m = b[2];
    mats[i] = m; lts[i] = lt; if (m.hair && Z > 1.4) grain[i] = strands(q, p, along, m.strand ?? 0.16) * clamp((Z - 1.2) / 3, 0, 1);
    const e = 0.35 / Math.sqrt(Z); const px = p[0], py = p[1], pz = p[2];
    // Gefälle aus vier Punkten eines Tetraeders
    const k1 = scene(list, px + e, py - e, pz - e, false), k2 = scene(list, px - e, py - e, pz + e, false), k3 = scene(list, px - e, py + e, pz - e, false), k4 = scene(list, px + e, py + e, pz + e, false);
    let n = V.norm([k1 - k2 - k3 + k4, -k1 - k2 + k3 + k4, -k1 + k2 - k3 + k4]);
    if (m.cloth) n = crease(n, px, py, pz, m.cloth, Z);
    nrm.set(n, i * 3);
  }
  // Schatten und Verdeckung direkt aus dem Tiefenbild
  const L = V.norm(cfg.sun ?? [-0.42, 0.80, 0.50]);
  const rim = hex(cfg.rim ?? '#7fb4ff');
  const shade = new Float32Array(w * h).fill(1), occ = new Float32Array(w * h);
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    const i = y * w + x; if (zb[i] < -1e8 || mats[i].glow) continue; const z = zb[i];
    for (let s = 2; s < 26; s += 2) {
      const X = Math.round(x + L[0] * s * Z), Y = Math.round(y - L[1] * s * Z); if (X < 0 || Y < 0 || X >= w || Y >= h) break;
      const dz = zb[Y * w + X] - (z + L[2] * s); if (dz > 1.2 && dz < 22) { shade[i] = 0.45; break; }
    }
    let ao = 0;
    for (const [dx, dy] of [[3, 0], [-3, 0], [0, 3], [0, -3], [5, 5], [-5, 5], [5, -5], [-5, -5]]) {
      const X = Math.round(x + dx * Z), Y = Math.round(y + dy * Z); if (X < 0 || Y < 0 || X >= w || Y >= h) continue;
      const dz = zb[Y * w + X] - z; if (dz > 0.8 && dz < 30) ao += clamp((dz - 0.8) / 1.6);
    }
    occ[i] = ao;
  }
  calm(shade, zb, w, h, Math.round(Z * 0.7)); calm(occ, zb, w, h, Math.round(Z * 1.2));
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    const i = y * w + x; if (zb[i] < -1e8) continue;
    const m = mats[i], n = [nrm[i * 3], nrm[i * 3 + 1], nrm[i * 3 + 2]], z = zb[i];
    let r, g, b, a = 255;
    if (m.glow) {
      const v = clamp(n[2] * 1.02 - 0.06); const c = m.ramp[Math.min(Math.floor(v * m.ramp.length), m.ramp.length - 1)];
      [r, g, b] = c; a = 230;
    } else {
      const sh = shade[i], ao = occ[i];
      const nl = V.dot(n, L);
      let v = (m.lift ?? 0) + 0.16 + 0.70 * Math.max(nl, 0) * (m.lift ? 0.55 + sh * 0.45 : sh) + 0.14 * (n[1] * 0.5 + 0.5) - ao * 0.035;
      if (m.metal) { const hl = V.norm([L[0], L[1], L[2] + 1]); v = v * 0.82 + Math.pow(Math.max(V.dot(n, hl), 0), 18) * m.metal * sh; }
      if (m.shade) v += m.shade(lts[i], x / res, y / res);
      if (m.edge) v += m.edge * ridge(nrm, zb, w, h, x, y);
      if (m.hair) { const q = n[1] * 0.80 + n[2] * 0.52 + n[0] * L[0] * 0.25; v += grain[i] + (m.gloss ? m.gloss * (0.4 + 0.6 * sh) * smooth((0.085 - Math.abs(q - 0.86 - grain[i] * 0.35)) / 0.030) : 0.20 * sh * smooth(1 - Math.abs(q - 0.86) / 0.075)); }
      // Schattierung: drei Flächen (Schatten, Halbton, Licht), dazwischen noch etwas Körper
      const N = m.ramp.length;
      if (m.skin) {   // Haut wie im Zeichentrick: zwei klare Flächen, Licht und Schatten, mit schmalem Übergang
        // Am Kopf zählt fast nur die Kugelform: so fällt der Schatten sauber statt um jede Wölbung
        const head = paints.find(q => q.m === m && Math.hypot((x + 0.5 - ox) / Z - q.c[0], (oy - y - 0.5) / Z - q.c[1], z - q.c[2]) < q.R * 1.2), k = head ? V.norm(V.add(V.mul(n, 0.42), V.norm([(x + 0.5 - ox) / Z - head.c[0], (oy - y - 0.5) / Z - head.c[1], z - head.c[2]]))) : n;
        v = 0.27 + 0.56 * clamp((V.dot(k, head ? FACE_SUN : L) + 0.34) / 1.34) * (0.55 + 0.45 * sh) + 0.09 * (k[1] * 0.5 + 0.5) + 0.05 * Math.max(k[2], 0) - ao * 0.012;
        v = lerp(v, lerp(0.49, 0.80, smooth((v - 0.500) / 0.040)), 0.82);
        const f = clamp(v, 0, 0.999) * (N - 1), i0 = Math.floor(f); [r, g, b] = V.mix(m.ramp[i0], m.ramp[i0 + 1], f - i0);
      } else { v = lerp(v, v < 0.30 ? 0.16 : v < 0.52 ? 0.42 : v < 0.84 ? 0.66 : 0.92, m.metal ? 0.20 : m.lift ? 0.18 : 0.36);
        const f = clamp(v * N - 0.5, 0, N - 1.001), i0 = Math.floor(f), t = smooth(clamp((f - i0 - 0.2) / 0.6)); const c0 = m.ramp[i0], c1 = m.ramp[i0 + 1]; r = lerp(c0[0], c1[0], t); g = lerp(c0[1], c1[1], t); b = lerp(c0[2], c1[2], t); }
      // Tiefenkante: hinter einer nahen Kontur einen Ton dunkler
      for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const X = x + dx, Y = y + dy; if (X >= 0 && Y >= 0 && X < w && Y < h) { const dz = zb[Y * w + X] - z; if (dz > (m.line ?? 2.6) && dz < 1e8) { const c = m.ramp[0]; r = c[0] * 0.7; g = c[1] * 0.7; b = c[2] * 0.7; break; } } }
      for (const q of paints) if (q.m === m) {
        const d = [(x + 0.5 - ox) / Z - q.c[0], (oy - y - 0.5) / Z - q.c[1], z - q.c[2]];
        const c = q.fn(V.dot(d, q.ax[0]) / q.R, V.dot(d, q.ax[1]) / q.R, V.dot(d, q.ax[2]) / q.R, v); if (c) { if (typeof c === 'string') [r, g, b] = hex(c); else { const k = c[3] ?? 1; r = lerp(r, c[0], k); g = lerp(g, c[1], k); b = lerp(b, c[2], k); } }
      }
      for (const l of lights) {
        const d = [l.p[0] - (x + 0.5 - ox) / Z, l.p[1] - (oy - y - 0.5) / Z, l.p[2] - z], D = V.len(d); if (D > l.reach) continue;
        const f = (1 - D / l.reach) ** 1.5 * (0.35 + 0.65 * Math.max(V.dot(n, d) / D, 0)) * l.power;
        const s = m.skin ? f * 0.45 : f; if (s > 0) { r += l.c[0] * s * 0.8; g += l.c[1] * s * 0.8; b += l.c[2] * s * 0.8; }
      }
      // Randlicht von hinten oben: nur an der Silhouette
      const fr = Math.pow(1 - Math.max(n[2], 0), 2.2) * clamp(n[1] * 0.6 + n[0] * 0.55 + 0.35) * (m.rim ?? 1);
      { const s = smooth((fr - 0.3) / 0.5) * 0.6; r = lerp(r, rim[0], s); g = lerp(g, rim[1], s); b = lerp(b, rim[2], s); }
    }
    const o = i * 4; out[o] = clamp(r) * 255; out[o + 1] = clamp(g) * 255; out[o + 2] = clamp(b) * 255; out[o + 3] = a;
  }
  // Kontur
  const ink = hex(cfg.ink ?? '#07060f');
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    const i = y * w + x; if (zb[i] > -1e8) continue;
    let near = false, glow = false;
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const X = x + dx, Y = y + dy; if (X < 0 || Y < 0 || X >= w || Y >= h) continue; const j = Y * w + X; if (zb[j] > -1e8) { near = true; if (mats[j].glow) glow = true; } }
    if (near && !glow) { const o = i * 4; out[o] = ink[0] * 255; out[o + 1] = ink[1] * 255; out[o + 2] = ink[2] * 255; out[o + 3] = 255; }
  }
  // Schwungspuren: Klingenlagen von alt nach neu, als leuchtende Sichel gefüllt
  for (const tr of cfg.trails ?? []) {
    const P = tr.pts.map(pair => pair.map(q => { const v = view(q); return [v[0] * Z + ox, oy - v[1] * Z]; })); const ramp = tr.ramp.map(hex), N = P.length - 1;
    const way = [0]; for (let i = 1; i <= N; i++) way.push(way[i - 1] + Math.hypot(P[i][1][0] - P[i - 1][1][0], P[i][1][1] - P[i - 1][1][1])); const G = i => way[i] / (way[N] || 1);   // Alter nach Weg, nicht nach Zeit
    const put = (x, y, s, age) => {
      if (x < 0 || y < 0 || x >= w || y >= h) return; const f = Math.pow(age, tr.fade ?? 1.5) * smooth((s - (tr.inner ?? 0.25)) / 0.45) * (s > 0.985 ? 0.8 : 1); 
      const k = f; if (!(k >= 0.08)) return; const o = (y * w + x) * 4, u = clamp((k - 0.30) / 0.55) * 2, c = V.mix(ramp[Math.min(Math.floor(u), 1)], ramp[Math.min(Math.floor(u), 1) + 1], u - Math.min(Math.floor(u), 1)), A = 0.94 * smooth((k - 0.08) / 0.40); const over = out[o + 3] > 0, m = over ? A * 0.55 : 1;
      for (let i = 0; i < 3; i++) out[o + i] = over ? lerp(out[o + i], c[i] * 255, m) : c[i] * 255; out[o + 3] = over ? 255 : Math.max(out[o + 3], A * 255);
    };
    for (let i = 0; i < N; i++) for (const [A, B, C] of [[[P[i][0], 0, G(i)], [P[i][1], 1, G(i)], [P[i + 1][1], 1, G(i + 1)]], [[P[i][0], 0, G(i)], [P[i + 1][1], 1, G(i + 1)], [P[i + 1][0], 0, G(i + 1)]]]) {
      const [a, b, c] = [A[0], B[0], C[0]], D = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1]); if (Math.abs(D) < 1e-3) continue;
      for (let y = Math.max(Math.floor(Math.min(a[1], b[1], c[1])), 0); y <= Math.min(Math.ceil(Math.max(a[1], b[1], c[1])), h - 1); y++) for (let x = Math.max(Math.floor(Math.min(a[0], b[0], c[0])), 0); x <= Math.min(Math.ceil(Math.max(a[0], b[0], c[0])), w - 1); x++) {
        const X = x + 0.5, Y = y + 0.5, u = ((X - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (Y - a[1])) / D, v = ((b[0] - a[0]) * (Y - a[1]) - (X - a[0]) * (b[1] - a[1])) / D; if (u < -0.001 || v < -0.001 || u + v > 1.001) continue;
        put(x, y, A[1] + (B[1] - A[1]) * u + (C[1] - A[1]) * v, A[2] + (B[2] - A[2]) * u + (C[2] - A[2]) * v);
      }
    }
  }
  if (cfg.smooth !== false) soften(out, w, h);
  return { data: out, marks: anchors(), w, h };
}

/** Wie stark sich die Fläche hier knickt: +1 vorspringende Kante, -1 Kehle, 0 eben */
function ridge(nrm, zb, w, h, x, y) {
  if (x < 1 || y < 1 || x >= w - 1 || y >= h - 1) return 0; const i = y * w + x, l = i - 1, r = i + 1, o = i - w, u = i + w, z = zb[i];
  if (Math.abs(zb[l] - z) > 3 || Math.abs(zb[r] - z) > 3 || Math.abs(zb[o] - z) > 3 || Math.abs(zb[u] - z) > 3) return 0;
  const k = nrm[r * 3] - nrm[l * 3] + nrm[o * 3 + 1] - nrm[u * 3 + 1]; return clamp((Math.abs(k) - 0.12) * 1.6) * Math.sign(k);
}
/** Einzelne Haare: feine helle und dunkle Linien längs der Strähne */
function strands(q, p, at, power) {
  let s;
  if (q.comb) {   // gekämmtes Haar: Linien laufen wie Längengrade auf den Punkt comb zu
    const ax = V.norm(V.sub(q.comb, q.c)), e1 = V.norm(V.cross(ax, [0.2, 1, 0.1])), d = V.sub(p, q.c), a = Math.atan2(V.dot(d, e1), V.dot(d, V.cross(ax, e1)));
    return power * (Math.sin(a * 23) * 0.45 + Math.sin(a * 61 + Math.sin(a * 9)) * 0.55) * 1.1;
  }
  if (q.t === 'c') { const d = V.norm(V.sub(q.b, q.a)), side = V.norm([d[1], -d[0], 0.001]); s = (p[0] - q.a[0]) * side[0] + (p[1] - q.a[1]) * side[1]; }
  else if (q.t === 'z') { const t = at, k = 1 - t, d = V.norm(V.add(V.mul(V.sub(q.e, q.a), k), V.mul(V.sub(q.b, q.e), t))), side = V.norm([d[1], -d[0], 0.001]); s = [0, 1].reduce((v, i) => v + (p[i] - (k * k * q.a[i] + 2 * k * t * q.e[i] + t * t * q.b[i])) * side[i], q.a[0]); }
  else if (q.t === 's') { const t = at, k = 1 - t; s = [0, 1, 2].reduce((v, i) => v + (p[i] - (k * k * q.a[i] + 2 * k * t * q.e[i] + t * t * q.b[i])) * q.s[i], q.a[0]); }
  else s = Math.atan2(p[0] - q.c[0], p[2] - q.c[2] + q.R) * q.R * 0.9;
  return power * (Math.sin(s * 4.1 + 0.7) * 0.5 + Math.sin(s * 9.7 + Math.sin(s * 2.3)) * 0.5) * 0.55;
}
/** Mittelt eine Fläche (Schatten, Verdeckung) über Nachbarn gleicher Tiefe */
function calm(f, zb, w, h, r) {
  if (r < 1) return; const t = new Float32Array(w * h);
  for (const [sx, sy, from, to] of [[1, 0, f, t], [0, 1, t, f]]) for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    const i = y * w + x; if (zb[i] < -1e8) { to[i] = from[i]; continue; } let a = 0, n = 0;
    for (let k = -r; k <= r; k++) { const X = x + sx * k, Y = y + sy * k; if (X < 0 || Y < 0 || X >= w || Y >= h) continue; const j = Y * w + X; if (Math.abs(zb[j] - zb[i]) > 2.2) continue; a += from[j]; n++; }
    to[i] = a / n;
  }
}
/** Stofffalten: verbiegt nur die Normale, die Form bleibt. Lange, schräg fallende Züge. */
function crease(n, x, y, z, power, Z) {
  const fold = t => { const s = Math.abs(Math.sin(t)); return 1 - s * s * (1.6 - 0.6 * s); };   // schmale Grate, breite Täler
  const f = (a, b, c) => fold(a * 0.34 + b * 0.13 + Math.sin(b * 0.17 + c * 0.21) * 1.5 + c * 0.22) * 1.1 + fold(a * 0.62 - b * 0.20 + Math.sin(b * 0.26 + a * 0.1) * 1.2) * 0.5;
  const e = 0.35, g = f(x, y, z); const k = power * Math.min(Z, 2) * 0.5;
  return V.norm([n[0] - (f(x + e, y, z) - g) / e * k, n[1] - (f(x, y + e, z) - g) / e * k * 0.8, n[2]]);
}
/** Kantenglättung: nur wo Deckkraft oder Helligkeit springt, mittelt ein kleiner Filter */
function soften(d, w, h) {
  const src = d.slice(), L = new Float32Array(w * h);
  for (let i = 0; i < w * h; i++) L[i] = src[i * 4 + 3] ? (src[i * 4] * 0.3 + src[i * 4 + 1] * 0.59 + src[i * 4 + 2] * 0.11) : 0;
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    const i = y * w + x; let jump = 0;
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const X = x + dx, Y = y + dy; if (X < 0 || Y < 0 || X >= w || Y >= h) continue; const j = Y * w + X; jump = Math.max(jump, Math.abs(src[j * 4 + 3] - src[i * 4 + 3]), Math.abs(L[j] - L[i]) * 1.6); }
    if (jump < 34) continue;
    let r = 0, g = 0, b = 0, a = 0, W = 0; const keep = 4 + 6 * (1 - clamp((jump - 34) / 90));
    for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) {
      const X = x + dx, Y = y + dy, k = (dx || dy) ? (dx && dy ? 0.55 : 1.2) : keep; W += k; if (X < 0 || Y < 0 || X >= w || Y >= h) continue;
      const j = (Y * w + X) * 4, A = src[j + 3] / 255 * k; r += src[j] * A; g += src[j + 1] * A; b += src[j + 2] * A; a += A;
    }
    if (a < 0.004) continue; const o = i * 4; d[o] = r / a; d[o + 1] = g / a; d[o + 2] = b / a; d[o + 3] = a / W * 255;
  }
}
/** Überabtastung zusammenfassen (Deckkraft gewichtet) */
function shrink(pic, k) {
  const w = Math.floor(pic.w / k), h = Math.floor(pic.h / k), d = new Uint8Array(w * h * 4);
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    let r = 0, g = 0, b = 0, a = 0;
    for (let j = 0; j < k; j++) for (let i = 0; i < k; i++) { const o = ((y * k + j) * pic.w + x * k + i) * 4, A = pic.data[o + 3]; r += pic.data[o] * A; g += pic.data[o + 1] * A; b += pic.data[o + 2] * A; a += A; }
    const o = (y * w + x) * 4; if (a) { d[o] = r / a; d[o + 1] = g / a; d[o + 2] = b / a; d[o + 3] = a / (k * k); }
  }
  return { data: d, marks: pic.marks, w, h };
}

// ---------- PNG ----------
const CRC = new Int32Array(256).map((_, n) => { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; return c; });
const crc = b => { let c = -1; for (const v of b) c = CRC[(c ^ v) & 255] ^ (c >>> 8); return (c ^ -1) >>> 0; };
export function writePng(file, w, h, data) {
  // Je Zeile der Filter mit den kleinsten Resten (0 keiner, 1 links, 2 oben, 4 Paeth)
  const N = w * 4, raw = Buffer.alloc((N + 1) * h), trial = [0, 1, 2, 4].map(() => Buffer.alloc(N));
  for (let y = 0; y < h; y++) {
    let best = 0, low = Infinity;
    [0, 1, 2, 4].forEach((f, t) => {
      let sum = 0; const out = trial[t];
      for (let x = 0; x < N; x++) {
        const o = y * N + x, v = data[o], a = x > 3 ? data[o - 4] : 0, b = y ? data[o - N] : 0, c = x > 3 && y ? data[o - N - 4] : 0; let q = 0;
        if (f === 1) q = a; else if (f === 2) q = b; else if (f === 4) { const g = a + b - c, pa = Math.abs(g - a), pb = Math.abs(g - b), pc = Math.abs(g - c); q = pa <= pb && pa <= pc ? a : pb <= pc ? b : c; }
        const r = (v - q) & 255; out[x] = r; sum += r < 128 ? r : 256 - r;
      }
      if (sum < low) { low = sum; best = t; }
    });
    raw[y * (N + 1)] = [0, 1, 2, 4][best]; trial[best].copy(raw, y * (N + 1) + 1);
  }
  const chunk = (t, d) => { const b = Buffer.concat([Buffer.from(t), d]); const l = Buffer.alloc(4), c = Buffer.alloc(4); l.writeUInt32BE(d.length); c.writeUInt32BE(crc(b)); return Buffer.concat([l, b, c]); };
  const head = Buffer.alloc(13); head.writeUInt32BE(w, 0); head.writeUInt32BE(h, 4); head[8] = 8; head[9] = 6;
  fs.writeFileSync(file, Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', head), chunk('IDAT', zlib.deflateSync(raw, { level: 9 })), chunk('IEND', Buffer.alloc(0))]));
}
