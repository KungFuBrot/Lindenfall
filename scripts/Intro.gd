class_name Intro
extends Node2D
## Erzähl-Auftakt nach „Neues Spiel": drei Kapitel Text über Nachthimmel
## und Bergsilhouette, Z blättert weiter (letzte Seite startet das Spiel).

signal done

const PAGES := [
	[
		"Once there was a valley",
		"where the river glittered like liquid glass.",
		"",
		"Lindenhain lived off its water, the scent of its linden trees —",
		"and the certainty that no one here was ever left alone.",
	],
	[
		"Then came the three plagues.",
		"",
		"The Smokeworks dumped its toxic sludge into the river",
		"until no fish could live there — and called it progress.",
		"The Corporate Spire bought field after field, house after house,",
		"and sold the people their own lives back.",
		"And on a fortress in the southwest stood a man",
		"who taught neighbors to fear one another.",
	],
	[
		"But the elders whisper of a fourth plague:",
		"",
		"When poison, greed and hate rage on for too long,",
		"a land at some point stops weeping.",
		"",
		"Then it goes silent.",
	],
	[
		"Three companions set out to free the valley:",
		"",
		"Helen, the Blade of Light — she protects rather than conquers.",
		"Janosch, the Master of Flames — he doubts before he burns.",
		"Finni, the Heart of Steel — it beats, though it never had to.",
		"",
		"Their journey begins beneath the black chimneys of the Smokeworks ...",
	],
]

var page := -1
var page_labels: Array = []
var ui: CanvasLayer
var hint: Label
var _finished := false

func _exit_tree() -> void:
	get_tree().call_group("touch_pad", "show_cross", true)

func _ready() -> void:
	# Hier wird nur bestätigt: das Steuerkreuz gibt den Text frei.
	get_tree().call_group("touch_pad", "show_cross", false)
	_build_sky()
	ui = CanvasLayer.new()
	add_child(ui)
	var vig := TextureRect.new()
	vig.texture = SpriteFactory.vignette(240, 135)
	vig.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(vig)
	hint = Label.new()
	hint.text = "Z: Continue"
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override("font_color", Color(0.75, 0.75, 0.9))
	hint.add_theme_color_override("font_outline_color", Color.BLACK)
	hint.add_theme_constant_override("outline_size", 5)
	hint.custom_minimum_size = Vector2(960, 0)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.position = Vector2(0, 500)
	ui.add_child(hint)
	var blink := hint.create_tween().set_loops()
	blink.tween_property(hint, "modulate:a", 0.35, 0.9) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	blink.tween_property(hint, "modulate:a", 1.0, 0.9) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_next_page()

## Kulisse: das Dorf bei Nacht, abgedunkelt, damit der Text trägt.
func _build_sky() -> void:
	add_child(NightScene.create(Vector3(1.8, 4.2, 10.0), Vector3(-1.8, 4.2, 10.0), 40.0, [[-1.2, 2.2, false], [-0.2, 2.5, false], [0.9, 2.2, true]]))
	var veil := ColorRect.new()
	veil.color = Color(0.01, 0.015, 0.05, 0.66)
	veil.size = Vector2(960, 540)
	add_child(veil)

func _next_page() -> void:
	page += 1
	if page >= PAGES.size():
		if not _finished:
			_finished = true
			AudioManager.play_sfx("menu")
			done.emit()
		return
	AudioManager.play_sfx("menu")
	# Alte Zeilen ausblenden, neue gestaffelt einblenden
	for l: Label in page_labels:
		var out := l.create_tween()
		out.tween_property(l, "modulate:a", 0.0, 0.3)
		out.tween_callback(l.queue_free)
	page_labels.clear()
	var lines: Array = PAGES[page]
	for i in lines.size():
		var l := Label.new()
		l.text = lines[i]
		var headline: bool = page == 0 and i == 0
		l.add_theme_font_size_override("font_size", 24 if headline else 21)
		l.add_theme_color_override("font_color",
			Color(1.0, 0.85, 0.4) if headline else Color(0.92, 0.92, 0.98))
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 6)
		l.custom_minimum_size = Vector2(960, 0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.position = Vector2(0, 140 + i * 40)
		l.modulate.a = 0.0
		ui.add_child(l)
		page_labels.append(l)
		var tw := l.create_tween()
		tw.tween_interval(0.25 + i * 0.55)
		tw.tween_property(l, "modulate:a", 1.0, 0.6)

func _unhandled_input(event: InputEvent) -> void:
	if _finished:
		return
	if event.is_action_pressed("confirm"):
		_next_page()
	elif event.is_action_pressed("cancel"):
		# Ganz überspringen
		page = PAGES.size()
		_next_page()
