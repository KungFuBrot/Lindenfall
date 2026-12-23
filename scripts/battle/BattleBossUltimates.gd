class_name BattleBossUltimates
extends BattleBossActions
## Die acht Ultimates der Bosse, zwei je Boss.
## Teil der Battle-Vererbungskette (siehe CLAUDE.md).

## Schriftzeichen im Augenband, je Thema für die erste und zweite Ultimate.
const ULT_SIGN := {"toxic": ["煙", "獄"], "gold": ["金", "崩"], "hate": ["壁", "裂"], "void": ["忘", "無"]}

## Jeder Boss hat zwei (idx 0/1). Die zweite trifft härter
## (Faktoren in GameState.BOSS_TUNING).
func _boss_ultimate(e: Dictionary, targets: Array, idx := 0) -> void:
	var st := _style()
	var theme := _theme()
	var ult_name: String = boss_def["ultimate_name"] if idx == 0 \
		else boss_def.get("ultimate2_name", boss_def["ultimate_name"])
	_say("%s unleashes: %s!" % [e["name"], ult_name])
	AudioManager.play_sfx("ult_charge")
	var circle := _seal_circle(_feet(e), 360.0, st["burst"])
	_aura(e, st["burst"], 0.9)
	_cam_to(_core(e), 1.25, 0.6)
	await _clip(e, "roar", 0, 5, 0.55)
	AudioManager.play_sfx("roar")
	_shake_camera(2.0)
	await _wait(0.25)
	await _cut_in(e["id"], ult_name, ULT_SIGN[theme][idx], st["bar"], true)
	_cam_home(0.25)
	var dim := _dim_world(0.62)
	await _clip(e, "special", 2, 6, 0.26)
	_clip(e, "special", 7, 9, 0.16)
	_shockwave(_core(e))
	match theme:
		"gold":
			if idx == 0: await _ult_takeover(targets)
			else: await _ult_crash(targets)
		"hate":
			if idx == 0: await _ult_wall(targets)
			else: await _ult_fault(e, targets)
		"void":
			if idx == 0: await _ult_forgetting(e, targets)
			else: await _ult_oblivion(targets)
		_:
			if idx == 0: await _ult_black_sky(targets)
			else: await _ult_meltdown(targets)
	var ult_mul: Array = GameState.boss_tuning(e.get("key", "boss"))["ult"]
	for t in targets:
		var mul := float(ult_mul[clampi(idx, 0, 1)]) * randf_range(0.95, 1.08)
		_damage_hero(t, maxi(int(e["atk"] * mul) - t["data"]["def"], 1))
	_undim(dim)
	_fade_out(circle)
	await _clip(e, "special", 9, 11, 0.35)
	await _wait(0.55)

## Schwarzer Himmel: im Qualm öffnen sich Augen, dann peitschen Säure und Blitz.
func _ult_black_sky(targets: Array) -> void:
	AudioManager.play_sfx("wave")
	# Zwei Lagen Qualm: hinten von unten giftgrün beleuchtet, vorn fast schwarz.
	var clouds: Array = []
	var dusk := TextureRect.new()
	dusk.texture = SpriteFactory.gradient(8, 64, Color(0.02, 0.03, 0.03, 1.0), Color(0.03, 0.06, 0.02, 0.0))
	dusk.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	dusk.stretch_mode = TextureRect.STRETCH_SCALE
	dusk.position = Vector2(-60, -60)
	dusk.size = Vector2(1080, 400)
	dusk.z_index = 5
	dusk.modulate.a = 0.0
	add_child(dusk)
	dusk.create_tween().tween_property(dusk, "modulate:a", 1.0, 0.8)
	for i in 22:
		var lit := i < 11
		var k := i % 11
		var c := Sprite2D.new()
		c.texture = SpriteFactory.particle("smoke_04" if i % 2 else "smoke_07")
		c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		c.position = Vector2(-160.0 - k * 40.0, (74.0 if lit else 34.0) + (k % 3) * 30.0)
		c.scale = Vector2(1.05, 0.62) if lit else Vector2(1.15, 0.66)
		c.modulate = Color(0.42, 0.72, 0.24, 1.0) if lit else Color(0.24, 0.24, 0.34, 1.0)
		c.z_index = 6
		add_child(c)
		clouds.append(c)
		var roll := c.create_tween()
		roll.tween_property(c, "position:x", 0.0 + k * 96.0, 0.8 + k * 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		c.create_tween().set_loops().tween_property(c, "rotation", TAU * (1.0 if lit else -1.0), 16.0).as_relative()
	await _wait(1.0)
	# Die Fratze des Barons glüht aus den Wolken: Augenschlitze und Zahnreihe.
	var faces := Node2D.new()
	faces.position = Vector2(740, 112)
	faces.scale = Vector2(1.0, 0.05)
	faces.z_index = 7
	var maw := PackedVector2Array()
	for k in 13:
		maw.append(Vector2(-108.0 + k * 18.0, 34.0 + absf(k - 6.0) * -4.6 + (0.0 if k % 2 else 15.0)))
	for k in range(12, -1, -1):
		maw.append(Vector2(-108.0 + k * 18.0, 62.0 + absf(k - 6.0) * -7.4 - (0.0 if k % 2 else 13.0)))
	for shape: PackedVector2Array in [PackedVector2Array([Vector2(-116, -58), Vector2(-30, -22), Vector2(-46, -4), Vector2(-88, -12)]),
			PackedVector2Array([Vector2(116, -58), Vector2(30, -22), Vector2(46, -4), Vector2(88, -12)]), maw]:
		var fire := Polygon2D.new()
		fire.polygon = shape
		fire.color = Color(1.0, 0.50, 0.14)
		faces.add_child(fire)
		var hot := Polygon2D.new()
		var mid := Vector2.ZERO
		for q in shape:
			mid += q / shape.size()
		var inner := PackedVector2Array()
		for q in shape:
			inner.append(mid + (q - mid) * Vector2(0.80, 0.52))
		hot.polygon = inner
		hot.color = Color(1.0, 0.90, 0.55)
		faces.add_child(hot)
		var halo := Sprite2D.new()
		halo.texture = Fx.light_texture()
		halo.material = Fx.additive()
		halo.modulate = Color(1.0, 0.36, 0.10, 0.75)
		halo.position = mid
		halo.scale = Vector2(2.0, 1.1) if shape.size() < 6 else Vector2(3.4, 1.2)
		halo.show_behind_parent = true
		faces.add_child(halo)
	add_child(faces)
	faces.create_tween().tween_property(faces, "scale:y", 1.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_flash_screen(Color(1.0, 0.5, 0.2, 0.30))
	AudioManager.play_sfx("roar")
	_shake_camera(1.8)
	await _wait(0.5)
	for i in 44:
		var x := randf_range(540, 930)
		var l := _cut_line(Vector2(x - 26, 130), Vector2(x, randf_range(250, _heroes_floor(targets) + 16.0)), Color(0.6, 1.0, 0.25), 9.0)
		if i % 3 == 0:
			_burst(l.position + Vector2(26, 240), Color(0.6, 1.0, 0.3), 5, 110)
		if i % 8 == 4:
			var t: Dictionary = targets[(i / 8) % targets.size()]
			_bolt(Vector2(x, 80), _feet(t), Color(0.75, 1.0, 0.45), 10.0)
			_flash_screen(Color(0.7, 1.0, 0.5, 0.30))
			AudioManager.play_sfx("bolt")
			_shake_camera(1.8)
		await _wait(0.028)
	await _impact_frame(Color(0.8, 1.0, 0.55), 0.06)
	_stamp("煙", _heroes_mid(targets), Color(0.65, 1.0, 0.35), 200)
	for t in targets:
		_flame_pillar(_feet(t), Color(0.55, 1.0, 0.25), 260.0, 0.4)
	AudioManager.play_sfx("bigboom")
	_shake_camera(2.6)
	_fade_out(faces, 0.25)
	_fade_out(dusk, 0.8)
	for c: Sprite2D in clouds:
		_fade_out(c, 0.8)
	await _hitstop(0.10)

## Kernschmelze: der Boden reißt auf, brennende Räder rollen die Spalte entlang.
func _ult_meltdown(targets: Array) -> void:
	AudioManager.play_sfx("lock_on")
	for i in 3:
		_flash_screen(Color(1.0, 0.15, 0.05, 0.20))
		_shake_camera(0.6)
		await _wait(0.20)
	var y := _heroes_floor(targets) + 2.0
	var crack := Polygon2D.new()
	crack.polygon = _crack_polygon(820.0)
	crack.color = Color(1.0, 0.45, 0.10)
	crack.material = Fx.additive()
	crack.position = Vector2(90, y)
	crack.scale = Vector2(0.0, 1.6)
	crack.z_index = -2
	add_child(crack)
	AudioManager.play_sfx("eruption")
	crack.create_tween().tween_property(crack, "scale:x", 1.0, 0.40).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_shake_camera(1.8)
	await _wait(0.42)
	for i in 3:
		_fire_wheel(Vector2(120, y - 66 - i * 20), Vector2(1080, y - 66 - i * 34), 0.95)
		AudioManager.play_sfx("fire")
		await _wait(0.26)
	for x: float in [470.0, 590.0, 700.0, 810.0]:
		_flame_pillar(Vector2(x, y), FIRE, 300.0, 0.35)
		_explosion(Vector2(x, y - 14), 1.2)
		AudioManager.play_sfx("boom")
		_shake_camera(1.6)
		await _wait(0.12)
	await _wait(0.12)
	await _impact_frame(Color(1.0, 0.75, 0.4), 0.07)
	_stamp("獄", _heroes_mid(targets), Color(1.0, 0.55, 0.2), 210)
	AudioManager.play_sfx("nuke")
	_flash_screen(Color(1.0, 0.6, 0.2, 0.6))
	_shockwave(Vector2(740, y - 40))
	_shake_camera(3.0)
	_explosion(Vector2(740, y - 40), 2.8)
	_fade_out(crack, 0.9)
	await _hitstop(0.14)

func _fire_wheel(from: Vector2, to: Vector2, dur: float) -> void:
	var w := _prop("wheel", from, 22.0, 6)
	_trail_of(w, "fire_01", Color(1.0, 0.45, 0.15, 0.8), 0.40, 0.5)
	var tw := w.create_tween()
	tw.tween_method(func(t: float): w.position = from.lerp(to, t) - Vector2(0, absf(sin(t * PI * 3.0)) * 46.0), 0.0, 1.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	w.queue_free()

## Feindliche Übernahme: neun Schweife stoßen als Speere aus dem Boden, dann
## stempelt die große Koban das Feld.
func _ult_takeover(targets: Array) -> void:
	var y := _heroes_floor(targets) + 10.0
	for i in 9:
		var t: Dictionary = targets[i % targets.size()]
		var at := _feet(t) + Vector2(randf_range(-34, 34), 8) if i < targets.size() * 2 else Vector2(randf_range(560, 900), y)
		_ground_crack(at, 60.0, Color(1.0, 0.8, 0.3), 0.4)
		var s := _prop_once("tail", at, 0.75, 5 if i % 2 else 1)
		s.rotation = randf_range(-0.28, 0.28)
		AudioManager.play_sfx("katana_swing")
		_burst(at, Color(1.0, 0.85, 0.35), 8, 190)
		_shake_camera(1.1)
		await _wait(0.10)
	await _wait(0.35)
	var c := _heroes_mid(targets)
	var sh := Sprite2D.new()
	sh.texture = Fx.light_texture()
	sh.modulate = Color(0, 0, 0, 0.8)
	sh.position = Vector2(c.x, y - 40)
	sh.scale = Vector2(0.4, 0.1)
	sh.z_index = -2
	add_child(sh)
	sh.create_tween().tween_property(sh, "scale", Vector2(3.2, 0.9), 0.45)
	AudioManager.play_sfx("whistle")
	var coin := _prop("koban_big", Vector2(c.x, -200), 0.0, 8)
	coin.scale = Vector2(1.3, 1.3)
	await _wait(0.30)
	await _throw(coin, Vector2(c.x, y - 128), 0.16)
	await _impact_frame(Color(1.0, 0.92, 0.55), 0.08)
	_stamp("金", c + Vector2(0, -30), Color(1.0, 0.85, 0.35), 220)
	AudioManager.play_sfx("nuke")
	_flash_screen(Color(1.0, 0.95, 0.6, 0.7))
	_shockwave(Vector2(c.x, y - 30))
	_ground_crack(Vector2(c.x, y - 20), 330.0, Color(1.0, 0.8, 0.3), 1.2)
	for i in 14:
		_hail(_prop("koban", coin.position, 20.0, 7), Vector2(c.x + randf_range(-220, 220), y - randf_range(0, 120)))
	_shake_camera(3.2)
	sh.queue_free()
	_fade_out(coin, 0.5)
	await _hitstop(0.15)

## Börsencrash: die Kurve bäumt sich als roter Drache auf und stürzt ab.
func _ult_crash(targets: Array) -> void:
	var hc := _heroes_mid(targets)
	var red := Color(1.0, 0.22, 0.15)
	# Die Kurve wächst Zacke um Zacke quer über das Feld, jeder Handelstag eine
	# Kerze, ein Geisterfuchs läuft auf ihr voraus.
	var pts: Array = [Vector2(250, 300), Vector2(330, 210), Vector2(385, 262), Vector2(470, 168), Vector2(525, 232), Vector2(615, 128), Vector2(665, 190), Vector2(748, 112), hc + Vector2(0, 30)]
	var strokes: Array[Line2D] = []
	for w: Array in [[34.0, Color(red, 0.30)], [15.0, red], [5.0, Color(1.0, 0.90, 0.82)]]:
		var l := Line2D.new()
		l.width = w[0]
		l.default_color = w[1]
		l.joint_mode = Line2D.LINE_JOINT_SHARP
		l.z_index = 6
		if w[0] > 30.0:
			l.material = Fx.additive()
		l.add_point(pts[0])
		add_child(l)
		strokes.append(l)
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var last := i == pts.size() - 2
		if last:
			# Atemholen am Gipfel, dann stürzt der Kurs ins Bodenlose.
			await _wait(0.22)
			AudioManager.play_sfx("whistle")
		else:
			AudioManager.play_sfx("coin_hit")
			_fox(a, b, 0.10, 0.7)
			var bar := ColorRect.new()
			bar.size = Vector2(16, absf(a.y - b.y) + 34.0)
			bar.position = Vector2(b.x - 8.0, minf(a.y, b.y) - 17.0)
			bar.color = Color(1.0, 0.24, 0.16, 0.34) if b.y > a.y else Color(1.0, 0.82, 0.36, 0.34)
			bar.z_index = -1
			add_child(bar)
			_fade_later(bar, 1.0, 0.4)
		for l in strokes:
			l.add_point(a)
		var n := strokes[0].get_point_count() - 1
		var tw := create_tween()
		tw.tween_method(func(t: float):
			for l in strokes:
				l.set_point_position(n, a.lerp(b, t)), 0.0, 1.0, 0.15 if last else 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await tw.finished
		_spark_fan(b, (b - a).normalized(), Color(1.0, 0.5, 0.3), 14 if not last else 26, 340.0)
		_shake_camera(0.6)
	for l in strokes:
		_fade_later(l, 0.7, 0.35)
	await _impact_frame(Color(1.0, 0.7, 0.5), 0.08)
	_stamp("崩", hc + Vector2(0, -20), Color(1.0, 0.35, 0.22), 220)
	AudioManager.play_sfx("nuke")
	_flash_screen(Color(1.0, 0.45, 0.25, 0.6))
	_shockwave(hc)
	_shake_camera(3.2)
	_explosion(hc, 2.4)
	_ground_crack(Vector2(hc.x, _heroes_floor(targets)), 300.0, red, 1.0)
	for i in 16:
		_hail(_prop("koban", hc, 20.0, 7), hc + Vector2(randf_range(-230, 230), randf_range(20, 130)))
	await _hitstop(0.15)

## Mauer des Hasses: eine lebende Wand wächst empor, öffnet die Augen und kippt.
func _ult_wall(targets: Array) -> void:
	var ground := Vector2(540, _heroes_floor(targets) + 12.0)
	AudioManager.play_sfx("stone_rise")
	_ground_crack(ground, 190.0, Color(1.0, 0.35, 0.2), 1.6)
	var holder := Node2D.new()          # Drehpunkt an der unteren Kante
	holder.position = ground
	holder.z_index = 7
	add_child(holder)
	var w := Sprite2D.new()
	w.texture = Figures.picture("fx", "wall", 0)
	var foot := Figures.foot(w.texture)
	w.scale = Vector2(1.35, 1.35)
	w.position = Vector2(0, -foot * 1.35)
	holder.add_child(w)
	holder.scale = Vector2(1.0, 0.02)
	for i in 6:
		_shake_camera(1.2)
		_step_dust(ground + Vector2(randf_range(-90, 90), 0))
		holder.scale.y = lerpf(0.02, 1.0, (i + 1) / 6.0)
		AudioManager.play_sfx("stomp")
		await _wait(0.10)
	AudioManager.play_sfx("roar")
	_shockring(ground + Vector2(0, -170), 0.0)
	for i in 6:
		_curse(ground + Vector2(10, -130), (targets[i % targets.size()]["sprite"] as Sprite2D).position, CURSES[i % CURSES.size()], 0.30, 50)
		await _wait(0.08)
	await _wait(0.25)
	var tip := holder.create_tween()
	tip.tween_property(holder, "rotation", -0.10, 0.18).set_trans(Tween.TRANS_SINE)
	tip.tween_property(holder, "rotation", PI * 0.47, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tip.finished
	await _impact_frame(Color(1.0, 0.8, 0.7), 0.08)
	_stamp("壁", _heroes_mid(targets), Color(1.0, 0.45, 0.3), 210)
	AudioManager.play_sfx("bigboom")
	_flash_screen(Color(1.0, 0.7, 0.6, 0.5))
	_shockwave(ground + Vector2(170, -30))
	_shake_camera(3.2)
	for i in 10:
		_debris(ground + Vector2(randf_range(20, 300), -20))
	_fade_out(holder, 0.35)
	await _hitstop(0.14)

func _debris(from: Vector2) -> void:
	var m := _prop("meteor", from, 14.0, 6)
	m.scale = Vector2.ONE * randf_range(0.25, 0.55)
	m.modulate = Color(0.75, 0.75, 0.9)
	await _throw(m, from + Vector2(randf_range(-160, 160), randf_range(0, 24)), randf_range(0.45, 0.75), randf_range(60, 190))
	_fade_out(m, 0.3)

## Verwerfungslinie: beide Schwerter in den Boden, ein Feuerkreuz teilt das Feld.
func _ult_fault(e: Dictionary, targets: Array) -> void:
	var red := Color(1.0, 0.34, 0.18)
	var y := _heroes_floor(targets) - 4.0
	await _clip(e, "attack", 0, 5, 0.30)
	await _wait(0.12)
	_clip(e, "attack", 6, 8, 0.10)
	AudioManager.play_sfx("stomp")
	_shake_camera(2.4)
	var start := Vector2((e["sprite"] as Sprite2D).position.x + 90.0, y)
	_ground_crack(start, 130.0, red, 1.4)
	var rifts: Array[Polygon2D] = []
	for k in 2:
		var r := Polygon2D.new()
		r.polygon = _crack_polygon(930.0 - start.x)
		r.color = red if k == 0 else Color(0.05, 0.01, 0.03)
		if k == 0:
			r.material = Fx.additive()
		r.position = start
		r.scale = Vector2(0.0, 2.6 if k == 0 else 1.3)
		r.z_index = -2
		add_child(r)
		rifts.append(r)
		r.create_tween().tween_property(r, "scale:x", 1.0, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	AudioManager.play_sfx("eruption")
	for i in 8:
		_flame_pillar(start + Vector2(40 + i * 82.0, 0), red, 170.0 + i * 16.0, 0.30)
		_shake_camera(1.0)
		await _wait(0.06)
	await _wait(0.10)
	var c := _heroes_mid(targets)
	for s in [-1.0, 1.0]:
		_cut_line(c + Vector2(-s * 260, -230), c + Vector2(s * 260, 230), red, 40.0)
		_crescent(c, 270.0, 0.0 if s > 0 else PI, red, 0.4)
		AudioManager.play_sfx("katana_heavy")
		await _wait(0.09)
	await _impact_frame(Color(1.0, 0.65, 0.5), 0.08)
	_stamp("裂", c, Color(1.0, 0.42, 0.25), 220)
	for t in targets:
		_flame_pillar(_feet(t), red, 320.0, 0.5)
		_burst((t["sprite"] as Sprite2D).position, red, 14, 200)
	AudioManager.play_sfx("bigboom")
	_flash_screen(Color(1.0, 0.3, 0.15, 0.55))
	_shockwave(c)
	_shake_camera(3.2)
	for r in rifts:
		_fade_out(r, 0.8)
	await _hitstop(0.15)

## Das große Vergessen: rote Fäden umspinnen die Gruppe, Masken starren aus der
## Leere, dann wird alles Licht in einen Punkt gesogen.
func _ult_forgetting(e: Dictionary, targets: Array) -> void:
	AudioManager.play_sfx("ult_charge")
	_void_ash(2.6)
	var center := _core(e) + Vector2(36, -44)
	var threads: Array[Line2D] = []
	for t in targets:
		var ts: Sprite2D = t["sprite"]
		var was: Color = ts.modulate
		var g := ts.create_tween()
		g.tween_property(ts, "modulate", Color(0.42, 0.42, 0.54), 0.8)
		g.tween_interval(1.4)
		g.tween_property(ts, "modulate", was, 0.6)
		for k in 5:
			var l := Line2D.new()
			l.width = 2.0
			l.default_color = Color(1.0, 0.12, 0.20)
			l.z_index = 6
			var goal := ts.position + Vector2(randf_range(-26, 26), -50 + k * 24)
			l.add_point(center)
			l.add_point(center)
			add_child(l)
			threads.append(l)
			var lt := l.create_tween()
			lt.tween_interval(k * 0.05)
			lt.tween_method(func(q: float): l.set_point_position(1, center.lerp(goal, q)), 0.0, 1.0, 0.22)
		AudioManager.play_sfx("threads")
		await _wait(0.16)
	for i in 5:
		var m := _face_mask(Vector2(560 + i * 86, 96 + (i % 2) * 46))
		_fade_later(m, 1.1, 0.3)
		AudioManager.play_sfx("ghost")
		await _wait(0.08)
	_gather(center, Color(0.8, 0.75, 1.0), 0.7, 44, 460.0)
	var orb := Sprite2D.new()
	orb.texture = SpriteFactory.circle(48, Color(0.02, 0.0, 0.05))
	orb.position = center
	orb.scale = Vector2(0.1, 0.1)
	orb.z_index = 6
	add_child(orb)
	var ring := _seal_circle(center, 260.0, Color(0.70, 0.50, 1.0), 1.0, 7)
	await orb.create_tween().tween_property(orb, "scale", Vector2(3.0, 3.0), 0.85).set_trans(Tween.TRANS_QUAD).finished
	await orb.create_tween().tween_property(orb, "scale", Vector2(0.05, 0.05), 0.12).finished
	orb.queue_free()
	_fade_out(ring, 0.1)
	for l in threads:
		_fade_out(l, 0.15)
	await _impact_frame(Color(0.88, 0.82, 1.0), 0.09)
	var c := _heroes_mid(targets)
	_stamp("忘", c, Color(0.85, 0.80, 1.0), 220)
	AudioManager.play_sfx("bigboom")
	_flash_screen(Color(0.86, 0.84, 1.0, 0.7))
	_shake_camera(3.0)
	_shockwave(center)
	for t in targets:
		_spark_fan((t["sprite"] as Sprite2D).position, Vector2(1, -0.2), Color(0.85, 0.8, 1.0), 16, 380.0)
	await _hitstop(0.15)

func _face_mask(pos: Vector2) -> Sprite2D:
	var m := Sprite2D.new()
	m.texture = Figures.picture("face", "boss4", 0)
	m.position = pos
	m.scale = Vector2(0.9, 0.9)
	m.material = Fx.spirit_material(Color(0.62, 0.45, 1.0))
	m.modulate.a = 0.0
	m.z_index = 5
	add_child(m)
	m.create_tween().tween_property(m, "modulate:a", 0.9, 0.2)
	return m

## Oblivion: ein toter Mond öffnet sein Auge, dann wird die Welt abgeschaltet
## wie ein alter Fernseher — und kehrt mit dem Knall zurück.
func _ult_oblivion(targets: Array) -> void:
	AudioManager.play_sfx("ghost")
	var veil := _focus_lines(Vector2(480, 130), Color(0.45, 0.30, 0.80, 0.35), 0, Color(0.01, 0.0, 0.03, 0.95))
	_void_ash(3.4)
	await _wait(0.4)
	AudioManager.play_sfx("ult_charge")
	var moon := Node2D.new()
	moon.position = Vector2(480, 640)
	moon.z_index = -2
	add_child(moon)
	for q: Array in [[86, Color(0.62, 0.45, 1.0, 0.8), true], [70, Color(0.93, 0.90, 1.0), false], [46, Color(0.55, 0.05, 0.14), false], [22, Color(0.02, 0.0, 0.03), false]]:
		var d := Sprite2D.new()
		d.texture = SpriteFactory.circle(q[0], q[1]) if q[2] else Fx.disc_texture(q[0], q[1])
		d.scale = Vector2(2.2, 2.2) if q[2] else Vector2.ONE
		if q[0] < 60:
			d.scale.y = 0.0
			d.create_tween().tween_property(d, "scale:y", 1.0, 0.25).set_delay(1.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		moon.add_child(d)
	await moon.create_tween().tween_property(moon, "position:y", 128.0, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).finished
	await _wait(0.45)
	AudioManager.play_sfx("curse")
	_shake_camera(1.6)
	for t in targets:
		_mega_beam(moon.position, _feet(t), Color(0.72, 0.52, 1.0), 20.0, 0.16)
		AudioManager.play_sfx("bolt")
		_ground_crack(_feet(t), 110.0, Color(0.70, 0.50, 1.0), 0.8)
		_prop_once("hand", _feet(t) + Vector2(24, 6), 1.0, 4)
		_shake_camera(1.4)
		await _wait(0.24)
	await _wait(0.2)
	# Abschalten: das Bild kollabiert zur Linie, zum Punkt, zu nichts.
	var off := CanvasLayer.new()
	off.layer = 25
	add_child(off)
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.size = Vector2(960, 540)
	off.add_child(black)
	var white := ColorRect.new()
	white.color = Color(0.96, 0.95, 1.0)
	white.size = Vector2(960, 540)
	white.pivot_offset = Vector2(480, 270)
	off.add_child(white)
	AudioManager.play_sfx("charge")
	var tv := create_tween()
	tv.tween_property(white, "scale:y", 0.004, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tv.tween_interval(0.12)
	tv.tween_property(white, "scale:x", 0.002, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tv.finished
	var mu := _glyph("無", 220, Color(0.92, 0.90, 1.0))
	mu.position = Vector2(370, 128)
	mu.modulate.a = 0.0
	off.add_child(mu)
	await mu.create_tween().tween_property(mu, "modulate:a", 1.0, 0.35).finished
	await _wait(0.45)
	off.queue_free()
	veil.queue_free()
	moon.queue_free()
	AudioManager.play_sfx("nuke")
	await _impact_frame(Color(0.92, 0.88, 1.0), 0.09)
	_flash_screen(Color(1, 1, 1, 0.9))
	var c := _heroes_mid(targets)
	_shockwave(c)
	_shake_camera(3.4)
	for t in targets:
		_burst((t["sprite"] as Sprite2D).position, Color(0.82, 0.80, 1.0), 16, 190)
	await _hitstop(0.12)

## Leiser Ascheregen über dem ganzen Feld (Leere-Ultimates).
func _void_ash(dur: float) -> void:
	var ash := CPUParticles2D.new()
	ash.position = Vector2(480, -20)
	ash.amount = 40
	ash.lifetime = 2.2
	ash.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	ash.emission_rect_extents = Vector2(480, 10)
	ash.direction = Vector2(0, 1)
	ash.spread = 12.0
	ash.gravity = Vector2(0, 26)
	ash.initial_velocity_min = 30.0
	ash.initial_velocity_max = 70.0
	ash.scale_amount_min = 0.5
	ash.scale_amount_max = 1.1
	ash.color = Color(0.72, 0.74, 0.80, 0.7)
	ash.texture = SpriteFactory.circle(2, Color.WHITE)
	ash.z_index = 6
	ash.emitting = true
	add_child(ash)
	var tw := ash.create_tween()
	tw.tween_callback(ash.set_emitting.bind(false)).set_delay(dur)
	tw.tween_callback(ash.queue_free).set_delay(2.4)

## Gezackter Bodenriss-Streifen (Polygonpunkte), Ursprung links bei x=0 —
## Grundform für die Riss-Ultimates (Kernschmelze, Verwerfungslinie).
func _crack_polygon(length: float) -> PackedVector2Array:
	var n := maxi(int(length / 50.0), 4)
	var step := length / n
	var top := PackedVector2Array()
	for i in n + 1:
		top.append(Vector2(i * step,
			randf_range(-7.0, -2.0) if i % 2 == 0 else randf_range(2.0, 7.0)))
	var poly := PackedVector2Array(top)
	for i in range(n, -1, -1):
		poly.append(Vector2(i * step, top[i].y + randf_range(6.0, 10.0)))
	return poly
