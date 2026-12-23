class_name Main
extends Node
## Wurzelknoten: wechselt zwischen Feld (Stadt/Weltkarte/Dungeon) und Kampf,
## inkl. Überblendungen. Feldposition wird beim Kampfstart gemerkt.

var current_screen: Node = null
var fade_rect: ColorRect
var touch: TouchControls

# Merker, um nach einem Kampf an dieselbe Stelle zurückzukehren.
var field_return := {"map": "town", "pos": Vector2i(-1, -1)}
var last_battle_was_final_boss := false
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
	set_process(OS.has_feature("web"))
	if DevTools.wanted():
		var dev := DevTools.new()
		add_child(dev)
		dev.run(self)
	else:
		show_title()

var _slow := 0
var _frames := 0
var _span := 0.0

## Nur im Web: läuft das Spiel dauerhaft unter 38 Bildern je Sekunde, spart die
## 3D-Welt stufenweise (Kit3D.thrift). Schrift und Menüs bleiben scharf. Sehr
## lange Bilder zählen nicht: Laden, anderer Tab, verdecktes Fenster (dort
## drosselt der Browser auf ein bis zwei Bilder).
func _process(delta: float) -> void:
	if delta > 1.0:
		_span = 0.0
		_frames = 0
		return
	_span += delta
	_frames += 1
	if _span < 2.0:
		return
	var fps := _frames / _span
	_slow = _slow + 1 if fps < 38.0 and fps > 4.0 else 0
	_span = 0.0
	_frames = 0
	if _slow >= 2 and Kit3D.thrift < 3:
		_slow = 0
		Kit3D.save_power(get_tree(), Kit3D.thrift + 1)

func goto_map(map_id: String, spawn_id: String, exact_pos := Vector2i(-1, -1)) -> void:
	await _wipe(1, true, 0.3)
	clear_screen()
	var field := Field.new()
	field.map_id = map_id
	field.spawn_id = spawn_id
	field.exact_pos = exact_pos
	add_child(field)
	current_screen = field
	AudioManager.play_music(map_id)
	await _wipe(1, false, 0.4)

## Arena je Dungeon.
const ARENA_THEME := {"dungeon": "toxic", "dungeon2": "gold", "dungeon3": "hate", "dungeon4": "void"}

func start_battle(enemy_ids: Array, from_map: String, pos: Vector2i) -> void:
	field_return = {"map": from_map, "pos": pos}
	battle_snapshot = GameState.snapshot()
	last_battle_was_final_boss = enemy_ids.has("boss4")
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
	battle.finished.connect(_on_battle_finished)
	add_child(battle)
	current_screen = battle
	# Boss-Kämpfe bringen ihre eigene Musik mit.
	var song := "battle"
	for id in enemy_ids:
		song = GameState.ENEMIES[id].get("song", song)
	AudioManager.play_music(song)
	await _wipe(2, false, 0.45)

func _on_battle_finished(victory: bool) -> void:
	if victory and last_battle_was_final_boss and GameState.boss4_defeated:
		_show_ending()
		return
	if not victory:
		# Niederlage: mit dem Stand von vor dem Kampf weiter (Items kommen
		# zurück, alle stehen mit mindestens halben LP/MP wieder auf).
		GameState.restore(battle_snapshot)
	goto_map(field_return["map"], "", field_return["pos"])

## Der Boss ist gefallen — das Spiel endet mit dem Abspann.
func _show_ending() -> void:
	await _fade(1.0, 0.6)
	clear_screen()
	var ending := Ending.new()
	ending.restart.connect(_on_ending_restart)
	add_child(ending)
	current_screen = ending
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
	await _fade(0.0, 0.5)

func _on_title_start() -> void:
	GameState.reset_all()
	show_intro()

## Erzähl-Auftakt: der Anfang der Geschichte, danach beginnt das Spiel.
func show_intro() -> void:
	await _fade(1.0, 0.3)
	clear_screen()
	var intro := Intro.new()
	intro.done.connect(_on_intro_done)
	add_child(intro)
	current_screen = intro
	await _fade(0.0, 0.6)

func _on_intro_done() -> void:
	goto_map("town", "start")

func clear_screen() -> void:
	if is_instance_valid(current_screen):
		current_screen.queue_free()
	current_screen = null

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
