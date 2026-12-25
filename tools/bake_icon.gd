extends SceneTree
## Baut das Symbol des Spiels aus Helens Porträt vor rotem Mond:
## icon.png und die Bilder für Android (assets/icon/).
##   godot --headless --path . --script tools/bake_icon.gd

const FACE := "res://assets/figures/face_serena.png"
const OUT := "res://assets/icon/"
const N := 432          # Android: 432 Punkte, davon sicher sichtbar die mittleren 288
const EDGE := 72


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var back := _night()
	var front := _face()
	back.save_png(OUT + "android_back.png")
	front.save_png(OUT + "android_front.png")
	_stencil(front).save_png(OUT + "android_mono.png")
	back.blend_rect(front, Rect2i(0, 0, N, N), Vector2i.ZERO)
	var whole := back.get_region(Rect2i(EDGE, EDGE, N - 2 * EDGE, N - 2 * EDGE))
	_framed(whole, 192).save_png(OUT + "android_192.png")
	_framed(whole, 256).save_png("res://icon.png")
	quit()


## Nachthimmel mit rotem Mond.
func _night() -> Image:
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	var middle := Vector2(216, 196)
	for y in N:
		for x in N:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(middle)
			var sky := Color(0.075, 0.07, 0.16).lerp(Color(0.02, 0.02, 0.06), clampf(d / 260.0, 0.0, 1.0))
			sky = sky.lerp(Color(0.62, 0.12, 0.10), 0.55 * exp(-maxf(d - 112.0, 0.0) / 26.0))
			var moon := Color(0.93, 0.30, 0.17).lerp(Color(0.72, 0.13, 0.11), clampf((y - 90.0) / 210.0, 0.0, 1.0))
			img.set_pixel(x, y, sky.lerp(moon, clampf(112.5 - d, 0.0, 1.0)))
	return img


func _face() -> Image:
	var face := Image.load_from_file(ProjectSettings.globalize_path(FACE))
	face.convert(Image.FORMAT_RGBA8)
	face.resize(roundi(face.get_width() * 0.8), roundi(face.get_height() * 0.8), Image.INTERPOLATE_LANCZOS)
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	img.blit_rect(face, Rect2i(Vector2i.ZERO, face.get_size()), Vector2i(32, 86))
	return img


## Einfarbige Fassung für eingefärbte Startbildschirme: Android wertet nur die
## Deckkraft aus, helle Stellen des Porträts werden also deckend.
func _stencil(front: Image) -> Image:
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var c := front.get_pixel(x, y)
			var moon := clampf(112.5 - Vector2(x + 0.5, y + 0.5).distance_to(Vector2(216, 196)), 0.0, 1.0) * 0.4
			var light := smoothstep(0.25, 0.75, c.get_luminance())
			img.set_pixel(x, y, Color(1, 1, 1, lerpf(moon, light, c.a)))
	return img


## Runde Ecken und feiner Goldrand, für alles außer dem Android-Startbildschirm.
func _framed(whole: Image, size: int) -> Image:
	var img: Image = whole.duplicate()
	img.resize(size, size, Image.INTERPOLATE_LANCZOS)
	var half := size * 0.5
	var corner := size * 0.14
	var gold := Color(0.93, 0.74, 0.42)
	for y in size:
		for x in size:
			var q := (Vector2(x + 0.5, y + 0.5) - Vector2(half, half)).abs() - Vector2.ONE * (half - 1.0 - corner)
			var d := q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0) - corner
			var c := img.get_pixel(x, y).lerp(gold, clampf(d + size / 64.0 + 0.5, 0.0, 1.0))
			c.a = clampf(0.5 - d, 0.0, 1.0)
			img.set_pixel(x, y, c)
	return img
