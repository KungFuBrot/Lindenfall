class_name BattleFx
extends BattleBase
## Wiederverwendbare Kampf-Effekte: Partikel, Beben, Hit-Stop, Schadenszahlen,
## Kamera (Idle/Zoom), Licht, Banner, Projektile, Bewegung (_sprint).
## Teil der Battle-Vererbungskette (siehe CLAUDE.md).

## Kleiner Staubstoß an den Füßen — verkauft Abstoß und Landung.
func _step_dust(pos: Vector2) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 6
	p.lifetime = 0.4
	p.direction = Vector2(0, -1)
	p.spread = 60.0
	p.gravity = Vector2(0, 60)
	p.initial_velocity_min = 20.0
	p.initial_velocity_max = 55.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	p.color = Color(0.75, 0.72, 0.68, 0.5)
	p.texture = SpriteFactory.circle(2, Color.WHITE)
	p.emitting = true
	add_child(p)
	var tw := create_tween()
	tw.tween_interval(0.9)
	tw.tween_callback(p.queue_free)

## Kurzer Sprint mit Laufbildern und Geistertrail.
## Der agierende Held zeichnet über seinen Nachbarn (z_index 2) — sonst
## verdeckt z. B. Rax den vortretenden Zauberer; zu Hause gilt wieder die
## Aufstellungsreihenfolge.
func _sprint(h: Dictionary, to: Vector2, dur: float) -> void:
	var s: Sprite2D = h["sprite"]
	var id: String = h["data"]["id"] if h.has("data") else h["id"]
	s.z_index = 2
	h["anim"] = "run"
	h["lock"] = "run"
	var foot_y := Figures.foot(s.texture) * s.scale.y
	_step_dust(s.position + Vector2(0, foot_y))
	var frames := create_tween().set_loops()
	var n := float(Figures.frames(id, "run"))
	frames.tween_method(func(f: float): _set_picture(h, Figures.picture(id, "run", f)), 0.0, n, n * 0.06)
	_ghost_trail(s, dur)
	# Heimwärts dreht sich die Figur um.
	var turned: bool = to.x > s.position.x + 30.0
	if turned:
		_face(h, false)
	# In Laufrichtung lehnen, am Ziel aufrichten und abfedern.
	var lean := create_tween()
	lean.tween_property(s, "rotation", -0.09 if to.x < s.position.x else 0.09,
		minf(0.12, dur * 0.5)).set_trans(Tween.TRANS_SINE)
	var tw := create_tween()
	tw.tween_property(s, "position", to, dur) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	frames.kill()
	if turned:
		_face(h, true)
	var base: Vector2 = s.get_meta("base_scale", s.scale)
	var settle := create_tween()
	settle.tween_property(s, "rotation", 0.0, 0.12).set_trans(Tween.TRANS_SINE)
	settle.parallel().tween_property(s, "scale", base * Vector2(1.05, 0.94), 0.07)
	settle.tween_property(s, "scale", base, 0.12) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_step_dust(to + Vector2(0, foot_y))
	h["anim"] = "idle"
	h["lock"] = ""
	h["frame"] = 0.0
	_set_picture(h, Figures.picture(id, "idle", 0))
	if to.is_equal_approx(h["home"]):
		s.z_index = 0

## Blickrichtung eines Helden: true = zu den Gegnern (links).
func _face(h: Dictionary, to_enemies: bool) -> void:
	(h["sprite"] as Sprite2D).flip_h = to_enemies
	(h["refl"] as Sprite2D).flip_h = to_enemies

## Screen-Stoßwelle: Verzerrungs-Ring mit chromatischer Aberration läuft vom
## Weltpunkt nach außen. Max. eine gleichzeitig (Vollbild-Shader).
func _shockwave(pos: Vector2) -> void:
	if shock_live:
		return
	shock_live = true
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := Fx.shockwave_material()
	mat.set_shader_parameter("center", pos / Vector2(960, 540))
	rect.material = mat
	ui_layer.add_child(rect)
	# Vor Panel/Text einsortieren (Kind 0 ist die Nachbearbeitung), damit die UI
	# nicht mitwabert.
	ui_layer.move_child(rect, 1)
	var tw := create_tween()
	tw.tween_method(func(r: float): mat.set_shader_parameter("radius", r), 0.0, 0.9, 0.5)
	tw.tween_callback(func():
		shock_live = false
		rect.queue_free())

## Hitzeflimmern über einem Bildausschnitt, unter Fenstern und Text.
func _heat_haze(area: Rect2, dur: float) -> void:
	var haze := ColorRect.new()
	haze.position = area.position
	haze.size = area.size
	haze.mouse_filter = Control.MOUSE_FILTER_IGNORE
	haze.material = Fx.heat_haze_material()
	ui_layer.add_child(haze)
	ui_layer.move_child(haze, 1)
	_expire(haze, dur)

## Kurzlebiges Zauberlicht am Effektort: klingt über dur ab und räumt sich weg.
func _spell_light(pos: Vector2, color: Color, radius: float, dur: float, energy := 1.2) -> void:
	if live_lights >= 8:
		return
	live_lights += 1
	var l := Fx.point_light(color, radius, energy)
	l.position = pos
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "energy", 0.0, dur)
	tw.tween_callback(func():
		live_lights -= 1
		l.queue_free())

## Kritischer Treffer: großer Schriftzug, extra Funken, stärkeres Beben.
func _crit_fx(pos: Vector2) -> void:
	_float_text(pos + Vector2(-30, -46), "CRITICAL!", Color(1.0, 0.62, 0.1), 36)
	_burst(pos, Color(1.0, 0.75, 0.2), 16, 200)
	_shake_camera(1.9)
	_punch_zoom(0.07, pos)

## Abstand, aus dem eine Klinge den Gegner trifft (die Bilder haben viel Rand,
## deshalb zählt nicht ihre volle Breite).
func _strike_offset(e: Dictionary) -> float:
	var w := float(Figures.picture(e["id"], "idle", 0).get_width())
	return w * (0.30 if e.get("is_boss", false) else 0.24) + 44.0

## Zielumgrenzung des GEGNER-Feldes (Bounding-Box aller lebenden Gegner + Rand),
## nie auf die Heldenseite hinausragend. Von Meteorregen und Orbitallaser genutzt.
func _enemy_field_rect(alive: Array) -> Dictionary:
	if alive.is_empty():
		return {"x0": 150.0, "x1": 380.0, "y0": 170.0, "y1": 360.0,
			"cx": 265.0, "cy": 265.0, "ax": 115.0, "ay": 95.0}
	var x0 := INF
	var x1 := -INF
	var y0 := INF
	var y1 := -INF
	for e in alive:
		var p: Vector2 = e["sprite"].position
		x0 = minf(x0, p.x)
		x1 = maxf(x1, p.x)
		y0 = minf(y0, p.y)
		y1 = maxf(y1, p.y)
	x0 -= 55.0
	x1 = minf(x1 + 55.0, 470.0)  # Sicherheitsgrenze: nie auf die Heldenseite
	y0 -= 40.0
	y1 += 48.0
	return {"x0": x0, "x1": x1, "y0": y0, "y1": y1,
		"cx": (x0 + x1) * 0.5, "cy": (y0 + y1) * 0.5,
		"ax": (x1 - x0) * 0.5, "ay": (y1 - y0) * 0.5}

## Dunkelt den Schauplatz ab (hinter den Kämpfern) für Ultimate-Inszenierungen.
func _dim_world(alpha: float) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = Color(0, 0, 0, 0)
	rect.size = Vector2(960, 540)
	rect.z_index = -4
	add_child(rect)
	var tw := rect.create_tween()
	tw.tween_property(rect, "color:a", alpha, 0.3)
	return rect

func _undim(rect: ColorRect) -> void:
	var tw := rect.create_tween()
	tw.tween_property(rect, "color:a", 0.0, 0.4)
	tw.tween_callback(rect.queue_free)

## Aufploppender Schriftzug, der von selbst verschwindet. pop = Anfangsgröße,
## times = [einblenden, aufploppen, stehen, ausblenden] in Sekunden.
func _banner(text: String, size: int, color: Color, y: float, pop: float, times: Array,
		edge := 10, edge_color := Color(0.05, 0.05, 0.10)) -> void:
	var l := Fx.headline(text, size, color, y, edge, edge_color)
	l.pivot_offset = Vector2(480, floorf(size * 0.625))
	l.scale = Vector2(pop, pop)
	l.modulate.a = 0.0
	ui_layer.add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "modulate:a", 1.0, times[0])
	tw.parallel().tween_property(l, "scale", Vector2.ONE, times[1]) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(times[2])
	tw.tween_property(l, "modulate:a", 0.0, times[3])
	tw.tween_callback(l.queue_free)

## Name einer Spezialattacke (Monster-Spezials, Boss-Großangriffe), unter dem
## Textband.
func _attack_banner(text: String, color: Color) -> void:
	_banner(text, 30, color, 148, 1.8, [0.14, 0.24, 0.75, 0.3], 8)

## Kurzzeitige Pose einer Heldin/eines Helden (Treffer, Deckung, Jubel).
## Das Sprite wird sofort umgesetzt; der laufende Idle-Ticker übernimmt die
## Pose danach von selbst, bis sie hier wieder auf "idle" zurückfällt.
func _pose(h: Dictionary, sheet: String, dur := 0.30) -> void:
	if h.is_empty() or not is_instance_valid(h["sprite"]):
		return
	if _has_wolf(h):
		_wolf_pose(sheet, dur)
	h["anim"] = sheet
	h["frame"] = 0.0
	_body(h, HERO_BODY.get(sheet, [[0.0, 0.0, 0.12]]))
	# Der Treffer läuft EINMAL von vorn durch, die anderen Posen taktet der
	# Leerlauf-Ticker als Schleife.
	if sheet == "hit":
		h["lock"] = sheet
		var n := Figures.frames(h["data"]["id"], sheet)
		create_tween().tween_method(_play_once_step.bind(h, sheet), 0.0, float(n - 1),
			minf(dur * 0.9, n * 0.07))
	else:
		h["lock"] = ""
		_hero_tex(h, sheet, 0)
	var t := get_tree().create_timer(dur)
	t.timeout.connect(func():
		if h.get("anim", "") != sheet or not is_instance_valid(h["sprite"]):
			return
		h["lock"] = ""
		h["anim"] = "idle"
		h["frame"] = 0.0
		_hero_tex(h, "idle", 0))

## Was Helen widerfährt, trifft auch Yuki: Treffer, Deckung, Jubel, Fallen.
func _wolf_pose(sheet: String, dur: float) -> void:
	if wolf.get("busy", false) or not is_instance_valid(wolf["sprite"]):
		return
	if sheet in ["hit", "down"]:
		_epose(wolf, sheet, dur)
		return
	wolf["lock"] = ""
	wolf["anim"] = sheet
	wolf["frame"] = 0.0
	get_tree().create_timer(dur).timeout.connect(func() -> void:
		if wolf["anim"] == sheet:
			wolf["anim"] = "idle"
			wolf["frame"] = 0.0)

## Körperhaltung: fährt "bend" (Oberkörper vor/zurück, in Kunstpixeln; positiv
## = zum Gegenüber) und "squash" (stauchen > 0, strecken < 0) durch die
## Stationen [bend, squash, Dauer]. Jede neue Haltung löst die laufende ab.
func _body(u: Dictionary, steps: Array) -> void:
	if auto_mode != "" or u.is_empty() or not is_instance_valid(u["sprite"]):
		return
	var s: Sprite2D = u["sprite"]
	var m := s.material as ShaderMaterial
	if not Fx.is_unit(m):
		return
	var old: Variant = u.get("body")
	if old != null and (old as Tween).is_valid():
		(old as Tween).kill()
	var tw := create_tween()
	u["body"] = tw
	for st: Array in steps:
		# Gespiegelte Figuren (Helden) lesen ihr Bild rückwärts: "vor" ist dort
		# in Texturrichtung ebenfalls +x, also braucht es keine Umrechnung.
		tw.tween_property(m, "shader_parameter/bend", st[0] * 0.5, st[2]) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(m, "shader_parameter/squash", st[1] * 0.6, st[2]) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

## Haltungen zu den Posen von _epose (Gegner) und _pose (Helden).
const BODY := {
	"roar": [[-4.0, 0.16, 0.25], [2.0, -0.12, 0.14], [4.0, -0.10, 0.12], [1.0, -0.12, 0.12], [4.0, -0.10, 0.35], [0.0, 0.0, 0.25]],
	"hit": [[-9.0, 0.08, 0.05], [5.0, -0.03, 0.12], [-2.0, 0.02, 0.10], [0.0, 0.0, 0.10]],
	"taunt": [[-3.0, 0.08, 0.22], [5.0, -0.07, 0.18], [4.0, -0.05, 0.25], [0.0, 0.0, 0.28]],
}
const HERO_BODY := {
	"hit": [[-6.0, 0.06, 0.05], [3.0, 0.0, 0.12], [0.0, 0.0, 0.14]],
	"block": [[2.0, 0.07, 0.12], [1.0, 0.04, 0.16]],
	"cheer": [[0.0, 0.08, 0.10], [0.0, -0.08, 0.12], [0.0, 0.0, 0.14]],
}

## Weißer Trefferblitz über den Figuren-Shader.
func _unit_flash(s: Sprite2D, amount := 0.9, dur := 0.16) -> void:
	if not is_instance_valid(s) or not s.has_meta("unit_mat"):
		return
	var m := s.material as ShaderMaterial
	if m == null:
		return
	var tw := create_tween()
	tw.tween_method(func(v: float): m.set_shader_parameter("flash", v), amount, 0.0, dur)

## Umriss einer Figur an-/ausschalten (Alpha 0 = aus).
func _set_outline(s: Sprite2D, col: Color) -> void:
	if not is_instance_valid(s) or not s.has_meta("unit_mat"):
		return
	var m := s.material as ShaderMaterial
	if Fx.is_unit(m):
		m.set_shader_parameter("outline_col", col)

func _clear_outlines() -> void:
	for e in enemies:
		_set_outline(e["sprite"], Color(0, 0, 0, 0))

## Setzt das Bild einer Heldenfigur.
func _hero_tex(h: Dictionary, anim: String, frame := 0.0) -> void:
	if h.is_empty() or not is_instance_valid(h["sprite"]):
		return
	# Wer kaum noch steht, wartet auf einem Knie.
	if anim == "idle" and h["data"]["hp"] * 4 <= h["data"]["max_hp"]:
		anim = "weak"
	_set_picture(h, Figures.picture(h["data"]["id"], anim, frame))

## Bild und Schlagschatten zusammen: der Schatten ist ein eigenes Sprite mit
## eigener Textur und bliebe sonst beim ersten Atembild stehen. Wechselt das
## Blatt, blendet die alte Haltung kurz aus, statt umzuspringen.
func _set_picture(u: Dictionary, tex: Texture2D) -> void:
	var s: Sprite2D = u["sprite"]
	var old := s.texture as AtlasTexture
	if old == tex:
		return
	if old != null and old.atlas != (tex as AtlasTexture).atlas:
		# Was nur ein Durchgangsstand im selben Bild war, hat niemand gesehen.
		var now := Engine.get_process_frames()
		if auto_mode == "" and int(u.get("sheet_since", -1)) != now:
			_melt(s, old)
		u["sheet_since"] = now
	s.texture = tex
	(u["refl"] as Sprite2D).texture = tex
	# Der Ausschnitt ist je Bild anders beschnitten; der Shader braucht die Fußlinie.
	if Fx.is_unit(s.material):
		(s.material as ShaderMaterial).set_shader_parameter("drop", tex.get_meta("drop"))

## Nachbild der alten Haltung über der neuen; läuft auch im Hit-Stop weiter.
func _melt(s: Sprite2D, old: Texture2D) -> void:
	var g := Sprite2D.new()
	g.texture = old
	g.flip_h = s.flip_h
	g.use_parent_material = true
	s.add_child(g)
	var tw := g.create_tween().set_ignore_time_scale()
	tw.tween_property(g, "modulate:a", 0.0, 0.09)
	tw.tween_callback(g.queue_free)

## Spielt eine Heldenpose EINMAL durch; das letzte Bild bleibt stehen.
## Für den Zusammenbruch gedacht: der Idle-Ticker rührt Gefallene nicht mehr an,
## also taktet die Bildfolge hier selbst.
func _play_once(h: Dictionary, sheet: String, dur := 0.42) -> void:
	if h.is_empty() or not is_instance_valid(h["sprite"]):
		return
	if _has_wolf(h) and sheet == "down":
		wolf["alive"] = false
		_wolf_pose("down", dur)
	h["anim"] = sheet
	h["lock"] = sheet
	var n: int = maxi(Figures.frames(h["data"]["id"], sheet), 1)
	var tw := create_tween()
	tw.tween_method(_play_once_step.bind(h, sheet), 0.0, float(n - 1), dur)

func _play_once_step(f: float, h: Dictionary, sheet: String) -> void:
	if not is_instance_valid(h["sprite"]) or h.get("anim", "") != sheet:
		return
	h["frame"] = f
	_hero_tex(h, sheet, f)

## Pose eines Gegners (hit, taunt, down), danach zurück in den Leerlauf.
## "down" bleibt stehen.
func _epose(e: Dictionary, sheet: String, dur := 0.45) -> void:
	if e.is_empty() or not is_instance_valid(e["sprite"]):
		return
	# Für die Drohgebärde gibt es kein eigenes Blatt: ein Boss baut sich brüllend
	# auf, die anderen pumpen in ihrer Ruhehaltung.
	if sheet == "taunt" and e["is_boss"]:
		sheet = "roar"
	e["anim"] = sheet
	e["frame"] = 0.0
	e["lock"] = ""
	_set_picture(e, Figures.picture(e["id"], sheet, 0))
	if sheet == "down":
		_body(e, [[-4.0, -0.03, 0.08], [0.0, 0.12, 0.45]])
		e["lock"] = sheet
		var n_down := Figures.frames(e["id"], sheet)
		create_tween().tween_method(_epose_step.bind(e, sheet), 0.0, float(n_down - 1), 0.5)
		return
	_body(e, BODY.get(sheet, [[0.0, 0.0, 0.12]]))
	# Angriff und Aufbäumen haben eigene Bildfolgen: einmal von vorn bis
	# hinten durchspielen statt sie vom Leerlauf-Ticker anreißen zu lassen.
	var n: int = Figures.frames(e["id"], sheet)
	if n > 1 and sheet != "idle":
		e["lock"] = sheet
		var run := create_tween()
		run.tween_method(_epose_step.bind(e, sheet), 0.0, float(n - 1),
			minf(dur * 0.9, n * 0.15))
	var t := get_tree().create_timer(dur)
	t.timeout.connect(func():
		if e.get("anim", "") != sheet or not is_instance_valid(e["sprite"]):
			return
		if not e["alive"]:
			return
		e["lock"] = ""
		e["anim"] = "idle"
		e["frame"] = 0.0)

func _epose_step(f: float, e: Dictionary, sheet: String) -> void:
	if not is_instance_valid(e["sprite"]) or e.get("anim", "") != sheet:
		return
	e["frame"] = f
	_set_picture(e, Figures.picture(e["id"], sheet, f))

## Träge Idle-Kamera: minimales Atmen in Zoom und Position, wirkt „gefilmt".
func _camera_idle() -> void:
	if cam_idle != null:
		cam_idle.kill()
	cam_idle = create_tween().set_loops()
	cam_idle.tween_property(cam, "zoom", Vector2(1.015, 1.015), 6.0) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	cam_idle.parallel().tween_property(cam, "position", Vector2(496, 266), 6.0) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	cam_idle.tween_property(cam, "zoom", Vector2.ONE, 6.0) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	cam_idle.parallel().tween_property(cam, "position", Vector2(466, 271), 6.0) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

## Kurzer Kamera-Stoß auf einen Fokuspunkt — Zoom-Punch für große Momente.
## (Nutzt zoom/position; _shake_camera rüttelt am offset — kein Konflikt.)
func _punch_zoom(strength: float, focus: Vector2) -> void:
	if cam_idle != null:
		cam_idle.kill()
		cam_idle = null
	var base_pos := Vector2(480, 270)
	var tw := create_tween()
	tw.tween_property(cam, "zoom", Vector2.ONE * (1.0 + strength), 0.12) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(cam, "position", base_pos + (focus - base_pos) * 0.2, 0.12) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.12)
	tw.tween_property(cam, "zoom", Vector2.ONE, 0.55) \
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(cam, "position", base_pos, 0.4) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(_camera_idle)

## Aufblitzender Schallring (Hasstirade).
func _shockring(pos: Vector2, delay: float) -> void:
	var ring := Sprite2D.new()
	ring.texture = SpriteFactory.particle("circle_05")
	ring.position = pos
	ring.scale = Vector2(0.1, 0.07)
	ring.modulate = Color(1.0, 0.35, 0.25, 0.0)
	ring.material = Fx.additive(true)
	ring.z_index = 6
	add_child(ring)
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_property(ring, "modulate:a", 0.9, 0.05)
	tw.tween_property(ring, "scale", Vector2(2.4, 1.6), 0.5) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ring, "modulate:a", 0.0, 0.5)
	tw.tween_callback(ring.queue_free)

func _shake(s: Sprite2D, recoil := 0.0) -> void:
	var orig: Vector2 = s.position
	var tw := create_tween()
	if recoil != 0.0:
		# Gerichteter Rückstoß: der Treffer schleudert die Figur in Trefferrichtung
		# (Held nach rechts, Gegner nach links), dann federt sie gedämpft zurück.
		tw.tween_property(s, "position:x", orig.x + recoil * 17.0, 0.05) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(s, "position:x", orig.x - recoil * 5.0, 0.10) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(s, "position:x", orig.x, 0.13) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		for i in 4:
			tw.tween_property(s, "position:x", orig.x + (8 if i % 2 == 0 else -8), 0.04)
		tw.tween_property(s, "position:x", orig.x, 0.04)
	_unit_flash(s)
	var flash := create_tween()
	flash.tween_property(s, "modulate", Color(1.0, 0.45, 0.4), 0.08)
	# Zurück zur Grundtönung (Themen-Tint bzw. Wutfärbung), nicht stur zu Weiß.
	flash.tween_property(s, "modulate", s.get_meta("tint", Color.WHITE), 0.15)
	# Quetsch-Impuls + Rotations-Wobble verkaufen die Wucht des Treffers.
	var base: Vector2 = s.get_meta("base_scale", s.scale)
	var squash := create_tween()
	squash.tween_property(s, "scale", base * Vector2(1.12, 0.88), 0.06)
	squash.tween_property(s, "scale", base, 0.14) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var wob := create_tween()
	wob.tween_property(s, "rotation", 0.09, 0.05)
	wob.tween_property(s, "rotation", -0.06, 0.07)
	wob.tween_property(s, "rotation", 0.0, 0.10) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _shake_camera(strength := 1.0) -> void:
	var tw := create_tween()
	for i in 4:
		tw.tween_property(cam, "offset",
			Vector2(randf_range(-7, 7), randf_range(-5, 5)) * strength, 0.04)
	tw.tween_property(cam, "offset", Vector2.ZERO, 0.05)

## Kurze Zeitlupe beim Aufprall — lässt Treffer wuchtig wirken.
func _hitstop(dur: float) -> void:
	# Der Balancing-Bot läuft im Zeitraffer — dort gibt es keinen Hit-Stop,
	# sonst stünde die Zeitskala danach wieder auf 1.
	if auto_mode != "":
		return
	Engine.time_scale = 0.05
	await get_tree().create_timer(dur, true, false, true).timeout
	Engine.time_scale = 1.0

## Verblassende Nachbilder während eines Sturmangriffs.
func _ghost_trail(s: Sprite2D, dur: float) -> void:
	for i in 3:
		await _wait(dur / 3.5)
		var g := Sprite2D.new()
		g.texture = s.texture
		g.flip_h = s.flip_h
		g.scale = s.scale
		g.position = s.position
		g.modulate = Color(0.6, 0.75, 1.0, 0.45)
		add_child(g)
		var tw := g.create_tween()
		tw.tween_property(g, "modulate:a", 0.0, 0.28)
		tw.tween_callback(g.queue_free)

func _float_text(pos: Vector2, text: String, color: Color, size := 30) -> void:
	var l := Label.new()
	l.text = text
	l.position = pos + Vector2(-14, -70)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 7)
	l.add_theme_constant_override("shadow_offset_x", 3)
	l.add_theme_constant_override("shadow_offset_y", 3)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	l.scale = Vector2(0.2, 0.2)
	l.pivot_offset = Vector2(20, 20)
	add_child(l)
	# Überschwingender Pop, dann leicht bogenförmig davonschweben.
	var drift := randf_range(-24.0, 24.0)
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector2(1.4, 1.4), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(l, "position:y", l.position.y - 46.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "position:x", l.position.x + drift, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.55)
	tw.tween_callback(l.queue_free)

## Explosion aus echten Partikeltexturen (Kenney CC0): Lichtblitz,
## rollender Feuerball, aufquellender Rauch, Trümmer und Brandfleck.
## `power` skaliert die Wucht (>1 für große Feuerzauber → Stoßwelle, Glutregen).
func _explosion(pos: Vector2, power := 1.0) -> void:
	# Greller Kernblitz
	var flash := Sprite2D.new()
	flash.texture = SpriteFactory.particle("flare_01")
	flash.modulate = Color(1.0, 0.95, 0.8)
	flash.position = pos
	flash.scale = Vector2(0.25, 0.25)
	flash.material = Fx.additive(true)
	add_child(flash)
	var ft := create_tween()
	ft.tween_property(flash, "scale", Vector2(1.5, 1.5) * power, 0.2) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	ft.parallel().tween_property(flash, "modulate:a", 0.0, 0.24 + 0.1 * (power - 1.0))
	ft.tween_callback(flash.queue_free)
	# Rollender Feuerball: zwei rotierende Feuer-Sprites, die aufblähen
	for i in 2:
		var fire := Sprite2D.new()
		fire.texture = SpriteFactory.particle("fire_01")
		fire.position = pos + Vector2(randf_range(-8, 8), randf_range(-6, 4))
		fire.rotation = randf_range(0.0, TAU)
		fire.scale = Vector2.ONE * 0.12
		fire.material = Fx.additive(true)
		fire.modulate = Color(1.0, 0.75, 0.35) if i == 0 else Color(1.0, 0.5, 0.2)
		add_child(fire)
		var ff := create_tween()
		ff.tween_property(fire, "scale", Vector2.ONE * (0.55 + 0.25 * i) * power, 0.3) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		ff.parallel().tween_property(fire, "rotation", fire.rotation + randf_range(-1.4, 1.4), 0.45)
		ff.parallel().tween_property(fire, "position:y", fire.position.y - 22.0 - 10.0 * i, 0.45)
		ff.parallel().tween_property(fire, "modulate:a", 0.0, 0.42 + 0.08 * i)
		ff.tween_callback(fire.queue_free)
	# Aufquellender Rauch (normal geblendet, steigt und verweht)
	var smoke := CPUParticles2D.new()
	smoke.position = pos + Vector2(0, -6)
	smoke.one_shot = true
	smoke.explosiveness = 0.9
	smoke.amount = int(6 * power)
	smoke.lifetime = 1.1
	smoke.direction = Vector2(0, -1)
	smoke.spread = 40.0
	smoke.gravity = Vector2(0, -50)
	smoke.initial_velocity_min = 24.0
	smoke.initial_velocity_max = 60.0 * power
	smoke.scale_amount_min = 0.12
	smoke.scale_amount_max = 0.30 * power
	smoke.color = Color(0.42, 0.40, 0.40, 0.5)
	smoke.texture = SpriteFactory.particle("smoke_04")
	smoke.emitting = true
	add_child(smoke)
	_expire(smoke, 2.0)
	# Trümmer, die im Bogen wegfliegen
	var debris := CPUParticles2D.new()
	debris.position = pos
	debris.one_shot = true
	debris.explosiveness = 1.0
	debris.amount = int(7 * power)
	debris.lifetime = 0.6
	debris.direction = Vector2(0, -1)
	debris.spread = 65.0
	debris.gravity = Vector2(0, 500)
	debris.initial_velocity_min = 90.0
	debris.initial_velocity_max = 190.0 * power
	debris.scale_amount_min = 0.04
	debris.scale_amount_max = 0.10
	debris.color = Color(0.5, 0.42, 0.36)
	debris.texture = SpriteFactory.particle("dirt_02")
	debris.emitting = true
	add_child(debris)
	_expire(debris, 1.2)
	# Brandfleck am Boden, der langsam verblasst
	var scorch := Sprite2D.new()
	scorch.texture = SpriteFactory.particle("scorch_01")
	scorch.position = pos + Vector2(0, 26)
	scorch.scale = Vector2(0.6, 0.28) * power
	scorch.modulate = Color(0.1, 0.08, 0.08, 0.55)
	scorch.rotation = randf_range(-0.2, 0.2)
	scorch.z_index = -9
	add_child(scorch)
	var sct := scorch.create_tween()
	sct.tween_interval(1.6)
	sct.tween_property(scorch, "modulate:a", 0.0, 2.2)
	sct.tween_callback(scorch.queue_free)
	_burst(pos, Color(1.0, 0.55, 0.12), int(12 * power), 160 * power)
	_impact_ring(pos, Color(1.0, 0.7, 0.3, 0.8))
	_spell_light(pos, Color(1.0, 0.6, 0.25), 180.0 * power, 0.45)
	# Bei großen Explosionen eine zweite, verzögerte Stoßwelle + Glutregen.
	if power > 1.3:
		_shockwave(pos)
		_impact_ring(pos, Color(1.0, 0.85, 0.5, 0.6))
		var embers := CPUParticles2D.new()
		embers.position = pos
		embers.one_shot = true
		embers.explosiveness = 0.85
		embers.amount = int(18 * power)
		embers.lifetime = 0.8
		embers.direction = Vector2(0, -1)
		embers.spread = 70.0
		embers.gravity = Vector2(0, 320)
		embers.initial_velocity_min = 80.0 * power
		embers.initial_velocity_max = 200.0 * power
		embers.scale_amount_min = 0.5
		embers.scale_amount_max = 1.6
		embers.color = Color(1.0, 0.6, 0.2)
		embers.texture = SpriteFactory.circle(3, Color.WHITE)
		embers.emitting = true
		add_child(embers)
		var et := embers.create_tween()
		et.tween_interval(1.4)
		et.tween_callback(embers.queue_free)

## Einmaliger Partikel-Ausbruch (CPUParticles2D, räumt sich selbst auf).
func _burst(pos: Vector2, color: Color, amount: int, speed: float) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = 0.5
	p.direction = Vector2(0, -1)
	p.spread = 180.0
	p.gravity = Vector2(0, 220)
	p.initial_velocity_min = speed * 0.45
	p.initial_velocity_max = speed
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.6
	p.color = color
	p.texture = SpriteFactory.circle(3, Color.WHITE)
	p.emitting = true
	add_child(p)
	var tw := p.create_tween()
	tw.tween_interval(1.2)
	tw.tween_callback(p.queue_free)

## Rotierender Zauberkreis unter dem Wirker: kreisende Lichter + Glühen.
func _cast_circle(pos: Vector2, color: Color) -> void:
	var pivot := Node2D.new()
	pivot.position = pos
	pivot.scale = Vector2(1, 0.33)  # flach gedrückt → Bodenkreis in Pseudo-3D
	add_child(pivot)
	# Flaches Glühen bleibt unrotiert, nur die Lichter kreisen.
	var glow := Sprite2D.new()
	glow.texture = SpriteFactory.circle(24, Color(color.r, color.g, color.b, 0.35))
	glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	glow.position = pos
	glow.scale = Vector2(2.2, 0.7)
	glow.material = Fx.additive(true)
	add_child(glow)
	var gt := glow.create_tween()
	gt.tween_property(glow, "modulate:a", 0.0, 0.8)
	gt.tween_callback(glow.queue_free)
	for i in 8:
		var orb := Sprite2D.new()
		orb.texture = SpriteFactory.circle(4, color)
		var ang := TAU * i / 8.0
		orb.position = Vector2(cos(ang) * 46, sin(ang) * 46)
		pivot.add_child(orb)
	var tw := pivot.create_tween()
	tw.tween_property(pivot, "rotation", TAU * 1.5, 0.8) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(pivot, "modulate:a", 0.0, 0.8)
	tw.tween_callback(pivot.queue_free)

## Expandierender Stoßwellen-Ring am Aufprallpunkt.
func _impact_ring(pos: Vector2, color: Color) -> void:
	var ring := Sprite2D.new()
	ring.texture = SpriteFactory.circle(24, color)
	ring.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	ring.position = pos
	ring.scale = Vector2(0.2, 0.2)
	ring.material = Fx.additive(true)
	add_child(ring)
	var tw := create_tween()
	tw.tween_property(ring, "scale", Vector2(2.6, 2.6), 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ring, "modulate:a", 0.0, 0.3)
	tw.tween_callback(ring.queue_free)

## Kurzer Vollbild-Blitz (z. B. beim Knochensturm des Bosses).
func _flash_screen(color: Color) -> void:
	var rect := ColorRect.new()
	rect.color = color
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(rect)
	var tw := create_tween()
	tw.tween_property(rect, "modulate:a", 0.0, 0.45)
	tw.tween_callback(rect.queue_free)

func _sparkle(pos: Vector2, color: Color) -> void:
	for i in 8:
		var p := Sprite2D.new()
		p.texture = SpriteFactory.circle(4, color)
		p.position = pos + Vector2(randf_range(-30, 30), randf_range(10, 40))
		add_child(p)
		var tw := create_tween()
		tw.tween_property(p, "position:y", p.position.y - 50.0, 0.6)
		tw.parallel().tween_property(p, "modulate:a", 0.0, 0.6)
		tw.tween_callback(p.queue_free)
