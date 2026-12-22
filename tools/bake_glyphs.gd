extends SceneTree
## Backt die großen Schriftzeichen des Kampfes als Pinselschrift nach
## assets/glyphs/ (ink_<code>.png = Strich, ink_<code>_o.png = dunkler Rand).
##   godot --headless --path . --script tools/bake_glyphs.gd
## Grundlage ist das 16x16-Raster der Spielschrift: benachbarte Punkte werden zu
## Strichen verbunden, deren Breite wie bei einem Pinsel schwankt. Gesucht werden
## alle chinesischen Zeichen in scripts/.

const N := 256
const OUT := "res://assets/glyphs/"

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var font: FontFile = load("res://assets/fonts/DotGothic16.ttf")
	var signs := {}
	_collect("res://scripts", signs)
	for code: int in signs:
		var dots := _dots(font, code)
		if dots.is_empty():
			push_error("Zeichen fehlt in der Schrift: " + String.chr(code))
			continue
		var ink := _brush(dots, code)
		_save(ink, 0.0).save_png(OUT + "ink_%x.png" % code)
		_save(ink, 5.5).save_png(OUT + "ink_%x_o.png" % code)
	print("%d Zeichen gebacken" % signs.size())
	quit()

func _collect(dir: String, signs: Dictionary) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			for line in FileAccess.get_file_as_string(dir + "/" + f).split("\n"):
				if line.strip_edges().begins_with("#"):
					continue
				for c in line:
					if c.unicode_at(0) >= 0x4e00 and c.unicode_at(0) <= 0x9fff:
						signs[c.unicode_at(0)] = true
	for d in DirAccess.get_directories_at(dir):
		_collect(dir + "/" + d, signs)

## Gesetzte Rasterpunkte des Zeichens.
func _dots(font: FontFile, code: int) -> Dictionary:
	var ts := TextServerManager.get_primary_interface()
	var rid: RID = font.get_rids()[0]
	# Zehnfach gerendert: ein Rasterpunkt ist 10 x 10 Bildpunkte, gelesen wird seine Mitte.
	const CELL := 10
	var size := Vector2i(16 * CELL, 0)
	var glyph := ts.font_get_glyph_index(rid, 16 * CELL, code, 0)
	ts.font_render_glyph(rid, size, glyph)
	var page := ts.font_get_glyph_texture_idx(rid, size, glyph)
	if glyph == 0 or page < 0:
		return {}
	var img := ts.font_get_texture_image(rid, size, page)
	var uv := ts.font_get_glyph_uv_rect(rid, size, glyph)
	var dots := {}
	var ink := func(x: int, y: int) -> float:
		if x < 0 or y < 0 or x >= int(uv.size.x) or y >= int(uv.size.y):
			return 0.0
		var c := img.get_pixel(int(uv.position.x) + x, int(uv.position.y) + y)
		return c.r if img.get_format() == Image.FORMAT_L8 else c.a
	# Rand des Bildes (Weichzeichnung) überspringen: erste gefüllte Zeile und Spalte
	var x0 := 0
	while x0 < int(uv.size.x) and not range(int(uv.size.y)).any(func(y: int) -> bool: return ink.call(x0, y) > 0.5):
		x0 += 1
	var y0 := 0
	while y0 < int(uv.size.y) and not range(int(uv.size.x)).any(func(x: int) -> bool: return ink.call(x, y0) > 0.5):
		y0 += 1
	for y in 17:
		for x in 17:
			if ink.call(x0 + x * CELL + CELL / 2, y0 + y * CELL + CELL / 2) > 0.5:
				dots[Vector2i(x, y)] = true
	# mittig ins Feld rücken
	var lo := Vector2i(99, 99)
	var hi := Vector2i(-1, -1)
	for d: Vector2i in dots:
		lo = lo.min(d)
		hi = hi.max(d)
	var out := {}
	for d: Vector2i in dots:
		out[Vector2(d - lo) - Vector2(hi - lo) * 0.5] = true
	return out

## Abstand zum nächsten Strich in Bildpunkten (negativ = im Strich).
func _brush(dots: Dictionary, code: int) -> PackedFloat32Array:
	var f := PackedFloat32Array()
	f.resize(N * N)
	f.fill(99.0)
	var nz := FastNoiseLite.new()
	nz.seed = code
	nz.frequency = 0.045
	var step := 13.6
	for d: Vector2 in dots:
		for to: Vector2 in [Vector2(1, 0), Vector2(0, 1), Vector2(1, 1), Vector2(-1, 1), Vector2.ZERO]:
			if not dots.has(d + to):
				continue
			# Schräge nur, wo kein gerader Weg daneben liegt (sonst verklumpt es)
			if to.x != 0 and to.y != 0 and (dots.has(d + Vector2(to.x, 0)) or dots.has(d + Vector2(0, to.y))):
				continue
			if to == Vector2.ZERO and _near(dots, d) > 0:
				continue
			var a := _place(d, step)
			var b := _place(d + to, step)
			var ra := _width(dots, d, to)
			var rb := _width(dots, d + to, to)
			var box := Rect2(a, Vector2.ZERO).expand(b).grow(26.0)
			for y in range(maxi(int(box.position.y), 0), mini(int(box.end.y), N)):
				for x in range(maxi(int(box.position.x), 0), mini(int(box.end.x), N)):
					var p := Vector2(x, y)
					var t := 0.0 if a == b else clampf((p - a).dot(b - a) / a.distance_squared_to(b), 0.0, 1.0)
					var v := p.distance_to(a.lerp(b, t)) - lerpf(ra, rb, t)
					if v < f[y * N + x]:
						f[y * N + x] = v
	# Ausgefranste Kanten und trockene Borstenspuren
	for y in N:
		for x in N:
			var i := y * N + x
			if f[i] < 30.0:
				f[i] += nz.get_noise_2d(x, y) * 3.2 + nz.get_noise_2d(x * 4.0, y * 4.0) * 1.0
				var dry := nz.get_noise_2d(x * 0.55 + y * 0.18, y * 9.0 - x * 1.6)
				if dry > 0.42 and nz.get_noise_2d(x * 0.4 + 300.0, y * 0.4) > 0.02:
					f[i] = maxf(f[i], (dry - 0.42) * 20.0 - 1.0)
	return f

## Zeichenfeld -> Bild, leicht nach rechts steigend wie von Hand geschrieben
func _place(d: Vector2, step: float) -> Vector2:
	return Vector2(N * 0.5, N * 0.5) + Vector2(d.x * step + d.y * 0.5, d.y * step - d.x * 1.15)

func _near(dots: Dictionary, d: Vector2) -> int:
	var n := 0
	for y in [-1, 0, 1]:
		for x in [-1, 0, 1]:
			if (x != 0 or y != 0) and dots.has(d + Vector2(x, y)):
				n += 1
	return n

## Strichbreite: Senkrechte kräftig, Waagerechte schmaler, freie Enden spitz
func _width(dots: Dictionary, d: Vector2, dir: Vector2) -> float:
	var w := 7.4 if dir.x == 0 else 5.0 if dir.y == 0 else 6.6
	# Freie Enden: oben und links setzt der Pinsel satt an, unten und rechts läuft er aus.
	if _near(dots, d) <= 1:
		w *= 0.25 if d.y > 1.0 or d.x > 3.0 else 1.45
	return w

func _save(f: PackedFloat32Array, grow: float) -> Image:
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			img.set_pixel(x, y, Color(1, 1, 1, clampf(0.5 - (f[y * N + x] - grow) * 0.6, 0.0, 1.0)))
	return img
