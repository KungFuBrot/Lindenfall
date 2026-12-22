class_name Dungeon3D
extends RefCounted
## Innenräume der vier Dungeons für Land3D: Bodenfelder, Außenmauern (hinten
## hoch, vorn niedrig, damit man hineinsieht) und je Schauplatz eigene
## Aufbauten auf den Mauerblöcken im Raum.
##
## Der Boden wird in Feldern zu 6 Kacheln gebaut: jedes Netz sieht höchstens
## max_lights_per_object Lampen.

const CHUNK := 6
const LOOKS := {
	"dungeon": {"floor": "plate", "ftint": Color(0.80, 0.76, 0.68), "alt": Color(0.62, 0.60, 0.54),
		"wall": "brick", "wtint": Color(0.70, 0.66, 0.58), "trim": "plate", "ttint": Color(0.50, 0.46, 0.42),
		"amb": Color(0.44, 0.60, 0.72), "fog": Color(0.07, 0.13, 0.10), "sun": Color(0.66, 0.84, 0.92),
		"lantern": Color(1.0, 0.84, 0.56)},
	"dungeon2": {"floor": "marble", "ftint": Color(1.0, 0.95, 0.86), "alt": Color(0.40, 0.33, 0.30),
		"wall": "marble", "wtint": Color(0.84, 0.76, 0.66), "trim": "plate", "ttint": Color(1.0, 0.76, 0.36),
		"amb": Color(0.54, 0.54, 0.86), "fog": Color(0.09, 0.07, 0.16), "sun": Color(0.74, 0.78, 1.0),
		"lantern": Color(1.0, 0.88, 0.62)},
	"dungeon3": {"floor": "flagstone", "ftint": Color(0.70, 0.64, 0.66), "alt": Color(0.60, 0.54, 0.56),
		"wall": "brick", "wtint": Color(0.66, 0.60, 0.62), "trim": "flagstone", "ttint": Color(0.56, 0.52, 0.55),
		"amb": Color(0.48, 0.50, 0.82), "fog": Color(0.14, 0.05, 0.08), "sun": Color(0.66, 0.70, 1.0),
		"lantern": Color(1.0, 0.74, 0.46)},
	"dungeon4": {"floor": "ash", "ftint": Color(0.80, 0.86, 1.0), "alt": Color(0.72, 0.78, 0.94),
		"wall": "ash", "wtint": Color(0.60, 0.66, 0.82), "trim": "ash", "ttint": Color(0.52, 0.58, 0.74),
		"amb": Color(0.56, 0.66, 0.92), "fog": Color(0.05, 0.07, 0.13), "sun": Color(0.80, 0.88, 1.0),
		"lantern": Color(0.86, 0.92, 1.0)},
}

static func build(v: Land3D) -> void:
	var look: Dictionary = LOOKS[v.map_id]
	Kit3D.environment(v, (look["fog"] as Color) * 0.35, look["amb"], 0.42, look["fog"], 0.020)
	Kit3D.sun(v, Vector3(-58, 28, 0), look["sun"], 0.42, 34.0)
	var void_: bool = v.map_id == "dungeon4"
	_floor(v, look, void_)
	if void_:
		_abyss(v, look)
	else:
		_outer_walls(v, look)
	_blocks(v, look)
	_seals(v, look)
	_exit(v)
	_haunt(v)

## Spuk je Schauplatz: Zettel an der Rückwand, Lampions, Jizo, Netze. Alles
## liegt an der Rückwand oder auf den Blöcken, nie auf begehbarem Boden.
static func _haunt(v: Land3D) -> void:
	var b := Kit3D.Builder.new()
	var charms := []
	for i in range(1, 7):
		var x := i * 3 + 1.0
		if x > v.w - 1.5:
			break
		match v.map_id:
			"dungeon", "dungeon3":
				# Zettel in Trauben auf den Pfeilern
				for k in 3 + i % 3:
					charms.append([Vector3(x + (v.noise2(i, k) - 0.5) * 0.34, 1.15 + v.noise2(k, i) * 1.3, 1.22 + k * 0.012), 0.36 + v.noise2(i + k, 3) * 0.12, (v.noise2(k + 4, i) - 0.5) * 0.4])
				if i % 2 == 0 and v.map_id == "dungeon":
					Shrine.lampions(v._lit, Vector3(x - 1.2, 2.95, 1.30), Vector3(x + 1.2, 2.95, 1.30), 3, 0.14, 0.13, v._glows)
			"dungeon2":
				Shrine.lampions(v._lit, Vector3(x - 0.2, 2.95, 1.42), Vector3(x + 3.2, 2.95, 1.42), 4, 0.20, 0.13, v._glows, 2)
	if v.map_id == "dungeon4":
		var silk := Color(0.80, 0.86, 1.0, 0.40)
		Shrine.torii(b, v.solid, Vector3(11.0, -0.7, 0.2), 2.6, 3.6, Color(0.66, 0.22, 0.22), 0.06, -0.06)
		Shrine.torii(b, v.solid, Vector3(5.6, -1.6, -2.4), 2.4, 3.8, Color(0.50, 0.20, 0.24), -0.25, 0.15)
		Shrine.torii(b, v.solid, Vector3(16.6, -1.9, -2.8), 2.6, 4.2, Color(0.50, 0.20, 0.24), 0.30, -0.12)
		Shrine.webs(v, [[Vector3(11.0, 1.6, 0.36), 2.3, Vector3(0, 0.06, 0.3), silk], [Vector3(5.6, 1.0, -2.2), 2.2, Vector3(0, -0.25, 0.9), silk], [Vector3(16.6, 1.0, -2.6), 2.4, Vector3(0, 0.3, 0.1), silk]])
	b.commit(v)
	Shrine.ofuda(v, charms)
	v._lit.commit(v, false)
	Kit3D.halos(v, v._glows)

## Bannkreise im Boden: ein großer um den Thron, kleinere im Raum; Runen an
## den Rändern glimmen in der Farbe des Schauplatzes.
static func _seals(v: Land3D, _look: Dictionary) -> void:
	var glow: Color = {"dungeon": Color(0.50, 1.0, 0.40), "dungeon2": Color(1.0, 0.76, 0.32),
		"dungeon3": Color(1.0, 0.30, 0.24), "dungeon4": Color(0.60, 0.72, 1.0)}[v.map_id]
	var spots := [[Vector3(18.5, 0, 10.5), 4.6], [Vector3(6.5, 0, 10.4), 2.6]]
	for i in spots.size():
		var p: Vector3 = spots[i][0]
		var size: float = spots[i][1]
		Kit3D.seal(v, p, size, Color(glow, 0.9), 8, -40.0 if i else 40.0)
	var signs := []
	for i in 5:
		signs.append([Vector3(4.0 + i * 3.0, 1.9, 1.16), 0.42, i * 3, Color(glow, 0.8), false])
	Cards.runes(v, signs)

static func _is_wall(v: Land3D, x: int, y: int) -> bool:
	return v.at(x, y) in ["#", "I", "Y", "N", ""]

static func _floor(v: Land3D, look: Dictionary, void_: bool) -> void:
	var a := v.solid(look["floor"], look["ftint"])
	var c := v.solid(look["floor"], look["alt"])
	var checker: bool = look["floor"] == "marble"
	for cy in range(0, v.h, CHUNK):
		for cx in range(0, v.w, CHUNK):
			var b := Kit3D.Builder.new()
			for y in range(cy, mini(cy + CHUNK, v.h)):
				for x in range(cx, mini(cx + CHUNK, v.w)):
					if void_ and (x == 0 or y == 0 or x == v.w - 1 or y == v.h - 1):
						continue
					var m := a
					if checker:
						m = a if (x + y) % 2 == 0 else c
					elif v.noise2(x, y) > 0.86:
						m = c
					b.face(m, Vector3(x, 0, y + 1), Vector3(x + 1, 0, y + 1), Vector3(x + 1, 0, y), Vector3(x, 0, y),
						Vector2(x, y) / float(m.get_meta("span")))
			b.commit(v, false)
	if checker:
		# Läufer zum Thron des Monopolfürsten
		var r := Kit3D.Builder.new()
		var red := v.solid("plaster", Color(0.62, 0.06, 0.06))
		var gold := Kit3D.plain(Color(0.95, 0.72, 0.30), 0.0, 0.4, 0.5)
		r.box(red, Vector3(11.0, 0.012, 10.5), Vector3(12.0, 0.03, 1.5))
		for z in [9.72, 11.28]:
			r.box(gold, Vector3(11.0, 0.016, z), Vector3(12.0, 0.034, 0.08))
		r.commit(v, false)

static func _outer_walls(v: Land3D, look: Dictionary) -> void:
	var wall := v.solid(look["wall"], look["wtint"])
	var trim := v.solid(look["trim"], look["ttint"])
	const TALL := 3.2
	var w := float(v.w)
	var d := float(v.h)
	for cx in range(0, v.w, CHUNK):
		var b := Kit3D.Builder.new()
		var x1 := minf(cx + CHUNK, w)
		var mid := (cx + x1) * 0.5
		var len_ := x1 - cx
		b.box(wall, Vector3(mid, TALL * 0.5, 0.4), Vector3(len_, TALL, 1.2))
		b.box(trim, Vector3(mid, 0.16, 1.04), Vector3(len_, 0.36, 0.14))
		b.box(trim, Vector3(mid, TALL - 0.1, 1.04), Vector3(len_, 0.24, 0.18))
		b.box(wall, Vector3(mid, 0.10, d - 0.4), Vector3(len_, 0.46, 0.8))
		b.box(trim, Vector3(mid, 0.36, d - 0.4), Vector3(len_, 0.10, 0.92))
		for x in range(cx, int(x1), 3):
			var px := x + 1.0
			if px < 3.0:
				continue
			match v.map_id:
				"dungeon2":
					b.lathe(wall, Vector3(px, 0, 1.16), [Vector2(0.34, 0), Vector2(0.34, 0.18), Vector2(0.24, 0.28), Vector2(0.21, TALL - 0.5), Vector2(0.33, TALL - 0.3), Vector2(0.33, TALL)], 14)
				_:
					b.box(trim, Vector3(px, TALL * 0.5, 1.06), Vector3(0.36, TALL, 0.26))
		b.commit(v)
	for sx in [0.4, w - 0.4]:
		for z0 in range(1, v.h - 1, CHUNK):
			var b := Kit3D.Builder.new()
			var z1 := minf(z0 + CHUNK, d - 0.8)
			var face := 0.47 if sx < 1.0 else -0.47
			b.box(wall, Vector3(sx, TALL * 0.5, (z0 + z1) * 0.5), Vector3(0.9, TALL, z1 - z0))
			b.box(trim, Vector3(sx + face, 0.16, (z0 + z1) * 0.5), Vector3(0.14, 0.36, z1 - z0))
			b.box(trim, Vector3(sx, TALL, (z0 + z1) * 0.5), Vector3(1.05, 0.14, z1 - z0))
			for z in range(z0 + 1, int(z1), 3):
				b.box(trim, Vector3(sx + face, TALL * 0.5, z), Vector3(0.24, TALL, 0.32))
			b.commit(v)
	_wall_dressing(v)

## Schmuck und Licht der Rückwand, zwischen den Pfeilern bei x = 1 + 3n.
static func _wall_dressing(v: Land3D) -> void:
	var b := Kit3D.Builder.new()
	for i in range(1, 7):
		var x := i * 3 + 2.5
		if x > v.w - 1.2:
			break
		var p := Vector3(x, 0, 1.02)
		match v.map_id:
			"dungeon":
				var copper := v.solid("plate", Color(0.92, 0.56, 0.36), 0.5, 0.3)
				var dark := v.solid("plate", Color(0.40, 0.38, 0.36))
				b.pipe(copper, p + Vector3(-1.4, 2.35, 0.12), p + Vector3(1.4, 2.35, 0.12), 0.13)
				if i % 2:
					# geborstenes Rohr, aus dem Giftbrühe läuft
					b.pipe(copper, p + Vector3(0, 2.35, 0.12), p + Vector3(0, 1.5, 0.12), 0.17)
					b.cyl(dark, p + Vector3(0, 1.42, 0.12), 0.22, 0.12, 12)
					var goo := Fx.liquid_material(Color(0.12, 0.34, 0.02), Color(0.66, 1.0, 0.30), Vector2(0, 0.9))
					goo.set_shader_parameter("fall", 1.0)
					Kit3D.quad(v, p + Vector3(0, 0.74, 0.16), Vector2(0.24, 1.45), goo)
					var pool := Fx.liquid_material(Color(0.12, 0.34, 0.02), Color(0.62, 0.95, 0.28), Vector2(0.05, 0.1))
					b.lathe(pool, p + Vector3(0, 0.0, 0.42), [Vector2(0.52, 0.0), Vector2(0.50, 0.03), Vector2(0, 0.035)], 16)
					Kit3D.pulse(Kit3D.lamp(v, p + Vector3(0, 0.8, 0.9), Color(0.62, 1.0, 0.32), 3.6, 1.5), 2.2 + i * 0.2)
				else:
					_cage_lamp(v, b, p + Vector3(0, 1.75, 0.16), Color(1.0, 0.70, 0.36))
			"dungeon2":
				# hohes Fenster in die Nacht über der Stadt
				b.box(Kit3D.plain(Color(0.95, 0.72, 0.32), 0.0, 0.35, 0.6), p + Vector3(0, 1.75, 0.0), Vector3(1.42, 2.02, 0.10))
				Kit3D.quad(v, p + Vector3(0, 1.75, 0.06), Vector2(1.26, 1.86), _city(i))
				for k in [-0.21, 0.21]:
					b.box(Kit3D.plain(Color(0.95, 0.72, 0.32), 0.0, 0.35, 0.6), p + Vector3(k, 1.75, 0.07), Vector3(0.05, 1.86, 0.04))
				if i % 2 == 0:
					var s := p + Vector3(-1.5, 1.5, 0.50)
					b.box(Kit3D.plain(Color(1.0, 0.84, 0.50), 2.0), s, Vector3(0.12, 0.26, 0.12))
					Kit3D.halo(v, s + Vector3(0, 0, 0.1), Color(1.0, 0.80, 0.42, 0.45), 1.5)
					Kit3D.lamp(v, s + Vector3(0, 0, 0.5), Color(1.0, 0.82, 0.50), 4.4, 1.5)
			"dungeon3":
				if i % 2:
					v._banner(p + Vector3(0, 2.85, 0.10), Vector2(1.0, 2.1), Color(0.74, 0.06, 0.06) if i % 4 == 1 else Color(0.12, 0.08, 0.12), i + 5)
				else:
					_brazier(v, b, p + Vector3(0, 0, 0.42), Color(1.0, 0.50, 0.20))
	b.commit(v)

static func _city(i: int) -> Material:
	var m := Fx.scenery_material(load("res://assets/backdrops/city/near.png"),
		Color(0.06, 0.06, 0.17), Color(0.36, 0.22, 0.42), Color(1.0, 0.76, 0.52), 0.2, 1.0)
	m.set_shader_parameter("window", Vector4(fposmod(i * 0.23, 0.5), 0.15, 0.42, 0.7))
	return m

static func _cage_lamp(v: Land3D, b: Kit3D.Builder, p: Vector3, color: Color) -> void:
	var iron := Kit3D.plain(Color(0.12, 0.11, 0.10), 0.0, 0.5, 0.4)
	b.box(Kit3D.plain(color, 2.2), p, Vector3(0.16, 0.24, 0.16))
	b.box(iron, p + Vector3(0, 0.16, 0), Vector3(0.28, 0.06, 0.28))
	b.box(iron, p + Vector3(0, -0.15, 0), Vector3(0.22, 0.05, 0.22))
	Kit3D.halo(v, p + Vector3(0, 0, 0.12), Color(color, 0.40), 1.5)
	Kit3D.flicker(Kit3D.lamp(v, p + Vector3(0, -0.2, 0.7), color, 4.2, 1.5))

static func _brazier(v: Land3D, b: Kit3D.Builder, p: Vector3, color: Color) -> void:
	var iron := Kit3D.plain(Color(0.14, 0.12, 0.12), 0.0, 0.5, 0.4)
	b.lathe(iron, p, [Vector2(0.20, 0), Vector2(0.06, 0.12), Vector2(0.05, 0.62), Vector2(0.28, 0.86), Vector2(0.24, 0.86), Vector2(0, 0.76)], 12)
	Kit3D.fire(v, p + Vector3(0, 0.88, 0), color, 0.62, 4.6, 1.8)

## Mauerblöcke im Raum: zusammenhängende Rechtecke suchen, je Thema aufbauen.
static func _blocks(v: Land3D, look: Dictionary) -> void:
	var seen := {}
	var k := 0
	for y in range(1, v.h - 1):
		for x in range(1, v.w - 1):
			if not _is_wall(v, x, y) or seen.has(Vector2i(x, y)):
				continue
			var bw := 1
			while x + bw < v.w - 1 and _is_wall(v, x + bw, y) and not seen.has(Vector2i(x + bw, y)):
				bw += 1
			var bh := 1
			var ok := true
			while ok and y + bh < v.h - 1:
				for i in bw:
					ok = ok and _is_wall(v, x + i, y + bh)
				if ok:
					bh += 1
			for j in bh:
				for i in bw:
					seen[Vector2i(x + i, y + j)] = true
			_block(v, look, Rect2(x, y, bw, bh), k)
			k += 1

static func _block(v: Land3D, look: Dictionary, r: Rect2, k: int) -> void:
	var b := Kit3D.Builder.new()
	var wall := v.solid(look["wall"], look["wtint"])
	var trim := v.solid(look["trim"], look["ttint"])
	var c := Vector3(r.get_center().x, 0, r.get_center().y)
	var size := Vector3(r.size.x - 0.12, 0, r.size.y - 0.12)
	var front := c + Vector3(0, 0, size.z * 0.5)
	match v.map_id:
		"dungeon":
			# Kesselbank: Sockel, stehende Tanks, Verrohrung, grüne Schaugläser
			var copper := v.solid("plate", Color(0.92, 0.56, 0.36), 0.5, 0.3)
			var red := v.solid("plate", Color(0.86, 0.34, 0.24))
			var glow := Kit3D.plain(Color(0.62, 1.0, 0.28), 1.6)
			b.box(trim, c + Vector3(0, 0.26, 0), Vector3(size.x, 0.52, size.z))
			b.box(copper, c + Vector3(0, 0.54, 0), Vector3(size.x + 0.08, 0.07, size.z + 0.08))
			for i in int(r.size.x):
				for j in int(r.size.y):
					var p := Vector3(r.position.x + i + 0.5, 0.56, r.position.y + j + 0.5)
					var m := red if (i + j + k) % 3 == 0 else copper
					var tall := 0.95 if (i + j) % 2 == 0 else 0.70
					b.lathe(m, p, [Vector2(0.38, 0), Vector2(0.40, 0.08), Vector2(0.40, tall - 0.12), Vector2(0.30, tall), Vector2(0.10, tall + 0.07), Vector2(0.10, tall + 0.22)], 16)
					b.cyl(trim, p + Vector3(0, tall * 0.42, 0), 0.425, 0.07, 16)
					if j == int(r.size.y) - 1:
						b.box(glow, p + Vector3(0, tall * 0.68, 0.38), Vector3(0.16, 0.20, 0.07))
			if r.size.x > 1:
				b.pipe(trim, Vector3(r.position.x + 0.5, 1.62, c.z), Vector3(r.end.x - 0.5, 1.62, c.z), 0.08)
			Kit3D.pulse(Kit3D.lamp(v, front + Vector3(0, 0.9, 0.7), Color(0.62, 1.0, 0.34), 3.0, 1.0), 2.0 + k * 0.17)
			if k % 3 == 1:
				Kit3D.smoke(v, c + Vector3(0, 1.8, 0), Color(0.62, 0.70, 0.46, 0.22), 0.6, 8)
		"dungeon2":
			# Marmorsockel mit Goldkante, darauf Tresor, Münzberg oder Säulen
			var gold := v.solid("plate", Color(1.0, 0.76, 0.34), 0.35, 0.55)
			b.box(wall, c + Vector3(0, 0.42, 0), Vector3(size.x, 0.84, size.z))
			b.box(gold, c + Vector3(0, 0.06, 0), Vector3(size.x + 0.10, 0.12, size.z + 0.10))
			b.box(gold, c + Vector3(0, 0.86, 0), Vector3(size.x + 0.10, 0.08, size.z + 0.10))
			if k % 2:
				for i in int(r.size.x):
					b.lathe(wall, Vector3(r.position.x + i + 0.5, 0.9, c.z), [Vector2(0.30, 0), Vector2(0.30, 0.12), Vector2(0.20, 0.22), Vector2(0.18, 1.5), Vector2(0.28, 1.65), Vector2(0.28, 1.78), Vector2(0, 1.78)], 14)
			else:
				_coins(b, c + Vector3(0, 0.90, 0), minf(size.x, size.z) * 0.42, 30 + k)
				b.box(v.solid("wood", Color(0.66, 0.42, 0.28)), c + Vector3(size.x * 0.28, 1.08, -0.1), Vector3(0.52, 0.36, 0.36), Basis(Vector3.UP, 0.3))
			Kit3D.lamp(v, front + Vector3(0, 1.2, 0.7), Color(1.0, 0.82, 0.46), 3.0, 0.9)
		"dungeon3":
			# Mauerstück mit Zinnen, Banner und Spießen
			b.box(wall, c + Vector3(0, 0.62, 0), Vector3(size.x, 1.24, size.z))
			b.box(trim, c + Vector3(0, 0.10, 0), Vector3(size.x + 0.12, 0.22, size.z + 0.12))
			b.box(trim, c + Vector3(0, 1.22, 0), Vector3(size.x + 0.06, 0.12, size.z + 0.06))
			Shrine.roof(b, v.solid, c + Vector3(0, 1.30, 0), size.x + 0.42, size.z + 0.42, 0.20 + size.z * 0.10, Color(0.50, 0.47, 0.56), 0.14, 0.12, Basis.IDENTITY, trim)
			if k % 2 == 0:
				v._banner(front + Vector3(0, 1.16, 0.06), Vector2(0.62, 0.95), Color(0.74, 0.06, 0.06), k % 8)
				Kit3D.lamp(v, front + Vector3(0, 0.9, 0.9), Color(1.0, 0.46, 0.22), 2.8, 0.9)
			else:
				Shrine.lampions(v._lit, front + Vector3(-size.x * 0.42, 1.24, 0.16), front + Vector3(size.x * 0.42, 1.24, 0.16), int(r.size.x) + 1, 0.05, 0.12, v._glows, 0)
				Kit3D.flicker(Kit3D.lamp(v, front + Vector3(0, 1.0, 0.8), Color(1.0, 0.44, 0.20), 3.4, 1.3))
		_:
			# Leere: geborstene Monolithen mit fahlen Kristallen
			b.boulder(wall, c + Vector3(0, 0.55, 0), Vector3(0.95, 2.3, 0.85), 600 + k, 8)
			for i in 4:
				var a := i * 1.7 + k
				b.boulder(trim, c + Vector3(cos(a) * 0.42, 0.05, sin(a) * 0.38), Vector3(0.40, 0.42, 0.36), 640 + k * 5 + i, 5)
			_crystal(v, b, c + Vector3(0.30, 0.1, 0.36), 0.62)
	b.commit(v)

static func _coins(b: Kit3D.Builder, at: Vector3, radius: float, count: int) -> void:
	var gold := Kit3D.plain(Color(1.0, 0.76, 0.26), 0.12, 0.32, 0.6)
	b.lathe(gold, at, [Vector2(radius, 0), Vector2(radius * 0.7, radius * 0.22), Vector2(radius * 0.25, radius * 0.45), Vector2(0, radius * 0.48)], 14)
	for i in count:
		var t := float(i) / count
		var a := i * 2.4
		var rad := radius * (0.25 + 0.95 * t)
		b.cyl(gold, at + Vector3(cos(a) * rad, radius * 0.46 * maxf(1.0 - t * 1.05, 0.0) + 0.01, sin(a) * rad), 0.07, 0.03, 8,
			Basis(Vector3(cos(a * 3.0), 0, sin(a * 3.0)), 0.5))

static func _crystal(v: Land3D, b: Kit3D.Builder, p: Vector3, size: float) -> void:
	var m := Kit3D.plain(Color(0.66, 0.80, 1.0), 0.9, 0.2)
	for i in 4:
		var bs := Basis(Vector3(cos(i * 1.9), 0, sin(i * 1.9)), 0.12 + i * 0.16)
		b.lathe(m, p, [Vector2(0.03, 0), Vector2(0.075, 0.08), Vector2(0.065, size * (1.0 - i * 0.18)), Vector2(0, size * (1.25 - i * 0.18))], 5, bs)
	Kit3D.halo(v, p + Vector3(0, size * 0.6, 0.1), Color(0.60, 0.76, 1.0, 0.34), 1.7)
	Kit3D.pulse(Kit3D.lamp(v, p + Vector3(0, 0.7, 0.45), Color(0.66, 0.80, 1.0), 3.6, 1.3), 3.0)

## Die Leere: eine Scholle über dem Abgrund, ringsum treibende Trümmer.
static func _abyss(v: Land3D, look: Dictionary) -> void:
	var rock := v.solid("ash", Color(0.44, 0.50, 0.66))
	var edge := v.solid("ash", look["wtint"])
	var w := float(v.w)
	var d := float(v.h)
	var b := Kit3D.Builder.new()
	for i in 30:
		var x := 0.6 + i * (w - 1.2) / 29.0
		for z in [0.85, d - 0.85]:
			b.boulder(edge if z < 2.0 else rock, Vector3(x, -0.12 if z < 2.0 else -0.30, z + sin(i * 2.1) * 0.16),
				Vector3(1.0, 0.5 + v.noise2(i, int(z)) * (0.9 if z < 2.0 else 0.3), 0.9), 800 + i + int(z) * 40, 5)
			b.boulder(rock, Vector3(x, -1.5, z + (0.5 if z < 2.0 else -0.4)), Vector3(1.5, 2.6 + v.noise2(i, 3) * 1.4, 1.3), 900 + i + int(z) * 40, 5)
	for i in 16:
		var z := 1.2 + i * (d - 2.4) / 15.0
		for x in [0.85, w - 0.85]:
			b.boulder(edge, Vector3(x + sin(i * 1.7) * 0.14, -0.16, z), Vector3(0.9, 0.6 + v.noise2(i, int(x)) * 0.8, 1.0), 1000 + i + int(x) * 20, 5)
	b.commit(v)
	for i in 16:
		var fb := Kit3D.Builder.new()
		var s := v.rng.randf_range(0.5, 2.2)
		fb.boulder(rock, Vector3.ZERO, Vector3(s * 1.3, s, s), 1100 + i, 6)
		var m := fb.commit(v, false)
		var back := i < 9
		m.position = Vector3(v.rng.randf_range(-4, w + 4), v.rng.randf_range(-2.5, 1.6), v.rng.randf_range(-9, -2)) if back \
			else Vector3(-2.5 - v.rng.randf() * 4.0 if i % 2 else w + 2.5 + v.rng.randf() * 4.0, v.rng.randf_range(-3, 0.2), v.rng.randf_range(1, d))
		var y := m.position.y
		var t := v.rng.randf_range(3.0, 5.5)
		var tw := m.create_tween().set_loops()
		tw.tween_property(m, "position:y", y + 0.45, t).set_trans(Tween.TRANS_SINE)
		tw.tween_property(m, "position:y", y, t).set_trans(Tween.TRANS_SINE)
	Kit3D.halo(v, Vector3(w * 0.5, 1.0, -11.0), Color(0.42, 0.54, 0.86, 0.55), 26.0)
	Cards.mist(v, Vector3(w * 0.5, -1.2, -3.0), 34.0, Color(0.56, 0.66, 0.90, 0.20), 6, 4.0)
	Kit3D.motes(v, Vector3(w * 0.5, 1.2, d * 0.5), Vector3(w * 0.5, 1.6, d * 0.5), Color(0.80, 0.88, 1.0, 0.8), 50, 0.06, Vector3(0.02, 0.10, 0))

## Ausgang auf Kachel (1,1): Torbogen, durch den Tageslicht fällt.
static func _exit(v: Land3D) -> void:
	var b := Kit3D.Builder.new()
	var stone := v.solid("flagstone", Color(0.90, 0.88, 0.86))
	var p := Vector3(1.55, 0, 1.06)
	b.box(stone, p + Vector3(0, 0.03, 0.10), Vector3(1.5, 0.08, 0.5))
	Shrine.torii(b, v.solid, p + Vector3(0, 0, 0.14), 1.24, 2.05)
	Shrine.rope(b, v.solid, p + Vector3(-0.5, 1.36, 0.24), p + Vector3(0.5, 1.36, 0.24), 0.10, 0.06)
	b.box(Kit3D.plain(Color(0.34, 0.50, 0.78), 0.8), p + Vector3(0, 0.82, -0.02), Vector3(0.92, 1.64, 0.10))
	b.commit(v)
	Kit3D.halo(v, p + Vector3(0, 0.9, 0.2), Color(0.46, 0.66, 1.0, 0.30), 2.6)
	Kit3D.lamp(v, p + Vector3(0, 1.0, 0.8), Color(0.60, 0.76, 1.0), 3.4, 1.1)
	v.decal(Fx.light_texture(), p + Vector3(0.1, 0, 0.75), Vector2(1.8, 1.7), Color(0.70, 0.86, 1.0, 0.40), true)
