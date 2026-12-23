class_name Figures
extends RefCounted
## Alle Figuren des Spiels: Helden, Dorfbewohner, 13 Gegner und 4 Bosse aus den
## selbst gebackenen Blättern in assets/figures (Werkzeug: tools/figures).
## Zwischen zwei Bildnummern liegen gebackene Zwischenbilder, damit Bewegungen
## fließen. Nur "stand" und "walk" haben drei Zeilen
## (seitlich, von vorn, von hinten). Alle Figuren blicken nach rechts, der
## Kampf spiegelt die Helden. Ein Blattpixel ist immer ein Bildschirmpixel. Maße und Bildzahlen stehen in FigureSheets.gd.

const DIR := "res://assets/figures/"
const ROWS := {"side": 0, "down": 1, "up": 2}

static var _cache := {}   # "id/anim" -> Bilder je Zeile und gebackenem Bild

static func _info(id: String, anim: String) -> Dictionary:
	return (FigureSheets.DATA.get(id, {}) as Dictionary).get(anim, {})

## Nummer des gebackenen Bildes. "frame" ist die Bildnummer der Choreografie und
## darf gebrochen sein: 3.5 ist das Zwischenbild von 3 und 4.
static func _baked(info: Dictionary, frame: float) -> int:
	return mini(int(fposmod(frame, float(info["n"])) * int(info.get("sub", 1)) + 0.01), int(info.get("m", info["n"])) - 1)

static func path(id: String, anim: String) -> String:
	return DIR + "%s_%s.png" % [id, anim]

## Dateien aller Blätter einer Figur.
static func paths(id: String) -> Array:
	return (FigureSheets.DATA[id] as Dictionary).keys().map(func(anim: String) -> String: return path(id, anim))

## Bild einer Figur; unbekannte Haltungen zeigen den Leerlauf.
static func picture(id: String, anim: String, frame: float, row := 0) -> Texture2D:
	var info := _info(id, anim)
	if info.is_empty():
		if anim == "idle":
			return null
		return picture(id, "idle", frame, 0)
	var key := id + "/" + anim
	if not _cache.has(key):
		_cache[key] = {}
	var made: Dictionary = _cache[key]
	var m: int = info.get("m", info["n"])
	var k := _baked(info, frame) + row * m
	if made.has(k):
		return made[k]
	# Gespeichert ist nur der bemalte Ausschnitt; "margin" ergänzt den leeren Rand,
	# damit Mitte und Fußlinie bei allen Blättern gleich liegen.
	var cut: Array = info.get("cut", [0, 0, info["w"], info["h"]])
	var cols: int = info.get("cols", m)
	var at := AtlasTexture.new()
	at.atlas = Fx.fetch(path(id, anim))
	at.region = Rect2((k % cols) * int(cut[2]), (k / cols) * int(cut[3]), cut[2], cut[3])
	at.margin = Rect2(cut[0], cut[1], int(info["w"]) - int(cut[2]), int(info["h"]) - int(cut[3]))
	at.set_meta("foot", float(info["foot"]))
	made[k] = at
	return at

## Lässt eine Bildfolge endlos laufen; fps = Bildnummern je Sekunde.
static func play(s: Sprite2D, id: String, anim: String, fps: float) -> Tween:
	var n := float(frames(id, anim))
	var tw := s.create_tween().set_loops()
	tw.tween_method(func(f: float): s.texture = picture(id, anim, f), 0.0, n, n / fps)
	return tw

## Abstand der Fußlinie von der Bildmitte in Blattpixeln.
static func foot(tex: Texture2D) -> float:
	return float(tex.get_meta("foot", tex.get_height() * 0.5))

## Anzahl der Bildnummern (nicht der gebackenen Zwischenbilder).
static func frames(id: String, anim: String) -> int:
	var info := _info(id, anim)
	if info.is_empty():
		info = _info(id, "idle")
	return maxi(int(info.get("n", 1)), 1)

## Ankerpunkt eines Bildes ab der Bildmitte: "tip" (Klingen- oder Stabspitze,
## Mündung) oder "face" (Augen).
static func anchor(id: String, anim: String, frame: float, name: String) -> Vector2:
	var info := _info(id, anim)
	var list: Array = info.get(name, [])
	if list.is_empty():
		return Vector2.ZERO
	var p: Array = list[mini(_baked(info, frame), list.size() - 1)]
	return Vector2(p[0], p[1])

## Figur auf der Karte. dir: "side" | "up" | "down".
static func field(id: String, walking: bool, frame: float, dir: String) -> Texture2D:
	return picture(id, "walk" if walking else "stand", frame, int(ROWS.get(dir, 0)))
