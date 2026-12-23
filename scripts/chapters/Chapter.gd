class_name Chapter
extends Node
## Spielregeln eines Kapitels, eingehängt in Field: sichtbare Gegner, Truhen und
## das, was jedes Kapitel besonders macht (Unterklassen). Der Stand liegt in
## GameState.progress, damit er Kämpfe übersteht: das Feld wird danach neu gebaut.

const HERO_NAMES := {"serena": "Helen", "milo": "Janosch", "rax": "Finni"}

var field: Field
var world: Land3D
var s: Dictionary          # gemerkter Stand
var solid := {}            # Kacheln, auf denen etwas steht
var uses := {}             # Kachel -> Callable beim Ansprechen
var foes: Array = []       # {at, group, f, id, phase, k}
var clock := 0.0

static func create(map_id: String) -> Chapter:
	match map_id:
		"dungeon": return Smokeworks.new()
		"dungeon2": return Spire.new()
		"dungeon3": return Fortress.new()
		"dungeon4": return Hollow.new()
	return null

func begin(f: Field) -> void:
	field = f
	world = f.world
	if not GameState.progress.has(f.map_id):
		GameState.progress[f.map_id] = {"beaten": [], "opened": []}
	s = GameState.progress[f.map_id]
	var list: Array = f.map.get("foes", [])
	for k in list.size():
		if not (s["beaten"] as Array).has(k):
			_spawn_foe(k, list[k][0], list[k][1])
	for chest: Array in f.map.get("chests", []):
		_chest(chest[0], chest[1])
	if f.map.has("rest"):
		_lantern(f.map["rest"])
	setup()
	if not s.has("seen"):
		s["seen"] = true
		field.announce(Tale.CHAPTERS[f.map_id])

## ---------- Für die Unterklassen ----------

func setup() -> void:
	pass

## Ziel in einer Zeile, steht oben unter dem Kartennamen.
func goal() -> String:
	return ""

func blocks(t: Vector2i) -> bool:
	return solid.has(t)

func bump(_t: Vector2i) -> void:
	pass

func tick(_delta: float) -> void:
	pass

func cancel() -> void:
	pass

## Nach jedem Schritt der Gruppe; true = hier geht es vorerst nicht weiter.
func stepped(t: Vector2i) -> bool:
	if field.truce > 0:
		field.truce -= 1
		return false
	for foe: Dictionary in foes:
		var d: Vector2i = t - (foe["at"] as Vector2i)
		if maxi(absi(d.x), absi(d.y)) <= 1:
			fight(foe)
			return true
	return false

func use(t: Vector2i) -> bool:
	if uses.has(t):
		(uses[t] as Callable).call()
		return true
	return false

func _process(delta: float) -> void:
	clock += delta
	for foe: Dictionary in foes:
		var f: Figure3D = foe["f"]
		f.show_frame(Figures.picture(foe["id"], "idle", clock * 5.0 + foe["phase"]))
		f.flip_h = field.player.position.x < f.position.x
	if field.state == "move" or field.moving:
		tick(delta)

## ---------- Gegner und Truhen ----------

func _spawn_foe(k: int, at: Vector2i, group: Array) -> void:
	var f := Figure3D.create(world, world.pitch, 1.2)
	var id: String = GameState.ENEMIES[group[0]]["sprite"]
	f.show_frame(Figures.picture(id, "idle", 0))
	f.position = world.spot(at)
	var ring := world.decal(Fx.light_texture(), f.position, Vector2(3.0, 2.4), Color(1.0, 0.24, 0.16, 0.34), true)
	field._breathe(ring, Vector3.ONE, Vector3(1.16, 1.16, 1.0), 0.8)
	foes.append({"at": at, "group": group, "f": f, "id": id, "phase": randf() * 6.0, "k": k, "ring": ring})
	solid[at] = true
	uses[at] = func() -> void: fight(foes.filter(func(e: Dictionary) -> bool: return e["at"] == at)[0])

## Der Gegner springt die Gruppe an, dann beginnt der Kampf.
func fight(foe: Dictionary) -> void:
	field.state = "locked"
	s["fighting"] = foe["k"]
	(foe["f"] as Figure3D).hop(0.4)
	GameState.main.start_battle(foe["group"], field.map_id, field.player_tile)

## Schreinlaterne vor dem Boss: ansprechen heilt die ganze Gruppe.
func _lantern(at: Vector2i) -> void:
	var b := Kit3D.Builder.new()
	var warm := Color(1.0, 0.74, 0.40)
	var flame := Shrine.toro(b, world.solid, world.spot(at) + Vector3(0, 0, -0.1), 0.92, warm, 3)
	b.commit(world)
	Kit3D.halo(world, flame + Vector3(0, 0, 0.15), Color(warm, 0.55), 1.9)
	Kit3D.pulse(Kit3D.lamp(world, flame + Vector3(0, 0.3, 0.5), warm, 3.6, 1.5), 3.0)
	Kit3D.motes(world, flame, Vector3(0.5, 0.5, 0.4), Color(1.0, 0.86, 0.56, 1.0), 8, 0.07, Vector3(0, 0.2, 0))
	solid[at] = true
	uses[at] = func() -> void:
		GameState.rest()
		AudioManager.play_sfx("heal")
		for f: Figure3D in [field.player, field.follower, field.follower2]:
			f.hop(0.16)
		field.notice("You rest by the lantern. Everyone is fully restored.", Color(1.0, 0.88, 0.62))

## Räumt alle Gegner ab (ohne Beute).
func dismiss_foes() -> void:
	for foe: Dictionary in foes:
		solid.erase(foe["at"])
		uses.erase(foe["at"])
		(foe["f"] as Node).queue_free()
		(foe["ring"] as Node).queue_free()
	foes.clear()

func _chest(at: Vector2i, item: String) -> void:
	var b := Kit3D.Builder.new()
	var wood := world.solid("wood", Color(0.62, 0.36, 0.26))
	var iron := Kit3D.plain(Color(0.86, 0.66, 0.30), 0.1, 0.4, 0.5)
	var p := world.spot(at) + Vector3(0, 0, -0.1)
	b.box(wood, p + Vector3(0, 0.20, 0), Vector3(0.66, 0.40, 0.44))
	for x: float in [-0.26, 0.26]:
		b.box(iron, p + Vector3(x, 0.20, 0), Vector3(0.07, 0.42, 0.47))
	b.commit(world)
	solid[at] = true
	var lid := Kit3D.Builder.new()
	lid.box(wood, Vector3(0, 0.08, 0.22), Vector3(0.68, 0.16, 0.46))
	lid.box(iron, Vector3(0, 0.05, 0.45), Vector3(0.14, 0.16, 0.05))
	var m := lid.commit(world)
	m.position = p + Vector3(0, 0.40, -0.22)
	if (s["opened"] as Array).has(at):
		m.rotation.x = -1.2
		return
	var shine := Kit3D.halo(world, p + Vector3(0, 0.5, 0.3), Color(1.0, 0.84, 0.44, 0.4), 1.4)
	uses[at] = func() -> void:
		uses.erase(at)
		(s["opened"] as Array).append(at)
		shine.queue_free()
		m.create_tween().tween_property(m, "rotation:x", -1.2, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		AudioManager.play_sfx("coin")
		GameState.add_item(item)
		field.notice("Found: %s" % item, Color(1.0, 0.88, 0.5))

## ---------- Bausteine ----------

## Leuchtender Edelstein auf einem kleinen Pfosten; zeigt, was zusammengehört.
func gem(p: Vector3, color: Color, tall := 0.62) -> MeshInstance3D:
	var b := Kit3D.Builder.new()
	var iron := Kit3D.plain(Color(0.16, 0.14, 0.15), 0.0, 0.5, 0.5)
	b.lathe(iron, p, [Vector2(0.11, 0), Vector2(0.05, 0.08), Vector2(0.045, tall), Vector2(0.10, tall + 0.05), Vector2(0, tall + 0.05)], 8)
	b.lathe(Kit3D.plain(color.darkened(0.25), 0.75, 0.3), p + Vector3(0, tall + 0.04, 0), [Vector2(0.02, 0), Vector2(0.14, 0.13), Vector2(0.14, 0.19), Vector2(0, 0.38)], 6)
	b.commit(world)
	return Kit3D.halo(world, p + Vector3(0, tall + 0.2, 0.1), Color(color.darkened(0.15), 0.62), 1.3)

## Fallgitter quer über einige Kacheln; sinkt beim Öffnen in den Boden.
func gate(tiles: Array, tint: Color) -> Dictionary:
	var b := Kit3D.Builder.new()
	var iron := world.solid("plate", Color(0.42, 0.40, 0.44), 0.5, 0.4)
	var first: Vector2i = tiles[0]
	var last: Vector2i = tiles[-1]
	var along := Vector3(last.x - first.x, 0, last.y - first.y)
	var a := Vector3(first.x + 0.5, 0, first.y + 0.5) - along.normalized() * 0.5
	var c := Vector3(last.x + 0.5, 0, last.y + 0.5) + along.normalized() * 0.5
	if along == Vector3.ZERO:
		a = Vector3(first.x + 0.5, 0, first.y)
		c = Vector3(first.x + 0.5, 0, first.y + 1.0)
	var n := int(a.distance_to(c) * 4.0)
	for i in n + 1:
		var p := a.lerp(c, float(i) / n)
		b.beam(iron, p, p + Vector3(0, 1.45, 0), 0.07)
		b.lathe(iron, p + Vector3(0, 1.43, 0), [Vector2(0.07, 0), Vector2(0, 0.20)], 4)
	for y: float in [0.25, 0.80, 1.30]:
		b.beam(iron, a + Vector3(0, y, 0), c + Vector3(0, y, 0), 0.08)
	var m := b.commit(world)
	var mid := (a + c) * 0.5
	var glow := Kit3D.halo(world, mid + Vector3(0, 0.9, 0.15), Color(tint, 0.34), 2.0)
	for t: Vector2i in tiles:
		solid[t] = true
	return {"node": m, "tiles": tiles, "glow": glow, "open": false}

func open_gate(g: Dictionary, quick := false) -> void:
	set_gate(g, true, quick)

func set_gate(g: Dictionary, open: bool, quick := false) -> void:
	if g["open"] == open:
		return
	g["open"] = open
	for t: Vector2i in g["tiles"]:
		if open:
			solid.erase(t)
		else:
			solid[t] = true
	var m: MeshInstance3D = g["node"]
	var y := -1.75 if open else 0.0
	(g["glow"] as Node3D).visible = not open
	if quick:
		m.position.y = y
		return
	AudioManager.play_sfx("gate")
	m.create_tween().tween_property(m, "position:y", y, 0.8 if open else 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
