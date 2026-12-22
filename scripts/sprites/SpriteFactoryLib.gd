class_name SpriteFactoryLib
## Kleinteile für Effekte: prozedurale Texturen, Partikel (Kenney) und einzelne
## Requisiten aus dem CC0-Pack "Dungeon Tileset II" von 0x72. Figuren stehen in
## Figures, die 3D-Kulissen in scripts/hd2d.

static var _cache := {}

## ---------- Dungeon Tileset II (CC0, 0x72) ----------

const DTII := "res://assets/dtii/frames/"

# Lädt einen Einzelframe als Textur (gecacht). name z. B. "skelet_idle_anim_f0".
static func dtii(name: String) -> Texture2D:
	var key := "dtii_" + name
	if _cache.has(key):
		return _cache[key]
	var t: Texture2D = load(DTII + name + ".png")
	_cache[key] = t
	return t

# Requisiten, die direkt aus DTII-Frames kommen (statt PROP_ART).
const DTII_PROPS := {
	"banner_red": "wall_banner_red", "banner_yellow": "wall_banner_yellow",
	"crate": "crate", "goo": "wall_goo",
}

## ---------- Kenney Particle Pack (CC0): weiche Rauch-/Feuer-/Blitztexturen ----------

const KPART := "res://assets/kenney/particles/"

static func particle(name: String) -> Texture2D:
	var key := "kp_" + name
	if _cache.has(key):
		return _cache[key]
	var t: Texture2D = load(KPART + name + ".png")
	_cache[key] = t
	return t

static func _tex(img: Image) -> ImageTexture:
	return ImageTexture.create_from_image(img)

## Dunkle 1px-Kontur um alle opaken Pixel — lässt Figuren deutlich hervortreten.
static func _outlined(img: Image, color := Color(0.06, 0.05, 0.09)) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	var out := _img(w + 2, h + 2)
	out.blit_rect(img, Rect2i(0, 0, w, h), Vector2i(1, 1))
	for y in h + 2:
		for x in w + 2:
			if out.get_pixel(x, y).a > 0.01:
				continue
			# Nachbarn im QUELLBILD prüfen, sonst frisst sich die Kontur fort.
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var sx: int = x - 1 + d.x
				var sy: int = y - 1 + d.y
				if sx >= 0 and sy >= 0 and sx < w and sy < h \
						and img.get_pixel(sx, sy).a > 0.35:
					out.set_pixel(x, y, color)
					break
	return out

static func _img(w: int, h: int, base := Color(0, 0, 0, 0)) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(base)
	return img

# Deterministisches Rauschen, damit Tiles lebendig, aber stabil aussehen.
static func _n(x: int, y: int, seed_: int) -> float:
	var h := (x * 374761393 + y * 668265263 + seed_ * 1274126177) & 0x7fffffff
	h = (h ^ (h >> 13)) * 1103515245 & 0x7fffffff
	return float(h % 1000) / 1000.0
