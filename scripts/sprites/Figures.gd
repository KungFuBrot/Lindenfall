class_name Figures
extends RefCounted
## Alle Figuren des Spiels: Helden, Helens Wolf, Dorfbewohner, 13 Gegner und
## 4 Bosse aus den selbst gebackenen Blättern in assets/figures (Werkzeug:
## tools/figures). Zwischen zwei Bildnummern liegen gebackene Zwischenbilder, damit
## Bewegungen fließen. Nur TURNING hat drei Zeilen (seitlich, von vorn, von hinten). Alle Figuren blicken nach rechts, der Kampf spiegelt die Helden.
##
## Die Blätter sind feiner gezeichnet als die Spielfläche (960 x 540), jedes Bild ist
## einzeln beschnitten. Nach außen zählt trotzdem alles in Spielpixeln: das Blatt
## bekommt beim Laden eine entsprechend kleinere Rechengröße, und "margin" ergänzt
## den leeren Rand. Maße und Bildzahlen stehen in FigureSheets.gd.

const DIR := "res://assets/figures/"
const ROWS := {"side": 0, "down": 1, "up": 2}
const TURNING := ["stand", "walk", "lope"]
const GAIT := {"wolf": "lope"}   # so schnell wie Helen läuft, galoppiert ein Wolf

static var _cache := {}   # "id/anim" -> Bilder je Zeile und gebackenem Bild
static var _table := {}   # "id/anim" -> Lage der Bilder im Blatt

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
		_table[key] = Marshalls.base64_to_raw(info["at"])
	var made: Dictionary = _cache[key]
	var k := _baked(info, frame) + row * int(info.get("m", info["n"]))
	if made.has(k):
		return made[k]
	var res: float = info["res"]
	var t: PackedByteArray = _table[key]
	var v := []
	for i in 6:
		v.append(t.decode_s16(k * 12 + i * 2) / res)
	var at := AtlasTexture.new()
	at.atlas = sheet(id, anim)
	at.region = Rect2(v[0], v[1], v[2], v[3])
	at.margin = Rect2(v[4], v[5], float(info["w"]) - v[2], float(info["h"]) - v[3])
	at.set_meta("foot", float(info["foot"]))
	# Abstand der Fußlinie von der Unterkante des Ausschnitts (Fx.UNIT_SHADER_CODE)
	at.set_meta("drop", v[5] + v[3] - float(info["h"]) * 0.5 - float(info["foot"]))
	at.set_meta("sheet", Vector2(info["size"][0], info["size"][1]) / res)
	made[k] = at
	return at

## Ausschnitt eines Bildes in Spielpixeln (Köpfe in der Gruppenleiste).
static func crop(id: String, anim: String, part: Rect2) -> Texture2D:
	var full := picture(id, anim, 0) as AtlasTexture
	var have := Rect2(full.margin.position, full.region.size)
	var cut := part.intersection(have)
	var at := AtlasTexture.new()
	at.atlas = full.atlas
	at.region = Rect2(full.region.position + cut.position - have.position, cut.size)
	at.margin = Rect2(cut.position - part.position, part.size - cut.size)
	return at

## Lädt ein Blatt und verkleinert seine Rechengröße auf Spielpixel.
static func sheet(id: String, anim: String) -> Texture2D:
	var tex: Texture2D = Fx.fetch(path(id, anim))
	if not tex.has_meta("fine"):
		var info := _info(id, anim)
		tex.set_meta("fine", true)
		RenderingServer.texture_set_size_override(tex.get_rid(), roundi(info["size"][0] / float(info["res"])), roundi(info["size"][1] / float(info["res"])))
	return tex

## Vergisst die Blätter dieser Figuren, damit der Speicher nicht mit jedem Kampf
## wächst. Was noch zu sehen ist, bleibt bestehen, solange es jemand hält.
static func release(ids: Array) -> void:
	for id: String in ids:
		for anim: String in FigureSheets.DATA.get(id, {}):
			_cache.erase(id + "/" + anim)
			Fx.forget(path(id, anim))

## Lässt eine Bildfolge endlos laufen; fps = Bildnummern je Sekunde.
static func play(s: Sprite2D, id: String, anim: String, fps: float) -> Tween:
	var n := float(frames(id, anim))
	var tw := s.create_tween().set_loops()
	tw.tween_method(func(f: float): s.texture = picture(id, anim, f), 0.0, n, n / fps)
	return tw

## Abstand der Fußlinie von der Bildmitte in Spielpixeln.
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
	return picture(id, GAIT.get(id, "walk") if walking else "stand", frame, int(ROWS.get(dir, 0)))
