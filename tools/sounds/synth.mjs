// Klangbaukasten: kleine Bausteine (Rauschen, Filter, schwingende Körper, Saiten,
// Hall), aus denen sounds.mjs die Angriffsgeräusche schichtet. Alles mono, 44,1 kHz.
import fs from 'node:fs';
export const SR = 44100, TAU = Math.PI * 2;
export const buf = s => new Float32Array(Math.ceil(s * SR));
export const clamp = (x, a = 0, b = 1) => Math.min(Math.max(x, a), b);
export const lerp = (a, b, t) => a + (b - a) * t;
export const glide = (a, b, t) => a * Math.pow(b / a, clamp(t));      // gleichmäßig in Tonschritten
export const bell = (t, peak = 0.5) => t <= 0 || t >= 1 ? 0 : t < peak ? Math.sin(t / peak * Math.PI / 2) ** 2 : Math.cos((t - peak) / (1 - peak) * Math.PI / 2) ** 2;
let seed = 1;
export const reseed = n => { seed = (n * 2654435761) >>> 0 || 1; };
export const rnd = () => { seed |= 0; seed = seed + 0x6D2B79F5 | 0; let t = Math.imul(seed ^ seed >>> 15, 1 | seed); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
export const ran = (a, b) => a + (b - a) * rnd();

/** Füllt s Sekunden mit f(t, i) */
export function gen(s, f) { const o = buf(s); for (let i = 0; i < o.length; i++) o[i] = f(i / SR, i); return o; }
export const noise = s => gen(s, () => rnd() * 2 - 1);
/** Zustandsfilter; fc Zahl oder f(t), q Güte, mode lp|bp|hp */
export function filt(x, mode, fc, q = 0.7) {
  const o = new Float32Array(x.length); let a = 0, b = 0; const k = 1 / q; let g = 0, d = 0;
  for (let i = 0; i < x.length; i++) {
    if (typeof fc === 'function' ? i % 8 === 0 : i === 0) { const f = clamp(typeof fc === 'function' ? fc(i / SR) : fc, 15, SR * 0.46); g = Math.tan(Math.PI * f / SR); d = 1 / (1 + g * (g + k)); }
    const v3 = x[i] - b, v1 = d * (a + g * v3), v2 = b + g * v1; a = 2 * v1 - a; b = 2 * v2 - b;
    o[i] = mode === 'lp' ? v2 : mode === 'bp' ? v1 * k : x[i] - k * v1 - v2;
  }
  return o;
}
export function env(x, f) { for (let i = 0; i < x.length; i++) x[i] *= f(i / SR); return x; }
export const decay = (tau, attack = 0.001) => t => Math.min(t / attack, 1) * Math.exp(-t / tau);
export function mix(s, ...parts) {   // [klang, lautstärke, beginn]
  const o = buf(s); for (const [x, g = 1, at = 0] of parts) { const k = Math.round(at * SR), end = Math.min(x.length, o.length - k), soft = Math.min(Math.round(0.03 * SR), Math.floor(end * 0.3)); for (let i = 0; i < end; i++) if (i + k >= 0) o[i + k] += x[i] * g * Math.min((end - i) / soft, 1); } return o;   // jede Schicht läuft weich aus
}
export const drive = (x, g) => { const n = Math.tanh(g); for (let i = 0; i < x.length; i++) x[i] = Math.tanh(x[i] * g) / n; return x; };
/** Ton mit gleitender Höhe f(t); shape sin | saw | pulse */
export function osc(s, f, shape = 'sin', det = 0) {
  let p = rnd(); return gen(s, t => { p += (typeof f === 'function' ? f(t) : f) * (1 + det) / SR; const q = p - Math.floor(p); return shape === 'sin' ? Math.sin(q * TAU) : shape === 'saw' ? 2 * q - 1 : q < 0.35 ? 1 : -1; });
}
/** Schwingender Körper: Teiltöne [Hertz, Abklingzeit, Stärke] */
export function modal(s, parts, attack = 0.0006) {
  const o = buf(s); for (const [f, tau, g] of parts) { const w = TAU * f / SR, ph = rnd() * TAU; for (let i = 0; i < o.length; i++) { const t = i / SR; const e = Math.exp(-t / tau); if (e < 1e-4) break; o[i] += Math.sin(w * i + ph) * e * g * Math.min(t / attack, 1); } } return o;
}
/** Gezupfte Saite (Karplus-Strong) */
export function pluck(s, f, damp = 0.996, bright = 0.6) {
  const n = Math.round(SR / f), d = new Float32Array(n); let lp = 0; for (let i = 0; i < n; i++) { lp += bright * ((rnd() * 2 - 1) - lp); d[i] = lp; }
  const o = buf(s); let j = 0; for (let i = 0; i < o.length; i++) { const k = (j + 1) % n; o[i] = d[j]; d[j] = (d[j] * 0.5 + d[k] * 0.5) * damp; j = k; } return o;
}
/** Hall: acht verkoppelte Verzögerungen; size Raumgröße, tail Nachklang in Sekunden, wet Anteil */
export function hall(x, { size = 1, tail = 1.2, wet = 0.25, dark = 0.45, pre = 0.012 } = {}) {
  const L = [1123, 1327, 1559, 1801, 2053, 2287, 2539, 2767].map(v => Math.round(v * size)), D = L.map(n => new Float32Array(n)), P = L.map(() => 0), S = L.map(() => 0), G = L.map(n => Math.pow(10, -3 * n / SR / tail));
  const o = new Float32Array(x.length + Math.ceil(tail * 0.8 * SR)), k = Math.round(pre * SR);
  for (let i = 0; i < o.length; i++) {
    const inp = i - k >= 0 && i - k < x.length ? x[i - k] : 0; let sum = 0; const v = [];
    for (let j = 0; j < 8; j++) { S[j] += (1 - dark) * (D[j][P[j]] - S[j]); v[j] = S[j] * G[j]; sum += v[j]; }
    let out = 0; for (let j = 0; j < 8; j++) { D[j][P[j]] = v[j] - sum * 0.25 + inp * 0.35; P[j] = (P[j] + 1) % L[j]; out += v[j] * (j & 1 ? -1 : 1); }
    o[i] = (i < x.length ? x[i] : 0) + out * wet;
  }
  return o;
}
/** Wahrgenommene Lautheit: lauteste 60 ms, Bässe abgeschwächt */
export function loud(x) { const y = filt(x, 'hp', 140, 0.6), n = Math.round(0.06 * SR); let s = 0, m = 0; for (let i = 0; i < y.length; i++) { s += y[i] * y[i]; if (i >= n) s -= y[i - n] * y[i - n]; m = Math.max(m, s / n); } return 20 * Math.log10(Math.sqrt(m) + 1e-9); }
/** Auf Ziellautheit bringen, Spitzen weich begrenzen, Rand ausblenden, Stille am Ende abschneiden */
export function master(x, level) {
  let end = x.length; const g = Math.pow(10, (level - loud(x)) / 20); for (let i = 0; i < x.length; i++) { const v = x[i] * g; x[i] = Math.abs(v) < 0.7 ? v : Math.sign(v) * (0.7 + 0.27 * Math.tanh((Math.abs(v) - 0.7) / 0.27)); }
  while (end > SR * 0.05 && Math.abs(x[end - 1]) < 0.0012) end--; const o = x.slice(0, end), f = Math.min(Math.round(0.02 * SR), end); for (let i = 0; i < f; i++) o[end - 1 - i] *= i / f; for (let i = 0; i < 24; i++) o[i] *= i / 24; return o;
}
export function writeWav(file, x) {
  const b = Buffer.alloc(44 + x.length * 2); b.write('RIFF', 0); b.writeUInt32LE(36 + x.length * 2, 4); b.write('WAVEfmt ', 8); b.writeUInt32LE(16, 16); b.writeUInt16LE(1, 20); b.writeUInt16LE(1, 22); b.writeUInt32LE(SR, 24); b.writeUInt32LE(SR * 2, 28); b.writeUInt16LE(2, 32); b.writeUInt16LE(16, 34); b.write('data', 36); b.writeUInt32LE(x.length * 2, 40);
  for (let i = 0; i < x.length; i++) b.writeInt16LE(Math.round(clamp(x[i] + (Math.random() - Math.random()) / 65536, -1, 1) * 32600), 44 + i * 2); fs.writeFileSync(file, b);
}
