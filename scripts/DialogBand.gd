class_name DialogBand
extends Control
## Gesprächsband am unteren Bildrand: großes Brustbild der sprechenden Figur,
## davor ein auslaufendes Textband mit Namenszeile. Gebraucht im Feld und bei
## den Wortwechseln vor Bosskämpfen. Der Text baut sich Zeichen für Zeichen auf.

const FACE_SIZE := Vector2(300, 330)   # Brustbilder liegen halb so groß im Blatt
const NAMES := {"Helen": "serena", "Janosch": "milo", "Finni": "rax", "Yuki": "wolf",
	"Smokestack Baron": "boss", "Monopoly Prince": "boss2", "The Divider": "boss3", "The Silence": "boss4",
	"Elder Theobald": "npc_elder", "Pia": "npc_kid", "Greta": "npc_shop", "Mira": "npc_mira", "A child": "npc_mira",
	"Konrad": "npc_smith", "Aldric": "npc_trader", "Wendel": "npc_warden"}

var _face: TextureRect
var _box: PanelContainer
var _name: Label
var _text: Label
var _typing: Tween
var _who := "-"

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_face = TextureRect.new()
	_face.size = FACE_SIZE
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box = PanelContainer.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	_box.add_child(col)
	_name = Label.new()
	_name.add_theme_font_size_override("font_size", 20)
	_name.add_theme_color_override("font_color", Color(0.66, 0.86, 1.0))
	col.add_child(_name)
	# Feine Lichtlinie unter dem Namen
	var line := TextureRect.new()
	line.texture = _line_texture()
	line.custom_minimum_size = Vector2(320, 2)
	line.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	line.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	col.add_child(line)
	_text = Label.new()
	_text.add_theme_font_size_override("font_size", 20)
	_text.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_text)
	visibility_changed.connect(_clear_pad)
	tree_exiting.connect(_clear_pad.bind(true))
	add_child(_face)   # vor dem Band, wie eine Figur am Tisch

func _clear_pad(gone := false) -> void:
	if is_inside_tree():
		get_tree().call_group("touch_pad", "show_cross", gone or not visible)

## who = Schlüssel des Brustbilds ("" = keines), right = Figur steht rechts.
func say(speaker: String, text: String, who := "", right := false) -> void:
	var known: bool = (FigureSheets.DATA["face"] as Dictionary).has(who)
	if who != _who or not visible:
		_who = who
		_face.visible = known
		if known:
			_face.texture = Figures.picture("face", who, 0)
			_face.flip_h = right
			var x := 660.0 if right else 4.0
			_face.position = Vector2(x + (40.0 if right else -40.0), 540.0 - FACE_SIZE.y)
			_face.modulate.a = 0.0
			var tw := create_tween().set_parallel()
			tw.tween_property(_face, "position:x", x, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(_face, "modulate:a", 1.0, 0.16)
	# Das Band läuft vom Brustbild weg aus; der Text beginnt neben der Schulter.
	var style := Fx.ribbon_style(0.90, 16, right and known)
	style.content_margin_left = 312.0 if known and not right else 60.0
	style.content_margin_right = 296.0 if known and right else (232.0 if TouchControls.on_screen(get_tree()) else 60.0)
	_box.add_theme_stylebox_override("panel", style)
	_box.position = Vector2(0, 386)
	_box.size = Vector2(960, 138)
	_name.text = speaker
	_text.text = text
	if not visible:
		visible = true
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.14)
	_text.visible_ratio = 0.0
	_typing = create_tween()
	_typing.tween_property(_text, "visible_ratio", 1.0, clampf(text.length() * 0.016, 0.25, 1.6))

func typing() -> bool:
	return _typing != null and _typing.is_running()

## Satz sofort ganz zeigen.
func finish() -> void:
	if typing():
		_typing.kill()
	_text.visible_ratio = 1.0

func close() -> void:
	visible = false
	_who = "-"

static func _line_texture() -> GradientTexture1D:
	var g := Gradient.new()
	g.set_color(0, Color(0.66, 0.86, 1.0, 0.8))
	g.set_color(1, Color(0.66, 0.86, 1.0, 0.0))
	var t := GradientTexture1D.new()
	t.gradient = g
	return t
