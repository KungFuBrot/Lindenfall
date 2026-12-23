class_name BattleAnime
extends BattleFx
## Bausteine der großen Angriffe: Bildphasen (_clip), Anime-Einblendung,
## Fokuslinien, Impact-Bilder, Lichtsicheln, Schriftzeichen, Geschosse.
## Teil der Battle-Vererbungskette (siehe CLAUDE.md):
## BattleBase > BattleFx > BattleAnime > BattleStage > BattleUi > BattleBossCine >
## BattleDamage > BattleHeroActions > BattleRaxActions > BattleSummons >
## BattleEnemyActions > Battle

# ---------- Bildphasen ----------

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

## Name des Blattes für Helden und Gegner.
func _sheet_id(u: Dictionary) -> String:
	return u["data"]["id"] if u.has("data") else u["id"]

func _show(u: Dictionary, sheet: String, f: int) -> void:
	if u.is_empty() or not is_instance_valid(u["sprite"]):
		return
	u["frame"] = f
	if u.has("data"):
		_hero_tex(u, sheet, f)
		return
	var tex := SpriteFactory.enemy_frame(u["id"], f, sheet)
	(u["sprite"] as Sprite2D).texture = tex
	if is_instance_valid(u.get("refl")):
		(u["refl"] as Sprite2D).texture = tex

func _stop_loop(u: Dictionary) -> void:
	var tw: Variant = u.get("loop")
	if tw != null and (tw as Tween).is_valid():
		(tw as Tween).kill()
	u["loop"] = null

## Spielt die Bilder a bis b eines Blattes in "dur" Sekunden und bleibt auf b
## stehen. So bestimmt die Bewegung im Raum, welche Phase gerade läuft.
func _clip(u: Dictionary, sheet: String, a: int, b: int, dur: float) -> void:
	_stop_loop(u)
	u["anim"] = sheet
	u["lock"] = sheet
	_show(u, sheet, a)
	if dur <= 0.0:
		return
	var tw := create_tween()
	u["loop"] = tw
	var steps := absi(b - a)
	for i in range(1, steps + 1):
		tw.tween_interval(dur / steps)
		tw.tween_callback(_show.bind(u, sheet, a + i * signi(b - a)))
	if steps == 0:
		tw.tween_interval(dur)
	await _wait(dur)

## Endlosschleife eines Blattes, bis die nächste Phase beginnt.
func _loop(u: Dictionary, sheet: String, fps := 12.0) -> void:
	_stop_loop(u)
	u["anim"] = sheet
	u["lock"] = sheet
	var n := Figures.frames(_sheet_id(u), sheet)
	_show(u, sheet, 0)
	var tw := create_tween().set_loops()
	u["loop"] = tw
	for i in n:
		tw.tween_interval(1.0 / fps)
		tw.tween_callback(_show.bind(u, sheet, (i + 1) % n))

## Zurück in die Ruhehaltung; der Leerlauf-Ticker übernimmt wieder.
func _rest(u: Dictionary) -> void:
	_stop_loop(u)
	u["lock"] = ""
	u["anim"] = "idle"
	_show(u, "idle", 0)
	var s: Sprite2D = u["sprite"]
	s.rotation = 0.0
	s.scale = s.get_meta("base_scale", s.scale)

## Ankerpunkt (Klingenspitze, Mündung, Hand) im gerade gezeigten Bild.
func _anchor(u: Dictionary, what := "tip") -> Vector2:
	var s: Sprite2D = u["sprite"]
	var p := Figures.anchor(_sheet_id(u), u["anim"], u["frame"], what)
	if s.flip_h:
		p.x = -p.x
	return s.position + p * s.scale

func _feet(u: Dictionary) -> Vector2:
	var s: Sprite2D = u["sprite"]
	return s.position + Vector2(0, Figures.foot(s.texture) * s.scale.y)

## Bewegung mit freier Kurve; "arc" hebt die Bahn wie einen Sprung an.
func _move(u: Dictionary, to: Vector2, dur: float, arc := 0.0,
		trans := Tween.TRANS_QUAD, ease_ := Tween.EASE_IN_OUT) -> void:
	var s: Sprite2D = u["sprite"]
	var from := s.position
	var tw := create_tween()
	tw.tween_method(func(t: float): s.position = from.lerp(to, t) - Vector2(0, sin(t * PI) * arc),
		0.0, 1.0, dur).set_trans(trans).set_ease(ease_)
	await tw.finished

## Farbige Nachbilder während einer Bewegung.
func _echo(u: Dictionary, dur: float, color := Color(0.45, 0.75, 1.0), n := 5) -> void:
	for i in n:
		var s: Sprite2D = u["sprite"]
		if not is_instance_valid(s):
			return
		var g := Sprite2D.new()
		g.texture = s.texture
		g.flip_h = s.flip_h
		g.position = s.position
		g.rotation = s.rotation
		g.scale = s.scale
		g.z_index = s.z_index - 1
		g.material = Fx.spirit_material(color)
		g.modulate.a = 0.75
		add_child(g)
		var tw := g.create_tween()
		tw.tween_property(g, "modulate:a", 0.0, 0.30)
		tw.tween_callback(g.queue_free)
		await _wait(dur / n)

# ---------- Bildwirkung ----------

static var _add_mat: CanvasItemMaterial
func _additive() -> CanvasItemMaterial:
	if _add_mat == null:
		_add_mat = CanvasItemMaterial.new()
		_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_add_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _add_mat

## Fokuslinien hinter den Kämpfern: mode 0 strahlenförmig, 1 waagerecht.
func _focus_lines(center: Vector2, color: Color, mode := 0, back := Color(0.02, 0.02, 0.06, 0.82)) -> ColorRect:
	var r := ColorRect.new()
	r.position = Vector2(-40, -40)
	r.size = Vector2(1040, 620)
	r.z_index = -3
	r.material = Fx.focus_material((center + Vector2(40, 40)) / r.size, color, back, mode)
	r.modulate.a = 0.0
	add_child(r)
	r.create_tween().tween_property(r, "modulate:a", 1.0, 0.10)
	return r

func _fade_out(n: CanvasItem, dur := 0.25) -> void:
	if not is_instance_valid(n):
		return
	var tw := n.create_tween()
	tw.tween_property(n, "modulate:a", 0.0, dur)
	tw.tween_callback(n.queue_free)

## Wie _fade_out, aber erst nach "delay". Der Tween hängt am Bild selbst und
## endet mit ihm, falls der Kampf vorher vorbei ist.
func _fade_later(n: CanvasItem, delay: float, dur: float) -> void:
	var tw := n.create_tween()
	tw.tween_interval(delay)
	tw.tween_property(n, "modulate:a", 0.0, dur)
	tw.tween_callback(n.queue_free)

## Impact-Bild: für zwei, drei Bilder nur Silhouetten — schwarz auf Farbe, dann
## umgekehrt. Der klassische Anime-Treffer.
func _impact_frame(color := Color.WHITE, dur := 0.06) -> void:
	if auto_mode != "":
		return
	var r := ColorRect.new()
	r.position = Vector2(-600, -500)   # deckt auch weite Kamerafahrten ab
	r.size = Vector2(2160, 1540)
	r.z_index = -2
	r.color = color
	add_child(r)
	var mats: Array[ShaderMaterial] = []
	for u: Dictionary in heroes + enemies:
		var s: Sprite2D = u["sprite"]
		if is_instance_valid(s) and s.visible and s.material is ShaderMaterial and (s.material as ShaderMaterial).shader == Fx._unit_shader:
			mats.append(s.material)
	for k in 2:
		for m in mats:
			m.set_shader_parameter("flash_col", Color(0.02, 0.01, 0.04) if k == 0 else color)
			m.set_shader_parameter("flash", 1.0)
		r.color = color if k == 0 else Color(0.02, 0.01, 0.04)
		await get_tree().create_timer(dur, true, false, true).timeout
	for m in mats:
		m.set_shader_parameter("flash", 0.0)
		m.set_shader_parameter("flash_col", Color.WHITE)
	r.queue_free()

## Kamerafahrt auf einen Punkt; zoom 1 = Normalbild. Zurück mit _cam_home().
func _cam_to(focus: Vector2, zoom: float, dur: float) -> void:
	if cam_idle != null:
		cam_idle.kill()
		cam_idle = null
	var half := Vector2(480, 270) / zoom
	# Das untere Drittel gehört den Fenstern: der Blickpunkt liegt darüber.
	var to := Vector2(clampf(focus.x, half.x, 960.0 - half.x), clampf(focus.y + 62.0 / zoom, half.y, 578.0 - half.y))
	var tw := create_tween()
	tw.tween_property(cam, "zoom", Vector2.ONE * zoom, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(cam, "position", to, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _cam_home(dur := 0.35) -> void:
	var tw := create_tween()
	tw.tween_property(cam, "zoom", Vector2.ONE, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(cam, "position", Vector2(480, 270), dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(_camera_idle)

## Anime-Einblendung: schräges Band mit den Augen der Figur, dahinter jagende
## Linien und ein großes Schriftzeichen, darunter der Name des Angriffs.
func _cut_in(id: String, title: String, sign_: String, color: Color, from_left := false) -> void:
	if auto_mode != "":
		return
	var root := Node2D.new()
	root.position = Vector2(480, 214)
	ui_layer.add_child(root)
	var veil := ColorRect.new()
	veil.color = Color(0.01, 0.01, 0.04, 0.55)
	veil.position = Vector2(-520, -300)
	veil.size = Vector2(1040, 900)
	root.add_child(veil)
	var band := Node2D.new()
	band.rotation = -0.06 if not from_left else 0.06
	band.scale = Vector2(1.0, 0.02)
	root.add_child(band)
	var back := ColorRect.new()
	back.position = Vector2(-560, -78)
	back.size = Vector2(1120, 156)
	back.material = Fx.focus_material(Vector2(1.2 if from_left else -0.2, 0.5), color.lerp(Color.WHITE, 0.45), Color(color.r * 0.22, color.g * 0.18, color.b * 0.30, 1.0), 1)
	band.add_child(back)
	for y in [-81.0, 78.0]:
		var edge := ColorRect.new()
		edge.position = Vector2(-560, y)
		edge.size = Vector2(1120, 4)
		edge.color = color.lerp(Color.WHITE, 0.6)
		band.add_child(edge)
	var glyph := _glyph(sign_, 150, Color(color.lerp(Color.WHITE, 0.2), 0.55))
	glyph.position = Vector2(230.0 if from_left else -390.0, -92)
	band.add_child(glyph)
	var pic := Sprite2D.new()
	pic.texture = Figures.picture("cut", id, 0)
	pic.scale = Vector2(2.0, 2.0)
	pic.flip_h = not from_left
	var side := -1.0 if from_left else 1.0
	pic.position = Vector2(side * 900.0, 0)
	band.add_child(pic)
	var name_ := Label.new()
	name_.text = title.to_upper()
	name_.add_theme_font_size_override("font_size", 40)
	name_.add_theme_color_override("font_color", Color.WHITE)
	name_.add_theme_color_override("font_outline_color", Color(color.r * 0.35, color.g * 0.25, color.b * 0.4))
	name_.add_theme_constant_override("outline_size", 14)
	name_.custom_minimum_size = Vector2(900, 0)
	name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_.position = Vector2(-450.0 - side * 500.0, 64)
	band.add_child(name_)
	AudioManager.play_sfx("cut_in")
	var tw := create_tween()
	tw.tween_property(band, "scale:y", 1.0, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(pic, "position:x", side * 120.0, 0.20).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(name_, "position:x", -450.0 - side * 40.0, 0.22).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_property(pic, "position:x", side * 70.0, 0.75)
	tw.parallel().tween_property(name_, "position:x", -450.0 + side * 14.0, 0.75)
	tw.parallel().tween_property(glyph, "position:x", glyph.position.x + side * 26.0, 0.75)
	tw.tween_property(band, "scale:y", 0.0, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(veil, "color:a", 0.0, 0.10)
	tw.tween_callback(root.queue_free)
	await tw.finished
	_say("")   # der Name stand im Band; oben ist jetzt Platz für den Angriff

## Schriftzeichen als Bildelement (Schnitt, Feuer, Groll …), nie als Spieltext.
## Gemalt mit Pinsel und Tusche (tools/bake_glyphs.gd); neue Zeichen dort backen.
func _glyph(text: String, size: int, color: Color) -> Control:
	var box := Control.new()
	box.size = Vector2(size * text.length(), size * 1.24)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in text.length():
		for layer: Array in [["_o", Color(0.02, 0.0, 0.03, color.a * 0.9)], ["", color]]:
			var t := TextureRect.new()
			t.texture = load("res://assets/glyphs/ink_%x%s.png" % [text.unicode_at(i), layer[0]])
			t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			t.size = Vector2(size, size) * 1.12
			t.position = Vector2(size * (i - 0.06), size * 0.06)
			t.self_modulate = layer[1]
			t.mouse_filter = Control.MOUSE_FILTER_IGNORE
			box.add_child(t)
	return box

## Das Zeichen schlägt wie ein Stempel ein, bebt und verbrennt. Es steht
## hinter den Kämpfern, damit man den Treffer sieht.
func _stamp(text: String, pos: Vector2, color: Color, size := 150, hold := 0.35) -> void:
	if auto_mode != "":
		return
	size = int(size * 1.35)
	var l := _glyph(text, size, color)
	l.position = pos - Vector2(size * 0.5 * text.length(), size * 0.62)
	l.pivot_offset = Vector2(size * 0.5 * text.length(), size * 0.62)
	l.scale = Vector2(2.6, 2.6)
	l.modulate.a = 0.0
	l.rotation = randf_range(-0.10, 0.10)
	AudioManager.play_sfx("stamp")
	l.z_index = -1
	add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(l, "modulate:a", 1.0, 0.06)
	for i in 4:
		tw.tween_property(l, "position", l.position + Vector2(randf_range(-5, 5), randf_range(-4, 4)), 0.03)
	tw.tween_interval(hold)
	tw.tween_property(l, "modulate:a", 0.0, 0.28)
	tw.parallel().tween_property(l, "scale", Vector2(1.25, 1.25), 0.28)
	tw.tween_callback(l.queue_free)

## Lichtsichel: Bogen, den eine Klinge in die Luft reißt. "turn" dreht ihn,
## "flip" kehrt den Schwung um, "flat" staucht ihn zum liegenden Kreis.
func _crescent(pos: Vector2, size: float, turn: float, color: Color, dur := 0.26, flip := false, flat := 1.0) -> Sprite2D:
	var c := Sprite2D.new()
	c.texture = Fx.light_texture()
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	c.material = Fx.crescent_material(color)
	c.position = pos
	c.rotation = turn
	c.scale = Vector2(size / 64.0, size / 64.0 * flat) * Vector2(1.0, -1.0 if flip else 1.0)
	c.z_index = 6
	add_child(c)
	var m := c.material as ShaderMaterial
	var tw := c.create_tween()
	tw.tween_method(func(v: float): m.set_shader_parameter("p", v), 0.0, 1.0, dur)
	tw.tween_callback(c.queue_free)
	return c

## Schnittlinie: blitzt weiß auf, klafft kurz und verglüht. hold > 0 lässt sie
## stehen (für "erst Stille, dann bricht es auf"); Rückgabe zum Auflösen.
func _cut_line(from: Vector2, to: Vector2, color: Color, width := 9.0, hold := 0.0) -> Polygon2D:
	var d := to - from
	var p := Polygon2D.new()
	p.polygon = PackedVector2Array([Vector2.ZERO, Vector2(d.length() * 0.5, -width * 0.5), Vector2(d.length(), 0), Vector2(d.length() * 0.5, width * 0.5)])
	p.position = from
	p.rotation = d.angle()
	p.material = _additive()
	p.color = Color.WHITE
	p.scale = Vector2(0.0, 0.5)
	p.z_index = 7
	add_child(p)
	var tw := p.create_tween()
	tw.tween_property(p, "scale:x", 1.0, 0.05)
	tw.tween_property(p, "scale:y", 1.0, 0.04)
	tw.parallel().tween_property(p, "color", color, 0.10)
	if hold > 0.0:
		tw.tween_property(p, "scale:y", 0.22, 0.10)
	else:
		tw.tween_property(p, "scale:y", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(p.queue_free)
	return p

## Funken fliegen in Schnittrichtung davon.
func _spark_fan(pos: Vector2, dir: Vector2, color: Color, n := 14, speed := 320.0) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = n
	p.lifetime = 0.38
	p.direction = dir
	p.spread = 24.0
	p.gravity = Vector2(0, 260)
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.scale_amount_min = 0.05
	p.scale_amount_max = 0.16
	p.particle_flag_align_y = true
	p.color = color
	p.texture = SpriteFactory.particle("spark_04")
	p.material = _additive()
	p.z_index = 6
	p.emitting = true
	add_child(p)
	get_tree().create_timer(0.9).timeout.connect(p.queue_free)

## Bannkreis mit Runen; flat < 1 legt ihn auf den Boden. Bleibt, bis er gelöscht wird.
func _seal_circle(pos: Vector2, size: float, color: Color, flat := 0.32, z := -1) -> Node2D:
	var holder := Node2D.new()
	holder.position = pos
	holder.scale = Vector2(1.0, flat)
	holder.z_index = z
	add_child(holder)
	for k in 2:
		var c := Sprite2D.new()
		c.texture = Kit3D._seal_texture()
		c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		c.material = _additive()
		c.modulate = Color(color, 0.95 if k == 0 else 0.5)
		c.scale = Vector2.ZERO
		holder.add_child(c)
		var s := size / 256.0 * (1.0 if k == 0 else 0.62)
		c.create_tween().tween_property(c, "scale", Vector2(s, s), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		c.create_tween().set_loops().tween_property(c, "rotation", TAU * (1.0 if k == 0 else -1.0), 5.0 - k * 1.6).from(0.0)
	return holder

## Aufsteigende Kraft: Lichtfetzen lodern um die Figur nach oben.
func _aura(u: Dictionary, color: Color, dur: float) -> void:
	var p := CPUParticles2D.new()
	p.position = _feet(u)
	p.amount = 34
	p.lifetime = 0.55
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(34, 5)
	p.direction = Vector2(0, -1)
	p.spread = 6.0
	p.gravity = Vector2(0, -260)
	p.initial_velocity_min = 90.0
	p.initial_velocity_max = 220.0
	p.scale_amount_min = 0.10
	p.scale_amount_max = 0.26
	p.particle_flag_align_y = true
	p.color = color
	p.texture = SpriteFactory.particle("flame_05")
	p.material = _additive()
	p.z_index = 1
	add_child(p)
	_spell_light(_feet(u) - Vector2(0, 50), color, 210.0, dur + 0.3, 1.2)
	await _wait(dur)
	if is_instance_valid(p):
		p.emitting = false
		get_tree().create_timer(0.8).timeout.connect(p.queue_free)

## Lichtteilchen strömen in einen Punkt (Aufladen).
func _gather(pos: Vector2, color: Color, dur: float, n := 16, radius := 90.0) -> void:
	for i in n:
		var s := Sprite2D.new()
		s.texture = SpriteFactory.particle("spark_04")
		s.material = _additive()
		s.modulate = Color(color, 0.0)
		var dir := Vector2.from_angle(randf() * TAU)
		s.position = pos + dir * randf_range(radius * 0.5, radius)
		s.rotation = dir.angle() + PI * 0.5
		s.scale = Vector2(0.10, 0.22)
		s.z_index = 5
		add_child(s)
		var tw := s.create_tween()
		tw.tween_interval(dur * i / n)
		tw.tween_property(s, "modulate:a", 1.0, 0.05)
		tw.tween_property(s, "position", pos, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(s, "scale", Vector2(0.03, 0.10), 0.24)
		tw.tween_callback(s.queue_free)

## Requisite aus tools/figures/props.mjs, läuft in ihrer Bildfolge.
func _prop(name: String, pos: Vector2, fps := 12.0, z := 5) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = Figures.picture("fx", name, 0)
	s.position = pos
	s.z_index = z
	add_child(s)
	var n := Figures.frames("fx", name)
	if n > 1 and fps > 0.0:
		var tw := s.create_tween().set_loops()
		for i in n:
			tw.tween_interval(1.0 / fps)
			tw.tween_callback(func(): s.texture = Figures.picture("fx", name, i + 1))
	return s

## Requisite einmal abspielen (Hand, Schweif), Fußpunkt auf "ground".
func _prop_once(name: String, ground: Vector2, dur: float, z := 4) -> Sprite2D:
	var s := _prop(name, ground, 0.0, z)
	s.position.y = ground.y - Figures.foot(s.texture)
	var n := Figures.frames("fx", name)
	var tw := s.create_tween()
	for i in n:
		tw.tween_callback(func(): s.texture = Figures.picture("fx", name, i))
		tw.tween_interval(dur / n)
	tw.tween_callback(s.queue_free)
	return s

## Geschoss auf einem Bogen; dreht sich in Flugrichtung, wenn "aim" gesetzt ist.
func _throw(s: Node2D, to: Vector2, dur: float, arc := 0.0, aim := false, ease_ := Tween.EASE_IN) -> void:
	var from := s.position
	var tw := s.create_tween()
	tw.tween_method(func(t: float):
		var p := from.lerp(to, t) - Vector2(0, sin(t * PI) * arc)
		if aim and p.distance_squared_to(s.position) > 0.5:
			s.rotation = (p - s.position).angle()
		s.position = p, 0.0, 1.0, dur).set_trans(Tween.TRANS_QUAD if arc == 0.0 else Tween.TRANS_LINEAR).set_ease(ease_)
	await tw.finished

## Schweif, der einem Geschoss folgt und nach dem Einschlag ausweht.
func _trail_of(s: Node2D, tex: String, color: Color, size := 0.25, life := 0.45, add := true) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = 36
	p.lifetime = life
	p.local_coords = false
	p.spread = 180.0
	p.gravity = Vector2(0, -20)
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 26.0
	p.scale_amount_min = size * 0.5
	p.scale_amount_max = size
	p.color = color
	p.texture = SpriteFactory.particle(tex)
	if add:
		p.material = _additive()
	p.show_behind_parent = true
	s.add_child(p)
	return p

## Rissspinne im Boden.
func _ground_crack(pos: Vector2, size: float, color: Color, hold := 0.8) -> void:
	var holder := Node2D.new()
	holder.position = pos
	holder.scale = Vector2(1.0, 0.38)
	holder.z_index = -2
	add_child(holder)
	for i in 9:
		var l := Line2D.new()
		l.width = 7.0
		l.default_color = color
		l.material = _additive()
		var c := Curve.new()
		c.add_point(Vector2(0, 1)); c.add_point(Vector2(1, 0))
		l.width_curve = c
		var a := i / 9.0 * TAU + randf_range(-0.2, 0.2)
		var p := Vector2.ZERO
		l.add_point(p)
		for j in 4:
			a += randf_range(-0.45, 0.45)
			p += Vector2.from_angle(a) * size * randf_range(0.18, 0.32)
			l.add_point(p)
		holder.add_child(l)
	var tw := holder.create_tween()
	tw.tween_interval(hold)
	tw.tween_property(holder, "modulate:a", 0.0, 0.5)
	tw.tween_callback(holder.queue_free)

## Dicker Energiestrahl mit wabernder Hülle; steht "hold" Sekunden.
func _mega_beam(from: Vector2, to: Vector2, color: Color, width: float, hold: float) -> void:
	var d := to - from
	var b := ColorRect.new()
	b.size = Vector2(d.length(), width * 2.0)
	b.position = from - Vector2(0, width)
	b.pivot_offset = Vector2(0, width)
	b.rotation = d.angle()
	b.material = Fx.beam_material(color)
	b.z_index = 6
	b.scale = Vector2(0.02, 0.4)
	add_child(b)
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2.ONE, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(hold)
	tw.tween_property(b, "scale:y", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(b.queue_free)
	await _wait(0.07)

## Kirschblüten (Heilung) oder Glut wehen um einen Punkt.
func _petals(pos: Vector2, color: Color, n := 26) -> void:
	var p := CPUParticles2D.new()
	p.position = pos + Vector2(0, -70)
	p.one_shot = true
	p.explosiveness = 0.25
	p.amount = n
	p.lifetime = 1.3
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(52, 14)
	p.direction = Vector2(-0.4, 1)
	p.spread = 30.0
	p.gravity = Vector2(-14, 60)
	p.initial_velocity_min = 20.0
	p.initial_velocity_max = 60.0
	p.angular_velocity_min = -260.0
	p.angular_velocity_max = 260.0
	p.angle_max = 360.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.5
	p.color = color
	p.texture = Fx.petal_texture()
	p.z_index = 6
	p.emitting = true
	add_child(p)
	get_tree().create_timer(2.8).timeout.connect(p.queue_free)
