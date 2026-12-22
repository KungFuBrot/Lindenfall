class_name Arena3D
extends Node3D
## 3D-Bühne hinter dem Kampf (HD-2D): Hallenboden bis zum unteren Bildrand,
## Rückwand mit Tiefe, echte Lichter und Dunst. Die Kämpfer bleiben 2D-Sprites
## auf der Leinwand davor; `follow` führt die 3D-Kamera der 2D-Kamera nach, so
## dass die Figurenebene deckungsgleich bleibt und alles dahinter Parallax hat.
##
## Maße: 60 Bildpixel = 1 Einheit in der Figurenebene (z = 0, Bildmitte).
## Boden y = 0; die Füße der Kämpfer liegen zwischen z = -5 und z = 5.

const PX := 60.0
const FOV := 30.0
const PITCH := 14.0

var cam: Camera3D
var _home: Vector3

static func create(theme: String) -> Arena3D:
	var a := Arena3D.new()
	a.name = "Arena3D"
	a.set_meta("theme", theme)
	return a

func _ready() -> void:
	cam = Camera3D.new()
	cam.fov = FOV
	cam.near = 0.5
	cam.far = 90.0
	var dist := 270.0 / PX / tan(deg_to_rad(FOV * 0.5))
	var p := deg_to_rad(PITCH)
	_home = Vector3(0, sin(p), cos(p)) * dist
	cam.position = _home
	cam.rotation.x = -p
	add_child(cam)
	cam.make_current()
	match String(get_meta("theme")):
		"gold": _spire()
		"hate": _fortress()
		"void": _void()
		_: _smokeworks()
	# Ein Bannkreis der Gegner und einer der Helden: der Kampf ist ein Ritual.
	var foe: Color = {"gold": Color(1.0, 0.70, 0.26), "hate": Color(1.0, 0.24, 0.18), "void": Color(0.62, 0.44, 1.0)}.get(
		String(get_meta("theme")), Color(0.50, 1.0, 0.32))
	Kit3D.seal(self, ground(Vector2(222, 338)), 5.6, Color(foe, 0.85), 10, 46.0)
	Kit3D.seal(self, ground(Vector2(718, 322)), 5.0, Color(0.34, 0.66, 1.0, 0.55), 8, -52.0)

## Bildpunkt der 2D-Bühne -> Bodenpunkt der 3D-Bühne.
func ground(p: Vector2) -> Vector3:
	var v := Vector3((p.x - 480.0) / PX, (270.0 - p.y) / PX, 0.0)
	var ray := (cam.basis * Vector3(v.x, v.y, -_home.length())).normalized()
	return _home + ray * (-_home.y / ray.y) if ray.y < -0.01 else Vector3(v.x, 0, -9)

func follow(cam2d: Camera2D) -> void:
	var d := (cam2d.position + cam2d.offset - Vector2(480, 270)) / PX
	cam.position = _home + cam.basis * Vector3(d.x, -d.y, 0)
	cam.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(FOV * 0.5)) / maxf(cam2d.zoom.y, 0.2)))

## Geröll in zwei Streifen: vor der Rückwand und am vorderen Bildrand.
func _rubble(b: Kit3D.Builder, mat: Material, count: int, seed_: int, z0: float, z1: float, big := 0.7) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	for i in count:
		var s := r.randf_range(0.12, big) * r.randf_range(0.5, 1.0)
		b.boulder(mat, Vector3(r.randf_range(-11, 11), s * 0.15, r.randf_range(z0, z1)),
			Vector3(s * r.randf_range(1.0, 1.7), s, s * r.randf_range(0.9, 1.4)), seed_ + i, 5)

## Schmutz und Schatten auf dem Boden: große weiche Flecken brechen das
## Kachelmuster, zum vorderen Bildrand hin wird es dunkel.
func _grime(color: Color, seed_: int, count := 16) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	for i in count:
		var m := Kit3D.picture(SpriteFactory.particle("smoke_04" if i % 2 else "smoke_07"), Color(color, r.randf_range(0.35, 0.75)))
		var q := Kit3D.quad(self, Vector3(r.randf_range(-11, 11), 0.012 + i * 0.001, r.randf_range(-5.5, 7.0)),
			Vector2(r.randf_range(5, 10), r.randf_range(3, 5)), m)
		q.rotation = Vector3(-PI * 0.5, r.randf() * TAU, 0)
	for z in [6.5, 8.0]:
		var f := Kit3D.quad(self, Vector3(0, 0.04, z), Vector2(44, 7.0), Kit3D.picture(Fx.light_texture(), Color(color, 0.8)))
		f.rotation.x = -PI * 0.5

## Zauberzettel, die in Trauben an Rohren, Pfeilern und Mauern kleben.
func _charms(seed_: int, per: int, posts: Array) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var out := []
	for p: Vector3 in posts:
		for i in per / 4 + 1:
			out.append([p + Vector3(r.randf_range(-0.34, 0.34), r.randf_range(1.5, 4.2), 0.05 + i * 0.012), r.randf_range(0.55, 0.85), r.randf_range(-0.16, 0.16)])
	return out

## Spinnenlilien in Trupps vor der Rückwand und am vorderen Bildrand.
func _lilies(seed_: int, tint: Color, spots: Array) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var m := FieldShaders.make(FieldShaders.GRASS, {"tex": Kit3D.tex("lily"), "noise_tex": FieldShaders.noise(), "cloud": 0.0})
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(m)
	for a in [0.2, 1.8]:
		var u := Vector3(cos(a), 0, sin(a)) * 0.5
		for v: Array in [[-u, Vector2(0, 1)], [u + Vector3.UP, Vector2(1, 0)], [u, Vector2(1, 1)], [-u, Vector2(0, 1)], [-u + Vector3.UP, Vector2(0, 0)], [u + Vector3.UP, Vector2(1, 0)]]:
			st.set_normal(Vector3.UP)
			st.set_uv(v[1])
			st.set_color(Color.WHITE)
			st.add_vertex(v[0])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = st.commit()
	var items := []
	for s: Array in spots:
		for i in int(s[2]):
			var a := r.randf() * TAU
			var d := sqrt(r.randf()) * float(s[1])
			var k := r.randf_range(0.75, 1.25)
			items.append(Transform3D(Basis(Vector3.UP, r.randf() * 0.8 - 0.4).scaled(Vector3(k, k, k)), (s[0] as Vector3) + Vector3(cos(a) * d * 1.7, 0, sin(a) * d * 0.6)))
	mm.instance_count = items.size()
	for i in items.size():
		mm.set_instance_transform(i, items[i])
		mm.set_instance_color(i, tint.lerp(Color(tint.r, tint.g * 0.7, tint.b * 0.8), r.randf()))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

## Heller Lichtfleck auf dem Boden (wo eine Lampe hinfällt).
func _pool(at: Vector3, size: float, color: Color) -> void:
	var q := Kit3D.quad(self, at + Vector3(0, 0.042, 0), Vector2(size, size * 0.8), Kit3D.picture(Fx.light_texture(), color, true))
	q.rotation.x = -PI * 0.5

## ---------- Schlotwerk: Kesselhalle mit Felsdurchbruch ----------
func _smokeworks() -> void:
	Kit3D.environment(self, Color(0.02, 0.025, 0.02), Color(0.44, 0.60, 0.66), 0.27, Color(0.06, 0.13, 0.12), 0.030)
	Kit3D.sun(self, Vector3(-52, 38, 0), Color(0.62, 0.86, 1.0), 0.26)
	var b := Kit3D.Builder.new()
	var glows := []
	var lights: Array[Vector3] = []
	var plate := Kit3D.surface("plate", Color(0.80, 0.78, 0.74))
	var dark := Kit3D.surface("plate", Color(0.42, 0.40, 0.38))
	var copper := Kit3D.surface("plate", Color(0.95, 0.60, 0.38), {"metallic": 0.35})
	var red := Kit3D.surface("plate", Color(0.90, 0.34, 0.24))
	var beam := Kit3D.surface("plate", Color(0.78, 0.66, 0.50))
	var stone := Kit3D.surface("flagstone", Color(0.72, 0.68, 0.62))
	var wall := Kit3D.surface("brick", Color(0.55, 0.52, 0.48))
	var rock := Kit3D.surface("rock", Color(1.0, 0.86, 0.72))
	# Boden: Platten vorn, Betonstreifen hinter der Giftrinne.
	b.box(plate, Vector3(0, -0.25, 3.0), Vector3(34, 0.5, 13.0))
	b.box(stone, Vector3(0, -0.25, -8.3), Vector3(34, 0.5, 5.4))
	b.box(dark, Vector3(0, -0.02, -3.45), Vector3(34, 0.20, 0.30))
	b.box(dark, Vector3(0, -0.02, -5.70), Vector3(34, 0.20, 0.30))
	# Steg über die Rinne, mit Geländer
	b.box(Kit3D.surface("wood", Color(0.8, 0.7, 0.6)), Vector3(1.0, 0.10, -4.6), Vector3(2.6, 0.14, 3.0), Basis(Vector3.UP, PI * 0.5))
	# Rückwand mit Durchbruch: links und rechts Mauer, dazwischen Fels
	b.box(wall, Vector3(-9.6, 4.5, -10.4), Vector3(11.0, 9.0, 0.8))
	b.box(wall, Vector3(10.2, 4.5, -10.4), Vector3(11.0, 9.0, 0.8))
	b.box(wall, Vector3(0.4, 8.2, -10.4), Vector3(9.4, 1.8, 0.8))
	var nz := FastNoiseLite.new()
	nz.frequency = 0.22
	b.relief(rock, Rect2(-8, -15, 17, 6.5), 0.32, func(x: float, z: float) -> float:
		return clampf((-9.4 - z) * 2.6, -0.5, 9.0) + nz.get_noise_2d(x * 2.0, z * 5.0) * 1.7 - 0.4)
	for i in 7:
		b.boulder(rock, Vector3(-3.6 + i * 1.35, 0.15, -9.3 + (i % 3) * 0.5),
			Vector3(1.5, 1.0 + (i % 2) * 0.5, 1.2), 40 + i)
	for x in [-4.1, 5.0]:
		b.box(dark, Vector3(x, 4.5, -9.9), Vector3(0.7, 9.0, 0.7))
	for y in [3.6, 6.9]:
		b.box(dark, Vector3(-9, y, -9.8), Vector3(9.6, 0.3, 0.4))
		b.box(dark, Vector3(10, y, -9.8), Vector3(9.6, 0.3, 0.4))
	# Kessel links: liegende Trommel mit Feuerluke, Rohre nach oben
	b.cyl(copper, Vector3(-9.2, 0.0, -7.6), 1.55, 3.6, 28)
	b.lathe(copper, Vector3(-9.2, 3.6, -7.6), [Vector2(1.55, 0), Vector2(1.35, 0.45), Vector2(0.75, 0.85), Vector2(0.45, 0.95), Vector2(0.45, 5.0)], 28)
	for y in [0.35, 1.8, 3.3]:
		b.cyl(dark, Vector3(-9.2, y, -7.6), 1.63, 0.16, 28)
	b.pipe(copper, Vector3(-8.0, 3.0, -7.2), Vector3(-5.2, 3.0, -8.6), 0.24)
	b.pipe(copper, Vector3(-5.2, 0.0, -8.6), Vector3(-5.2, 9.0, -8.6), 0.30)
	b.pipe(dark, Vector3(-6.3, 0.0, -9.2), Vector3(-6.3, 9.0, -9.2), 0.42)
	b.pipe(copper, Vector3(-16, 5.4, -8.9), Vector3(-5.2, 5.4, -8.9), 0.28)
	b.cyl(dark, Vector3(-5.2, 2.3, -8.6), 0.42, 0.2)
	b.cyl(dark, Vector3(-5.2, 5.0, -8.6), 0.44, 0.2)
	# Förderturm rechts: roter Tank im Stahlgerüst
	var t := Vector3(7.0, 0, -7.4)
	b.lathe(red, t, [Vector2(0, 0.4), Vector2(0.95, 0.4), Vector2(1.05, 1.0), Vector2(1.05, 10.0)], 26)
	for y in [1.1, 3.6, 6.1]:
		b.cyl(dark, t + Vector3(0, y, 0), 1.11, 0.22, 26)
	for sx in [-1.45, 1.45]:
		for sz in [-1.2, 1.2]:
			b.box(beam, t + Vector3(sx, 4.5, sz), Vector3(0.24, 9.0, 0.24))
	for y in [0.4, 2.9, 5.4, 7.9]:
		for sz in [-1.2, 1.2]:
			b.box(beam, t + Vector3(0, y, sz), Vector3(3.3, 0.22, 0.22))
		for sx in [-1.45, 1.45]:
			b.box(beam, t + Vector3(sx, y, 0), Vector3(0.22, 0.22, 2.6))
		b.beam(beam, t + Vector3(-1.4, y, 1.2), t + Vector3(1.4, y + 2.5, 1.2), 0.13)
		b.beam(beam, t + Vector3(1.4, y, 1.2), t + Vector3(-1.4, y + 2.5, 1.2), 0.13)
	# Fässer und Kisten
	for p: Array in [[-11.4, -5.9, 0.0], [10.6, -6.2, 0.0], [11.4, -5.8, 0.0], [10.95, -6.0, 0.92]]:
		b.lathe(red if p[0] > 0 else copper, Vector3(p[0], p[2], p[1] - 0.8), [Vector2(0, 0), Vector2(0.36, 0), Vector2(0.38, 0.3),
			Vector2(0.41, 0.33), Vector2(0.38, 0.36), Vector2(0.38, 0.6), Vector2(0.41, 0.63), Vector2(0.36, 0.92), Vector2(0, 0.92)], 16)
	b.box(Kit3D.surface("wood"), Vector3(4.4, 0.45, -8.7), Vector3(0.9, 0.9, 0.9), Basis(Vector3.UP, 0.4))
	# Ein verrußtes Torii vor dem Felsdurchbruch: hier war einmal ein Schrein.
	Shrine.torii(b, Kit3D.surface, Vector3(0.5, 0, -7.9), 4.6, 5.0, Color(0.78, 0.22, 0.13), 0.05, 0.02)
	Shrine.rope(b, Kit3D.surface, Vector3(-1.5, 3.2, -7.75), Vector3(2.5, 3.2, -7.85), 0.26, 0.22)
	for q: Array in [[Vector3(-2.9, 0, -7.2), 1.25], [Vector3(3.9, 0, -7.3), 1.25]]:
		lights.append(Shrine.toro(b, Kit3D.surface, q[0], q[1], Color(0.62, 1.0, 0.34), int(q[1] * 7.0)))
	for i in 4:
		Shrine.jizo(b, Kit3D.surface, Vector3(-7.0 + i * 0.62, 0, -6.35 - (i % 2) * 0.2), 0.92 + (i % 3) * 0.12, i + 3)
	Shrine.lampions(b, Vector3(-5.2, 4.7, -8.0), Vector3(-1.6, 5.0, -7.6), 3, 0.35, 0.26, glows)
	Shrine.lampions(b, Vector3(2.8, 5.0, -7.6), Vector3(5.6, 4.9, -6.4), 3, 0.30, 0.26, glows)
	_rubble(b, rock, 26, 7, -9.0, -6.2, 0.6)
	_rubble(b, stone, 14, 77, 4.8, 7.5, 0.35)
	b.commit(self)
	for f: Vector3 in lights:
		glows.append([f + Vector3(0, 0, 0.3), Color(0.55, 1.0, 0.30, 0.45), 2.6])
	Kit3D.halos(self, glows)
	Shrine.ofuda(self, _charms(31, 16, [Vector3(-5.2, 0, -8.25), Vector3(-9.2, 0, -5.95), Vector3(5.6, 0, -6.1), Vector3(8.4, 0, -6.1)]))
	_grime(Color(0.05, 0.035, 0.02), 4)
	_pool(Vector3(4.6, 0, 0.5), 11.0, Color(1.0, 0.66, 0.34, 0.20))
	_pool(Vector3(-4.4, 0, 0.5), 10.0, Color(1.0, 0.62, 0.32, 0.13))
	# Giftbrühe in der Rinne: leuchtet von unten
	var sludge := Kit3D.quad(self, Vector3(0, -0.06, -4.6), Vector2(34, 2.2), Fx.liquid_material(Color(0.10, 0.30, 0.03), Color(0.62, 1.0, 0.20)))
	sludge.rotation.x = -PI * 0.5
	for x in [-6.5, 0.0, 6.5]:
		Kit3D.pulse(Kit3D.lamp(self, Vector3(x, 0.5, -4.6), Color(0.50, 1.0, 0.22), 5.0, 1.3), 2.6)
	Kit3D.motes(self, Vector3(0, 0.6, -4.6), Vector3(10, 0.3, 0.8), Color(0.6, 1.0, 0.3, 0.8), 26, 0.10, Vector3(0, 0.35, 0))
	# Feuerluke und Laternen
	Kit3D.quad(self, Vector3(-9.2, 1.05, -6.02), Vector2(0.95, 0.55), Kit3D.plain(Color(1.0, 0.45, 0.12), 2.6))
	Kit3D.halo(self, Vector3(-9.2, 1.0, -5.9), Color(1.0, 0.45, 0.15, 0.5), 3.6)
	Kit3D.flicker(Kit3D.lamp(self, Vector3(-9.0, 1.0, -5.0), Color(1.0, 0.48, 0.18), 7.0, 2.6))
	for p: Vector3 in [Vector3(0.4, 4.4, -9.1), t + Vector3(-0.2, 4.6, 1.5)]:
		Kit3D.quad(self, p, Vector2(0.2, 0.32), Kit3D.plain(Color(1.0, 0.72, 0.32), 3.0))
		Kit3D.halo(self, p, Color(1.0, 0.62, 0.25, 0.65), 2.4)
		Kit3D.flicker(Kit3D.lamp(self, p + Vector3(0, 0, 0.8), Color(1.0, 0.60, 0.28), 8.5, 3.0))
	Kit3D.smoke(self, Vector3(-9.2, 5.6, -7.0), Color(0.45, 0.45, 0.38, 0.35), 1.6)
	Cards.mist(self, Vector3(0, 1.2, -7.6), 26.0, Color(0.72, 0.72, 0.55, 0.10), 4, 4.0)
	Kit3D.shaft(self, Vector3(5.5, 9.5, -3.5), 13.0, 3.2, Color(0.6, 0.9, 1.0, 0.10), -28.0)
	Kit3D.shaft(self, Vector3(9.0, 9.5, -4.5), 13.0, 2.0, Color(0.6, 0.9, 1.0, 0.08), -28.0)

## ---------- Konzernturm: Marmorhalle über der nächtlichen Stadt ----------
func _spire() -> void:
	Kit3D.environment(self, Color(0.03, 0.03, 0.07), Color(0.50, 0.50, 0.82), 0.25, Color(0.10, 0.08, 0.18), 0.020)
	Kit3D.sun(self, Vector3(-48, 32, 0), Color(0.66, 0.72, 1.0), 0.24)
	var b := Kit3D.Builder.new()
	var marble := Kit3D.surface("marble", Color(0.80, 0.74, 0.68))
	var wall := Kit3D.surface("plaster", Color(0.40, 0.33, 0.28))
	var pillar := Kit3D.surface("plaster", Color(0.86, 0.78, 0.68))
	var gold := Kit3D.plain(Color(0.95, 0.68, 0.26), 0.0, 0.32, 0.75)
	var frame := Kit3D.plain(Color(0.10, 0.08, 0.07), 0.0, 0.5, 0.3)
	b.box(marble, Vector3(0, -0.25, 0), Vector3(34, 0.5, 22))
	# Stufe und Brüstung vor der Fensterfront
	b.box(pillar, Vector3(0, 0.15, -9.6), Vector3(34, 0.3, 3.0))
	b.box(gold, Vector3(0, 0.31, -8.12), Vector3(34, 0.05, 0.08))
	b.box(wall, Vector3(0, 0.75, -10.9), Vector3(34, 1.1, 0.5))
	b.box(wall, Vector3(0, 8.6, -10.9), Vector3(34, 1.6, 0.6))
	b.box(gold, Vector3(0, 1.33, -10.62), Vector3(34, 0.09, 0.12))
	b.box(gold, Vector3(0, 7.8, -10.55), Vector3(34, 0.12, 0.14))
	for i in 27:
		b.box(frame, Vector3(-13.0 + i, 4.6, -10.8), Vector3(0.07, 6.6, 0.1))
	for y in [3.4, 5.6]:
		b.box(frame, Vector3(0, y, -10.8), Vector3(34, 0.07, 0.1))
	for x in [-10.6, -6.2, -1.9, 2.4, 6.7, 11.0]:
		var p := Vector3(x, 0.3, -9.2)
		b.box(pillar, p + Vector3(0, 0.2, 0), Vector3(1.5, 0.4, 1.5))
		b.lathe(pillar, p + Vector3(0, 0.4, 0), [Vector2(0.62, 0), Vector2(0.66, 0.12), Vector2(0.52, 0.28), Vector2(0.46, 6.2),
			Vector2(0.62, 6.5), Vector2(0.72, 6.9)], 22)
		b.cyl(gold, p + Vector3(0, 0.62, 0), 0.54, 0.12, 22)
		b.cyl(gold, p + Vector3(0, 6.3, 0), 0.58, 0.14, 22)
	# Roter Läufer mit Goldsaum
	b.box(Kit3D.surface("plaster", Color(0.60, 0.09, 0.10)), Vector3(0.5, 0.015, 0), Vector3(3.0, 0.04, 17))
	for sx in [-1.0, 2.0]:
		b.box(gold, Vector3(sx, 0.02, 0), Vector3(0.09, 0.05, 17))
	# Torii-Gang über dem Läufer: der Turm ist der Schrein des Fuchses.
	var glows := []
	for i in 4:
		Shrine.torii(b, Kit3D.surface, Vector3(0.5, 0.0 if i < 2 else 0.3, -6.2 - i * 1.05), 4.4 - i * 0.22, 4.9 - i * 0.28)
	for x: float in [-8.4, -4.0, 4.55, 8.85]:
		Shrine.lampions(b, Vector3(x - 1.5, 5.4, -8.7), Vector3(x + 1.5, 5.4, -8.7), 3, 0.25, 0.25, glows, 2)
	for q: Vector3 in [Vector3(-2.7, 0, -5.9), Vector3(3.8, 0, -5.9)]:
		glows.append([Shrine.toro(b, Kit3D.surface, q, 1.25, Color(1.0, 0.72, 0.36), int(q.x)) + Vector3(0, 0, 0.3), Color(1.0, 0.66, 0.30, 0.5), 2.6])
	Kit3D.halos(self, glows)
	# Geldhaufen und Tresorkisten des Monopolfürsten
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for heap: Array in [[Vector3(-8.7, 0, -7.0), 1.5], [Vector3(-11.2, 0, -5.4), 1.1], [Vector3(9.0, 0, -7.2), 1.3], [Vector3(4.6, 0, -7.5), 0.8]]:
		for i in 90:
			var a := r.randf() * TAU
			var d := sqrt(r.randf()) * float(heap[1])
			var h := (1.0 - d / float(heap[1])) * float(heap[1]) * 0.62
			b.cyl(gold, (heap[0] as Vector3) + Vector3(cos(a) * d, h * r.randf(), sin(a) * d * 0.7), 0.16, 0.05, 8,
				Basis.from_euler(Vector3(r.randf_range(-0.7, 0.7), 0, r.randf_range(-0.7, 0.7))))
	for c: Array in [[Vector3(-7.0, 0.4, -7.7), 0.3], [Vector3(10.8, 0.4, -6.6), -0.4]]:
		b.box(Kit3D.surface("wood", Color(0.7, 0.5, 0.4)), c[0], Vector3(1.3, 0.8, 0.85), Basis(Vector3.UP, c[1]))
		for sx in [-0.5, 0.5]:
			b.box(gold, (c[0] as Vector3) + Basis(Vector3.UP, c[1]) * Vector3(sx, 0, 0), Vector3(0.12, 0.84, 0.89), Basis(Vector3.UP, c[1]))
	b.commit(self)
	_grime(Color(0.05, 0.03, 0.03), 6, 10)
	_pool(Vector3(4.6, 0, 0.0), 11.0, Color(1.0, 0.74, 0.42, 0.20))
	_pool(Vector3(-4.4, 0, 0.0), 11.0, Color(1.0, 0.74, 0.42, 0.16))
	# Stadt hinter dem Glas: zwei gemalte Ebenen in echter Entfernung
	_skyline("city/sky_a.png", -46.0, 30.0, 9.0, [Color(0.07, 0.08, 0.20), Color(0.42, 0.24, 0.34), Color(1.0, 0.66, 0.42)], 3, 1.5)
	_skyline("city/near.png", -30.0, 13.0, 3.0, [Color(0.035, 0.04, 0.09), Color(0.55, 0.34, 0.22), Color(1.0, 0.82, 0.48)], 3)
	# Kronleuchter
	for x in [-4.2, 4.6]:
		var c := Vector3(x, 5.5, -6.6)
		var cb := Kit3D.Builder.new()
		cb.cyl(gold, c, 0.04, 4.0, 6)
		cb.lathe(gold, c, [Vector2(0.0, -0.35), Vector2(0.25, -0.15), Vector2(0.12, 0.1), Vector2(0.05, 0.4)], 14)
		for i in 8:
			var a := TAU * i / 8
			var e := c + Vector3(cos(a), 0.12, sin(a)) * Vector3(0.95, 1, 0.95)
			cb.beam(gold, c, e, 0.05)
			cb.cyl(gold, e, 0.07, 0.06, 8)
			cb.cyl(Kit3D.plain(Color(1.0, 0.80, 0.45), 2.6), e + Vector3(0, 0.06, 0), 0.035, 0.22, 6)
		cb.commit(self, false)
		Kit3D.halo(self, c + Vector3(0, 0.2, 0.2), Color(1.0, 0.72, 0.36, 0.55), 4.4)
		Kit3D.lamp(self, c + Vector3(0, -0.3, 0.6), Color(1.0, 0.76, 0.44), 11.0, 3.0)
	Kit3D.lamp(self, Vector3(-8.6, 1.6, -5.2), Color(1.0, 0.74, 0.30), 5.0, 1.6)
	Kit3D.lamp(self, Vector3(0.5, 3.4, -4.4), Color(1.0, 0.70, 0.50), 6.5, 2.4)
	Kit3D.motes(self, Vector3(0, 3, -3), Vector3(10, 3, 4), Color(1.0, 0.84, 0.45, 0.7), 34, 0.07, Vector3(0.05, -0.18, 0))
	Kit3D.shaft(self, Vector3(-3.0, 9.0, -4.0), 12.0, 2.8, Color(1.0, 0.85, 0.55, 0.09), 22.0)
	Kit3D.shaft(self, Vector3(6.5, 9.0, -4.0), 12.0, 2.8, Color(1.0, 0.85, 0.55, 0.09), -22.0)
	Cards.mist(self, Vector3(0, 0.8, -6.5), 26.0, Color(1.0, 0.85, 0.6, 0.05), 4, 2.6)

## Gemalte Kulissenebene (assets/backdrops) als Reihe weit hinter der Bühne.
func _skyline(file: String, z: float, height: float, y: float, ramp: Array, count: int, blur := 1.0) -> void:
	var t: Texture2D = load("res://assets/backdrops/" + file)
	var w := height * t.get_width() / t.get_height()
	var m := Fx.scenery_material(t, ramp[0], ramp[1], ramp[2], 0.12, blur)
	for i in count:
		Kit3D.quad(self, Vector3((i - (count - 1) * 0.5) * w * 0.999, y, z), Vector2(w, height), m)

## ---------- Hassfestung: Burghof unter rotem Mond ----------
func _fortress() -> void:
	Kit3D.environment(self, Color(0.16, 0.05, 0.06), Color(0.60, 0.64, 0.82), 0.34, Color(0.20, 0.10, 0.10), 0.018)
	Kit3D.sun(self, Vector3(-46, 36, 0), Color(0.92, 0.84, 0.90), 0.36)
	var b := Kit3D.Builder.new()
	var stone := Kit3D.surface("flagstone", Color(0.62, 0.62, 0.68))
	var brick := Kit3D.surface("brick", Color(0.62, 0.61, 0.66))
	var iron := Kit3D.plain(Color(0.10, 0.09, 0.10), 0.0, 0.5, 0.5)
	var wood := Kit3D.surface("wood", Color(0.55, 0.42, 0.36))
	var glows := []
	b.box(stone, Vector3(0, -0.25, 0), Vector3(34, 0.5, 22))
	# Burgmauer mit Ziegelkappe, Tor in der Mitte, zwei Türme mit Stufendach
	var plaster := Kit3D.surface("plaster", Color(0.70, 0.64, 0.62))
	var timber := Kit3D.surface("wood", Color(0.34, 0.20, 0.17))
	var tiles := Color(0.46, 0.44, 0.52)
	for seg: Array in [[-9.0, 8.6], [10.0, 9.4]]:
		b.box(brick, Vector3(seg[0], 1.1, -10.0), Vector3(seg[1], 2.2, 1.4))
		b.box(plaster, Vector3(seg[0], 3.0, -10.0), Vector3(seg[1], 1.6, 1.0))
		for i in int(float(seg[1]) / 1.4):
			b.box(timber, Vector3(float(seg[0]) - float(seg[1]) * 0.5 + 0.7 + i * 1.4, 3.0, -9.48), Vector3(0.14, 1.6, 0.08))
		b.box(timber, Vector3(seg[0], 2.25, -9.44), Vector3(seg[1], 0.16, 0.14))
		Shrine.roof(b, Kit3D.surface, Vector3(seg[0], 3.75, -10.0), float(seg[1]) + 0.3, 2.3, 0.75, tiles, 0.25, 0.08)
	for x in [-3.7, 4.5]:
		b.box(brick, Vector3(x, 1.4, -9.7), Vector3(2.5, 2.8, 2.3))
		b.box(plaster, Vector3(x, 3.6, -9.7), Vector3(2.2, 1.7, 2.0))
		for u in 3:
			b.box(timber, Vector3(x - 1.0 + u, 3.6, -8.68), Vector3(0.16, 1.7, 0.08))
			if u < 2:
				b.box(Kit3D.plain(Color(1.0, 0.46, 0.18), 1.5), Vector3(x - 0.5 + u, 3.75, -8.69), Vector3(0.52, 0.62, 0.04))
				for g in 3:
					b.box(timber, Vector3(x - 0.66 + u + g * 0.16, 3.75, -8.66), Vector3(0.04, 0.62, 0.04))
		Shrine.roof(b, Kit3D.surface, Vector3(x, 4.4, -9.7), 3.9, 3.4, 0.95, tiles, 0.5, 0.42)
		b.box(plaster, Vector3(x, 5.7, -9.7), Vector3(1.5, 1.2, 1.4))
		Shrine.roof(b, Kit3D.surface, Vector3(x, 6.2, -9.7), 2.9, 2.6, 1.0, tiles, 0.45, 0.5)
	b.box(timber, Vector3(0.4, 4.15, -9.8), Vector3(6.0, 0.7, 1.2))
	Shrine.roof(b, Kit3D.surface, Vector3(0.4, 4.5, -9.6), 6.6, 3.0, 1.1, tiles, 0.45, 0.22)
	Shrine.rope(b, Kit3D.surface, Vector3(-2.0, 3.75, -8.9), Vector3(2.8, 3.75, -8.9), 0.30, 0.26)
	Shrine.lampions(b, Vector3(-6.2, 3.5, -8.3), Vector3(-2.6, 4.1, -7.9), 3, 0.25, 0.30, glows, 0)
	Shrine.lampions(b, Vector3(3.4, 4.1, -7.9), Vector3(7.0, 3.5, -8.3), 3, 0.25, 0.30, glows, 0)
	for i in 9:
		b.box(iron, Vector3(-1.9 + i * 0.58, 1.9, -9.8), Vector3(0.10, 3.8, 0.10))
	for y in [0.7, 1.7, 2.7]:
		b.box(iron, Vector3(0.4, y, -9.8), Vector3(5.2, 0.10, 0.12))
	# Palisaden und Speere
	for i in 9:
		var x := -12.0 + i * 0.52 if i < 5 else 8.6 + (i - 5) * 0.55
		b.lathe(wood, Vector3(x, 0, -7.6 + (i % 2) * 0.2), [Vector2(0.13, 0), Vector2(0.12, 1.7), Vector2(0.0, 2.2)], 8,
			Basis.from_euler(Vector3(0.25, 0, (i % 3 - 1) * 0.12)))
	_rubble(b, brick, 26, 21, -9.0, -6.0, 0.7)
	_rubble(b, stone, 12, 91, 4.8, 7.5, 0.35)
	# Feuerschalen
	var bowls := [Vector3(-6.2, 0, -7.4), Vector3(7.0, 0, -7.4)]
	for p: Vector3 in bowls:
		b.lathe(iron, p, [Vector2(0.35, 0), Vector2(0.10, 0.2), Vector2(0.09, 1.15), Vector2(0.55, 1.5), Vector2(0.62, 1.62), Vector2(0.45, 1.55), Vector2(0, 1.5)], 14)
	b.commit(self)
	for p: Vector3 in bowls:
		Kit3D.fire(self, p + Vector3(0, 1.6, 0), Color(1.0, 0.60, 0.28), 1.25, 9.0, 3.2)
	_grime(Color(0.05, 0.02, 0.025), 8)
	_pool(Vector3(4.8, 0, -0.5), 12.0, Color(1.0, 0.52, 0.28, 0.22))
	_pool(Vector3(-4.6, 0, -0.5), 11.0, Color(1.0, 0.46, 0.24, 0.17))
	# Banner an den Türmen
	Kit3D.halos(self, glows)
	for x in [-3.7, 4.5]:
		_banner(Vector3(x, 1.6, -8.2), Vector2(1.15, 2.9), Color(0.62, 0.05, 0.06), 0 if x < 0.0 else 7)
	for x in [-9.6, 10.4]:
		_banner(Vector3(x, 1.9, -9.0), Vector2(1.0, 2.6), Color(0.10, 0.07, 0.10), 6 if x < 0.0 else 4)
	Shrine.ofuda(self, _charms(47, 12, [Vector3(-2.35, -0.4, -8.4), Vector3(3.15, -0.4, -8.4)]))
	_lilies(9, Color(1.0, 0.82, 0.82), [[Vector3(-9.2, 0, -6.6), 1.3, 26], [Vector3(-4.6, 0, -7.4), 0.8, 12], [Vector3(5.6, 0, -7.3), 0.8, 12], [Vector3(9.6, 0, -6.5), 1.3, 26]])
	# Glut hinter dem Fallgitter: im Burghof brennt es
	Kit3D.halo(self, Vector3(0.4, 0.6, -14.5), Color(1.0, 0.42, 0.16, 0.85), 11.0)
	Kit3D.halo(self, Vector3(0.4, 3.0, -16.0), Color(0.75, 0.18, 0.12, 0.8), 14.0)
	# Himmel: Mond, Wolken und Bergkamm
	_skyline("cemetery/sky.png", -60.0, 30.0, 6.0, [Color(0.10, 0.02, 0.04), Color(0.50, 0.12, 0.12), Color(1.0, 0.62, 0.44)], 3)
	_skyline("cemetery/mountains.png", -45.0, 16.0, -1.0, [Color(0.05, 0.015, 0.03), Color(0.20, 0.05, 0.07), Color(0.42, 0.14, 0.13)], 3)
	Kit3D.motes(self, Vector3(0, 2.0, -2), Vector3(11, 2.5, 6), Color(1.0, 0.42, 0.14, 0.9), 40, 0.075, Vector3(-0.18, 0.35, 0))
	Kit3D.smoke(self, Vector3(-9.0, 3.6, -13.0), Color(0.20, 0.10, 0.11, 0.55), 3.2)
	Kit3D.smoke(self, Vector3(10.0, 3.6, -14.0), Color(0.20, 0.10, 0.11, 0.55), 3.6)
	Cards.mist(self, Vector3(0, 0.9, -7.8), 26.0, Color(0.85, 0.42, 0.38, 0.10), 4, 3.0)

func _banner(pos: Vector3, size: Vector2, color: Color, sign_ := 0) -> void:
	var q := Kit3D.quad(self, pos, size, Fx.cloth_material(color, sign_))
	(q.mesh as QuadMesh).subdivide_depth = 10
	(q.mesh as QuadMesh).subdivide_width = 4

## ---------- Die Leere: Bruchstück eines Bodens über dem Nichts ----------
func _void() -> void:
	Kit3D.environment(self, Color(0.075, 0.085, 0.12), Color(0.66, 0.72, 0.86), 0.28, Color(0.20, 0.23, 0.32), 0.030)
	Kit3D.sun(self, Vector3(-58, 28, 0), Color(0.80, 0.87, 1.0), 0.38)
	var b := Kit3D.Builder.new()
	var ash := Kit3D.surface("ash", Color(0.86, 0.88, 0.95))
	var dark := Kit3D.surface("ash", Color(0.42, 0.45, 0.55))
	var nz := FastNoiseLite.new()
	nz.frequency = 0.35
	# Scholle: vorn eben, hinten unregelmäßig abgebrochen
	b.relief(ash, Rect2(-16, -10, 32, 20), 0.4, func(x: float, z: float) -> float:
		var edge := -6.6 + nz.get_noise_1d(x * 1.6) * 2.4
		return nz.get_noise_2d(x * 1.5, z * 1.5) * 0.05 - smoothstep(0.0, 0.9, edge - z) * 9.0)
	var r := RandomNumberGenerator.new()
	r.seed = 12
	# Monolithen auf und hinter der Scholle
	for m: Array in [[-9.0, -6.2, 5.2, 0.16], [-6.6, -8.6, 7.5, -0.10], [-2.6, -12.0, 9.0, 0.08], [3.4, -13.0, 10.5, -0.07], [7.6, -8.4, 7.0, 0.12], [10.2, -6.0, 4.4, -0.2]]:
		var bs := Basis.from_euler(Vector3(0.05, r.randf() * 0.8, m[3]))
		b.boulder(dark if m[1] < -10.0 else ash, Vector3(m[0], float(m[2]) * 0.36, m[1]), Vector3(1.5, m[2], 1.2), int(m[2] * 10), 12)
		b.box(dark, Vector3(m[0], 0.1, m[1]), Vector3(1.6, 0.4, 1.3), bs)
	# Versunkene Torii stehen schief im Nichts.
	Shrine.torii(b, Kit3D.surface, Vector3(0.6, -0.5, -7.6), 4.6, 5.4, Color(0.62, 0.20, 0.20), -0.06, 0.05)
	Shrine.torii(b, Kit3D.surface, Vector3(-5.0, -1.6, -11.0), 3.6, 5.6, Color(0.48, 0.20, 0.24), 0.35, -0.16)
	Shrine.torii(b, Kit3D.surface, Vector3(6.2, -2.4, -12.5), 4.0, 6.2, Color(0.44, 0.20, 0.26), -0.3, 0.13)
	for i in 5:
		Shrine.jizo(b, Kit3D.surface, Vector3(-4.6 + i * 0.55, 0, -5.9 - (i % 2) * 0.25), 0.9 + (i % 3) * 0.14, i)
	_rubble(b, ash, 30, 3, -7.0, -5.0, 0.7)
	_rubble(b, ash, 14, 33, 4.8, 7.5, 0.4)
	b.commit(self)
	var silk := Color(0.80, 0.86, 1.0, 0.42)
	Shrine.webs(self, [[Vector3(0.6, 2.9, -7.45), 4.6, Vector3(0, -0.06, 0.2), silk], [Vector3(-7.8, 3.4, -6.4), 4.4, Vector3(0, 0.35, 0.5), silk],
		[Vector3(8.6, 3.0, -6.6), 4.2, Vector3(0, -0.4, 1.1), silk], [Vector3(-3.0, 5.6, -9.0), 5.0, Vector3(0, 0.1, 0.8), Color(silk, 0.26)]])
	_lilies(5, Color(1.0, 0.80, 0.84), [[Vector3(-6.4, 0, -5.4), 1.2, 22], [Vector3(6.8, 0, -5.6), 1.3, 24], [Vector3(2.6, 0, -6.0), 0.8, 9], [Vector3(-10.0, 0, -4.4), 1.0, 14]])
	_grime(Color(0.03, 0.035, 0.06), 9)
	_pool(Vector3(3.8, 0, -0.5), 12.0, Color(0.62, 0.74, 1.0, 0.20))
	_pool(Vector3(-4.4, 0, -0.5), 10.0, Color(0.62, 0.74, 1.0, 0.13))
	# Schwebende Brocken, die lautlos auf und ab treiben
	for i in 11:
		var fb := Kit3D.Builder.new()
		var s := r.randf_range(0.4, 1.6)
		fb.boulder(dark if i % 2 else ash, Vector3.ZERO, Vector3(s * 1.3, s, s), 200 + i, 7)
		var mi := fb.commit(self, false)
		mi.position = Vector3(-12.0 + i * 2.4, r.randf_range(2.2, 6.0), r.randf_range(-16, -8))
		var y := mi.position.y
		var tw := mi.create_tween().set_loops()
		var d := r.randf_range(4.0, 7.0)
		tw.tween_property(mi, "position:y", y + 0.35, d).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.parallel().tween_property(mi, "rotation:y", 0.4, d).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(mi, "position:y", y, d).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.parallel().tween_property(mi, "rotation:y", 0.0, d).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# Fahles Licht aus der Tiefe und ein Riss am Himmel
	Kit3D.halo(self, Vector3(0.6, 5.6, -30), Color(0.70, 0.80, 1.0, 0.75), 26.0)
	Kit3D.quad(self, Vector3(0.6, 5.6, -29), Vector2(0.28, 12.0), Kit3D.picture(Fx.light_texture(), Color(0.95, 0.98, 1.0), true)).rotation.z = 0.12
	for x in [-7.0, 0.5, 8.0]:
		Kit3D.pulse(Kit3D.lamp(self, Vector3(x, 1.8, -7.2), Color(0.62, 0.74, 1.0), 7.5, 1.7), 4.0)
	Kit3D.motes(self, Vector3(0, 2.5, -2), Vector3(11, 3, 6), Color(0.80, 0.88, 1.0, 0.6), 44, 0.07, Vector3(0, 0.12, 0))
	Cards.mist(self, Vector3(0, -0.2, -9.0), 28.0, Color(0.72, 0.78, 0.95, 0.20), 5, 5.0)
	Cards.mist(self, Vector3(0, 0.5, -5.8), 26.0, Color(0.72, 0.78, 0.95, 0.09), 4, 2.0)
	Kit3D.shaft(self, Vector3(-1.0, 10.0, -4.5), 13.0, 3.4, Color(0.75, 0.84, 1.0, 0.11), 14.0)
	Kit3D.shaft(self, Vector3(6.0, 10.0, -4.5), 13.0, 2.4, Color(0.75, 0.84, 1.0, 0.08), 14.0)
