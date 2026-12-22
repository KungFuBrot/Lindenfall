class_name BattleEnemyActions
extends BattleSummons
## Gegnerzüge: Nah- und Fernangriffe, Spezialattacken, Boss-Züge.
## Ablauf jedes Angriffs: ansetzen (Bild 0-3), herankommen, ausholen (4-5),
## Treffer (6), Nachschwung (7-8), Rückzug (9-11). "special": sammeln 0-6,
## entladen ab Bild 7. Schadensformeln stehen unverändert bei den Aufrufern.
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

## slot/last: Nummer der Aktion in dieser Runde und ob es die letzte ist —
## Bosse handeln mehrfach und laden Großangriffe nur mit der LETZTEN Aktion
## auf, damit die Helden eine volle Runde Zeit zum Reagieren haben.
func _enemy_turn(e: Dictionary, slot := 0, last := true) -> void:
	var alive_heroes := []
	for h in heroes:
		if h["data"]["hp"] > 0:
			alive_heroes.append(h)
	if alive_heroes.is_empty():
		return
	e["acts"] += 1
	# Wippen anhalten, solange der Gegner agiert (sonst kämpft der Bob-Loop
	# gegen die Angriffs-Tweens um die Position).
	_pause_bob(e)
	var bob_period := 1.9 if e["is_boss"] else 1.6
	if e["is_boss"]:
		var handled: bool = await _boss_plan(e, alive_heroes, slot, last)
		if handled:
			_rest(e)
			_resume_bob(e, bob_period)
			return
	# Normale Monster entfesseln alle 3 Züge ihre benannte Spezialattacke.
	var sp: Dictionary = e.get("special", {})
	if not e["is_boss"] and not sp.is_empty() and e["acts"] % 3 == 0:
		await _enemy_special(e, alive_heroes)
	else:
		var target: Dictionary = alive_heroes[randi() % alive_heroes.size()]
		var line: String = e.get("attack_line", "")
		_say(line % [e["name"], target["data"]["name"]] if line != "" else "%s attacks %s!" % [e["name"], target["data"]["name"]])
		if e["is_boss"]:
			await _boss_attack(e, target)
		elif e.get("proj", "") != "":
			await _enemy_ranged(e, target)
		else:
			await _enemy_melee(e, target)
	_rest(e)
	(e["sprite"] as Sprite2D).z_index = 0
	_resume_bob(e, bob_period)
	await _wait(0.2)

## Nahangriff: Waffe heben, heran, ausholen, Treffer, zurück.
func _enemy_melee(e: Dictionary, target: Dictionary) -> void:
	await _clip(e, "attack", 0, 3, 0.20)
	_cam_to((target["sprite"] as Sprite2D).position + Vector2(-60, 0), 1.26, 0.45)
	await _approach(e, _before(e, target))
	await _clip(e, "attack", 4, 5, 0.12)
	await _wait(0.06)
	_clip(e, "attack", 6, 8, 0.12)
	await _wait(0.03)
	await _melee_hit(e, target)
	_damage_hero(target, maxi(int(e["atk"] * randf_range(0.85, 1.15)) - target["data"]["def"], 1))
	await _wait(0.16)
	await _clip(e, "attack", 9, 11, 0.12)
	_cam_home()
	await _retreat(e)

## Trefferbild je Kreatur: Keule staucht, Klinge schneidet, Kralle reißt.
func _melee_hit(e: Dictionary, target: Dictionary) -> void:
	var at: Vector2 = (target["sprite"] as Sprite2D).position
	var col: Color = _palette()["hit"]
	match e["id"]:
		"schlaeger", "muellgnom":
			AudioManager.play_sfx("stomp")
			_impact_ring(at + Vector2(-8, 10), Color(1.0, 0.75, 0.45, 0.9))
			_ground_crack(_feet(target) + Vector2(-10, 0), 92.0, col)
			_spark_fan(at, Vector2(0.4, -1), Color(1.0, 0.8, 0.5), 16)
			_shake_camera(1.8)
			await _hitstop(0.09)
		"hohlgaenger":
			AudioManager.play_sfx("slash")
			_cut_line(at + Vector2(-60, -64), at + Vector2(54, 52), Color(0.72, 0.50, 1.0), 14.0)
			_spark_fan(at, Vector2(0.8, 0.5), Color(0.8, 0.65, 1.0), 14)
			_shake_camera(1.2)
			await _hitstop(0.07)
		"zinshund":
			AudioManager.play_sfx("growl")
			for i in 3:
				_cut_line(at + Vector2(-34, -30 + i * 20), at + Vector2(36, -18 + i * 20), Color(1.0, 0.80, 0.35), 9.0)
			_spark_fan(at, Vector2(1, -0.2), Color(1.0, 0.85, 0.4), 12)
			_shake_camera(1.1)
			await _hitstop(0.06)
		_:
			AudioManager.play_sfx("slash")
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
			AudioManager.play_sfx("wave")
			var c := _smoke_ball(from, Color(0.86, 0.80, 1.0, 0.0), 0.25)
			c.create_tween().tween_property(c, "modulate:a", 0.95, 0.15)
			c.create_tween().tween_property(c, "scale", Vector2(0.62, 0.62), 0.5)
			await _throw(c, to + Vector2(0, -16), 0.5, 20.0)
			AudioManager.play_sfx("screech")
			for i in 3:
				_burst(to + Vector2(randf_range(-20, 20), randf_range(-24, 10)), Color(1.0, 0.55, 0.25), 5, 70)
				await _wait(0.08)
			_fade_out(c, 0.45)
		"coin":
			for k in 4:
				AudioManager.play_sfx("coin")
				var c := _prop("koban", from, 22.0, 6)
				_trail_of(c, "light_01", Color(1.0, 0.75, 0.2, 0.5), 0.14, 0.2)
				_coin_flight(c, to + Vector2(randf_range(-18, 18), randf_range(-28, 24)), 0.26)
				await _wait(0.08)
			await _wait(0.20)
		"page":
			# Bescheide fliegen als Fächer, kleben am Ziel und gehen in Flammen auf.
			AudioManager.play_sfx("wave")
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
			AudioManager.play_sfx("screech")
			await _curse(from, to, CURSES[randi() % CURSES.size()], 0.30)

func _coin_flight(c: Sprite2D, to: Vector2, dur: float) -> void:
	await _throw(c, to, dur, 44.0)
	AudioManager.play_sfx("hit")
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
	glow.material = _additive()
	glow.modulate = Color(0.50, 0.38, 0.90, 0.42)
	glow.scale = Vector2(5.0, 5.0)
	glow.show_behind_parent = true
	c.add_child(glow)
	_trail_of(c, "smoke_07", Color(0.62, 0.56, 0.86, 0.5), 0.22, 0.7, false)
	for s in [-1.0, 1.0]:
		var eye := Sprite2D.new()
		eye.texture = Fx.light_texture()
		eye.modulate = Color(1.0, 0.5, 0.2)
		eye.material = _additive()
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
	return Color.WHITE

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
	AudioManager.play_sfx("wave")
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
		AudioManager.play_sfx("slash")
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
	AudioManager.play_sfx("hit")
	_shake(ts, 0.0)
	for i in 18:
		var w := Sprite2D.new()
		w.texture = SpriteFactory.particle("light_01")
		w.material = _additive()
		w.modulate = cold
		w.scale = Vector2(0.10, 0.10)
		w.position = ts.position + Vector2(randf_range(-22, 22), randf_range(-40, 34))
		w.z_index = 6
		add_child(w)
		var goal := _core(e) + Vector2(randf_range(-12, 12), randf_range(-16, 16))
		get_tree().create_timer(i * 0.03).timeout.connect(func(): if is_instance_valid(w): _wisp(w, goal))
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

## ---------- Bosse: gewöhnlicher Angriff ----------

func _boss_attack(e: Dictionary, target: Dictionary) -> void:
	var at: Vector2 = (target["sprite"] as Sprite2D).position
	var dmg := maxi(int(e["atk"] * randf_range(0.85, 1.15)) - target["data"]["def"], 1)
	match String(boss_def.get("theme", "toxic")):
		"gold":
			# Fächerhieb: eine goldene Sichel, in ihr jagen drei Fuchsgeister.
			await _clip(e, "attack", 0, 5, 0.40)
			await _wait(0.10)
			_clip(e, "attack", 6, 8, 0.12)
			AudioManager.play_sfx("whirl")
			var gold := Color(1.0, 0.80, 0.30)
			var from := _core(e) + Vector2(90, -30)
			var c := _crescent(from, 120.0, 0.0, gold, 0.5)
			c.create_tween().tween_property(c, "position", at, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			for i in 3:
				_fox(from + Vector2(0, -30 + i * 30), at + Vector2(0, -16 + i * 16), 0.24 + i * 0.05)
			await _wait(0.26)
			AudioManager.play_sfx("slash")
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
			AudioManager.play_sfx("slash")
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
				AudioManager.play_sfx("slash")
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
			AudioManager.play_sfx("stomp")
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
	AudioManager.play_sfx("sizzle")
	_ground_crack(_feet(target), 130.0, Color(0.60, 0.38, 1.0), 1.2)
	for i in 4:
		_prop_once("hand", _feet(target) + Vector2(-48 + i * 32, 4 + (i % 2) * 10), 1.2, 4 if i % 2 == 0 else -1)
	await _wait(0.52)
	_clip(e, "special", 7, 9, 0.18)
	AudioManager.play_sfx("hit")
	_burst(ts.position, Color(0.78, 0.70, 1.0), 14, 150)
	_shake_camera(1.3)
	_damage_hero(target, maxi(int(e["atk"] * randf_range(0.9, 1.15)) - target["data"]["def"], 1))
	await _wait(0.30)
	await _clip(e, "special", 9, 11, 0.25)

func _seal_flash(e: Dictionary, color: Color) -> void:
	var c := _seal_circle(_feet(e), 300.0, color)
	_gather(_core(e), color, 0.6, 24, 170.0)
	await _wait(1.0)
	_fade_out(c, 0.4)

## ---------- Bosse: angekündigter Flächenangriff ----------

func _boss_aoe(e: Dictionary, targets: Array) -> void:
	var st := _style()
	var theme: String = boss_def.get("theme", "toxic")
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
	get_tree().create_timer(0.7).timeout.connect(wave.queue_free)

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
		get_tree().create_timer(i * 0.035).timeout.connect(func(): if is_instance_valid(c): _hail(c, to))
		if i % 3 == 0:
			var t: Dictionary = targets[(i / 3) % targets.size()]
			_fox(_core(e) + Vector2(60, -40), (t["sprite"] as Sprite2D).position, 0.45, 0.9)
		await _wait(0.03)
	await _wait(0.5)

func _hail(c: Sprite2D, to: Vector2) -> void:
	await _throw(c, to, 0.32)
	if randf() < 0.4:
		AudioManager.play_sfx("coin")
	_spark_fan(to, Vector2(0, -1), Color(1.0, 0.85, 0.35), 5, 200.0)
	c.queue_free()

## Hasstirade: aus beiden Mündern brechen Schriftzeichen, Welle um Welle.
func _aoe_tirade(e: Dictionary, targets: Array) -> void:
	AudioManager.play_sfx("screech")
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
	AudioManager.play_sfx("wave")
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
	AudioManager.play_sfx("screech")
	get_tree().create_timer(0.8).timeout.connect(wave.queue_free)

## ---------- Bosse: Ultimates ----------

const ULT_SIGN := {"toxic": ["煙", "獄"], "gold": ["金", "崩"], "hate": ["壁", "裂"], "void": ["忘", "無"]}

## Jeder Boss hat zwei (idx 0/1). Die zweite trifft härter
## (Faktoren in GameState.BOSS_TUNING).
func _boss_ultimate(e: Dictionary, targets: Array, idx := 0) -> void:
	var st := _style()
	var theme: String = boss_def.get("theme", "toxic")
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
		halo.material = _additive()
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
			AudioManager.play_sfx("boom")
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
	AudioManager.play_sfx("alarm")
	for i in 3:
		_flash_screen(Color(1.0, 0.15, 0.05, 0.20))
		_shake_camera(0.6)
		await _wait(0.20)
	var y := _heroes_floor(targets) + 2.0
	var crack := Polygon2D.new()
	crack.polygon = _crack_polygon(820.0)
	crack.color = Color(1.0, 0.45, 0.10)
	crack.material = _additive()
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
		AudioManager.play_sfx("slash")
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
			l.material = _additive()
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
			AudioManager.play_sfx("coin")
			_fox(a, b, 0.10, 0.7)
			var bar := ColorRect.new()
			bar.size = Vector2(16, absf(a.y - b.y) + 34.0)
			bar.position = Vector2(b.x - 8.0, minf(a.y, b.y) - 17.0)
			bar.color = Color(1.0, 0.24, 0.16, 0.34) if b.y > a.y else Color(1.0, 0.82, 0.36, 0.34)
			bar.z_index = -1
			add_child(bar)
			get_tree().create_timer(1.0).timeout.connect(func(): _fade_out(bar, 0.4))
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
		get_tree().create_timer(0.7).timeout.connect(func(): _fade_out(l, 0.35))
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
	AudioManager.play_sfx("eruption")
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
	AudioManager.play_sfx("nuke")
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
			r.material = _additive()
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
		AudioManager.play_sfx("slash")
		await _wait(0.09)
	await _impact_frame(Color(1.0, 0.65, 0.5), 0.08)
	_stamp("裂", c, Color(1.0, 0.42, 0.25), 220)
	for t in targets:
		_flame_pillar(_feet(t), red, 320.0, 0.5)
		_burst((t["sprite"] as Sprite2D).position, red, 14, 200)
	AudioManager.play_sfx("nuke")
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
		AudioManager.play_sfx("slash")
		await _wait(0.16)
	for i in 5:
		var m := _face_mask(Vector2(560 + i * 86, 96 + (i % 2) * 46))
		get_tree().create_timer(1.1).timeout.connect(func(): _fade_out(m, 0.3))
		AudioManager.play_sfx("menu")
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
	AudioManager.play_sfx("nuke")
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
	AudioManager.play_sfx("wave")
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
	AudioManager.play_sfx("screech")
	_shake_camera(1.6)
	for t in targets:
		_mega_beam(moon.position, _feet(t), Color(0.72, 0.52, 1.0), 20.0, 0.16)
		AudioManager.play_sfx("laser")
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
	AudioManager.play_sfx("bigboom")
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
	get_tree().create_timer(dur).timeout.connect(func():
		if is_instance_valid(ash):
			ash.emitting = false)
	get_tree().create_timer(dur + 2.4).timeout.connect(func():
		if is_instance_valid(ash):
			ash.queue_free())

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

## ---------- Boss-Zuglogik (Stufe 1: fordernde Bosse) ----------

## Entscheidet die Boss-Aktion. Rückgabe true = Aktion ist erledigt, false =
## der Aufrufer führt den gewöhnlichen Angriff aus.
##   1. Aufgeladenes wird mit der ERSTEN Aktion der Folgerunde entfesselt.
##   2. Mit der LETZTEN Aktion einer Runde wird aufgeladen: Ultimates in der
##      Wut-Phase, sonst jede zweite Runde der Flächenangriff.
##   3. Jede dritte freie Aktion ist der Signaturzug des Bosses.
func _boss_plan(e: Dictionary, targets: Array, _slot: int, last: bool) -> bool:
	if String(e.get("charge", "")) != "":
		var kind: String = e["charge"]
		e["charge"] = ""
		e["release_round"] = round_no
		_end_charge_fx(e)
		_refresh_boss_note(e)
		match kind:
			"ult1": await _boss_ultimate(e, targets, 0)
			"ult2": await _boss_ultimate(e, targets, 1)
			_: await _boss_aoe(e, targets)
		return true
	# Zwischen zwei Großangriffen liegt mindestens "gap" Runden Luft — sonst
	# kämen die Helden aus der Deckung gar nicht mehr heraus.
	var tune: Dictionary = GameState.boss_tuning(e.get("key", "boss"))
	if last and round_no - int(e.get("release_round", -1)) >= int(tune["gap"]):
		var next := ""
		if e["enraged"] and not e.get("ult_used", false):
			next = "ult1"
			e["ult_used"] = true
			e["ult_round"] = round_no
		elif e["enraged"] and not e.get("ult2_used", false) \
				and (round_no - int(e.get("ult_round", 0)) >= 3 or e["hp"] < e["max_hp"] * 0.2):
			next = "ult2"
			e["ult2_used"] = true
		else:
			next = "aoe"
		if next != "":
			await _boss_charge(e, next)
			return true
	e["sig"] = int(e.get("sig", 0)) + 1
	if int(e["sig"]) % 3 == 2:
		await _boss_signature(e, targets)
		return true
	return false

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
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var aura := Sprite2D.new()
	aura.texture = SpriteFactory.particle("light_01")
	aura.material = mat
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

func _end_charge_fx(e: Dictionary) -> void:
	var fx: Variant = e.get("charge_fx")
	if fx != null and is_instance_valid(fx):
		(fx as Node).queue_free()
	e["charge_fx"] = null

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
	var theme: String = boss_def.get("theme", "toxic")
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
				AudioManager.play_sfx("slash")
				await _wait(0.28)
				_damage_hero(target, maxi(int(e["atk"] * 0.7) - target["data"]["def"], 1))
				_add_status(target, "isolated", 2)
			e["sig_alt"] = int(e.get("sig_alt", 0)) + 1
		"void":
			await _sig_open(e, "Hush", "%s looks at %s — and the words die away." % [e["name"], tname])
			var from := _core(e) + Vector2(50, -70)
			for k in 5:
				var l := _cut_line(from, ts.position + Vector2(-14 + k * 7, -34 + (k % 2) * 12), Color(1.0, 0.15, 0.22), 3.0, 0.8)
				get_tree().create_timer(0.7).timeout.connect(func(): _fade_out(l, 0.2))
			AudioManager.play_sfx("slash")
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
