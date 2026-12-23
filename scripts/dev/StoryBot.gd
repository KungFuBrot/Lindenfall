class_name StoryBot
extends Node
## Spielt die ganze Geschichte über echte Eingaben durch: löst die Rätsel, weicht
## den Prüflichtern aus, kämpft und wartet die Zwischenszenen ab. Beweist, dass
## das Spiel lösbar ist, und misst Spielzeit und Stufe je Kapitel.
##   AUTOPLAY=quick   Kämpfe sofort gewonnen
##   AUTOPLAY=smart   Kämpfe spielt der BattleBot
##   PLAYORDER="dungeon3,dungeon,dungeon2"   andere Reihenfolge; ein einzelner Name
##                    spielt nur dieses Kapitel
##   PLAYSKIP=1       Zwischenszenen überspringen
## Schnell und wiederholbar mit:
##   godot --headless --fixed-fps 60 --path . --script tools/fixed_run.gd

const STEPS := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
const KEYS := {Vector2i.UP: "move_up", Vector2i.DOWN: "move_down", Vector2i.LEFT: "move_left", Vector2i.RIGHT: "move_right"}
const STEP := 0.18
# Aufgaben je Kapitel: use (ansprechen), go (betreten), lead (Figur wählen)
const PLANS := {
	"dungeon": [["use", Vector2i(3, 10)], ["use", Vector2i(12, 1)], ["use", Vector2i(8, 11)], ["use", Vector2i(3, 10)], ["rest"], ["boss"]],
	"dungeon2": [["go", Vector2i(18, 5)], ["go", Vector2i(1, 9)], ["rest"], ["boss"]],
	"dungeon3": [["trap", Vector2i(4, 6)], ["use", Vector2i(8, 1)], ["lead", "milo"], ["use", Vector2i(11, 5)], ["lead", "rax"], ["use", Vector2i(11, 9)],
		["lead", "serena"], ["use", Vector2i(12, 1)], ["lead", "rax"], ["go", Vector2i(14, 10)], ["lead", "milo"], ["use", Vector2i(15, 5)], ["rest"], ["boss"]],
	"dungeon4": [["round", 0], ["round", 1], ["round", 2], ["round", 3], ["rest"], ["boss"]],
}

var main: Main
var clock := 0.0           # Spielzeit
var fined := 0
var lost := 0
var fights := 0
var _press_wait := 0.0
var _fought: Battle

static func wanted() -> bool:
	return OS.get_environment("AUTOPLAY") != ""

func _process(delta: float) -> void:
	clock += delta
	if OS.get_environment("PLAYLOG") != "" and int(clock / 15.0) != int((clock - delta) / 15.0):
		var f := _field()
		_log("%s %s" % [main.current_screen, [f.map_id, f.player_tile, f.state, f.ids, f.chapter.s if f.chapter != null else {}, main.fade_rect.modulate.a] if f != null else ""])

func run(root: Main) -> void:
	main = root
	main.bot = "smart" if OS.get_environment("AUTOPLAY") == "smart" else ""
	var order := OS.get_environment("PLAYORDER").split(",", false)
	if order.is_empty():
		order = PackedStringArray(["dungeon", "dungeon2", "dungeon3"])
	if order.size() == 1:
		# Nur dieses Kapitel; alle anderen gelten als geschafft.
		for id: String in ["boss", "boss2", "boss3"]:
			GameState.set(id + "_defeated", id.replace("boss", "dungeon") != order[0])
	elif not order.has("dungeon4"):
		order.append("dungeon4")
	if order.size() == 1:
		main.goto_map("town", "start")
	else:
		main._on_title_start()
	await _until_map("town")
	_log("Im Dorf")
	for id in order:
		var since := clock
		await _shop()
		await _follow_portals(id)
		for task: Array in PLANS[id]:
			await _do(task, id)
		if id != "dungeon4":
			await _until_map("world")
		_log("%s fertig in %.0f s, Stufe %d, Gold %d, Kämpfe %d, Strafen %d, verloren %d" % [id, clock - since, GameState.party[0]["level"], GameState.gold, fights, fined, lost])
	while order.has("dungeon4") and not main.current_screen is Ending:
		await _idle()
	_log("Ziel erreicht")
	get_tree().quit()

func _log(text: String) -> void:
	print("STORY %5.0f s  %s" % [clock, text])

func _field() -> Field:
	return main.current_screen as Field if is_instance_valid(main.current_screen) else null

## Ein Bild warten und dabei erledigen, was gerade ansteht: Kämpfe, Gespräche,
## Fragen, Zwischenszenen.
func _idle() -> void:
	await get_tree().process_frame
	_press_wait -= get_process_delta_time()
	var screen := main.current_screen
	if not is_instance_valid(screen):
		return
	if screen is Battle and screen != _fought and (screen as Battle).ui_state != "":
		_fought = screen
		fights += 1
		var id: String = (screen as Battle).enemy_ids[0]
		if id.begins_with("boss"):
			_log("  %s: Stufen %s, Vorrat %s" % [id, GameState.party.map(func(m: Dictionary) -> int: return m["level"]), GameState.inventory])
		if main.bot == "":
			_win(screen)
		else:
			(screen as Battle).finished.connect(func(won: bool) -> void:
				if not won:
					lost += 1
					_log("Niederlage gegen %s" % [(screen as Battle).enemy_ids]))
	elif screen is Cinema:
		var c := screen as Cinema
		if not c._choices.is_empty() and _press_wait <= 0.0:
			_press_wait = 0.3
			_tap("confirm" if c._choices[c._choice].text == "Mira" else "move_down")
		elif OS.get_environment("PLAYSKIP") != "" and _press_wait <= 0.0 and Tale.naming != c.story:
			_press_wait = 0.6
			_tap("cancel")
	elif screen is Field and _press_wait <= 0.0:
		var f := screen as Field
		if f.state == "dialogue":
			_press_wait = 0.05 if f.dialog.typing() else 0.9   # Lesezeit
			if not f.dialog.typing():
				_tap("confirm")
		elif f.state == "ask":
			_press_wait = 0.4
			_tap("move_down" if f.ask_words[0][f.ask_index] == "No one." else "confirm")

func _win(b: Battle) -> void:
	await get_tree().create_timer(1.0).timeout
	for id: String in b.enemy_ids:
		if id == "boss4":
			GameState.boss4_defeated = true
		elif id.begins_with("boss"):
			GameState.set(id + "_defeated", true)
			GameState.apply_blessing(id)
	b.finished.emit(true)

func _tap(action: String) -> void:
	for down in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = down
		Input.parse_input_event(ev)

func _hold(d: Vector2i) -> void:
	for k: Vector2i in KEYS:
		if k == d:
			Input.action_press(KEYS[k])
		else:
			Input.action_release(KEYS[k])

func _until_map(id: String) -> void:
	_hold(Vector2i.ZERO)
	while _field() == null or _field().map_id != id or _field().state != "move":
		await _idle()

func _do(task: Array, map_id: String) -> void:
	match task[0]:
		"use":
			await _walk(map_id, task[1], true)
			await _face(task[1])
			_tap("confirm")
			await get_tree().create_timer(1.0).timeout
			await _settled(map_id)
		"go":
			await _walk(map_id, task[1], false)
			await _settled(map_id)
		"rest":
			await _do(["use", _field().map["rest"]], map_id)
		"trap":
			while _field() == null or not _field().split:
				if _field() != null and _field().state == "move":
					_hold(_next(_field(), task[1], false))
				else:
					_hold(Vector2i.ZERO)
				await _idle()
			await _settled(map_id)
		"lead":
			while _field().ids[0] != task[1]:
				_tap("cancel")
				await get_tree().create_timer(0.3).timeout
		"round":
			while _field() == null or int(_field().chapter.s["round"]) <= int(task[1]):
				if _field() != null and _field().state == "move":
					_hold(_next(_field(), Hollow.EXITS[Hollow.WAY[int(_field().chapter.s["round"])]][0], false))
				else:
					_hold(Vector2i.ZERO)
				await _idle()
			await _settled(map_id)
		"boss":
			var tries := 0
			while _field() != null and _field().map_id == map_id and tries < 8:
				tries += 1
				await _walk(map_id, Vector2i(18, 10), true)
				await _face(Vector2i(18, 10))
				_tap("confirm")
				await get_tree().create_timer(2.0).timeout
				while main.current_screen is Battle or _field() == null and not main.current_screen is Cinema and not main.current_screen is Ending:
					await _idle()

## Wartet, bis die Gruppe wieder laufen darf.
func _settled(map_id: String) -> void:
	_hold(Vector2i.ZERO)
	while _field() == null or _field().map_id != map_id or _field().state != "move" or _field().moving:
		await _idle()

func _face(t: Vector2i) -> void:
	_hold(Vector2i.ZERO)
	while _field() != null and _field().moving:
		await _idle()
	if _field() == null:
		return
	_hold(t - _field().player_tile)
	await _idle()
	await _idle()
	_hold(Vector2i.ZERO)

## Läuft zu einer Kachel (near: daneben). Kämpfe unterwegs werden ausgetragen,
## danach geht es weiter.
func _walk(map_id: String, goal: Vector2i, near: bool) -> void:
	var began := clock
	while true:
		if clock - began > 900.0:
			_log("FEHLER: %s unerreichbar in %s" % [goal, map_id])
			get_tree().quit(1)
			return
		var f := _field()
		if f == null or f.map_id != map_id or f.state != "move":
			_hold(Vector2i.ZERO)
			if f != null and f.map_id != map_id:
				return
			if main.current_screen is Cinema or main.current_screen is Ending:
				return
			if f != null and f.chapter is Spire and f.state == "locked" and f.toast != null:
				fined += 1
				while _field() != null and _field().state == "locked":
					await _idle()
			await _idle()
			continue
		var at := f.player_tile
		if at == goal or (near and absi(at.x - goal.x) + absi(at.y - goal.y) == 1):
			_hold(Vector2i.ZERO)
			if not f.moving:
				return
			await _idle()
			continue
		_hold(_next(f, goal, near))
		await _idle()

## Nächster Schritt: Suche über Kachel und Zeit, damit die Prüflichter der
## zweiten Plage umgangen werden; sonst schlicht der kürzeste Weg.
func _next(f: Field, goal: Vector2i, near: bool) -> Vector2i:
	var spire := f.chapter as Spire
	var start := f.player_tile
	var open: Array = [[start, 0, Vector2i.ZERO]]
	var seen := {[start, 0]: true}
	var best := Vector2i.ZERO
	while not open.is_empty():
		var c: Array = open.pop_front()
		var t: Vector2i = c[0]
		if t == goal or (near and absi(t.x - goal.x) + absi(t.y - goal.y) == 1):
			return c[2]
		if int(c[1]) > (90 if spire != null else 400):
			break
		var ways: Array = STEPS.duplicate()
		if spire != null:
			ways.append(Vector2i.ZERO)   # abwarten
		for d: Vector2i in ways:
			var to := t + d
			var n: int = int(c[1]) + 1
			var key := [to, n if spire != null else 0]
			if seen.has(key) or (to != goal and not _free(f, to)) or (to == goal and not near and not _free(f, to)):
				continue
			if spire != null and _lit(spire, to, n):
				continue
			seen[key] = true
			open.append([to, n, d if t == start and int(c[1]) == 0 else c[2]])
	return best

func _free(f: Field, t: Vector2i) -> bool:
	if not MapData.is_walkable(f.map, t) or f.npc_nodes.has(t):
		return false
	for p: Dictionary in f.map["portals"]:
		if p["pos"] == t and p["to"] != _want:
			return false
	if f.chapter == null or not f.chapter.blocks(t):
		return true
	return f.chapter.foes.any(func(e: Dictionary) -> bool: return e["at"] == t)   # Gegner werden bekämpft

func _lit(spire: Spire, t: Vector2i, n: int) -> bool:
	for k: float in [n - 1.3, n - 0.5, n + 0.3]:
		var keep := spire.clock
		spire.clock = keep + maxf(k, 0.0) * STEP * 1.15
		for l: Array in Spire.LIGHTS:
			var p := spire._where(l)
			if Vector2(t.x + 0.5 - p.x, t.y + 0.62 - p.z).length() < (Spire.REACH + 0.22) * float(l[4]):
				spire.clock = keep
				return true
		spire.clock = keep
	return false

var _want := ""

## Geht zu Fuß zum Eingang eines Kapitels.
func _follow_portals(id: String) -> void:
	_want = id
	if _field().map_id == "town":
		_want = "world"
		await _walk("town", Vector2i(10, 13), false)
		await _until_map("world")
		_want = id
	for p: Dictionary in MapData.get_map("world")["portals"]:
		if p["to"] == id:
			await _walk("world", p["pos"], false)
	await _until_map(id)
	_want = ""

## Einkauf wie ein umsichtiger Mensch: Tränke auffüllen, solange das Gold reicht.
func _shop() -> void:
	var wish := {"Revive": 2, "Potion": 6, "Ether": 3, "Elixir": 1 if GameState.bosses_defeated_count() > 0 else 0}
	for item: String in wish:
		while GameState.inventory.get(item, 0) < wish[item] and GameState.gold >= int(GameState.ITEMS[item]["price"]):
			GameState.gold -= int(GameState.ITEMS[item]["price"])
			GameState.add_item(item)
