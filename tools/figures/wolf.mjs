// Yuki, Helens Wolf: groß, hochbeinig, zottig, mit einem ausgeblichenen roten
// Kinderschal um den Hals. Blick nach +z, Pfoten auf y = 0, Widerrist bei rund 44.
//
// Der Körper folgt einem echten Wolfsskelett. Eine Pose gibt nur Rumpf, Hals, Kopf
// und die vier Pfoten vor, die Gelenke rechnet die Kinematik aus:
//   vorn    Schulterblatt (dreht mit) - Buggelenk - Ellbogen (nach hinten) - Handwurzel - Pfote
//   hinten  Hüfte - Knie (nach vorn, am Bauch) - Sprunggelenk (nach hinten) - Pfote
// Pfoten: [Höhe, Versatz nach vorn, Abrollen]. Abrollen 0 = steht, + = Ferse hebt
// sich und die Pfote hängt nach, - = gestreckt vor dem Aufsetzen.
import { Body, V, mat, rotX, rotY, lerp, clamp, smooth, enlarge, big } from './engine.mjs';
import { bend, ribbon } from './rig.mjs';

const TAU = Math.PI * 2, sin = Math.sin, cos = Math.cos, abs = Math.abs;
const FUR = '#3c4152 #747b92 #a9b0c0 #d6d9e0 #f8f8f6', DARK = '#12141f #262a3a #434a60 #6a738c #98a2b6';
const fur = () => mat(FUR, { hair: 1, strand: 0.12, lift: 0.03, line: 3.2 });
const F = {
  coat: fur(), mane: fur(), face: fur(), brush: fur(), leg: fur(), dark: mat(DARK, { hair: 1, strand: 0.12 }),
  nose: mat('#08080e #16161f #30303e #66667a'), claw: mat('#0c0a10 #24202a #4a4450'), maw: mat('#24060c #58141f #9a3a42 #c87470'), ear: mat('#1a1018 #3c2530 #6a4650'),
  tooth: mat('#a09676 #e4dcc0 #fffdf2'), eye: mat('#a85a08 #f0a81c #ffe47a', { glow: 1 }), scarf: mat('#2e080e #641820 #963036 #b8534e #d48a7c', { cloth: 0.7 }),
};
/** Farbe aus der dunklen Reihe zur Helligkeit v, für gemaltes Fell */
const dye = (() => { const r = F.dark.ramp; return (v, k) => { const f = clamp(v * r.length - 0.5, 0, r.length - 1.001), i = Math.floor(f), c = V.mix(r[i], r[i + 1], f - i); c.push(clamp(k)); return c; }; })();
/** Ausgefranster Rand: Haarspitzen längs der Wuchsrichtung s, quer dazu a */
const frayed = (a, s) => sin(a * 1.9 + sin(s * 0.45) * 1.4) * 0.55 + sin(a * 4.3 + s * 0.5) * 0.35;

const REST = { y: 0, z: 0, pitch: 0, arch: 0, neck: 0.42, headP: 0.1, headY: 0, jaw: 0, snarl: 0, tail: -0.55, wag: 0, bristle: 0.15, ear: 0, eye: 1, wind: 2, t: 0, a: 0, sway: 0,
  fr: [0, 0, 0], fl: [0, 0, 0], hr: [0, 0, 0], hl: [0, 0, 0] };
const mixP = (a, b, t) => { const o = {}; for (const k in REST) { const x = a[k] ?? REST[k], y = b[k] ?? REST[k]; o[k] = Array.isArray(x) ? [0, 1, 2].map(i => lerp(x[i] ?? 0, y[i] ?? 0, t)) : lerp(x, y, t); } return o; };
const keyed = (keys, t) => { let i = 0; while (i < keys.length - 2 && t > keys[i + 1][0]) i++; const [t0, a] = keys[i], [t1, b, how] = keys[i + 1]; const u = clamp((t - t0) / (t1 - t0 || 1)); return mixP(a, b, how === 'snap' ? 1 - (1 - u) ** 3 : how === 'flat' ? u : smooth(u)); };

/** Mittelhand bzw. Mittelfuß von der Pfote zum Gelenk. Reicht das Bein nicht, rollt der
 *  Fuß weiter ab, bis es passt; notfalls folgt die Pfote dem gestreckten Bein. */
function heel(paw, len, roll, from, reach) {
  const up = r => V.add(paw, [0, len * cos(r), len * sin(r)]), fits = r => V.len(V.sub(up(r), from)) < reach * 0.985;
  for (let i = 0; i < 18; i++) for (const r of [roll + i * 0.08, roll - i * 0.08]) if (fits(r)) return [up(r), r, paw];
  const d = V.norm(V.sub(from, paw)), end = V.sub(from, V.mul(d, reach * 0.985 + len)); return [V.add(end, V.mul(d, len)), Math.atan2(d[2], d[1]), end];
}
function paw(b, p, x, roll, size) {
  const hang = clamp(p[1] / 4) * roll, turn = v => rotX(hang)(rotY(x * 0.10)(v)), at = v => V.add(p, turn(V.mul(v, size)));
  b.ell(F.leg, at([0, 0.2, 0.6]), [2.7 * size, 1.9 * size, 3.0 * size], { k: 1.2 });
  for (const [dx, z] of [[-1.9, 2.4], [-0.65, 3.5], [0.65, 3.5], [1.9, 2.4]]) b.cap(F.leg, at([dx * 0.8, 0.2, 1.2]), at([dx, -0.35, z]), 1.15 * size, 1.05 * size, { k: 0.5 });
  b.g(); for (const [dx, z] of [[-1.9, 3.5], [-0.65, 4.6], [0.65, 4.6], [1.9, 3.5]]) b.cap(F.claw, at([dx, -0.3, z - 0.4]), at([dx, -1.2, z + 0.9]), 0.42 * size, 0.1);
}

function wolf(b, q) {
  const p = { ...REST, ...q }, f = p.arch, mid = [p.sway, 34 + p.y, p.z], tilt = rotX(-p.pitch), at = v => V.add(mid, tilt(v));
  const px = v => [tilt([1, 0, 0]), tilt([0, 1, 0]), tilt([0, 0, 1])];
  const W = [0, 8.2 - f * 0.5, 13 - f * 1.5], P = [0, 3.0 - f * 1.5, -15 + f * 4.5];   // Widerrist, Becken
  const croup = rotX(-f * 0.55), hipAt = v => at(V.add(P, croup(v)));
  const shag = 1 + p.bristle * 0.5, ax = px();
  // ---- Rumpf: tiefer, schmaler Brustkorb, aufgezogene Lende, abfallende Kruppe
  b.g().ell(F.coat, at([0, -1.4 + f * 0.8, 7.5]), [6.9, 10.4, 12.5], { ax }).ell(F.coat, at([0, -2.2, 15.5]), [5.9, 8.4, 7.2], { ax, k: 4 })
    .ell(F.coat, at([0, 1.6 + f * 3.6, -5]), [5.7, 6.6, 11], { ax, k: 5 }).ell(F.coat, hipAt([0, -0.6, 0]), [6.0, 7.0, 8.4], { ax: [ax[0], tilt(croup([0, 1, 0])), tilt(croup([0, 0, 1]))], k: 5 })
    .cap(F.coat, at(V.add(W, [0, -2.6, -1])), at([0, 5.0 + f * 4.4, -3]), 3.6, 3.4, { k: 4 }).cap(F.coat, at([0, 5.0 + f * 4.4, -3]), hipAt([0, 3.4, -1]), 3.4, 3.6, { k: 4 });
  const legs = [];
  for (const [s, k] of [[-1, 'fr'], [1, 'fl']]) {
    // ---- Vorderbein: das Schulterblatt gleitet am Brustkorb und schwingt mit
    const [h, dz, r0 = 0] = p[k], spot = [s * 3.7 + p.sway * 0.3, 1.9 + h, p.z * 0.35 + 14 + dz], swing = clamp((spot[2] - p.z - 14) / 22, -1, 1.2);
    const top = at(V.add(W, [s * 3.0, 0.2 + clamp(1 - h / 5) * 0.9 - swing * swing, -swing * 1.6])), a = 0.50 + swing * 0.42, S = V.add(top, tilt([s * 2.5, -13.6 * cos(a), 13.6 * sin(a)]));
    const [wrist, roll, foot] = heel(spot, 8.4, r0 - 0.10, S, 26.6), [E] = bend(S, wrist, 11.2, 15.4, tilt([s * 0.10, -0.15, -1]));
    b.cap(F.coat, V.add(top, tilt([0, -2.4, 0])), S, 3.6, 4.7, { k: 3 }).cap(F.coat, S, E, 4.9, 3.5, { k: 3 }).cap(F.coat, V.add(top, tilt([0, -5, -3.5])), E, 3.4, 3.0, { k: 3 });
    legs.push(() => {
      b.g().cap(F.leg, E, V.mix(E, wrist, 0.5), 3.35, 2.5, { k: 1 }).cap(F.leg, V.mix(E, wrist, 0.5), wrist, 2.5, 1.85, { k: 1 }).ball(F.leg, V.add(wrist, [0, 0, 0.3]), 2.05, { k: 1 }).cap(F.leg, wrist, V.add(foot, [0, 0.6, -0.6]), 1.8, 1.95, { k: 1 });
      paw(b, foot, s, roll, 1);
      b.g(); for (let i = 0; i < 3; i++) { const o = V.mix(E, wrist, 0.04 + i * 0.20); b.curl(F.leg, V.add(o, [0, 0.6, -1.6]), V.add(o, [0, -1.6, -4.2 + i * 0.7]), V.add(o, [0, -5.4, -4.4 + i]), 1.55, { k: 0.8 }); }
    });
  }
  for (const [s, k] of [[-1, 'hr'], [1, 'hl']]) {
    // ---- Hinterbein: Knie dicht am Bauch, Sprunggelenk hinten oben
    const [h, dz, r0 = 0] = p[k], spot = [s * 3.9 + p.sway * 0.3, 1.9 + h, p.z * 0.35 - 19 + dz], J = hipAt([s * 3.6, -0.6, -0.5]);
    const [hock, roll, foot] = heel(spot, 11.0, r0 - 0.16, J, 29.4), [K] = bend(J, hock, 13.6, 15.8, tilt([s * 0.22, 0.1, 1]));
    const seat = hipAt([s * 3.4, -1.5, -6.4]);
    b.cap(F.coat, V.add(J, [0, 1, 0]), K, 6.0, 3.9, { k: 3.5 }).cap(F.coat, seat, V.mix(K, hock, 0.42), 3.9, 2.4, { k: 3 });
    legs.push(() => {
      b.g().cap(F.leg, K, V.mix(K, hock, 0.45), 3.7, 2.7, { k: 1 }).cap(F.leg, V.mix(K, hock, 0.45), hock, 2.7, 1.55, { k: 1 }).cap(F.leg, V.mix(seat, hock, 0.45), V.add(hock, [0, 0.6, -0.7]), 2.0, 1.2, { k: 2 })
        .ball(F.leg, V.add(hock, [0, 0.5, -0.5]), 1.75, { k: 0.8 }).cap(F.leg, hock, V.add(foot, [0, 0.6, -0.4]), 1.7, 1.85, { k: 1 });
      paw(b, foot, s, roll, 0.95);
      // Hosen: langes Haar an der Rückseite des Schenkels
      b.g(); for (let i = 0; i < 4; i++) { const o = V.mix(seat, V.mix(K, hock, 0.55), i / 3.2); b.curl(F.coat, V.add(o, [0, 2.4, 0.4]), V.add(o, [s * 0.3, -1.4, -3.6 * shag + i * 0.5]), V.add(o, [0, -7.4, -4.2 * shag + i * 1.1]), 2.7, { k: 2, root: 1 }); }
    });
  }
  for (const draw of legs) draw();
  // ---- Zottiges Fell: Brust, Bauch, Flanken, Nackenkamm (sträubt sich)
  b.g(); for (let i = 0; i < 9; i++) for (const s of [-1, 1]) { const u = i / 8, o = at([s * (3.6 - u * 0.4), lerp(-7.6, -1.6 + f * 3, u ** 1.3), lerp(16, -11, u)]); b.curl(F.coat, o, V.add(o, tilt([0, -2.6, -2.4])), V.add(o, tilt([0, lerp(-6.4, -4.4, u) + (i % 2) * 1.2, -7.6 - p.wind * 0.1])), 2.9, { k: 2.4, root: 1 }); }
  b.g(); for (let i = 0; i < 12; i++) { const u = i / 11, y = u < 0.45 ? lerp(W[1] + 0.6, 7.2 + f * 4, u / 0.45) : lerp(7.2 + f * 4, P[1] + 5.6, (u - 0.45) / 0.55), o = at([0, y, lerp(15, P[2] + 1, u)]), lift = p.bristle * lerp(5.2, 2.0, u); b.curl(F.dark, o, V.add(o, tilt([0, 1.0 + lift * 0.7, -3])), V.add(o, tilt([0, -0.6 + lift, -7.4])), 1.9, { k: 0.8, root: 0.9 }); }
  // ---- Rute: gerade und buschig, hängt bis zum Sprunggelenk
  const w = sin(p.t * TAU) * (0.8 + p.wag * 4), T0 = hipAt([0, 2.6, -7]), ta = p.tail, td = [cos(ta), sin(ta)], bow = 3.2 - p.wind * 0.12;
  const T1 = V.add(T0, tilt([w * 0.5, td[1] * 11 + bow, -td[0] * 11])), T2 = V.add(T0, tilt([w * 1.6, td[1] * 27 - bow * 0.4, -td[0] * 27]));
  b.g().curl(F.brush, T0, T1, T2, 4.7, { root: 0.50, full: 0.62, end: 0.08 });
  for (let i = 0; i < 6; i++) { const u = 0.22 + i * 0.12, o = V.mix(V.mix(T0, T1, u), V.mix(T1, T2, u), u), d = V.norm(V.sub(T2, T1)); b.curl(F.brush, o, V.add(o, V.add(V.mul(d, 3.4), tilt([(i % 2 - 0.5) * 3, -2.6, 0.6]))), V.add(o, V.add(V.mul(d, 8.6), tilt([(i % 2 - 0.5) * 2, -2.8, 0]))), 2.3, { k: 1.4 }); }
  // ---- Hals und Mähne
  const dir = tilt([0, sin(p.neck), cos(p.neck)]), nup = tilt([0, cos(p.neck), -sin(p.neck)]), nb = at([0, 3.4, 15]), nt = V.add(nb, V.mul(dir, 13.5));
  b.g().cap(F.mane, at([0, 1.2, 12]), V.mix(nb, nt, 0.45), 8.2, 6.9, { k: 3 }).cap(F.mane, V.mix(nb, nt, 0.4), nt, 6.9, 5.0, { k: 3 });
  for (const [at0, n, len, r, ph] of [[-0.16, 19, 11.5, 2.2, 0.4], [0.10, 21, 9.6, 1.9, 0], [0.30, 21, 8.0, 1.7, 0.5], [0.98, 17, 5.2, 1.7, 0]]) {
    b.g(); for (let i = 0; i < n; i++) { const a = (i + ph) / n * TAU, out = V.add([cos(a), 0, 0], V.mul(nup, sin(a))), R = lerp(7.0, 5.0, at0), up = sin(a) > 0.35, o = V.add(V.mix(nb, nt, at0), V.mul(out, R - 0.8)), L = len * (0.86 + 0.28 * abs(sin(i * 2.3 + 1)));
      b.curl(up ? F.dark : F.mane, o, V.add(o, V.add(V.mul(out, 2.6 * shag), V.mul(dir, -L * 0.36))), V.add(o, V.add(V.mul(out, (up ? 1.6 : 2.2) * shag + p.bristle * 1.6), V.add(V.mul(dir, -L), [0, up ? p.bristle * 2 : -1.6, 0]))), r, { k: 0.7, full: 0.12, root: 1 }); }
  }
  // Miras Schal: lose geschlungen, das Fell quillt darüber; zwei ausgefranste Enden
  const sc = V.mix(nb, nt, 0.40), slant = V.norm(V.add(dir, V.mul(nup, 0.34)));
  b.g(); for (let i = 0; i < 5; i++) b.ring(F.scarf, V.add(sc, V.add(V.mul(dir, i * 0.95 - 0.6), V.mul(nup, -0.5 - i * 0.12))), V.norm(V.add(slant, [0.07 * i - 0.10, 0, 0.05 * (i % 2)])), 7.9 - i * 0.18 + (i % 2) * 0.35, 0.95 - (i % 2) * 0.2, { k: 0.5 });
  const knot = V.add(sc, V.add(V.mul(nup, -4.6), [-7.6, 0, 0])); b.g().ball(F.scarf, knot, 1.9).ball(F.scarf, V.add(knot, [0.6, 1.4, 0.8]), 1.5, { k: 0.8 }); for (const [at0, len, wind, x, ph] of [[[0, 0, 0], 16, 1.5, -3.5, 0], [[0.2, -0.4, -0.8], 11, 2.6, -2.5, 1.4]]) { b.g(); for (const d of [-1.3, 0, 1.3]) ribbon(b, F.scarf, V.add(knot, V.add(at0, V.mul(dir, d))), Math.min(len, Math.max(knot[1] * 1.15, 4)) + d, p.t, { wind: wind + p.wind, r: 0.95, n: 5, x, ph }); }
  head(b, p, V.add(nt, tilt([0, 1.2, 2.4])), tilt, shag);
  // ---- Fellzeichnung: dunkler Sattel, helle Unterseite, Haarstriche
  const stripes = (a, s) => { const n = sin(a * 3.3 + sin(s * 0.5) * 1.2) * 0.6 + sin(a * 7.1 + s * 0.3) * 0.4; return n > 0.45 ? 0.16 : 0; };
  b.paint(F.coat, mid, ax, 1, (x, y, z, v) => { const edge = 1.2 - 0.004 * (z - 2) ** 2 + (z > 9 ? 0.5 * (z - 9) : 0), k = (y - edge + frayed(z + y * 0.5, y) * 2.6) / 3.2; return k > 0 ? dye(v * 0.92, k * 0.92) : dye(v, stripes(y * 0.8 + z * 0.35, z)); });
  b.paint(F.mane, V.mix(nb, nt, 0.5), [[1, 0, 0], nup, dir], 1, (x, y, z, v) => { const k = (y - 1.6 + frayed(z * 0.9 + x * 0.4, y) * 2.2) / 3.0; return k > 0 ? dye(v * 0.92, k * 0.92) : dye(v, stripes(y * 0.9 + x * 0.5, z)); });
  const Td = V.norm(V.sub(T2, T0)); b.paint(F.brush, T0, [[1, 0, 0], V.norm(V.cross([1, 0, 0], Td)), Td], 1, (x, y, z, v) => { const tip = (z - 19.5 + frayed(y + x, z) * 2) / 3, top = (y + 0.4 + frayed(z * 1.6, y) * 0.7) / 3.4; return dye(v * 0.95, Math.max(tip, Math.min(top, 0.8), stripes(y, z))); });
}

function head(b, p, hc, tilt, shag) {
  const hr = v => tilt(rotY(p.headY)(rotX(p.headP)(v))), h = v => V.add(hc, hr(v)), ax = [hr([1, 0, 0]), hr([0, 1, 0]), hr([0, 0, 1])]; b.head = hc;
  const sn = p.snarl;
  // Flacher Schädel, breite Jochbögen, langer kräftiger Fang
  b.g().ell(F.face, h([0, 0.4, 0]), [5.5, 4.7, 6.2], { ax }).cap(F.face, h([0, -1.0, 4.0]), h([0, -1.5 + sn * 0.3, 11.8]), 3.6, 2.75, { k: 2.6 }).cap(F.face, h([0, 1.5, 3.4]), h([0, 0.45 + sn * 0.3, 11.8]), 2.4, 1.6, { k: 1.8 });
  for (const s of [-1, 1]) b.ell(F.face, h([s * 3.3, -1.2, 1.4]), [2.9, 3.0, 4.2], { ax, k: 3.2 }).cap(F.face, h([s * 1.3, 2.5, 4.9]), h([s * 4.4, 2.8, 2.6]), 1.25, 1.35, { k: 1.0 });
  if (sn > 0.1) for (const s of [-1, 1]) for (let i = 0; i < 3; i++) b.cap(F.face, h([s * 0.7, 1.7 - i * 0.45, 7.4 + i * 1.5]), h([s * 2.2, 0.5 - i * 0.4, 6.8 + i * 1.5]), 0.62 * sn, 0.4 * sn, { k: 0.4 });
  b.g().ell(F.nose, h([0, 0.1 + sn * 0.35, 13.5]), [1.75, 1.35, 1.3], { ax });
  // Unterkiefer klappt am Kiefergelenk; Lefzen heben sich beim Knurren
  const open = p.jaw * 0.72 + sn * 0.10, j = rotX(open), J = v => h(V.add([0, -2.6, 2.0], j(V.sub(v, [0, -2.6, 2.0]))));
  b.g().cap(F.face, J([0, -3.7, 3.0]), J([0, -4.0, 10.2]), 2.3, 1.45, { k: 0.8 });
  if (open > 0.05) {
    b.g().cap(F.maw, h([0, -2.9, 4]), h([0, -3.1, 10.8]), 2.2, 1.7).cap(F.maw, J([0, -3.0, 4]), J([0, -3.3, 10.0]), 1.9, 1.2); if (p.jaw > 0.3) b.g().curl(F.maw, J([0, -2.4, 4]), J([0, -1.7, 8]), J([0, -2.6, 11.4]), 1.2);
    b.g(); for (const s of [-1, 1]) {
      b.cap(F.tooth, h([s * 1.75, -2.9, 11.0]), h([s * 1.8, -6.0, 10.8]), 0.66, 0.1).cap(F.tooth, J([s * 1.45, -3.2, 10.1]), J([s * 1.5, -0.7, 10.4]), 0.55, 0.1);
      for (let i = 0; i < 4; i++) b.cap(F.tooth, h([s * 2.35, -2.9, 9.2 - i * 1.55]), h([s * 2.35, -4.5 - (i === 2 ? 0.7 : 0), 9.0 - i * 1.55]), 0.55, 0.12).cap(F.tooth, J([s * 1.9, -3.3, 8.6 - i * 1.5]), J([s * 1.9, -2.2, 8.6 - i * 1.5]), 0.45, 0.12);
      b.cap(F.tooth, h([s * 0.6, -3.2, 12.2]), h([s * 0.6, -4.3, 12.2]), 0.42, 0.2);
    }
  }
  for (const s of [-1, 1]) {
    // Schmale Bernsteinaugen mit dunklem Rand, schräg gestellt, unter schwerer Braue
    const e = rotY(s * 0.62), ex = hr(V.norm(V.add(e([1, 0, 0]), [0, s * 0.42, 0]))), eo = [ex, hr([0, 1, 0]), hr(e([0, 0, 1]))];
    b.g().ell(F.nose, h([s * 3.35, 1.15, 4.95]), [2.25, 1.20, 1.0], { ax: eo }); if (p.eye > 0.15) b.g().ell(F.eye, h([s * 3.52, 1.10, 5.45]), [1.50, 0.80 * p.eye, 0.72], { ax: eo }).ball(F.nose, h([s * 3.72, 1.14, 6.02]), 0.44);
    b.g().curl(F.dark, h([s * 0.9, 1.7 - sn * 0.3, 6.8]), h([s * 3.2, 2.75 - sn * 0.35, 6.0]), h([s * 5.7, 3.7, 2.6]), 0.85);
    // Ohren: klein, aufrecht, weit auseinander; das linke ist eingerissen
    const lay = p.ear, e0 = h([s * 3.5, 3.6, -1.0]), tip = [s * (5.3 + lay * 1.4), 10.2 - lay * 5.2, -1.4 - lay * 5.6], E = v => h(V.add([s * 3.5, 3.6, -1.0], v)), ed = V.sub(tip, [s * 3.5, 3.6, -1.0]);
    const wide = hr(V.norm([1, 0, -s * 0.55])), fr = hr(V.norm([s * 0.5, 0.1, 1]));
    const T = h(tip), rim = d => V.add(e0, V.add(V.mul(wide, d), hr([0, -0.8 - Math.abs(d) * 0.1, 0])));
    b.g().cap(F.dark, rim(-2.7), T, 1.25, 0.35).cap(F.dark, rim(2.7), T, 1.25, 0.35, { k: 0.9 }).cap(F.dark, rim(0), V.mix(e0, T, 0.8), 1.7, 0.7, { k: 1.4 });
    b.g().cap(F.ear, V.add(rim(-1.0), V.mul(fr, 1.45)), V.add(V.mix(e0, T, 0.72), V.mul(fr, 0.62)), 1.0, 0.25).cap(F.ear, V.add(rim(1.2), V.mul(fr, 1.45)), V.add(V.mix(e0, T, 0.72), V.mul(fr, 0.62)), 1.0, 0.25, { k: 0.8 });
    if (s > 0) b.g().curl(F.face, E([-s * 0.6, 0.2, 1.6]), E([s * 0.2, 2.6, 2.4]), E([s * 0.8, 4.4, 1.9]), 0.7); else b.g().curl(F.face, E([-s * 0.6, 0.2, 1.6]), E([s * 0.2, 2.2, 2.3]), E([s * 0.6, 3.6, 1.8]), 0.7);
    // Backenbart
    b.g(); for (let i = 0; i < 5; i++) { const y = 1.6 - i * 1.55, o = h([s * 4.3, y, 0.6 - i * 0.1]); b.curl(F.face, o, h([s * (7.0 + p.bristle), y - 0.8, -1.0]), h([s * (7.2 + p.bristle * 1.5), y - 2.6 - i * 0.5 + p.bristle * 1.4, -4.6 * shag]), 1.8, { k: 0.8 }); }
  }
  b.g(); for (let i = -2; i <= 2; i++) b.curl(F.face, J([i * 0.9, -4.6, 4.2]), J([i * 1.3, -6.6, 2.2]), J([i * 1.4, -8.2, -1.2]), 1.5, { k: 0.8 });
  // Maske: dunkle Stirn und Nasenrücken, helle Augenflecken, alte Narbe über dem rechten Auge
  b.paint(F.face, hc, ax, 1, (x, y, z, v) => {
    const s = z - 4.6 + 0.30 * (y - 1.0); if (x < -1.6 && y < 4.4 && y > -1.9 && abs(s) < 0.19) return [0.50, 0.36, 0.38, 0.8];
    const lip = 1 - abs(y + 3.35 - 0.03 * (z - 8)) / 0.42; if (z > 3.6 && lip > 0) return dye(0.10, lip * 1.4);   // Lefzensaum
    const edge = z > 4 ? 0.9 : 2.0 - abs(x) * 0.10, k = (y - edge + frayed(x * 1.3 + z * 0.5, z) * 1.0) / 1.5;
    return k > 0 ? dye(v * 0.95, k * 0.9) : null;
  });
  b.mark('tip', h([0, -2.6, 12])); if (p.a > 0) b.light(h([0, 0, 8]), '#78c8ff', 30, p.a);
}

// ---------- Gangarten ----------
/** Bahn einer Pfote. t: Zeit seit dem Aufsetzen (0..1), duty: Anteil am Boden, len: Weg am Boden */
function step(t, duty, len, high, o) {
  t = ((t % 1) + 1) % 1; const mid = o.mid ?? 0;
  if (t < duty) { const u = t / duty; return [0, mid + len * (0.5 - u), lerp(o.land ?? -0.25, 0, smooth(u / 0.3)) + (o.push ?? 0.8) * smooth((u - 0.6) / 0.4) ** 1.4]; }   // am Boden gleichmäßig nach hinten
  const u = (t - duty) / (1 - duty), e = smooth(u * 0.94 + 0.03), fold = u < 0.36 ? lerp(o.push ?? 0.8, o.fold ?? 1.5, smooth(u / 0.36)) : lerp(o.fold ?? 1.5, o.land ?? -0.25, smooth((u - 0.36) / 0.60));
  return [high * sin(Math.PI * u ** (o.early ?? 0.85)) ** 0.9, mid + len * (e - 0.5) + len * 0.07 * sin(Math.PI * clamp((u - 0.55) / 0.45)), fold];
}
/** Schritt: Viertakt hinten links, vorn links, hinten rechts, vorn rechts; Kopf nickt, Schulterblätter arbeiten */
const amble = t => ({
  hl: step(t, 0.64, 33, 4.2, { mid: 1, fold: 1.05, push: 0.7 }), fl: step(t - 0.25, 0.64, 33, 5.0, { mid: 1, fold: 1.6 }), hr: step(t - 0.50, 0.64, 33, 4.2, { mid: 1, fold: 1.05, push: 0.7 }), fr: step(t - 0.75, 0.64, 33, 5.0, { mid: 1, fold: 1.6 }),
  y: -1.6 + 0.6 * cos(t * TAU * 2 + 0.6), pitch: 0.012 * sin(t * TAU * 2), sway: 0.7 * sin(t * TAU + 0.8), neck: 0.24 + 0.05 * cos(t * TAU * 2 - 0.4), headP: 0.16 - 0.04 * cos(t * TAU * 2 - 0.4), headY: 0.03 * sin(t * TAU), tail: -0.80, wag: 0.25, wind: 3 });
/** Galopp: hinten rechts, hinten links, gestreckter Flug, vorn links, vorn rechts, gesammelter Flug */
const gallop = (t, k = 1) => ({
  hr: step(t, 0.27, 40 * k, 9 * k, { mid: 5, fold: 1.25, push: 1.0, land: -0.35 }), hl: step(t - 0.09, 0.27, 40 * k, 9 * k, { mid: 6, fold: 1.25, push: 1.0, land: -0.35 }),
  fl: step(t - 0.44, 0.27, 40 * k, 11 * k, { mid: -1, fold: 1.9, push: 0.9, land: -0.3 }), fr: step(t - 0.55, 0.27, 40 * k, 11 * k, { mid: 0, fold: 1.9, push: 0.9, land: -0.3 }),
  arch: 0.95 * k * cos((t - 0.97) * TAU), pitch: 0.13 * k * cos((t - 0.24) * TAU), y: -3.2 + 2.6 * k * cos((t - 0.40) * TAU * 2),
  neck: 0.16 + 0.10 * cos((t - 0.75) * TAU), headP: 0.04 + 0.10 * k * cos((t - 0.24) * TAU), tail: -0.12 + 0.16 * cos((t - 0.60) * TAU), ear: 0.6, wind: 13, jaw: 0.22 * k, bristle: 0.35 });

// ---------- Haltungen ----------
const breath = t => 0.5 - 0.5 * cos(t * TAU);
// Kampfstellung: tief, Kopf unter dem Widerrist, Nackenhaar gesträubt, Zähne frei
const guard = { y: -4.5, pitch: -0.05, neck: -0.02, headP: 0.02, snarl: 0.85, tail: -0.42, bristle: 0.9, ear: 0.45, fr: [0, 5], fl: [0, -3], hr: [0, -2], hl: [0, 6] };
const howl = { y: -0.5, pitch: 0.07, neck: 1.10, headP: -0.98, jaw: 0.42, tail: -0.75, ear: 0.75, eye: 0.1, fl: [0, 1], fr: [0, 3], hl: [0, 3], bristle: 0.45, a: 0.42 };
const crouch = { ...guard, y: -12, z: -7, pitch: -0.10, neck: -0.10, headP: -0.06, bristle: 1, jaw: 0.25, snarl: 1, ear: 0.9, arch: 0.5, hr: [0, 5], hl: [0, 9], fr: [0, 5], fl: [0, 1] };
const leap = { y: 9, z: 4, pitch: 0.40, arch: -0.7, neck: 0.22, headP: 0.10, jaw: 1, snarl: 1, tail: -0.10, ear: 0.9, wind: 14, bristle: 0.9, fr: [27, 20, -0.4], fl: [22, 16, 0.5], hr: [2, -13, 0.6], hl: [0, -19, 0.7] };
const SHEETS = {
  idle: { n: 6, c: 170, pose: t => ({ ...guard, y: guard.y - breath(t) * 0.9, wag: 0.12, headP: 0.02 + breath(t) * 0.05, headY: 0.05 * sin(t * TAU), bristle: 0.8 + 0.2 * breath(t), jaw: 0.10 * breath(t) }), loop: 1 },
  stand: { n: 6, dirs: 3, pose: t => ({ y: -breath(t) * 0.5, neck: 0.40 + 0.03 * breath(t), headP: 0.12, tail: -0.98, wag: 0.12, hl: [0, 4], fr: [0, 1.5] }), loop: 1 },
  walk: { n: 12, dirs: 3, pose: t => amble(t), loop: 1 },
  lope: { n: 8, dirs: 3, pose: t => ({ ...gallop(t, 0.86), jaw: 0.10, bristle: 0.2 }), loop: 1 },
  run: { n: 8, c: 190, pose: t => gallop(t), loop: 1 },
  // Ducken, Satz, Biss mit Kopfschütteln, zurück
  bite: { n: 12, c: 212, keys: [[0, guard], [0.24, crouch], [0.42, leap, 'snap'], [0.52, { ...leap, y: 6, z: 12, pitch: 0.06, arch: 0.1, jaw: 0.95, neck: 0.06, headP: 0.16, fr: [10, 22, -0.4], fl: [6, 18, -0.2], hr: [9, -12, 1.2], hl: [6, -15, 1.2] }], [0.60, { ...guard, y: -3, z: 13, pitch: -0.12, arch: 0.7, neck: -0.05, headP: 0.30, jaw: 0.12, fr: [0, 15], fl: [0, 11], hr: [5, 2, 0.6], hl: [2, 6, 0.3], headY: 0.55 }, 'snap'], [0.72, { ...guard, y: -6, z: 11, neck: -0.12, headP: 0.34, jaw: 0.12, headY: -0.6, fr: [0, 13], fl: [0, 9], hr: [0, 6], hl: [0, 10] }], [0.84, { ...guard, y: -5, z: 8, headY: 0.4, headP: 0.2, fr: [0, 9], fl: [0, 5], hr: [0, 4], hl: [0, 8] }], [1, guard]] },
  howl: { n: 10, c: 190, keys: [[0, guard], [0.35, { ...guard, neck: -0.25, headP: 0.45, y: -6, snarl: 0.2 }], [0.70, { ...howl, a: 0.2 }], [1, howl]] },
  sing: { n: 6, c: 190, pose: t => ({ ...howl, neck: 1.10 + 0.03 * sin(t * TAU), jaw: 0.42 + 0.10 * sin(t * TAU * 2), bristle: 0.45 + 0.15 * sin(t * TAU) }), loop: 1 },
  block: { n: 4, c: 170, pose: t => ({ ...crouch, y: -10 - breath(t) * 0.7, z: -3, jaw: 0.34 + 0.08 * breath(t), headY: 0.05 * sin(t * TAU) }), loop: 1 },
  hit: { n: 5, c: 190, keys: [[0, guard], [0.3, { ...guard, z: -9, y: -3, pitch: 0.14, arch: 0.7, neck: 0.55, headP: -0.2, headY: 0.7, jaw: 0.7, ear: 1, eye: 0.2, fr: [7, -2, 1.0], fl: [2, -7, 0.5] }, 'snap'], [0.65, { ...guard, z: -5, y: -7, ear: 0.9, headP: 0.2 }], [1, guard]] },
  down: { n: 8, c: 190, keys: [[0, { ...guard, z: -6, neck: 0.5, headY: 0.6, ear: 1, eye: 0.2, jaw: 0.5 }], [0.45, { ...guard, y: -13, pitch: -0.14, neck: 0.0, snarl: 0.2, ear: 1, eye: 0.5, arch: 0.4, fr: [0, 12, -0.5], fl: [0, 6, -0.4], hr: [0, 5], hl: [0, 9] }], [1, { y: -20, neck: -0.42, headP: 0.10, tail: -0.45, ear: 1, eye: 0.05, arch: 0.2, fr: [0, 23, -1.35], fl: [0, 17, -1.35], hr: [0, 15, -1.4], hl: [0, 11, -1.4], bristle: 0.1 }]] },
  weak: { n: 6, c: 170, pose: t => ({ y: -9 - breath(t) * 1.4, pitch: -0.10, neck: -0.18, headP: 0.24, tail: -1.05, ear: 0.9, eye: 0.6, snarl: 0.35, jaw: 0.22 + 0.14 * breath(t), fr: [0, 7], fl: [0, 2], hr: [0, 6], hl: [0, 3], arch: 0.25 }), loop: 1 },
  cheer: { n: 6, c: 190, pose: t => ({ y: -1 + abs(sin(t * TAU)) * 2.4, pitch: 0.05 + abs(sin(t * TAU)) * 0.09, neck: 0.75, headP: -0.12, jaw: 0.45, tail: 0.15, wag: 1, fr: [abs(sin(t * TAU)) * 7, 3, abs(sin(t * TAU)) * 1.2], fl: [abs(sin(t * TAU)) * 5, 1, abs(sin(t * TAU))], hl: [0, 4] }), loop: 1 },
};
const YAW = [1.22, 0.24, Math.PI + 0.24];
export const jobs = () => Object.entries(SHEETS).map(([anim, s]) => ({ id: 'wolf', anim, n: s.n, w: s.dirs ? 136 : big(s.c), h: s.dirs ? 128 : big(s.c), rows: s.dirs ?? 1, loop: !!s.loop }));
export function frame(_, anim, i, row) {
  const s = SHEETS[anim], cell = s.c ?? 136, t = s.loop ? i / s.n : i / (s.n - 1), p = s.keys ? keyed(s.keys, clamp(t)) : s.pose(t); p.t = i / s.n;
  const b = new Body(); wolf(b, p);
  const cfg = { w: cell, h: s.dirs ? 128 : cell, ox: cell / 2, oy: s.dirs ? 116 : Math.round(cell * 0.80), yaw: s.dirs ? YAW[row] : 1.12, pitch: s.dirs ? 0.24 : 0.15, rim: '#a8d8ff' };
  return [b, s.dirs ? cfg : enlarge(cfg)];
}
/** Für Porträt und Augenband: Körper zeichnen, Kopfmitte und Randlicht liefern */
export function portrait(b, _, p, cut) { wolf(b, { neck: 0.35, headP: 0.05, bristle: cut ? 0.9 : 0.4, snarl: cut ? 1 : 0.25, jaw: cut ? 0.35 : 0, wind: p.wind, t: 0.1 }); return [b.head, '#a8d8ff']; }
