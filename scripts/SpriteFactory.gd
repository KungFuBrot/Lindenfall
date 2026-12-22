class_name SpriteFactory
extends SpriteFactoryChars
## Oeffentliche Fassade (alle Aufrufe laufen ueber SpriteFactory.*):
## Beschwoerungen, Gegner/Bosse, Requisiten und kleine Hilfstexturen.
## Teil der SpriteFactory-Kette: SpriteFactoryLib > SpriteFactoryChars > SpriteFactory.

## Gegner-Sprites kommen aus dem CC0-Pack (4 animierte Frames pro Monster).
const ENEMY_FRAMES := 8

static func enemy(id: String) -> Texture2D:
	return enemy_frame(id, 0)

## Alle Gegner kommen aus den gebackenen Blättern (Figures) — dieselbe Hand wie
## die Helden, dieselbe Pixelgröße auf dem Bildschirm.
## anim: "idle" | "attack" | "roar" | "hit" | "down" | "taunt".
static func enemy_frame(id: String, frame: int, anim := "idle") -> Texture2D:
	return Figures.picture(id, anim, frame)

## ---------- Effekt-Texturen ----------

static func circle(radius: int, color: Color) -> Texture2D:
	var key := "circle_%d_%s" % [radius, color.to_html()]
	if _cache.has(key):
		return _cache[key]
	var s := radius * 2
	var img := _img(s, s)
	for y in s:
		for x in s:
			var d := Vector2(x - radius + 0.5, y - radius + 0.5).length()
			if d < radius:
				var c := color
				c.a *= clamp(1.0 - d / radius, 0.0, 1.0)
				img.set_pixel(x, y, c)
	var t := _tex(img)
	_cache[key] = t
	return t

## Weicher Bodenschatten (Ellipse) — gibt Kämpfern optische Tiefe.
static func shadow(rx: int, ry: int) -> Texture2D:
	var key := "shadow_%d_%d" % [rx, ry]
	if _cache.has(key):
		return _cache[key]
	var img := _img(rx * 2, ry * 2)
	for y in ry * 2:
		for x in rx * 2:
			var d := Vector2((x - rx + 0.5) / rx, (y - ry + 0.5) / ry).length()
			if d < 1.0:
				img.set_pixel(x, y, Color(0, 0, 0, 0.4 * (1.0 - d * d)))
	var t := _tex(img)
	_cache[key] = t
	return t

## Vertikaler Farbverlauf für stimmungsvolle Hintergründe.
static func gradient(w: int, h: int, top: Color, bottom: Color) -> Texture2D:
	var key := "grad_%d_%d_%s_%s" % [w, h, top.to_html(), bottom.to_html()]
	if _cache.has(key):
		return _cache[key]
	var img := _img(w, h)
	for y in h:
		var c := top.lerp(bottom, float(y) / (h - 1))
		for x in w:
			img.set_pixel(x, y, c)
	var t := _tex(img)
	_cache[key] = t
	return t

## Vignette: dunkler Rand, transparente Mitte — moderner Kino-Look.
static func vignette(w: int, h: int, strength := 0.55) -> Texture2D:
	var key := "vig_%d_%d_%.2f" % [w, h, strength]
	if _cache.has(key):
		return _cache[key]
	var img := _img(w, h)
	var center := Vector2(w / 2.0, h / 2.0)
	for y in h:
		for x in w:
			var d := (Vector2(x, y) - center).length() / (center.length())
			var a: float = clampf((d - 0.55) / 0.45, 0.0, 1.0)
			img.set_pixel(x, y, Color(0, 0, 0, a * a * strength))
	var t := _tex(img)
	_cache[key] = t
	return t

## Geisterschädel für die „Armee der Verdammten“ des Knochenkönigs.
static func skull() -> Texture2D:
	if _cache.has("skull"):
		return _cache["skull"]
	var img := _img(12, 12)
	var bone_c := Color(0.92, 0.90, 0.98)
	var dark := Color(0.18, 0.06, 0.28)
	img.fill_rect(Rect2i(1, 1, 10, 7), bone_c)
	for p in [Vector2i(1, 1), Vector2i(10, 1), Vector2i(1, 7), Vector2i(10, 7)]:
		img.set_pixel(p.x, p.y, Color(0, 0, 0, 0))
	# Glühende Augenhöhlen + Nasenloch
	img.fill_rect(Rect2i(3, 3, 2, 2), dark)
	img.fill_rect(Rect2i(7, 3, 2, 2), dark)
	img.set_pixel(3, 3, Color(1.0, 0.3, 0.2))
	img.set_pixel(7, 3, Color(1.0, 0.3, 0.2))
	img.fill_rect(Rect2i(5, 5, 2, 1), dark)
	# Kiefer mit Zahnlücken
	img.fill_rect(Rect2i(3, 8, 6, 3), bone_c)
	for tx in [4, 6, 8]:
		img.set_pixel(tx, 9, dark)
	var t := _tex(img)
	_cache["skull"] = t
	return t

## Spitzer Eissplitter für den Eissturm des Frostkolosses.
static func shard() -> Texture2D:
	if _cache.has("shard"):
		return _cache["shard"]
	var img := _img(7, 12)
	var widths := [1, 2, 3, 3, 3, 3, 2, 2, 2, 1, 1, 1]
	for y in 12:
		var w: int = widths[y]
		var x0 := 3 - w / 2
		for x in w:
			img.set_pixel(x0 + x, y, Color(0.75, 0.90, 1.0) if x == 0 else Color(0.50, 0.72, 0.95))
	img.set_pixel(3, 0, Color(0.96, 1.0, 1.0))
	var t := _tex(img)
	_cache["shard"] = t
	return t

## Kleiner Knochen für den Knochensturm des Bosses.
static func bone() -> Texture2D:
	if _cache.has("bone"):
		return _cache["bone"]
	var img := _img(10, 4)
	var c := Color(0.92, 0.90, 0.82)
	img.fill_rect(Rect2i(1, 1, 8, 2), c)
	for p in [Vector2i(0, 0), Vector2i(0, 3), Vector2i(9, 0), Vector2i(9, 3)]:
		img.set_pixel(p.x, p.y, c)
	var t := _tex(img)
	_cache["bone"] = t
	return t

## ---------- Feld-Dekoration (HD-2D-Detailschicht) ----------

# Kleine Requisiten als Row-Art: Wandfackel, Eiskristall, Leuchtpilz.
const PROP_ART := {
	"torch": {
		"map": {"y": Color(1.0, 0.95, 0.55), "o": Color(1.0, 0.62, 0.15),
			"r": Color(0.85, 0.30, 0.08), "m": Color(0.30, 0.28, 0.32),
			"h": Color(0.42, 0.28, 0.14), "H": Color(0.30, 0.20, 0.10)},
		"rows": [
			"..yy..",
			".yyoy.",
			".yooo.",
			".ooro.",
			"..rr..",
			".mmmm.",
			"..hH..",
			"..hH..",
			"..hH..",
			"..hH..",
			".mmmm.",
			"......",
		]},
	"crystal": {
		"map": {"w": Color(0.92, 1.0, 1.0), "c": Color(0.55, 0.88, 1.0),
			"b": Color(0.25, 0.50, 0.85), "d": Color(0.15, 0.30, 0.60)},
		"rows": [
			"....w....",
			"...cw..c.",
			"...cc..cw",
			"..wccc.cc",
			"..cccc.cc",
			".ccwcccbc",
			".ccccbcbc",
			"ccbccbbc.",
			"cbbcbbbc.",
			".bbdbbd..",
			"..dbbd...",
			".........",
		]},
	"mushroom": {
		"map": {"v": Color(0.72, 0.45, 0.95), "l": Color(0.90, 0.75, 1.0),
			"d": Color(0.48, 0.25, 0.70), "s": Color(0.80, 0.78, 0.72)},
		"rows": [
			"..lvv..",
			".vvlvv.",
			".vdvvd.",
			"..ss...",
			"..ss.v.",
			"....lv.",
			"....s..",
		]},
	# Pfändungsbescheid: angenageltes Papier mit Textzeilen und rotem Siegel
	# (klebt an den Haustüren, solange der Monopolfürst regiert).
	"notice": {
		"map": {"p": Color(0.93, 0.90, 0.80), "l": Color(0.35, 0.35, 0.45),
			"r": Color(0.82, 0.18, 0.16), "n": Color(0.25, 0.22, 0.18)},
		"rows": [
			"..n...",
			"pppppp",
			"pllllp",
			"pppppp",
			"plllpp",
			"pppppp",
			"pprrpp",
			"pppppp",
		]},
}

## Requisiten-Sprite; flower0..flower3, tuft, pebble, crack, bones
## werden direkt gezeichnet, der Rest kommt aus PROP_ART.
static func prop(kind: String) -> Texture2D:
	if DTII_PROPS.has(kind):
		return dtii(DTII_PROPS[kind])
	var key := "prop_" + kind
	if _cache.has(key):
		return _cache[key]
	var img: Image
	if kind == "barrel":
		# Giftfass: grüner Blechkörper, rostige Ringe, blubbernder Überlauf
		img = _img(8, 10)
		img.fill_rect(Rect2i(1, 1, 6, 9), Color(0.28, 0.48, 0.24))
		img.fill_rect(Rect2i(1, 3, 6, 1), Color(0.42, 0.32, 0.18))
		img.fill_rect(Rect2i(1, 7, 6, 1), Color(0.42, 0.32, 0.18))
		img.fill_rect(Rect2i(2, 0, 4, 1), Color(0.55, 0.85, 0.30))
		img.set_pixel(1, 0, Color(0.55, 0.85, 0.30))
		img.set_pixel(2, 2, Color(0.38, 0.60, 0.30))
		img.set_pixel(2, 5, Color(0.38, 0.60, 0.30))
	elif kind == "coins":
		# Kleiner Münzhaufen
		img = _img(8, 5)
		var g1 := Color(1.0, 0.84, 0.30)
		var g2 := Color(0.80, 0.62, 0.16)
		img.fill_rect(Rect2i(1, 3, 6, 2), g2)
		img.fill_rect(Rect2i(2, 2, 4, 2), g1)
		img.set_pixel(3, 1, g1)
		img.set_pixel(4, 1, Color(1.0, 0.95, 0.65))
	elif kind == "sludge":
		# Giftschlamm-Pfütze
		img = _img(10, 5)
		var s1 := Color(0.30, 0.55, 0.20, 0.85)
		var s2 := Color(0.45, 0.75, 0.25, 0.85)
		img.fill_rect(Rect2i(1, 1, 8, 3), s1)
		img.set_pixel(0, 2, s1)
		img.set_pixel(9, 2, s1)
		img.set_pixel(3, 1, s2)
		img.set_pixel(6, 2, s2)
		img.set_pixel(4, 3, s2)
	elif PROP_ART.has(kind):
		var art: Dictionary = PROP_ART[kind]
		var rows: Array = art["rows"]
		img = _img(rows[0].length(), rows.size())
		for y in rows.size():
			for x in (rows[y] as String).length():
				var ch: String = rows[y][x]
				if art["map"].has(ch):
					img.set_pixel(x, y, art["map"][ch])
	elif kind.begins_with("flower"):
		img = _img(5, 6)
		var petal: Color = [Color(0.95, 0.92, 0.98), Color(0.90, 0.30, 0.35),
			Color(0.45, 0.55, 0.95), Color(0.95, 0.55, 0.75)][int(kind.substr(6)) % 4]
		img.set_pixel(2, 4, Color(0.20, 0.45, 0.20))
		img.set_pixel(2, 5, Color(0.20, 0.45, 0.20))
		for p: Vector2i in [Vector2i(2, 0), Vector2i(1, 1), Vector2i(3, 1), Vector2i(2, 2)]:
			img.set_pixel(p.x, p.y, petal)
		img.set_pixel(2, 1, Color(0.98, 0.85, 0.30))
	elif kind == "tuft":
		img = _img(6, 5)
		var g1 := Color(0.36, 0.66, 0.30)
		var g2 := Color(0.24, 0.50, 0.22)
		for p: Vector2i in [Vector2i(1, 1), Vector2i(1, 2), Vector2i(3, 0), Vector2i(3, 1),
				Vector2i(3, 2), Vector2i(5, 1), Vector2i(5, 2)]:
			img.set_pixel(p.x, p.y, g1)
		for p: Vector2i in [Vector2i(0, 3), Vector2i(2, 3), Vector2i(4, 3), Vector2i(1, 4), Vector2i(3, 4)]:
			img.set_pixel(p.x, p.y, g2)
	elif kind == "pebble":
		img = _img(6, 4)
		img.fill_rect(Rect2i(1, 1, 3, 2), Color(0.50, 0.47, 0.52))
		img.set_pixel(2, 0, Color(0.60, 0.57, 0.62))
		img.fill_rect(Rect2i(4, 2, 2, 2), Color(0.42, 0.39, 0.45))
	elif kind == "crack":
		img = _img(9, 6)
		var dk := Color(0.10, 0.09, 0.14)
		for p: Vector2i in [Vector2i(0, 1), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 3),
				Vector2i(4, 3), Vector2i(5, 2), Vector2i(5, 4), Vector2i(6, 4),
				Vector2i(7, 5), Vector2i(6, 1), Vector2i(8, 5)]:
			img.set_pixel(p.x, p.y, dk)
	elif kind == "bones":
		img = _img(8, 5)
		var bc := Color(0.88, 0.86, 0.78)
		var bd := Color(0.66, 0.63, 0.55)
		for p: Vector2i in [Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(0, 0), Vector2i(4, 0)]:
			img.set_pixel(p.x, p.y, bc)
		for p: Vector2i in [Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 3), Vector2i(5, 3),
				Vector2i(6, 2), Vector2i(6, 4)]:
			img.set_pixel(p.x, p.y, bd)
	elif kind == "icecrack":
		img = _img(9, 6)
		var ic := Color(0.85, 0.95, 1.0, 0.85)
		for p: Vector2i in [Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 3), Vector2i(3, 3),
				Vector2i(4, 2), Vector2i(5, 2), Vector2i(6, 3), Vector2i(4, 4), Vector2i(7, 4)]:
			img.set_pixel(p.x, p.y, ic)
	else:
		img = _img(2, 2, Color.MAGENTA)
	var t := _tex(img)
	_cache[key] = t
	return t
