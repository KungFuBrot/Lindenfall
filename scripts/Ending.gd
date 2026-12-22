class_name Ending
extends Node2D
## Abspann nach dem Boss-Sieg: die Helden unter der Linde, Feuerwerk und nacheinander einblendende Credits. Z startet ein neues Abenteuer.

signal restart

var _done := false
var _can_continue := false

func _exit_tree() -> void:
	get_tree().call_group("touch_pad", "show_cross", true)

func _ready() -> void:
	# Hier wird nur bestätigt: das Steuerkreuz gibt den Text frei.
	get_tree().call_group("touch_pad", "show_cross", false)
	AudioManager.play_music("ending")
	_build_sky()
	_build_text()
	# Feuerwerk in lockerer Folge
	var timer := Timer.new()
	timer.wait_time = 0.9
	timer.autostart = true
	timer.timeout.connect(_firework)
	add_child(timer)

## Kulisse: das Dorf bei Nacht, abgedunkelt, damit der Text trägt.
func _build_sky() -> void:
	add_child(NightScene.create(Vector3(0.0, 4.75, 11.0), Vector3(0.0, 4.45, 10.2), 20.0, [[-1.1, 2.4, false], [0.0, 2.7, false], [1.1, 2.4, true]]))
	var veil := ColorRect.new()
	veil.color = Color(0.01, 0.015, 0.05, 0.42)
	veil.size = Vector2(960, 540)
	add_child(veil)

func _build_text() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var vig := TextureRect.new()
	vig.texture = SpriteFactory.vignette(240, 135)
	vig.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(vig)
	var entries := [
		["THE VALLEY BREATHES AGAIN", 40, Color(1.0, 0.85, 0.3), 54],
		["The Smokestack Baron, the Monopoly Prince and the Divider are history —", 22, Color.WHITE, 122],
		["and the Silence? It shattered against three voices", 22, Color.WHITE, 152],
		["that simply refused to stop feeling.", 22, Color.WHITE, 182],
		["The river glitters again. Pia holds the record: seven skips.", 22, Color.WHITE, 218],
		["Helen  —  still carries the blade. She never had to draw it again.", 19, Color(0.95, 0.7, 0.7), 262],
		["Janosch  —  teaches in Lindenhain that questions warm better than fire.", 19, Color(0.7, 0.75, 0.95), 288],
		["Finni  —  proves it daily: compassion is not a spare part.", 19, Color(0.75, 0.9, 0.85), 314],
		["Gold earned: %d — donated to the rebuilding of Lindenhain" % GameState.gold, 19, Color(1.0, 0.85, 0.3), 346],
		["— THANK YOU FOR PLAYING —", 26, Color(1.0, 0.85, 0.3), 484],
	]
	for i in entries.size():
		var e: Array = entries[i]
		var l := Label.new()
		l.text = e[0]
		l.add_theme_font_size_override("font_size", e[1])
		l.add_theme_color_override("font_color", e[2])
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 6)
		l.custom_minimum_size = Vector2(960, 0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.position = Vector2(0, e[3])
		l.modulate.a = 0.0
		layer.add_child(l)
		var tw := l.create_tween()
		tw.tween_interval(0.6 + i * 0.7)
		tw.tween_property(l, "modulate:a", 1.0, 0.8)
	# Hinweis zum Neustart erscheint zuletzt und blinkt sanft
	var hint := Label.new()
	hint.text = "Z: Begin a new adventure"
	hint.add_theme_font_size_override("font_size", 17)
	hint.add_theme_color_override("font_color", Color(0.8, 0.8, 0.9))
	hint.add_theme_color_override("font_outline_color", Color.BLACK)
	hint.add_theme_constant_override("outline_size", 5)
	hint.custom_minimum_size = Vector2(960, 0)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.position = Vector2(0, 517)
	hint.modulate.a = 0.0
	layer.add_child(hint)
	var ht := hint.create_tween()
	ht.tween_interval(0.6 + entries.size() * 0.7 + 0.5)
	ht.tween_callback(func(): _can_continue = true)
	ht.tween_property(hint, "modulate:a", 1.0, 0.6)
	ht.tween_callback(func():
		var blink := hint.create_tween().set_loops()
		blink.tween_property(hint, "modulate:a", 0.35, 0.9) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		blink.tween_property(hint, "modulate:a", 1.0, 0.9) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT))

func _firework() -> void:
	var pos := Vector2(randf_range(120, 840), randf_range(60, 240))
	var colors := [Color(1.0, 0.4, 0.3), Color(0.4, 0.8, 1.0), Color(1.0, 0.85, 0.3),
		Color(0.6, 1.0, 0.5), Color(0.9, 0.5, 1.0)]
	var color: Color = colors[randi() % colors.size()]
	var p := CPUParticles2D.new()
	p.position = pos
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 26
	p.lifetime = 0.9
	p.direction = Vector2(0, -1)
	p.spread = 180.0
	p.gravity = Vector2(0, 90)
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 130.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	p.color = color
	p.texture = SpriteFactory.circle(3, Color.WHITE)
	p.emitting = true
	add_child(p)
	var flash := Sprite2D.new()
	flash.texture = SpriteFactory.circle(20, color)
	flash.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	flash.position = pos
	flash.scale = Vector2(0.3, 0.3)
	add_child(flash)
	var tw := create_tween()
	tw.tween_property(flash, "scale", Vector2(1.8, 1.8), 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(flash, "modulate:a", 0.0, 0.3)
	tw.tween_callback(flash.queue_free)
	var pt := p.create_tween()
	pt.tween_interval(2.0)
	pt.tween_callback(p.queue_free)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("confirm") and _can_continue and not _done:
		_done = true
		AudioManager.play_sfx("menu")
		restart.emit()
