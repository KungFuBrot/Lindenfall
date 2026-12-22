class_name BattleRaxActions
extends BattleHeroActions
## Finnis Waffen. Jede ist Teil seiner Figur (tools/figures/people.mjs, gear):
## ausfahren (_on), feuern oder laden (_fire/_charge), einklappen (_off). Der
## Anker "tip" ist in jedem Bild die echte Mündung.
## Teil der Battle-Vererbungskette (siehe CLAUDE.md).

const CORE := Color(0.35, 0.92, 1.0)       # Finnis Reaktorlicht
const FIRE := Color(1.0, 0.70, 0.28)

## In Feuerstellung gleiten und fest aufsetzen.
func _take_position(h: Dictionary, step := -58.0) -> void:
	await _sprint(h, h["home"] + Vector2(step, 6), 0.22)
	(h["sprite"] as Sprite2D).z_index = 2
	_step_dust(_feet(h))

## Richtet eine schwere Waffe auf das Ziel. Das Blatt "sheet" zeigt sie in acht
## Neigungen; gewählt wird die, deren Lauf (Griff -> Mündung) am genauesten auf
## "target" weist. Liefert die Stufe für die passenden Feuerblätter.
func _raise_weapon(h: Dictionary, sheet: String, target: Vector2) -> int:
	var s: Sprite2D = h["sprite"]
	var mirror := Vector2(-1.0 if s.flip_h else 1.0, 1.0)
	var best := 0
	var miss := INF
	for k in Figures.frames("rax", sheet):
		var muzzle := s.position + Figures.anchor("rax", sheet, k, "tip") * mirror * s.scale
		var grip := s.position + Figures.anchor("rax", sheet, k, "hilt") * mirror * s.scale
		var off := absf((muzzle - grip).angle_to(target - muzzle))
		if off < miss:
			miss = off
			best = k
	AudioManager.play_sfx("servo")
	await _clip(h, sheet, 0, best, 0.05 + 0.035 * best)
	return best

## Waffe wieder senken und einklappen.
func _lower_weapon(h: Dictionary, sheet: String, tilt: int, off: String, dur: float) -> void:
	await _clip(h, sheet, tilt, 0, 0.03 * tilt)
	await _clip(h, off, 0, Figures.frames("rax", off) - 1, dur)

## Standardangriff: Gatling. Läufe fahren aus, drehen hoch, Dauerfeuer mit
## wandernder Garbe, Auslaufen mit rauchenden Rohren.
func _rax_gun(h: Dictionary, e: Dictionary) -> void:
	var d: Dictionary = h["data"]
	var es: Sprite2D = e["sprite"]
	_say("%s opens up with the machine gun!" % d["name"])
	await _take_position(h)
	AudioManager.play_sfx("gun_deploy")
	await _clip(h, "gun_on", 0, 8, 0.50)
	_shake_camera(0.4)
	# Erst richtet er die Läufe auf das Ziel, dann beginnt das Feuer.
	AudioManager.play_sfx("gun_spin")
	var tilt := await _raise_weapon(h, "gun_aim", _core(e))
	_loop(h, "gun_fire%d" % tilt, 24.0)
	var casings := _casings(h)
	var lines := _focus_lines(_core(e), Color(FIRE, 0.30), 0, Color(0.03, 0.01, 0.0, 0.50))
	_clip(e, "hit", 0, 2, 0.16)
	var rounds := 26
	var total: int = maxi(int(d["atk"] * randf_range(1.0, 1.3)) - e["def"], rounds)
	for i in rounds:
		if not e["alive"] or not is_instance_valid(es):
			break
		var muzzle := _anchor(h)
		var aim := _core(e) + Vector2(randf_range(-20, 20), randf_range(-26, 26))
		_tracer(muzzle, aim)
		_tracer(muzzle, aim + Vector2(randf_range(-26, 26), randf_range(-26, 26)))
		AudioManager.play_sfx("mgun")
		if i % 2 == 0:
			_spell_light(muzzle, FIRE, 150.0, 0.06, 1.1)
		_spark_fan(aim, Vector2(1, -0.6), FIRE, 6, 300.0)
		_bullet_hit(aim)
		if i % 3 == 2:
			_shake(es)
			_shake_camera(0.9)
		await _wait(0.05)
	AudioManager.play_sfx("gun_stop")
	casings.emitting = false
	get_tree().create_timer(1.0).timeout.connect(casings.queue_free)
	_fade_out(lines)
	if e["alive"]:
		_rest(e)
	_explosion(_core(e), 1.0)
	_burst(_core(e), FIRE, 16, 200)
	_shake_camera(1.3)
	await _hitstop(0.05)
	_lower_weapon(h, "gun_aim", tilt, "gun_off", 0.55)
	if e["alive"]:
		await _damage_enemy(e, total)
	await _wait(0.25)
	await _sprint(h, h["home"], 0.22)

## Leuchtspur vom Lauf zum Ziel: die ganze Bahn glüht kurz auf, das Geschoss
## jagt als heller Strich hindurch.
func _tracer(from: Vector2, to: Vector2) -> void:
	var dir := (to - from).normalized()
	var path := Line2D.new()
	path.points = PackedVector2Array([from, to])
	path.width = 3.0
	path.default_color = Color(1.0, 0.62, 0.22, 0.55)
	path.material = _additive()
	path.z_index = 4
	add_child(path)
	var fade := path.create_tween()
	fade.tween_property(path, "modulate:a", 0.0, 0.13)
	fade.tween_callback(path.queue_free)
	var l := Line2D.new()
	l.points = PackedVector2Array([Vector2.ZERO, -dir * 130.0])
	l.width = 7.0
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 0.9))
	g.set_color(1, Color(1.0, 0.6, 0.15, 0.0))
	l.gradient = g
	l.material = _additive()
	l.position = from + dir * 60.0
	l.z_index = 5
	add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position", to, maxf(from.distance_to(to) / 3600.0, 0.06))
	tw.tween_callback(l.queue_free)

## Einschlag einer Kugel: kurzer Lichtstern und ein Staubwölkchen.
func _bullet_hit(at: Vector2) -> void:
	var s := Sprite2D.new()
	s.texture = SpriteFactory.particle("star_07")
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	s.material = _additive()
	s.modulate = Color(1.0, 0.82, 0.45)
	s.position = at
	s.rotation = randf() * TAU
	s.scale = Vector2(0.12, 0.12)
	s.z_index = 6
	add_child(s)
	var tw := s.create_tween()
	tw.tween_property(s, "scale", Vector2(0.42, 0.42), 0.05)
	tw.tween_property(s, "modulate:a", 0.0, 0.09)
	tw.tween_callback(s.queue_free)

## Patronenhülsen springen aus dem Verschluss und klimpern zu Boden.
func _casings(h: Dictionary) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.position = _anchor(h) + Vector2(62, -16)
	p.amount = 26
	p.lifetime = 0.8
	p.direction = Vector2(0.5, -1)
	p.spread = 22.0
	p.gravity = Vector2(0, 900)
	p.initial_velocity_min = 190.0
	p.initial_velocity_max = 300.0
	p.angular_velocity_min = -900.0
	p.angular_velocity_max = 900.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 1.5
	p.color = Color(1.0, 0.82, 0.36)
	p.texture = SpriteFactory.gradient(6, 3, Color(1.0, 0.95, 0.75), Color(0.75, 0.50, 0.18))
	p.z_index = 5
	add_child(p)
	return p

## Aufblähender Lichtball; size in Vielfachen von 128 Pixeln.
func _flare(at: Vector2, color: Color, size: float, dur: float) -> void:
	var s := Sprite2D.new()
	s.texture = Fx.light_texture()
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	s.material = _additive()
	s.modulate = color
	s.position = at
	s.scale = Vector2(0.2, 0.2)
	s.z_index = 7
	add_child(s)
	var tw := s.create_tween()
	tw.tween_property(s, "scale", Vector2(size, size * 0.86), dur * 0.35).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(s, "modulate:a", 0.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(s.queue_free)

## Laserstoß: Gewehr an die Schulter, die Schienen sammeln Licht, der Rückstoß
## reißt den Oberkörper nach hinten.
func _laser(h: Dictionary, ab: Dictionary, e: Dictionary) -> void:
	var d: Dictionary = h["data"]
	var s: Sprite2D = h["sprite"]
	_say("%s fires %s!" % [d["name"], ab["name"]])
	await _take_position(h)
	AudioManager.play_sfx("rifle_ready")
	await _clip(h, "rifle_on", 0, 7, 0.42)
	var tilt := await _raise_weapon(h, "rifle_aim", _core(e))
	_loop(h, "rifle_charge%d" % tilt, 12.0)
	AudioManager.play_sfx("rifle_charge")
	var muzzle := _anchor(h)
	_gather(muzzle, CORE, 0.6, 22, 120.0)
	_spell_light(muzzle, CORE, 200.0, 0.9, 1.3)
	var lines := _focus_lines(muzzle, Color(CORE, 0.55), 0, Color(0.0, 0.02, 0.06, 0.6))
	_cam_to(muzzle + Vector2(0, -36), 1.36, 0.6)
	await _wait(0.72)
	_glint(muzzle, CORE.lightened(0.5))
	_cam_to((muzzle + _core(e)) * 0.5, 1.14, 0.12)
	await _wait(0.10)
	# Entladung
	var target := _core(e)
	AudioManager.play_sfx("beam")
	_clip(h, "rifle_fire%d" % tilt, 0, 2, 0.10)
	muzzle = _anchor(h)
	# Der Strahl beginnt im Lauf, nicht davor.
	var shot := (target - muzzle).normalized()
	_mega_beam(muzzle - shot * 34.0, target + shot * 260.0, CORE, 38.0, 0.42)
	_flare(muzzle, CORE, 1.5, 0.45)
	var kick := create_tween()
	kick.tween_property(s, "position:x", s.position.x + 20.0, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	kick.tween_property(s, "position:x", s.position.x, 0.40).set_trans(Tween.TRANS_SINE)
	await _impact_frame(Color(0.75, 0.97, 1.0), 0.045)
	for i in 4:
		_spark_fan(target, Vector2(-1, randf_range(-0.8, 0.3)), CORE.lightened(0.4), 10, 420.0)
		_shake_camera(1.2)
		_shake(e["sprite"])
		await _wait(0.07)
	_impact_ring(target, Color(CORE, 0.9))
	_explosion(target, 1.0)
	AudioManager.play_sfx("boom")
	await _hitstop(0.08)
	_fade_out(lines)
	_cam_home()
	_clip(h, "rifle_fire%d" % tilt, 3, 6, 0.30)
	var dmg: int = int((ab["power"] + d["mag"]) * randf_range(0.9, 1.15)) - e["def"] / 2
	await _damage_enemy(e, maxi(dmg, 1))
	await _lower_weapon(h, "rifle_aim", tilt, "rifle_off", 0.32)
	await _sprint(h, h["home"], 0.22)

## Rakete: steiler Start aus dem Schulterkasten, dann Sturz ins Ziel.
func _launch_rocket(from: Vector2, to: Vector2) -> void:
	var r := _prop("rocket", from, 20.0, 6)
	var smoke := _trail_of(r, "smoke_07", Color(0.80, 0.78, 0.86, 0.5), 0.13, 1.3, false)
	_trail_of(r, "flame_02", Color(1.0, 0.6, 0.2, 0.8), 0.16, 0.18)
	var ctrl := from + Vector2(randf_range(-90, -10), -randf_range(150, 230))
	var tw := r.create_tween()
	tw.tween_method(func(t: float):
		var u := 1.0 - t
		r.position = u * u * from + 2.0 * u * t * ctrl + t * t * to
		r.rotation = (2.0 * u * (ctrl - from) + 2.0 * t * (to - ctrl)).angle(), 0.0, 1.0, randf_range(0.52, 0.66)) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	_explosion(to, 1.15)
	AudioManager.play_sfx("boom")
	_shake_camera(1.3)
	smoke.emitting = false
	r.self_modulate.a = 0.0
	get_tree().create_timer(1.4).timeout.connect(r.queue_free)

## Raketensalve: hinknien, Kästen klappen über die Schultern, Rohr für Rohr.
func _rocket_all(h: Dictionary, ab: Dictionary) -> void:
	var d: Dictionary = h["data"]
	_say("%s launches %s!" % [d["name"], ab["name"]])
	await _take_position(h)
	AudioManager.play_sfx("gun_deploy")
	await _clip(h, "pod_on", 0, 8, 0.55)
	AudioManager.play_sfx("stomp")
	_step_dust(_feet(h))
	var alive := _alive_enemies()
	for e: Dictionary in alive:
		_crosshair(_core(e))
	AudioManager.play_sfx("lock_on")
	await _wait(0.45)
	_loop(h, "pod_fire", 11.0)
	for i in maxi(alive.size() * 3, 6):
		var e: Dictionary = alive[i % alive.size()]
		var from := _anchor(h) + Vector2(randf_range(-8, 34), randf_range(-8, 8))
		_launch_rocket(from, _core(e) + Vector2(randf_range(-22, 22), randf_range(-10, 34)))
		_spell_light(from, FIRE, 140.0, 0.12, 1.2)
		AudioManager.play_sfx("rocket")
		await _wait(0.09)
	_clip(h, "pod_on", 8, 8, 0.0)
	await _wait(0.62)
	_flash_screen(Color(1.0, 0.7, 0.3, 0.35))
	AudioManager.play_sfx("bigboom")
	_shake_camera(2.2)
	_clip(h, "pod_off", 0, 7, 0.40)
	for e: Dictionary in alive:
		if e["alive"]:
			var dmg: int = int((ab["power"] + d["mag"] * 0.7) * randf_range(0.9, 1.1)) - e["def"] / 2
			await _damage_enemy(e, maxi(dmg, 1))
	await _sprint(h, h["home"], 0.22)

## Funkspruch nach oben: Arm in den Himmel, ein Lichtsignal steigt auf.
func _signal_up(h: Dictionary) -> void:
	AudioManager.play_sfx("servo")
	await _clip(h, "call", 0, 5, 0.34)
	var tip := _anchor(h)
	_glint(tip, CORE.lightened(0.5))
	_mega_beam(tip, tip + Vector2(0, -560), CORE, 13.0, 0.40)
	AudioManager.play_sfx("plasma")
	_clip(h, "call", 6, 8, 0.20)
	await _wait(0.45)

## Nuke: Signal, der Blick geht zum Himmel, der Flugkörper stürzt ins Feld.
func _nuke(h: Dictionary, ab: Dictionary) -> void:
	var d: Dictionary = h["data"]
	_say("%s calls in %s!" % [d["name"], ab["name"]])
	var alive := _alive_enemies()
	if alive.is_empty():
		return
	await _take_position(h)
	await _signal_up(h)
	await _cut_in("rax", ab["name"], "核", Color(1.0, 0.55, 0.22))
	var center := Vector2.ZERO
	for e: Dictionary in alive:
		center += _feet(e) / alive.size()
		_crosshair(_core(e))
	AudioManager.play_sfx("lock_on")
	await _wait(0.4)
	await _nuke_sky_sequence()
	var m := _prop("missile", Vector2(center.x + 190, -150), 16.0, 7)
	m.scale = Vector2(1.25, 1.25)
	m.flip_v = true
	_trail_of(m, "smoke_07", Color(0.6, 0.58, 0.70, 0.6), 0.4, 0.9, false)
	AudioManager.play_sfx("whistle")
	await _throw(m, center + Vector2(0, -30), 0.62, 0.0, true)
	m.queue_free()
	AudioManager.play_sfx("nuke")
	await _impact_frame(Color.WHITE, 0.09)
	_flash_screen(Color(1, 1, 1, 0.95))
	_shockwave(center)
	_shake_camera(3.6)
	_punch_zoom(0.2, center)
	_explosion(center - Vector2(0, 30), 3.4)
	_stamp("滅", center - Vector2(0, 90), Color(1.0, 0.62, 0.26), 210, 0.8)
	# Feuerball: zwei Lichtkuppeln blähen sich über das ganze Feld.
	_flare(center - Vector2(0, 40), Color(1.0, 0.86, 0.55), 7.0, 0.9)
	_flare(center - Vector2(0, 60), Color(1.0, 0.42, 0.14), 10.0, 1.4)
	for e: Dictionary in alive:
		_explosion(_core(e), 1.6)
	_mushroom_cloud(center - Vector2(0, 40), 2.4)
	_ground_crack(center, 300.0, FIRE, 1.6)
	get_tree().create_timer(0.55).timeout.connect(func():
		_shockwave(center + Vector2(30, -50))
		_explosion(center + Vector2(randf_range(-50, 50), randf_range(-60, -20)), 2.0)
		_shake_camera(2.2))
	var haze := ColorRect.new()
	haze.position = Vector2(20, 90)
	haze.size = Vector2(470, 330)
	haze.mouse_filter = Control.MOUSE_FILTER_IGNORE
	haze.material = Fx.heat_haze_material()
	ui_layer.add_child(haze)
	ui_layer.move_child(haze, 3)
	get_tree().create_timer(2.0).timeout.connect(haze.queue_free)
	await _hitstop(0.2)
	_rest(h)
	for e: Dictionary in alive:
		if e["alive"]:
			var dmg: int = int((ab["power"] + d["mag"]) * randf_range(0.95, 1.15)) - e["def"] / 2
			await _damage_enemy(e, maxi(dmg, 1))
	await _sprint(h, h["home"], 0.22)

## Kino-Sequenz vor dem Nuke-Einschlag: eine eigene, NICHT vom Ambiente
## abgedunkelte CanvasLayer (heller Tageshimmel) gleitet von oben herein (=
## der Blick schwenkt hinauf), Wolken ziehen, Vögel flattern; die Bombe saust
## quer durchs Bild; dann gleitet der Himmel wieder hoch (Schwenk zurück).
func _nuke_sky_sequence() -> void:
	var sky := CanvasLayer.new()
	sky.layer = 20  # über Bühne UND UI
	sky.offset = Vector2(0, -720)  # startet oberhalb, aus dem Bild geschoben
	add_child(sky)
	# Nachthimmel: tiefes Blau, zum Horizont hin fahles Violett.
	var grad := TextureRect.new()
	grad.texture = SpriteFactory.gradient(8, 64, Color(0.015, 0.02, 0.07), Color(0.24, 0.13, 0.30))
	grad.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	grad.stretch_mode = TextureRect.STRETCH_SCALE
	grad.size = Vector2(960, 540)
	sky.add_child(grad)
	# Die Unterkante löst sich in Wolken auf, statt hart abzureißen.
	var hem := TextureRect.new()
	hem.texture = SpriteFactory.gradient(8, 64, Color(0.24, 0.13, 0.30), Color(0.24, 0.13, 0.30, 0.0))
	hem.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	hem.stretch_mode = TextureRect.STRETCH_SCALE
	hem.position = Vector2(0, 540)
	hem.size = Vector2(960, 170)
	sky.add_child(hem)
	for i in 70:
		var star := Sprite2D.new()
		star.texture = SpriteFactory.circle(1 + (i % 2), Color(0.85, 0.92, 1.0))
		star.position = Vector2(fmod(i * 137.5, 960.0), fmod(i * 83.7, 400.0))
		star.modulate.a = randf_range(0.15, 0.9)
		sky.add_child(star)
	# Großer Mond mit Hof
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for halo: Array in [[3.4, 0.20], [1.7, 0.35]]:
		var glow := Sprite2D.new()
		glow.texture = SpriteFactory.particle("light_01")
		glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		glow.material = add
		glow.position = Vector2(740, 160)
		glow.scale = Vector2.ONE * float(halo[0])
		glow.modulate = Color(0.50, 0.70, 1.0, halo[1])
		sky.add_child(glow)
	var moon := Sprite2D.new()
	moon.texture = SpriteFactory.circle(60, Color(0.84, 0.90, 1.0))
	moon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	moon.position = Vector2(740, 160)
	sky.add_child(moon)
	# Wolkenbänke, vom Mond gestreift, ziehen träge nach rechts.
	for k in 14:
		var puff := Sprite2D.new()
		puff.texture = SpriteFactory.particle("smoke_07" if k % 2 == 0 else "smoke_04")
		puff.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		puff.position = Vector2(fmod(k * 173.0, 1000.0) - 20.0, 330.0 + (k % 5) * 52.0)
		puff.scale = Vector2(1.5 + (k % 3) * 0.4, 0.62)
		puff.modulate = Color(0.30, 0.34, 0.56, 0.42) if k % 5 < 2 else Color(0.10, 0.09, 0.20, 0.75)
		sky.add_child(puff)
		puff.create_tween().tween_property(puff, "position:x", puff.position.x + 40.0 + (k % 4) * 18.0, 7.0)
	# Schwenk hinauf: der Himmel gleitet von oben ins Bild.
	var tin := create_tween()
	tin.tween_property(sky, "offset", Vector2.ZERO, 0.7) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tin.finished
	await get_tree().create_timer(0.5).timeout
	# Der Marschflugkörper zieht quer über den Mond, Nase in Flugrichtung.
	var wb := Sprite2D.new()
	wb.texture = Figures.picture("fx", "missile", 0)
	wb.scale = Vector2(1.6, 1.6)
	wb.position = Vector2(1120.0, 60.0)
	wb.rotation = (Vector2(-190.0, 480.0) - wb.position).angle()
	wb.flip_v = true
	sky.add_child(wb)
	var flick := wb.create_tween().set_loops()
	for i in 4:
		flick.tween_interval(0.06)
		flick.tween_callback(func(): wb.texture = Figures.picture("fx", "missile", i))
	var trail := CPUParticles2D.new()
	trail.amount = 70
	trail.lifetime = 1.2
	trail.local_coords = false
	trail.spread = 20.0
	trail.gravity = Vector2(0, 6)
	trail.initial_velocity_min = 0.0
	trail.initial_velocity_max = 10.0
	trail.scale_amount_min = 0.18
	trail.scale_amount_max = 0.42
	trail.color = Color(0.72, 0.70, 0.86, 0.6)
	trail.texture = SpriteFactory.particle("smoke_07")
	trail.position = Vector2(-70, 0)
	trail.show_behind_parent = true
	wb.add_child(trail)
	AudioManager.play_sfx("rocket")
	var fly := create_tween()
	fly.tween_property(wb, "position", Vector2(-190.0, 480.0), 1.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await fly.finished
	await get_tree().create_timer(0.15).timeout
	wb.queue_free()
	# Schwenk zurück: der Himmel gleitet wieder hoch, das Schlachtfeld erscheint.
	var tout := create_tween()
	tout.tween_property(sky, "offset", Vector2(0, -720), 0.6) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await tout.finished
	sky.queue_free()

## Atompilz: heißer Stamm wächst hoch, glühende Kappe wölbt sich auf,
## Glutpartikel steigen — alles additiv und selbstaufräumend.
## `size` skaliert Höhe, Breite und Partikelmenge.
func _mushroom_cloud(pos: Vector2, size := 1.0) -> void:
	var addm := CanvasItemMaterial.new()
	addm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var stem := Sprite2D.new()
	stem.texture = SpriteFactory.circle(24, Color(1.0, 0.62, 0.25, 0.75))
	stem.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	stem.material = addm
	stem.position = pos
	stem.scale = Vector2(1.2 * size, 0.4)
	add_child(stem)
	var st := create_tween()
	st.tween_property(stem, "scale", Vector2(1.5, 4.8) * size, 0.8) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	st.parallel().tween_property(stem, "position:y", pos.y - 80.0 * size, 0.8)
	st.tween_property(stem, "modulate:a", 0.0, 0.9)
	st.tween_callback(stem.queue_free)
	# Glühende Pilzkappe aus echten Rauch-Puffs (additiv = Feuerschein) ...
	for i in 6:
		var puff := Sprite2D.new()
		puff.texture = SpriteFactory.particle("smoke_04")
		puff.material = addm
		puff.modulate = Color(1.0, lerpf(0.75, 0.45, i / 5.0), 0.2, 0.85)
		puff.position = pos + Vector2(randf_range(-8, 8), -10)
		puff.rotation = randf_range(0.0, TAU)
		puff.scale = Vector2(0.12, 0.12)
		add_child(puff)
		var side := randf_range(-52, 52) * (0.4 + i * 0.15) * size
		var pt := create_tween()
		pt.tween_interval(0.12 + i * 0.05)
		pt.tween_property(puff, "position", pos + Vector2(side, (-152.0 - i * 14.0) * size), 1.1) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		pt.parallel().tween_property(puff, "scale", Vector2.ONE * (0.5 + i * 0.09) * size, 1.1)
		pt.parallel().tween_property(puff, "rotation", puff.rotation + randf_range(-0.8, 0.8), 1.1)
		pt.parallel().tween_property(puff, "modulate:a", 0.0, 1.3)
		pt.tween_callback(puff.queue_free)
	# ... darüber dunkler Nachrauch, der träge weiterzieht
	for i in 4:
		var gray := Sprite2D.new()
		gray.texture = SpriteFactory.particle("smoke_04")
		gray.modulate = Color(0.35, 0.33, 0.33, 0.0)
		gray.position = pos + Vector2(randf_range(-24, 24), (-60.0 - i * 22.0) * size)
		gray.rotation = randf_range(0.0, TAU)
		gray.scale = Vector2(0.25, 0.25) * size
		add_child(gray)
		var gt := create_tween()
		gt.tween_interval(0.5 + i * 0.2)
		gt.tween_property(gray, "modulate:a", 0.5, 0.4)
		gt.parallel().tween_property(gray, "position:y", gray.position.y - 95.0 * size, 2.0) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		gt.parallel().tween_property(gray, "scale", Vector2(0.7, 0.7) * size, 2.0)
		gt.tween_property(gray, "modulate:a", 0.0, 0.8)
		gt.tween_callback(gray.queue_free)
	var emb := CPUParticles2D.new()
	emb.position = pos
	emb.amount = int(40 * size)
	emb.lifetime = 1.2
	emb.one_shot = true
	emb.explosiveness = 0.9
	emb.direction = Vector2(0, -1)
	emb.spread = 55.0
	emb.gravity = Vector2(0, -60)
	emb.initial_velocity_min = 60.0 * size
	emb.initial_velocity_max = 190.0 * size
	emb.color = Color(1.0, 0.55, 0.15, 0.9)
	emb.texture = SpriteFactory.circle(2, Color.WHITE)
	emb.emitting = true
	add_child(emb)
	get_tree().create_timer(2.4).timeout.connect(emb.queue_free)
	_spell_light(pos, Color(1.0, 0.6, 0.2), 420.0 * size, 1.4, 2.0)

## Zielerfassungs-Fadenkreuz: leuchtender Ring + vier Striche, das aufploppt,
## kurz hält und wieder verschwindet.
func _crosshair(pos: Vector2) -> void:
	var ch := Node2D.new()
	ch.position = pos
	ch.z_index = 3
	var col := Color(1.0, 0.12, 0.10)  # kräftiges Rot
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var ring := Line2D.new()
	var pts := PackedVector2Array()
	for k in 25:
		var a := TAU * k / 24.0
		pts.append(Vector2(cos(a), sin(a)) * 27.0)
	ring.points = pts
	ring.width = 2.6
	ring.default_color = col
	ring.material = m
	ch.add_child(ring)
	for dir: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var tick := Line2D.new()
		tick.points = PackedVector2Array([dir * 14.0, dir * 39.0])
		tick.width = 2.6
		tick.default_color = col
		tick.material = m
		ch.add_child(tick)
	add_child(ch)
	ch.scale = Vector2(1.8, 1.8)
	ch.modulate.a = 0.0
	var tw := ch.create_tween()
	tw.tween_property(ch, "modulate:a", 1.0, 0.18)
	tw.parallel().tween_property(ch, "scale", Vector2.ONE, 0.26) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.4)
	tw.tween_property(ch, "modulate:a", 0.0, 0.22)
	tw.tween_callback(ch.queue_free)

## Der Orbitallaser-Strahl: eine leuchtende Säule von oben mit hellem Kern und
## Boden-Glut, die dem Einschlagpunkt folgt. Gibt den beweglichen Strahl zurück.
func _orbital_beam_make(pos: Vector2) -> Node2D:
	var beam := Node2D.new()
	beam.position = pos
	beam.z_index = 2
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var w := 30.0
	var glow := Polygon2D.new()
	glow.polygon = PackedVector2Array([Vector2(-w, -560), Vector2(w, -560),
		Vector2(w * 0.35, 0), Vector2(-w * 0.35, 0)])
	glow.color = Color(0.5, 0.9, 1.0, 0.5)
	glow.material = m
	beam.add_child(glow)
	var core := Polygon2D.new()
	core.polygon = PackedVector2Array([Vector2(-w * 0.4, -560), Vector2(w * 0.4, -560),
		Vector2(w * 0.14, 0), Vector2(-w * 0.14, 0)])
	core.color = Color(1, 1, 1, 0.95)
	core.material = m
	beam.add_child(core)
	var base := Sprite2D.new()
	base.texture = SpriteFactory.circle(20, Color(0.75, 0.97, 1.0))
	base.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	base.scale = Vector2(2.4, 1.0)
	base.material = m
	beam.add_child(base)
	add_child(beam)
	beam.scale = Vector2(0.1, 1.0)
	beam.create_tween().tween_property(beam, "scale", Vector2(1, 1), 0.18) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return beam

## Glühender Spur-Fleck des Orbitallasers: eingebranntes Metall, das weißglühend
## aufsetzt und dann langsam abkühlt (weiß → gelb → orange → tiefrot → dunkel).
## `depth` (Nähe zur Kamera) skaliert Größe und Helligkeit für den Tiefeneindruck.
func _molten_spot(pos: Vector2, depth: float) -> void:
	# Dauerhafte Brandnarbe darunter (kühlt nie ganz zurück, bleibt liegen).
	var scorch := Sprite2D.new()
	scorch.texture = SpriteFactory.particle("scorch_01")
	scorch.position = pos
	scorch.scale = Vector2(0.34, 0.2) * depth
	scorch.modulate = Color(0.06, 0.05, 0.05, 0.0)
	scorch.z_index = -9
	add_child(scorch)
	var sc: Tween = scorch.create_tween()
	sc.tween_property(scorch, "modulate:a", 0.6, 0.3)
	sc.tween_interval(2.6)
	sc.tween_property(scorch, "modulate:a", 0.0, 1.6)
	sc.tween_callback(scorch.queue_free)
	# Das glühende Metall selbst: additiver Fleck, der die Farbstufen durchläuft.
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var glow := Sprite2D.new()
	glow.texture = SpriteFactory.circle(10, Color(1, 1, 1))
	glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	glow.position = pos
	glow.material = m
	glow.z_index = 0
	# Am Boden liegend: horizontal breiter als hoch, mit der Tiefe skaliert.
	glow.scale = Vector2(1.5, 0.8) * depth
	glow.modulate = Color(1.7, 1.55, 1.15)  # weißglühend
	add_child(glow)
	var cool: Tween = glow.create_tween()
	cool.tween_property(glow, "modulate", Color(1.6, 1.15, 0.4), 0.5)   # gelb
	cool.tween_property(glow, "modulate", Color(1.3, 0.6, 0.16), 1.0)   # orange
	cool.tween_property(glow, "modulate", Color(0.85, 0.22, 0.07), 1.4) # tiefrot
	cool.tween_property(glow, "modulate", Color(0.3, 0.06, 0.03, 0.0), 1.5)  # erkaltet
	cool.tween_callback(glow.queue_free)
	# Beim Abkühlen zieht sich das Metall leicht zusammen.
	var sh: Tween = glow.create_tween()
	sh.tween_property(glow, "scale", Vector2(1.0, 0.55) * depth, 4.4).set_trans(Tween.TRANS_SINE)

## Ein Schritt des Orbitallaser-Sweeps: bewegt den Strahl entlang der liegenden
## Acht, zieht eine dichte glühende Metallspur und erfasst passierte Gegner
## (Funken + Licht; der Schaden folgt gesammelt am Ende). Über die Bahntiefe
## werden Strahlbreite und Spur skaliert, damit ein Vorne/Hinten-Eindruck entsteht.
func _orbital_step(t: float, beam: Node2D, cx: float, cy: float, aa: float, bb: float,
		rot: float, alive: Array, hit: Dictionary, state: Dictionary) -> void:
	if not is_instance_valid(beam):
		return
	var ang := t * TAU
	# Liegende Acht (Lemniskate): lx = sin, ly = sin·cos — dann um rot gekippt,
	# damit die Bahn schräg verläuft (wirkt wie „nach hinten und vorne fahren").
	var lx := aa * sin(ang)
	var ly := bb * sin(ang) * cos(ang)
	var p := Vector2(cx + lx * cos(rot) - ly * sin(rot), cy + lx * sin(rot) + ly * cos(rot))
	beam.position = p
	# Tiefe: weiter oben im Feld = weiter „hinten" = schmaler/kleiner, weiter unten
	# = näher an der Kamera = breiter/größer. Ergibt räumliche Vor-/Zurück-Fahrt.
	var depth := clampf(remap(p.y, cy - bb, cy + bb, 0.62, 1.32), 0.5, 1.5)
	beam.scale = Vector2(depth, 1.0)
	beam.z_index = 2 + int(p.y * 0.05)  # vordere Bahnabschnitte über hintere
	state["n"] += 1
	var n := int(state["n"])
	# Dichte, lückenlose Glutspur — jeder Fleck kühlt einzeln ab (Kopf hell, Schweif rot).
	if n % 4 == 0:
		_molten_spot(p, depth)
	# Anhaltendes Zischen des einbrennenden Metalls.
	if n % 20 == 0:
		AudioManager.play_sfx("sizzle")
	for e in alive:
		var esp: Sprite2D = e["sprite"]
		if e["alive"] and not hit.has(esp) and p.distance_to(esp.position) < 52.0:
			hit[esp] = true
			_burst(esp.position, Color(0.7, 0.97, 1.0), 8, 120)
			_spell_light(esp.position, Color(0.6, 0.9, 1.0), 120.0, 0.3)

## Orbitallaser: Signal, Zielerfassung, dann schreibt der Strahl vom Himmel eine
## liegende Acht aus geschmolzenem Metall in den Boden.
func _ultimate_rax(h: Dictionary) -> void:
	var d: Dictionary = h["data"]
	var s: Sprite2D = h["sprite"]
	_say("%s activates its overload protocol!" % d["name"])
	_pause_bob(h)
	AudioManager.play_sfx("ult_charge")
	await _take_position(h)
	var circle := _seal_circle(_feet(h), 190.0, CORE)
	_aura(h, CORE, 0.8)
	await _wait(0.5)
	await _signal_up(h)
	await _cut_in("rax", "Orbital Laser", "雷", CORE)
	var dim := _dim_world(0.66)
	var alive := _alive_enemies()
	for e: Dictionary in alive:
		_crosshair(_core(e))
	AudioManager.play_sfx("lock_on")
	# Hoch über dem Feld öffnet sich das Zielauge.
	var fr: Dictionary = _enemy_field_rect(alive)
	var eye := _seal_circle(Vector2(fr["cx"], 34), 420.0, CORE, 0.22, 4)
	await _wait(0.85)
	var cx: float = fr["cx"]
	var cy: float = fr["cy"] + 40.0
	var aa: float = maxf(fr["ax"] * 1.35, 135.0)
	var bb: float = maxf(fr["ay"] * 1.2, 84.0)
	var beam := _orbital_beam_make(Vector2(cx, cy))
	AudioManager.play_sfx("beam")
	_impact_frame(Color(0.8, 0.98, 1.0), 0.05)
	_shake_camera(1.8)
	await _wait(0.22)
	var hit := {}
	var state := {"n": 0}
	var sweep := create_tween()
	sweep.tween_method(_orbital_step.bind(beam, cx, cy, aa, bb, deg_to_rad(16.0), alive, hit, state), 0.0, 1.0, 2.4).set_trans(Tween.TRANS_SINE)
	await sweep.finished
	_fade_out(beam, 0.2)
	await _wait(0.12)
	await _impact_frame(Color(0.8, 0.98, 1.0), 0.07)
	_stamp("滅", Vector2(cx, cy - 60.0), CORE.lightened(0.3), 200)
	for e: Dictionary in alive:
		_flame_pillar(_feet(e), CORE, 330.0, 0.5)
	_flash_screen(Color(0.6, 0.95, 1.0, 0.6))
	AudioManager.play_sfx("nuke")
	_shockwave(Vector2(cx, cy))
	_shake_camera(3.0)
	await _hitstop(0.16)
	_fade_out(eye)
	_fade_out(circle)
	_rest(h)
	for e: Dictionary in alive:
		if e["alive"]:
			var dmg: int = int((d["mag"] * 2.5 + 40) * randf_range(0.95, 1.1)) - e["def"] / 2
			await _damage_enemy(e, maxi(dmg, 1))
	_undim(dim)
	await _sprint(h, h["home"], 0.22)
	h["bob"] = _idle_bob(s, 2.0)

## Plasmalanze: eine Naginata aus Licht formt sich in der Hand, Ausholen, Schritt,
## Wurf — sie nagelt das Ziel fest und entlädt sich.
func _plasma_lance(h: Dictionary, ab: Dictionary, e: Dictionary) -> void:
	var d: Dictionary = h["data"]
	var col := Color(0.74, 0.50, 1.0)
	_say("%s hurls the %s!" % [d["name"], ab["name"]])
	await _take_position(h, -44.0)
	AudioManager.play_sfx("plasma")
	_gather((h["sprite"] as Sprite2D).position + Vector2(-14, -34), col, 0.35, 16, 110.0)
	await _clip(h, "spear_on", 0, 7, 0.46)
	_spell_light(_anchor(h), col, 220.0, 0.8, 1.3)
	var lines := _focus_lines(_core(e), Color(col, 0.6), 1)
	_cam_to((h["sprite"] as Sprite2D).position + Vector2(0, -36), 1.34, 0.25)
	await _clip(h, "spear_throw", 0, 4, 0.26)
	await _wait(0.10)
	_cam_to(_core(e), 1.24, 0.22)
	_clip(h, "spear_throw", 5, 9, 0.16)
	await _wait(0.05)
	var target := _core(e)
	var from := (h["sprite"] as Sprite2D).position + Vector2(-60, -44)
	var spear := _prop("spear", from, 18.0, 6)
	spear.rotation = (target - from).angle()
	spear.flip_v = true
	_trail_of(spear, "light_01", Color(col, 0.6), 0.32, 0.22)
	AudioManager.play_sfx("spear_throw")
	await _throw(spear, target, 0.13)
	await _impact_frame(Color(0.88, 0.78, 1.0))
	_stamp("雷", target + Vector2(0, -44), col.lightened(0.25), 140)
	AudioManager.play_sfx("bolt")
	AudioManager.play_sfx("boom")
	_shake_camera(2.0)
	_spark_fan(target, (target - from).normalized(), col.lightened(0.4), 26, 520.0)
	# Der Speer steckt; Blitze zucken aus ihm, dann birst er.
	for i in 5:
		_bolt(target + Vector2(randf_range(-70, 70), -230), target + Vector2(randf_range(-20, 20), randf_range(-10, 40)), col)
		_shake(e["sprite"])
		await _wait(0.07)
	spear.queue_free()
	_impact_ring(target, Color(col, 0.9))
	_explosion(target, 1.4)
	_ground_crack(_feet(e), 130.0, col)
	await _hitstop(0.11)
	_fade_out(lines)
	_cam_home()
	var dmg: int = int((ab["power"] + d["mag"]) * randf_range(0.9, 1.15)) - e["def"] / 2
	await _damage_enemy(e, maxi(dmg, 1), true)
	await _clip(h, "spear_throw", 9, 11, 0.14)
	await _sprint(h, h["home"], 0.22)

## Gezackter Blitz, der zweimal aufflackert.
func _bolt(from: Vector2, to: Vector2, color: Color, width := 7.0) -> void:
	for k in 2:
		var l := Line2D.new()
		l.width = width if k == 0 else width * 0.4
		l.default_color = color if k == 0 else Color.WHITE
		l.material = _additive()
		l.z_index = 6 + k
		var n := 9
		for i in n + 1:
			var p := from.lerp(to, i / float(n))
			l.add_point(p + (Vector2(randf_range(-16, 16), randf_range(-8, 8)) if i > 0 and i < n else Vector2.ZERO))
		add_child(l)
		var tw := l.create_tween()
		tw.tween_interval(0.04)
		tw.tween_property(l, "modulate:a", 0.2, 0.03)
		tw.tween_property(l, "modulate:a", 1.0, 0.02)
		tw.tween_property(l, "modulate:a", 0.0, 0.10)
		tw.tween_callback(l.queue_free)

## Reparatur: Handflächen auf, ein Schwarm Naniten baut den Schaden zurück.
func _repair_ally(h: Dictionary, ab: Dictionary, target: Dictionary) -> void:
	var d: Dictionary = h["data"]
	var td: Dictionary = target["data"]
	var ts: Sprite2D = target["sprite"]
	_say("%s runs %s on %s." % [d["name"], ab["name"], td["name"]])
	if target != h:
		_face(h, ts.position.x <= (h["sprite"] as Sprite2D).position.x)
	await _clip(h, "mend", 0, 5, 0.34)
	AudioManager.play_sfx("servo")
	var from := _anchor(h)
	_clip(h, "mend", 6, 8, 0.4)
	var ring := _seal_circle(_feet(target), 160.0, CORE)
	for i in 26:
		var n := Sprite2D.new()
		n.texture = SpriteFactory.circle(2, Color(0.6, 0.97, 1.0))
		n.material = _additive()
		n.position = from
		n.z_index = 5
		add_child(n)
		var goal := ts.position + Vector2(randf_range(-24, 24), randf_range(-44, 46))
		var tw := n.create_tween()
		tw.tween_interval(i * 0.018)
		tw.tween_method(func(t: float): n.position = from.lerp(goal, t) + Vector2(0, -sin(t * PI) * randf_range(30, 34) + sin(t * 20.0 + i) * 5.0), 0.0, 1.0, 0.36)
		tw.tween_interval(0.25)
		tw.tween_property(n, "modulate:a", 0.0, 0.2)
		tw.tween_callback(n.queue_free)
	await _wait(0.55)
	AudioManager.play_sfx("repair")
	_aura(target, CORE, 0.5)
	for i in 3:
		_spark_fan(ts.position + Vector2(randf_range(-20, 20), randf_range(-30, 30)), Vector2(randf_range(-1, 1), -1), FIRE, 6, 200.0)
	var amount := int(ab["power"] + d["mag"] * 0.5)
	td["hp"] = mini(td["hp"] + amount, td["max_hp"])
	_float_text(ts.position, "+%d" % amount, Color(0.5, 0.9, 1.0))
	_refresh_party()
	await _wait(0.5)
	_fade_out(ring)
	_face(h, true)
	_rest(h)
	await _wait(0.2)
