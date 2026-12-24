// Backt die Angriffsgeräusche nach assets/sfx_own/ (eigene Werke, CC0).
//   node tools/sounds/bake.mjs [name ...]      (ohne Namen: alle)
//   node tools/sounds/bake.mjs --sheet bild.png name ...   zeigt Spektrogramme zum Prüfen
// SFXOUT=<ordner>: Probelauf, schreibt nur dorthin.
// Mehrere Fassungen eines Klangs heißen name_1, name_2 …; das Spiel wechselt ab.
import fs from 'node:fs'; import path from 'node:path'; import { fileURLToPath } from 'node:url';
import { SR, buf, gen, noise, filt, env, decay, mix, drive, osc, modal, pluck, hall, master, writeWav, reseed, rnd, ran, lerp, glide, bell, clamp, loud, TAU } from './synth.mjs';

// ---------- Schichten ----------
/** Luftzug: Rauschband, das hinauf- und wieder hinabfährt */
const swish = (s, lo, hi, q = 1.3, peak = 0.45, p = 1.5) => env(filt(noise(s), 'bp', t => glide(lo, hi, bell(t / s, peak)), q), t => bell(t / s, peak) ** p);
/** Dumpfer Schlag: fallender Sinus */
const thump = (s, f0, f1, tau, fall = 0.03) => env(osc(s, t => f1 + (f0 - f1) * Math.exp(-t / fall)), decay(tau));
const click = (hz, tau) => env(filt(noise(0.06), 'hp', hz), decay(tau, 0.0002));
/** Klingenstahl */
const steel = (s, k = 1, g = 1) => modal(s, [[2180, 0.34, 0.5], [3390, 0.26, 0.8], [3422, 0.24, 0.6], [5240, 0.20, 0.7], [7610, 0.13, 0.5], [9870, 0.09, 0.4], [12300, 0.06, 0.25]].map(([f, t, a]) => [f * k * ran(0.985, 1.015), t * g, a]));
/** Blech und Bolzen */
const clank = (k = 1, tau = 0.06) => mix(0.35, [modal(0.35, [[410, tau * 1.3, 0.9], [935, tau, 0.8], [1720, tau * 0.8, 0.7], [2640, tau * 0.6, 0.5], [4100, tau * 0.4, 0.4]].map(([f, t, a]) => [f * k * ran(0.96, 1.04), t, a]))], [click(1800, 0.004), 0.7]);
/** Große Trommel (O-daiko) */
const taiko = (f = 58, tau = 0.32) => mix(1.4, [env(osc(1.4, t => f * (1 + 0.85 * Math.exp(-t / 0.022))), decay(tau))], [env(osc(0.7, t => f * 1.62 * (1 + 0.5 * Math.exp(-t / 0.018))), decay(tau * 0.42)), 0.5], [env(osc(0.5, f * 2.41), decay(tau * 0.24)), 0.3], [env(filt(noise(0.12), 'bp', 720, 0.8), decay(0.012)), 1.5], [env(filt(noise(0.5), 'lp', 260), decay(0.09)), 0.9]);
/** Schlaghölzer (Hyoshigi) */
const wood = (k = 1) => mix(0.3, [modal(0.3, [[1060 * k, 0.040, 1], [2390 * k, 0.030, 0.8], [3920 * k, 0.018, 0.5], [6100 * k, 0.010, 0.3]])], [click(3000, 0.002), 0.6]);
/** Tempelgong: hohe Teiltöne blühen später auf */
const gong = (s, f) => { const o = buf(s); for (let k = 0; k < 26; k++) { const r = 1 + k * 0.53 + ran(-0.12, 0.12), hz = f * r, tau = s * 0.42 / (1 + k * 0.10), up = 0.004 + k * 0.012, g = 1 / (1 + k * 0.28), ph = rnd() * TAU, beat = ran(0.3, 1.7); for (let i = 0; i < o.length; i++) { const t = i / SR; o[i] += Math.sin(TAU * hz * t + ph) * Math.exp(-t / tau) * (1 - Math.exp(-t / up)) * g * (0.8 + 0.2 * Math.sin(TAU * beat * t)); } } return o; };
/** Glocke in reiner Stimmung */
const chime = (s, f, tau) => modal(s, [[f, tau, 1], [f * 2.01, tau * 0.7, 0.45], [f * 2.76, tau * 0.5, 0.35], [f * 5.40, tau * 0.25, 0.22]], 0.002);
/** Knistern, Trümmer: Körner mit zufälligem Abstand */
const grains = (s, n, make, shape = t => 1 - t) => { const o = []; for (let i = 0; i < n; i++) { const at = rnd() ** 1.6 * s * 0.9; o.push([make(), ran(0.3, 1) * shape(at / s), at]); } return mix(s, ...o); };
/** Explosion: Knall, wandernder Tiefpass, Tiefbass, Trümmer */
function blast(s, { sub = 62, open = 7000, close = 160, body = 0.18, debris = 24, grit = 2.2 } = {}) {
  const n = env(filt(noise(s), 'lp', t => Math.max(close, open * Math.exp(-t / (s * 0.055))), 0.8), t => Math.min(t / 0.002, 1) * (Math.exp(-t / (s * body)) + 0.18 * Math.exp(-t / (s * 0.42))));
  const roll = filt(noise(s), 'lp', 7, 0.7); let m = 0; for (const v of roll) m = Math.max(m, Math.abs(v)); for (let i = 0; i < n.length; i++) n[i] *= 0.75 + 0.55 * roll[i] / m;
  const x = mix(s, [n, 1.5], [env(osc(s, t => sub * 0.45 + sub * 1.5 * Math.exp(-t / 0.05)), decay(s * 0.20)), 1.0], [click(900, 0.007), 1.1], [grains(s, debris, () => env(filt(noise(0.05), 'bp', ran(700, 3600), 2), decay(ran(0.004, 0.016)))), 0.35]);
  return drive(x, grit);
}
/** Stimme aus Sägezahn durch Vokalfilter */
const choir = (s, notes, vowel = [430, 980, 2400], rise = 0.5) => { const src = mix(s, ...notes.flatMap(f => [-0.006, 0.0, 0.007].map(d => [osc(s, t => f * (1 + 0.006 * Math.sin(TAU * 5.1 * t + d * 900)), 'saw', d), 0.2]))); return env(mix(s, ...vowel.map((v, i) => [filt(src, 'bp', v, 7 - i), [1, 0.6, 0.25][i]])), t => bell(t / s, rise)); };
/** Bambusflöte mit Atemgeräusch, Tonhöhe schleift */
const flute = (s, f, bend) => { const p = t => f * Math.pow(2, bend(t / s) / 12) * (1 + 0.012 * Math.sin(TAU * 5.4 * t) * clamp(t * 3)); return env(mix(s, [osc(s, p), 1], [osc(s, t => p(t) * 2), 0.32], [osc(s, t => p(t) * 3), 0.16], [filt(noise(s), 'bp', p, 9), 1.4], [filt(noise(s), 'hp', 3500), 0.06]), t => bell(t / s, 0.3) ** 0.8); };
const servoTone = (s, a, b) => env(mix(s, [filt(osc(s, t => glide(a, b, t / s), 'saw'), 'bp', t => glide(a, b, t / s) * 3, 2), 1], [osc(s, t => glide(a, b, t / s) * 7.1), 0.12], [filt(noise(s), 'bp', 2600, 3), 0.25]), t => bell(t / s, 0.25) ** 0.5);
const flame = (s, lo, hi, peak = 0.3) => { const n = filt(noise(s), 'lp', t => glide(lo, hi, bell(t / s, peak)), 0.8), am = filt(noise(s), 'lp', 34, 0.7); let m = 0; for (const v of am) m = Math.max(m, Math.abs(v)); for (let i = 0; i < n.length; i++) { const t = i / SR; n[i] *= bell(t / s, peak) * (0.55 + 0.9 * Math.abs(am[i]) / m); } return mix(s, [n, 1.6], [grains(s, 30, () => click(1500, ran(0.001, 0.005)), t => bell(t, peak)), 0.5]); };

// ---------- Klänge: [Lautheit in dB, Fassungen, Bauplan(k)] ----------
const S = {
  // --- Katana ---
  katana_swing: [-20, 4, k => hall(mix(0.34, [swish(0.24 + k * 0.012, 520, 3400 + k * 260, 1.4), 1.4], [swish(0.19, 2600, 8200, 1.1, 0.5, 2), 0.5], [env(steel(0.3, 1.02 + k * 0.02, 0.8), t => bell(t / 0.24)), 0.06]), { wet: 0.12, tail: 0.5 })],
  katana_cut: [-15, 4, k => hall(mix(0.7, [swish(0.09, 1500, 6200, 1.0, 0.7), 0.9], [click(2400, 0.005), 1.0, 0.055], [env(filt(noise(0.14), 'bp', t => glide(3600, 700, t / 0.12), 1.2), decay(0.032)), 1.9, 0.055], [thump(0.24, 210, 62, 0.055), 1.0, 0.055], [grains(0.12, 14, () => env(filt(noise(0.02), 'bp', ran(300, 900), 3), decay(0.006))), 0.8, 0.07], [steel(0.6, 1 + k * 0.03), 0.13, 0.055]), { wet: 0.16, tail: 0.7 })],
  katana_heavy: [-12, 2, k => hall(mix(1.5, [swish(0.16, 380, 5200, 1.1, 0.75), 1.2], [click(1600, 0.008), 1.3, 0.12], [env(filt(noise(0.3), 'bp', t => glide(4200, 420, t / 0.26), 1.0), decay(0.06)), 2.0, 0.12], [thump(0.9, 150, 38, 0.22, 0.05), 1.3, 0.12], [steel(1.4, 0.92 + k * 0.05, 2.4), 0.20, 0.12], [taiko(52, 0.26), 0.55, 0.12]), { wet: 0.28, tail: 1.5, size: 1.2 })],
  katana_draw: [-19, 1, () => hall(mix(1.1, [env(filt(gen(0.26, t => (rnd() * 2 - 1) * (0.35 + 0.65 * Math.abs(Math.sin(TAU * lerp(90, 260, t / 0.26) * t)))), 'bp', t => glide(2600, 7200, t / 0.26), 1.6), t => bell(t / 0.26, 0.8)), 1.3], [steel(0.9, 1.06, 2.0), 0.24, 0.22]), { wet: 0.25, tail: 1.1 })],
  katana_sheath: [-20, 1, () => hall(mix(1.0, [env(filt(noise(0.17), 'bp', t => glide(5200, 2600, t / 0.17), 2), t => bell(t / 0.17, 0.7)), 0.5], [modal(0.7, [[3180, 0.16, 1], [5260, 0.13, 0.8], [7900, 0.08, 0.5], [10150, 0.05, 0.3]]), 0.5, 0.17], [wood(0.5), 0.5, 0.168]), { wet: 0.34, tail: 1.4, size: 1.2 })],
  katana_spin: [-18, 1, () => mix(1.15, ...[0, 0.17, 0.32, 0.455, 0.58, 0.70, 0.82, 0.94].map((at, i) => [mix(0.24, [swish(0.20, 480, 3000 + i * 260, 1.3), 1.3], [swish(0.15, 3000, 8500, 1.1, 0.5, 2), 0.4]), 0.7 + 0.04 * i, at]))],
  focus: [-21, 1, () => mix(1.1, [env(filt(mix(1.0, [osc(1.0, 55, 'saw'), 0.5], [osc(1.0, 82.6, 'saw'), 0.4], [osc(1.0, 110.4, 'saw'), 0.3]), 'lp', t => glide(140, 1500, t), 1.2), t => clamp(t / 0.7) ** 1.5 * (t > 0.93 ? clamp((1 - t) / 0.07) : 1)), 1.0], [taiko(46, 0.14), 0.6, 0.02], [taiko(46, 0.16), 0.8, 0.40], [swish(0.9, 900, 5200, 2.2, 0.9, 2), 0.35])],
  // --- Treffer ---
  hit: [-15, 3, k => mix(0.4, [thump(0.3, 240 - k * 18, 58, 0.060), 1.2], [env(filt(noise(0.16), 'lp', 1500 + k * 200), decay(0.028)), 1.6], [click(1500, 0.004), 0.8], [env(filt(noise(0.1), 'bp', 420, 2), decay(0.03)), 0.9])],
  hit_heavy: [-12, 2, k => hall(drive(mix(1.0, [taiko(50 + k * 5, 0.22), 1.0], [env(filt(noise(0.3), 'lp', t => glide(5000, 400, t / 0.15)), decay(0.05)), 1.5], [click(1100, 0.008), 1.0], [thump(0.5, 130, 36, 0.14), 0.8]), 1.6), { wet: 0.2, tail: 1.0 })],
  claw: [-16, 3, k => mix(0.45, ...[0, 0.030, 0.062].map((at, i) => [mix(0.3, [swish(0.10, 800, 4200 + 500 * i, 1.2, 0.6), 1.1], [env(filt(gen(0.12, t => (rnd() * 2 - 1) * (Math.sin(TAU * (130 + k * 14) * t) > -0.2 ? 1 : 0.15)), 'bp', t => glide(3400, 1300, t / 0.12), 1.3), decay(0.035)), 1.3, 0.045]), 1 - i * 0.12, at]), [thump(0.2, 170, 60, 0.05), 0.8, 0.06])],
  bite: [-15, 1, () => mix(0.45, [wood(0.55), 0.7], [wood(0.62), 0.6, 0.018], [grains(0.2, 26, () => env(filt(noise(0.02), 'bp', ran(500, 2600), 3), decay(0.004))), 1.4, 0.02], [thump(0.25, 190, 55, 0.05), 1.1])],
  block: [-16, 1, () => hall(mix(0.7, [clank(1.3, 0.12), 1], [steel(0.6, 0.8), 0.15], [thump(0.2, 180, 80, 0.04), 0.7]), { wet: 0.2, tail: 0.8 })],
  stomp: [-13, 2, k => hall(drive(mix(1.0, [thump(0.6, 120, 31 + k * 3, 0.16, 0.04), 1.4], [env(filt(noise(0.4), 'lp', 700), decay(0.06)), 1.6], [grains(0.6, 26, () => env(filt(noise(0.03), 'bp', ran(400, 2400), 2), decay(0.006))), 0.5, 0.03]), 1.7), { wet: 0.14, tail: 0.8 })],
  // --- Finnis Maschinen ---
  servo: [-25, 2, k => mix(0.3, [servoTone(0.24, 150 + k * 30, 330 + k * 40), 1], [clank(2.2, 0.02), 0.25, 0.22])],
  gun_deploy: [-17, 1, () => hall(mix(0.85, [servoTone(0.42, 110, 420), 0.5], [clank(1.5, 0.03), 0.6, 0.08], [clank(1.2, 0.04), 0.7, 0.22], [clank(1.7, 0.03), 0.5, 0.30], [clank(0.75, 0.08), 1.2, 0.44], [thump(0.2, 150, 60, 0.05), 1.0, 0.44]), { wet: 0.12, tail: 0.5 })],
  gun_spin: [-20, 1, () => { const s = 0.5, f = t => glide(18, 92, t / 0.4); let p = 0; return env(mix(s, [filt(gen(s, t => { p += f(t) / SR; return (rnd() * 2 - 1) * (p % 1 < 0.3 ? 1 : 0.12); }), 'bp', t => glide(900, 2600, t / s), 1.4), 1.6], [osc(s, t => f(t) * 6.02), 0.5], [osc(s, t => f(t) * 12.1, 'saw'), 0.10]), t => clamp(t / 0.12) * clamp((s - t) / 0.06)); }],
  mgun: [-13, 5, k => drive(mix(0.24, [click(1500, 0.0045), 2.0], [env(filt(noise(0.2), 'lp', t => glide(5200 + k * 300, 520, t / 0.05)), decay(0.020)), 2.6], [thump(0.14, 215 + k * 8, 56, 0.026, 0.012), 1.7], [modal(0.08, [[1810, 0.014, 0.5], [2960, 0.010, 0.4], [4480, 0.007, 0.3]].map(([f, t, a]) => [f * ran(0.95, 1.05), t, a])), 0.35, 0.017], [env(filt(noise(0.24), 'bp', 620, 0.7), decay(0.060)), 0.35, 0.01]), 2.6)],
  gun_stop: [-21, 1, () => mix(1.2, [env(filt(gen(0.7, t => (rnd() * 2 - 1) * (Math.sin(TAU * (92 * t - 58 * t * t)) > 0.4 ? 1 : 0.1)), 'bp', t => glide(2400, 700, t / 0.7), 1.4), t => (1 - t / 0.7) ** 1.3), 1.0], [grains(1.0, 22, () => modal(0.12, [[ran(3900, 5200), 0.030, 1], [ran(6400, 8200), 0.018, 0.6], [ran(9000, 11500), 0.010, 0.3]])), 0.26, 0.05], [env(filt(noise(0.9), 'hp', 4200), t => bell(t / 0.9, 0.15)), 0.12])],
  rifle_ready: [-19, 1, () => mix(0.6, [servoTone(0.3, 180, 620), 0.6], [clank(1.4, 0.05), 0.9, 0.16], [clank(2.0, 0.03), 0.6, 0.30], [chime(0.25, 1320, 0.06), 0.25, 0.33])],
  rifle_charge: [-17, 1, () => { const s = 1.0; return env(mix(s, ...[-0.011, 0, 0.012].map(d => [filt(osc(s, t => glide(82, 660, (t / s) ** 1.4), 'saw', d), 'lp', t => glide(260, 7800, t / s), 2.2), 0.5]), [osc(s, t => glide(164, 1980, (t / s) ** 1.6)), 0.35], [filt(noise(s), 'bp', t => glide(1200, 9000, t / s), 4), 0.55]), t => clamp(t / s) ** 1.3 * (0.72 + 0.28 * Math.sin(TAU * (9 * t + 13 * t * t))) * clamp((s - t) / 0.02)); }],
  beam: [-11, 1, () => { const s = 1.15, on = t => t < 0.62 ? 1 : Math.exp(-(t - 0.62) / 0.12); const core = drive(mix(s, ...[-0.008, 0.0, 0.009].map(d => [osc(s, t => 78 * (t < 0.62 ? 1 : glide(1, 0.5, (t - 0.62) / 0.4)), 'saw', d), 0.6]), [osc(s, 156.7, 'saw'), 0.35], [osc(s, 39), 0.9]), 3.2); return hall(mix(s, [env(filt(core, 'lp', t => 900 + 5200 * Math.exp(-t / 0.08), 0.9), on), 0.9], [env(filt(noise(s), 'bp', t => 4200 + 900 * Math.sin(TAU * 31 * t), 1.1), t => on(t) * (0.6 + 0.4 * Math.sin(TAU * 62 * t))), 0.8], [env(osc(0.12, t => glide(7200, 240, t / 0.09)), decay(0.05)), 1.0], [click(700, 0.01), 1.3], [thump(0.6, 160, 40, 0.18), 1.0]), { wet: 0.28, tail: 1.3, size: 1.2 }); }],
  rocket: [-15, 3, k => mix(0.95, [env(filt(noise(0.95), 'bp', t => glide(420, 1900 - k * 150, bell(t / 0.95, 0.28)), 0.9), t => bell(t / 0.95, 0.12)), 2.0], [env(filt(noise(0.95), 'lp', 260), t => bell(t / 0.95, 0.10)), 1.3], [click(500, 0.02), 1.1], [thump(0.2, 140, 60, 0.05), 0.8], [grains(0.8, 40, () => click(1200, ran(0.001, 0.004)), t => bell(t, 0.2)), 0.35])],
  lock_on: [-23, 1, () => mix(0.5, ...[[0, 1480], [0.10, 1480], [0.21, 2217]].map(([at, f], i) => [env(mix(0.2, [osc(0.2, f), 1], [osc(0.2, f * 2), 0.25], [osc(0.2, f * 3.01), 0.08]), t => Math.min(t / 0.004, 1) * (t < (i === 2 ? 0.13 : 0.055) ? 1 : Math.exp(-(t - (i === 2 ? 0.13 : 0.055)) / 0.012))), 1, at]))],
  plasma: [-16, 1, () => { let on = 0; return hall(mix(0.85, [env(filt(gen(0.8, () => { if (rnd() < 0.004) on = ran(0.2, 1); on *= 0.996; return (rnd() * 2 - 1) * on; }), 'hp', 1400), t => clamp(t / 0.5) + 0.25), 2.2], [env(drive(mix(0.8, [osc(0.8, t => glide(100, 200, t / 0.8), 'saw'), 0.8], [osc(0.8, t => glide(151, 303, t / 0.8), 'saw'), 0.5]), 2.4), t => clamp(t / 0.7) * clamp((0.8 - t) / 0.05)), 0.4], [osc(0.8, t => glide(420, 1260, t / 0.8)), 0.10]), { wet: 0.2, tail: 0.7 }); }],
  spear_throw: [-15, 1, () => hall(mix(0.6, [swish(0.36, 260, 3800, 1.0, 0.35), 1.7], [env(osc(0.5, t => glide(1900, 260, t / 0.4)), decay(0.14, 0.01)), 0.25], [thump(0.2, 120, 50, 0.06), 0.8]), { wet: 0.2, tail: 0.7 })],
  repair: [-21, 1, () => hall(mix(1.3, ...[0, 0.11, 0.24].map((at, i) => [clank(1.6 + i * 0.3, 0.03), 0.45, at]), ...[659, 880, 1175, 1319].map((f, i) => [chime(0.9, f, 0.26), 0.42, 0.28 + i * 0.085]), [servoTone(0.3, 220, 520), 0.3]), { wet: 0.3, tail: 1.1 })],
  // --- Explosionen ---
  boom: [-13, 4, k => hall(blast(0.9 + k * 0.06, { sub: 70 - k * 4 }), { wet: 0.12, tail: 0.8 })],
  bigboom: [-10, 2, k => hall(blast(1.9, { sub: 54 - k * 4, open: 9000, close: 120, debris: 60, body: 0.16, grit: 2.8 }), { wet: 0.22, tail: 1.6, size: 1.3 })],
  nuke: [-8, 1, () => hall(mix(4.6, [blast(4.4, { sub: 44, open: 11000, close: 85, debris: 120, body: 0.15, grit: 3.2 }), 1], [blast(2.6, { sub: 38, open: 2600, close: 90, debris: 40 }), 0.6, 0.38], [env(filt(noise(4.4), 'lp', 130), t => bell(t / 4.4, 0.25)), 1.6]), { wet: 0.3, tail: 2.6, size: 1.6 })],
  whistle: [-20, 1, () => env(mix(0.95, [osc(0.95, t => glide(2100, 420, (t / 0.95) ** 1.3)), 0.6], [filt(noise(0.95), 'bp', t => glide(2100, 420, (t / 0.95) ** 1.3), 12), 1.8], [filt(noise(0.95), 'bp', t => glide(500, 1500, t), 1), 0.4]), t => clamp(t / 0.15) * (0.35 + 0.65 * t / 0.95) * clamp((0.95 - t) / 0.02))],
  eruption: [-11, 1, () => hall(mix(1.7, [blast(1.6, { sub: 50, open: 3600, close: 130, debris: 70 }), 1], [flame(1.5, 260, 2600, 0.2), 0.7, 0.05]), { wet: 0.18, tail: 1.2 })],
  meteor: [-15, 3, k => mix(0.75, [env(filt(noise(0.7), 'bp', t => glide(2600 - k * 300, 320, t / 0.6), 0.9), t => clamp(t / 0.3) * clamp((0.7 - t) / 0.06)), 1.9], [env(filt(noise(0.7), 'lp', 240), t => clamp(t / 0.5) * clamp((0.7 - t) / 0.06)), 1.6], [flame(0.7, 300, 1600, 0.7), 0.5])],
  // --- Bannzauber ---
  seal: [-21, 2, k => hall(mix(1.3, [env(filt(noise(0.42), 'bp', t => glide(700, 7600, t / 0.42), 3), t => (t / 0.42) ** 2.2), 0.9], ...[587, 622, 880, 1175].map((f, i) => [chime(1.0, f * (k ? 1.122 : 1), 0.34), 0.42, 0.30 + i * 0.055]), [taiko(62, 0.10), 0.3, 0.32]), { wet: 0.42, tail: 1.8, size: 1.3 })],
  charm: [-21, 3, k => mix(0.3, [swish(0.13, 1500, 6400 + k * 500, 2.0, 0.35), 1.4], [env(filt(gen(0.16, t => (rnd() * 2 - 1) * (Math.sin(TAU * 74 * t) > 0 ? 1 : 0.1)), 'bp', 3100, 1.4), decay(0.045)), 0.8, 0.02])],
  fire: [-15, 2, k => hall(mix(0.9, [flame(0.85, 240, 3000 - k * 400, 0.28), 1.4], [swish(0.5, 220, 1500, 0.9, 0.3), 1.0], [thump(0.3, 110, 48, 0.08), 0.7]), { wet: 0.12, tail: 0.7 })],
  fire_blast: [-11, 1, () => hall(mix(1.6, [blast(1.3, { sub: 60, open: 6500, close: 180, debris: 40 }), 1], [flame(1.4, 300, 3600, 0.16), 0.8]), { wet: 0.18, tail: 1.1 })],
  staff: [-16, 1, () => hall(mix(0.7, [swish(0.16, 420, 2200, 1.2, 0.7), 1.0], [wood(0.42), 1.0, 0.12], [thump(0.25, 190, 70, 0.05), 1.0, 0.12], ...[2650, 3340, 4210].map((f, i) => [modal(0.5, [[f, 0.10, 1], [f * 1.51, 0.06, 0.5]]), 0.14, 0.12 + i * 0.035])), { wet: 0.2, tail: 0.8 })],
  staff_slam: [-13, 1, () => hall(mix(1.4, [taiko(50, 0.28), 1.0], [wood(0.4), 0.8], ...[2650, 3340, 4210, 5100].map((f, i) => [modal(0.8, [[f, 0.18, 1], [f * 1.51, 0.10, 0.5]]), 0.12, 0.02 + i * 0.04]), [gong(1.3, 98), 0.18]), { wet: 0.35, tail: 1.8, size: 1.3 })],
  summon: [-13, 1, () => hall(mix(3.0, [gong(2.9, 65), 0.35], [choir(2.6, [98, 147, 196, 233]), 1.5, 0.1], [taiko(48, 0.3), 0.8], [swish(1.6, 200, 2400, 1.4, 0.85), 0.5]), { wet: 0.4, tail: 2.6, size: 1.5 })],
  heal: [-21, 1, () => hall(mix(1.9, ...[293.7, 392, 440, 523.3, 587.3, 784].map((f, i) => [env(pluck(1.3, f, 0.9965, 0.55), decay(0.6)), 0.8, i * 0.075]), ...[1175, 1568, 2349].map((f, i) => [chime(1.0, f, 0.4), 0.20, 0.34 + i * 0.11])), { wet: 0.42, tail: 2.0, size: 1.4 })],
  bolt: [-12, 2, k => { let on = 1; return hall(drive(mix(0.9, [click(900, 0.012), 1.6], [gen(0.6, t => { if (rnd() < 0.006) on = ran(0.3, 1); on *= 0.9945; return (rnd() * 2 - 1) * on * Math.exp(-t / 0.16); }), 1.6], [env(osc(0.5, t => 118 + k * 9, 'saw'), decay(0.10)), 0.5], [thump(0.5, 140, 42, 0.13), 1.0]), 2.0), { wet: 0.24, tail: 1.4, size: 1.3 }); }],
  // --- Yokai ---
  curse: [-17, 3, k => { const s = 0.6; let f = 600, g = 1500, a = 0, n = 0; const src = noise(s), v = gen(s, t => { if (t >= n) { f = ran(320, 900); g = ran(1100, 2700); a = ran(0.5, 1); n = t + ran(0.05, 0.10); } return a; }); const w = mix(s, [filt(src, 'bp', () => f, 7), 1.6], [filt(src, 'bp', () => g, 8), 1.0]); for (let i = 0; i < w.length; i++) w[i] *= v[i]; return hall(mix(s, [env(w, t => bell(t / s, 0.3)), 1.5], [env(drive(mix(s, [osc(s, t => glide(155 - k * 12, 92, t / s), 'saw'), 0.6], [osc(s, t => glide(163 - k * 12, 95, t / s), 'saw'), 0.6]), 2), t => bell(t / s, 0.2)), 0.22]), { wet: 0.4, tail: 1.4, size: 1.2 }); }],
  ghost: [-19, 2, k => hall(mix(1.3, [flute(1.25, k ? 392 : 466, t => k ? -3 * t + 1.4 * Math.sin(t * 5) : (t < 0.25 ? -1 + t * 4 : 0) - 4.5 * clamp((t - 0.55) / 0.45)), 0.5], [env(filt(noise(1.2), 'bp', t => 700 + 420 * Math.sin(TAU * 0.9 * t), 5), t => bell(t / 1.2)), 0.8]), { wet: 0.55, tail: 2.4, size: 1.5 })],
  threads: [-18, 1, () => hall(mix(1.2, ...Array.from({ length: 12 }, (_, i) => [env(pluck(0.8, [587, 622, 880, 932, 1175, 1245][i % 6] * (i > 5 ? 1.498 : 1) * ran(0.99, 1.01), 0.993, 0.9), decay(0.22)), 0.8, i * 0.032 + ran(0, 0.012)]), [swish(0.4, 2000, 7800, 3, 0.4), 0.6]), { wet: 0.4, tail: 1.6, size: 1.2 })],
  bones: [-17, 1, () => hall(mix(0.9, ...Array.from({ length: 16 }, () => [wood(ran(0.7, 1.5)), ran(0.3, 1), rnd() ** 0.8 * 0.55]), [env(filt(noise(0.7), 'lp', 420), t => bell(t / 0.7, 0.3)), 1.1]), { wet: 0.28, tail: 1.2 })],
  stone_rise: [-13, 1, () => { const am = 27; return hall(mix(1.5, [env(filt(gen(1.4, t => (rnd() * 2 - 1) * (0.35 + 0.65 * Math.abs(Math.sin(TAU * am * t + 2 * Math.sin(t * 9))))), 'lp', t => 420 + 700 * bell(t / 1.4)), t => bell(t / 1.4, 0.35) ** 0.6), 2.0], [env(osc(1.4, t => 38 + 5 * Math.sin(t * 13)), t => bell(t / 1.4, 0.4)), 0.8], [grains(1.4, 60, () => env(filt(noise(0.04), 'bp', ran(500, 2600), 2), decay(0.008)), t => bell(t, 0.4)), 0.6]), { wet: 0.2, tail: 1.2 }); }],
  wave: [-15, 1, () => hall(mix(1.7, [env(filt(noise(1.65), 'lp', t => glide(260, 3400, bell(t / 1.65, 0.55)), 0.7), t => bell(t / 1.65, 0.5)), 2.0], [env(filt(noise(1.65), 'hp', 3000), t => bell(t / 1.65, 0.68) ** 2), 0.5], [env(filt(noise(1.65), 'lp', 150), t => bell(t / 1.65, 0.45)), 1.6]), { wet: 0.14, tail: 0.9 })],
  splash: [-15, 2, () => mix(0.8, [env(filt(noise(0.6), 'bp', t => glide(3200, 800, t / 0.4), 0.7), decay(0.10, 0.004)), 2.0], [thump(0.2, 130, 60, 0.05), 0.7], [grains(0.75, 26, () => { const f = ran(600, 1900); return env(osc(0.05, t => f * (1 + t * 22)), decay(0.013)); }), 0.4])],
  splat: [-15, 3, k => mix(0.45, [env(filt(noise(0.3), 'lp', t => glide(2200, 260, t / 0.14), 1.6), decay(0.045)), 2.0], [env(osc(0.2, t => glide(330 - k * 30, 90, t / 0.12)), decay(0.05)), 0.9], [grains(0.4, 14, () => { const f = ran(240, 700); return env(osc(0.06, t => f * (1 + t * 14)), decay(0.016)); }), 0.7, 0.03])],
  sizzle: [-20, 1, () => mix(0.9, [env(filt(noise(0.9), 'hp', 3600), t => bell(t / 0.9, 0.12)), 0.9], [grains(0.85, 90, () => click(2600, ran(0.0006, 0.003))), 0.7], [env(filt(noise(0.9), 'bp', 900, 1), t => bell(t / 0.9, 0.1)), 0.4])],
  coin_hit: [-17, 4, k => mix(0.5, [modal(0.45, [[2790 * (1 + k * 0.05), 0.11, 1], [4310 * (1 + k * 0.05), 0.09, 0.8], [6640 * (1 + k * 0.05), 0.06, 0.5], [9100, 0.03, 0.3]]), 0.5], [click(2500, 0.002), 0.5], [thump(0.1, 260, 110, 0.02), 0.5])],
  // --- Geschichte und Rätsel ---
  // Miras Lied: Spieldose über einer leisen Koto
  lullaby: [-22, 1, () => { const T = 0.70, f = m => 440 * 2 ** ((m - 69) / 12); let at = 0.05; const o = []; for (const [m, d] of [[76, 1], [81, 1], [83, 0.5], [84, 0.5], [83, 1], [81, 1], [77, 1], [76, 2], [76, 1], [81, 1], [83, 0.5], [84, 0.5], [88, 1], [83, 1], [84, 0.5], [83, 0.5], [81, 3]]) { o.push([chime(1.9, f(m), 0.55), 0.8, at], [pluck(1.4, f(m - 12), 0.996, 0.4), 0.18, at + 0.012]); at += d * T; } [57, 65, 57, 64, 57].forEach((m, i) => o.push([pluck(2.4, f(m), 0.9975, 0.35), 0.30, 0.05 + i * 4 * T * 0.82])); return hall(mix(at + 1.0, ...o), { wet: 0.42, tail: 2.2, size: 1.5 }); }],
  wind: [-27, 1, () => { const s = 6; return env(mix(s, [filt(noise(s), 'bp', t => 420 + 260 * Math.sin(t * 1.1) + 140 * Math.sin(t * 2.7 + 1), 2.4), 1.4], [filt(noise(s), 'bp', t => 1150 + 420 * Math.sin(t * 0.8 + 2), 7), 0.35], [filt(noise(s), 'lp', 240), 0.6]), t => bell(t / s, 0.45) ** 0.7); }],
  valve: [-17, 1, () => hall(mix(1.3, ...[0, 0.16, 0.31].map((at, i) => [env(filt(gen(0.16, t => (rnd() * 2 - 1) * (Math.sin(TAU * (64 + i * 9) * t) > 0.1 ? 1 : 0.1)), 'bp', 1300 + i * 260, 3), t => bell(t / 0.16)), 1.1, at]), [clank(0.7, 0.12), 0.9, 0.46], [env(filt(noise(0.8), 'hp', 2600), t => bell(t / 0.8, 0.1)), 0.35, 0.5]), { wet: 0.25, tail: 1.1 })],
  sluice: [-19, 1, () => hall(mix(1.9, [env(filt(noise(1.8), 'lp', t => glide(1900, 260, t / 1.6), 0.9), t => bell(t / 1.8, 0.15)), 1.5], ...Array.from({ length: 14 }, () => [env(osc(0.12, t => glide(ran(180, 420), ran(500, 900), t / 0.1)), decay(0.035, 0.008)), ran(0.2, 0.6), rnd() * 1.6])), { wet: 0.2, tail: 1.0 })],
  gate: [-13, 1, () => hall(mix(1.6, ...Array.from({ length: 9 }, (_, i) => [clank(0.9 + 0.1 * (i % 3), 0.03), 0.45, i * 0.085]), [env(filt(noise(0.9), 'lp', 420), t => bell(t / 0.9, 0.6)), 1.1], [thump(0.6, 110, 34, 0.18, 0.04), 1.4, 0.84], [clank(0.5, 0.16), 1.0, 0.84]), { wet: 0.3, tail: 1.5, size: 1.2 })],
  caught: [-15, 1, () => hall(mix(1.0, [chime(0.8, 1244, 0.10), 0.9], [chime(0.8, 1319, 0.10), 0.8, 0.012], [chime(0.8, 1244, 0.12), 0.9, 0.18], [chime(0.8, 1319, 0.12), 0.8, 0.192], [wood(0.7), 1.0, 0.36], [taiko(60, 0.18), 0.8, 0.36]), { wet: 0.2, tail: 0.8 })],
  way: [-21, 1, () => hall(mix(1.8, ...[659.3, 880, 987.8, 1318.5].map((f, i) => [chime(1.3, f, 0.42), 0.6, i * 0.13])), { wet: 0.45, tail: 2.0, size: 1.4 })],
  astray: [-19, 1, () => hall(mix(1.8, [choir(1.7, [98, 103.8, 155.6], [360, 820, 2200], 0.3), 1.2], [env(filt(noise(1.4), 'bp', t => glide(1600, 260, t / 1.2), 3), t => bell(t / 1.4, 0.2)), 0.8]), { wet: 0.4, tail: 1.8 })],
  // --- Wolf und Masken ---
  howl: [-15, 1, () => { const s = 2.3, f = t => t < 0.30 ? glide(250, 560, t / 0.30) : t < 1.35 ? 560 + 14 * Math.sin(TAU * 4.6 * t) - 30 * (t - 0.30) : glide(530, 300, (t - 1.35) / 0.95); const v = mix(s, ...[-0.004, 0, 0.005].map(d => [osc(s, f, 'saw', d), 0.35]), [osc(s, f), 0.7]); return hall(env(mix(s, [filt(v, 'bp', t => 640 + 260 * bell(t / s, 0.4), 2.2), 1.3], [filt(v, 'bp', 1180, 5), 0.45], [filt(noise(s), 'bp', t => f(t) * 2, 5), 0.12]), t => bell(t / s, 0.35) ** 0.55), { wet: 0.5, tail: 2.6, size: 1.6 }); }],
  growl_wolf: [-17, 2, k => { const s = 0.75; return hall(env(drive(mix(s, [filt(gen(s, t => (rnd() * 2 - 1) * (Math.sin(TAU * (34 + k * 5 + 10 * t) * t) > 0.1 ? 1 : 0.12)), 'bp', t => glide(330, 620, t / s), 1.6), 2.0], [osc(s, t => 74 + k * 8 + 24 * t, 'saw'), 0.5]), 2.4), t => bell(t / s, 0.55) ** 0.8), { wet: 0.14, tail: 0.6 }); }],
  possess: [-15, 1, () => { const s = 3.0; return hall(mix(s, [env(mix(s, ...[55, 58.3, 82.4].map(f => [osc(s, t => f * (1 + 0.10 * t / s), 'saw'), 0.3])), t => (t / s) ** 1.6), 0.7], [env(filt(noise(s), 'bp', t => glide(240, 3200, t / s), 2.6), t => (t / s) ** 2 * clamp((s - t) / 0.1)), 1.2], ...[0.2, 0.9, 1.5, 2.0, 2.35, 2.6, 2.75].map(at => [wood(0.8 + at * 0.12), 0.7, at]), [taiko(44, 0.5), 1.3, 2.82]), { wet: 0.42, tail: 2.2, size: 1.4 }); }],
  paper: [-23, 3, k => mix(0.5, ...[0, 0.07, 0.17].map((at, i) => [env(filt(noise(0.12), 'bp', 2600 + k * 500 + i * 700, 1.4), t => bell(t / 0.12, 0.2)), 0.9 - i * 0.2, at]))],
  // --- Inszenierung ---
  cut_in: [-14, 1, () => hall(mix(1.3, [wood(1), 1.2], [wood(1.03), 0.9, 0.105], [taiko(56, 0.3), 1.0, 0.21], [swish(0.34, 300, 4600, 1.0, 0.6), 1.0, 0.0]), { wet: 0.3, tail: 1.5, size: 1.3 })],
  stamp: [-12, 2, k => hall(mix(1.4, [taiko(48 + k * 4, 0.36), 1.2], [taiko(73, 0.2), 0.5, 0.012], [click(1400, 0.004), 0.4]), { wet: 0.32, tail: 1.8, size: 1.4 })],
  charge: [-21, 1, () => mix(0.8, [env(filt(noise(0.8), 'bp', t => glide(320, 4200, t / 0.8), 2.6), t => (t / 0.8) ** 1.6 * clamp((0.8 - t) / 0.03)), 1.6], [env(osc(0.8, t => glide(98, 392, t / 0.8)), t => (t / 0.8) ** 1.4 * clamp((0.8 - t) / 0.03)), 0.35], [env(osc(0.8, t => glide(147, 588, t / 0.8)), t => (t / 0.8) ** 1.8 * clamp((0.8 - t) / 0.03)), 0.2])],
  ult_charge: [-15, 1, () => hall(mix(1.8, [env(filt(noise(1.7), 'bp', t => glide(180, 5200, (t / 1.7) ** 1.3), 1.8), t => (t / 1.7) ** 1.7 * clamp((1.7 - t) / 0.04)), 1.7], [choir(1.7, [73.4, 110, 155.6], [360, 820, 2100], 0.9), 1.2], [taiko(44, 0.2), 0.6, 0], [taiko(44, 0.2), 0.7, 0.5], [taiko(46, 0.2), 0.8, 0.9], [taiko(48, 0.2), 0.9, 1.2], [taiko(50, 0.2), 1.0, 1.42]), { wet: 0.25, tail: 1.4, size: 1.3 })],
};

// ---------- Ausgabe ----------
const here = path.dirname(fileURLToPath(import.meta.url)), OUT = process.env.SFXOUT ?? path.join(here, '../../assets/sfx_own');
const args = process.argv.slice(2), sheet = args[0] === '--sheet' ? args.splice(0, 2)[1] : null;
const seedOf = (name, take) => ([...name].reduce((a, c) => a * 31 + c.charCodeAt(0) | 0, 7)) + take * 977;

const made = [];   // [Dateiname, Abtastwerte]
for (const n of args.length ? args : Object.keys(S)) {
  const [level, count, make] = S[n];
  for (let k = 0; k < count; k++) {
    reseed(seedOf(n, k));
    made.push([count > 1 ? `${n}_${k + 1}` : n, master(make(k), level)]);
  }
}
for (const [n, x] of made) {
  const peak = x.reduce((a, v) => Math.max(a, Math.abs(v)), 0), broken = x.reduce((a, v) => a + !Number.isFinite(v), 0);
  if (broken || peak < 0.05 || peak > 0.995) console.log('PRÜFEN', n, 'Spitze', peak.toFixed(2), 'kaputt', broken);
  if (sheet) console.log(n.padEnd(16), (x.length / SR).toFixed(2) + ' s', 'Spitze', peak.toFixed(2), 'laut', loud(x).toFixed(1));
}
if (sheet) await drawSpectra(sheet);
else {
  fs.mkdirSync(OUT, { recursive: true });
  for (const [n, x] of made) writeWav(path.join(OUT, n + '.wav'), x);
  console.log(`${made.length} Klänge, ${Math.round(made.reduce((kb, [, x]) => kb + x.length * 2 / 1024, 0))} KB`);
}

/** Bogen mit einem Spektrogramm je Klang: Zeit nach rechts, 40 Hz bis 18 kHz nach oben */
async function drawSpectra(file) {
  const { writePng } = await import('../figures/engine.mjs');
  const C = 6, w = 300, h = 150, N = 1024, W = C * w, H = Math.ceil(made.length / C) * h;
  const d = new Uint8Array(W * H * 4).fill(255);
  made.forEach(([, x], m) => {
    for (let c = 0; c < w - 4; c++) {
      const at = Math.floor(c / (w - 4) * Math.max(x.length, SR * 0.5));
      const re = new Float64Array(N), im = new Float64Array(N);
      for (let i = 0; i < N; i++) re[i] = (x[at + i] ?? 0) * (0.5 - 0.5 * Math.cos(TAU * i / N));
      fft(re, im);
      for (let r = 0; r < h - 4; r++) {
        const f = 40 * Math.pow(450, 1 - r / (h - 5)), k = Math.min(Math.round(f / SR * N), N / 2 - 1);
        const v = clamp((20 * Math.log10(Math.hypot(re[k], im[k]) + 1e-6) + 45) / 80);
        const o = ((Math.floor(m / C) * h + r) * W + (m % C) * w + c) * 4;
        d[o] = 255 * clamp(v * 2.2 - 0.6);
        d[o + 1] = 255 * clamp(v * 1.8 - 0.9);
        d[o + 2] = 255 * clamp(v < 0.5 ? v * 1.5 : 1.5 - v * 1.4);
      }
    }
  });
  writePng(file, W, H, d);
}

/** Schnelle Fouriertransformation an Ort und Stelle, Länge eine Zweierpotenz */
function fft(re, im) {
  const n = re.length;
  for (let i = 1, j = 0; i < n; i++) {
    let b = n >> 1;
    for (; j & b; b >>= 1) j ^= b;
    j ^= b;
    if (i < j) { [re[i], re[j]] = [re[j], re[i]]; }
  }
  for (let l = 2; l <= n; l <<= 1) {
    const a = -TAU / l;
    for (let i = 0; i < n; i += l) for (let k = 0; k < l / 2; k++) {
      const c = Math.cos(a * k), s = Math.sin(a * k), p = i + k, q = p + l / 2;
      const x = re[q] * c - im[q] * s, y = re[q] * s + im[q] * c;
      re[q] = re[p] - x; im[q] = im[p] - y; re[p] += x; im[p] += y;
    }
  }
}
