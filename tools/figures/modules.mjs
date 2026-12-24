// Alle Entwurfsdateien. Jede liefert jobs() (welche Blätter es gibt) und
// frame(id, anim, bild, reihe) -> [Körper, Bildmaße]. people zuerst: die anderen
// bauen darauf auf. "bild" darf gebrochen sein: 3.5 liegt zwischen Bild 3 und 4.
import * as people from './people.mjs';
import * as monsters from './monsters.mjs';
import * as faces from './faces.mjs';
import * as summons from './summons.mjs';
import * as props from './props.mjs';
import * as wolf from './wolf.mjs';

/** Wie viele Bilder werden je Bildnummer gebacken? Langsames braucht am meisten
 *  Zwischenbilder, sonst sieht man es springen; Mündungsfeuer soll flackern. */
function density({ id, anim, n, loop }) {
  if (n === 1 || /^gun_fire|^rifle_charge/.test(anim)) return 1;
  if (/^(idle|stand|walk|weak)$/.test(anim)) return 4;
  if (loop || /^(noto|iai_set|sign|summon|land|down|roar|hand|tail|spear_on)$/.test(anim)) return 3;
  return 2;
}

/** Bildpunkte je Maßeinheit des Blatts und Überabtastung: Feldfiguren und Brust-
 *  bilder treffen im Vollbild (1080 Zeilen) genau die Bildschirmpunkte; Kampfbilder
 *  sind viele und groß, dort genügt weniger. */
function detail({ id, anim }) {
  if (id === 'face' || id === 'cut') return { res: 3, ss: 2 };
  return { res: /^(stand|walk)$/.test(anim) ? 2 : 1.5, ss: 1 };
}

/** Liste aller Blätter: {id, anim, n Bildnummern, sub Bilder je Nummer, m Bilder
 *  insgesamt, w, h, rows Reihen, loop, mod Entwurfsdatei} */
export const sheets = [people, wolf, monsters, faces, summons, props].flatMap(mod => mod.jobs().map(j => {
  const sub = density(j);
  return { ...j, ...detail(j), sub, m: j.loop ? j.n * sub : (j.n - 1) * sub + 1, mod };
}));
