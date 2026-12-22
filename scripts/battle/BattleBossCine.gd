class_name BattleBossCine
extends BattleUi
## Boss-Inszenierung: Auftritt und Reveal, Wut-Phase, Phasenwechsel der Stille,
## dramatischer Boss-Tod.
## Teil der Battle-Vererbungskette (siehe CLAUDE.md):
## BattleBase > BattleFx > BattleAnime > BattleStage > BattleUi > BattleBossCine >
## BattleDamage > BattleHeroActions > BattleRaxActions > BattleSummons >
## BattleEnemyActions > Battle

## Schriftzeichen je Thema: Auftritt (Dämon, Fuchs, Oni, Spinne) und Wut.
const BOSS_SIGN := {"toxic": "鬼", "gold": "狐", "hate": "憎", "void": "蜘"}
const RAGE_SIGN := {"toxic": "怒", "gold": "欲", "hate": "怒", "void": "無"}

## Gebrüll: Luft holen, Kopf in den Nacken, Schrei mit Druckwellen, zurück.
func _boss_roar(e: Dictionary, color: Color) -> void:
	await _clip(e, "roar", 0, 4, 0.40)
	AudioManager.play_sfx("roar")
	_shake_camera(2.4)
	var lines := _focus_lines((e["sprite"] as Sprite2D).position + Vector2(0, -50), color)
	for i in 3:
		_shockring((e["sprite"] as Sprite2D).position + Vector2(0, -40), i * 0.10)
	await _clip(e, "roar", 4, 7, 0.36)
	await _wait(0.34)
	_fade_out(lines)
	await _clip(e, "roar", 7, 9, 0.20)
	_rest(e)

## Phasenwechsel von „Die Stille" (statt Wut): die Leere verdichtet sich, das
## Licht wird fahler, die Augen erlöschen zu kaltem Weiß. Der Angriff steigt.
func _boss4_phase(e: Dictionary) -> void:
	AudioManager.play_sfx("ult_charge")
	_say("%s simply stops being — the void around it devours the light." % e["name"])
	await _cut_in(e["id"], "Nothing remains", RAGE_SIGN["void"], Color(0.70, 0.66, 1.0), true)
	_boss_roar(e, Color(0.80, 0.80, 1.0, 0.5))
	var es: Sprite2D = e["sprite"]
	_flash_screen(Color(0.85, 0.88, 0.96, 0.4))
	_shake_camera(1.8)
	var tint := Color(0.55, 0.60, 0.72)
	e["tint"] = tint
	es.set_meta("tint", tint)
	var tw := create_tween()
	tw.tween_property(es, "modulate", Color(1.7, 1.8, 2.0), 0.25)
	tw.tween_property(es, "modulate", tint, 0.55)
	if es.has_meta("eyes") and is_instance_valid(es.get_meta("eyes")):
		var ey: Sprite2D = es.get_meta("eyes")
		var et := create_tween()
		et.tween_property(ey, "modulate", Color(1.3, 0.7, 2.2, 1.0), 0.3)  # Augen lodern violett auf
		et.parallel().tween_property(ey, "scale", Vector2(2.6, 1.0), 0.3)
	# Splitter saugen einwärts — die Leere zieht sich enger um die Gestalt.
	var vmat := CanvasItemMaterial.new()
	vmat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for i in 18:
		var sh := Sprite2D.new()
		sh.texture = SpriteFactory.particle("spark_04")
		sh.material = vmat
		sh.modulate = Color(0.68, 0.73, 0.85)
		sh.scale = Vector2(0.4, 0.4)
		var ang := randf() * TAU
		sh.position = es.position + Vector2(cos(ang), sin(ang)) * randf_range(120.0, 240.0)
		sh.z_index = 6
		add_child(sh)
		var cv := sh.create_tween()
		cv.tween_interval(randf_range(0.0, 0.3))
		cv.tween_property(sh, "position", es.position + Vector2(0, -40), 0.5) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		cv.parallel().tween_property(sh, "scale", Vector2(0.05, 0.05), 0.5)
		cv.tween_callback(sh.queue_free)
	await get_tree().create_timer(1.1).timeout
	# Aus dem Grau lösen sich zwei Schemen und stellen sich vor die Stille.
	_say("Two shades peel themselves out of the gray.")
	AudioManager.play_sfx("summon")
	for spot: Vector2 in [Vector2(410, 150), Vector2(420, 322)]:
		var add: Dictionary = _make_enemy("grauschemen", spot)
		enemies.append(add)
		var asp: Sprite2D = add["sprite"]
		asp.position = add["home"] + Vector2(-40, 0)
		asp.modulate.a = 0.0
		var at := create_tween()
		at.tween_property(asp, "position", add["home"], 0.5) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		at.parallel().tween_property(asp, "modulate:a", 1.0, 0.5)
		_burst(spot, Color(0.7, 0.75, 0.85), 10, 110)
		_start_enemy_ticker(add)
	await get_tree().create_timer(0.7).timeout
	for add2 in enemies:
		if not add2["is_boss"] and add2["alive"] and add2.get("bob") == null:
			add2["bob"] = _idle_bob(add2["sprite"], 1.7)

## Wut-Phase des Bosses: Aufschrei, Färbung, mehr Angriff (Farbe je Thema).
func _boss_enrage(e: Dictionary) -> void:
	e["enraged"] = true
	e["atk"] = int(e["atk"] * float(GameState.boss_tuning(e.get("key", "boss"))["rage_atk"]))
	# „Die Stille" wird nicht wütend — die Leere um sie herum vertieft sich nur.
	if boss_def.get("theme", "") == "void":
		await _boss4_phase(e)
		return
	AudioManager.play_sfx("charge")
	_say("%s flies into a rage!" % e["name"])
	var es: Sprite2D = e["sprite"]
	var st := _style()
	_cam_to(es.position + Vector2(30, 0), 1.22, 0.4)
	await _cut_in(e["id"], "Enraged", RAGE_SIGN.get(boss_def.get("theme", "toxic"), "怒"), st["bar"], true)
	_flash_screen(st["flash"])
	var rage_col: Color = st["rage"]
	# Bleibende Wut-Tönung: abgeschwächte Wutfarbe Richtung Weiß.
	var tint: Color = rage_col.lerp(Color.WHITE, 0.6)
	e["tint"] = tint
	es.set_meta("tint", tint)
	var tw := create_tween()
	tw.tween_property(es, "modulate", rage_col, 0.3)
	tw.tween_property(es, "modulate", tint, 0.4)
	# Die Augen-Glut lodert in der Wut dauerhaft heller
	if es.has_meta("eyes") and is_instance_valid(es.get_meta("eyes")):
		var ey: Sprite2D = es.get_meta("eyes")
		var et := create_tween()
		et.tween_property(ey, "modulate:a", 1.0, 0.3)
		et.parallel().tween_property(ey, "scale", Vector2(2.0, 1.0), 0.3)
	_burst(es.position, st["burst"], 22, 190)
	_aura(e, rage_col, 2.4)
	_stamp(RAGE_SIGN.get(boss_def.get("theme", "toxic"), "怒"), es.position + Vector2(150, -70), rage_col, 170, 0.6)
	_ground_crack(_feet(e), 150.0, rage_col)
	await _boss_roar(e, Color(rage_col, 0.6))
	_cam_home()
	# Der Monopolfürst kauft sich in der Not frei: ein Goldschild, das erst
	# abgetragen werden muss.
	if boss_def.get("theme", "") == "gold":
		e["shield"] = int(e["max_hp"] * 0.14)
		_say("%s buys himself a Golden Parachute!" % e["name"])
		AudioManager.play_sfx("coin")
		_burst(es.position, Color(1.0, 0.85, 0.3), 26, 200)
		_refresh_boss_note(e)
		await get_tree().create_timer(1.0).timeout

## Inszenierter Boss-Tod: Impact-Bild, Lichtrisse im Körper, der Boss bricht in
## die Knie, dann zerfällt er zu Glut und Seelenlichtern.
func _boss_death(e: Dictionary) -> void:
	var s: Sprite2D = e["sprite"]
	var st := _style()
	var glow: Color = st["bar"]
	_say("%s collapses!" % e["name"])
	_cam_to(s.position, 1.30, 0.5)
	await _impact_frame(glow.lerp(Color.WHITE, 0.6), 0.09)
	await _hitstop(0.25)
	AudioManager.play_sfx("roar")
	_clip(e, "hit", 0, 3, 0.30)
	# Risse aus Licht, jeder ein Schlag
	for i in 6:
		var at := s.position + Vector2(randf_range(-56, 56), randf_range(-90, 70))
		var along := Vector2.from_angle(randf_range(-1.2, 1.2)) * randf_range(80, 130)
		_cut_line(at - along, at + along, Color(1.0, 0.96, 0.9))
		_spark_fan(at, Vector2.from_angle(randf() * TAU), glow, 9)
		if i % 2:
			_explosion(at)
		AudioManager.play_sfx("boom")
		_shake_camera(1.6)
		await _wait(0.17)
	# Er sinkt in die Knie …
	AudioManager.play_sfx("stomp")
	await _clip(e, "down", 0, 7, 0.75)
	await _wait(0.25)
	# … und das Licht holt ihn.
	_flash_screen(Color(1, 1, 1, 0.85))
	AudioManager.play_sfx("bigboom")
	_shake_camera(2.5)
	_stamp("滅", s.position + Vector2(0, -20), glow.lerp(Color.WHITE, 0.35), 240, 0.7)
	_shockring(s.position, 0.0)
	_burst(s.position, glow, 30, 260)
	_petals(s.position + Vector2(0, 40), glow.lerp(Color.WHITE, 0.25), 40)
	# Seelenlichter steigen auf: die Verschlungenen kommen frei.
	for i in 14:
		var w := Sprite2D.new()
		w.texture = Fx.light_texture()
		w.material = _additive()
		w.modulate = Color(0.75, 0.92, 1.0, 0.0)
		w.scale = Vector2(0.10, 0.16) * randf_range(0.8, 1.6)
		w.position = s.position + Vector2(randf_range(-70, 70), randf_range(-30, 90))
		w.z_index = 7
		add_child(w)
		var up := w.create_tween()
		up.tween_interval(i * 0.06)
		up.tween_property(w, "modulate:a", 0.95, 0.2)
		up.parallel().tween_property(w, "position", w.position + Vector2(randf_range(-60, 60), -randf_range(190, 330)), 1.7).set_trans(Tween.TRANS_SINE)
		up.parallel().tween_property(w, "modulate:a", 0.0, 0.7).set_delay(1.0)
		up.tween_callback(w.queue_free)
	var tw := create_tween()
	tw.tween_property(s, "modulate", Color(2.0, 2.0, 2.0, 0.0), 1.1)
	await tw.finished
	s.visible = false
	_cam_home(0.6)
	if boss_bar_holder != null:
		var bt := boss_bar_holder.create_tween()
		bt.tween_property(boss_bar_holder, "modulate:a", 0.0, 0.5)
	await _wait(0.7)

## Boss-Auftritt: Kino-Balken, Stampfen, Brüllen, Namensbanner, HP-Leiste.
func _boss_entrance() -> void:
	# Kino-Balken gleiten herein
	var bar_top := ColorRect.new()
	bar_top.color = Color.BLACK
	bar_top.size = Vector2(960, 46)
	bar_top.position = Vector2(0, -46)
	ui_layer.add_child(bar_top)
	var bar_bot := ColorRect.new()
	bar_bot.color = Color.BLACK
	bar_bot.size = Vector2(960, 46)
	bar_bot.position = Vector2(0, 540)
	ui_layer.add_child(bar_bot)
	for c in command_panels:
		c.visible = false
	var bars := create_tween().set_parallel(true)
	bars.tween_property(bar_top, "position:y", 0.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	bars.tween_property(bar_bot, "position:y", 494.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var st := _style()
	# Erzähler kündigt an, dann materialisiert sich der Boss themengerecht.
	_say(boss_def["entrance_line"])
	var boss_e := {}
	for e in enemies:
		if e["is_boss"]:
			boss_e = e
	await _boss_reveal(boss_e, boss_def.get("theme", "toxic"))
	boss_e["bob"] = _idle_bob(boss_e["sprite"], 1.9)
	# Wortwechsel: der Boss stellt sich vor, die Helden antworten.
	_say("")
	var band := DialogBand.new()
	ui_layer.add_child(band)
	for line: Array in boss_def.get("intro", []):
		var foe: bool = line[0] == boss_def["name"]
		band.say(line[0], line[1], DialogBand.NAMES.get(line[0], ""), not foe)
		await get_tree().create_timer(2.6).timeout
	band.queue_free()
	# Kampfruf: Gebrüll, dann Augen und Name im schrägen Band.
	_cam_to(Vector2(240, 220), 1.28, 0.5)
	_flash_screen(st["flash"])
	_stamp(BOSS_SIGN.get(boss_def.get("theme", "toxic"), "鬼"), Vector2(430, 190), st["banner"], 190, 0.7)
	await _boss_roar(boss_e, Color(st["banner"], 0.55))
	await _cut_in(boss_e["id"], boss_def["name"], BOSS_SIGN.get(boss_def.get("theme", "toxic"), "鬼"), st["bar"], true)
	_cam_home()
	# Balken raus, Boss-HP-Leiste rein
	var out := create_tween().set_parallel(true)
	out.tween_property(bar_top, "position:y", -46.0, 0.3)
	out.tween_property(bar_bot, "position:y", 540.0, 0.3)
	for c in command_panels:
		c.visible = true
	out.chain().tween_callback(bar_top.queue_free)
	out.chain().tween_callback(bar_bot.queue_free)
	if boss_bar_holder != null:
		var bt := create_tween()
		bt.tween_property(boss_bar_holder, "modulate:a", 1.0, 0.5)

## Themengerechte Material-Werdung des Bosses: der Schlotbaron wälzt sich
## aus einem Schlammloch, der Monopolfürst schwebt im Goldregen herab,
## der Spalter verdichtet sich aus Glut und Schatten.
func _boss_reveal(e: Dictionary, theme: String) -> void:
	var s: Sprite2D = e["sprite"]
	var home: Vector2 = e["home"]
	var tint: Color = s.get_meta("tint", Color.WHITE)
	match theme:
		"gold":
			# Goldregen — dann fährt der Fürst wie mit dem Chef-Aufzug herab.
			var shower := CPUParticles2D.new()
			shower.position = home + Vector2(0, -260)
			shower.amount = 40
			shower.lifetime = 1.2
			shower.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
			shower.emission_rect_extents = Vector2(70, 8)
			shower.direction = Vector2(0, 1)
			shower.spread = 8.0
			shower.gravity = Vector2(0, 320)
			shower.initial_velocity_min = 80.0
			shower.initial_velocity_max = 140.0
			shower.scale_amount_min = 0.5
			shower.scale_amount_max = 1.1
			shower.color = Color(1.0, 0.87, 0.4, 0.9)
			shower.texture = SpriteFactory.circle(2, Color.WHITE)
			add_child(shower)
			AudioManager.play_sfx("coin")
			s.position = home + Vector2(0, -320)
			s.modulate = Color(tint.r, tint.g, tint.b, 0.0)
			var down := create_tween()
			down.tween_property(s, "modulate:a", 1.0, 0.25)
			down.parallel().tween_property(s, "position:y", home.y, 0.9) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			await down.finished
			AudioManager.play_sfx("stomp")
			_shake_camera(2.2)
			_burst(home + Vector2(0, 100), Color(1.0, 0.85, 0.35), 18, 170)
			shower.emitting = false
			var sf := create_tween()
			sf.tween_interval(1.4)
			sf.tween_callback(shower.queue_free)
		"hate":
			# Aus Glut und Schatten: erst ein schwarzer Schemen in einer
			# aufsteigenden Glutsäule, dann flutet die Farbe hinein.
			s.position = home
			s.modulate = Color(0, 0, 0, 0.0)
			AudioManager.play_sfx("screech")
			var col := CPUParticles2D.new()
			col.position = home + Vector2(0, 110)
			col.amount = 50
			col.lifetime = 1.1
			col.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
			col.emission_rect_extents = Vector2(60, 6)
			col.direction = Vector2(0, -1)
			col.spread = 10.0
			col.gravity = Vector2(0, -240)
			col.initial_velocity_min = 90.0
			col.initial_velocity_max = 170.0
			col.scale_amount_min = 0.5
			col.scale_amount_max = 1.2
			col.color = Color(1.0, 0.35, 0.12, 0.9)
			col.texture = SpriteFactory.circle(2, Color.WHITE)
			add_child(col)
			var fade_in := create_tween()
			fade_in.tween_property(s, "modulate:a", 1.0, 0.7)
			await fade_in.finished
			_shockring(home + Vector2(0, -20), 0.0)
			AudioManager.play_sfx("eruption")
			_flash_screen(Color(1.0, 0.2, 0.1, 0.3))
			_shake_camera(1.8)
			var flood := create_tween()
			flood.tween_property(s, "modulate", tint, 0.6)
			col.emitting = false
			await flood.finished
			var cf := create_tween()
			cf.tween_interval(1.2)
			cf.tween_callback(col.queue_free)
		"void":
			# Aus dem Nichts: kein Getöse. Kalte Splitter fallen von überall nach
			# INNEN und verdichten sich zur Gestalt, die weißkalt aufscheint und
			# dann ins fahle Grau verebbt — als würde die Welt selbst erlöschen.
			s.position = home
			s.modulate = Color(1.8, 1.9, 2.1, 0.0)
			AudioManager.play_sfx("ult_charge")
			var vmat := CanvasItemMaterial.new()
			vmat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			for i in 24:
				var sh := Sprite2D.new()
				sh.texture = SpriteFactory.particle("spark_04")
				sh.material = vmat
				sh.modulate = Color(0.70, 0.75, 0.86)
				sh.scale = Vector2(0.45, 0.45)
				var ang := randf() * TAU
				sh.position = home + Vector2(cos(ang), sin(ang)) * randf_range(170.0, 320.0)
				sh.z_index = 6
				add_child(sh)
				var cv := sh.create_tween()
				cv.tween_interval(randf_range(0.0, 0.45))
				cv.tween_property(sh, "position", home + Vector2(0, -30), 0.55) \
					.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
				cv.parallel().tween_property(sh, "scale", Vector2(0.05, 0.05), 0.55)
				cv.tween_callback(sh.queue_free)
			var appear := create_tween()
			appear.tween_interval(0.5)
			appear.tween_property(s, "modulate", Color(1.9, 2.0, 2.2, 1.0), 0.5)
			await appear.finished
			_flash_screen(Color(0.85, 0.88, 0.96, 0.5))
			_shake_camera(1.0)
			var settle := create_tween()
			settle.tween_property(s, "modulate", tint, 0.9)
		_:
			# Aus dem Schlammloch: die Pfütze wächst, der Baron wälzt sich hoch.
			var pool := Sprite2D.new()
			pool.texture = SpriteFactory.circle(40, Color(0.35, 0.65, 0.18, 0.85))
			pool.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			pool.position = home + Vector2(0, 110)
			pool.scale = Vector2(0.2, 0.06)
			pool.z_index = -9
			add_child(pool)
			AudioManager.play_sfx("splat")
			var grow := create_tween()
			grow.tween_property(pool, "scale", Vector2(3.6, 1.0), 0.5) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			await grow.finished
			s.position = home + Vector2(0, 170)
			s.modulate = Color(tint.r, tint.g, tint.b, 0.0)
			AudioManager.play_sfx("wave")
			var rise := create_tween()
			rise.tween_property(s, "modulate:a", 1.0, 0.3)
			rise.parallel().tween_property(s, "position:y", home.y, 1.0) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			# Schlammtropfen perlen vom aufsteigenden Körper ab
			for k in 8:
				var drip := Sprite2D.new()
				drip.texture = SpriteFactory.circle(3, Color(0.45, 0.8, 0.2))
				drip.position = home + Vector2(randf_range(-70, 70), randf_range(-60, 40))
				add_child(drip)
				var dt := create_tween()
				dt.tween_interval(randf_range(0.3, 0.9))
				dt.tween_property(drip, "position:y", drip.position.y + randf_range(60, 130), 0.4) \
					.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				dt.parallel().tween_property(drip, "modulate:a", 0.0, 0.4)
				dt.tween_callback(drip.queue_free)
			await rise.finished
			_burst(home + Vector2(0, 70), Color(0.55, 1.0, 0.3), 14, 120)
			_shake_camera(1.6)
			var pf := create_tween()
			pf.tween_interval(0.8)
			pf.tween_property(pool, "modulate:a", 0.0, 0.8)
			pf.tween_callback(pool.queue_free)
	await get_tree().create_timer(0.3).timeout
