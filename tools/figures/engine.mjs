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
  len: a => Math.hypot(a[0], a[1], a[2]),
  norm: a => { const l = Math.hypot(a[0], a[1], a[2]) || 1; return [a[0] / l, a[1] / l, a[2] / l]; },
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
 *  hair (Glanzband), flat (ohne Schattenwurf, für gemalte Gesichter) */
export const mat = (ramp, o = {}) => ({ ramp: ramp.split(' ').map(hex).map(c => o.glow ? c : tone(c)), ...o });
/** Gedeckte Farben: weniger Sättigung, tiefere Schatten (Leuchtendes bleibt unberührt) */
function tone(c) {
  const g = c[0] * 0.30 + c[1] * 0.59 + c[2] * 0.11; return c.map(v => { const q = g + (v - g) * 0.80; return clamp(Math.pow(q, 1.12) * 0.985); });
}

/** Sammler für Grundformen. Formen derselben Gruppe verschmelzen weich (k). */
export class Body {
  constructor() { this.prims = []; this.group = 0; this.lights = []; this.marks = {}; this.paints = []; }
  g() { this.group++; return this; }
  _p(o, opt) { this.prims.push({ group: this.group, k: 0, ...o, ...opt }); return this; }
  /** Kapsel von a nach b, Radien ra -> rb */
  cap(m, a, b, ra, rb = ra, opt = {}) { return this._p({ t: 'c', m, a, b, ra, rb, c: V.mix(a, b, 0.5), R: V.len(V.sub(b, a)) / 2 + Math.max(ra, rb) }, opt); }
  ball(m, c, r, opt = {}) { return this.cap(m, c, c, r, r, opt); }
  /** Ellipsoid; ax = drei Achsen (Vorgabe: Weltachsen) */
  ell(m, c, r, opt = {}) { return this._p({ t: 'e', m, a: c, c, r, ax: opt.ax, R: Math.max(...r) }, opt); }
  /** Quader mit gerundeten Kanten */
  box(m, c, h, opt = {}) { return this._p({ t: 'b', m, a: c, c, h, rd: opt.rd ?? 1, ax: opt.ax, R: V.len(h) + 1 }, opt); }
  /** Rock/Hut/Mantel: Kegelstumpf a -> b mit Falten (n, amp), nach b hin tiefer */
  cone(m, a, b, ra, rb, opt = {}) { const n = opt.n ?? 0; return this._p({ t: 'l', m, a, b, ra, rb, n, amp: opt.amp ?? 0, ph: opt.ph ?? 0, pow: opt.pow ?? 1, c: V.mix(a, b, 0.5), R: Math.hypot(V.len(V.sub(b, a)) / 2, Math.max(ra, rb) * (1 + (opt.amp ?? 0))) }, opt); }
  /** Reif: Mitte, Achse, großer/kleiner Radius */
  ring(m, c, axis, R0, r0, opt = {}) { return this._p({ t: 't', m, a: c, c, ax1: V.norm(axis), R0, r0, R: R0 + r0 }, opt); }
  /** Klinge: a -> b, Breite w in Richtung side, Dicke th, läuft spitz zu */
  blade(m, a, b, side, w, th, opt = {}) {
    const d = V.norm(V.sub(b, a)); const s = V.norm(V.sub(side, V.mul(d, V.dot(side, d))));
    return this._p({ t: 'k', m, a, b, d, s, u: V.cross(d, s), w, th, tip: opt.tip ?? 3, len: V.len(V.sub(b, a)), c: V.mix(a, b, 0.5), R: V.len(V.sub(b, a)) / 2 + w }, opt);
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
    for (const q of this.prims.slice(i)) { const same = q.c === q.a; q.a = at(q.a); if (q.b) q.b = at(q.b); q.c = same ? q.a : at(q.c); for (const f of ['ra', 'rb', 'R', 'R0', 'r0', 'w', 'th', 'len', 'rd', 'curve', 'k']) if (q[f]) q[f] *= k; if (q.r) q.r = q.r.map(v => v * k); if (q.h) q.h = q.h.map(v => v * k); }
    for (const q of this.paints.slice(j)) { q.c = at(q.c); q.R *= k; } if (this.head) this.head = at(this.head); return this;
  }
  /** Bemalung: fn(x, y, z) in Kopfmaßen (1 = Radius R) liefert '#rrggbb' oder null; gilt nur auf Material m */
  paint(m, c, ax, R, fn) { this.paints.push({ m, c, ax, R, fn }); return this; }
}

let fine = false;   // Porträt: Haare bekommen Strähnen
function dist(q, p) {  // q = Form, p = Punkt; schreibt q.lt (Lage entlang der Form)
  const x = p[0] - q.a[0], y = p[1] - q.a[1], z = p[2] - q.a[2];
  let d;
  switch (q.t) {
    case 'c': {
      const bx = q.b[0] - q.a[0], by = q.b[1] - q.a[1], bz = q.b[2] - q.a[2];
      const l = bx * bx + by * by + bz * bz;
      let t = l > 1e-9 ? (x * bx + y * by + z * bz) / l : 0;
      t = t < 0 ? 0 : t > 1 ? 1 : t; q.lt = t;
      const ex = x - bx * t, ey = y - by * t, ez = z - bz * t;
      d = Math.sqrt(ex * ex + ey * ey + ez * ez) - (q.ra + (q.rb - q.ra) * t);
      break;
    }
    case 'e': {
      let u = x, v = y, w = z;
      if (q.ax) { u = x * q.ax[0][0] + y * q.ax[0][1] + z * q.ax[0][2]; v = x * q.ax[1][0] + y * q.ax[1][1] + z * q.ax[1][2]; w = x * q.ax[2][0] + y * q.ax[2][1] + z * q.ax[2][2]; }
      const r = q.r; const a = u / r[0], b = v / r[1], c = w / r[2];
      const k0 = Math.sqrt(a * a + b * b + c * c);
      const k1 = Math.sqrt(a * a / (r[0] * r[0]) + b * b / (r[1] * r[1]) + c * c / (r[2] * r[2]));
      d = k1 < 1e-6 ? -Math.min(r[0], r[1], r[2]) : k0 * (k0 - 1) / k1; q.lt = 0.5 - b * 0.5;
      break;
    }
    case 'b': {
      let u = x, v = y, w = z;
      if (q.ax) { u = x * q.ax[0][0] + y * q.ax[0][1] + z * q.ax[0][2]; v = x * q.ax[1][0] + y * q.ax[1][1] + z * q.ax[1][2]; w = x * q.ax[2][0] + y * q.ax[2][1] + z * q.ax[2][2]; }
      const a = Math.abs(u) - q.h[0] + q.rd, b = Math.abs(v) - q.h[1] + q.rd, c = Math.abs(w) - q.h[2] + q.rd;
      const m = Math.max(a, b, c);
      d = Math.hypot(Math.max(a, 0), Math.max(b, 0), Math.max(c, 0)) + Math.min(m, 0) - q.rd; q.lt = 0.5 - v / q.h[1] * 0.5;
      break;
    }
    case 'l': {
      const bx = q.b[0] - q.a[0], by = q.b[1] - q.a[1], bz = q.b[2] - q.a[2];
      const l = Math.sqrt(bx * bx + by * by + bz * bz);
      const s = (x * bx + y * by + z * bz) / l; const t = clamp(s / l); q.lt = t;
      const ex = x - bx / l * s, ey = y - by / l * s, ez = z - bz / l * s;
      let r = q.ra + (q.rb - q.ra) * Math.pow(t, q.pow);
      if (q.n) r *= 1 + q.amp * t * Math.sin(Math.atan2(ex, ez) * q.n + q.ph);
      const a = (Math.sqrt(ex * ex + ey * ey + ez * ez) - r) * 0.8, b = Math.abs(s - l / 2) - l / 2;
      d = Math.min(Math.max(a, b), 0) + Math.hypot(Math.max(a, 0), Math.max(b, 0));
      break;
    }
    case 't': {
      const s = x * q.ax1[0] + y * q.ax1[1] + z * q.ax1[2];
      const r = Math.sqrt(Math.max(x * x + y * y + z * z - s * s, 0)) - q.R0;
      d = Math.sqrt(r * r + s * s) - q.r0; q.lt = 0;
      break;
    }
    case 'k': {
      const s = x * q.d[0] + y * q.d[1] + z * q.d[2]; const t = clamp(s / q.len); q.lt = t;
      const w = Math.max(q.w * (1 - Math.pow(t, q.tip)), 0.8); const cu = q.curve ? q.curve * t * t : 0;
      const a = Math.abs(x * q.s[0] + y * q.s[1] + z * q.s[2] - cu), b = Math.abs(x * q.u[0] + y * q.u[1] + z * q.u[2]);
      d = Math.max(a / w * q.th + b - q.th, Math.abs(s - q.len / 2) - q.len / 2);
      if (d > 0) d = Math.max(d * 0.55, a - w);
      break;
    }
  }
  const m = q.m;
  if (m.bump && d < 6) { const f = m.freq ?? 0.6; d += m.bump * Math.sin(x * f + 1.3) * Math.sin(y * f * 1.1 + z * 0.3) * Math.sin(z * f + 2.1); }
  if (fine && m.strand && d < 4) d += m.strand * Math.sin((p[0] + p[2] * 0.7) * 2.3 + p[1] * 0.35) * (0.6 + 0.4 * Math.sin(p[0] * 0.9 + p[1] * 0.5));
  return d;
}

const hit = { m: null, q: null, lt: 0 };
function scene(list, p, want) {
  let best = 1e9, bm = null, bq = null, blt = 0, i = 0;
  while (i < list.length) {
    const g = list[i].group; let d = 1e9, gm = null, gq = null, glt = 0;
    for (; i < list.length && list[i].group === g; i++) {
      const q = list[i];
      if (!q.neg) {   // weiter weg als das bisher Nächste: überspringen
        const lim = (d < best ? d : best) + q.R + q.k + (q.m.bump || 0), x = p[0] - q.c[0], y = p[1] - q.c[1], z = p[2] - q.c[2]; if (lim > 0 && x * x + y * y + z * z > lim * lim) continue;
      }
      const e = dist(q, p);
      if (q.neg) { if (-e > d) { d = -e; if (q.paint) { gm = q.m; gq = q; glt = q.lt; } } continue; }
      if (q.k > 0 && d < 1e8) {
        const h = Math.max(q.k - Math.abs(d - e), 0) / q.k;
        if (e < d) { gm = q.m; gq = q; glt = q.lt; }
        d = Math.min(d, e) - h * h * q.k * 0.25;
      } else if (e < d) { d = e; gm = q.m; gq = q; glt = q.lt; }
    }
    if (d < best) { best = d; bm = gm; bq = gq; blt = glt; }
  }
  if (want) { hit.m = bm; hit.q = bq; hit.lt = blt; }
  return best;
}

const BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5].map(v => (v + 0.5) / 16 - 0.5);

/** Kampfbilder werden größer gezeichnet als Feldbilder: mehr Bildpunkte, gleiche Körper */
/** Wert einer Tabelle zwischen den Einträgen: Bildnummern dürfen Zwischenbilder (3.5) sein */
export const tab = (list, i) => { const k = Math.min(Math.floor(i), list.length - 1), f = i - k; return f > 0 && k + 1 < list.length ? list[k] * (1 - f) + list[k + 1] * f : list[k]; };
export const BATTLE_ZOOM = 1.3;
export function enlarge(cfg) {
  const w = Math.round(cfg.w * BATTLE_ZOOM / 2) * 2, h = Math.round(cfg.h * BATTLE_ZOOM / 2) * 2;
  return { ...cfg, w, h, ox: Math.round(w / 2 + (cfg.ox - cfg.w / 2) * BATTLE_ZOOM), oy: Math.round(h / 2 + (cfg.oy - cfg.h / 2) * BATTLE_ZOOM), zoom: BATTLE_ZOOM };
}
export const big = v => Math.round(v * BATTLE_ZOOM / 2) * 2;
/** Zeichnet einen Körper. cfg: w, h Bildgröße; ox, oy Lage der Füße im Bild;
 *  yaw Drehung (0 = zum Betrachter, 90° = nach rechts), rim Randlichtfarbe */
export function render(body, cfg) {
  const { w, h, ox, oy } = cfg;
  const Z = cfg.zoom ?? 1, soft = !!cfg.soft; fine = Z > 1.5;   // Porträts: vergrößert, wahlweise weich schattiert
  const pitch = cfg.pitch ?? 0.24;
  const cp = Math.cos(pitch), sp = Math.sin(pitch);
  const turn = rotY(cfg.yaw ?? 0);
  const view = p => { const q = turn(p); return [q[0], q[1] * cp - q[2] * sp, q[1] * sp + q[2] * cp]; }; // +z = zum Betrachter
  const dir = v => view(v);
  const anchors = () => { const marks = {}; for (const k in body.marks) { const q = view(body.marks[k]); marks[k] = [Math.round(q[0] * (cfg.zoom ?? 1) + ox - w / 2), Math.round(oy - q[1] * (cfg.zoom ?? 1) - h / 2)]; } return marks; };
  if (cfg.marksOnly) return { marks: anchors() };
  const prims = body.prims.map(p => {
    const q = { ...p, a: view(p.a), c: view(p.c) };
    if (p.b) q.b = view(p.b);
    if (p.t === 'e' || p.t === 'b') q.ax = (p.ax ?? [[1, 0, 0], [0, 1, 0], [0, 0, 1]]).map(dir);
    if (p.ax1) q.ax1 = dir(p.ax1);
    if (p.d) { q.d = dir(p.d); q.s = dir(p.s); q.u = dir(p.u); }
    if (p.t === 'k' && p.curve) q.R = p.R + Math.abs(p.curve);
    return q;
  });
  const lights = body.lights.map(l => ({ ...l, p: view(l.p) }));
  const paints = body.paints.map(q => ({ ...q, c: view(q.c), ax: q.ax.map(dir) }));
  const T = 8, tw = Math.ceil(w / T), th = Math.ceil(h / T);
  const tiles = Array.from({ length: tw * th }, () => []);
  for (const q of prims) {
    const m = (q.R + (q.k || 0) + 3 + (q.m.bump || 0)) * Z, X = q.c[0] * Z, Y = q.c[1] * Z;
    const x0 = Math.floor((X + ox - m) / T), x1 = Math.floor((X + ox + m) / T);
    const y0 = Math.floor((oy - Y - m) / T), y1 = Math.floor((oy - Y + m) / T);
    for (let y = Math.max(y0, 0); y <= Math.min(y1, th - 1); y++) for (let x = Math.max(x0, 0); x <= Math.min(x1, tw - 1); x++) tiles[y * tw + x].push(q);
  }
  const zb = new Float32Array(w * h).fill(-1e9), out = new Uint8Array(w * h * 4);
  const mats = new Array(w * h), lts = new Float32Array(w * h), nrm = new Float32Array(w * h * 3);
  const p = [0, 0, 0];
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    const list = tiles[(y >> 3) * tw + (x >> 3)]; if (!list.length) continue;
    let top = -1e9, bot = 1e9; for (const q of list) { top = Math.max(top, q.c[2] + q.R + 4); bot = Math.min(bot, q.c[2] - q.R - 4); }
    p[0] = (x + 0.5 - ox) / Z; p[1] = (oy - y - 0.5) / Z; p[2] = top;
    let ok = false;
    for (let s = 0; s < (soft ? 160 : 90) && p[2] > bot; s++) { const d = scene(list, p, false); if (d < 0.12 / Z) { ok = true; break; } p[2] -= Math.max(d * 0.85, 0.12 / Z); }
    if (!ok) continue;
    const i = y * w + x; scene(list, p, true);
    zb[i] = p[2]; let m = hit.m; const q = hit.q;
    let lt = hit.lt; if (q.f0 !== undefined) lt = lerp(q.f0, q.f1, lt);
    if (q.bands) for (const b of q.bands) if (lt >= b[0] && lt < b[1]) m = b[2];
    mats[i] = m; lts[i] = lt;
    const e = 0.35 / Math.sqrt(Z); const px = p[0], py = p[1], pz = p[2];
    p[0] = px + e; const a1 = scene(list, p); p[0] = px - e; const a0 = scene(list, p); p[0] = px;
    p[1] = py + e; const b1 = scene(list, p); p[1] = py - e; const b0 = scene(list, p); p[1] = py;
    p[2] = pz + e; const c1 = scene(list, p); p[2] = pz - e; const c0 = scene(list, p); p[2] = pz;
    const n = V.norm([a1 - a0, b1 - b0, c1 - c0]); nrm.set(n, i * 3);
  }
  // Schatten und Verdeckung direkt aus dem Tiefenbild
  const L = V.norm(cfg.sun ?? [-0.42, 0.80, 0.50]);
  const rim = hex(cfg.rim ?? '#7fb4ff');
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    const i = y * w + x; if (zb[i] < -1e8) continue;
    const m = mats[i], n = [nrm[i * 3], nrm[i * 3 + 1], nrm[i * 3 + 2]], z = zb[i];
    const by = BAYER[(y & 3) * 4 + (x & 3)];
    let r, g, b, a = 255, painted = false;
    if (m.glow) {
      const v = clamp(n[2] * 1.02 - 0.06); const c = m.ramp[Math.min(Math.floor(v * m.ramp.length), m.ramp.length - 1)];
      [r, g, b] = c; a = 230;
    } else {
      let sh = 1;
      for (let s = 2; s < 26; s += 2) {
        const X = Math.round(x + L[0] * s * Z), Y = Math.round(y - L[1] * s * Z); if (X < 0 || Y < 0 || X >= w || Y >= h) break;
        const dz = zb[Y * w + X] - (z + L[2] * s); if (dz > 1.2 && dz < 22) { sh = 0.45; break; }
      }
      let ao = 0;
      for (const [dx, dy] of [[3, 0], [-3, 0], [0, 3], [0, -3], [5, 5], [-5, 5], [5, -5], [-5, -5]]) {
        const X = Math.round(x + dx * Z), Y = Math.round(y + dy * Z); if (X < 0 || Y < 0 || X >= w || Y >= h) continue;
        const dz = zb[Y * w + X] - z; if (dz > 1.5 && dz < 30) ao += 1;
      }
      const nl = V.dot(n, L);
      let v = (m.lift ?? 0) + 0.16 + 0.70 * Math.max(nl, 0) * (m.lift ? 0.55 + sh * 0.45 : sh) + 0.14 * (n[1] * 0.5 + 0.5) - ao * 0.035;
      if (m.metal) { const hl = V.norm([L[0], L[1], L[2] + 1]); v = v * 0.82 + Math.pow(Math.max(V.dot(n, hl), 0), 18) * m.metal * sh; }
      if (m.shade) v += m.shade(lts[i], x, y);
      if (m.hair) { const q = n[1] * 0.80 + n[2] * 0.52 + n[0] * L[0] * 0.25; if (q > 0.82 && q < 0.89 && sh === 1) v += 0.20; }
      // Schattierung: drei Flächen (Schatten, Halbton, Licht), dazwischen noch etwas Körper
      v = lerp(v, v < 0.30 ? 0.16 : v < 0.52 ? 0.42 : v < 0.84 ? 0.66 : 0.92, m.metal ? 0.20 : 0.42);
      const N = m.ramp.length; const lv = clamp(Math.floor(v * N + by * 0.06), 0, N - 1);
      [r, g, b] = m.ramp[lv];
      if (soft) { const f = clamp(v * N - 0.5, 0, N - 1.001), i0 = Math.floor(f), t = smooth(clamp((f - i0 - 0.2) / 0.6)); const c0 = m.ramp[i0], c1 = m.ramp[i0 + 1]; r = lerp(c0[0], c1[0], t); g = lerp(c0[1], c1[1], t); b = lerp(c0[2], c1[2], t); }
      // Tiefenkante: hinter einer nahen Kontur einen Ton dunkler
      for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const X = x + dx, Y = y + dy; if (X >= 0 && Y >= 0 && X < w && Y < h) { const dz = zb[Y * w + X] - z; if (dz > (m.line ?? 2.6) && dz < 1e8) { const c = m.ramp[0]; r = c[0] * 0.7; g = c[1] * 0.7; b = c[2] * 0.7; break; } } }
      for (const q of paints) if (q.m === m) {
        const d = [(x + 0.5 - ox) / Z - q.c[0], (oy - y - 0.5) / Z - q.c[1], z - q.c[2]];
        const c = q.fn(V.dot(d, q.ax[0]) / q.R, V.dot(d, q.ax[1]) / q.R, V.dot(d, q.ax[2]) / q.R, v); if (c) { [r, g, b] = hex(c); painted = true; }
      }
      for (const l of lights) {
        const d = [l.p[0] - (x + 0.5 - ox) / Z, l.p[1] - (oy - y - 0.5) / Z, l.p[2] - z], D = V.len(d); if (D > l.reach) continue;
        const f = (1 - D / l.reach) ** 1.5 * (0.35 + 0.65 * Math.max(V.dot(n, d) / D, 0)) * l.power;
        const s = soft ? f : Math.floor(f * 5 + by * 0.30 + 0.5) / 5; if (s > 0) { r += l.c[0] * s * 0.8; g += l.c[1] * s * 0.8; b += l.c[2] * s * 0.8; }
      }
      // Randlicht von hinten oben: nur an der Silhouette
      const fr = Math.pow(1 - Math.max(n[2], 0), 2.2) * clamp(n[1] * 0.6 + n[0] * 0.55 + 0.35) * (m.rim ?? 1);
      if (soft) { const s = smooth((fr - 0.3) / 0.5) * 0.6; r = lerp(r, rim[0], s); g = lerp(g, rim[1], s); b = lerp(b, rim[2], s); }
      else if (!painted && fr > 0.42 + by * 0.06) { const s = fr > 0.68 ? 0.62 : 0.34; r = lerp(r, rim[0], s); g = lerp(g, rim[1], s); b = lerp(b, rim[2], s); }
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
      if (x < 0 || y < 0 || x >= w || y >= h) return; const f = Math.pow(age, tr.fade ?? 1.5) * smooth((s - (tr.inner ?? 0.25)) / 0.45) * (s > 0.985 ? 0.8 : 1); const by = BAYER[(y & 3) * 4 + (x & 3)] * 0.16;
      const k = f + by; if (k < 0.16) return; const o = (y * w + x) * 4, c = ramp[k > 0.80 ? 2 : k > 0.46 ? 1 : 0], A = k > 0.46 ? 0.94 : 0.62; const over = out[o + 3] > 0, m = over ? A * 0.55 : 1;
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
  return { data: out, marks: anchors() };
}

// ---------- PNG ----------
const CRC = new Int32Array(256).map((_, n) => { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; return c; });
const crc = b => { let c = -1; for (const v of b) c = CRC[(c ^ v) & 255] ^ (c >>> 8); return (c ^ -1) >>> 0; };
export function writePng(file, w, h, data) {
  const raw = Buffer.alloc((w * 4 + 1) * h);
  for (let y = 0; y < h; y++) Buffer.from(data.buffer, data.byteOffset + y * w * 4, w * 4).copy(raw, y * (w * 4 + 1) + 1);
  const chunk = (t, d) => { const b = Buffer.concat([Buffer.from(t), d]); const l = Buffer.alloc(4), c = Buffer.alloc(4); l.writeUInt32BE(d.length); c.writeUInt32BE(crc(b)); return Buffer.concat([l, b, c]); };
  const head = Buffer.alloc(13); head.writeUInt32BE(w, 0); head.writeUInt32BE(h, 4); head[8] = 8; head[9] = 6;
  fs.writeFileSync(file, Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', head), chunk('IDAT', zlib.deflateSync(raw, { level: 9 })), chunk('IEND', Buffer.alloc(0))]));
}
