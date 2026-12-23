class_name Fortress
extends Chapter
## Kapitel "The Gate That Never Opens": Der Spalter trennt die Gefährten. Jede*r
## steht in einem eigenen Gang und kann nur Tore der anderen öffnen; Abbrechen
## wechselt die Figur. Erst zusammen kommen sie in den Hof.
##
##   Helen (oben)     Kette 1 -> Tor B1    Kette 2 -> Tor C2
##   Janosch (Mitte)  Feuer 1 -> Tor C1    Feuer 2 -> alle Tore, Wiedersehen
##   Finni (unten)    Winde   -> Tor A1    Platte  -> Tor B2, solange er steht

const TRAP := Vector2i(4, 6)
const START := {"serena": Vector2i(6, 2), "milo": Vector2i(6, 6), "rax": Vector2i(6, 10)}
const TINT := {"serena": Color(0.50, 0.80, 1.0), "milo": Color(1.0, 0.62, 0.26), "rax": Color(0.40, 1.0, 0.86)}
const PLATE := Vector2i(14, 10)
const REUNION := Vector2i(17, 2)

var gates := {}
var plate: MeshInstance3D

func setup() -> void:
	for e: Array in [["A1", 9, 1, "rax"], ["A2", 13, 1, "milo"], ["B1", 9, 5, "serena"], ["B2", 13, 5, "rax"], ["C1", 9, 9, "milo"], ["C2", 13, 9, "serena"]]:
		var x: int = e[1]
		var y: int = e[2]
		gates[e[0]] = gate([Vector2i(x, y), Vector2i(x, y + 1), Vector2i(x, y + 2)], TINT[e[3]])
	gates["door"] = gate([Vector2i(5, 6)], Color(1.0, 0.36, 0.24))
	_device(Vector2i(8, 1), "serena", "chain1", "B1", "Helen cuts the chain. Somewhere below, a gate drops.")
	_device(Vector2i(11, 5), "milo", "fire1", "C1", "Janosch lights the brazier. A lock melts in the lowest passage.")
	_device(Vector2i(11, 9), "rax", "winch", "A1", "Finni turns the winch. Far above, iron moves.")
	_device(Vector2i(12, 1), "serena", "chain2", "C2", "The second chain falls. Finni's way is clear.")
	_device(Vector2i(15, 5), "milo", "fire2", "", "")
	# Trittplatte für Finni
	var b := Kit3D.Builder.new()
	b.box(world.solid("plate", Color(0.62, 0.60, 0.66), 0.5, 0.4), Vector3.ZERO, Vector3(0.86, 0.10, 0.86))
	b.box(Kit3D.plain(TINT["rax"], 1.4), Vector3(0, 0.055, 0), Vector3(0.44, 0.02, 0.44))
	plate = b.commit(world)
	plate.position = Vector3(PLATE.x + 0.5, 0.05, PLATE.y + 0.5)
	if s.get("whole", false):
		_all_open(true)
	elif s.has("tiles"):
		_restore()

func goal() -> String:
	if s.get("whole", false):
		return "Together again. The Divider is waiting in the courtyard."
	if field.split:
		return "%s: switch companion.  Open the way for each other." % _key()
	return "Find a way through the inner gate."

## Kette, Feuerschale oder Winde: nur die passende Figur kommt an sie heran.
func _device(t: Vector2i, who: String, key: String, opens: String, line: String) -> void:
	var p := world.spot(t) + Vector3(0, 0, -0.12)
	var b := Kit3D.Builder.new()
	var iron := world.solid("plate", Color(0.46, 0.44, 0.48), 0.5, 0.4)
	var wood := world.solid("wood", Color(0.52, 0.34, 0.26))
	match key.left(4):
		"chai":
			b.box(wood, p + Vector3(0, 0.75, 0), Vector3(0.16, 1.5, 0.16))
			b.box(wood, p + Vector3(0, 1.45, 0.16), Vector3(0.14, 0.14, 0.5))
			for i in 7:
				b.box(iron, p + Vector3(0, 1.32 - i * 0.19, 0.36), Vector3(0.12, 0.16, 0.04), Basis(Vector3.UP, 0.0 if i % 2 else 1.5))
		"fire":
			b.lathe(iron, p, [Vector2(0.24, 0), Vector2(0.07, 0.12), Vector2(0.06, 0.55), Vector2(0.34, 0.84), Vector2(0.29, 0.84), Vector2(0, 0.72)], 12)
		_:
			for x: float in [-0.34, 0.34]:
				b.box(wood, p + Vector3(x, 0.40, 0), Vector3(0.12, 0.80, 0.40))
			b.cyl(wood, p + Vector3(-0.30, 0.56, 0), 0.20, 0.60, 12, Basis(Vector3.BACK, -PI * 0.5))
			b.beam(iron, p + Vector3(0.44, 0.56, 0), p + Vector3(0.44, 0.92, 0.12), 0.07)
	b.commit(world)
	gem(p + Vector3(0.44, 0, 0.22), TINT[who], 0.40)
	solid[t] = true
	if s.get(key, false):
		if key.begins_with("fire"):
			_ignite(p)
		return
	uses[t] = func() -> void:
		uses.erase(t)
		s[key] = true
		match key.left(4):
			"chai":
				AudioManager.play_sfx("katana_heavy")
			"fire":
				AudioManager.play_sfx("fire")
				_ignite(p)
			_:
				AudioManager.play_sfx("valve")
		if key == "fire2":
			_reunite()
			return
		open_gate(gates[opens])
		field.notice(line, TINT[who])

func _ignite(p: Vector3) -> void:
	Kit3D.fire(world, p + Vector3(0, 0.86, 0), Color(1.0, 0.62, 0.28), 0.8, 4.4, 2.0)

func stepped(t: Vector2i) -> bool:
	if super(t):
		return true
	if t == TRAP and not field.split and not s.get("whole", false):
		_divide()
		return true
	if field.split:
		_store()
		set_gate(gates["B2"], s.get("fire2", false) or _on_plate())
		plate.position.y = 0.0 if _on_plate() else 0.05
	return false

func _on_plate() -> bool:
	return field.tile_of("rax") == PLATE

func cancel() -> void:
	if field.split and field.state == "move" and not field.moving:
		AudioManager.play_sfx("menu")
		field.next_lead()
		field.notice(HERO_NAMES[field.ids[0]], TINT[field.ids[0]])

## Der Spalter schlägt zu: ein Schrei, ein Riss, drei Gänge.
func _divide() -> void:
	field.talk([["The Divider", "Three strangers, walking as one? Not through MY gate!"],
		["The Divider", "Let us see how long you last without each other."]], func() -> void:
		field.state = "locked"
		AudioManager.play_sfx("roar")
		AudioManager.play_sfx("stone_rise")
		await GameState.main._fade(1.0, 0.25)
		field.go_separate(START)
		_store()
		await get_tree().create_timer(0.4).timeout
		await GameState.main._fade(0.0, 0.5)
		field.talk([["Helen", "Janosch! Finni! Can you hear me?"],
			["Janosch", "Loud and clear. There's an iron gate in front of me."],
			["Finni", "Observation: the mechanisms here only open other people's gates."],
			["Janosch", "Then he built his prison wrong. (%s: switch companion)" % _key()]]))

func _key() -> String:
	return "B" if TouchControls.on_screen(get_tree()) else "X"

func _store() -> void:
	s["tiles"] = {"serena": field.tile_of("serena"), "milo": field.tile_of("milo"), "rax": field.tile_of("rax")}
	s["lead"] = field.ids[0]

## Nach einem Kampf stehen alle wieder dort, wo sie waren.
func _restore() -> void:
	for e: Array in [["chain1", "B1"], ["fire1", "C1"], ["winch", "A1"], ["chain2", "C2"]]:
		if s.get(e[0], false):
			open_gate(gates[e[1]], true)
	field.go_separate(s["tiles"], s["lead"])
	set_gate(gates["B2"], _on_plate(), true)

func _all_open(quick := false) -> void:
	for g: Dictionary in gates.values():
		open_gate(g, quick)

func _reunite() -> void:
	s["whole"] = true
	s.erase("tiles")
	field.state = "locked"
	_all_open()
	await get_tree().create_timer(1.1).timeout
	await GameState.main._fade(1.0, 0.35)
	field.go_together(REUNION)
	await GameState.main._fade(0.0, 0.4)
	field.talk([["Helen", "There you are."],
		["Janosch", "I turned nine at a gate like this. Alone, on the wrong side of it."],
		["Finni", "Correction to your records: that side now has three people on it."]])
	field._refresh_hud()
