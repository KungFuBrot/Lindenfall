class_name BattleBossActions
extends BattleEnemyActions
## Angriffe der Bosse: gewöhnlicher Angriff, Aufladen, angekündigter
## Flächenangriff, Signaturzüge. Wann ein Boss was tut, steht in Battle._boss_plan.
## Teil der Battle-Vererbungskette (siehe CLAUDE.md).

## ---------- Gewöhnlicher Angriff ----------

func _boss_attack(e: Dictionary, target: Dictionary) -> void:
	var at: Vector2 = (target["sprite"] as Sprite2D).position
	var dmg := maxi(int(e["atk"] * randf_range(0.85, 1.15)) - target["data"]["def"], 1)
	match _theme():
		"gold":
			# Fächerhieb: eine goldene Sichel, in ihr jagen drei Fuchsgeister.
			await _clip(e, "attack", 0, 5, 0.40)
			await _wait(0.10)
			_clip(e, "attack", 6, 8, 0.12)
			AudioManager.play_sfx("katana_swing")
			var gold := Color(1.0, 0.80, 0.30)
			var from := _core(e) + Vector2(90, -30)
			var c := _crescent(from, 120.0, 0.0, gold, 0.5)
			c.create_tween().tween_property(c, "position", at, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			for i in 3:
				_fox(from + Vector2(0, -30 + i * 30), at + Vector2(0, -16 + i * 16), 0.24 + i * 0.05)
			await _wait(0.26)
			AudioManager.play_sfx("katana_cut")
			_cut_line(at + Vector2(-60, 40), at + Vector2(60, -40), gold, 15.0)
			_spark_fan(at, Vector2(1, -0.3), gold, 18)
			_shake_camera(1.4)
			await _hitstop(0.07)
			_damage_hero(target, dmg)
			await _clip(e, "attack", 9, 11, 0.25)
		"hate":
			# Zwillingsklingen: heran, beide Schwerter kreuzen sich im Ziel.
			await _clip(e, "attack", 0, 3, 0.24)
			await _approach(e, _before(e, target))
			await _clip(e, "attack", 4, 5, 0.12)
			await _wait(0.08)
			_clip(e, "attack", 6, 8, 0.12)
			AudioManager.play_sfx("claw")
			var red := Color(1.0, 0.38, 0.22)
			_cut_line(at + Vector2(-76, -70), at + Vector2(70, 62), red, 18.0)
			_cut_line(at + Vector2(70, -74), at + Vector2(-70, 60), red, 18.0)
			_spark_fan(at, Vector2(1, 0.2), Color(1.0, 0.6, 0.4), 20)
			_shake_camera(1.9)
			await _hitstop(0.09)
			_damage_hero(target, dmg)
			await _wait(0.2)
			await _clip(e, "attack", 9, 11, 0.16)
			await _retreat(e)
		"void":
			if randf() < 0.5:
				await _clip(e, "special", 0, 6, 0.42)
				await _void_grasp(e, target)
			else:
				# Die Vorderbeine stoßen wie Speere herab.
				await _clip(e, "attack", 0, 3, 0.24)
				await _approach(e, _before(e, target, 16.0))
				await _clip(e, "attack", 4, 5, 0.14)
				await _wait(0.10)
				_clip(e, "attack", 6, 8, 0.10)
				AudioManager.play_sfx("katana_cut")
				for s in [-1.0, 1.0]:
					_cut_line(at + Vector2(s * 22 - 40, -120), at + Vector2(s * 12, 46), Color(0.78, 0.60, 1.0), 15.0)
				_ground_crack(_feet(target), 110.0, Color(0.6, 0.4, 1.0))
				_shake_camera(1.6)
				await _hitstop(0.08)
				_damage_hero(target, dmg)
				await _wait(0.18)
				await _clip(e, "attack", 9, 11, 0.16)
				await _retreat(e)
		_:
			# Faustschlag des Ofen-Oni: jeder Schritt bebt, die Faust glüht.
			await _clip(e, "attack", 0, 3, 0.26)
			await _approach(e, _before(e, target))
			await _clip(e, "attack", 4, 5, 0.14)
			await _wait(0.10)
			_clip(e, "attack", 6, 8, 0.12)
			await _wait(0.03)
			AudioManager.play_sfx("hit_heavy")
			_explosion(at + Vector2(-6, 14), 1.0)
			_ground_crack(_feet(target), 150.0, Color(1.0, 0.55, 0.2))
			_shake_camera(2.2)
			await _hitstop(0.10)
			_damage_hero(target, dmg)
			await _wait(0.2)
			await _clip(e, "attack", 9, 11, 0.18)
			await _retreat(e)

func _fox(from: Vector2, to: Vector2, dur: float, size := 0.8) -> void:
	var f := _prop("fox", from, 16.0, 6)
	f.scale = Vector2(size, size)
	_trail_of(f, "light_01", Color(1.0, 0.75, 0.25, 0.4), 0.22, 0.25)
	await _throw(f, to, dur, randf_range(-26, 26), true)
	_burst(to, Color(1.0, 0.85, 0.4), 10, 170)
	f.queue_free()

## Knochenhände brechen unter dem Ziel hervor und schließen sich.
func _void_grasp(e: Dictionary, target: Dictionary) -> void:
	var ts: Sprite2D = target["sprite"]
	AudioManager.play_sfx("bones")
	_ground_crack(_feet(target), 130.0, Color(0.60, 0.38, 1.0), 1.2)
	for i in 4:
		_prop_once("hand", _feet(target) + Vector2(-48 + i * 32, 4 + (i % 2) * 10), 1.2, 4 if i % 2 == 0 else -1)
	await _wait(0.52)
	_clip(e, "special", 7, 9, 0.18)
	AudioManager.play_sfx("hit_heavy")
	_burst(ts.position, Color(0.78, 0.70, 1.0), 14, 150)
	_shake_camera(1.3)
	_damage_hero(target, maxi(int(e["atk"] * randf_range(0.9, 1.15)) - target["data"]["def"], 1))
	await _wait(0.30)
	await _clip(e, "special", 9, 11, 0.25)

## ---------- Angekündigter Flächenangriff ----------

## Aufladen: Banner, bleibende Aura und Hinweis unter der Boss-Leiste. Der
## Schlag selbst folgt erst in der nächsten Runde.
func _boss_charge(e: Dictionary, kind: String) -> void:
	var st := _style()
	var nm: String = boss_def.get("aoe_name", "Onslaught")
	if kind == "ult1":
		nm = boss_def.get("ultimate_name", nm)
	elif kind == "ult2":
		nm = boss_def.get("ultimate2_name", boss_def.get("ultimate_name", nm))
	e["charge"] = kind
	e["charge_name"] = nm
	_say("%s gathers power for %s — take cover!" % [e["name"], nm])
	AudioManager.play_sfx("ult_charge")
	_clip(e, "roar", 0, 6, 0.55)
	_attack_banner("! %s INCOMING !" % nm.to_upper(), st["banner"])
	_shake_camera(1.2)
	var es: Sprite2D = e["sprite"]
	var aura := Sprite2D.new()
	aura.texture = SpriteFactory.particle("light_01")
	aura.material = Fx.additive(true)
	var ac: Color = st["aura"]
	aura.modulate = Color(ac.r, ac.g, ac.b, 0.0)
	aura.position = es.position
	aura.scale = Vector2(1.5, 1.5) if kind == "aoe" else Vector2(2.1, 2.1)
	aura.z_index = -1
	add_child(aura)
	e["charge_fx"] = aura
	var pulse := aura.create_tween().set_loops()
	pulse.tween_property(aura, "modulate:a", 0.75, 0.4).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(aura, "modulate:a", 0.35, 0.4).set_trans(Tween.TRANS_SINE)
	_refresh_boss_note(e)
	_seal_flash(e, ac)
	await _wait(0.75)
	await _clip(e, "roar", 6, 9, 0.30)
	_rest(e)

func _seal_flash(e: Dictionary, color: Color) -> void:
	var c := _seal_circle(_feet(e), 300.0, color)
	_gather(_core(e), color, 0.6, 24, 170.0)
	await _wait(1.0)
	_fade_out(c, 0.4)

func _end_charge_fx(e: Dictionary) -> void:
	var fx: Variant = e.get("charge_fx")
	if fx != null and is_instance_valid(fx):
		(fx as Node).queue_free()
	e["charge_fx"] = null

func _boss_aoe(e: Dictionary, targets: Array) -> void:
	var st := _style()
	var theme := _theme()
	_say("%s winds up — %s!" % [e["name"], boss_def["aoe_name"]])
	var dim := _dim_world(0.45)
	_attack_banner("◆ %s ◆" % String(boss_def["aoe_name"]).to_upper(), st["banner"])
	var circle := _seal_circle(_feet(e), 320.0, st["burst"])
	_aura(e, st["burst"], 0.8)
	AudioManager.play_sfx("roar")
	await _clip(e, "special", 0, 6, 0.75)
	await _wait(0.12)
	_clip(e, "special", 7, 9, 0.18)
	_flash_screen(st["flash"])
	AudioManager.play_sfx("bigboom")
	_shake_camera(2.4)
	_shockwave(_core(e))
	match theme:
		"gold": await _aoe_coin_hail(e, targets)
		"hate": await _aoe_tirade(e, targets)
		"void": await _aoe_grey_veil(targets)
		_: await _aoe_flood(targets)
	# Angekündigter Großangriff: ohne Deckung tut er richtig weh.
	var aoe_mul: float = float(GameState.boss_tuning(e.get("key", "boss"))["aoe"])
	for t in targets:
		var dmg := maxi(int(e["atk"] * aoe_mul * randf_range(0.92, 1.08)) - t["data"]["def"], 1)
		_burst(t["sprite"].position, st["burst"], 8, 110)
		var covered: bool = t.get("defending", false)
		_damage_hero(t, dmg)
		# Die Giftflut des Schlotbarons vergiftet jeden, der nicht in Deckung war.
		if theme == "toxic" and not covered:
			_add_status(t, "poison", 2)
	_undim(dim)
	_fade_out(circle)
	await _clip(e, "special", 9, 11, 0.35)
	await _wait(0.4)

## Giftflut: eine Schlammwoge voller Hände rollt über das Feld.
func _aoe_flood(targets: Array) -> void:
	AudioManager.play_sfx("wave")
	var y := _heroes_floor(targets) + 12.0
	var wave := _wave_wall(Vector2(240, y), Color(0.05, 0.14, 0.05, 0.96), Color(0.62, 1.0, 0.28, 0.96))
	var tw := create_tween()
	tw.tween_property(wave, "scale:y", 0.85, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(wave, "position:x", 1240.0, 0.95).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	for i in 6:
		get_tree().create_timer(0.35 + i * 0.09).timeout.connect(func(): _prop_once("hand", Vector2(470 + i * 70, y + 4), 0.8, 5).modulate = Color(0.55, 1.0, 0.45))
	await _wait(1.02)
	AudioManager.play_sfx("splat")
	for t in targets:
		_splash((t["sprite"] as Sprite2D).position, _feet(t), Color(0.55, 1.0, 0.30))
	_expire(wave, 0.7)

## Brechende Wand aus Schlamm, Wasser oder Haar; bricht nach rechts.
func _wave_wall(pos: Vector2, dark: Color, light: Color) -> Polygon2D:
	var crest := PackedVector2Array()
	for i in 13:
		var a := i / 12.0
		crest.append(Vector2(-120.0 + sin(a * PI) * 58.0 - a * a * 40.0 + a * a * a * 70.0, -a * 250.0))
	for i in range(1, 25):
		var a := i / 24.0
		crest.append(Vector2(-90.0 - a * 460.0, -250.0 * (0.5 + 0.5 * cos(a * PI)) - sin(a * PI * 5.0) * 9.0 * (1.0 - a)))
	var tones := PackedColorArray()
	for p in crest:
		tones.append(dark.lerp(light, pow(clampf(-p.y / 250.0, 0.0, 1.0), 2.0)))
	var wave := Polygon2D.new()
	wave.polygon = crest
	wave.vertex_colors = tones
	wave.material = Fx.water_material()
	wave.position = pos
	wave.scale = Vector2(1.0, 0.03)
	wave.z_index = 5
	add_child(wave)
	var foam := CPUParticles2D.new()
	foam.position = Vector2(-86, -240)
	foam.amount = 44
	foam.lifetime = 0.45
	foam.direction = Vector2(1, -0.3)
	foam.spread = 30.0
	foam.gravity = Vector2(0, 260)
	foam.initial_velocity_min = 120.0
	foam.initial_velocity_max = 280.0
	foam.scale_amount_min = 0.6
	foam.scale_amount_max = 1.8
	foam.color = light.lightened(0.3)
	foam.texture = SpriteFactory.circle(4, Color.WHITE)
	wave.add_child(foam)
	return wave

## Münzhagel: Koban prasseln herab, neun Fuchsgeister jagen hindurch.
func _aoe_coin_hail(e: Dictionary, targets: Array) -> void:
	for i in 26:
		var c := _prop("koban", Vector2(randf_range(520, 900), -40 - randf() * 60), 20.0, 6)
		var to := Vector2(randf_range(590, 900), randf_range(260, _heroes_floor(targets) + 14.0))
		c.scale = Vector2.ONE * randf_range(0.8, 1.5)
		c.create_tween().tween_callback(_hail.bind(c, to)).set_delay(i * 0.035)
		if i % 3 == 0:
			var t: Dictionary = targets[(i / 3) % targets.size()]
			_fox(_core(e) + Vector2(60, -40), (t["sprite"] as Sprite2D).position, 0.45, 0.9)
		await _wait(0.03)
	await _wait(0.5)

func _hail(c: Sprite2D, to: Vector2) -> void:
	await _throw(c, to, 0.32)
	if randf() < 0.4:
		AudioManager.play_sfx("coin_hit")
	_spark_fan(to, Vector2(0, -1), Color(1.0, 0.85, 0.35), 5, 200.0)
	c.queue_free()

## Hasstirade: aus beiden Mündern brechen Schriftzeichen, Welle um Welle.
func _aoe_tirade(e: Dictionary, targets: Array) -> void:
	AudioManager.play_sfx("curse")
	var mouth := _core(e) + Vector2(40, -56)
	for i in 3:
		_shockring(mouth, 0.16 * i)
	for i in 12:
		var t: Dictionary = targets[i % targets.size()]
		_curse(mouth, (t["sprite"] as Sprite2D).position + Vector2(randf_range(-30, 30), randf_range(-34, 30)), CURSES[i % CURSES.size()], 0.32, 60 + (i % 3) * 16)
		await _wait(0.075)
	await _wait(0.38)

## Grauschleier: schwarzes Haar flutet das Feld, Hände greifen daraus.
func _aoe_grey_veil(targets: Array) -> void:
	AudioManager.play_sfx("ghost")
	var y := _heroes_floor(targets) + 12.0
	var wave := _wave_wall(Vector2(240, y), Color(0.03, 0.02, 0.07, 0.98), Color(0.36, 0.32, 0.56, 0.95))
	var tw := create_tween()
	tw.tween_property(wave, "scale:y", 0.8, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(wave, "position:x", 1240.0, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	for t in targets:
		var ts: Sprite2D = t["sprite"]
		var was: Color = ts.modulate
		var g := ts.create_tween()
		g.tween_property(ts, "modulate", Color(0.45, 0.46, 0.56), 0.7)
		g.tween_interval(0.8)
		g.tween_property(ts, "modulate", was, 0.5)
		for k in 2:
			get_tree().create_timer(0.55 + k * 0.12).timeout.connect(func(): _prop_once("hand", _feet(t) + Vector2(-20 + k * 42, 8), 1.0, 4))
	await _wait(1.20)
	AudioManager.play_sfx("bones")
	_expire(wave, 0.8)

## ---------- Signaturzüge ----------

func _sig_open(e: Dictionary, title: String, line: String) -> void:
	_say(line)
	_attack_banner("- %s -" % title.to_upper(), _style()["banner"])
	AudioManager.play_sfx("charge")
	_aura(e, _style()["burst"], 0.45)
	await _clip(e, "special", 0, 6, 0.55)
	await _wait(0.08)
	_clip(e, "special", 7, 9, 0.18)

## Signaturzug je Boss — das, was den Kampf taktisch macht:
##   Schlotbaron   Gift (zehrt jede Runde, bis geheilt wird)
##   Monopolfürst  Steuer (MP-Abzug bei allen, der Fürst heilt sich damit)
##   Der Spalter   abwechselnd Mauer des Hasses und Isolation eines Helden
##   Die Stille    Schweigen (Fähigkeiten eines Helden versiegelt)
func _boss_signature(e: Dictionary, targets: Array) -> void:
	var theme := _theme()
	var st := _style()
	var target: Dictionary = targets[randi() % targets.size()]
	var ts: Sprite2D = target["sprite"]
	var tname: String = target["data"]["name"]
	match theme:
		"gold":
			await _sig_open(e, "Tax Audit", "%s audits your reserves — everyone pays!" % e["name"])
			var drained := 0
			for t in targets:
				var td: Dictionary = t["data"]
				var take := mini(maxi(int(td["max_mp"] * 0.15), 3), td["mp"])
				td["mp"] -= take
				drained += take
				var from: Vector2 = (t["sprite"] as Sprite2D).position
				_float_text(from, "-%d MP" % take, Color(0.55, 0.7, 1.0), 24)
				# Die Abgabe fliegt als Gold zum Fürsten.
				for i in 5:
					_coin_flight(_prop("koban", from + Vector2(randf_range(-16, 16), randf_range(-30, 20)), 22.0, 6), _core(e) + Vector2(30, -30), 0.42 + i * 0.05)
			_refresh_party()
			await _wait(0.6)
			var heal := mini(drained * 2, e["max_hp"] - e["hp"])
			if heal > 0:
				e["hp"] += heal
				_float_text(_core(e) + Vector2(0, -60), "+%d" % heal, Color(1.0, 0.9, 0.4))
				_refresh_boss_bar(e)
		"hate":
			if int(e.get("wall", 0)) <= 0 and int(e.get("sig_alt", 0)) % 2 == 0:
				await _sig_open(e, "Wall of Hate", "%s raises a Wall of Hate — blows glance off it!" % e["name"])
				e["wall"] = 4
				var w := _prop_once("wall", _feet(e) + Vector2(120, 6), 0.9, 1)
				w.scale = Vector2(0.8, 0.05)
				w.create_tween().tween_property(w, "scale:y", 0.8, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				_ground_crack(_feet(e) + Vector2(120, 0), 120.0, st["burst"])
				AudioManager.play_sfx("stomp")
				_shake_camera(1.8)
				_refresh_boss_note(e)
			else:
				await _sig_open(e, "Divide", "%s tears %s away from the others!" % [e["name"], tname])
				_cut_line(Vector2(ts.position.x - 40, 40), Vector2(ts.position.x - 60, 420), Color(1.0, 0.35, 0.2), 22.0)
				_curse(_core(e) + Vector2(40, -50), ts.position, "孤", 0.28, 90)
				AudioManager.play_sfx("curse")
				await _wait(0.28)
				_damage_hero(target, maxi(int(e["atk"] * 0.7) - target["data"]["def"], 1))
				_add_status(target, "isolated", 2)
			e["sig_alt"] = int(e.get("sig_alt", 0)) + 1
		"void":
			await _sig_open(e, "Hush", "%s looks at %s — and the words die away." % [e["name"], tname])
			var from := _core(e) + Vector2(50, -70)
			for k in 5:
				var l := _cut_line(from, ts.position + Vector2(-14 + k * 7, -34 + (k % 2) * 12), Color(1.0, 0.15, 0.22), 3.0, 0.8)
				_fade_later(l, 0.7, 0.2)
			AudioManager.play_sfx("threads")
			await _wait(0.25)
			_stamp("黙", ts.position + Vector2(0, -20), Color(1.0, 0.25, 0.32), 100, 0.5)
			_damage_hero(target, maxi(int(e["atk"] * 0.7) - target["data"]["def"], 1))
			_add_status(target, "silenced", 2)
		_:
			await _sig_open(e, "Corrosive Spit", "%s spits corrosive sludge at %s!" % [e["name"], tname])
			var g := _prop("goo", _core(e) + Vector2(50, -40), 14.0, 6)
			g.scale = Vector2(2.6, 2.6)
			AudioManager.play_sfx("splat")
			await _throw(g, ts.position, 0.34, 90.0, true)
			g.queue_free()
			_splash(ts.position, _feet(target), Color(0.5, 0.95, 0.3))
			_damage_hero(target, maxi(int(e["atk"] * 0.8) - target["data"]["def"], 1))
			_add_status(target, "poison", 2)
	await _wait(0.35)
	await _clip(e, "special", 9, 11, 0.25)
	await _wait(0.3)
