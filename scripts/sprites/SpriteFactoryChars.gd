class_name SpriteFactoryChars
extends SpriteFactoryLib
## Feld- und Kampfbilder der Helden aus den Figurenblättern.
## Teil der SpriteFactory-Kette: SpriteFactoryLib > SpriteFactoryChars > SpriteFactory.

# Feldfigur aus dem CC0-Pack (Idle-Pose). dir wird ignoriert (DTII blickt
# nach rechts; das Feld spiegelt für „links").
static func character(id: String, dir: String, frame: int) -> Texture2D:
	return field_char(id, false, frame, dir)

## Feldfigur mit Zustand: laufend → Gehzyklus, sonst Atmen. Karte und Kampf
## zeigen dieselben Figuren; der Aufrufer stellt sie auf FIELD_CHAR_SCALE.
static func field_char(id: String, walking: bool, frame: int, dir := "side") -> Texture2D:
	return Figures.field(id, walking, frame, dir)

## ---------- Detaillierte Kampf-Sprites der Helden (blicken nach links) ----------

## Kampf-Sprite eines Helden aus dem CC0-Pack (16x28, idle f0..f3).
static func hero_battle(id: String) -> Texture2D:
	return hero_battle_frame(id, 0)

## Kampfsprite eines Helden aus den Figurenblättern (Posen siehe
## FigureSheets); im Kampf einheitlich auf Figures.BATTLE_SCALE.
static func hero_battle_frame(id: String, frame: int, anim := "idle") -> Texture2D:
	return Figures.picture(id, anim, frame)
