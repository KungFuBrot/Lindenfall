class_name Shrine
extends RefCounted
## Fernöstliche Kulissenteile für Feld und Arena: Torii, Steinlaterne, Lampions,
## Götterseil mit Zickzackpapier, Jizo-Figuren, geschwungene Ziegeldächer,
## Zauberzettel und Spinnweben.
##
## "mat" liefert die Oberfläche: func(name, farbe) -> Material. Im Feld ist das
## Land3D.solid (mit Schleier vor der Heldin), in der Arena Kit3D.surface.

const VERMILION := Color(0.93, 0.25, 0.15)
const SOOT := Color(0.20, 0.17, 0.18)
const STONE := Color(0.74, 0.77, 0.80)

## Tor: zwei geneigte Pfosten, Querbalken, darüber der an den Enden
## aufschwingende Deckbalken. p = Bodenmitte, wide = Pfostenabstand.
static func torii(b: Kit3D.Builder, mat: Callable, p: Vector3, wide: float, tall: float,
		tint := VERMILION, turn := 0.0, sag := 0.0) -> void:
	var red: Material = mat.call("wood", tint)
	var black: Material = mat.call("wood", SOOT)
	var bs := Basis(Vector3.UP, turn) * Basis(Vector3.BACK, sag)
	var r := wide * 0.055
	var at := func(x: float, y: float, z := 0.0) -> Vector3: return p + bs * Vector3(x, y, z)
	for s in [-1.0, 1.0]:
		var lean := bs * Basis(Vector3.BACK, s * 0.035)
		b.lathe(red, at.call(s * wide * 0.5, 0), [Vector2(r * 1.15, 0), Vector2(r, tall * 0.4), Vector2(r * 0.9, tall * 0.93)], 12, lean)
		b.lathe(black, at.call(s * wide * 0.5, -0.05), [Vector2(r * 1.5, 0), Vector2(r * 1.5, tall * 0.10), Vector2(r * 1.2, tall * 0.13)], 12, lean)
	b.box(red, at.call(0, tall * 0.70), Vector3(wide * 1.22, r * 1.9, r * 1.1), bs)
	b.box(red, at.call(0, tall * 0.82), Vector3(r * 1.5, tall * 0.18, r * 0.9), bs)
	b.box(mat.call("wood", Color(0.95, 0.72, 0.30)), at.call(0, tall * 0.815, r * 0.62), Vector3(r * 2.6, tall * 0.13, r * 0.4), bs)
	# Deckbalken in Stücken: in der Mitte gerade, zu den Enden hin hoch
	const N := 10
	for layer in 2:
		var span := wide * (0.70 if layer == 0 else 0.80)
		for i in N:
			var u0 := -1.0 + 2.0 * i / N
			var u1 := -1.0 + 2.0 * (i + 1) / N
			var y := tall * (0.94 if layer == 0 else 0.99) + r * 0.6 * layer
			var a: Vector3 = at.call(u0 * span, y + absf(u0) ** 2.6 * wide * 0.085)
			var c: Vector3 = at.call(u1 * span, y + absf(u1) ** 2.6 * wide * 0.085)
			var dir := (c - a).normalized()
			var side := bs * Vector3.BACK
			b.box(red if layer == 0 else black, (a + c) * 0.5,
				Vector3(a.distance_to(c) * 1.06, r * (1.7 if layer == 0 else 1.0), r * (1.5 if layer == 0 else 2.6)), Basis(dir, side.cross(dir), side))

## Steinlaterne (rund ein Meter mal s hoch). Liefert den Ort der Flamme.
static func toro(b: Kit3D.Builder, mat: Callable, p: Vector3, s: float, glow: Color, seed_ := 0) -> Vector3:
	var stone: Material = mat.call("rock", STONE)
	var turn := Basis(Vector3.UP, 0.3 + seed_ * 0.7) * Basis(Vector3.BACK, ((seed_ * 37) % 7 - 3) * 0.012)
	b.lathe(stone, p, [Vector2(0.27, -0.1), Vector2(0.27, 0.09), Vector2(0.18, 0.13), Vector2(0.095, 0.22), Vector2(0.085, 0.58), Vector2(0.20, 0.68), Vector2(0.22, 0.76), Vector2(0, 0.76)].map(func(v: Vector2) -> Vector2: return v * s), 6, turn)
	for i in 6:
		var a := TAU * (i + 0.5) / 6.0
		b.box(stone, p + turn * (Vector3(sin(a) * 0.145, 0.885, cos(a) * 0.145) * s), Vector3(0.05, 0.26, 0.05) * s, turn * Basis(Vector3.UP, a))
	b.lathe(Kit3D.ember(glow), p, [Vector2(0.105 * s, 0.77 * s), Vector2(0.105 * s, 1.0 * s)], 6, turn)
	b.lathe(stone, p, [Vector2(0.0, 0.99), Vector2(0.37, 0.99), Vector2(0.39, 1.06), Vector2(0.22, 1.13), Vector2(0.08, 1.24), Vector2(0.05, 1.26), Vector2(0.085, 1.33), Vector2(0.05, 1.40), Vector2(0, 1.46)].map(func(v: Vector2) -> Vector2: return v * s), 6, turn)
	return p + Vector3(0, 0.88 * s, 0)

## Papierlampion, hängt mit der Oberkante an p.
static func lampion(b: Kit3D.Builder, p: Vector3, r: float, paper := Color(1.0, 0.30, 0.16), long := 1.25) -> void:
	var cap := Kit3D.plain(Color(0.08, 0.06, 0.07), 0.0, 0.9)
	var skin := Kit3D.ember(paper)
	var h := r * 2.0 * long
	b.cyl(cap, p + Vector3(0, -r * 0.18, 0), r * 0.52, r * 0.18, 10)
	var prof := []
	for i in 9:
		var t := i / 8.0
		# Rippen: der Papierbalg ist zwischen den Reifen leicht eingezogen
		prof.append(Vector2(r * (0.50 + 0.50 * sin(PI * t)) * (1.0 if i % 2 else 0.95), -r * 0.18 - h * (1.0 - t)))
	b.lathe(skin, p, prof, 12)
	b.cyl(cap, p + Vector3(0, -r * 0.34 - h, 0), r * 0.52, r * 0.18, 10)
	b.box(Kit3D.plain(Color(0.75, 0.10, 0.08), 0.0, 0.9), p + Vector3(0, -r * 0.75 - h, 0), Vector3(r * 0.10, r * 0.85, r * 0.10))

## Lampionkette zwischen zwei Punkten. glows sammelt die Lichthöfe
## (siehe Kit3D.halos).
static func lampions(b: Kit3D.Builder, from: Vector3, to: Vector3, count: int, sag: float, r: float, glows: Array, mix := 3) -> void:
	var cord := Kit3D.plain(Color(0.06, 0.05, 0.06), 0.0, 0.9)
	var last := from
	const STEPS := 12
	for i in range(1, STEPS + 1):
		var t := float(i) / STEPS
		var q := from.lerp(to, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		b.beam(cord, last, q, 0.022)
		last = q
	for i in count:
		var t := (i + 0.5) / count
		var q := from.lerp(to, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		var white := mix > 0 and i % mix == mix - 1
		lampion(b, q, r, Color(1.0, 0.82, 0.55) if white else Color(1.0, 0.26, 0.14))
		glows.append([q + Vector3(0, -r * 1.4, r), Color(1.0, 0.62, 0.32, 0.34) if white else Color(1.0, 0.26, 0.12, 0.34), r * 9.0])

## Zickzackpapier, hängt an p.
static func shide(b: Kit3D.Builder, mat: Callable, p: Vector3, s: float, facing := Basis.IDENTITY) -> void:
	var paper: Material = mat.call("plaster", Color.WHITE)
	for i in 4:
		b.box(paper, p + facing * (Vector3((0.10 if i % 2 else -0.10) * s, (-0.14 - i * 0.22) * s, 0.01 * i)),
			Vector3(0.22, 0.25, 0.012) * s, facing * Basis(Vector3.BACK, 0.35 if i % 2 else -0.15))

## Götterseil um einen Stamm (Radius r) mit Zickzackpapieren und Quasten.
static func rope_ring(b: Kit3D.Builder, mat: Callable, p: Vector3, r: float) -> void:
	var straw: Material = mat.call("bark", Color(1.0, 0.92, 0.66))
	const N := 20
	for i in N:
		var a0 := TAU * i / N
		var a1 := TAU * (i + 1.25) / N
		var fat := 0.16 + 0.05 * cos(a0)
		b.beam(straw, p + Vector3(sin(a0) * r, 0.045 * (1 if i % 2 else -1), cos(a0) * r), p + Vector3(sin(a1) * r, 0.045 * (-1 if i % 2 else 1), cos(a1) * r), fat)
	for i in 5:
		var a := -1.0 + i * 0.5
		shide(b, mat, p + Vector3(sin(a) * (r + 0.09), -0.06, cos(a) * (r + 0.09)), 0.42, Basis(Vector3.UP, a))

## Gerades Götterseil (über Toren): in der Mitte dick, an den Enden dünn.
static func rope(b: Kit3D.Builder, mat: Callable, from: Vector3, to: Vector3, thick: float, sag: float) -> void:
	var straw: Material = mat.call("bark", Color(1.0, 0.92, 0.66))
	const N := 12
	var at := func(t: float) -> Vector3: return from.lerp(to, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
	for i in N:
		var t := (i + 0.5) / N
		b.beam(straw, at.call(float(i) / N), at.call((i + 1.15) / N), thick * (0.45 + 0.75 * sin(PI * t)))
	for i in 4:
		shide(b, mat, at.call(0.17 + i * 0.22) + Vector3(0, -thick * 0.4, thick * 0.5), thick * 3.4)

## Jizo: kleine Steinfigur mit rotem Lätzchen, Schutzgeist der Wege.
static func jizo(b: Kit3D.Builder, mat: Callable, p: Vector3, s: float, seed_ := 0) -> void:
	var stone: Material = mat.call("rock", STONE)
	var turn := Basis(Vector3.UP, ((seed_ * 53) % 9 - 4) * 0.07) * Basis(Vector3.BACK, ((seed_ * 31) % 5 - 2) * 0.03)
	b.lathe(stone, p, [Vector2(0.20, -0.05), Vector2(0.20, 0.07), Vector2(0.15, 0.09), Vector2(0.16, 0.25), Vector2(0.13, 0.44), Vector2(0.07, 0.52), Vector2(0.105, 0.58), Vector2(0.12, 0.66), Vector2(0.095, 0.75), Vector2(0, 0.79)].map(func(v: Vector2) -> Vector2: return v * s), 12, turn)
	var red := Kit3D.plain(Color(0.78, 0.09, 0.08), 0.0, 0.9)
	b.lathe(red, p, [Vector2(0.175, 0.32) * s, Vector2(0.155, 0.43) * s, Vector2(0.085, 0.52) * s], 12, turn)
	b.lathe(red, p, [Vector2(0.125, 0.685) * s, Vector2(0.105, 0.76) * s, Vector2(0.0, 0.81) * s], 12, turn)
	var ink := Kit3D.plain(Color(0.08, 0.07, 0.08), 0.0, 0.9)
	for sx in [-0.045, 0.045]:
		b.box(ink, p + turn * (Vector3(sx, 0.645, 0.113) * s), Vector3(0.05, 0.012, 0.02) * s, turn)

## Geschwungenes Walmdach mit hochgezogenen Ecken. c = Mitte der Traufkante,
## wide/deep = Maße an der Traufe, rise = Höhe, hip = Anteil, um den der First
## kürzer ist, lift = Höhe der Ecken.
static func roof(b: Kit3D.Builder, mat: Callable, c: Vector3, wide: float, deep: float, rise: float,
		tint: Color, lift := 0.22, hip := 0.35, turn := Basis.IDENTITY, eave: Material = null) -> void:
	var tile: Material = mat.call("kawara", tint)
	var wood: Material = eave if eave != null else mat.call("wood", Color(0.42, 0.26, 0.20))
	const NU := 10
	const NV := 5
	var pt := func(side: int, u: float, v: float) -> Vector3:
		var hw := wide * 0.5 * (1.0 - hip * v)
		var hd := deep * 0.5 * (1.0 - v)
		var y := rise * (0.45 * v + 0.55 * v * v) + lift * absf(u) ** 4.0 * (1.0 - v) ** 2.0
		match side:
			0: return Vector3(u * hw, y, hd)
			1: return Vector3(-u * hw, y, -hd)
			2: return Vector3(hw, y, -u * hd)
			_: return Vector3(-hw, y, u * hd)
	var s := b._span(tile)
	for side in 4:
		var long := wide if side < 2 else deep
		for i in NU:
			for j in NV:
				var u0 := -1.0 + 2.0 * i / NU
				var u1 := -1.0 + 2.0 * (i + 1) / NU
				var v0 := float(j) / NV
				var v1 := float(j + 1) / NV
				b.quad(tile, [c + turn * pt.call(side, u0, v0), c + turn * pt.call(side, u1, v0), c + turn * pt.call(side, u1, v1), c + turn * pt.call(side, u0, v1)],
					[Vector2(u0 * long * 0.5, -v0 * deep * 0.62) / s, Vector2(u1 * long * 0.5, -v0 * deep * 0.62) / s,
					Vector2(u1 * long * 0.5, -v1 * deep * 0.62) / s, Vector2(u0 * long * 0.5, -v1 * deep * 0.62) / s])
			# Traufkante: dunkles Holz unter den Ziegeln
			var a: Vector3 = c + turn * pt.call(side, -1.0 + 2.0 * i / NU, 0.0)
			var d: Vector3 = c + turn * pt.call(side, -1.0 + 2.0 * (i + 1) / NU, 0.0)
			var down := Vector3(0, -0.09, 0)
			b.face(wood, a + down, d + down, d, a)
	# First und Grate mit Endziegeln
	var hw1 := wide * 0.5 * (1.0 - hip)
	b.box(tile, c + turn * Vector3(0, rise + 0.05, 0), Vector3(hw1 * 2.0 + 0.2, 0.16, 0.18), turn)
	for sx in [-1.0, 1.0]:
		b.box(tile, c + turn * Vector3(sx * (hw1 + 0.08), rise + 0.16, 0), Vector3(0.12, 0.30, 0.22), turn * Basis(Vector3.BACK, -sx * 0.35))
		for sz in [-1.0, 1.0]:
			var last := c + turn * Vector3(sx * hw1, rise + 0.03, 0)
			for j in range(NV - 1, -1, -1):
				var q := float(j) / NV
				var n := c + turn * Vector3(sx * wide * 0.5 * (1.0 - hip * q), rise * (0.45 * q + 0.55 * q * q) + lift * (1.0 - q) ** 2.0 + 0.03, sz * deep * 0.5 * (1.0 - q))
				b.beam(tile, last, n, 0.11)
				last = n

## Zauberzettel als Karten in einem Zug; spots: [Ort, Größe, Drehung].
static func ofuda(parent: Node3D, spots: Array) -> void:
	if spots.is_empty():
		return
	var q := QuadMesh.new()
	q.size = Vector2(0.42, 1.0)
	q.material = FieldShaders.make(PAPER, {"tex": Kit3D.tex("charm")})
	if parent is Land3D:
		(parent as Land3D).aware(q.material)
	var items := []
	for s: Array in spots:
		items.append([Transform3D(Basis(Vector3.BACK, s[2]).scaled(Vector3.ONE * float(s[1])), s[0]), Color.WHITE, Color(randf(), randf() * TAU, 0, 0)])
	Cards._field(parent, q, items)

## Papier hängt oben fest und flattert unten.
const PAPER := "
shader_type spatial;
render_mode cull_disabled, shadows_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 wp;
" + FieldShaders.VEIL + "
void vertex() {
	float k = UV.y * UV.y;
	VERTEX.z += (0.10 + 0.12 * sin(TIME * (1.6 + INSTANCE_CUSTOM.x) + INSTANCE_CUSTOM.y)) * k;
	VERTEX.x += 0.05 * sin(TIME * 1.1 + INSTANCE_CUSTOM.y) * k;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec4 t = texture(tex, UV);
	if (t.a < 0.5 || veil(wp, CAMERA_POSITION_WORLD, FRAGCOORD.xy)) { discard; }
	ALBEDO = t.rgb;
	EMISSION = t.rgb * 0.10;
	ROUGHNESS = 1.0;
}
"

## Spinnweben: helle Netzkarten; spots: [Ort, Größe, Drehung, Farbe].
static func webs(parent: Node3D, spots: Array) -> void:
	for s: Array in spots:
		var q := Kit3D.quad(parent, s[0], Vector2.ONE * float(s[1]), Kit3D.picture(Kit3D.tex("web"), s[3], true))
		q.rotation = s[2]
