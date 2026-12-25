class_name Main
extends Node
## Wurzelknoten: wechselt zwischen Feld (Stadt/Weltkarte/Dungeon) und Kampf,
## inkl. Überblendungen. Feldposition wird beim Kampfstart gemerkt.

var current_screen: Node = null
var fade_rect: ColorRect
var touch: TouchControls

# Merker, um nach einem Kampf an dieselbe Stelle zurückzukehren.
var field_return := {"map": "town", "pos": Vector2i(-1, -1)}
var bot := ""   # Prüfläufe: BattleBot, der die Kämpfe spielt (siehe StoryBot)
var battle_snapshot := {}  # Stand vor dem Kampf — nach einer Niederlage geht es von dort weiter

func _ready() -> void:
	GameState.main = self
	Fx.install_ui_theme()  # Pixelschrift + Fensterrahmen für alles, was folgt
	_setup_input()
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	fade_rect = ColorRect.new()
	fade_rect.color = Color.BLACK
	fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(fade_rect)
	# Bildschirm-Steuerung für Geräte ohne Tastatur (Web/Touch); bleibt über
	# allen Szenen bestehen und speist die Input-Actions ein.
	touch = TouchControls.new()
	add_child(touch)
	set_process(Kit3D.adaptive())
	if Kit3D.adaptive():
		# Eine Stufe über der zuletzt nötigen beginnen: so holt sich ein schnelleres
		# Gerät das bessere Bild zurück.
		Kit3D.save_power(get_tree(), maxi(GameState.thrift - 1, 0))
	if DevTools.wanted():
		var dev := DevTools.new()
		add_child(dev)
		dev.run(self)
	else:
		show_title()

## Zurück-Taste von Android: wirkt wie "B", auf dem Titelbild beendet sie das Spiel.
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST:
		return
	if current_screen is Title and not (current_screen as Title).panel_open():
		get_tree().quit()
		return
	for pressed: bool in [true, false]:
		var ev := InputEventAction.new()
		ev.action = "cancel"
		ev.pressed = pressed
		Input.parse_input_event(ev)

var _slow := 0           # Sekunden in Folge zu langsam bzw. flüssig
var _good := 0
var _frames := 0
var _span := 0.0
var _fps_before := 0.0   # Bildrate vor dem letzten Herunterschalten
var _useless := 0        # so oft hat es nichts gebracht

## Nur im Web und auf dem Handy: läuft das Spiel zwei Sekunden lang unter 52 Bildern je Sekunde,
## schaltet die Sparstufe hoch (Kit3D.LEVELS), bis es flüssig ist. Bringt das
## dreimal nichts, bremst etwas anderes (etwa der Energiesparmodus des Browsers),
## und das volle Bild kehrt zurück. Lange Bilder zählen nicht: Laden, anderer Tab,
## verdecktes Fenster.
func _process(delta: float) -> void:
	if delta > 0.25:
		_span = 0.0
		_frames = 0
		return
	_span += delta
	_frames += 1
	if _span < 1.0:
		return
	var fps := _frames / _span
	_span = 0.0
	_frames = 0
	_slow = _slow + 1 if fps < 52.0 else 0
	_good = _good + 1 if fps >= 55.0 else 0
	if _good == 10:   # diese Stufe genügt, auch beim nächsten Start
		GameState.remember_thrift(Kit3D.thrift)
	if _slow < 2 or Kit3D.thrift >= Kit3D.LEVELS.size() - 1:
		return
	_slow = 0
	_useless = _useless + 1 if fps < _fps_before * 1.06 else 0
	_fps_before = fps
	if _useless >= 3:
		Kit3D.save_power(get_tree(), 0)
		set_process(false)
	else:
		Kit3D.save_power(get_tree(), Kit3D.thrift + 1)
	GameState.remember_thrift(Kit3D.thrift)

func goto_map(map_id: String, spawn_id: String, exact_pos := Vector2i(-1, -1), truce := 0) -> void:
	await _wipe(1, true, 0.3)
	clear_screen()
	var field := Field.new()
	field.truce = truce
	field.map_id = map_id
	field.spawn_id = spawn_id
	field.exact_pos = exact_pos
	add_child(field)
	current_screen = field
	AudioManager.play_music(map_id)
	await _settle()
	await _wipe(1, false, 0.4)

## Arena je Dungeon.
const ARENA_THEME := {"dungeon": "toxic", "dungeon2": "gold", "dungeon3": "hate", "dungeon4": "void"}

func start_battle(enemy_ids: Array, from_map: String, pos: Vector2i) -> void:
	field_return = {"map": from_map, "pos": pos}
	battle_snapshot = GameState.snapshot()
	AudioManager.play_sfx("encounter")
	# Kurzes Aufblitzen als Kampf-Übergang.
	for i in 2:
		fade_rect.color = Color.WHITE
		await _fade(0.8, 0.07)
		await _fade(0.0, 0.07)
	fade_rect.color = Color.BLACK
	await _wipe(2, true, 0.5)
	clear_screen()
	var battle := Battle.new()
	battle.enemy_ids = enemy_ids
	battle.arena_theme = ARENA_THEME[from_map]
	battle.auto_mode = bot
	battle.finished.connect(_on_battle_finished)
	add_child(battle)
	current_screen = battle
	# Boss-Kämpfe bringen ihre eigene Musik mit.
	var song := "battle"
	for id in enemy_ids:
		song = GameState.ENEMIES[id].get("song", song)
	AudioManager.play_music(song)
	await battle.prepare()
	battle.begin()
	await _wipe(2, false, 0.45)

func _on_battle_finished(victory: bool) -> void:
	var battle := current_screen as Battle
	var won := victory and not battle.escaped
	if won and not battle.boss_def.is_empty():
		await _after_boss(battle.enemy_ids[0])
		return
	var chapter: Dictionary = GameState.progress.get(field_return["map"], {})
	if won and chapter.has("fighting"):
		(chapter["beaten"] as Array).append(chapter["fighting"])
	chapter.erase("fighting")
	if not victory:
		# Niederlage: mit dem Stand von vor dem Kampf weiter (Items kommen
		# zurück, alle stehen mit mindestens halben LP/MP wieder auf).
		GameState.restore(battle_snapshot)
	goto_map(field_return["map"], "", field_return["pos"], 0 if won else 3)

## Nach jedem Boss erzählt eine Rückblende, wer er einmal war. Nach dem zweiten
## und dritten folgt ein Zwischenspiel im Dorf, nach dem letzten das Ende.
func _after_boss(id: String) -> void:
	if id == "boss4":
		await play_scene(Tale.naming)
		_show_ending()
		return
	await play_scene(Tale.memory.bind(id))
	match GameState.bosses_defeated_count():
		2: await play_scene(Tale.fading)
		3: await play_scene(Tale.confession)
	goto_map("world", "from_" + id.replace("boss", "dungeon"))

## Das Spiel endet mit dem Abspann.
func _show_ending() -> void:
	await _fade(1.0, 0.6)
	clear_screen()
	var ending := Ending.new()
	ending.restart.connect(_on_ending_restart)
	add_child(ending)
	current_screen = ending
	await _settle()
	await _fade(0.0, 0.8)

func _on_ending_restart() -> void:
	show_title()

## Blendet den Titelbildschirm ein (Spielstart und nach dem Abspann).
func show_title() -> void:
	await _fade(1.0, 0.25)
	clear_screen()
	var title := Title.new()
	title.start_game.connect(_on_title_start)
	add_child(title)
	current_screen = title
	AudioManager.play_music("title")
	await _settle()
	await _fade(0.0, 0.5)

func _on_title_start() -> void:
	GameState.reset_all()
	await play_scene(Tale.intro)
	goto_map("town", "start")

## Zwischenszene in Spielgrafik (siehe Cinema, Tale); kehrt mit schwarzem Schirm
## zurück, wenn sie vorbei ist oder übersprungen wurde.
func play_scene(story: Callable) -> void:
	await _fade(1.0, 0.4)
	clear_screen()
	var scene := Cinema.new()
	scene.story = story
	add_child(scene)
	current_screen = scene
	fade_rect.modulate.a = 0.0   # die Szene beginnt hinter ihrem eigenen Vorhang
	await scene.done
	_slow = 0
	await _fade(1.0, 0.35)

func clear_screen() -> void:
	if is_instance_valid(current_screen):
		if current_screen is Battle:
			# Gegner und Beschwörungen belegen viel Grafikspeicher und kommen so
			# schnell nicht wieder; die Blätter der Helden bleiben.
			Figures.release((current_screen as Battle).enemies.map(func(e: Dictionary) -> String: return e["id"]) + ["ifrit", "leviathan", "bahamut"])
		current_screen.queue_free()
	current_screen = null

## Die ersten Bilder einer neuen Szene dauern lange (Aufbau, Shader). Sie sollen
## unter der Blende liegen, sonst springt diese beim Aufgehen.
func _settle() -> void:
	for i in 3:
		await get_tree().process_frame
	_slow = 0

func _fade(target_alpha: float, dur: float) -> void:
	var tw := create_tween()
	tw.tween_property(fade_rect, "modulate:a", target_alpha, dur)
	await tw.finished

func _setup_input() -> void:
	var bindings := {
		"move_up": [KEY_UP, KEY_W],
		"move_down": [KEY_DOWN, KEY_S],
		"move_left": [KEY_LEFT, KEY_A],
		"move_right": [KEY_RIGHT, KEY_D],
		"confirm": [KEY_Z, KEY_ENTER, KEY_SPACE],
		"cancel": [KEY_X, KEY_ESCAPE],
	}
	for action in bindings:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key in bindings[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)

func _wipe(kind: int, closing: bool, dur: float) -> void:
	var mat := Fx.wipe_material(kind)
	fade_rect.color = Color.BLACK
	fade_rect.material = mat
	fade_rect.modulate.a = 1.0
	var from := 0.0 if closing else 1.0
	mat.set_shader_parameter("progress", from)
	var tw := create_tween()
	tw.tween_method(func(v: float): mat.set_shader_parameter("progress", v), from, 1.0 - from, dur)
	await tw.finished
	fade_rect.material = null
	fade_rect.modulate.a = 1.0 if closing else 0.0
