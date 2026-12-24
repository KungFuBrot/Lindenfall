class_name Land3D
extends Node3D
## Begehbare 3D-Welt des Feldmodus (HD-2D), gebaut aus den ASCII-Karten in
## MapData: Kachel (x, y) liegt auf x..x+1 / z..z+1, eine Figur ist rund 1,5
## hoch. Draußen Gelände mit Relief, Fluss, Bäumen und Häusern, drinnen Boden
## und Mauern je Schauplatz. Die Spielregeln (Schritte, Portale, Dialoge)
## bleiben in Field; hier steht nur, wie es aussieht.
##
## Alles, was die Sicht auf die Gruppe verdecken kann, trägt einen Shader mit
## "hero" (FieldShaders.VEIL) und wird um die Heldin herum durchlässig.

const FOV := 30.0
const DIST := 15.7             # so liegt ein Blattpixel auf einem Bildschirmpixel
const PITCH_OUT := 34.0
const PITCH_IN := 43.0
# Überstand des Geländes über den Kartenrand (links/rechts, oben, unten)
const EDGE := 12
const EDGE_N := 13
const EDGE_S := 7
const GRID := 3                # Geländepunkte je Kachel
const CELL := 14               # Kantenlänge der Bodenfelder

var map_id := ""
var map: Dictionary
var rows: Array
var w := 0
var h := 0
var pitch := PITCH_OUT
var cam: Camera3D
var focus := Vector3.ZERO      # geglätteter Blickpunkt
var _aware: Array[ShaderMaterial] = []
var _solid := {}
var glows: Array = []         # ruhige Lichthöfe, siehe Kit3D.halos
var _signs: Array = []         # Runen, siehe Cards.runes
var lit := Kit3D.Builder.new()   # leuchtende Teile (Lampions): ein Netz für die ganze Karte
var _hs := PackedFloat32Array()
var _hw := 0
var _hh := 0
var _splat: Texture2D
var rng := RandomNumberGenerator.new()
var staged := false            # Kulisse für Titel und Zwischenszenen (NightScene, Cinema)
var open_front := false        # ohne vorderen Waldrand: dort steht in Zwischenszenen die Kamera
var winter := false            # verschneit und fahl (Rückblenden)

static func create(id: String, snow := false) -> Land3D:
	var v := Land3D.new()
	v.winter = snow
	v.name = "Land3D"
	v.map_id = id
	v.map = MapData.get_map(id)
	v.rows = v.map["rows"]
	v.w = (v.rows[0] as String).length()
	v.h = v.rows.size()
	if not v.outdoor():
		v.pitch = PITCH_IN
	return v

func outdoor() -> bool:
	return map.get("ground", "grass") == "grass"

func _ready() -> void:
	rng.seed = map_id.hash()
	cam = Camera3D.new()
	cam.fov = FOV
	cam.near = 1.0
	cam.far = 70.0
	cam.rotation.x = -deg_to_rad(pitch)
	add_child(cam)
	cam.make_current()
	if outdoor():
		_build_outdoor()
	else:
		Dungeon3D.build(self)

## ---------- Schnittstelle für Field ----------

## Fußpunkt einer Figur auf der Kachel.
func spot(t: Vector2i) -> Vector3:
	return Vector3(t.x + 0.5, height(t.x + 0.5, t.y + 0.62), t.y + 0.62)

func height(x: float, z: float) -> float:
	if _hs.is_empty():
		return 0.0
	var fx := clampf((x + EDGE) * GRID, 0.0, _hw - 1.001)
	var fz := clampf((z + EDGE_N) * GRID, 0.0, _hh - 1.001)
	var i := int(fx)
	var j := int(fz)
	var a := lerpf(_hs[j * _hw + i], _hs[j * _hw + i + 1], fx - i)
	var b := lerpf(_hs[(j + 1) * _hw + i], _hs[(j + 1) * _hw + i + 1], fx - i)
	return lerpf(a, b, fz - j)

## Kamera und Schleier der Gruppe nachführen; "lead" schaut in Laufrichtung
## voraus, "snap" springt ohne Glättung.
func follow(target: Vector3, delta: float, lead := Vector3.ZERO, snap := false) -> void:
	var t := target + lead
	# Am Kartenrand bleibt die Kamera stehen; draußen darf sie weiter, dort
	# geht das Gelände hinter dem Rand weiter.
	var mx := 6.6 if outdoor() else 6.2
	t.x = clampf(t.x, mx, w - mx)
	t.z = clampf(t.z, 4.2, h - (3.4 if outdoor() else 3.2))
	t.y = 0.75
	focus = t if snap else focus.lerp(t, 1.0 - exp(-7.0 * delta))
	cam.position = focus + cam.basis.z * DIST
	var hero := target + Vector3(0, 0.75, 0)
	for m in _aware:
		m.set_shader_parameter("hero", hero)

## Schleier abschalten (Titelbild: dort läuft niemand hinter die Bäume).
func unveil() -> void:
	for m in _aware:
		m.set_shader_parameter("hero", Vector3(0, -500, 0))

## ---------- Material ----------

## Oberfläche wie Kit3D.surface, aber mit Schleier.
func solid(tex: String, tint := Color.WHITE, rough := -1.0, metal := 0.0) -> ShaderMaterial:
	var key := "%s_%s_%.2f_%.2f" % [tex, tint.to_html(), rough, metal]
	if not _solid.has(key):
		var m := Fx.material(FieldShaders.SOLID, {"tex": Kit3D.tex(tex), "tex_n": Kit3D.tex(tex + "_n"),
			"tint": tint, "rough": float(Kit3D.ROUGH.get(tex, 0.95)) if rough < 0.0 else rough, "metal": metal, "snow": float(winter)})
		m.set_meta("span", float(Kit3D.SPAN.get(tex, 2.0)))
		_solid[key] = m
		_aware.append(m)
		if tint != Color.WHITE:
			Kit3D.share_ink(m, solid(tex, Color.WHITE, rough, metal), tint)
	return _solid[key]

func aware(m: ShaderMaterial) -> ShaderMaterial:
	_aware.append(m)
	return m

## Flach auf dem Boden liegendes Bild (Riss, Knochen, Lichtfleck).
func decal(tex: Texture2D, place: Vector3, size: Vector2, tint := Color.WHITE, additive := false,
		pixelig := false) -> MeshInstance3D:
	var q := Kit3D.quad(self, place + Vector3(0, 0.035 + rng.randf() * 0.01, 0), size,
		Kit3D.picture(tex, tint, additive, pixelig))
	q.rotation.x = -PI * 0.5
	return q

## ---------- Karte lesen ----------

func at(x: int, y: int) -> String:
	if y < 0 or y >= h or x < 0 or x >= w:
		return ""
	return (rows[y] as String)[x]

## Außerhalb der Karte läuft das Gelände des Randes weiter.
func beyond(x: int, y: int) -> String:
	var cx := clampi(x, 0, w - 1)
	var c := at(cx, clampi(y, 0, h - 1))
	if map_id == "world" and y >= h - 1 and (cx == 11 or cx == 12) and x == cx:
		return "w"   # der Fluss verlässt das Tal durch eine Schlucht
	if map_id == "world" and ((y == 11 and x >= 16 and x <= 19) or (y == 2 and x >= 17 and x <= 19)):
		return "g"   # Vorplatz von Schlotwerk und Konzernturm, frei von Fels
	return c

func noise2(x: int, y: int) -> float:
	return fposmod(sin(x * 12.9898 + y * 78.233) * 43758.5453, 1.0)

## ---------- Draußen ----------

func _build_outdoor() -> void:
	var village := map_id == "town"
	# Mondnacht: kaltes Streiflicht, blauer Dunst; Wärme kommt nur aus Fenstern,
	# Laternen und Feuern, Magie leuchtet türkis und violett.
	Kit3D.environment(self, Color(0.05, 0.07, 0.14), Color(0.40, 0.50, 0.86), 0.62,
		Color(0.15, 0.20, 0.34) if village else Color(0.14, 0.17, 0.32), 0.026)
	Kit3D.sun(self, Vector3(-44, -50, 0), Color(0.62, 0.76, 1.0), 1.15, 38.0)
	_build_terrain()
	_plant_trees()
	if not winter:
		_plant_grass()
	if map_id == "world":
		_river()
		_landmarks()
	else:
		_village()
	if winter:
		_snowfall()
		lit.commit(self, false)
		Kit3D.halos(self, glows)
	else:
		_mystic()

## Dichter Schneefall, schräg im Wind.
func _snowfall() -> void:
	for far in 2:
		var p := Kit3D.motes(self, Vector3(w * 0.5, 4.0, h * 0.55 + far * 3.0), Vector3(w * 0.7, 3.2, h * 0.5), Color(0.92, 0.95, 1.0, 0.95),
			240 if far == 0 else 120, 0.07 if far == 0 else 0.13, Vector3(-0.75, -1.15, 0.1))
		p.lifetime = 5.0
		p.spread = 14.0

const PATHY := ["p", "b", "D", "T", "V", "X"]
const ROCKY := ["m", "F", "C"]

func _build_terrain() -> void:
	var cw := w + EDGE * 2
	var ch := h + EDGE_N + EDGE_S
	var cells := Image.create(cw, ch, false, Image.FORMAT_RGBA8)
	var caps := Image.create(cw, ch, false, Image.FORMAT_RF)
	var sick: bool = map_id == "world" and not GameState.boss_defeated
	for cy in ch:
		for cx in cw:
			var x := cx - EDGE
			var y := cy - EDGE_N
			var c := beyond(x, y)
			var water := c == "w" or c == "b"
			var toxic := 0.0
			if sick and not water and (beyond(x - 1, y) == "w" or beyond(x + 1, y) == "w"):
				toxic = 0.75
			cells.set_pixel(cx, cy, Color(1.0 if PATHY.has(c) else 0.0, 1.0 if water else 0.0,
				1.0 if ROCKY.has(c) else 0.0, toxic))
			# Fels vor begehbarem Boden bleibt niedrig, sonst verdeckt er ihn.
			var d := 0
			while d < 9 and ROCKY.has(beyond(x, y - d)) and y - d >= -1:
				d += 1
			caps.set_pixel(cx, cy, Color(6.0 if y - d < 0 or d >= 9 else maxf(d - 0.35, 0.0) * (0.30 if y >= h - 1 else 0.72), 0, 0))
	var broad := cells.duplicate() as Image
	broad.resize(maxi(cw / 3, 1), maxi(ch / 3, 1), Image.INTERPOLATE_TRILINEAR)
	_hw = cw * GRID + 1
	_hh = ch * GRID + 1
	broad.resize(cw * GRID, ch * GRID, Image.INTERPOLATE_CUBIC)
	var fine := cells.duplicate() as Image
	fine.resize(cw * GRID, ch * GRID, Image.INTERPOLATE_CUBIC)
	caps.resize(cw * GRID, ch * GRID, Image.INTERPOLATE_BILINEAR)
	cells.resize(cw * 8, ch * 8, Image.INTERPOLATE_CUBIC)
	_splat = ImageTexture.create_from_image(cells)
	var nz := FastNoiseLite.new()
	nz.seed = 7
	nz.frequency = 0.16
	nz.fractal_octaves = 3
	_hs.resize(_hw * _hh)
	for j in _hh:
		var z := float(j) / GRID - EDGE_N
		for i in _hw:
			var x := float(i) / GRID - EDGE
			var pi := mini(i, _hw - 2)
			var pj := mini(j, _hh - 2)
			var s := fine.get_pixel(pi, pj)
			var n := nz.get_noise_2d(x * 1.6, z * 1.6)
			var y := n * 0.12 * (1.0 - s.r) - 0.05 * smoothstep(0.3, 0.7, s.r)
			if s.b > 0.02:
				var k := smoothstep(0.34, 0.62, s.b + n * 0.16)
				var up := 1.35 + n * 1.1 + maxf(broad.get_pixel(pi, pj).b - 0.55, 0.0) * 9.0
				y += k * minf(up, caps.get_pixel(pi, pj).r + n * 0.4)
			y -= 0.95 * smoothstep(0.36, 0.72, s.g)
			if map_id == "town" and z > h - 1.0:
				y -= minf((z - h + 1.0) * 0.55, 3.2)   # das Dorf liegt auf einer Kuppe
			_hs[j * _hw + i] = y
	var mat := Fx.material(FieldShaders.TERRAIN, {
		"splat": _splat, "area": Vector4(-EDGE, -EDGE_N, cw, ch), "noise_tex": FieldShaders.noise(),
		"grass_tex": Kit3D.tex("grass"), "dirt_tex": Kit3D.tex("dirt"), "rock_tex": Kit3D.tex("rock"),
		"dirt_n": Kit3D.tex("dirt_n"), "rock_n": Kit3D.tex("rock_n"), "cloud": 0.30,
		"snow": float(winter), "rock_tint": Color(0.80, 0.80, 0.88), "grass_tint": Color(0.62, 0.74, 0.78), "dirt_tint": Color(0.82, 0.78, 0.84)})
	# In Feldern gebaut: jedes Feld rechnet nur mit den Lampen in seiner Nähe.
	for j0 in range(0, _hh - 1, CELL * GRID):
		for i0 in range(0, _hw - 1, CELL * GRID):
			_ground_cell(i0, j0, mini(CELL * GRID, _hw - 1 - i0), mini(CELL * GRID, _hh - 1 - j0), mat)

## Ein Geländefeld: nx mal nz Maschen ab Höhenpunkt (i0, j0).
func _ground_cell(i0: int, j0: int, nx: int, nz: int, mat: Material) -> void:
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var ix := PackedInt32Array()
	for j in range(j0, j0 + nz + 1):
		for i in range(i0, i0 + nx + 1):
			var c := j * _hw + i
			vs.append(Vector3(float(i) / GRID - EDGE, _hs[c], float(j) / GRID - EDGE_N))
			var l := _hs[c - 1] if i > 0 else _hs[c]
			var r := _hs[c + 1] if i < _hw - 1 else _hs[c]
			var u := _hs[c - _hw] if j > 0 else _hs[c]
			var d := _hs[c + _hw] if j < _hh - 1 else _hs[c]
			ns.append(Vector3(l - r, 2.0 / GRID, u - d).normalized())
	for j in nz:
		for i in nx:
			for o in [0, 1, nx + 2, 0, nx + 2, nx + 1]:
				ix.append(j * (nx + 1) + i + o)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_INDEX] = ix
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	add_child(mi)

## ---------- Pflanzen ----------

func _foliage(tex: String) -> ShaderMaterial:
	return aware(Fx.material(FieldShaders.FOLIAGE, {"tex": Kit3D.tex(tex), "snow": float(winter)}))

## Eine Blattkarte: Mitte, zwei Halbachsen, Normale nach außen, Tönung.
func _card(st: SurfaceTool, c: Vector3, u: Vector3, v: Vector3, n: Vector3, shade: float) -> void:
	var ps := [c - u - v, c + u - v, c + u + v, c - u + v]
	var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	for i in [0, 2, 1, 0, 3, 2]:
		st.set_color(Color(shade, shade, shade))
		st.set_normal(n)
		st.set_uv(uv[i])
		st.add_vertex(ps[i])

## Laubkrone aus Blattkarten auf mehreren Ballen.
func _crown(st: SurfaceTool, blobs: Array, per: int, size: float) -> void:
	var low := INF
	var high := -INF
	for b: Array in blobs:
		low = minf(low, b[0].y - b[1].y)
		high = maxf(high, b[0].y + b[1].y)
	for b: Array in blobs:
		for i in per:
			# gleichmäßig über die Kugel verteilt (Goldener Winkel)
			var t := (i + 0.5) / per
			var y := 1.0 - 2.0 * t
			var r := sqrt(1.0 - y * y)
			var a := i * 2.39996 + rng.randf() * 0.5
			var d := Vector3(cos(a) * r, y, sin(a) * r)
			var c: Vector3 = b[0] + d * b[1] * rng.randf_range(0.72, 1.0)
			# Karten zeigen zur Kamera hin, aber jede etwas anders verdreht.
			var face := (d + Vector3(0, 0.35, 1.1)).normalized()
			var u := Vector3.UP.cross(face).normalized().rotated(face, rng.randf() * TAU)
			var s := size * rng.randf_range(0.75, 1.15)
			_card(st, c, u * s * 0.5, face.cross(u) * s * 0.5, (d + Vector3(0, 0.25, 0)).normalized(),
				lerpf(0.52, 1.08, clampf((c.y - low) / (high - low), 0.0, 1.0)) * rng.randf_range(0.9, 1.08))

func _tree_mesh(kind: int, bark: Material, leaf: Material) -> ArrayMesh:
	var b := Kit3D.Builder.new()
	b.share = false   # die Farbe trägt hier die Tönung des Laubs
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		0, 1:
			var lean := 0.12 if kind == 0 else -0.08
			b.lathe(bark, Vector3.ZERO, [Vector2(0.24, -0.4), Vector2(0.17, 0.12), Vector2(0.12, 0.7), Vector2(0.09, 1.7)], 8,
				Basis(Vector3.BACK, lean))
			for i in 4:
				var a := i * 1.7 + kind
				b.beam(bark, Vector3(-lean, 1.1 + i * 0.12, 0), Vector3(cos(a) * 0.6, 1.9 + i * 0.1, sin(a) * 0.5), 0.07)
			var blobs := [[Vector3(0, 2.25, 0), Vector3(0.82, 0.70, 0.75)], [Vector3(-0.55, 1.75, 0.1), Vector3(0.55, 0.42, 0.5)],
				[Vector3(0.55, 1.80, 0.05), Vector3(0.55, 0.45, 0.5)]]
			if kind == 1:
				blobs = [[Vector3(0.1, 2.0, 0), Vector3(0.95, 0.62, 0.8)], [Vector3(-0.3, 2.55, -0.1), Vector3(0.55, 0.45, 0.5)]]
			_crown(st, blobs, 14 if kind == 0 else 19, 0.95)
		2, 3:
			var top := 3.3 if kind == 2 else 2.7
			b.lathe(bark, Vector3.ZERO, [Vector2(0.17, -0.4), Vector2(0.12, 0.1), Vector2(0.03, top - 0.2)], 7)
			var tiers := 7 if kind == 2 else 6
			for k in tiers:
				var f := float(k) / (tiers - 1)
				var y := lerpf(0.65, top - 0.25, f)
				var reach := lerpf(1.0, 0.20, f) * (1.0 if kind == 2 else 1.12)
				var n := 7 if k < tiers - 2 else 5
				for i in n:
					var a := TAU * i / n + k * 0.8 + rng.randf() * 0.3
					var out := Vector3(cos(a), 0, sin(a))
					var side := Vector3(-sin(a), 0, cos(a))
					var down := (out - Vector3(0, 0.62, 0)).normalized()
					_card(st, Vector3(0, y, 0) + down * reach * 0.52, side * reach * 0.50, -down * reach * 0.58,
						(out + Vector3(0, 0.55, 0)).normalized(), lerpf(0.62, 1.08, f) * rng.randf_range(0.88, 1.08))
			for i in 3:
				var a := i * PI / 3.0
				_card(st, Vector3(0, top - 0.02, 0), Vector3(cos(a), 0, sin(a)) * 0.20, Vector3(0, 0.30, 0), Vector3.UP, 1.1)
	var mesh := ArrayMesh.new()
	for m: Material in b._tools:
		var bt: SurfaceTool = b._tools[m]
		bt.generate_tangents()
		bt.set_material(m)
		bt.commit(mesh)
	st.set_material(leaf)
	st.commit(mesh)
	return mesh

## Verteilt ein Netz auf viele Plätze, alles in einem Zug: im Web zählt die
## Menge der Zeichenbefehle, nicht die der Blätter.
func _scatter(mesh: Mesh, places: Array, shadows := true) -> void:
	if places.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = places.size()
	for i in places.size():
		mm.set_instance_transform(i, places[i][0])
		mm.set_instance_color(i, places[i][1])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

## Liegt um diesen Punkt begehbarer Boden (zwei Kacheln weit)?
func _open_nearby(p: Vector3) -> bool:
	for y in range(int(p.z) - 1, int(p.z) + 3):
		for x in range(int(p.x) - 2, int(p.x) + 3):
			if MapData.is_walkable(map, Vector2i(x, y)):
				return true
	return false

func _plant_trees() -> void:
	var bark := Kit3D.surface("bark", Color(0.85, 0.78, 0.72))
	var leaf := _foliage("leaves")
	var needle := _foliage("needles")
	var places := [[], [], [], []]
	for y in range(-8, h + 3):
		for x in range(-6, w + 6):
			var inside := at(x, y) != ""
			var n := noise2(x, y)
			var c := beyond(x, y)
			var tree := c == "t"
			# Auf den Hängen der Weltkarte stehen Nadelbäume.
			var slope := map_id == "world" and c == "m" and n > 0.56 and (y < 1 or x < 1 or x >= w - 1 or y < 3)
			if not tree and not slope:
				continue
			if open_front and y >= h - 1:
				continue
			if tree and not inside and n > 0.72:
				continue
			var pos := Vector3(x + 0.5 + (n - 0.5) * 0.55, 0, y + 0.5 + (noise2(y, x) - 0.5) * 0.5)
			var size := 0.85 + noise2(x + 3, y) * 0.45
			var kind := int(n * 97.0) % 4
			if y >= h - 1:
				# Vorderer Waldrand steht tiefer und bleibt kleiner.
				pos.z += 0.8
				size *= 0.80
			if slope:
				kind = 2 + int(n * 31.0) % 2
				size *= 0.72
			pos.y = height(pos.x, pos.z) - 0.05
			if slope and pos.y < 0.4:
				continue
			var warm := noise2(x * 3, y + 5)
			var tint := Color(0.50, 0.74, 0.70).lerp(Color(0.86, 0.72, 0.62), warm) if kind < 2 \
				else Color(0.56, 0.76, 0.82).lerp(Color(0.66, 0.84, 0.74), warm)
			places[kind].append([Transform3D(Basis(Vector3.UP, (n - 0.5) * 1.2).scaled(Vector3(size, size * lerpf(0.92, 1.12, warm), size)), pos), tint])
	for k in 4:
		# Nur Bäume am Weg werfen Schatten: im dichten Randwald sieht man keinen,
		# er kostete aber auf schwacher Grafik ein Viertel der Bildzeit.
		var tree := _tree_mesh(k, bark, leaf if k < 2 else needle)
		var near := func(p: Array) -> bool: return _open_nearby((p[0] as Transform3D).origin)
		_scatter(tree, places[k].filter(near))
		_scatter(tree, places[k].filter(func(p: Array) -> bool: return not near.call(p)), false)

func _tuft_mesh(mat: Material, size: Vector2) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for a in [0.35, 2.0]:
		_card(st, Vector3(0, size.y * 0.5 - 0.02, 0), Vector3(cos(a), 0, sin(a)) * size.x * 0.5, Vector3(0, size.y * 0.5, 0), Vector3.UP, 1.0)
	st.set_material(mat)
	return st.commit()

func _plant_grass() -> void:
	var tall := aware(Fx.material(FieldShaders.GRASS, {"tex": Kit3D.tex("tuft"), "noise_tex": FieldShaders.noise(), "cloud": 0.3}))
	var bloom := aware(Fx.material(FieldShaders.GRASS, {"tex": Kit3D.tex("bloom"), "noise_tex": FieldShaders.noise(), "cloud": 0.3}))
	var tufts := []
	var reeds := []
	var flowers := []
	var hues := [Color(1.0, 0.92, 0.55), Color(1.0, 0.72, 0.80), Color(0.86, 0.86, 1.2), Color(1.15, 1.1, 1.05)]
	for y in range(-2, h + 2):
		for x in range(-3, w + 3):
			var c := beyond(x, y)
			if not (c in ["g", "t", "L", "p"]):
				continue
			var shore := c == "g" and (beyond(x + 1, y) == "w" or beyond(x - 1, y) == "w")
			var lush := noise2(x / 3 + 40, y / 3)
			for i in (2 if c == "p" else 7 + int(lush * 7.0)):
				var pos := Vector3(x + rng.randf(), 0, y + rng.randf())
				if c == "p":
					# nur am ausgefransten Wegrand
					var side := beyond(x + (1 if i else -1), y) != "p"
					if not side:
						continue
					pos.x = x + (rng.randf_range(0.82, 1.05) if i else rng.randf_range(-0.05, 0.18))
				pos.y = height(pos.x, pos.z)
				if pos.y < -0.16 and y < h - 1:
					continue
				var s := rng.randf_range(0.6, 1.25)
				var tint := Color(0.42, 0.62, 0.52).lerp(Color(0.72, 0.80, 0.60), rng.randf())
				tufts.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.7, 1.2), s)), pos), tint])
			if shore:
				for i in 5:
					var sx := x + (rng.randf_range(0.70, 0.98) if beyond(x + 1, y) == "w" else rng.randf_range(0.02, 0.30))
					var sp := Vector3(sx, 0, y + rng.randf())
					sp.y = height(sp.x, sp.z) - 0.03
					reeds.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.0, rng.randf_range(1.8, 3.0), 1.0)), sp),
						Color(0.78, 0.80, 0.42)])
			elif c == "g" and lush > 0.45:
				var hue: Color = hues[int(noise2(x / 2, y / 2 + 9) * 4.0) % 4]
				for i in int(lush * 4.0):
					var fp := Vector3(x + rng.randf(), 0, y + rng.randf())
					fp.y = height(fp.x, fp.z) + 0.10
					var fs := rng.randf_range(0.7, 1.2)
					flowers.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(fs, fs, fs)), fp), hue])
	# Rote Spinnenlilien wachsen in Trupps am Waldsaum und an den Wegen der Toten.
	var lily := aware(Fx.material(FieldShaders.GRASS, {"tex": Kit3D.tex("lily"), "noise_tex": FieldShaders.noise(), "cloud": 0.1}))
	var lilies := []
	for y in range(1, h):
		for x in range(0, w):
			if beyond(x, y) != "g" or noise2(x / 2 + 71, y / 2 + 13) < 0.56:
				continue
			var hem: bool = beyond(x - 1, y) in ["t", "m"] or beyond(x + 1, y) in ["t", "m"] or beyond(x, y - 1) in ["t", "m"] or beyond(x, y + 1) in ["t", "m", "p"]
			for i in (9 if hem else 2):
				var lp := Vector3(x + rng.randf(), 0, y + rng.randf())
				lp.y = height(lp.x, lp.z) + 0.02
				var ls := rng.randf_range(0.75, 1.2)
				lilies.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(ls, ls, ls)), lp), Color(1.0, 0.86, 0.86).lerp(Color(1.0, 0.62, 0.72), rng.randf())])
	_scatter(_tuft_mesh(lily, Vector2(0.44, 0.44)), lilies, false)
	_scatter(_tuft_mesh(tall, Vector2(0.44, 0.30)), tufts, false)
	_scatter(_tuft_mesh(tall, Vector2(0.34, 0.30)), reeds, false)
	_scatter(_tuft_mesh(bloom, Vector2(0.17, 0.17)), flowers, false)

## ---------- Weltkarte ----------

func _river() -> void:
	var clean: bool = GameState.boss_defeated
	var murk := Color(0.02, 0.10, 0.20) if clean else Color(0.05, 0.08, 0.02)
	var crest := Color(0.46, 0.86, 1.0) if clean else Color(0.42, 0.62, 0.14)
	var m := Fx.liquid_material(murk, crest, Vector2(0.0, 0.55))
	var q := Kit3D.quad(self, Vector3(12.0, -0.30, h * 0.5 + 3.0), Vector2(3.4, h + 9.0), m)
	q.rotation.x = -PI * 0.5
	# Wasserfall aus der Nordwand
	var f := Fx.liquid_material(murk.lightened(0.10), crest.lightened(0.25), Vector2(0.0, 2.6))
	f.set_shader_parameter("fall", 1.0)
	var top := height(12.0, 0.1) + 0.4
	var wall := Kit3D.quad(self, Vector3(12.0, top * 0.5 - 0.25, 1.12), Vector2(1.5, top + 0.4), f)
	wall.rotation.x = -0.10
	Kit3D.smoke(self, Vector3(12.0, -0.2, 1.5), Color(0.9, 0.95, 0.95, 0.35) if clean else Color(0.70, 0.75, 0.50, 0.35), 0.55, 10)
	var b := Kit3D.Builder.new()
	var rock := solid("rock", Color(0.86, 0.84, 0.82))
	for i in 5:
		b.boulder(rock, Vector3(11.0 + (i % 2) * 2.0 + rng.randf_range(-0.2, 0.2), -0.2, 1.3 + i * 0.35),
			Vector3(0.7, 0.6, 0.6) * rng.randf_range(0.7, 1.2), 300 + i, 6)
	for y in range(2, h - 1):
		if y != 5 and noise2(y, 77) > 0.35:
			b.boulder(rock, Vector3(10.98 if noise2(y, 3) > 0.5 else 13.02, -0.22, y + noise2(y, 8)),
				Vector3(0.45, 0.35, 0.40) * (0.7 + noise2(y, 5) * 0.8), 320 + y, 5)
	# Holzbrücke in Zeile 5
	var plank := solid("wood", Color(0.86, 0.72, 0.58))
	var post := solid("bark", Color(0.80, 0.68, 0.58))
	for i in 11:
		b.box(plank, Vector3(10.72 + i * 0.257, 0.05 + sin(PI * i / 10.0) * 0.05, 5.55), Vector3(0.235, 0.08, 1.05),
			Basis(Vector3.UP, (noise2(i, 4) - 0.5) * 0.05))
	for z in [5.02, 6.08]:
		b.beam(post, Vector3(10.6, -0.06, z), Vector3(13.4, -0.06, z), 0.13)
		for x in [10.7, 12.0, 13.3]:
			b.cyl(post, Vector3(x, -0.9, z), 0.07, 1.62, 7)
		b.beam(post, Vector3(10.7, 0.58, z), Vector3(12.0, 0.64, z), 0.06)
		b.beam(post, Vector3(12.0, 0.64, z), Vector3(13.3, 0.58, z), 0.06)
	b.commit(self)

func _landmarks() -> void:
	var b := Kit3D.Builder.new()
	# Lindenhain: drei Häuschen mit Tor davor
	_house(b, 0.95, 2.95, 1.35, 1.0, 0.95, Color(0.72, 0.42, 0.34), false)
	_house(b, 2.75, 2.95, 1.35, 1.0, 1.0, Color(0.46, 0.52, 0.62), false)
	_house(b, 1.95, 2.35, 1.2, 0.8, 1.35, Color(0.66, 0.38, 0.30), true)
	_gate_arch(b, Vector3(2.5, 0, 3.05))
	_smokeworks_front(b)
	_spire_front(b)
	_fortress_front(b)
	b.commit(self)
	_rift(Vector3(7.5, 0, 2.45))
	_fence(b, [Vector3(1.05, 0, 3.15), Vector3(1.75, 0, 3.15)])
	_fence(b, [Vector3(3.2, 0, 3.15), Vector3(3.95, 0, 3.15)])
	b.commit(self)

func _gate_arch(b: Kit3D.Builder, p: Vector3) -> void:
	Shrine.torii(b, solid, p, 1.0, 1.7)

## Altes Landhaus mit geschwungenem Ziegeldach: Vorderkante bei z, Breite, Tiefe, Wandhöhe, Dachfarbe.
func _house(b: Kit3D.Builder, x0: float, z: float, wide: float, deep: float, tall: float,
		roof_tint: Color, smoke := true, doors := []) -> void:
	var plaster := solid("plaster", Color(1.0, 0.94, 0.84))
	var beam := solid("wood", Color(0.46, 0.34, 0.27))
	var base := solid("flagstone", Color(0.80, 0.78, 0.76))
	var roof := solid("slate", roof_tint)
	var glass := Kit3D.ember(Color(1.0, 0.74, 0.36))
	var paper := Kit3D.ember(Color(0.80, 0.58, 0.32))
	var cloth := Color(0.10, 0.16, 0.34) if roof_tint.b > roof_tint.r else Color(0.50, 0.08, 0.08)
	var k := clampf(tall / 1.75, 0.55, 1.0)   # Maßstab der Einzelteile
	var cx := x0 + wide * 0.5
	var back := z - deep
	b.box(base, Vector3(cx, 0.08 * k, z - deep * 0.5), Vector3(wide + 0.10, 0.44 * k, deep + 0.10))
	b.box(plaster, Vector3(cx, tall * 0.5, z - deep * 0.5), Vector3(wide, tall, deep))
	# Balken: Ecken, Schwelle, Rähm, Ständer und Streben
	var t := 0.13 * k
	for y in [0.32 * k, tall - 0.07]:
		b.box(beam, Vector3(cx, y, z + 0.015), Vector3(wide + 0.04, t, 0.07))
	var bays := maxi(int(round(wide / (1.0 * k))), 2)
	for i in bays + 1:
		b.box(beam, Vector3(x0 + wide * i / bays, tall * 0.5 + 0.1, z + 0.02), Vector3(t, tall - 0.2, 0.08))
	for sx in [0, 1]:
		var ex: float = x0 + wide * sx
		var inner: float = ex + (wide / bays) * (1.0 if sx == 0 else -1.0)
		b.beam(beam, Vector3(ex, 0.4 * k, z + 0.02), Vector3(inner, tall - 0.15, z + 0.02), t * 0.75)
		for zz in [back, z - deep * 0.5, z]:
			b.box(beam, Vector3(ex, tall * 0.5 + 0.1, zz), Vector3(0.08, tall - 0.2, t))
	var rise := deep * 0.66
	var over := 0.34 * k
	var ridge := Vector3(cx, tall + rise, z - deep * 0.5)
	Shrine.roof(b, solid, Vector3(cx, tall - 0.04, ridge.z), wide + over * 2.0, deep + over * 2.0, rise,
		roof_tint, 0.26 * k, clampf(deep / wide * 0.75, 0.2, 0.5))
	# Türen und Fenster
	var bay := wide / bays
	for i in bays:
		var mx := x0 + bay * (i + 0.5)
		if doors.has(i) or (doors.is_empty() and i == bays / 2):
			b.box(beam, Vector3(mx, 0.62 * k, z + 0.02), Vector3(0.74 * k, 1.30 * k, 0.10))
			# Schiebetür aus Papier, davor der geteilte Türvorhang
			lit.box(paper, Vector3(mx, 0.56 * k, z + 0.05), Vector3(0.60 * k, 1.08 * k, 0.07))
			for u in 4:
				b.box(beam, Vector3(mx + (-0.30 + u * 0.20) * k, 0.56 * k, z + 0.095), Vector3(0.025, 1.08 * k, 0.02))
			for u in 4:
				b.box(beam, Vector3(mx, (0.14 + u * 0.27) * k, z + 0.095), Vector3(0.60 * k, 0.025, 0.02))
			for sx in [-0.165, 0.165]:
				b.box(Kit3D.plain(cloth, 0.0, 0.9), Vector3(mx + sx * k, 1.02 * k, z + 0.17), Vector3(0.30 * k, 0.40 * k, 0.02), Basis(Vector3.RIGHT, 0.10))
				_signs.append([Vector3(mx + sx * k, 1.01 * k, z + 0.20), 0.24 * k, i * 2 + (1 if sx > 0.0 else 0), Color(1.0, 0.95, 0.85), false])
			b.box(base, Vector3(mx, 0.03, z + 0.22 * k), Vector3(0.80 * k, 0.12, 0.34 * k))
		elif bay > 0.6:
			var wy := tall * 0.56
			b.box(beam, Vector3(mx, wy, z + 0.02), Vector3(0.60 * k, 0.62 * k, 0.09))
			# Papierfenster mit feinem Gitter
			lit.box(glass, Vector3(mx, wy, z + 0.045), Vector3(0.52 * k, 0.52 * k, 0.07))
			for u in 3:
				b.box(beam, Vector3(mx + (u - 1) * 0.13 * k, wy, z + 0.085), Vector3(0.022, 0.52 * k, 0.02))
				b.box(beam, Vector3(mx, wy + (u - 1) * 0.13 * k, z + 0.085), Vector3(0.52 * k, 0.022, 0.02))
	if smoke:
		# Rauchabzug im First
		Kit3D.smoke(self, ridge + Vector3(wide * 0.18, 0.2, 0), Color(0.50, 0.56, 0.72, 0.26), 0.62 * k, 9)

func _fence(b: Kit3D.Builder, pts: Array) -> void:
	var post := solid("bark", Color(0.92, 0.80, 0.68))
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var z: Vector3 = pts[i + 1]
		var n := maxi(int(a.distance_to(z) / 0.8), 1)
		for k in n + 1:
			var p := a.lerp(z, float(k) / n)
			var gy := height(p.x, p.z)
			b.box(post, Vector3(p.x, gy + 0.24, p.z), Vector3(0.09, 0.66, 0.09), Basis(Vector3.FORWARD, (noise2(k, i) - 0.5) * 0.12))
			if k < n:
				var q := a.lerp(z, float(k + 1) / n)
				var qy := height(q.x, q.z)
				for y in [0.24, 0.44]:
					b.beam(post, Vector3(p.x, gy + y, p.z), Vector3(q.x, qy + y + (noise2(k, 9) - 0.5) * 0.05, q.z), 0.055)

## Schlotwerk: Fabrikfront mit Glutfenstern und qualmenden Schloten.
func _smokeworks_front(b: Kit3D.Builder) -> void:
	var wall := solid("redbrick", Color(0.62, 0.56, 0.52))
	var dark := solid("plate", Color(0.46, 0.42, 0.40))
	var copper := solid("plate", Color(0.90, 0.56, 0.36), 0.5, 0.3)
	var glow := Kit3D.plain(Color(0.66, 1.0, 0.28), 1.7)
	var p := Vector3(17.5, 0, 11.30)
	b.box(wall, p + Vector3(0, 0.95, -0.75), Vector3(3.5, 2.5, 1.4))
	b.box(dark, p + Vector3(0, 2.22, -0.75), Vector3(3.7, 0.14, 1.6))
	for sx in [-1.72, -0.62, 0.62, 1.72]:
		b.box(dark, p + Vector3(sx, 1.0, 0.0), Vector3(0.16, 2.5, 0.16))
	# Tor
	b.box(Kit3D.plain(Color(0.03, 0.04, 0.02)), p + Vector3(0, 0.62, -0.02), Vector3(0.96, 1.40, 0.04))
	b.box(dark, p + Vector3(0, 1.38, 0.05), Vector3(1.24, 0.16, 0.24))
	for sx in [-1.17, 1.17]:
		for i in 2:
			b.box(glow, p + Vector3(sx + (i - 0.5) * 0.34, 1.30, -0.03), Vector3(0.24, 0.50, 0.04))
		b.pipe(copper, p + Vector3(sx, 0.55, 0.10), p + Vector3(sx, -0.3, 0.10), 0.10)
		b.pipe(copper, p + Vector3(sx, 0.55, 0.10), p + Vector3(signf(sx) * 0.70, 0.55, 0.10), 0.09)
	for i in 3:
		var c := p + Vector3(-1.2 + i * 1.2, 1.9, -1.0 - (i % 2) * 0.35)
		var tall := 2.6 if i == 1 else 2.0
		b.lathe(wall, c, [Vector2(0.30, 0), Vector2(0.21, tall), Vector2(0.27, tall), Vector2(0.27, tall + 0.14), Vector2(0.17, tall + 0.14)], 12)
		var smog := Color(0.20, 0.22, 0.14, 0.62) if not GameState.boss_defeated else Color(0.85, 0.85, 0.86, 0.22)
		Kit3D.smoke(self, c + Vector3(0, tall + 0.2, 0), smog, 1.15, 14)
	if not GameState.boss_defeated:
		Kit3D.pulse(Kit3D.lamp(self, p + Vector3(0, 0.9, 0.9), Color(0.66, 1.0, 0.32), 3.6, 1.6), 2.4)
	b.box(solid("wood", Color(0.7, 0.6, 0.5)), p + Vector3(-2.15, 0.12, 0.75), Vector3(0.5, 0.46, 0.5), Basis(Vector3.UP, 0.4))

## Konzernturm: glatte dunkle Hochhausfront mit goldenen Kanten im Berg.
func _spire_front(b: Kit3D.Builder) -> void:
	var face := solid("marble", Color(0.34, 0.33, 0.42))
	var gold := solid("plate", Color(1.0, 0.76, 0.34), 0.35, 0.5)
	var bright := Kit3D.plain(Color(1.0, 0.82, 0.46), 1.5)
	var unlit := Kit3D.plain(Color(0.10, 0.12, 0.20), 0.0, 0.2)
	var p := Vector3(18.5, 0, 2.28)
	for s: Array in [[2.5, 0.0, 3.4], [1.8, 3.4, 2.6], [1.1, 6.0, 2.0]]:
		var half: float = s[0] * 0.5
		var y0: float = s[1]
		var tall: float = s[2]
		b.box(face, p + Vector3(0, y0 + tall * 0.5, -half), Vector3(s[0], tall, s[0]))
		b.box(gold, p + Vector3(0, y0 + tall, -half), Vector3(s[0] + 0.14, 0.12, s[0] + 0.14))
		for sx in [-half, half]:
			b.box(gold, p + Vector3(sx, y0 + tall * 0.5, 0.0), Vector3(0.10, tall, 0.10))
		var cols := int(s[0] / 0.36)
		for r in int(tall / 0.44):
			for c in cols:
				var x: float = (c + 0.5) * s[0] / cols - half
				if y0 == 0.0 and absf(x) < 0.62 and r < 4:
					continue
				b.box(bright if noise2(c + int(y0) * 7, r + 31) > 0.42 else unlit,
					p + Vector3(x, y0 + 0.34 + r * 0.44, 0.0), Vector3(0.21, 0.27, 0.05))
	b.beam(gold, p + Vector3(0, 8.0, -0.5), p + Vector3(0, 9.6, -0.5), 0.09)
	b.box(Kit3D.plain(Color(1.0, 0.86, 0.55), 1.1), p + Vector3(0, 0.62, 0.01), Vector3(0.86, 1.36, 0.05))
	b.box(gold, p + Vector3(0, 0.62, 0.04), Vector3(0.05, 1.36, 0.06))
	b.box(gold, p + Vector3(0, 1.40, 0.10), Vector3(1.30, 0.14, 0.34))
	for sx in [-0.62, 0.62]:
		b.lathe(gold, p + Vector3(sx, 0, 0.12), [Vector2(0.13, -0.1), Vector2(0.13, 0.1), Vector2(0.08, 0.16), Vector2(0.08, 1.34)], 10)
	b.box(solid("wood", Color(0.75, 0.10, 0.10)), p + Vector3(0, 0.02, 0.55), Vector3(0.74, 0.05, 1.1))
	Kit3D.lamp(self, p + Vector3(0, 1.0, 1.0), Color(1.0, 0.82, 0.48), 3.4, 1.4)

## Hassfestung: Torburg mit zwei Türmen, Bannern und Feuerschalen.
func _fortress_front(b: Kit3D.Builder) -> void:
	var stone := solid("flagstone", Color(0.56, 0.50, 0.52))
	var dark := solid("brick", Color(0.46, 0.38, 0.40))
	var p := Vector3(4.5, 0, 12.98)
	b.box(dark, p + Vector3(0, 0.70, -0.95), Vector3(2.0, 1.9, 1.7))
	Shrine.roof(b, solid, p + Vector3(0, 1.62, -0.75), 2.3, 1.9, 0.62, Color(0.42, 0.40, 0.46), 0.16, 0.35)
	Shrine.lampions(lit, p + Vector3(-0.62, 1.52, 0.30), p + Vector3(0.62, 1.52, 0.30), 3, 0.05, 0.10, glows, 0)
	for sx in [-1.16, 1.16]:
		var c := p + Vector3(sx, -0.2, -0.45)
		b.lathe(stone, c, [Vector2(0.58, 0), Vector2(0.48, 0.5), Vector2(0.46, 2.1), Vector2(0.58, 2.25), Vector2(0.58, 2.55), Vector2(0, 2.55)], 14)
		Shrine.roof(b, solid, c + Vector3(0, 2.30, 0), 1.55, 1.40, 0.42, Color(0.46, 0.44, 0.50), 0.22, 0.5)
		b.box(solid("plaster", Color(0.80, 0.74, 0.70)), c + Vector3(0, 2.85, 0), Vector3(0.62, 0.46, 0.56))
		b.box(Kit3D.plain(Color(1.0, 0.42, 0.16), 1.6), c + Vector3(0, 2.86, 0.285), Vector3(0.30, 0.20, 0.02))
		Shrine.roof(b, solid, c + Vector3(0, 3.06, 0), 1.10, 1.00, 0.46, Color(0.46, 0.44, 0.50), 0.18, 0.55)
		banner(p + Vector3(sx, 1.55, 0.12), Vector2(0.44, 1.0), Color(0.72, 0.06, 0.06), 0 if sx < 0.0 else 7)
		var bowl := p + Vector3(sx * 0.66, 0, 0.34)
		b.lathe(dark, bowl, [Vector2(0.10, -0.1), Vector2(0.05, 0.45), Vector2(0.19, 0.62), Vector2(0.15, 0.62), Vector2(0, 0.55)], 9)
		Kit3D.fire(self, bowl + Vector3(0, 0.66, 0), Color(1.0, 0.42, 0.14), 0.42, 2.6, 1.2)
	b.box(Kit3D.plain(Color(0.04, 0.01, 0.01)), p + Vector3(0, 0.58, -0.09), Vector3(0.90, 1.26, 0.04))
	for i in 5:
		b.box(solid("plate", Color(0.30, 0.26, 0.26)), p + Vector3(-0.36 + i * 0.18, 0.82, -0.05), Vector3(0.04, 0.82, 0.04))
	b.box(stone, p + Vector3(0, 1.28, -0.02), Vector3(1.16, 0.18, 0.22))

func banner(top: Vector3, size: Vector2, tint: Color, sign_ := 0) -> void:
	var pm := PlaneMesh.new()
	pm.orientation = PlaneMesh.FACE_Z
	pm.size = size
	pm.subdivide_depth = 8
	pm.subdivide_width = 3
	pm.center_offset = Vector3(0, -size.y * 0.5, 0)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = Fx.cloth_material(tint, sign_)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = top
	add_child(mi)

## Riss zur Leere: schwebende Schollen um einen fahlen Spalt.
func _rift(p: Vector3) -> void:
	var b := Kit3D.Builder.new()
	var rock := solid("ash", Color(0.62, 0.66, 0.78))
	for i in 9:
		var a := TAU * i / 9.0
		b.boulder(rock, p + Vector3(cos(a) * 0.95, 0.05, sin(a) * 0.5 - 0.1), Vector3(0.42, 0.5 + (i % 3) * 0.25, 0.36), 500 + i, 5)
	b.commit(self)
	for i in 5:
		var fb := Kit3D.Builder.new()
		fb.boulder(rock, Vector3.ZERO, Vector3(0.34, 0.44, 0.30) * (0.7 + (i % 3) * 0.25), 520 + i, 5)
		var m := fb.commit(self)
		var a := TAU * i / 5.0 + 0.4
		m.position = p + Vector3(cos(a) * 0.85, 1.0 + (i % 3) * 0.45, sin(a) * 0.25 - 0.2)
		var tw := m.create_tween().set_loops()
		tw.tween_property(m, "position:y", m.position.y + 0.16, 1.6 + i * 0.2).set_trans(Tween.TRANS_SINE)
		tw.tween_property(m, "position:y", m.position.y, 1.6 + i * 0.2).set_trans(Tween.TRANS_SINE)
		m.create_tween().set_loops().tween_property(m, "rotation:y", TAU, 14.0 + i * 3.0).from(0.0)
	var open: bool = GameState.is_unlocked("all_bosses")
	var core := Kit3D.quad(self, p + Vector3(0, 1.05, -0.15), Vector2(0.85 if open else 0.42, 2.5),
		Kit3D.picture(Fx.light_texture(), Color(0.74, 0.62, 1.0, 1.0), true))
	Kit3D.quad(self, p + Vector3(0, 1.05, -0.12), Vector2(0.34 if open else 0.12, 2.1),
		Kit3D.picture(Fx.light_texture(), Color(0.01, 0.01, 0.04, 1.0)))
	var tc := core.create_tween().set_loops()
	tc.tween_property(core, "scale:x", 1.5, 1.3).set_trans(Tween.TRANS_SINE)
	tc.tween_property(core, "scale:x", 0.9, 1.3).set_trans(Tween.TRANS_SINE)
	Kit3D.pulse(Kit3D.lamp(self, p + Vector3(0, 1.0, 0.7), Color(0.70, 0.80, 1.0), 3.2, 1.3), 2.6)
	Kit3D.motes(self, p + Vector3(0, 1.0, 0), Vector3(0.9, 0.9, 0.5), Color(0.8, 0.88, 1.0, 0.8), 14, 0.06, Vector3(0, 0.12, 0))

## ---------- Dorf ----------

func _village() -> void:
	var b := Kit3D.Builder.new()
	_house(b, 2.0, 3.92, 5.0, 1.85, 1.75, Color(0.74, 0.40, 0.32), true, [2])
	_house(b, 12.0, 3.92, 5.0, 1.85, 1.75, Color(0.48, 0.54, 0.64), true, [2])
	_linden(b, Vector3(10.0, 0, 7.45))
	# Laternen an den Wegecken (auf den Kachelkanten, also nie im Weg)
	for p: Vector3 in [Vector3(4.98, 0, 5.0), Vector3(15.02, 0, 5.0), Vector3(4.98, 0, 10.0), Vector3(15.02, 0, 10.0), Vector3(12.02, 0, 12.0)]:
		_lantern(b, p)
	_fence(b, [Vector3(1.05, 0, 5.0), Vector3(1.05, 0, 12.9), Vector3(9.3, 0, 13.0)])
	_fence(b, [Vector3(11.7, 0, 13.0), Vector3(18.95, 0, 12.9), Vector3(18.95, 0, 5.0)])
	# Brunnen zwischen den Häusern, vor dem Waldrand
	var stone := solid("flagstone", Color(0.90, 0.88, 0.84))
	var wood := solid("wood", Color(0.70, 0.54, 0.42))
	var c := Vector3(9.5, 0, 2.2)
	b.lathe(stone, c, [Vector2(0.62, -0.1), Vector2(0.60, 0.50), Vector2(0.66, 0.50), Vector2(0.66, 0.60), Vector2(0.44, 0.60), Vector2(0.44, 0.1), Vector2(0, 0.1)], 16)
	for sx in [-0.58, 0.58]:
		b.box(wood, c + Vector3(sx, 0.95, 0), Vector3(0.10, 1.1, 0.10))
	b.beam(wood, c + Vector3(-0.7, 1.2, 0), c + Vector3(0.7, 1.2, 0), 0.08)
	var roof := solid("slate", Color(0.70, 0.42, 0.34))
	b.face(roof, c + Vector3(-0.85, 1.42, 0.6), c + Vector3(0.85, 1.42, 0.6), c + Vector3(0.85, 1.92, 0), c + Vector3(-0.85, 1.92, 0))
	b.face(roof, c + Vector3(0.85, 1.42, -0.6), c + Vector3(-0.85, 1.42, -0.6), c + Vector3(-0.85, 1.92, 0), c + Vector3(0.85, 1.92, 0))
	# Greta's Stand: Auslage neben ihrer Tür
	var stall := Vector3(16.75, 0, 4.55)
	b.box(wood, stall + Vector3(0, 0.34, 0), Vector3(1.1, 0.12, 0.6))
	for sx in [-0.5, 0.5]:
		b.box(wood, stall + Vector3(sx, 0.7, -0.24), Vector3(0.07, 1.5, 0.07))
		b.box(wood, stall + Vector3(sx, 0.55, 0.26), Vector3(0.07, 1.2, 0.07))
	for i in 5:
		var cloth := Kit3D.plain(Color(0.86, 0.80, 0.68) if i % 2 else Color(0.66, 0.16, 0.14), 0.0, 0.95)
		var x := stall.x - 0.60 + i * 0.24
		b.face(cloth, Vector3(x, 1.12, stall.z + 0.42), Vector3(x + 0.24, 1.12, stall.z + 0.42), Vector3(x + 0.24, 1.48, stall.z - 0.30), Vector3(x, 1.48, stall.z - 0.30))
	for i in 6:
		b.boulder(Kit3D.plain([Color(0.85, 0.28, 0.16), Color(0.92, 0.70, 0.22), Color(0.45, 0.66, 0.26)][i % 3], 0.0, 0.6),
			stall + Vector3(-0.42 + i * 0.17, 0.46, 0.04 + (i % 2) * 0.12), Vector3(0.15, 0.15, 0.15), 700 + i, 4)
	# Torii am Südausgang, Lampions zwischen den Häusern, Jizo am Waldrand
	# (im Titelbild steht es hinter dem Lagerfeuer, sonst verdeckte es die Gruppe)
	var gate := Vector3(13.9, height(13.9, 6.2), 6.2) if staged else Vector3(10.5, height(10.5, 13.3), 13.35)
	Shrine.torii(b, solid, gate, 1.75, 2.35, Shrine.VERMILION, -0.25 if staged else 0.0)
	Shrine.rope(b, solid, gate + Vector3(-0.7, 1.78, 0.07), gate + Vector3(0.7, 1.78, 0.07), 0.12, 0.10)
	Shrine.lampions(lit, Vector3(7.2, 2.15, 4.15), Vector3(11.8, 2.15, 4.15), 6, 0.30, 0.13, glows)
	Shrine.lampions(lit, Vector3(1.7, 1.95, 4.32), Vector3(7.2, 1.95, 4.32), 5, 0.10, 0.11, glows, 0)
	Shrine.lampions(lit, Vector3(11.8, 1.95, 4.32), Vector3(17.2, 1.95, 4.32), 5, 0.10, 0.11, glows, 2)
	for i in 5:
		Shrine.jizo(b, solid, Vector3(7.55 + i * 0.30, height(7.5 + i * 0.3, 1.9), 1.92 + (i % 2) * 0.06), 0.62 + (i * 7 % 3) * 0.06, i)
	b.commit(self)
	Kit3D.lamp(self, Vector3(9.5, 1.9, 5.0), Color(1.0, 0.42, 0.24), 4.2, 0.9)
	# Mondstrahlen zwischen den Bäumen, Bodennebel
	for i in 4:
		Kit3D.shaft(self, Vector3(3.0 + i * 4.6, 7.0, 0.4 + (i % 2) * 1.2), 8.5, 1.7, Color(0.50, 0.68, 1.0, 0.16), -24.0)
	Cards.mist(self, Vector3(w * 0.5, 0.7, -0.4), 26.0, Color(0.46, 0.58, 0.86, 0.20), 5, 3.2)
	Cards.mist(self, Vector3(w * 0.5, 0.35, 12.4), 24.0, Color(0.42, 0.54, 0.84, 0.13), 5, 1.8)

func _lantern(b: Kit3D.Builder, p: Vector3) -> void:
	p.y = height(p.x, p.z)
	var f := Shrine.toro(b, solid, p, 0.92, Color(1.0, 0.70, 0.36), int(p.x + p.z * 3.0))
	glows.append([f + Vector3(0, 0, 0.15), Color(1.0, 0.66, 0.32, 0.42), 1.5])
	Kit3D.lamp(self, f + Vector3(0, 0.25, 0.35), Color(1.0, 0.70, 0.40), 3.4, 1.0)

## Die alte Linde auf dem Dorfplatz, nach der Lindenhain heißt.
func _linden(b: Kit3D.Builder, p: Vector3) -> void:
	var bark := solid("bark", Color(0.92, 0.84, 0.76))
	b.lathe(bark, p, [Vector2(0.62, -0.2), Vector2(0.42, 0.18), Vector2(0.31, 0.7), Vector2(0.27, 1.5), Vector2(0.16, 2.6)], 12)
	for i in 5:
		var a := TAU * i / 5.0 + 0.3
		b.beam(bark, p + Vector3(cos(a) * 0.30, 0.10, sin(a) * 0.30), p + Vector3(cos(a) * 0.95, -0.12, sin(a) * 0.75), 0.20)
		b.beam(bark, p + Vector3(0, 1.45 + i * 0.1, 0), p + Vector3(cos(a) * 1.25, 2.55 + (i % 2) * 0.3, sin(a) * 1.0), 0.15)
	# Götterseil um den Stamm, Zauberzettel an den Ästen
	Shrine.rope_ring(b, solid, p + Vector3(0, 1.22, 0), 0.36)
	Shrine.ofuda(self, [[p + Vector3(-0.95, 2.05, 0.75), 0.42, 0.05], [p + Vector3(-0.45, 2.15, 0.95), 0.36, -0.06], [p + Vector3(0.62, 2.12, 0.92), 0.40, 0.04],
		[p + Vector3(1.15, 2.02, 0.80), 0.36, -0.04], [p + Vector3(1.55, 2.16, 0.5), 0.34, 0.08], [p + Vector3(-1.35, 2.18, 0.5), 0.34, -0.09]])
	# Rundbank
	var wood := solid("wood", Color(0.86, 0.70, 0.54))
	for i in 10:
		var a := TAU * i / 10.0
		b.box(wood, p + Vector3(cos(a) * 0.86, 0.32, sin(a) * 0.86), Vector3(0.26, 0.06, 0.52), Basis(Vector3.UP, -a))
		if i % 2 == 0:
			b.box(wood, p + Vector3(cos(a) * 0.86, 0.12, sin(a) * 0.86), Vector3(0.08, 0.36, 0.08))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_crown(st, [[Vector3(0.1, 3.35, -0.1), Vector3(1.15, 0.80, 1.0)], [Vector3(-0.85, 2.85, 0.1), Vector3(0.70, 0.50, 0.7)],
		[Vector3(1.15, 2.80, 0.1), Vector3(0.85, 0.55, 0.7)], [Vector3(0.2, 2.65, 0.65), Vector3(0.80, 0.42, 0.5)],
		[Vector3(-0.3, 3.95, -0.2), Vector3(0.65, 0.42, 0.55)]], 30, 0.80)
	var crown := _foliage("leaves")
	crown.set_shader_parameter("glow", 0.55)
	st.set_material(crown)
	_scatter(st.commit(), [[Transform3D(Basis.IDENTITY, p), Color(0.40, 0.92, 0.88)]])
	# Ein alter Bannzauber schläft im Stamm: Runen, Leuchtblüten, Schein.
	for i in 4:
		_signs.append([p + Vector3(-0.10 + (i % 2) * 0.17, 0.38 + i * 0.17, 0.40 - i * 0.022), 0.17, i, Color(0.62, 1.0, 0.80), false])
	Kit3D.pulse(Kit3D.lamp(self, p + Vector3(0, 1.8, 1.5), Color(0.66, 1.0, 0.76), 5.6, 1.5), 3.6)
	Kit3D.halo(self, p + Vector3(0, 3.0, 0.2), Color(0.50, 0.95, 0.66, 0.20), 6.0)
	var f := Kit3D.motes(self, p + Vector3(0, 2.4, 0.3), Vector3(1.7, 0.4, 1.1), Color(0.85, 1.0, 0.62, 1.0), 26, 0.10, Vector3(0.10, -0.34, 0.04))
	f.lifetime = 6.0

## ---------- Magie in der Landschaft ----------

## Runensteine, Leuchtpilze und Irrlichter am Rand der begehbaren Flächen.
func _mystic() -> void:
	var b := Kit3D.Builder.new()
	var stone := solid("rock", Color(0.62, 0.66, 0.78))
	var teal := Color(0.36, 0.95, 1.0)
	var violet := Color(0.74, 0.52, 1.0)
	var stones: Array = [Vector3(1.0, 0, 6.6), Vector3(18.98, 0, 7.6), Vector3(7.4, 0, 1.95), Vector3(11.4, 0, 1.95)] if map_id == "town" \
		else [Vector3(6.05, 0, 1.6), Vector3(9.0, 0, 1.6), Vector3(5.6, 0, 7.0), Vector3(15.98, 0, 13.0), Vector3(20.6, 0, 14.6), Vector3(1.1, 0, 8.0), Vector3(9.6, 0, 11.0)]
	for i in stones.size():
		var p: Vector3 = stones[i]
		p.y = height(p.x, p.z)
		var tint := teal if i % 2 == 0 else violet
		var tall := 1.05 + noise2(i, 5) * 0.5
		b.box(stone, p + Vector3(0, tall * 0.5 - 0.1, 0), Vector3(0.40, tall, 0.24), Basis(Vector3.BACK, (noise2(i, 2) - 0.5) * 0.24))
		b.boulder(stone, p + Vector3(0.16, 0, 0.12), Vector3(0.36, 0.26, 0.30), 1300 + i, 5)
		for k in 2:
			_signs.append([p + Vector3(0, tall * (0.30 + k * 0.42), 0.15), 0.28, i * 3 + k, tint, false])
		Shrine.rope(b, solid, p + Vector3(-0.22, tall * 0.56, 0.14), p + Vector3(0.22, tall * 0.56, 0.14), 0.07, 0.02)
		if i % 2 == 1:
			Shrine.jizo(b, solid, p + Vector3(-0.42, 0, 0.12), 0.55, i)
		if i < 5:
			Kit3D.pulse(Kit3D.lamp(self, p + Vector3(0, 0.7, 0.5), tint, 2.6, 1.0), 3.0)
	# Leuchtpilze: kleine Gruppen am Waldsaum und Felsfuß
	var stem := Kit3D.plain(Color(0.60, 0.66, 0.78), 0.1)
	var n := 0
	for y in range(1, h):
		for x in range(0, w):
			var wild: bool = at(x, y) == "g" and (beyond(x - 1, y) in ["t", "m"] or beyond(x + 1, y) in ["t", "m"] or beyond(x, y - 1) in ["t", "m"])
			if not wild or noise2(x, y + 50) < 0.62:
				continue
			n += 1
			var tint := teal if n % 3 else violet
			var cap := Kit3D.plain(tint, 1.1, 0.5)
			for i in 4:
				var q := Vector3(x + 0.12 + noise2(x + i, y) * 0.5, 0, y + 0.12 + noise2(x, y + i) * 0.35)
				q.y = height(q.x, q.z)
				var s := 0.55 + noise2(i, x * y) * 0.7
				b.cyl(stem, q, 0.018 * s, 0.14 * s, 5)
				b.lathe(cap, q + Vector3(0, 0.12 * s, 0), [Vector2(0.075 * s, 0), Vector2(0.06 * s, 0.04 * s), Vector2(0, 0.065 * s)], 8)
			var c := Vector3(x + 0.4, height(x + 0.4, y + 0.3) + 0.2, y + 0.35)
			glows.append([c, Color(tint, 0.26), 1.3])
	b.commit(self)
	lit.commit(self, false)
	Kit3D.halos(self, glows)
	Cards.runes(self, _signs)
	# Irrlichter und Glühwürmchen
	Kit3D.motes(self, Vector3(w * 0.5, 0.9, h * 0.55), Vector3(w * 0.48, 0.7, h * 0.42), Color(0.60, 1.0, 0.78, 1.0), 40, 0.09, Vector3(0.10, 0.05, 0.04))
	Kit3D.motes(self, Vector3(w * 0.5, 1.2, h * 0.5), Vector3(w * 0.48, 0.9, h * 0.42), Color(0.72, 0.62, 1.0, 0.9), 22, 0.12, Vector3(-0.07, 0.06, 0.03))
