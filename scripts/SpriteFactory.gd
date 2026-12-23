class_name SpriteFactory
extends RefCounted
## Kleine Hilfstexturen, einmal gebaut und dann gemerkt: weiche Kreise, Verläufe,
## Vignette, Partikelbilder und drei gezeichnete Requisiten für die Karten.
## Die Figuren stehen in Figures, die 3D-Kulissen in scripts/hd2d.

const PARTICLES := "res://assets/kenney/particles/"

static var _cache := {}

## Partikelbild aus dem Kenney Particle Pack (CC0): Rauch, Feuer, Funken.
static func particle(name: String) -> Texture2D:
	return Fx.fetch(PARTICLES + name + ".png")

## Kreis, der zum Rand hin ausläuft.
static func circle(radius: int, color: Color) -> Texture2D:
	var key := "circle_%d_%s" % [radius, color.to_html()]
	if _cache.has(key):
		return _cache[key]
	var t: Texture2D
	if radius > 8:
		t = radial(radius, [0.0, 1.0], [color, Color(color, 0.0)])
	else:   # so kleine Punkte setzt der Verlauf der Engine neben die Mitte
		var img := _img(radius * 2, radius * 2)
		for y in radius * 2:
			for x in radius * 2:
				var d := Vector2(x - radius + 0.5, y - radius + 0.5).length()
				if d < radius:
					img.set_pixel(x, y, Color(color, color.a * (1.0 - d / radius)))
		t = _tex(img)
	_cache[key] = t
	return t

## Kreisförmiger Verlauf von der Mitte (0) zum Rand (1); hard = ohne Übergänge.
static func radial(radius: int, stops: Array, colors: Array, hard := false) -> GradientTexture2D:
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT if hard else Gradient.GRADIENT_INTERPOLATE_LINEAR
	g.offsets = PackedFloat32Array(stops)
	g.colors = PackedColorArray(colors)
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = radius * 2
	t.height = radius * 2
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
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

## Pfändungsbescheid: angenageltes Papier mit Textzeilen und rotem Siegel (klebt
## an den Haustüren, solange der Monopolfürst regiert).
const NOTICE := ["..n...", "pppppp", "pllllp", "pppppp", "plllpp", "pppppp", "pprrpp", "pppppp"]
const NOTICE_INK := {"p": Color(0.93, 0.90, 0.80), "l": Color(0.35, 0.35, 0.45),
	"r": Color(0.82, 0.18, 0.16), "n": Color(0.25, 0.22, 0.18)}

## Requisite der Plagen-Spuren (Field): "notice", "crack" oder "bones".
static func prop(kind: String) -> Texture2D:
	var key := "prop_" + kind
	if _cache.has(key):
		return _cache[key]
	var img: Image
	match kind:
		"notice":
			img = _img(6, 8)
			for y in 8:
				for x in 6:
					img.set_pixel(x, y, NOTICE_INK.get(NOTICE[y][x], Color(0, 0, 0, 0)))
		"crack":
			img = _img(9, 6)
			for p: Vector2i in [Vector2i(0, 1), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 3),
					Vector2i(4, 3), Vector2i(5, 2), Vector2i(5, 4), Vector2i(6, 4),
					Vector2i(7, 5), Vector2i(6, 1), Vector2i(8, 5)]:
				img.set_pixel(p.x, p.y, Color(0.10, 0.09, 0.14))
		"bones":
			img = _img(8, 5)
			for p: Vector2i in [Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(0, 0), Vector2i(4, 0)]:
				img.set_pixel(p.x, p.y, Color(0.88, 0.86, 0.78))
			for p: Vector2i in [Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 3), Vector2i(5, 3),
					Vector2i(6, 2), Vector2i(6, 4)]:
				img.set_pixel(p.x, p.y, Color(0.66, 0.63, 0.55))
	var t := _tex(img)
	_cache[key] = t
	return t

static func _tex(img: Image) -> ImageTexture:
	return ImageTexture.create_from_image(img)

static func _img(w: int, h: int) -> Image:
	return Image.create(w, h, false, Image.FORMAT_RGBA8)
