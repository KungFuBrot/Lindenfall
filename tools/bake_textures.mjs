// Backt die Oberflächen der HD-2D-Kulissen nach assets/hd2d/ (eigene Werke, CC0).
// Aufruf: node tools/bake_textures.mjs [name ...]   (ohne Namen: alle)
// Jede Fläche kachelt nahtlos. Aus der Höhe entstehen Normalenkarte (<name>_n)
// und eingerechnete Schatten in den Vertiefungen.
import { deflateSync } from "node:zlib";
import { writeFileSync, mkdirSync } from "node:fs";

const OUT = new URL("../assets/hd2d/", import.meta.url);
mkdirSync(OUT, { recursive: true });

// ---------- PNG ----------
const CRC = new Uint32Array(256).map((_, n) => {
  for (let k = 0; k < 8; k++) n = n & 1 ? 0xedb88320 ^ (n >>> 1) : n >>> 1;
  return n >>> 0;
});
const crc = (b) => { let c = ~0 >>> 0; for (const x of b) c = CRC[(c ^ x) & 255] ^ (c >>> 8); return ~c >>> 0; };
function chunk(type, data) {
  const o = Buffer.alloc(12 + data.length);
  o.writeUInt32BE(data.length, 0); o.write(type, 4, "latin1"); data.copy(o, 8);
  o.writeUInt32BE(crc(o.subarray(4, 8 + data.length)), 8 + data.length);
  return o;
}
function png(name, w, h, px, ch) {
  const raw = Buffer.alloc((w * ch + 1) * h);
  for (let y = 0; y < h; y++) {
    raw[y * (w * ch + 1)] = 1; // Filter "Sub"
    for (let i = 0; i < w * ch; i++) {
      const v = px[y * w * ch + i], l = i >= ch ? px[y * w * ch + i - ch] : 0;
      raw[y * (w * ch + 1) + 1 + i] = (v - l) & 255;
    }
  }
  const hd = Buffer.alloc(13);
  hd.writeUInt32BE(w, 0); hd.writeUInt32BE(h, 4); hd[8] = 8; hd[9] = ch === 4 ? 6 : 2;
  writeFileSync(new URL(name + ".png", OUT), Buffer.concat([
    Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
    chunk("IHDR", hd), chunk("IDAT", deflateSync(raw, { level: 9 })), chunk("IEND", Buffer.alloc(0))]));
}

// ---------- Rauschen (nahtlos: Gitter läuft nach "p" Zellen um) ----------
const h2 = (x, y, s) => {
  let h = (x * 374761393 + y * 668265263 + s * 1274126177) | 0;
  h = Math.imul(h ^ (h >>> 13), 1103515245); h ^= h >>> 16;
  return (h >>> 0) / 4294967296;
};
const mod = (a, n) => ((a % n) + n) % n;
const sm = (t) => t * t * t * (t * (t * 6 - 15) + 10);
const mix = (a, b, t) => a + (b - a) * t;
const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v));
const step = (a, b, v) => { const t = clamp((v - a) / (b - a)); return t * t * (3 - 2 * t); };
function noise(u, v, p, s) {
  const x = u * p, y = v * p, xi = Math.floor(x), yi = Math.floor(y), fx = x - xi, fy = y - yi;
  const g = (i, j) => { const a = h2(mod(xi + i, p), mod(yi + j, p), s) * 6.2831853; return Math.cos(a) * (fx - i) + Math.sin(a) * (fy - j); };
  return mix(mix(g(0, 0), g(1, 0), sm(fx)), mix(g(0, 1), g(1, 1), sm(fx)), sm(fy)) * 1.4;
}
function fbm(u, v, p, s, oct = 5, gain = 0.5) {
  let a = 1, sum = 0, n = 0;
  for (let i = 0; i < oct; i++) { sum += a * noise(u, v, p, s + i * 17); n += a; a *= gain; p *= 2; }
  return sum / n;
}
const ridge = (u, v, p, s, oct = 5) => {
  let a = 1, sum = 0, n = 0;
  for (let i = 0; i < oct; i++) { sum += a * (1 - Math.abs(noise(u, v, p, s + i * 31)) * 2); n += a; a *= 0.5; p *= 2; }
  return sum / n;
};
// Worley: [Abstand 1, Abstand 2, Zellwert]
function cells(u, v, p, s, jit = 0.9) {
  const x = u * p, y = v * p, xi = Math.floor(x), yi = Math.floor(y);
  let a = 9, b = 9, id = 0;
  for (let j = -1; j <= 1; j++) for (let i = -1; i <= 1; i++) {
    const cx = mod(xi + i, p), cy = mod(yi + j, p);
    const dx = xi + i + 0.5 + (h2(cx, cy, s) - 0.5) * jit - x, dy = yi + j + 0.5 + (h2(cx, cy, s + 9) - 0.5) * jit - y;
    const d = Math.hypot(dx, dy);
    if (d < a) { b = a; a = d; id = h2(cx, cy, s + 5); } else if (d < b) b = d;
  }
  return [a, b, id];
}
const col = (a, b, t) => [mix(a[0], b[0], t), mix(a[1], b[1], t), mix(a[2], b[2], t)];
const mul = (c, k) => [c[0] * k, c[1] * k, c[2] * k];
const rgb = (hex) => [(hex >> 16) / 255, ((hex >> 8) & 255) / 255, (hex & 255) / 255];

// Quader im Verband: Abstand zur Fuge, Steinwert, Lage im Stein
function bricks(u, v, nx, ny, s, off = 0.5) {
  const y = v * ny, r = Math.floor(y), x = u * nx + (mod(r, 2) ? off : 0), c = Math.floor(x);
  const fx = x - c, fy = y - r;
  const e = Math.min(Math.min(fx, 1 - fx) / nx * ny, Math.min(fy, 1 - fy));
  return [e, h2(mod(c, nx), mod(r, ny), s), fx, fy];
}

// ---------- Flächen: (u, v) -> [r, g, b, Höhe] ----------
const S = {
  grass(u, v) {
    const big = fbm(u, v, 3, 1, 4), mid = fbm(u, v, 14, 2, 4);
    // kurze Halme: gestrecktes Rauschen in drei Richtungen
    let blade = 0;
    for (let k = 0; k < 3; k++) {
      const w = noise(u, v, 9, 40 + k) * 0.03;
      blade = Math.max(blade, noise(mod(u + w + v * (k - 1) * 0.25 * 4 / 4, 1), v, 90, 50 + k) * 0.5 + 0.5 + noise(u, v, 34, 60 + k) * 0.25);
    }
    let c = col(rgb(0x2f4a1c), rgb(0x6f8a34), clamp(0.42 + mid * 0.55 + (blade - 0.6) * 0.9));
    c = col(c, rgb(0x8f8a48), clamp(big * 0.9 - 0.05) * 0.55);
    return [...c, blade * 0.7 + mid * 0.4];
  },
  dirt(u, v) {
    const n = fbm(u, v, 5, 3, 6), f = fbm(u, v, 40, 4, 3);
    const [a, b, id] = cells(u, v, 26, 5), [a2, b2, id2] = cells(u, v, 60, 6);
    const st = id > 0.72 ? step(0.42, 0.18, a) : 0, st2 = id2 > 0.7 ? step(0.4, 0.2, a2) : 0;
    let c = col(rgb(0x5d452c), rgb(0xa88558), clamp(0.5 + n * 0.75 + f * 0.3));
    c = col(c, mul(rgb(0xb3a58c), 0.7 + id * 0.4), st * 0.75);
    c = col(c, mul(rgb(0x9a8a70), 0.7 + id2 * 0.4), st2 * 0.5);
    return [...c, 0.4 + n * 0.45 + f * 0.12 + st * 0.35 + st2 * 0.12];
  },
  rock(u, v) {
    const wu = u + fbm(u, v, 4, 11, 3) * 0.06, wv = v + fbm(u, v, 4, 12, 3) * 0.06;
    const [a, b, id] = cells(wu, wv, 5, 13), [a2, b2, id2] = cells(wu, wv, 13, 14);
    const crack = step(0.0, 0.16, b - a), crack2 = step(0.0, 0.2, b2 - a2);
    const n = fbm(u, v, 8, 15, 6), r = ridge(u, v, 6, 16);
    const hgt = 0.25 + id * 0.35 + crack * 0.25 + crack2 * 0.12 + n * 0.25 + (id2 - 0.5) * 0.14;
    let c = col(rgb(0x4c4038), rgb(0x9b8674), clamp(0.35 + n * 0.6 + (id - 0.5) * 0.4 + (id2 - 0.5) * 0.25));
    c = col(c, rgb(0x77756f), clamp(r - 0.35) * 0.7);
    return [...mul(c, 0.55 + 0.3 * crack + 0.15 * crack2), hgt];
  },
  flagstone(u, v) {
    const w = 0.004, x = u + noise(u, v, 12, 21) * w, y = v + noise(u, v, 12, 22) * w;
    const [e, id] = bricks(x, y, 4, 4, 23, 0.5);
    const n = fbm(u, v, 7, 24, 6), f = fbm(u, v, 50, 25, 2), g = step(0.015, 0.06, e);
    const crack = 1 - step(0, 0.018, Math.abs(noise(u, v, 5, 26) + noise(u, v, 17, 27) * 0.25)) * 1;
    const cr = id > 0.55 ? crack : 0;
    let c = col(rgb(0x605c58), rgb(0xa39a8d), clamp(0.45 + n * 0.55 + (id - 0.5) * 0.5));
    c = col(rgb(0x47413a), c, g);
    return [...mul(c, 1 - cr * 0.45), g * 0.6 + (id - 0.5) * 0.12 + n * 0.14 + f * 0.05 - cr * 0.2];
  },
  brick(u, v) {
    const x = u + noise(u, v, 14, 31) * 0.004, y = v + noise(u, v, 14, 32) * 0.004;
    const [e, id] = bricks(x, y, 4, 8, 33);
    const n = fbm(u, v, 9, 34, 6), chip = fbm(u, v, 22, 35, 3) * 0.05, g = step(0.02, 0.13, e + chip);
    let c = col(rgb(0x575250), rgb(0x9a8f84), clamp(0.45 + n * 0.5 + (id - 0.5) * 0.7));
    c = col(rgb(0x413b36), c, g);
    c = col(c, rgb(0x48523a), clamp(fbm(u, v, 4, 36, 4) * 1.4 - 0.1) * 0.35);
    return [...c, g * (0.6 + (id - 0.5) * 0.3) + n * 0.16];
  },
  redbrick(u, v) {
    const [e, id] = bricks(u + noise(u, v, 20, 38) * 0.002, v, 6, 16, 39);
    const n = fbm(u, v, 12, 41, 5), g = step(0.04, 0.15, e + n * 0.05);
    let c = col(rgb(0x6b3527), rgb(0xa8614a), clamp(0.45 + n * 0.5 + (id - 0.5) * 0.9));
    c = col(rgb(0x8a7f70), c, g);
    return [...mul(c, 0.85 + 0.15 * g), g * 0.5 + n * 0.12];
  },
  plate(u, v) { // genietete Stahlplatten
    const [e, id, fx, fy] = bricks(u, v, 2, 2, 43, 0);
    const n = fbm(u, v, 6, 44, 6), f = noise(u, v * 0.999, 80, 45), g = step(0.004, 0.018, e);
    const rx = Math.min(fx, 1 - fx), ry = Math.min(fy, 1 - fy);
    const near = (q) => Math.abs(mod(q * 6, 1) - 0.5) / 6;
    const riv = Math.min(Math.hypot(rx - 0.05, near(fy)), Math.hypot(ry - 0.05, near(fx)));
    const rv = step(0.018, 0.010, riv);
    const rust = clamp(fbm(u, v, 5, 46, 5) * 2.2 - 0.12 + (1 - step(0, 0.10, e)) * 0.35);
    let c = col(rgb(0x4a4d50), rgb(0x85888a), clamp(0.45 + n * 0.45 + f * 0.08 + (id - 0.5) * 0.3 + rv * 0.2));
    c = col(c, col(rgb(0x4a2a18), rgb(0x9a5a2c), clamp(0.5 + fbm(u, v, 30, 47, 3))), rust * 0.75);
    return [...mul(c, 0.45 + 0.55 * g), g * 0.5 + rv * 0.35 + n * 0.05 - rust * 0.06];
  },
  wood(u, v) { // Dielen, laufen entlang u
    const ny = 8, y = v * ny, r = Math.floor(y), fy = y - r, id = h2(r, 3, 51);
    const x = mod(u + id, 1), seam = Math.min(mod(x * 2, 1), 1 - mod(x * 2, 1)) / 2;
    const e = Math.min(fy, 1 - fy), g = Math.min(step(0.0, 0.07, e), step(0, 0.004, seam));
    const warp = fbm(x, v, 3, 52, 3) * 0.6;
    const grain = Math.sin((fy * 3.5 + warp * 2 + id * 9) * 6.283) * 0.5 + 0.5;
    const n = fbm(x, v, 6, 53, 5), fine = noise(x, v, 8, 54) * 0.2 + noise(x * 1, v, 128, 55) * 0.3;
    let c = col(rgb(0x4a3020), rgb(0x9a6a42), clamp(0.35 + grain * 0.25 + n * 0.4 + fine * 0.5 + (id - 0.5) * 0.5));
    return [...mul(c, 0.3 + 0.7 * g), g * 0.55 + grain * 0.06 + fine * 0.08];
  },
  slate(u, v) { // Dachschindeln: untere Kante steht vor
    const ny = 10, nx = 10, y = v * ny, r = Math.floor(y), x = u * nx + (mod(r, 2) ? 0.5 : 0), cx = Math.floor(x);
    const fx = x - cx, fy = y - r, id = h2(mod(cx, nx), r, 61), n = fbm(u, v, 10, 62, 5);
    const gx = step(0.0, 0.07, Math.min(fx, 1 - fx)), lip = step(1.0, 0.9, fy + (id - 0.5) * 0.08);
    let c = col(rgb(0x39424c), rgb(0x77808a), clamp(0.4 + (id - 0.5) * 0.8 + n * 0.5));
    c = col(c, rgb(0x55603c), clamp(fbm(u, v, 5, 63, 4) * 1.6 - 0.2) * 0.4);
    return [...mul(c, (0.45 + 0.55 * gx) * (0.5 + 0.5 * lip) * (0.75 + 0.25 * fy)), gx * 0.3 + fy * 0.5 * lip + (id - 0.5) * 0.12];
  },
  marble(u, v) { // polierte Platten mit Goldfugen
    const [e, id] = bricks(u, v, 2, 2, 71, 0);
    const o = Math.floor(id * 7) * 0.13;
    const q = fbm(u, v, 3, 72, 5) * 1.0, vein = Math.pow(1 - Math.abs(noise(mod(u + q * 0.25 + o, 1), v, 4, 73)), 14);
    const vein2 = Math.pow(1 - Math.abs(noise(u, mod(v + q * 0.2 + o, 1), 9, 74)), 18);
    const chk = (Math.floor(u * 2) + Math.floor(v * 2)) % 2;
    const base = chk ? rgb(0x3a3230) : rgb(0xb8aa98), line = chk ? rgb(0xa88a58) : rgb(0x7c6c5c);
    let c = col(mul(base, 1 + q * 0.25), line, clamp(vein * 0.55 + vein2 * 0.3));
    const gold = 1 - step(0.018, 0.026, e);
    c = col(c, col(rgb(0x8a6424), rgb(0xe0b860), clamp(0.5 + fbm(u, v, 20, 75, 3))), gold);
    return [...c, 0.5 - step(0.012, 0, e) * 0.2 + gold * 0.06];
  },
  plaster(u, v) {
    const n = fbm(u, v, 6, 81, 6), f = fbm(u, v, 40, 82, 3);
    let c = col(rgb(0xa2937a), rgb(0xd8cbb0), clamp(0.55 + n * 0.6 + f * 0.15));
    const w = clamp(fbm(u, v, 3, 83, 5) * 1.6 - 0.25);
    return [...col(c, rgb(0x7d6c55), w * 0.6), 0.5 + n * 0.2 + f * 0.12];
  },
  bark(u, v) {
    const w = fbm(u, v, 6, 91, 4) * 0.08, r = 1 - Math.abs(noise(mod(u + w, 1), v * 1, 12, 92)) * 2;
    const r2 = 1 - Math.abs(noise(mod(u + w, 1), v, 26, 93)) * 2, n = fbm(u, v, 12, 94, 4);
    const k = clamp(r * 0.6 + r2 * 0.35 + n * 0.3);
    return [...col(rgb(0x2c2018), rgb(0x7d6248), k), k];
  },
  ash(u, v) { // Leere: fahler, zersprungener Stein
    const wu = u + fbm(u, v, 5, 101, 3) * 0.05, wv = v + fbm(u, v, 5, 102, 3) * 0.05;
    const [a, b, id] = cells(wu, wv, 6, 103), g = step(0.0, 0.10, b - a), n = fbm(u, v, 8, 104, 6);
    let c = col(rgb(0x4b4f5a), rgb(0x9599a3), clamp(0.45 + n * 0.6 + (id - 0.5) * 0.4));
    return [...mul(c, 0.5 + 0.5 * g), g * 0.55 + (id - 0.5) * 0.25 + n * 0.15];
  },
  // Dachziegel: senkrechte Rundziegel, dazwischen flache Bahnen in Lagen
  kawara(u, v) {
    const n = 8, x = u * n, i = Math.floor(x), f = x - i - 0.5, rows = 8, y = v * rows, j = Math.floor(y), g = y - j;
    const round = Math.abs(f) < 0.22, dome = round ? Math.sqrt(1 - (f / 0.22) ** 2) : 0;
    const lap = clamp(g * 1.15), cup = round ? 0 : (Math.abs(f) - 0.22) / 0.28;
    const tone = 0.82 + h2(mod(i, n), mod(j, rows), round ? 21 : 22) * 0.26, stain = fbm(u, v, 5, 23, 4);
    let c = col(rgb(0x59616b), rgb(0xa9b2ba), clamp(0.25 + dome * 0.55 + lap * 0.22 - (round ? 0 : 0.18)));
    c = col(c, rgb(0x5d6a4c), clamp(stain * 1.2 - 0.12) * 0.5);
    const edge = g > 0.93 ? 0.55 : 1;
    return [...mul(c, tone * edge), 0.25 + dome * 0.55 + lap * 0.18 - (round ? 0 : cup * 0.10)];
  },
};
const BUMP = { grass: 2.2, dirt: 3.2, rock: 6, flagstone: 3.4, brick: 4.2, redbrick: 2.4, plate: 2.6, wood: 2.4, slate: 3.4, kawara: 5, marble: 0.8, plaster: 1.6, bark: 4, ash: 4 };

function surface(name, N = 512) {
  const f = S[name], c = new Float32Array(N * N * 3), h = new Float32Array(N * N);
  for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
    const p = f((x + 0.5) / N, (y + 0.5) / N), i = y * N + x;
    c[i * 3] = p[0]; c[i * 3 + 1] = p[1]; c[i * 3 + 2] = p[2]; h[i] = p[3];
  }
  const at = (x, y) => h[mod(y, N) * N + mod(x, N)];
  const px = new Uint8Array(N * N * 3), nm = new Uint8Array(N * N * 3), k = BUMP[name];
  for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
    const i = (y * N + x) * 3;
    let around = 0;
    for (const [dx, dy] of [[5, 0], [-5, 0], [0, 5], [0, -5], [10, 10], [-10, 10], [10, -10], [-10, -10]]) around += at(x + dx, y + dy);
    const ao = clamp(1 - (around / 8 - at(x, y)) * 1.1, 0.45, 1.12);
    for (let j = 0; j < 3; j++) px[i + j] = clamp(c[i + j] * ao) * 255;
    const nx = (at(x - 1, y) - at(x + 1, y)) * k, ny = (at(x, y + 1) - at(x, y - 1)) * k, l = Math.hypot(nx, ny, 1);
    nm[i] = (nx / l * 0.5 + 0.5) * 255; nm[i + 1] = (ny / l * 0.5 + 0.5) * 255; nm[i + 2] = (1 / l * 0.5 + 0.5) * 255;
  }
  png(name, N, N, px, 3); png(name + "_n", N, N, nm, 3);
}

// ---------- Ausgeschnittene Karten (Laub, Nadeln, Gras) ----------
function card(name, w, h, paint) {
  const px = new Float32Array(w * h * 4);
  const dot = (x, y, c, a = 1) => {
    x |= 0; y |= 0; if (x < 0 || y < 0 || x >= w || y >= h) return;
    const i = (y * w + x) * 4;
    for (let j = 0; j < 3; j++) px[i + j] = mix(px[i + 3] > 0 ? px[i + j] : c[j], c[j], a);
    px[i + 3] = Math.max(px[i + 3], a);
  };
  paint(dot, w, h);
  // Farbe über den Rand hinausziehen, sonst säumt es dunkel.
  let sr = 0, sg = 0, sb = 0, n = 0;
  for (let i = 0; i < px.length; i += 4) if (px[i + 3] > 0.5) { sr += px[i]; sg += px[i + 1]; sb += px[i + 2]; n++; }
  const out = new Uint8Array(w * h * 4);
  for (let i = 0; i < px.length; i += 4) {
    const on = px[i + 3] > 0;
    out[i] = clamp(on ? px[i] : sr / n) * 255; out[i + 1] = clamp(on ? px[i + 1] : sg / n) * 255;
    out[i + 2] = clamp(on ? px[i + 2] : sb / n) * 255; out[i + 3] = clamp(px[i + 3]) * 255;
  }
  png(name, w, h, out, 4);
}
function rnd(seed) { let s = seed; return () => { s = (Math.imul(s, 1664525) + 1013904223) >>> 0; return s / 4294967296; }; }
function leaf(dot, x, y, ang, len, wid, c0, c1) {
  const ca = Math.cos(ang), sa = Math.sin(ang);
  for (let t = 0; t <= 1; t += 0.5 / len) {
    const hw = wid * Math.sin(Math.PI * Math.pow(t, 0.75));
    for (let s = -hw; s <= hw; s += 0.5) {
      const k = clamp(0.5 + s / wid * 0.35 + t * 0.25 - (Math.abs(s) < 0.6 ? 0.18 : 0));
      dot(x + ca * t * len - sa * s, y + sa * t * len + ca * s, col(c0, c1, k));
    }
  }
}
const C = {
  leaves: () => card("leaves", 256, 256, (dot, w) => {
    const r = rnd(7);
    for (let i = 0; i < 230; i++) {
      const a = r() * 6.283, d = Math.sqrt(r()) * 104, k = i / 230;
      leaf(dot, w / 2 + Math.cos(a) * d, w / 2 + Math.sin(a) * d, a + (r() - 0.5) * 2.2, 17 + r() * 9, 5 + r() * 3,
        mul(rgb(0x2c4416), 0.55 + k * 0.6), mul(rgb(0x7f9a3c), 0.6 + k * 0.55 + r() * 0.12));
    }
  }),
  needles: () => card("needles", 256, 256, (dot, w, h) => {
    const r = rnd(11);
    for (let i = 0; i < 46; i++) {
      const k = i / 46, y = 24 + k * 214, side = i % 2 ? 1 : -1, len = 30 + k * 86;
      const x0 = w / 2, dy = 14 + r() * 26;
      for (let t = 0; t < 1; t += 0.018) {
        const x = x0 + side * len * t, yy = y - 18 + dy * t * t + t * 14;
        for (let j = 0; j < 3; j++) {
          const a = Math.PI / 2 + (r() - 0.5) * 1.5;
          const L = 8 + r() * 9, c = mul(col(rgb(0x16291c), rgb(0x4f6f42), clamp(t * 0.6 + r() * 0.5)), 0.7 + k * 0.4);
          for (let q = 0; q < L; q += 0.7) { dot(x + Math.cos(a) * q, yy + Math.sin(a) * q, c); dot(x + 1 + Math.cos(a) * q, yy + Math.sin(a) * q, c); }
        }
      }
    }
  }),
  tuft: () => card("tuft", 128, 128, (dot, w, h) => {
    const r = rnd(5);
    for (let i = 0; i < 46; i++) {
      const x0 = w / 2 + (r() - 0.5) * 70, lean = (x0 - w / 2) * 0.7 + (r() - 0.5) * 46, H = 50 + r() * 70, wd = 1.6 + r() * 1.7, b = 0.7 + r() * 0.5;
      for (let t = 0; t < 1; t += 0.004) {
        const x = x0 + lean * t * t, y = h - 1 - H * t, hw = wd * (1 - t * 0.85);
        const c = mul(col(rgb(0x2b4418), rgb(0x92a548), t), b);
        for (let s = -hw; s <= hw; s += 0.5) dot(x + s, y, c);
      }
    }
  }),
  bloom: () => card("bloom", 64, 64, (dot, w, h) => {
    const r = rnd(3);
    for (const [x, H] of [[20, 40], [36, 50], [48, 32]]) {
      for (let t = 0; t < 1; t += 0.01) { dot(32 + (x - 32) * t, h - 1 - H * t, rgb(0x4a6a28)); dot(33 + (x - 32) * t, h - 1 - H * t, rgb(0x3a5620)); }
      for (let k = 0; k < 6; k++) leaf(dot, x, h - 1 - H, k * 1.047 + r(), 7, 2.6, [0.86, 0.86, 0.9], [1, 1, 1]);
      for (let a = -2; a <= 2; a++) for (let b = -2; b <= 2; b++) if (a * a + b * b < 5) dot(x + a, h - 1 - H + b, rgb(0xe0b040));
    }
  }),
  // Rote Spinnenlilie: die Blume der Totenwelt
  lily: () => card("lily", 128, 128, (dot, w, h) => {
    const r = rnd(11);
    for (const [cx, H, s] of [[44, 78, 1], [86, 92, 0.86]]) {
      const y0 = h - 1 - H;
      for (let t = 0; t < 1; t += 0.006) for (let k = -1; k <= 1; k++) dot(64 + (cx - 64) * t + k, h - 1 - H * t, col(rgb(0x2c4a26), rgb(0x5c7c3c), t));
      // Staubfäden: lang, dünn, nach oben gebogen
      for (let i = 0; i < 16; i++) {
        const a = Math.PI * (i / 15) * 1.24 - 0.38, L = 30 * s * (0.85 + r() * 0.3);
        for (let t = 0; t < 1; t += 0.02) dot(cx + Math.cos(a) * L * t, y0 - Math.sin(a) * L * t * 0.75 - t * t * 11 * s, col(rgb(0xb81818), rgb(0xff8a70), t), 0.9);
        const ex = cx + Math.cos(a) * L, ey = y0 - Math.sin(a) * L * 0.75 - 11 * s; for (let k = 0; k < 4; k++) dot(ex + (k & 1), ey + (k >> 1), rgb(0xffd080));
      }
      // Blütenblätter: schmal, zurückgerollt
      for (let i = 0; i < 11; i++) {
        const a = Math.PI * 2 * i / 11 + r() * 0.3, L = 20 * s;
        for (let t = 0; t < 1; t += 0.02) {
          const wd = 2.5 * s * Math.sin(Math.PI * Math.min(1, t + 0.12)), x = cx + Math.cos(a) * L * Math.sin(t * 2.2), y = y0 - Math.sin(a) * L * 0.62 * Math.sin(t * 2.2) + t * t * 7 * s;
          for (let k = -wd; k <= wd; k += 0.6) dot(x - Math.sin(a) * k, y - Math.cos(a) * k * 0.7, mul(col(rgb(0x9c0f18), rgb(0xf23a34), t * 0.7 + (k > 0 ? 0.25 : 0)), 1));
        }
      }
    }
  }),
  // Spinnennetz: Speichen und durchhängende Fäden, unregelmäßig
  web: () => card("web", 256, 256, (dot, w, h) => {
    const r = rnd(17), n = 13, ang = [], c = w / 2; for (let i = 0; i < n; i++) ang.push(Math.PI * 2 * (i + (r() - 0.5) * 0.5) / n);
    const line = (x0, y0, x1, y1, a, sag = 0) => { const L = Math.hypot(x1 - x0, y1 - y0); for (let t = 0; t <= 1; t += 0.5 / Math.max(L, 1)) { const s = 1 - sag * 4 * t * (1 - t), x = c + (x0 + (x1 - x0) * t) * s, y = c + (y0 + (y1 - y0) * t) * s; dot(x, y, [1, 1, 1], a); } };
    for (const a of ang) line(0, 0, Math.cos(a) * 124, Math.sin(a) * 124, 0.75);
    for (let k = 1; k < 12; k++) for (let i = 0; i < n; i++) {
      if (k > 6 && r() < 0.24) continue; const a = ang[i], b = ang[(i + 1) % n], R = 5 + k * k * 0.42 + k * 5.2; if (R > 122) continue;
      const R2 = R + (r() - 0.5) * 3; line(Math.cos(a) * R, Math.sin(a) * R, Math.cos(b) * R2, Math.sin(b) * R2, 0.62, 0.13);
      if (r() < 0.3) for (let q = 0; q < 9; q++) dot(c + Math.cos(a) * R + q % 3 - 1, c + Math.sin(a) * R + (q / 3 | 0) - 1, [1, 1, 1], 0.9);
    }
  }),
  // Zauberzettel: gelbliches Papier, rote Zeichen, schwarzer Stempelrand
  charm: () => card("charm", 64, 152, (dot, w, h) => {
    const r = rnd(23), red = rgb(0xb01818), ink = rgb(0x1c1418);
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { if (y > h - 5 - ((x * 7) % 5) * (x % 11 < 4 ? 1.4 : 0.3)) continue; dot(x, y, mul(col(rgb(0xe8dcb0), rgb(0xc9b27c), clamp(y / h * 0.8 + r() * 0.12)), 1)); }
    const st = (x0, y0, x1, y1, wd, c) => { for (let t = 0; t <= 1; t += 0.01) { const q = wd * (0.7 + 0.5 * Math.sin(t * 3)); for (let a = -q; a <= q; a += 0.7) for (let b = -q; b <= q; b += 0.7) if (a * a + b * b <= q * q) dot(x0 + (x1 - x0) * t + a, y0 + (y1 - y0) * t + b, c); } };
    st(5, 5, 59, 5, 1, red); st(5, 5, 5, 138, 1, red); st(59, 5, 59, 138, 1, red);
    st(16, 20, 48, 18, 2.6, ink); st(32, 10, 31, 34, 2.8, ink); st(30, 28, 15, 44, 2.4, ink); st(33, 28, 50, 43, 2.8, ink);
    st(18, 54, 46, 53, 2.2, red); st(18, 54, 18, 76, 2.2, red); st(46, 53, 46, 76, 2.2, red); st(18, 65, 46, 64, 1.8, red); st(18, 76, 46, 76, 2.2, red);
    st(32, 84, 32, 126, 2.8, ink); st(16, 96, 48, 94, 2.4, ink); st(20, 112, 44, 111, 2.2, ink); st(14, 127, 50, 126, 2.6, ink);
  }),
};

const want = process.argv.slice(2);
for (const n of Object.keys(S)) if (!want.length || want.includes(n)) surface(n);
for (const n of Object.keys(C)) if (!want.length || want.includes(n)) C[n]();
