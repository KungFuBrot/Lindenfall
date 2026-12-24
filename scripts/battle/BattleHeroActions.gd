class_name BattleHeroActions
extends BattleDamage
## Angriffe von Helen (Katana) und Janosch (Bannzauber).
## Jede Aktion folgt derselben Logik: ansetzen, ausholen, zuschlagen, nachhallen,
## zurückkehren. Die Bildphasen stehen in tools/figures/people.mjs.
## Teil der Battle-Vererbungskette (siehe CLAUDE.md).

const HERO_FOOT := 73.0                   # Fußlinie der Helden unter der Bildmitte
const STEEL := Color(0.62, 0.82, 0.96)      # Helens Klingenlicht
const FOX := Color(1.0, 0.52, 0.16)        # Fuchsfeuer
const SPELL := Color(1.0, 0.78, 0.40)      # Janoschs Bannlicht
const MOON := Color(0.62, 0.86, 1.0)       # Yukis Mondlicht

## Mitte des Körpers (nicht des Bildes) eines Gegners.
func _core(e: Dictionary) -> Vector2:
	return _feet(e) - Vector2(0, 140.0 if e.get("is_boss", false) else 66.0)

## Standplatz vor einem Gegner, Füße auf gleicher Höhe.
func _front_of(h: Dictionary, e: Dictionary, gap := 0.0) -> Vector2:
	var s: Sprite2D = h["sprite"]
	return Vector2((e["sprite"] as Sprite2D).position.x + _strike_offset(e) + gap, _feet(e).y - Figures.foot(s.texture) + 2.0)

## Heimweg: Rücksprung mit weicher Landung statt Gleiten.
func _hop_home(h: Dictionary) -> void:
	var s: Sprite2D = h["sprite"]
	s.flip_h = true
	_clip(h, "leap", 2, 6, 0.16)
	AudioManager.play_sfx("step")
	await _move(h, h["home"], 0.34, 62.0)
	_step_dust(_feet(h))
	await _clip(h, "land", 6, 9, 0.16)
	_rest(h)
	s.z_index = 0

# ---------- Helen ----------

## Angriff: Anlauf, Kesa-giri von oben, Rückhand aus der Tiefe, Rücksprung.
func _hero_attack(h: Dictionary, e: Dictionary) -> void:
	var s: Sprite2D = h["sprite"]
	_say("%s attacks!" % h["data"]["name"])
	if h["data"]["id"] != "serena":
		await _staff_attack(h, e)
		return
	await _sprint(h, _front_of(h, e, 44.0), 0.24)
	s.z_index = 2
	await _clip(h, "attack", 1, 5, 0.17)
	await _wait(0.05)
	# Yuki setzt schon an und beißt gleich nach Helens zweitem Schnitt.
	_wolf_stalk(e)
	# Ausfallschritt und Schnitt fallen in dieselben zwei Bilder.
	var total: int = maxi(int(h["data"]["atk"] * randf_range(0.9, 1.2)) - e["def"], 2)
	_clip(h, "attack", 6, 9, 0.10)
	await _move(h, _front_of(h, e), 0.06)
	AudioManager.play_sfx("katana_cut")
	_cut_line(_core(e) + Vector2(56, -62), _core(e) + Vector2(-52, 48), STEEL)
	_spark_fan(_core(e), Vector2(-0.7, 0.7), Color(0.75, 0.92, 1.0))
	_shake_camera(0.8)
	await _hitstop(0.06)
	await _damage_enemy(e, maxi(int(total * 0.36), 1))
	if e["alive"]:
		await _clip(h, "attack2", 0, 3, 0.13)
		_clip(h, "attack2", 4, 7, 0.10)
		await _wait(0.04)
		var crit := randf() < 0.12
		AudioManager.play_sfx("katana_cut")
		_cut_line(_core(e) + Vector2(-58, 44), _core(e) + Vector2(54, -66), STEEL, 13.0)
		_crescent(_core(e) + Vector2(10, -4), 96.0, PI + 0.5, STEEL, 0.28, true)
		_spark_fan(_core(e), Vector2(-0.4, -1.0), Color(0.85, 0.95, 1.0), 18)
		_shake_camera(1.3)
		if crit:
			await _impact_frame(Color(0.85, 0.95, 1.0))
			_crit_fx(_core(e))
		await _hitstop(0.12 if crit else 0.07)
		await _damage_enemy(e, maxi(int(total * 0.42 * (2.0 if crit else 1.0)), 1))
		_clip(h, "attack2", 8, 10, 0.12)
	_hop_home(h)
	await _wolf_bite(e, int(total * 0.32))

## Anschleichen: Yuki läuft im Bogen vor das Ziel.
func _wolf_stalk(e: Dictionary) -> void:
	wolf["busy"] = true
	(wolf["sprite"] as Sprite2D).z_index = 2
	_sprint(wolf, _wolf_front(e, 70.0), 0.34)

## Standplatz des Wolfs vor einem Gegner, einen Schritt tiefer als Helen.
func _wolf_front(e: Dictionary, gap := 0.0) -> Vector2:
	var s: Sprite2D = wolf["sprite"]
	return Vector2((e["sprite"] as Sprite2D).position.x + _strike_offset(e) + 6.0 + gap, _feet(e).y + 16.0 - Figures.foot(s.texture))

## Sprung, Biss, Schütteln, zurück an Helens Seite.
func _wolf_bite(e: Dictionary, dmg: int) -> void:
	if e["alive"]:
		AudioManager.play_sfx("growl_wolf")
		await _clip(wolf, "bite", 1, 4, 0.16)
		_clip(wolf, "bite", 5, 7, 0.12)
		await _move(wolf, _wolf_front(e), 0.10, 14.0)
		AudioManager.play_sfx("bite")
		_fang_marks(_core(e) + Vector2(6, 14), 46.0, MOON)
		_spark_fan(_core(e), Vector2(-0.6, -0.4), MOON, 14)
		await _hitstop(0.05)
		await _damage_enemy(e, maxi(dmg, 1))
		await _clip(wolf, "bite", 8, 11, 0.20)
	await _wolf_home()

func _wolf_home() -> void:
	var s: Sprite2D = wolf["sprite"]
	await _sprint(wolf, wolf["home"], 0.34)
	s.flip_h = true
	s.z_index = 0
	wolf["busy"] = false
	_rest(wolf)

## Zwei Reihen Reißzähne aus Licht schnappen zusammen.
func _fang_marks(at: Vector2, size: float, color: Color) -> void:
	var jaws := Node2D.new()
	jaws.position = at
	jaws.z_index = 6
	add_child(jaws)
	for up: float in [-1.0, 1.0]:
		var row := Node2D.new()
		row.position.y = up * size * 1.1
		jaws.add_child(row)
		for i in 4:
			var t := Polygon2D.new()
			var x := (i - 1.5) * size * 0.46
			var long := size * (0.95 if i in [0, 3] else 0.55)
			t.polygon = PackedVector2Array([Vector2(x - size * 0.13, 0), Vector2(x + size * 0.13, 0), Vector2(x + size * 0.02, -up * long)])
			t.color = color.lerp(Color.WHITE, 0.5)
			t.material = Fx.additive()
			row.add_child(t)
		var tw := row.create_tween()
		tw.tween_property(row, "position:y", up * size * 0.34, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_interval(0.10)
		tw.tween_property(row, "modulate:a", 0.0, 0.18)
	_expire(jaws, 0.5)

## Mondreißer: Yuki heult einen zweiten Mond an den Himmel. Beide jagen aus
## entgegengesetzten Seiten durch das Ziel, dann schnappt der Geist des Wolfs zu.
func _moonfang(h: Dictionary, ab: Dictionary, e: Dictionary) -> void:
	var d: Dictionary = h["data"]
	var s: Sprite2D = h["sprite"]
	var ws: Sprite2D = wolf["sprite"]
	wolf["busy"] = true
	_say("%s and Yuki call the %s!" % [d["name"], ab["name"]])
	var core := _core(e)
	# Heulen: der Himmel wird dunkel, hinter dem Gegner geht ein Mond auf.
	_sprint(h, _front_of(h, e, 190.0), 0.26)
	await _sprint(wolf, Vector2(core.x + 250.0, _feet(e).y + 14.0 - Figures.foot(ws.texture)), 0.28)
	_loop(h, "focus", 10.0)
	await _clip(wolf, "howl", 0, 9, 0.42)
	_loop(wolf, "sing", 9.0)
	AudioManager.play_sfx("howl")
	var night := _focus_lines(core, Color(0.35, 0.55, 0.95, 0.35), 0, Color(0.01, 0.02, 0.09, 0.90))
	var moon := _moon(core + Vector2(0, -58), 150.0)
	_cam_to((ws.position + core) * 0.5, 1.18, 0.6)
	for i in 3:
		_ring(_anchor(wolf), MOON, 60.0 + i * 46.0)
		await _wait(0.26)
	await _cut_in("wolf", ab["name"], "月", MOON)
	_cam_home(0.2)
	# Kreuzjagd: Helen von rechts, Yuki in weitem Satz von links.
	var y := s.position.y
	s.z_index = 3
	ws.z_index = 3
	_stop_loop(wolf)
	ws.position = Vector2(core.x - 330.0, _feet(e).y - Figures.foot(ws.texture) - 10.0)
	ws.flip_h = false
	_loop(wolf, "run", 22.0)
	await _clip(h, "iai_set", 3, 6, 0.14)
	_glint(_anchor(h), MOON)
	await _wait(0.10)
	AudioManager.play_sfx("katana_draw")
	_clip(h, "iai_cut", 1, 4, 0.10)
	_echo(h, 0.12, MOON, 5)
	_echo(wolf, 0.16, MOON, 6)
	_move(wolf, ws.position + Vector2(660, 0), 0.20, 40.0, Tween.TRANS_LINEAR)
	await _move(h, Vector2(core.x - 190.0, y), 0.13, 0.0, Tween.TRANS_LINEAR)
	AudioManager.play_sfx("katana_cut")
	AudioManager.play_sfx("claw")
	_cut_line(core + Vector2(130, -56), core + Vector2(-130, 56), MOON, 14.0)
	for i in 3:
		_cut_line(core + Vector2(-104, -52 + i * 22), core + Vector2(104, 34 + i * 22), Color(0.85, 0.95, 1.0), 9.0)
	_spark_fan(core, Vector2(0, -1), MOON, 22, 420.0)
	_shake_camera(1.4)
	await _hitstop(0.07)
	var total: int = int((ab["power"] + d["atk"] * 0.9) * randf_range(0.92, 1.1)) - e["def"]
	await _damage_enemy(e, maxi(int(total * 0.4), 1))
	if e["alive"]:
		# Der Geist: riesig, aus Mondlicht, springt aus der Scheibe herab.
		s.flip_h = false
		_clip(h, "iai_cut", 6, 8, 0.12)
		ws.flip_h = true
		_loop(wolf, "block", 9.0)
		AudioManager.play_sfx("growl_wolf")
		AudioManager.play_sfx("ghost")
		var ghost := Sprite2D.new()
		ghost.material = Fx.spirit_material(MOON)
		ghost.flip_h = true
		ghost.scale = Vector2.ONE * 2.9
		ghost.z_index = 5
		ghost.modulate.a = 0.0
		add_child(ghost)
		var tw := ghost.create_tween()
		tw.tween_method(func(f: float) -> void: ghost.texture = Figures.picture("wolf", "bite", f), 1.0, 7.0, 0.46).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(ghost, "modulate:a", 0.95, 0.16)
		tw.parallel().tween_property(ghost, "position", core + Vector2(128, -34), 0.46).from(core + Vector2(210, -250)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await tw.finished
		await _impact_frame(Color(0.80, 0.93, 1.0), 0.06)
		AudioManager.play_sfx("bite")
		AudioManager.play_sfx("katana_heavy")
		_fang_marks(core, 118.0, MOON)
		_stamp("牙", core + Vector2(0, -30), MOON.lightened(0.25), 190)
		_ground_crack(_feet(e), 160.0, MOON)
		_shockwave(core)
		_shake_camera(2.4)
		var crit := randf() < 0.15
		await _hitstop(0.14 if crit else 0.10)
		var out := ghost.create_tween()
		out.tween_property(ghost, "modulate:a", 0.0, 0.35)
		out.tween_callback(ghost.queue_free)
		if crit:
			_crit_fx(core)
		await _damage_enemy(e, maxi(int(total * 0.75 * (1.6 if crit else 1.0)), 1))
	_fade_out(night, 0.4)
	_fade_out(moon, 0.5)
	_wolf_home()
	await _hop_home(h)

## Aufgehender Mond aus Licht, hinter den Kämpfern.
func _moon(at: Vector2, radius: float) -> Node2D:
	var n := Node2D.new()
	n.position = at + Vector2(0, 120)
	n.z_index = -2
	n.modulate.a = 0.0
	add_child(n)
	for layer: Array in [[Fx.light_texture(), radius * 5.2 / 256.0, Color(0.45, 0.70, 1.0, 0.75)], [SpriteFactory.circle(64, Color(0.90, 0.96, 1.0)), radius / 64.0, Color(0.92, 0.97, 1.0, 0.95)]]:
		var disc := Sprite2D.new()
		disc.texture = layer[0]
		disc.scale = Vector2.ONE * float(layer[1])
		disc.modulate = layer[2]
		disc.material = Fx.additive()
		n.add_child(disc)
	for c: Array in [[-0.32, -0.20, 0.26], [0.24, 0.28, 0.20], [0.30, -0.36, 0.13], [-0.12, 0.44, 0.15]]:
		var crater := Sprite2D.new()
		crater.texture = SpriteFactory.circle(32, Color(0.62, 0.74, 0.92))
		crater.scale = Vector2.ONE * radius * float(c[2]) / 32.0
		crater.position = Vector2(c[0], c[1]) * radius
		crater.modulate = Color(0.70, 0.80, 0.96, 0.45)
		n.add_child(crater)
	var tw := n.create_tween()
	tw.tween_property(n, "position", at, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(n, "modulate:a", 1.0, 0.5)
	return n

## Schallring, der sich vom Maul des Wolfs ausbreitet.
func _ring(at: Vector2, color: Color, size: float) -> void:
	var l := Line2D.new()
	var pts := PackedVector2Array()
	for i in 41:
		pts.append(Vector2(cos(i * TAU / 40.0), sin(i * TAU / 40.0)) * 40.0)
	l.points = pts
	l.width = 3.0
	l.default_color = Color(color, 0.8)
	l.material = Fx.additive()
	l.position = at
	l.scale = Vector2(0.2, 0.2)
	l.z_index = 4
	add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector2.ONE * size / 24.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.55)
	tw.tween_callback(l.queue_free)

## Klingenwirbel: tief ansetzen, dann dreht sie sich als Kreisel durch die Reihe.
func _whirl_all(h: Dictionary, ab: Dictionary) -> void:
	var d: Dictionary = h["data"]
	_say("%s unleashes %s!" % [d["name"], ab["name"]])
	var s: Sprite2D = h["sprite"]
	await _sprint(h, h["home"] + Vector2(-46, 4), 0.16)
	_loop(h, "focus", 10.0)
	AudioManager.play_sfx("focus")
	_aura(h, STEEL, 0.45)
	await _wait(0.45)
	await _clip(h, "attack", 1, 4, 0.12)
	_loop(h, "spin", 34.0)
	AudioManager.play_sfx("katana_spin")
	s.z_index = 2
	var alive := _alive_enemies()
	alive.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["home"].x > b["home"].x)
	_echo(h, 0.9, STEEL, 12)
	for e: Dictionary in alive:
		var at := Vector2((e["sprite"] as Sprite2D).position.x + 26.0, _feet(e).y - HERO_FOOT + 2.0)
		await _move(h, at, 0.17, 0.0, Tween.TRANS_SINE)
		AudioManager.play_sfx("katana_cut")
		_crescent(s.position + Vector2(0, 12), 128.0, 0.0, STEEL, 0.30, false, 0.42)
		_crescent(s.position + Vector2(0, 12), 128.0, PI, STEEL, 0.30, false, 0.42)
		_spark_fan(_core(e), Vector2(-1, -0.3), Color(0.8, 0.95, 1.0), 14)
		_shake(e["sprite"], -1.0)
		_shake_camera(0.8)
		await _hitstop(0.04)
	# Auslaufen: aus der Drehung in den Stand rutschen.
	_clip(h, "attack", 8, 10, 0.16)
	_step_dust(_feet(h))
	await _move(h, s.position + Vector2(-34, 6), 0.18, 0.0, Tween.TRANS_QUAD, Tween.EASE_OUT)
	_punch_zoom(0.06, Vector2(260, 240))
	for e: Dictionary in alive:
		if e["alive"]:
			_cut_line(_core(e) + Vector2(62, -6), _core(e) + Vector2(-62, 8), STEEL)
			var dmg: int = int((ab["power"] + d["atk"] * 0.6) * randf_range(0.9, 1.1)) - e["def"]
			await _damage_enemy(e, maxi(dmg, 1))
	await _hop_home(h)

## Sturmschnitt: Iaido. Geduckt, Klinge in der Scheide — Stille — ein Wimpern-
## schlag, sie steht hinter dem Gegner. Erst wenn das Schwert einrastet, klafft
## der Schnitt auf.
func _storm_cut(h: Dictionary, ab: Dictionary, e: Dictionary) -> void:
	var d: Dictionary = h["data"]
	var s: Sprite2D = h["sprite"]
	_say("%s draws %s!" % [d["name"], ab["name"]])
	await _sprint(h, _front_of(h, e, 150.0), 0.20)
	s.z_index = 2
	await _clip(h, "iai_set", 0, 6, 0.30)
	var lines := _focus_lines(_core(e), Color(0.55, 0.80, 1.0, 0.8), 1)
	_cam_to((s.position + _core(e)) * 0.5, 1.34, 0.35)
	AudioManager.play_sfx("focus")
	await _wait(0.32)
	_glint(_anchor(h))
	await _wait(0.10)
	AudioManager.play_sfx("katana_draw")
	var from := s.position
	var to := Vector2((e["sprite"] as Sprite2D).position.x - _strike_offset(e) - 18.0, from.y)
	_clip(h, "iai_cut", 1, 4, 0.07)
	_echo(h, 0.08, STEEL, 5)
	await _move(h, to, 0.08, 0.0, Tween.TRANS_LINEAR)
	var cut := _cut_line(_core(e) + Vector2(118, 26), _core(e) + Vector2(-118, -30), STEEL, 10.0, 1.0)
	_step_dust(_feet(h))
	await _clip(h, "iai_cut", 4, 8, 0.18)
	await _clip(h, "noto", 1, 9, 0.44)
	# Klick.
	AudioManager.play_sfx("katana_sheath")
	_clip(h, "noto", 9, 11, 0.12)
	await _wait(0.07)
	_fade_out(cut, 0.08)
	_fade_out(lines, 0.15)
	await _impact_frame(Color(0.80, 0.93, 1.0), 0.045)
	_cut_line(_core(e) + Vector2(140, 30), _core(e) + Vector2(-140, -36), Color.WHITE, 26.0)
	_spark_fan(_core(e), Vector2(-1, -0.25), Color(0.8, 0.95, 1.0), 26, 460.0)
	AudioManager.play_sfx("katana_heavy")
	_shake_camera(1.6)
	_cam_home()
	var dmg: int = int((ab["power"] + d["atk"] * 0.5) * randf_range(0.9, 1.1)) - e["def"]
	await _damage_enemy(e, maxi(dmg, 1))
	await _hop_home(h)

## Kurzer Stern auf einer Klinge oder Mündung.
func _glint(pos: Vector2, color := Color(1, 1, 1)) -> void:
	var g := Sprite2D.new()
	g.texture = SpriteFactory.particle("star_07")
	g.material = Fx.additive()
	g.modulate = color
	g.position = pos
	g.scale = Vector2(0.02, 0.02)
	g.z_index = 8
	add_child(g)
	var tw := g.create_tween()
	tw.tween_property(g, "scale", Vector2(0.42, 0.42), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(g, "rotation", 0.8, 0.20)
	tw.tween_property(g, "scale", Vector2.ZERO, 0.14)
	tw.tween_callback(g.queue_free)

## Fokusstoß: drei gerade Stiche im Wechsel der Seiten, der letzte durchbohrt.
func _pierce(h: Dictionary, ab: Dictionary, e: Dictionary) -> void:
	var d: Dictionary = h["data"]
	var s: Sprite2D = h["sprite"]
	_say("%s uses %s!" % [d["name"], ab["name"]])
	await _sprint(h, _front_of(h, e, 120.0), 0.20)
	s.z_index = 2
	var core := _core(e)
	var y := s.position.y
	await _clip(h, "attack3", 1, 4, 0.20)
	_clip(h, "attack3", 4, 4, 0.0)
	AudioManager.play_sfx("focus")
	_gather(_anchor(h), Color(1.0, 0.92, 0.55), 0.35, 12, 60.0)
	var lines := _focus_lines(core, Color(1.0, 0.90, 0.55, 0.75), 1)
	_cam_to(core, 1.28, 0.35)
	await _wait(0.42)
	var reach := _strike_offset(e) + 62.0
	for i in 3:
		var left := i % 2 == 0
		var lift := [0.0, -16.0, 8.0][i] as float
		_loop(h, "lunge", 16.0)
		s.flip_h = left
		var to := Vector2(core.x + (-reach if left else reach), y + lift)
		_echo(h, 0.10, Color(1.0, 0.85, 0.45), 5)
		AudioManager.play_sfx("katana_cut")
		_cut_line(core + Vector2(110 if left else -110, lift), core + Vector2(-110 if left else 110, lift + 6), Color(1.0, 0.88, 0.50), 11.0)
		await _move(h, to, 0.09, 0.0, Tween.TRANS_LINEAR)
		_spark_fan(core, Vector2(-1 if left else 1, -0.2), Color(1.0, 0.9, 0.6), 12, 380.0)
		_shake(e["sprite"], 0.0)
		# Abfangen, Ferse eindrehen, Klinge neu ansetzen.
		_step_dust(_feet(h))
		s.flip_h = not left
		await _clip(h, "attack3", 3, 4, 0.12)
	# Letzter Stich: gesammelte Wucht, sie bleibt in der Klinge stehen.
	_glint(_anchor(h), Color(1.0, 0.95, 0.7))
	await _wait(0.16)
	s.flip_h = false
	_clip(h, "attack3", 5, 7, 0.07)
	await _move(h, Vector2(core.x - _strike_offset(e) * 0.55, y), 0.06)
	var crit := randf() < 0.12
	await _impact_frame(Color(1.0, 0.92, 0.6))
	_stamp("貫", core + Vector2(0, -20), Color(1.0, 0.85, 0.35), 130)
	AudioManager.play_sfx("katana_heavy")
	_crescent(core + Vector2(40, 0), 120.0, 0.0, Color(1.0, 0.85, 0.45), 0.3)
	_cut_line(core + Vector2(-90, 4), core + Vector2(230, -4), Color(1.0, 0.95, 0.75), 24.0)
	_spark_fan(core, Vector2(1, -0.1), Color(1.0, 0.92, 0.6), 30, 520.0)
	_shake_camera(1.9)
	await _hitstop(0.12 if crit else 0.08)
	_fade_out(lines)
	var dmg: int = int((ab["power"] + d["atk"]) * randf_range(0.95, 1.15) * (1.6 if crit else 1.0))
	if crit:
		_crit_fx(core)
	await _damage_enemy(e, maxi(dmg, 1), true)
	await _clip(h, "attack3", 8, 10, 0.16)
	_cam_home()
	await _hop_home(h)

## Klingentanz: fünf Schnitte zeichnen einen Stern, sie springt hoch über das
## Ziel und stürzt mit der Klinge voran in seine Mitte.
func _blade_dance(h: Dictionary, ab: Dictionary, e: Dictionary) -> void:
	var d: Dictionary = h["data"]
	var s: Sprite2D = h["sprite"]
	var violet := Color(0.70, 0.55, 1.0)
	_say("%s dances the %s!" % [d["name"], ab["name"]])
	await _cut_in("serena", ab["name"], "舞", violet)
	await _sprint(h, _front_of(h, e, 60.0), 0.18)
	s.z_index = 2
	var core := _core(e)
	var lines := _focus_lines(core, Color(0.62, 0.50, 1.0, 0.7), 0)
	_cam_to(core, 1.26, 0.3)
	var star: Array[Polygon2D] = []
	var pose: Array = [["attack", 6, 8], ["attack2", 3, 6], ["spin", 1, 6], ["attack3", 5, 7], ["iai_cut", 1, 4]]
	for i in 5:
		if not e["alive"]:
			break
		var a0 := -PI / 2.0 + i * (TAU * 2.0 / 5.0)
		var a1 := a0 + TAU * 2.0 / 5.0
		var from := core + Vector2(cos(a0) * 128.0, sin(a0) * 96.0)
		var to := core + Vector2(cos(a1) * 128.0, sin(a1) * 96.0)
		s.flip_h = to.x < from.x
		_clip(h, pose[i][0], pose[i][1], pose[i][2], 0.10)
		_echo(h, 0.10, violet, 4)
		if s.position.distance_to(from) > 90.0:
			s.position = from
		AudioManager.play_sfx("katana_cut")
		star.append(_cut_line(from, to, violet, 9.0, 1.0))
		await _move(h, to, 0.10, 0.0, Tween.TRANS_LINEAR)
		_spark_fan(core, (to - from).normalized(), Color(0.85, 0.75, 1.0), 10)
		await _damage_enemy(e, maxi(int((ab["power"] + d["atk"] * 0.35) * randf_range(0.9, 1.1)), 1))
	if e["alive"]:
		# Absprung vom Boden, Scheitelpunkt, Sturz.
		s.flip_h = true
		s.position = Vector2(core.x + 60.0, _feet(e).y - HERO_FOOT)
		await _clip(h, "leap", 0, 2, 0.13)
		_step_dust(_feet(h))
		AudioManager.play_sfx("katana_swing")
		_clip(h, "leap", 3, 7, 0.26)
		await _move(h, core + Vector2(8, -300), 0.30, 0.0, Tween.TRANS_QUAD, Tween.EASE_OUT)
		_loop(h, "dive", 14.0)
		_glint(_anchor(h), violet.lightened(0.5))
		await _wait(0.20)
		_echo(h, 0.13, violet, 6)
		await _move(h, Vector2(core.x + 4.0, _feet(e).y - HERO_FOOT - 4.0), 0.12, 0.0, Tween.TRANS_QUAD, Tween.EASE_IN)
		_clip(h, "land", 0, 2, 0.10)
		var crit := randf() < 0.18
		await _impact_frame(Color(0.88, 0.80, 1.0))
		AudioManager.play_sfx("katana_heavy")
		for l in star:
			_fade_out(l, 0.2)
		_stamp("斬", core + Vector2(0, -30), violet.lightened(0.2), 170)
		for i in 5:
			var a := -PI / 2.0 + i * TAU / 5.0
			_cut_line(core, core + Vector2(cos(a), sin(a) * 0.75) * 230.0, violet.lightened(0.3), 20.0)
		_ground_crack(_feet(e), 150.0, violet)
		_shockwave(core)
		_shake_camera(2.2)
		await _hitstop(0.14 if crit else 0.09)
		if crit:
			_crit_fx(core)
		var dmg: int = int((ab["power"] * 2.5 + d["atk"]) * randf_range(0.95, 1.15) * (1.6 if crit else 1.0))
		await _damage_enemy(e, maxi(dmg, 1))
		await _clip(h, "land", 2, 9, 0.30)
	else:
		for l in star:
			_fade_out(l, 0.2)
	_fade_out(lines)
	_cam_home()
	await _hop_home(h)

## Klingensturm: aus der Drehung lösen sich Sichelklingen und jagen als
## Wirbelsturm durch die Reihe.
func _blade_storm(h: Dictionary, ab: Dictionary) -> void:
	var d: Dictionary = h["data"]
	var s: Sprite2D = h["sprite"]
	var wind := Color(0.62, 0.95, 0.95)
	_say("%s unleashes %s!" % [d["name"], ab["name"]])
	await _sprint(h, h["home"] + Vector2(-90, 10), 0.18)
	s.z_index = 2
	_loop(h, "focus", 10.0)
	_aura(h, wind, 0.4)
	AudioManager.play_sfx("ult_charge")
	await _cut_in("serena", ab["name"], "嵐", wind)
	var lines := _focus_lines(Vector2(250, 240), Color(0.6, 0.95, 1.0, 0.65), 1)
	var alive := _alive_enemies()
	_loop(h, "spin", 40.0)
	AudioManager.play_sfx("katana_spin")
	for i in 9:
		var e: Dictionary = alive[i % alive.size()]
		var c := _crescent(s.position + Vector2(-20, randf_range(-26, 26)), 84.0, PI + randf_range(-0.3, 0.3), wind, 0.42, i % 2 == 0)
		c.create_tween().tween_property(c, "position", _core(e) + Vector2(-30, randf_range(-24, 24)), 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if i % 2 == 0:
			AudioManager.play_sfx("katana_swing")
		await _wait(0.075)
	for i in alive.size():
		_blade_tornado(_feet(alive[i]), i * 0.07, wind)
	await _wait(0.45)
	# Zum Abschluss reißt ein Aufwärtsschnitt den Sturm auseinander.
	await _clip(h, "attack2", 1, 3, 0.10)
	_clip(h, "attack2", 4, 8, 0.14)
	_crescent(Vector2(300, 230), 330.0, PI, wind, 0.40, true)
	_impact_frame(Color(0.85, 1.0, 1.0))
	AudioManager.play_sfx("katana_heavy")
	_shake_camera(2.2)
	_petals(Vector2(250, 220), Color(0.8, 1.0, 1.0), 40)
	await _hitstop(0.10)
	_fade_out(lines)
	for e: Dictionary in alive:
		if e["alive"]:
			_cut_line(_core(e) + Vector2(70, 40), _core(e) + Vector2(-70, -46), wind, 14.0)
			var dmg: int = int((ab["power"] + d["atk"] * 0.6) * randf_range(0.9, 1.1)) - e["def"]
			await _damage_enemy(e, maxi(dmg, 1))
	await _clip(h, "attack2", 8, 10, 0.12)
	await _hop_home(h)

## Wirbel aus übereinander kreisenden Sicheln, Fußpunkt am Boden.
func _blade_tornado(ground: Vector2, delay: float, color: Color) -> void:
	await _wait(delay + 0.001)
	for k in 14:
		var up := (k % 7) / 6.0
		_crescent(ground + Vector2(sin(k * 1.9) * 10.0, -8.0 - up * 150.0), 34.0 + up * 62.0, PI * k, color, 0.24, false, 0.34)
		if k % 4 == 0:
			_spark_fan(ground + Vector2(0, -60), Vector2(randf_range(-1, 1), -1), color, 6)
		await _wait(0.035)

## Sternenklinge: sie verschwindet, das Feld füllt sich mit Schnitten, sie steckt
## das Schwert weg — und erst dann zerbricht alles.
func _ultimate_serena(h: Dictionary) -> void:
	var d: Dictionary = h["data"]
	var s: Sprite2D = h["sprite"]
	_say("%s unleashes her ultimate power!" % d["name"])
	_pause_bob(h)
	_loop(h, "focus", 12.0)
	AudioManager.play_sfx("ult_charge")
	var circle := _seal_circle(_feet(h), 190.0, STEEL)
	_aura(h, STEEL, 0.9)
	_cam_to(s.position, 1.35, 0.7)
	await _wait(0.75)
	await _cut_in("serena", "Starblade", "星", STEEL)
	_cam_home(0.2)
	_fade_out(circle)
	var alive := _alive_enemies()
	var mid := Vector2.ZERO
	for e: Dictionary in alive:
		mid += _core(e) / alive.size()
	var lines := _focus_lines(mid, Color(0.55, 0.85, 1.0, 0.75), 0, Color(0.0, 0.01, 0.05, 0.94))
	s.z_index = 3
	await _clip(h, "iai_set", 2, 6, 0.16)
	await _wait(0.12)
	# Zehn Durchgänge, jeder schneller als der letzte.
	var cuts: Array[Polygon2D] = []
	var poses := [["iai_cut", 1, 3], ["attack", 6, 8], ["spin", 0, 5], ["attack2", 3, 6], ["attack3", 5, 6], ["spin", 5, 9]]
	for i in 10:
		var e: Dictionary = alive[i % alive.size()]
		var a := i * 2.4 + 0.4
		var dir := Vector2(cos(a), sin(a) * 0.72)
		var from := _core(e) + dir * 250.0
		var to := _core(e) - dir * 250.0
		var p: Array = poses[i % poses.size()]
		var t := lerpf(0.095, 0.045, i / 9.0)
		s.position = from
		s.flip_h = to.x < from.x
		_clip(h, p[0], p[1], p[2], t)
		_echo(h, t, STEEL, 4)
		AudioManager.play_sfx("katana_cut")
		cuts.append(_cut_line(from, to, STEEL, 12.0, 2.0))
		_spark_fan(_core(e), -dir, Color(0.8, 0.95, 1.0), 8, 420.0)
		await _move(h, to, t, 0.0, Tween.TRANS_LINEAR)
	# Stille: sie steht mit dem Rücken zum Feld und steckt die Klinge weg.
	s.flip_h = true
	s.position = Vector2(minf(mid.x - 150.0, 120.0), 352.0 - HERO_FOOT)
	_clip(h, "iai_cut", 6, 8, 0.12)
	_step_dust(_feet(h))
	_cam_to(s.position + Vector2(60, -10), 1.25, 0.5)
	await _wait(0.22)
	await _clip(h, "noto", 1, 9, 0.78)
	AudioManager.play_sfx("katana_sheath")
	_clip(h, "noto", 9, 11, 0.1)
	await _wait(0.16)
	_cam_home(0.12)
	await _impact_frame(Color(0.85, 0.96, 1.0), 0.07)
	AudioManager.play_sfx("katana_heavy")
	AudioManager.play_sfx("bigboom")
	for c in cuts:
		_fade_out(c, 0.06)
	_stamp("滅", mid + Vector2(0, -16), Color(0.75, 0.93, 1.0), 220, 0.5)
	for i in 14:
		var a := i * 2.4
		var dir := Vector2(cos(a), sin(a) * 0.7)
		_cut_line(mid + dir * 420.0, mid - dir * 420.0, STEEL.lightened(randf() * 0.5), randf_range(12.0, 30.0))
	_flash_screen(Color(0.85, 0.96, 1.0, 0.7))
	_shockwave(mid)
	_shake_camera(3.0)
	await _hitstop(0.18)
	_fade_out(lines, 0.5)
	for e: Dictionary in alive:
		if e["alive"]:
			_crescent(_core(e), 130.0, randf() * TAU, STEEL, 0.35)
			await _damage_enemy(e, int((d["atk"] * 2.5 + 30) * randf_range(0.95, 1.1)))
	s.modulate = Color.WHITE
	await _hop_home(h)
	h["bob"] = _idle_bob(s, 2.0)

# ---------- Janosch ----------

## Stabschlag: vortreten, weit ausholen, der Kristall trifft.
func _staff_attack(h: Dictionary, e: Dictionary) -> void:
	await _sprint(h, _front_of(h, e, 8.0), 0.30)
	(h["sprite"] as Sprite2D).z_index = 2
	await _clip(h, "attack", 0, 3, 0.20)
	_clip(h, "attack", 4, 7, 0.14)
	await _wait(0.07)
	AudioManager.play_sfx("staff")
	_spark_fan(_core(e), Vector2(-1, -0.2), SPELL.lightened(0.3), 16)
	_impact_ring(_core(e), Color(SPELL, 0.8))
	_shake_camera(0.9)
	await _hitstop(0.06)
	await _damage_enemy(e, maxi(int(h["data"]["atk"] * randf_range(0.9, 1.2)) - e["def"], 2))
	await _clip(h, "attack", 7, 9, 0.14)
	await _sprint(h, h["home"], 0.30)

## Bannritual: vortreten, Fingerzeichen, er schwebt im Bannkreis, die
## Talismane kreisen. Der Aufrufer löst den Zauber mit _unleash.
func _cast_ritual(h: Dictionary, color: Color) -> Dictionary:
	var s: Sprite2D = h["sprite"]
	if s.position.distance_to(h["home"]) < 20.0:
		await _sprint(h, h["home"] + Vector2(-60, 4), 0.20)
	s.z_index = 2
	var nodes := {"start_y": s.position.y}
	nodes["floor"] = _seal_circle(_feet(h), 180.0, color)
	AudioManager.play_sfx("seal")
	await _clip(h, "sign", 0, 6, 0.36)
	_loop(h, "float", 12.0)
	# Zweiter Kreis hinter ihm, senkrecht wie ein Heiligenschein.
	nodes["halo"] = _seal_circle(s.position + Vector2(8, -30), 170.0, color, 1.0, 1)
	(nodes["halo"] as Node2D).z_index = -1
	_aura(h, color, 0.8)
	_spell_light(s.position, color, 240.0, 1.4, 1.2)
	var lift := create_tween()
	lift.tween_property(s, "position:y", nodes["start_y"] - 34.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	lift.parallel().tween_property(nodes["halo"], "position:y", s.position.y - 64.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await lift.finished
	return nodes

## Der Arm schleudert den Bann nach vorn: Bild 4 ausgeholt, Bild 5 entladen.
func _unleash(h: Dictionary) -> void:
	await _clip(h, "release", 0, 4, 0.22)
	_clip(h, "release", 5, 8, 0.16)
	await _wait(0.02)

## Ende des Rituals: Kreise verlöschen, er sinkt auf die Füße.
func _cast_ritual_end(h: Dictionary, nodes: Dictionary) -> void:
	for key in ["floor", "halo"]:
		if nodes.has(key) and is_instance_valid(nodes[key]):
			_fade_out(nodes[key], 0.4)
	var s: Sprite2D = h["sprite"]
	create_tween().tween_property(s, "position:y", nodes.get("start_y", s.position.y), 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await _clip(h, "release", 8, 10, 0.28)
	_rest(h)

## Feuerball: Bannzettel fliegen voraus und heften sich ans Ziel, dann schlägt
## das Fuchsfeuer ein und brennt als Säule aus dem Siegel.
func _fireball(h: Dictionary, ab: Dictionary, e: Dictionary) -> void:
	var d: Dictionary = h["data"]
	_say("%s casts %s!" % [d["name"], ab["name"]])
	var ritual := await _cast_ritual(h, FOX)
	var core := _core(e)
	var hand := _anchor(h, "hand") + Vector2(-26, -6)
	var ball := Sprite2D.new()
	ball.texture = SpriteFactory.particle("fire_01")
	ball.material = Fx.additive()
	ball.modulate = Color(1.0, 0.60, 0.22)
	ball.position = hand
	ball.scale = Vector2(0.03, 0.03)
	ball.z_index = 6
	add_child(ball)
	var heart := Sprite2D.new()
	heart.texture = SpriteFactory.particle("flare_01")
	heart.material = Fx.additive()
	heart.scale = Vector2(0.5, 0.5)
	ball.add_child(heart)
	ball.create_tween().set_loops().tween_property(ball, "rotation", -TAU, 0.8).as_relative()
	_gather(hand, FOX, 0.42, 14, 80.0)
	AudioManager.play_sfx("charm")
	ball.create_tween().tween_property(ball, "scale", Vector2(0.24, 0.24), 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await _wait(0.50)
	# Vier Talismane schwirren voraus und umstellen das Ziel.
	var charms: Array[Sprite2D] = []
	for i in 4:
		var c := _prop("ofuda", (h["sprite"] as Sprite2D).position + Vector2(-10, -30 + i * 12), 16.0, 6)
		charms.append(c)
		var a := i * TAU / 4.0 + 0.78
		_throw(c, core + Vector2(cos(a) * 62.0, sin(a) * 54.0), 0.22, 26.0 * (1.0 if i % 2 else -1.0))
	await _wait(0.24)
	AudioManager.play_sfx("seal")
	var seal := _seal_circle(core, 190.0, FOX, 1.0, 5)
	await _unleash(h)
	AudioManager.play_sfx("fire")
	var trail := _trail_of(ball, "flame_02", Color(1.0, 0.5, 0.15, 0.8), 0.5)
	ball.create_tween().tween_property(ball, "scale", Vector2(0.52, 0.52), 0.22)
	await _throw(ball, core, 0.24, 18.0)
	trail.emitting = false
	ball.queue_free()
	await _impact_frame(Color(1.0, 0.82, 0.45))
	_stamp("炎", core + Vector2(0, -36), Color(1.0, 0.62, 0.22), 150)
	for c in charms:
		_burst(c.position, Color(1.0, 0.7, 0.3), 6, 120)
		c.queue_free()
	_fade_out(seal, 0.3)
	_flame_pillar(_feet(e), FOX, 250.0)
	_explosion(core, 1.7)
	AudioManager.play_sfx("fire_blast")
	_shake_camera(2.2)
	await _hitstop(0.11)
	_cast_ritual_end(h, ritual)
	var dmg: int = int((ab["power"] + d["mag"]) * randf_range(0.9, 1.15)) - e["def"] / 2
	await _damage_enemy(e, maxi(dmg, 1))
	await _sprint(h, h["home"], 0.24)

## Lodernde Säule aus dem Boden (Feuer, Gift, Leere): Flammenzungen im Takt.
func _flame_pillar(ground: Vector2, color: Color, height: float, dur := 0.55) -> void:
	var p := CPUParticles2D.new()
	p.position = ground
	p.amount = 60
	p.lifetime = 0.42
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(24, 5)
	p.direction = Vector2(0, -1)
	p.spread = 5.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = height * 1.4
	p.initial_velocity_max = height * 2.4
	p.scale_amount_min = 0.35
	p.scale_amount_max = 0.80
	p.scale_amount_curve = Kit3D.fade_curve()
	p.color = color
	p.texture = SpriteFactory.particle("flame_05")
	p.material = Fx.additive()
	p.z_index = 5
	add_child(p)
	_spell_light(ground - Vector2(0, 60), color, 280.0, dur + 0.3, 1.5)
	_ground_crack(ground, 90.0, color, dur)
	await _wait(dur)
	if is_instance_valid(p):
		p.emitting = false
		_expire(p, 0.6)

## Meteorregen: Stab hoch, Stampfen, am Himmel öffnet sich ein Siegel und
## spuckt brennende Brocken aus; der letzte ist gewaltig.
func _meteor_rain(h: Dictionary, ab: Dictionary) -> void:
	var d: Dictionary = h["data"]
	var s: Sprite2D = h["sprite"]
	_say("%s conjures a rain of meteors!" % d["name"])
	await _sprint(h, h["home"] + Vector2(-60, 4), 0.20)
	AudioManager.play_sfx("ult_charge")
	var floor_ := _seal_circle(_feet(h), 200.0, FOX)
	await _clip(h, "summon", 0, 5, 0.36)
	_aura(h, FOX, 0.6)
	await _cut_in("milo", ab["name"], "隕", FOX)
	var dim := _dim_world(0.62)
	await _clip(h, "summon", 6, 9, 0.16)
	AudioManager.play_sfx("staff_slam")
	_shake_camera(1.4)
	_impact_ring(_feet(h), Color(FOX, 0.8))
	_loop(h, "chant", 10.0)
	var gate := _seal_circle(Vector2(300, 66), 430.0, FOX, 0.30, 4)
	await _wait(0.5)
	var alive := _alive_enemies()
	var fr: Dictionary = _enemy_field_rect(alive)
	for i in 12:
		var hit: Vector2
		if i % 2 == 0:
			hit = _feet(alive[(i / 2) % alive.size()]) + Vector2(randf_range(-26, 26), randf_range(-14, 6))
		else:
			hit = Vector2(randf_range(fr["x0"], fr["x1"]), randf_range(fr["y0"] + 60.0, fr["y1"] + 40.0))
		_meteor(Vector2(300.0 + randf_range(-90, 150), 60.0), hit, randf_range(0.55, 0.95), 0.42)
		await _wait(0.10)
	await _wait(0.35)
	# Der Große: Schatten am Boden, er schiebt sich durch das Tor.
	var mid := Vector2(fr["cx"], fr["cy"] + 60.0)
	AudioManager.play_sfx("whistle")
	await _meteor(Vector2(390, 20), mid, 2.6, 0.62)
	await _impact_frame(Color(1.0, 0.85, 0.5), 0.07)
	_stamp("隕", mid + Vector2(0, -90), Color(1.0, 0.65, 0.25), 190)
	_flash_screen(Color(1.0, 0.65, 0.25, 0.55))
	AudioManager.play_sfx("bigboom")
	_shockwave(mid)
	_ground_crack(mid, 240.0, FOX, 1.2)
	_shake_camera(3.0)
	await _hitstop(0.16)
	for e: Dictionary in alive:
		if e["alive"]:
			var dmg: int = int((d["mag"] * 1.4 + ab["power"]) * randf_range(0.95, 1.1)) - e["def"] / 2
			await _damage_enemy(e, maxi(dmg, 1))
	_fade_out(gate, 0.4)
	_fade_out(floor_, 0.4)
	_undim(dim)
	await _clip(h, "summon", 11, 12, 0.12)
	_rest(h)
	s.modulate = Color.WHITE
	await _sprint(h, h["home"], 0.24)

func _meteor(from: Vector2, to: Vector2, size: float, dur: float) -> void:
	var m := _prop("meteor", from, 14.0, 6)
	m.scale = Vector2.ZERO
	var trail := _trail_of(m, "fire_01", Color(1.0, 0.52, 0.15, 0.9), 0.34, 0.5)
	var smoke := _trail_of(m, "smoke_07", Color(0.35, 0.20, 0.16, 0.55), 0.34, 0.8, false)
	m.create_tween().tween_property(m, "scale", Vector2(size, size), dur * 0.7)
	AudioManager.play_sfx("meteor")
	await _throw(m, to, dur)
	_explosion(to, 0.7 + size * 0.75)
	AudioManager.play_sfx("boom")
	_shake_camera(0.8 + size * 0.5)
	trail.emitting = false
	smoke.emitting = false
	m.self_modulate.a = 0.0
	_expire(m, 0.9)

## Heillicht: die Talismane umkreisen den Verbündeten, Kirschblüten fallen.
func _heal_ally(h: Dictionary, ab: Dictionary, target: Dictionary) -> void:
	var d: Dictionary = h["data"]
	var td: Dictionary = target["data"]
	var green := Color(0.55, 1.0, 0.66)
	_say("%s casts %s on %s!" % [d["name"], ab["name"], td["name"]])
	var ritual := await _cast_ritual(h, green)
	var ts: Sprite2D = target["sprite"]
	var charms: Array[Sprite2D] = []
	for i in 5:
		var c := _prop("ofuda", (h["sprite"] as Sprite2D).position, 14.0, 5)
		c.scale = Vector2(0.8, 0.8)
		charms.append(c)
		var a0 := i / 5.0 * TAU
		c.create_tween().tween_method(func(t: float):
			var a := a0 + t * TAU * 1.5
			var goal := ts.position + Vector2(cos(a) * 46.0, -10.0 + sin(a) * 18.0 - t * 34.0)
			c.position = c.position.lerp(goal, minf(t * 1.6, 1.0))
			c.z_index = 5 if sin(a) > 0.0 else -1, 0.0, 1.0, 1.0)
	await _unleash(h)
	var ring := _seal_circle(_feet(target), 170.0, green)
	AudioManager.play_sfx("heal")
	_petals(ts.position, Color(1.0, 0.74, 0.84), 34)
	_aura(target, green, 0.7)
	await _wait(0.5)
	for c in charms:
		_burst(c.position, green, 5, 80)
		c.queue_free()
	var amount := int(ab["power"] + d["mag"] * 0.5)
	td["hp"] = mini(td["hp"] + amount, td["max_hp"])
	_float_text(ts.position, "+%d" % amount, Color(0.5, 1.0, 0.6))
	_refresh_party()
	_fade_out(ring, 0.6)
	await _wait(0.5)
	await _cast_ritual_end(h, ritual)
	await _sprint(h, h["home"], 0.2)
