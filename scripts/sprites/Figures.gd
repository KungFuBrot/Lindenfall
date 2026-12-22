class_name Figures
extends RefCounted
## Alle Figuren des Spiels: Helden, Dorfbewohner, 13 Gegner und 4 Bosse aus den
## selbst gebackenen Blättern in assets/figures (Werkzeug: tools/figures).
## Spalten sind Einzelbilder; nur "stand" und "walk" haben drei Zeilen
## (seitlich, von vorn, von hinten). Alle Figuren blicken nach rechts, der
## Kampf spiegelt die Helden. Maße und Bildzahlen stehen in FigureSheets.gd.

## Ein Blattpixel ist im Kampf ein Bildschirmpixel, bei allen Figuren gleich.
const BATTLE_SCALE := 1.0

const DIR := "res://assets/figures/"
const ROWS := {"side": 0, "down": 1, "up": 2}

static var _cache := {}

static func _info(id: String, anim: String) -> Dictionary:
	return (FigureSheets.DATA.get(id, {}) as Dictionary).get(anim, {})

## Bild einer Figur; unbekannte Haltungen zeigen den Leerlauf.
static func picture(id: String, anim: String, frame: int, row := 0) -> Texture2D:
	var info := _info(id, anim)
	if info.is_empty():
		if anim == "idle":
			return null
		return picture(id, "idle", frame, 0)
	var col: int = posmod(frame, int(info["n"]))
	var key := "%s/%s/%d/%d" % [id, anim, col, row]
	if _cache.has(key):
		return _cache[key]
	var at := AtlasTexture.new()
	at.atlas = load(DIR + "%s_%s.png" % [id, anim])
	# Breite Folgen sind auf mehrere Zeilen umbrochen ("cols").
	var cols: int = info.get("cols", info["n"])
	at.region = Rect2((col % cols) * int(info["w"]), (row + col / cols) * int(info["h"]), int(info["w"]), int(info["h"]))
	at.set_meta("foot", float(info["foot"]))
	_cache[key] = at
	return at

## Abstand der Fußlinie von der Bildmitte in Blattpixeln.
static func foot(tex: Texture2D) -> float:
	return float(tex.get_meta("foot", tex.get_height() * 0.5))

static func frames(id: String, anim: String) -> int:
	var info := _info(id, anim)
	if info.is_empty():
		info = _info(id, "idle")
	return maxi(int(info.get("n", 1)), 1)

## Ankerpunkt eines Bildes ab der Bildmitte: "tip" (Klingen- oder Stabspitze,
## Mündung) oder "face" (Augen).
static func anchor(id: String, anim: String, frame: int, name: String) -> Vector2:
	var list: Array = _info(id, anim).get(name, [])
	if list.is_empty():
		return Vector2.ZERO
	var p: Array = list[posmod(frame, list.size())]
	return Vector2(p[0], p[1])

## Figur auf der Karte. dir: "side" | "up" | "down".
static func field(id: String, walking: bool, frame: int, dir: String) -> Texture2D:
	return picture(id, "walk" if walking else "stand", frame, int(ROWS.get(dir, 0)))
