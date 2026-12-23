// Alle Entwurfsdateien. Jede liefert jobs() (welche Blätter es gibt) und
// frame(id, anim, bild, reihe) -> [Körper, Bildmaße]. people zuerst: die anderen
// bauen darauf auf.
import * as people from './people.mjs';
import * as monsters from './monsters.mjs';
import * as faces from './faces.mjs';
import * as summons from './summons.mjs';
import * as props from './props.mjs';

/** Liste aller Blätter: {id, anim, n Bilder, w, h, rows Reihen, mod Entwurfsdatei} */
export const sheets = [people, monsters, faces, summons, props].flatMap(mod => mod.jobs().map(j => ({ ...j, mod })));
