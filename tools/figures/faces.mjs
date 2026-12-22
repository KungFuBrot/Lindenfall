// Große Brustbilder für Gespräche: dieselben Körper, nah gezeichnet.
import { Body, V } from './engine.mjs';
import { REST } from './rig.mjs';
import { portrait as person } from './people.mjs';
import { portrait as monster } from './monsters.mjs';
const W = 150, H = 165;   // im Spiel doppelt so groß: dasselbe Korn wie ein Pixelbild
// Zoom, Bildpunkt der Kopfmitte, Drehung
const VIEW = {
  serena: [5.2, 160, 150, 0.52], milo: [4.4, 156, 190, 0.50], rax: [5.0, 150, 150, 0.50], npc_elder: [5.0, 150, 140, 0.45], npc_kid: [5.4, 150, 160, 0.40], npc_shop: [5.2, 150, 150, 0.45],
  boss: [2.5, 150, 170, 0.45], boss2: [2.9, 150, 160, 0.42], boss3: [2.6, 150, 150, 0.40], boss4: [3.1, 150, 175, 0.36],
};
export const jobs = () => Object.keys(VIEW).map(id => ({ id: 'face', anim: id, n: 1, w: W, h: H, rows: 1 }));
export function frame(_, id) {
  const [z2, x2, y2, yaw] = VIEW[id], zoom = z2 / 2, cx = x2 / 2, cy = y2 / 2; const b = new Body(); const [head, rim] = (id.startsWith('boss') ? monster : person)(b, id, { ...REST, t: 0.1 });
  // Lage der Kopfmitte im gedrehten, gekippten Bild
  const c = Math.cos(yaw), s = Math.sin(yaw), x = head[0] * c + head[2] * s, z = -head[0] * s + head[2] * c, pitch = 0.06;
  const y = head[1] * Math.cos(pitch) - z * Math.sin(pitch); b.marks = {};
  return [b, { w: W, h: H, ox: cx - x * zoom, oy: cy + y * zoom, yaw, pitch, rim, zoom }];
}
