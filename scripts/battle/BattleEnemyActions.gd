class_name BattleEnemyActions
extends BattleSummons
## Angriffe der Monster: Nah- und Fernangriffe, benannte Spezialattacken.
## Ablauf jedes Angriffs: ansetzen (Bild 0-3), herankommen, ausholen (4-5),
## Treffer (6), Nachschwung (7-8), Rückzug (9-11). "special": sammeln 0-6,
## entladen ab Bild 7.
## Teil der Battle-Vererbungskette (siehe CLAUDE.md).

## Gangart der Nahkämpfer.
const GAIT := {"muellgnom": "hop", "zinshund": "rush", "wutgeist": "glide", "schlaeger": "stomp",
	"hohlgaenger": "rush", "grauschemen": "glide", "namenlose": "glide",
	"boss": "stomp", "boss2": "glide", "boss3": "rush", "boss4": "glide"}
## Schriftzeichen der Hetzer: Zorn, Hass, Schmähung, Fluch, Groll.
const CURSES := ["怒", "憎", "罵", "呪", "怨"]

func _heroes_mid(targets: Array) -> Vector2:
	var c := Vector2.ZERO
	for t in targets:
		c += (t["sprite"] as Sprite2D).position / targets.size()
	return c

func _heroes_floor(targets: Array) -> float:
	var y := 0.0
	for t in targets:
		y = maxf(y, _feet(t).y)
	return y

## Standplatz vor einem Helden, Füße auf dessen Höhe.
func _before(e: Dictionary, t: Dictionary, gap := 0.0) -> Vector2:
	var es: Sprite2D = e["sprite"]
	var reach := 150.0 if e["is_boss"] else 104.0
	return Vector2((t["sprite"] as Sprite2D).position.x - reach - gap, _feet(t).y - Figures.foot(es.texture) + 3.0)

## Herankommen: jede Kreatur auf ihre Art.
func _approach(e: Dictionary, to: Vector2) -> void:
	var es: Sprite2D = e["sprite"]
	es.z_index = 2
	var from := es.position
	match GAIT.get(e["id"], "hop"):
		"glide":
			_echo(e, 0.42, _rim_color(), 5)
			await _move(e, to, 0.42, 14.0, Tween.TRANS_SINE)
		"rush":
			_step_dust(_feet(e))
			_echo(e, 0.20, _rim_color(), 5)
			await _move(e, to, 0.20, 10.0, Tween.TRANS_QUAD, Tween.EASE_IN)
		"stomp":
			for i in 3:
				await _move(e, from.lerp(to, (i + 1) / 3.0), 0.17, 16.0, Tween.TRANS_SINE)
				AudioManager.play_sfx("stomp")
				_step_dust(_feet(e))
				_shake_camera(1.1 if e["is_boss"] else 0.6)
		_:
			for i in 2:
				await _move(e, from.lerp(to, (i + 1) / 2.0), 0.18, 40.0, Tween.TRANS_SINE)
				_step_dust(_feet(e))

## Rückzug an den eigenen Platz.
func _retreat(e: Dictionary) -> void:
	var es: Sprite2D = e["sprite"]
	var glide: bool = GAIT.get(e["id"], "hop") == "glide"
	await _move(e, e["home"], 0.38, 10.0 if glide else 54.0, Tween.TRANS_SINE)
	if not glide:
		_step_dust(_feet(e))
	es.z_index = 0
	_rest(e)

## Nahangriff: Waffe heben, heran, ausholen, Treffer, zurück.
func _enemy_melee(e: Dictionary, target: Dictionary) -> void:
	await _clip(e, "attack", 0, 3, 0.20)
	await _approach(e, _before(e, target))
	await _clip(e, "attack", 4, 5, 0.12)
	await _wait(0.06)
	_clip(e, "attack", 6, 8, 0.12)
	await _wait(0.03)
	await _melee_hit(e, target)
	_damage_hero(target, maxi(int(e["atk"] * randf_range(0.85, 1.15)) - target["data"]["def"], 1))
	await _wait(0.16)
	await _clip(e, "attack", 9, 11, 0.12)
	await _retreat(e)

## Trefferbild je Kreatur: Keule staucht, Klinge schneidet, Kralle reißt.
func _melee_hit(e: Dictionary, target: Dictionary) -> void:
	var at: Vector2 = (target["sprite"] as Sprite2D).position
	var col: Color = _palette()["hit"]
	match e["id"]:
		"schlaeger", "muellgnom":
			AudioManager.play_sfx("hit_heavy")
			_impact_ring(at + Vector2(-8, 10), Color(1.0, 0.75, 0.45, 0.9))
			_ground_crack(_feet(target) + Vector2(-10, 0), 92.0, col)
			_spark_fan(at, Vector2(0.4, -1), Color(1.0, 0.8, 0.5), 16)
			_shake_camera(1.8)
			await _hitstop(0.09)
		"hohlgaenger":
			AudioManager.play_sfx("katana_cut")
			_cut_line(at + Vector2(-60, -64), at + Vector2(54, 52), Color(0.72, 0.50, 1.0), 14.0)
			_spark_fan(at, Vector2(0.8, 0.5), Color(0.8, 0.65, 1.0), 14)
			_shake_camera(1.2)
			await _hitstop(0.07)
		"zinshund":
			AudioManager.play_sfx("bite")
			for i in 3:
				_cut_line(at + Vector2(-34, -30 + i * 20), at + Vector2(36, -18 + i * 20), Color(1.0, 0.80, 0.35), 9.0)
			_spark_fan(at, Vector2(1, -0.2), Color(1.0, 0.85, 0.4), 12)
			_shake_camera(1.1)
			await _hitstop(0.06)
		_:
			AudioManager.play_sfx("claw")
			for i in 3:
				_cut_line(at + Vector2(-26 + i * 18, -46), at + Vector2(-6 + i * 18, 40), col, 8.0)
			_spark_fan(at, Vector2(0.6, 0.6), col, 12)
			_shake_camera(1.0)
			await _hitstop(0.06)

## Fernangriff: ausholen, das Geschoss verlässt die Figur im Schlagbild.
func _enemy_ranged(e: Dictionary, target: Dictionary) -> void:
	var to: Vector2 = (target["sprite"] as Sprite2D).position
	var dmg := maxi(int(e["atk"] * randf_range(0.85, 1.15)) - target["data"]["def"], 1)
	await _clip(e, "attack", 0, 5, 0.32)
	await _wait(0.06)
	_clip(e, "attack", 6, 8, 0.14)
	await _wait(0.02)
	await _shoot(e, target, to)
	_damage_hero(target, dmg)
	await _clip(e, "attack", 8, 11, 0.20)

## Mündungspunkt: Anker der Figur, sonst vor der Brust.
func _muzzle_of(e: Dictionary) -> Vector2:
	var a := Figures.anchor(e["id"], e["anim"], e["frame"], "tip")
	return _anchor(e) if a != Vector2.ZERO else _core(e) + Vector2(44, -8)

func _shoot(e: Dictionary, target: Dictionary, to: Vector2) -> void:
	var from := _muzzle_of(e)
	match e["proj"]:
		"sludge":
			AudioManager.play_sfx("splat")
			var g := _prop("goo", from, 14.0, 6)
			g.scale = Vector2(1.5, 1.5)
			_trail_of(g, "light_01", Color(0.5, 1.0, 0.2, 0.5), 0.20, 0.3)
			await _throw(g, to, 0.42, 110.0, true)
			g.queue_free()
			_splash(to, _feet(target), Color(0.55, 1.0, 0.30))
		"smog":
			# Eine Wolke mit Gesicht umschließt den Kopf des Opfers.
			AudioManager.play_sfx("ghost")
			var c := _smoke_ball(from, Color(0.86, 0.80, 1.0, 0.0), 0.25)
			c.create_tween().tween_property(c, "modulate:a", 0.95, 0.15)
			c.create_tween().tween_property(c, "scale", Vector2(0.62, 0.62), 0.5)
			await _throw(c, to + Vector2(0, -16), 0.5, 20.0)
			AudioManager.play_sfx("curse")
			for i in 3:
				_burst(to + Vector2(randf_range(-20, 20), randf_range(-24, 10)), Color(1.0, 0.55, 0.25), 5, 70)
				await _wait(0.08)
			_fade_out(c, 0.45)
		"coin":
			for k in 4:
				AudioManager.play_sfx("charm")
				var c := _prop("koban", from, 22.0, 6)
				_trail_of(c, "light_01", Color(1.0, 0.75, 0.2, 0.5), 0.14, 0.2)
				_coin_flight(c, to + Vector2(randf_range(-18, 18), randf_range(-28, 24)), 0.26)
				await _wait(0.08)
			await _wait(0.20)
		"page":
			# Bescheide fliegen als Fächer, kleben am Ziel und gehen in Flammen auf.
			AudioManager.play_sfx("charm")
			var pages: Array[Sprite2D] = []
			for k in 4:
				var p := _prop("page", from, 16.0, 6)
				pages.append(p)
				_throw(p, to + Vector2(-18 + k * 12, -30 + (k % 2) * 30), 0.34, 30.0 - k * 18.0)
				await _wait(0.05)
			await _wait(0.40)
			AudioManager.play_sfx("fire")
			for p in pages:
				_burst(p.position, Color(1.0, 0.45, 0.25), 6, 90)
				_fade_out(p, 0.12)
			_impact_ring(to, Color(1.0, 0.4, 0.25, 0.8))
		_:
			# Hasswörter: Schriftzeichen aus Glut.
			AudioManager.play_sfx("curse")
			await _curse(from, to, CURSES[randi() % CURSES.size()], 0.30)

func _coin_flight(c: Sprite2D, to: Vector2, dur: float) -> void:
	await _throw(c, to, dur, 44.0)
	AudioManager.play_sfx("coin_hit")
	_spark_fan(to, Vector2(0.6, -0.8), Color(1.0, 0.85, 0.35), 8)
	c.queue_free()

func _smoke_ball(pos: Vector2, color: Color, size: float) -> Sprite2D:
	var c := Sprite2D.new()
	c.texture = SpriteFactory.particle("smoke_04")
	c.position = pos
	c.scale = Vector2(size, size)
	c.modulate = color
	c.z_index = 6
	add_child(c)
	# Fahler Schein dahinter: grauer Qualm allein ginge im Dunkel unter.
	var glow := Sprite2D.new()
	glow.texture = Fx.light_texture()
	glow.material = Fx.additive()
	glow.modulate = Color(0.50, 0.38, 0.90, 0.42)
	glow.scale = Vector2(5.0, 5.0)
	glow.show_behind_parent = true
	c.add_child(glow)
	_trail_of(c, "smoke_07", Color(0.62, 0.56, 0.86, 0.5), 0.22, 0.7, false)
	for s in [-1.0, 1.0]:
		var eye := Sprite2D.new()
		eye.texture = Fx.light_texture()
		eye.modulate = Color(1.0, 0.5, 0.2)
		eye.material = Fx.additive()
		eye.scale = Vector2(0.85, 0.5)
		eye.position = Vector2(s * 60.0, -20.0)
		c.add_child(eye)
	return c

## Schleim zerplatzt und hinterlässt eine Lache.
func _splash(at: Vector2, ground: Vector2, color: Color) -> void:
	AudioManager.play_sfx("splat")
	_burst(at, color, 18, 170)
	_spark_fan(at, Vector2(0.3, -1), color, 10, 220.0)
	var pool := Sprite2D.new()
	pool.texture = SpriteFactory.circle(24, Color(color.r * 0.6, color.g * 0.7, color.b * 0.5, 0.95))
	pool.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pool.position = ground
	pool.scale = Vector2(0.3, 0.1)
	pool.z_index = -2
	add_child(pool)
	var tw := pool.create_tween()
	tw.tween_property(pool, "scale", Vector2(2.2, 0.6), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.9)
	tw.tween_property(pool, "modulate:a", 0.0, 0.6)
	tw.tween_callback(pool.queue_free)

## Ein glühendes Schriftzeichen rast auf das Ziel zu und zerspringt.
func _curse(from: Vector2, to: Vector2, text: String, dur: float, size := 54) -> void:
	var l := Node2D.new()
	l.position = from
	l.z_index = 7
	l.scale = Vector2(0.3, 0.3)
	add_child(l)
	_trail_of(l, "flame_02", Color(1.0, 0.25, 0.12, 0.7), 0.24, 0.3)
	var glyph := _glyph(text, size, Color(1.0, 0.32, 0.20))
	glyph.position = Vector2(-size * 0.5, -size * 0.62)
	l.add_child(glyph)
	l.create_tween().tween_property(l, "scale", Vector2.ONE, dur * 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await _throw(l, to, dur)
	AudioManager.play_sfx("hit")
	_burst(to, Color(1.0, 0.40, 0.25), 14, 170)
	_impact_ring(to, Color(1.0, 0.3, 0.2, 0.8))
	_shake_camera(0.8)
	l.queue_free()

## Signalfarbe einer Monster-Spezialattacke (Banner, Aura, Funken).
func _special_color(kind: String, proj: String) -> Color:
	match kind:
		"frenzy": return Color(1.0, 0.45, 0.30)
		"slam": return Color(0.95, 0.70, 0.35)
		"drain": return Color(0.72, 0.78, 0.90)
		_:
			match proj:
				"sludge": return Color(0.55, 1.0, 0.30)
				"smog": return Color(0.60, 0.75, 0.50)
				"coin": return Color(1.0, 0.85, 0.35)
				"page": return Color(0.95, 0.95, 0.90)
				_: return Color(1.0, 0.40, 0.30)  # hate

## Benannte Spezialattacke (alle 3 Züge): Name, Sammeln mit Aura und Siegel,
## dann die Entladung je nach "kind".
func _enemy_special(e: Dictionary, targets: Array) -> void:
	var sp: Dictionary = e["special"]
	var col := _special_color(sp["kind"], e.get("proj", ""))
	_say("%s unleashes %s!" % [e["name"], sp["name"]])
	_attack_banner("— %s —" % sp["name"], col)
	AudioManager.play_sfx("charge")
	var circle := _seal_circle(_feet(e), 170.0, col)
	_aura(e, col, 0.55)
	_gather(_core(e), col, 0.4, 14, 110.0)
	await _clip(e, "special", 0, 6, 0.55)
	await _wait(0.12)
	match sp["kind"]:
		"barrage": await _special_barrage(e, targets)
		"frenzy": await _special_frenzy(e, targets[randi() % targets.size()])
		"slam": await _special_slam(e, targets)
		"drain": await _special_drain(e, targets[randi() % targets.size()])
	_fade_out(circle)

## Salve: das Geschoss der Kreatur geht auf die ganze Gruppe nieder.
func _special_barrage(e: Dictionary, targets: Array) -> void:
	_clip(e, "special", 7, 9, 0.16)
	_shake_camera(1.0)
	var from := _muzzle_of(e)
	var shots := targets.size() * 3
	AudioManager.play_sfx("charm")
	for k in shots:
		var t: Dictionary = targets[k % targets.size()]
		var to: Vector2 = (t["sprite"] as Sprite2D).position + Vector2(randf_range(-22, 22), randf_range(-26, 26))
		match e.get("proj", ""):
			"coin": _coin_flight(_prop("koban", from, 22.0, 6), to, 0.40)
			"page": _page_drop(from, to)
			"smog": _smog_drop(from, to)
			"hate": _curse(from, to, CURSES[k % CURSES.size()], 0.34, 46)
			_: _goo_drop(from, to, _feet(t))
		await _wait(0.075)
	await _wait(0.42)
	_shake_camera(1.7)
	for t in targets:
		_damage_hero(t, maxi(int(e["atk"] * randf_range(0.65, 0.85)) - t["data"]["def"], 1))
	await _clip(e, "special", 9, 11, 0.25)

func _page_drop(from: Vector2, to: Vector2) -> void:
	var p := _prop("page", from, 18.0, 6)
	await _throw(p, to, 0.40, randf_range(40, 110))
	_burst(to, Color(1.0, 0.5, 0.3), 7, 110)
	p.queue_free()

func _smog_drop(from: Vector2, to: Vector2) -> void:
	var c := _smoke_ball(from, Color(0.86, 0.80, 1.0, 1.0), 0.22)
	c.create_tween().tween_property(c, "scale", Vector2(0.5, 0.5), 0.45)
	await _throw(c, to, 0.42, randf_range(20, 90))
	_burst(to, Color(1.0, 0.55, 0.25), 6, 100)
	_fade_out(c, 0.5)

func _goo_drop(from: Vector2, to: Vector2, ground: Vector2) -> void:
	var g := _prop("goo", from, 14.0, 6)
	g.scale = Vector2(1.3, 1.3)
	await _throw(g, to, 0.40, randf_range(90, 160), true)
	_splash(to, ground, Color(0.55, 1.0, 0.30))
	g.queue_free()

## Raserei: drei Durchgänge, jeder mit eigenem Ausholen und Hieb.
func _special_frenzy(e: Dictionary, target: Dictionary) -> void:
	var es: Sprite2D = e["sprite"]
	var core: Vector2 = (target["sprite"] as Sprite2D).position
	var y := _feet(target).y - Figures.foot(es.texture)
	AudioManager.play_sfx("roar")
	es.z_index = 2
	var lines := _focus_lines(core, Color(1.0, 0.45, 0.25, 0.7), 1)
	for i in 3:
		if target["data"]["hp"] <= 0:
			break
		var right := i % 2 == 0
		es.flip_h = not right
		if i > 0:
			await _clip(e, "attack", 3, 5, 0.09)
		_clip(e, "attack", 6, 8, 0.10)
		_echo(e, 0.12, Color(1.0, 0.5, 0.3), 5)
		await _move(e, Vector2(core.x + (118.0 if right else -118.0), y), 0.13, 0.0, Tween.TRANS_QUAD, Tween.EASE_IN)
		AudioManager.play_sfx("claw")
		for k in 3:
			_cut_line(core + Vector2(-46 if right else 46, -34 + k * 22), core + Vector2(46 if right else -46, -22 + k * 22), Color(1.0, 0.6, 0.35), 10.0)
		_damage_hero(target, maxi(int(e["atk"] * randf_range(0.4, 0.5)) - target["data"]["def"], 1))
		await _hitstop(0.05)
	_fade_out(lines)
	_shake_camera(1.6)
	es.flip_h = false
	await _retreat(e)

## Bodenschlag: ducken, Sprung, einen Herzschlag in der Luft, Einschlag.
func _special_slam(e: Dictionary, targets: Array) -> void:
	var es: Sprite2D = e["sprite"]
	var c := _heroes_mid(targets)
	var ground := Vector2(c.x - 78.0, _heroes_floor(targets) - 26.0)
	es.z_index = 2
	_step_dust(_feet(e))
	AudioManager.play_sfx("stomp")
	_clip(e, "attack", 3, 5, 0.25)
	_echo(e, 0.34, Color(1.0, 0.6, 0.3), 5)
	await _move(e, Vector2(ground.x, -110.0), 0.36, 0.0, Tween.TRANS_QUAD, Tween.EASE_OUT)
	# Sein Schatten wächst am Boden.
	var sh := Sprite2D.new()
	sh.texture = Fx.light_texture()
	sh.modulate = Color(0, 0, 0, 0.7)
	sh.position = ground
	sh.scale = Vector2(0.2, 0.06)
	sh.z_index = -2
	add_child(sh)
	sh.create_tween().tween_property(sh, "scale", Vector2(1.4, 0.42), 0.38)
	await _wait(0.24)
	AudioManager.play_sfx("whistle")
	await _move(e, Vector2(ground.x, ground.y - Figures.foot(es.texture)), 0.14, 0.0, Tween.TRANS_QUAD, Tween.EASE_IN)
	_clip(e, "attack", 6, 8, 0.12)
	sh.queue_free()
	await _impact_frame(Color(1.0, 0.85, 0.6))
	AudioManager.play_sfx("bigboom")
	_stamp("震", ground + Vector2(60, -90), Color(1.0, 0.7, 0.35), 140)
	_shockwave(ground)
	_ground_crack(ground, 230.0, Color(1.0, 0.6, 0.3))
	_impact_ring(ground, Color(0.95, 0.75, 0.45, 0.8))
	for i in 5:
		_scrap(ground)
	_shake_camera(2.8)
	await _hitstop(0.09)
	for t in targets:
		_damage_hero(t, maxi(int(e["atk"] * randf_range(0.7, 0.9)) - t["data"]["def"], 1))
	await _wait(0.3)
	await _clip(e, "attack", 9, 11, 0.16)
	await _retreat(e)

func _scrap(from: Vector2) -> void:
	var s := _prop("scrap", from, 16.0, 5)
	s.scale = Vector2.ONE * randf_range(0.5, 1.0)
	await _throw(s, from + Vector2(randf_range(-170, 170), randf_range(-8, 14)), randf_range(0.45, 0.7), randf_range(70, 170))
	_fade_out(s, 0.3)

## Lebensentzug: Knochenhände packen das Opfer, die Seele fließt ab.
func _special_drain(e: Dictionary, target: Dictionary) -> void:
	var ts: Sprite2D = target["sprite"]
	var cold := Color(0.62, 0.72, 1.0)
	AudioManager.play_sfx("sizzle")
	var lines := _focus_lines(ts.position, Color(0.55, 0.60, 1.0, 0.5), 0)
	for i in 3:
		_prop_once("hand", _feet(target) + Vector2(-34 + i * 34, 6 + (i % 2) * 8), 1.3, 4 if i % 2 == 0 else -1)
	_ground_crack(_feet(target), 110.0, Color(0.55, 0.35, 1.0), 1.2)
	await _wait(0.60)
	_clip(e, "special", 7, 9, 0.18)
	AudioManager.play_sfx("hit_heavy")
	_shake(ts, 0.0)
	for i in 18:
		var w := Sprite2D.new()
		w.texture = SpriteFactory.particle("light_01")
		w.material = Fx.additive()
		w.modulate = cold
		w.scale = Vector2(0.10, 0.10)
		w.position = ts.position + Vector2(randf_range(-22, 22), randf_range(-40, 34))
		w.z_index = 6
		add_child(w)
		var goal := _core(e) + Vector2(randf_range(-12, 12), randf_range(-16, 16))
		w.create_tween().tween_callback(_wisp.bind(w, goal)).set_delay(i * 0.03)
	await _wait(0.45)
	var dmg := maxi(int(e["atk"] * randf_range(0.85, 1.05)) - target["data"]["def"], 1)
	_damage_hero(target, dmg)
	await _wait(0.35)
	var heal := maxi(int(dmg * 0.6), 1)
	e["hp"] = mini(e["hp"] + heal, e["max_hp"])
	_float_text(_core(e), "+%d" % heal, Color(0.55, 1.0, 0.6))
	_aura(e, cold, 0.4)
	_fade_out(lines)
	await _clip(e, "special", 9, 11, 0.25)

func _wisp(w: Sprite2D, goal: Vector2) -> void:
	await _throw(w, goal, 0.42, randf_range(20, 110))
	w.queue_free()
