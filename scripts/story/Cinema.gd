class_name Cinema
extends Node2D
## Regie für Zwischenszenen in Spielgrafik: Kulisse (Land3D), Schauspieler
## (Figure3D), Kamerafahrten, Untertitel und Gespräche. Der Ablauf selbst steht
## als Funktion in Tale und ruft hier nacheinander auf, was geschehen soll.
##
## Bestätigen kürzt die laufende Einstellung ab, Abbrechen überspringt die ganze
## Szene. Alle Pausen warten auf Signale dieses Knotens: wird er gelöscht, endet
## der Ablauf still.

signal done
signal beat            # einmal je Bild
signal _answered(index: int)

const GRADE := [Color(0.40, 0.55, 1.0, 0.07), Color(0.02, 0.02, 0.10, 0.20)]
const PAST := [Color(0.62, 0.72, 0.95, 0.16), Color(0.05, 0.06, 0.12, 0.22)]
const BAR := 46.0      # Höhe der Kinobalken
const BATTLERS := ["serena", "milo", "rax", "wolf"]

## Schauspieler: eine Figur samt ihrer laufenden Bildfolge.
class Actor:
	var f: Figure3D
	var id := ""
	var anim := "stand"
	var dir := "side"
	var pace := 2.0        # Bildnummern je Sekunde
	var from := 0.0
	var once := false      # einmal durchspielen und auf dem letzten Bild bleiben
	var time := 0.0

	func play(sheet: String, speed := 6.0, one_shot := false, start := 0.0) -> void:
		anim = sheet
		pace = speed
		once = one_shot
		from = start
		time = 0.0
		# Kampfblätter sind größer gezeichnet als die für die Karte.
		if id in BATTLERS:
			f.scale = Vector3.ONE if sheet in Figures.TURNING else Vector3.ONE / 1.3
			show(0.0)   # Bild und Größe wechseln zugleich

	## Blickrichtung: "side" (nach rechts), "left", "down", "up".
	func look(to: String) -> void:
		dir = "side" if to == "left" else to
		f.flip_h = to == "left"

	func show(delta: float) -> void:
		time += delta
		var k := from + time * pace
		if once:
			k = minf(k, Figures.frames(id, anim) - 1.0)
		var row: int = Figures.ROWS.get(dir, 0) if anim in Figures.TURNING else 0
		f.show_frame(Figures.picture(id, anim, k, row))

var story: Callable                 # Ablauf: func(c: Cinema) -> void
var land: Land3D
var cam: Camera3D
var pitch := 15.0
var actors: Array[Actor] = []
var ui: CanvasLayer
var _view: ColorRect                # Nachbearbeitung
var _curtain: ColorRect             # schwarzer Vorhang unter der Schrift
var _caption: Label
var _card: Label
var _bars: Array[ColorRect] = []
var _dialog: DialogBand
var _hurry := false
var _shake := 0.0
var _cam_at := Vector3.ZERO
var _over := false
var _choices: Array[Label] = []
var _choice := 0
var _ride: Tween

func _exit_tree() -> void:
	get_tree().call_group("touch_pad", "scene_mode", false)

func _ready() -> void:
	# Hier wird nur bestätigt: das Steuerkreuz gibt das Bild frei.
	get_tree().call_group("touch_pad", "scene_mode", true)
	ui = CanvasLayer.new()
	ui.layer = 10
	add_child(ui)
	_view = Fx.finish([3.4, 2.4, 0.52, 0.26], GRADE)
	ui.add_child(_view)
	_curtain = _sheet(Rect2(0, 0, 960, 540))
	for y: float in [0.0, 540.0 - BAR]:
		_bars.append(_sheet(Rect2(0, y, 960, BAR)))
	_caption = Fx.headline("", 22, Color(0.96, 0.95, 1.0), 540.0 - BAR - 62.0, 7)
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	ui.add_child(_caption)
	_card = Fx.headline("", 26, Color(1.0, 0.90, 0.72), 238, 0)
	ui.add_child(_card)
	var pad := TouchControls.on_screen(get_tree())
	var hint := Fx.headline(TouchControls.named(get_tree(), "Z: Next    X: Skip"), 14, Color(0.72, 0.74, 0.88, 0.8), 14, 4)
	hint.custom_minimum_size.x = 0
	hint.position.x = 24.0 if pad else 792.0
	ui.add_child(hint)
	_dialog = DialogBand.new()
	ui.add_child(_dialog)
	_run()

func _sheet(r: Rect2) -> ColorRect:
	var c := ColorRect.new()
	c.color = Color.BLACK
	c.position = r.position
	c.size = r.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(c)
	return c

func _run() -> void:
	await beat
	await story.call(self)
	finish()

## Beendet die Szene; auch der Weg über "Überspringen".
func finish() -> void:
	if not _over:
		_over = true
		done.emit()

func _process(delta: float) -> void:
	for a in actors:
		a.show(delta)
	if cam != null:
		_shake = move_toward(_shake, 0.0, delta * 0.35)
		cam.position = _cam_at + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake
	beat.emit()

## Auswahl auch durch Antippen.
func _input(event: InputEvent) -> void:
	var hit := -1 if _over else TouchControls.row_hit(get_tree(), event, _choices)
	if hit >= 0:
		_point(hit)
		_answered.emit(hit)

func _unhandled_input(event: InputEvent) -> void:
	if _over:
		return
	if not _choices.is_empty():
		if event.is_action_pressed("move_up"):
			_point(_choice - 1)
		elif event.is_action_pressed("move_down"):
			_point(_choice + 1)
		elif event.is_action_pressed("confirm"):
			_answered.emit(_choice)
		return
	if event.is_action_pressed("confirm"):
		if _dialog.typing():
			_dialog.finish()
		else:
			_hurry = true
	elif event.is_action_pressed("cancel"):
		finish()

## ---------- Zeit ----------

## Wartet; Bestätigen kürzt ab.
func hold(secs: float) -> void:
	_hurry = false
	var t := 0.0
	while t < secs and not _hurry:
		await beat
		t += get_process_delta_time()
	_hurry = false

## ---------- Kulisse ----------

## Baut eine Kulisse hinter dem geschlossenen Vorhang auf.
func stage(map_id: String, winter := false, tilt := 15.0) -> void:
	if land != null:
		land.queue_free()
	actors.clear()
	pitch = tilt
	land = Land3D.create(map_id, winter)
	land.staged = true
	land.open_front = map_id == "town"
	add_child(land)
	land.unveil()
	cam = land.cam
	cam.rotation = Vector3(-deg_to_rad(tilt), 0, 0)
	var tone: Array = PAST if winter else (Field.GRADES[map_id] if not land.outdoor() else GRADE)
	var m := _view.material as ShaderMaterial
	m.set_shader_parameter("grade_top", tone[0])
	m.set_shader_parameter("grade_bottom", tone[1])
	m.set_shader_parameter("desat", 0.34 if winter else 0.16)
	for i in 3:
		await beat

## Punkt auf dem Boden der Kulisse.
func ground(x: float, z: float) -> Vector3:
	return Vector3(x, land.height(x, z), z)

## Standpunkt der Kamera, von dem aus "at" in der Bildmitte liegt.
func view(at: Vector3, dist := 9.0) -> Vector3:
	return at + cam.basis.z * dist

## Kamera von einem Standpunkt zum nächsten; gleich bleibende Blickrichtung.
func ride(from: Vector3, to: Vector3, secs: float, fov := 30.0, fov_to := -1.0) -> void:
	if _ride != null:
		_ride.kill()
	_cam_at = from
	cam.fov = fov
	_ride = create_tween().set_parallel()
	_ride.tween_property(self, "_cam_at", to, secs).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if fov_to > 0.0:
		_ride.tween_property(cam, "fov", fov_to, secs).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func shake(power := 0.12) -> void:
	_shake = power

## Vorhang auf (0) oder zu (1).
func curtain(shut: float, secs := 0.6) -> void:
	var tw := create_tween()
	tw.tween_property(_curtain, "modulate:a", shut, secs)
	await tw.finished

## Kurzer Farbblitz über dem Bild.
func flash(color := Color.WHITE, secs := 0.5) -> void:
	var r := _sheet(Rect2(0, 0, 960, 540))
	r.color = color
	ui.move_child(r, _curtain.get_index())
	var tw := r.create_tween()
	tw.tween_property(r, "modulate:a", 0.0, secs)
	tw.tween_callback(r.queue_free)

func saturate(desat: float, secs: float) -> void:
	create_tween().tween_property(_view.material, "shader_parameter/desat", desat, secs)

## ---------- Schauspieler ----------

func actor(id: String, x: float, z: float, look := "side", anim := "stand", pace := 2.0) -> Actor:
	var a := Actor.new()
	a.id = id
	a.f = Figure3D.create(land, pitch, 2.0 if id.begins_with("boss") else 0.95)
	a.f.position = ground(x, z)
	a.look(look)
	a.play(anim, pace, false, randf() * 6.0)
	a.show(0.0)
	actors.append(a)
	return a

## Lässt eine Figur gehen; wartet nicht.
func walk(a: Actor, x: float, z: float, secs: float, look := "") -> void:
	var start := a.f.position
	if look == "":
		look = "side" if x >= start.x else "left"
	a.look(look)
	# Bildtempo nach Lauftempo, damit die Füße nicht rutschen; Wölfe galoppieren früher.
	var speed := Vector2(x - start.x, z - start.z).length() / secs
	if a.id == "wolf":
		a.play("lope" if speed > 1.9 else "walk", speed * (4.3 if speed > 1.9 else 16.0))
	else:
		a.play("walk", clampf(speed * 11.0, 6.0, 15.0))
	var tw := a.f.create_tween()
	tw.tween_method(func(t: float) -> void: a.f.position = ground(lerpf(start.x, x, t), lerpf(start.z, z, t)), 0.0, 1.0, secs)
	tw.tween_callback(func() -> void:
		if a.anim in ["walk", "lope"]:
			a.play("stand", 2.0))

## ---------- Schrift ----------

## Untertitel; "" blendet ihn aus.
func caption(text: String) -> void:
	var tw := create_tween()
	if _caption.text != "":
		tw.tween_property(_caption, "modulate:a", 0.0, 0.25)
	tw.tween_callback(_caption.set_text.bind(text))
	if text != "":
		tw.tween_property(_caption, "modulate:a", 1.0, 0.45).from(0.0)

## Untertitel für eine feste Zeit.
func tell(text: String, secs := 0.0) -> void:
	caption(text)
	await hold(secs if secs > 0.0 else 1.4 + text.length() * 0.045)

## Zeile auf Schwarz; darunter kann die nächste Kulisse entstehen.
func card(text: String, prepare := Callable(), secs := 1.6) -> void:
	caption("")
	hush()
	await curtain(1.0, 0.35)
	_card.text = text
	_card.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_card, "modulate:a", 1.0, 0.5)
	await tw.finished
	if prepare.is_valid():
		await prepare.call()
	await hold(secs)
	var out := create_tween()
	out.tween_property(_card, "modulate:a", 0.0, 0.3)
	await out.finished

## Gesprächszeile; läuft nach der Lesezeit von selbst weiter.
func say(who: String, text: String, right := false) -> void:
	caption("")
	# Rechts lägen die Bildschirmknöpfe auf dem Gesicht.
	_dialog.say(who, text, DialogBand.NAMES.get(who, ""), right and not TouchControls.on_screen(get_tree()))
	_hurry = false
	while _dialog.typing():
		await beat
	await hold(1.1 + text.length() * 0.035)

func hush() -> void:
	_dialog.close()

## Auswahl aus einigen Worten; liefert die Nummer.
func choose(words: Array) -> int:
	hush()
	for i in words.size():
		var l := Fx.headline(words[i], 30, Color.WHITE, 176 + i * 46, 8)
		ui.add_child(l)
		_choices.append(l)
	_point(0)
	get_tree().call_group("touch_pad", "scene_mode", true, true)
	var k: int = await _answered
	AudioManager.play_sfx("menu")
	for l in _choices:
		l.queue_free()
	_choices.clear()
	get_tree().call_group("touch_pad", "scene_mode", true)
	return k

func _point(k: int) -> void:
	_choice = posmod(k, _choices.size())
	for i in _choices.size():
		_choices[i].add_theme_color_override("font_color", Color(1.0, 0.88, 0.5) if i == _choice else Color(0.62, 0.66, 0.80))
	AudioManager.play_sfx("menu")
