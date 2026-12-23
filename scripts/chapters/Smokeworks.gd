class_name Smokeworks
extends Chapter
## Kapitel "The Fire That Never Sleeps": Giftbrühe sperrt die Durchgänge zwischen
## den vier Kesselräumen. Jedes Ventil hebt und senkt die Rinnen, deren
## Edelsteinfarben es trägt. Vier Drehungen genügen, festsitzen kann man nie
## (per Suche über alle Stellungen geprüft).

const TINTS := {"1": Color(0.10, 0.62, 1.0), "2": Color(1.0, 0.62, 0.08), "3": Color(0.62, 0.22, 1.0), "4": Color(1.0, 0.16, 0.36)}
const NAMES := {"1": "blue", "2": "amber", "3": "violet", "4": "rose"}
# Ventil: Kachel -> Rinnen, die es umschaltet
const VALVES := {Vector2i(3, 10): "1", Vector2i(12, 1): "12", Vector2i(8, 11): "34"}

var pools := {}     # Rinne -> Netze der Brühe
var shine := {}     # Rinne -> Lichthöfe der Edelsteine
var wheels := {}

func setup() -> void:
	if not s.has("flooded"):
		s["flooded"] = "123"
	var brew := Fx.liquid_material(Color(0.10, 0.26, 0.02), Color(0.66, 1.0, 0.30), Vector2(0.05, 0.12))
	for y in world.h:
		for x in world.w:
			var c := world.at(x, y)
			if not TINTS.has(c):
				continue
			var at := Vector3(x + 0.5, 0, y + 0.5)
			# Rost über der Rinne, darüber steigt die Brühe
			world.decal(Fx.light_texture(), at, Vector2(1.5, 1.5), Color(0, 0, 0, 0.8))
			var b := Kit3D.Builder.new()
			var iron := world.solid("plate", Color(0.36, 0.34, 0.33), 0.5, 0.4)
			for i in 5:
				b.box(iron, at + Vector3(-0.4 + i * 0.2, 0.02, 0), Vector3(0.07, 0.04, 1.0))
			b.commit(world, false)
			var pool := Kit3D.Builder.new()
			pool.box(brew, Vector3.ZERO, Vector3(1.0, 0.30, 1.0))
			var m := pool.commit(world, false)
			m.position = at
			(pools.get_or_add(c, []) as Array).append(m)
			Kit3D.motes(world, at + Vector3(0, 0.3, 0), Vector3(0.4, 0.1, 0.4), Color(0.66, 1.0, 0.30, 0.9), 5, 0.12, Vector3(0, 0.25, 0))
	# Farbpfosten an den Durchgängen
	for e: Array in [["1", 5.86, 2.9], ["1", 7.14, 2.9], ["2", 5.86, 7.9], ["2", 7.14, 7.9], ["3", 13.86, 2.9], ["3", 15.14, 2.9], ["4", 9.72, 5.75], ["4", 12.28, 7.25]]:
		(shine.get_or_add(e[0], []) as Array).append(gem(Vector3(e[1], 0, e[2]), TINTS[e[0]]))
	for t: Vector2i in VALVES:
		_valve(t, VALVES[t])
	for c: String in TINTS:
		_level(c, true)

func goal() -> String:
	return "Turn the valves: each one moves the sludge in its own colors."

func blocks(t: Vector2i) -> bool:
	return super(t) or (s["flooded"] as String).contains(world.at(t.x, t.y))

func bump(t: Vector2i) -> void:
	if TINTS.has(world.at(t.x, t.y)):
		field.notice("Boiling sludge. It will not let you pass.", Color(0.76, 1.0, 0.5))

func _valve(t: Vector2i, moves: String) -> void:
	var p := world.spot(t) + Vector3(0, 0, -0.1)
	var b := Kit3D.Builder.new()
	var copper := world.solid("plate", Color(0.92, 0.56, 0.36), 0.5, 0.3)
	b.lathe(copper, p, [Vector2(0.30, 0), Vector2(0.30, 0.10), Vector2(0.17, 0.16), Vector2(0.17, 0.78), Vector2(0.24, 0.84), Vector2(0.24, 0.94), Vector2(0, 0.98)], 14)
	b.commit(world)
	var w := Kit3D.Builder.new()
	var red := world.solid("plate", Color(0.96, 0.26, 0.18), 0.5, 0.2)
	for i in 10:
		var a0 := TAU * i / 10.0
		var a1 := TAU * (i + 1.1) / 10.0
		w.beam(red, Vector3(cos(a0), sin(a0), 0) * 0.34, Vector3(cos(a1), sin(a1), 0) * 0.34, 0.075)
		if i % 2 == 0:
			w.beam(red, Vector3.ZERO, Vector3(cos(a0), sin(a0), 0) * 0.34, 0.05)
	var wheel := w.commit(world)
	wheel.position = p + Vector3(0, 0.62, 0.30)
	wheels[t] = wheel
	for i in moves.length():
		gem(p + Vector3(-0.42 if i == 0 else 0.42, 0, 0.05), TINTS[moves[i]], 0.42)
	Kit3D.lamp(world, p + Vector3(0, 1.0, 0.8), Color(1.0, 0.80, 0.52), 2.6, 1.0)
	solid[t] = true
	uses[t] = _turn.bind(t)

func _turn(t: Vector2i) -> void:
	var moves: String = VALVES[t]
	var up := []
	var down := []
	for c in moves:
		var wet: String = s["flooded"]
		if wet.contains(c):
			s["flooded"] = wet.replace(c, "")
			down.append(NAMES[c])
		else:
			s["flooded"] = wet + c
			up.append(NAMES[c])
		_level(c)
	AudioManager.play_sfx("valve")
	AudioManager.play_sfx("sluice")
	var wheel: MeshInstance3D = wheels[t]
	wheel.create_tween().tween_property(wheel, "rotation:z", wheel.rotation.z - PI, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var parts := []
	if not down.is_empty():
		parts.append("The %s channel drains." % " and ".join(down))
	if not up.is_empty():
		parts.append("The %s channel fills." % " and ".join(up))
	field.notice("  ".join(parts), Color(1.0, 0.92, 0.74))

func _level(c: String, quick := false) -> void:
	var wet := (s["flooded"] as String).contains(c)
	var y := 0.02 if wet else -0.40
	for m: MeshInstance3D in pools.get(c, []):
		if quick:
			m.position.y = y
		else:
			m.create_tween().tween_property(m, "position:y", y, 0.9).set_trans(Tween.TRANS_SINE)
	for h: MeshInstance3D in shine.get(c, []):
		h.transparency = 0.0 if wet else 0.65
