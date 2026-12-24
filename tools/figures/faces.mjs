// Große Brustbilder für Gespräche und Augenstreifen für Spezialattacken:
// dieselben Körper, nah gezeichnet. Im Spiel doppelt so groß dargestellt.
import { Body } from './engine.mjs';
import { REST } from './rig.mjs';
import { portrait as person } from './people.mjs';
import { portrait as monster } from './monsters.mjs';
import { portrait as beast } from './wolf.mjs';
// Zoom, Bildpunkt der Kopfmitte, Drehung
const VIEW = {
  serena: [4.1, 80, 74, 0.50], milo: [3.9, 78, 80, 0.46], rax: [2.95, 75, 84, 0.48], npc_elder: [3.3, 75, 76, 0.42], npc_kid: [3.3, 75, 84, 0.36], npc_shop: [3.8, 75, 82, 0.42],
  npc_mira: [3.4, 75, 84, 0.36], npc_smith: [3.4, 75, 80, 0.42], npc_trader: [3.7, 75, 82, 0.42], npc_warden: [3.4, 75, 84, 0.42],
  wolf: [3.6, 66, 92, 0.62],
  boss: [1.4, 75, 92, 0.45], boss2: [1.75, 75, 88, 0.40], boss3: [1.6, 75, 92, 0.34], boss4: [1.85, 75, 92, 0.30],
};
const CUT = { wolf: 6.4, serena: 8.4, milo: 7.8, rax: 6.8, boss: 3.5, boss2: 3.9, boss3: 3.6, boss4: 4.3 };   // Augenstreifen
const W = 150, H = 165, CW = 300, CH = 76;
export const jobs = () => [...Object.keys(VIEW).map(id => ({ id: 'face', anim: id, n: 1, w: W, h: H, rows: 1 })), ...Object.keys(CUT).map(id => ({ id: 'cut', anim: id, n: 1, w: CW, h: CH, rows: 1 }))];
export function frame(kind, id) {
  const cut = kind === 'cut', [z, x0, y0, turn] = VIEW[id], zoom = cut ? CUT[id] : z, cx = cut ? CW * 0.56 : x0, cy = cut ? CH * 0.44 : y0, yaw = cut ? 0.30 : turn;
  const b = new Body(); const [head, rim] = (id.startsWith('boss') ? monster : id === 'wolf' ? beast : person)(b, id, { ...REST, t: 0.1, wind: cut ? 14 : 3, mouth: 0, eye: 1 }, cut);
  const c = Math.cos(yaw), s = Math.sin(yaw), x = head[0] * c + head[2] * s, d = -head[0] * s + head[2] * c, pitch = 0.05, y = head[1] * Math.cos(pitch) - d * Math.sin(pitch); b.marks = {};
  return [b, { w: cut ? CW : W, h: cut ? CH : H, ox: cx - x * zoom, oy: cy + y * zoom, yaw, pitch, rim, zoom }];
}
