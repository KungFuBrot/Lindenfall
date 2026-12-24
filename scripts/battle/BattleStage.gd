class_name BattleStage
extends BattleAnime
## Arena-Aufbau und Ambiente: Hintergrund, Themen-Palette, Wetter, Fackeln,
## Schatten/Waffen/Auren an Sprites, Idle-Animationen und -Macken.
## Teil der Battle-Vererbungskette (siehe CLAUDE.md).

## Standplätze der Gegner, in der Tiefe gestaffelt.
const ENEMY_SPOTS := [Vector2(330, 160), Vector2(142, 206), Vector2(280, 284)]

var later: Array = []    # Dateien, die in Menüpausen zu laden sind
var breathing := false   # läuft der Leerlauf der Figuren?
var arena: Arena3D   # 3D-Bühne hinter den Kämpfern

## Licht und Farbe der 2D-Ebene je Schauplatz: "ambient" ist das Grundlicht der
## Figuren, "key"/"fill" die beiden Lampen über Helden- und Gegnerseite. Die
## Kulisse selbst beleuchtet Arena3D.
const PALETTES := {
	"toxic": {"ambient": Color(0.62, 0.62, 0.58), "key": Color(1.0, 0.82, 0.60), "fill": Color(0.92, 0.92, 0.74),
		"grade_top": Color(1.0, 0.80, 0.50, 0.05), "grade_bottom": Color(0.03, 0.05, 0.10, 0.16),
		"pool_hero": Color(1.0, 0.78, 0.50, 0.16), "pool_enemy": Color(0.80, 0.95, 0.45, 0.12),
		"hit": Color(0.70, 1.0, 0.35)},
	"gold": {"ambient": Color(0.64, 0.60, 0.58), "key": Color(1.0, 0.86, 0.62), "fill": Color(1.0, 0.88, 0.70),
		"grade_top": Color(1.0, 0.82, 0.45, 0.05), "grade_bottom": Color(0.06, 0.04, 0.14, 0.16),
		"pool_hero": Color(1.0, 0.84, 0.52, 0.15), "pool_enemy": Color(1.0, 0.76, 0.35, 0.13),
		"hit": Color(1.0, 0.80, 0.30)},
	"hate": {"ambient": Color(0.62, 0.54, 0.56), "key": Color(1.0, 0.78, 0.62), "fill": Color(1.0, 0.76, 0.66),
		"grade_top": Color(1.0, 0.45, 0.30, 0.05), "grade_bottom": Color(0.08, 0.02, 0.06, 0.18),
		"pool_hero": Color(1.0, 0.64, 0.42, 0.15), "pool_enemy": Color(1.0, 0.40, 0.25, 0.13),
		"hit": Color(1.0, 0.35, 0.25)},
	"void": {"ambient": Color(0.58, 0.62, 0.70), "key": Color(0.86, 0.92, 1.0), "fill": Color(0.80, 0.88, 1.0),
		"grade_top": Color(0.60, 0.70, 0.90, 0.05), "grade_bottom": Color(0.03, 0.04, 0.10, 0.18),
		"pool_hero": Color(0.72, 0.82, 1.0, 0.15), "pool_enemy": Color(0.62, 0.74, 1.0, 0.13),
		"hit": Color(0.82, 0.86, 0.94)},
}

func _palette() -> Dictionary:
	return PALETTES.get(arena_theme, PALETTES["toxic"])

func _build_scene() -> void:
	cam = Camera2D.new()
	cam.position = Vector2(480, 270)
	add_child(cam)
	cam.make_current()
	var pal := _palette()
	arena = Arena3D.create(arena_theme)
	add_child(arena)
	var cm := CanvasModulate.new()
	cm.color = pal["ambient"]
	add_child(cm)
	# Zwei Lampen über den Figuren: Gegnerseite etwas kühler und schwächer,
	# Heldenseite wärmer — beide atmen leise.
	for l: Array in [[Vector2(280, 215), pal["fill"], 430.0, 0.62, 2.6], [Vector2(750, 215), pal["key"], 400.0, 0.72, 3.1]]:
		var lamp := Fx.point_light(l[1], l[2], l[3])
		lamp.position = l[0]
		add_child(lamp)
		Fx.pulse(lamp, l[3], l[4])
	_add_theme_weather()

	# Alle Kämpfer starten außerhalb des Bildes und marschieren in _run_battle ein.
	for i in GameState.party.size():
		var data: Dictionary = GameState.party[i]
		var s := Sprite2D.new()
		s.texture = Figures.picture(data["id"], "idle", 0)
		# Kanonische Größe festhalten: alle Squash-/Pose-Tweens lesen sie von
		# hier statt von s.scale — sonst friert ein überlappender Tween einen
		# gestauchten Wert als "Normalgröße" ein und die Figur driftet.
		s.set_meta("base_scale", s.scale)
		s.flip_h = true  # die Figuren blicken nach rechts, der Gegner steht links
		# Figuren-Shader: Trefferblitz, Kantenlicht in der Arenafarbe, Zielumriss.
		var hm := Fx.unit_material(_rim_color())
		Fx.set_motion(hm, UNIT_MOTION.get(data["id"], {}))
		s.material = hm
		s.set_meta("unit_mat", true)
		# Helden stehen fest auf dem Boden — ihr Atmen steckt in den Bildern.
		s.set_meta("bob_amp", 0.0)
		var home: Vector2 = BATTLE_FORMATION[data["id"]]
		s.position = home + Vector2(340, 0)
		var foot_h := Figures.foot(s.texture)
		_attach_shadow(s, 9, 3, foot_h)
		_attach_glow_pool(s, foot_h, pal["pool_hero"])
		var hrefl := _attach_cast_shadow(s, foot_h)
		add_child(s)
		heroes.append({"data": data, "sprite": s, "home": home, "ult_used": false,
			"frame": 0.0, "anim": "idle", "lock": "", "pace": randf_range(0.85, 1.2), "refl": hrefl})

	_place_wolf()

	# Gegner-Skalierung: Am Anfang sind alle Dungeons gleich schwer — die höheren
	# Grundwerte der späteren Dungeons werden über ihre `tier`-Stufe aufs
	# Einstiegsniveau normiert. Mit jedem erledigten Dungeon wachsen die noch
	# offenen Dungeons mit (GameState.enemy_multiplier), egal in welcher
	# Reihenfolge man vorgeht. Boss inklusive, damit auch er mitskaliert.
	for i in enemy_ids.size():
		var boss_slot: bool = GameState.ENEMIES[enemy_ids[i]].get("boss", false)
		# In der Tiefe gestaffelt, damit alle Füße über der Menükante bleiben.
		var spot: Vector2 = Vector2(222, 222) if boss_slot else ENEMY_SPOTS[i % ENEMY_SPOTS.size()]
		enemies.append(_make_enemy(enemy_ids[i], spot))

## Yuki neben Helen. Er ist so gebaut wie ein Held, hat aber keinen eigenen Zug.
func _place_wolf() -> void:
	var s := Sprite2D.new()
	s.texture = Figures.picture("wolf", "idle", 0)
	s.set_meta("base_scale", s.scale)
	s.flip_h = true
	s.material = Fx.unit_material(_rim_color())
	(s.material as ShaderMaterial).set_shader_parameter("height", 90.0)
	s.set_meta("unit_mat", true)
	s.set_meta("bob_amp", 0.0)
	s.position = WOLF_HOME + Vector2(400, 0)
	var foot := Figures.foot(s.texture)
	_attach_shadow(s, 12, 3, foot)
	_attach_glow_pool(s, foot, _palette()["pool_hero"])
	var refl := _attach_cast_shadow(s, foot)
	add_child(s)
	wolf = {"id": "wolf", "sprite": s, "home": WOLF_HOME, "is_boss": false, "alive": true,
		"frame": 0.0, "anim": "idle", "lock": "", "pace": 1.1, "refl": refl}

## Was der Kampf gleich braucht, lädt in der schwarzen Blende: alles vom Gegner,
## von den Helden die häufigen Haltungen. Der Rest folgt Datei für Datei, während
## ein Menü offen ist (_process), damit kein Angriff beim ersten Mal stockt.
func _fetch_ahead() -> void:
	var now := []
	for e in enemies:
		now += Figures.paths(e["id"])
		if e["is_boss"]:
			now.append(Figures.path("cut", e["id"]))
	for h in heroes:
		var id: String = h["data"]["id"]
		for anim in ["idle", "run", "attack", "hit", "block"]:
			now.append(Figures.path(id, anim))
		later += Figures.paths(id) + [Figures.path("cut", id)]
		for sm: Dictionary in h["data"].get("summons", []):
			if GameState.skill_unlocked(sm):
				later += Figures.paths(sm["id"])
	for anim in ["idle", "run", "bite", "hit", "block"]:
		now.append(Figures.path("wolf", anim))
	for sound in ["growl_wolf_1", "growl_wolf_2", "bite"]:
		now.append(AudioManager.OWN_DIR + sound + ".wav")
	later += Figures.paths("wolf") + [Figures.path("cut", "wolf")]
	if enemy_ids.has("boss4"):
		later += Figures.paths("grauschemen")   # ruft sie zur Verstärkung
	later += Figures.paths("fx")
	for dir: String in [GLYPHS, SpriteFactory.PARTICLES, AudioManager.OWN_DIR]:
		for f in ResourceLoader.list_directory(dir):
			if f.get_extension() in ["png", "wav"]:
				later.append(dir + f)
	for file: String in now:
		Fx.fetch(file)

## Weicher Schatten unter einem Kämpfer (als Kind, skaliert also mit).
func _attach_shadow(s: Sprite2D, rx: int, ry: int, foot_y: float) -> void:
	var sh := Sprite2D.new()
	sh.texture = Fx.light_texture()
	sh.modulate = Color(0, 0, 0, 0.75)
	sh.scale = Vector2(rx * 10.0, ry * 9.0) / 128.0
	sh.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sh.position = Vector2(0, foot_y - 1.0)
	sh.z_index = -1
	sh.show_behind_parent = true
	s.add_child(sh)

## Additiver Lichtkreis unter dem Kämpfer — hebt ihn wie ein Spot hervor.
func _attach_glow_pool(s: Sprite2D, foot_y: float, color: Color) -> void:
	var pool := Sprite2D.new()
	pool.texture = Fx.light_texture()
	pool.self_modulate = color
	pool.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pool.position = Vector2(0, foot_y)
	pool.scale = Vector2(1.7, 0.55)
	pool.z_index = -1
	pool.show_behind_parent = true
	pool.material = Fx.additive(true)
	s.add_child(pool)
	# Sanftes Pulsieren des Bodenlichts — gibt jedem Kämpfer ruhiges „Atmen".
	var breath := pool.create_tween().set_loops()
	breath.tween_property(pool, "modulate:a", 0.5, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	breath.tween_property(pool, "modulate:a", 1.0, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

## Schlagschatten: die Figur selbst als schwarze, flach nach vorn gekippte
## Silhouette. Die Lampen der Arenen stehen hinten, also fällt er zum Betrachter.
func _attach_cast_shadow(s: Sprite2D, foot_y: float) -> Sprite2D:
	const FLAT := 0.42
	const LEAN := 0.62
	var r := Sprite2D.new()
	r.texture = s.texture
	r.flip_v = true
	r.flip_h = s.flip_h
	r.scale = Vector2(1.0, FLAT)
	r.skew = LEAN
	# Fußlinie der gekippten Silhouette auf die Fußlinie der Figur legen.
	r.position = Vector2(-foot_y * FLAT * sin(LEAN), foot_y + foot_y * FLAT * cos(LEAN) - 3.0)
	r.modulate = Color(0, 0, 0, 0.42)
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	r.z_index = -2
	r.show_behind_parent = true
	s.add_child(r)
	return r

## Pulsierende Aura + aufsteigende Glut hinter dem Boss (Farbe je Thema).
func _attach_boss_aura(s: Sprite2D, theme: String) -> void:
	var st: Dictionary = THEME_STYLE[theme]
	var aura_col: Color = st["aura"]
	var ember_col: Color = st["ember"]
	var glow := Sprite2D.new()
	glow.texture = SpriteFactory.circle(40, aura_col)
	glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	glow.scale = Vector2(3.2, 3.6)
	glow.show_behind_parent = true
	glow.material = Fx.additive(true)
	s.add_child(glow)
	var pulse := glow.create_tween().set_loops()
	pulse.tween_property(glow, "modulate:a", 0.45, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pulse.tween_property(glow, "modulate:a", 1.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var ember := CPUParticles2D.new()
	ember.amount = 26
	ember.lifetime = 1.6
	ember.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	ember.emission_rect_extents = Vector2(15, 16)
	ember.direction = Vector2(0, -1)
	ember.spread = 20.0
	ember.gravity = Vector2(0, -18)
	ember.initial_velocity_min = 6.0
	ember.initial_velocity_max = 16.0
	ember.scale_amount_min = 0.5
	ember.scale_amount_max = 1.1
	ember.color = ember_col
	ember.texture = SpriteFactory.circle(3, Color.WHITE)
	s.add_child(ember)

## Lebenszeichen des Bosses: glimmende Augen-Glut (mit Blinzeln), giftiger
## Atem aus dem Maul und ein tiefes Grollen mit Auren-Flackern.
func _attach_boss_life(s: Sprite2D, theme: String, sprite_id: String) -> void:
	var st: Dictionary = THEME_STYLE[theme]
	var face := Figures.anchor(sprite_id, "idle", 0, "face")
	# Augen-Glut: additiver Schein, der pulsiert und ab und zu kurz erlischt
	# (Blinzeln). Das Spinnentier (boss4) glüht violett statt themengrau.
	var eye_rgb: Color = st["ember"]
	var eye_wide := 1.4
	if sprite_id == "boss4":
		eye_rgb = Color(0.62, 0.36, 1.0)
		eye_wide = 2.1  # breiter Schein über dem ganzen Augencluster
	var eyes := Sprite2D.new()
	eyes.texture = SpriteFactory.circle(3, Color(1.0, 0.9, 0.8))
	eyes.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	eyes.material = Fx.additive(true)
	eyes.position = face
	eyes.scale = Vector2(eye_wide, 0.7)
	eyes.modulate = Color(eye_rgb.r, eye_rgb.g, eye_rgb.b, 0.6)
	s.add_child(eyes)
	s.set_meta("eyes", eyes)
	var pulse := eyes.create_tween().set_loops()
	pulse.tween_property(eyes, "modulate:a", 0.30, 0.8) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pulse.tween_property(eyes, "modulate:a", 0.60, 0.8) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var blink := Timer.new()
	blink.wait_time = randf_range(3.0, 6.0)
	blink.autostart = true
	blink.timeout.connect(func():
		blink.wait_time = randf_range(3.0, 6.0)
		if not is_instance_valid(eyes):
			return
		var b := create_tween()
		b.tween_property(eyes, "scale:y", 0.06, 0.07)
		b.tween_property(eyes, "scale:y", 0.7, 0.09))
	s.add_child(blink)
	# Atem: schwerer Dunst quillt rhythmisch aus dem Maul (Themenfarbe).
	var breath := CPUParticles2D.new()
	breath.position = face + Vector2(8, 12)
	breath.amount = 5
	breath.lifetime = 1.4
	breath.direction = Vector2(1, 0.25)
	breath.spread = 14.0
	breath.gravity = Vector2(4, -5)
	breath.initial_velocity_min = 4.0
	breath.initial_velocity_max = 9.0
	breath.scale_amount_min = 0.010
	breath.scale_amount_max = 0.022
	breath.color = Color(st["ember"].r, st["ember"].g, st["ember"].b, 0.28)
	breath.texture = SpriteFactory.particle("smoke_07")
	breath.show_behind_parent = false
	s.add_child(breath)
	# Grollen: alle paar Sekunden ein tiefer Laut + kurzes Aufflammen der Aura.
	var growl := Timer.new()
	growl.wait_time = randf_range(6.0, 10.0)
	growl.autostart = true
	growl.timeout.connect(func():
		growl.wait_time = randf_range(6.0, 10.0)
		if not is_instance_valid(s) or not s.visible:
			return
		AudioManager.play_sfx("growl")
		var flare := create_tween()
		flare.tween_property(eyes, "modulate:a", 1.0, 0.15)
		flare.tween_property(eyes, "modulate:a", 0.5, 0.5))
	s.add_child(growl)

## Grusel-Aufsatz für normale Monster: schwarzer Bodennebel wabert um die
## Füße, und in unregelmäßigen Abständen zuckt die Kreatur unruhig.
func _attach_menace(s: Sprite2D, home: Vector2, foot_local: float) -> CPUParticles2D:
	var mist := CPUParticles2D.new()
	mist.position = home + Vector2(0, foot_local * 6.5 - 2.0)
	mist.amount = 7
	mist.lifetime = 2.6
	mist.preprocess = 2.6
	mist.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	mist.emission_rect_extents = Vector2(34, 5)
	mist.direction = Vector2(0, -1)
	mist.spread = 24.0
	mist.gravity = Vector2(0, -6)
	mist.initial_velocity_min = 3.0
	mist.initial_velocity_max = 9.0
	mist.scale_amount_min = 0.14
	mist.scale_amount_max = 0.30
	mist.color = Color(0.03, 0.02, 0.06, 0.4)
	mist.texture = SpriteFactory.particle("smoke_07")
	mist.z_index = 1
	add_child(mist)
	var twitch := Timer.new()
	twitch.wait_time = randf_range(2.2, 4.6)
	twitch.autostart = true
	twitch.timeout.connect(func():
		twitch.wait_time = randf_range(2.2, 4.6)
		if not is_instance_valid(s) or not s.visible:
			return
		var tw := create_tween()
		tw.tween_property(s, "rotation", 0.05, 0.05)
		tw.tween_property(s, "rotation", -0.04, 0.06)
		tw.tween_property(s, "rotation", 0.0, 0.07))
	add_child(twitch)
	return mist

## Schauplatz-Wetter: giftige Bläschen, goldener Glitzerregen oder Glutasche.
func _add_theme_weather() -> void:
	var p := CPUParticles2D.new()
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.texture = SpriteFactory.circle(2, Color.WHITE)
	p.z_index = 20
	match arena_theme:
		"gold":
			# Goldstaub rieselt wie feiner Konfettiregen
			p.position = Vector2(480, -20)
			p.amount = 22
			p.emission_rect_extents = Vector2(520, 10)
			p.direction = Vector2(0.08, 1)
			p.spread = 10.0
			p.gravity = Vector2(0, 10)
			p.initial_velocity_min = 35.0
			p.initial_velocity_max = 65.0
			p.scale_amount_min = 0.4
			p.scale_amount_max = 1.0
			p.color = Color(1.0, 0.87, 0.40, 0.75)
		"hate":
			# Glutasche wirbelt nach oben
			p.position = Vector2(480, 560)
			p.amount = 20
			p.emission_rect_extents = Vector2(520, 10)
			p.direction = Vector2(-0.15, -1)
			p.spread = 16.0
			p.gravity = Vector2(-6, -22)
			p.initial_velocity_min = 30.0
			p.initial_velocity_max = 60.0
			p.scale_amount_min = 0.5
			p.scale_amount_max = 1.1
			p.color = Color(1.0, 0.42, 0.15, 0.7)
		"void":
			# Fahle Aschekörnchen treiben lautlos und richtungslos — nichts strebt
			# irgendwohin, nichts fällt mit Absicht. Nur Leere, die schwebt.
			p.position = Vector2(480, 260)
			p.amount = 16
			p.emission_rect_extents = Vector2(520, 260)
			p.direction = Vector2(0, -1)
			p.spread = 180.0
			p.gravity = Vector2(0, -2)
			p.initial_velocity_min = 2.0
			p.initial_velocity_max = 7.0
			p.scale_amount_min = 0.4
			p.scale_amount_max = 1.0
			p.color = Color(0.74, 0.78, 0.86, 0.4)
		_:
			# Giftblasen steigen träge aus dem Boden
			p.position = Vector2(480, 560)
			p.amount = 16
			p.emission_rect_extents = Vector2(520, 10)
			p.direction = Vector2(0, -1)
			p.spread = 8.0
			p.gravity = Vector2(0, -10)
			p.initial_velocity_min = 18.0
			p.initial_velocity_max = 40.0
			p.scale_amount_min = 0.6
			p.scale_amount_max = 1.4
			p.color = Color(0.55, 1.0, 0.30, 0.45)
	add_child(p)

## Lebendiger Leerlauf: alle Figuren durchlaufen ihre Atembilder.
func _start_idle_animations() -> void:
	breathing = true
	# Drohgebärde: alle paar Sekunden richtet sich eine wartende Kreatur auf
	# und lehnt sich vor. Sonst steht die Gegnerseite zwischen den Zügen nur
	# atmend herum.
	var menace := Timer.new()
	menace.wait_time = 3.4 if boss_def.is_empty() else 7.0
	menace.autostart = true
	menace.timeout.connect(func():
		var idle_ones := enemies.filter(func(e: Dictionary) -> bool:
			return e["alive"] and e.get("anim", "idle") == "idle")
		if idle_ones.is_empty():
			return
		var one: Dictionary = idle_ones[randi() % idle_ones.size()]
		_epose(one, "taunt", 1.5 if one["is_boss"] else 0.95))
	add_child(menace)
	var glint_timer := Timer.new()
	glint_timer.wait_time = 2.6
	glint_timer.autostart = true
	glint_timer.timeout.connect(func():
		var h: Dictionary = heroes[randi() % heroes.size()]
		if h["data"]["hp"] <= 0:
			return
		var s: Sprite2D = h["sprite"]
		var glint := Sprite2D.new()
		glint.texture = SpriteFactory.circle(5, Color(1, 1, 1))
		glint.position = s.position + Vector2(-52, -44) + Vector2(randf_range(-6, 6), randf_range(-6, 6))
		glint.material = Fx.additive(true)
		glint.scale = Vector2(0.2, 0.2)
		add_child(glint)
		var tw := glint.create_tween()
		tw.tween_property(glint, "scale", Vector2(1.4, 1.4), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(glint, "rotation", 0.8, 0.4)
		tw.tween_property(glint, "modulate:a", 0.0, 0.22)
		tw.tween_callback(glint.queue_free))
	add_child(glint_timer)

## Idle-Wippen zentral anhalten/neustarten — verhindert, dass ein laufender
## Bob-Loop in Dash-/Teleport-Animationen hineinpfuscht oder doppelt stapelt.
func _pause_bob(u: Dictionary) -> void:
	if u.get("bob") != null:
		(u["bob"] as Tween).kill()
		u["bob"] = null

func _resume_bob(u: Dictionary, period: float) -> void:
	_pause_bob(u)
	u["bob"] = _idle_bob(u["sprite"], period)

## Ein wiederbelebter Held rappelt sich auf (Pose + Wippen zurücksetzen).
func _restore_if_revived(hero: Dictionary) -> void:
	if hero["data"]["hp"] <= 0:
		return
	var s: Sprite2D = hero["sprite"]
	if hero.get("anim", "idle") == "down":
		# Aus der Zusammenbruch-Pose zurück auf die Beine.
		hero["anim"] = "idle"
		hero["frame"] = 0
		_hero_tex(hero, "idle")
	if _has_wolf(hero) and not wolf["alive"]:
		wolf["alive"] = true
		wolf["lock"] = ""
		wolf["anim"] = "idle"
	if absf(s.rotation) > 0.01 or s.modulate.a < 0.95:
		var tw := create_tween()
		tw.tween_property(s, "rotation", 0.0, 0.35) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(s, "modulate", Color.WHITE, 0.35)
		_resume_bob(hero, 2.0)

func _idle_bob(s: Sprite2D, period: float) -> Tween:
	var tw := create_tween().set_loops()
	# Bodenständige Figuren (bob_amp 0) bekommen einen leeren Takt — so bleibt
	# das Anhalten/Fortsetzen für alle Aufrufer gleich.
	var amp: float = s.get_meta("bob_amp", 4.0)
	if amp <= 0.0:
		tw.tween_interval(period)
		return tw
	tw.tween_property(s, "position:y", s.position.y - amp, period * 0.5) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(s, "position:y", s.position.y, period * 0.5) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return tw

## Leerlauf-Gesten: wenn eine Figur gerade nichts tut, macht sie ab und zu
## etwas — Helden verlagern das Gewicht, recken sich, wirbeln die Waffe; Bosse
## verlagern drohend das Gewicht, schnauben und lassen die Augen aufflammen.
## Alles nur Transform-/Partikel-Spielereien: das Idle-Wippen (position:y) und
## der Frame-Ticker (Textur) bleiben unangetastet, und laufende Rotations-Loops
## (Boss-Schwanken, Augen-Puls) übernehmen nach der Geste wieder — ein neuerer
## Tween gewinnt nur während seiner Laufzeit pro Frame.
func _start_idle_antics() -> void:
	for h in heroes:
		_schedule_antic(h, true)
	for e in enemies:
		if e.get("is_boss", false):
			_schedule_antic(e, false)

## Ein Timer je Figur, der sich nach jeder Geste auf ein neues Zufallsintervall
## setzt — so bleiben die Figuren entsynchronisiert und wirken nie im Gleichtakt.
func _schedule_antic(u: Dictionary, is_hero: bool) -> void:
	var t := Timer.new()
	t.one_shot = true
	t.wait_time = randf_range(3.5, 7.5)
	t.timeout.connect(func():
		if not is_instance_valid(t):
			return
		_do_idle_antic(u, is_hero)
		t.wait_time = randf_range(3.5, 7.5)
		t.start())
	add_child(t)
	t.start()

## Führt eine Geste aus — aber nur, wenn die Figur wirklich in Ruhe ist. Das
## laufende Idle-Wippen (bob != null) ist genau dieses Ruhesignal: bei jeder
## Aktion wird der Bob per _pause_bob abgeschaltet, also ruht die Figur nur,
## solange er läuft.
func _do_idle_antic(u: Dictionary, is_hero: bool) -> void:
	if u.get("bob") == null:
		return
	var s: Sprite2D = u["sprite"]
	if not is_instance_valid(s):
		return
	if is_hero:
		if u["data"]["hp"] <= 0:
			return
		_hero_antic(u)
	elif u.get("alive", false):
		_boss_antic(u)

## Kleine Ruhe-Geste eines Helden (zufällig aus drei Varianten).
func _hero_antic(h: Dictionary) -> void:
	var s: Sprite2D = h["sprite"]
	var base: Vector2 = s.get_meta("base_scale", s.scale)
	match randi() % 3:
		0:  # Gewicht verlagern: sacht hin- und herlehnen und aufrichten.
			var tw := create_tween()
			tw.tween_property(s, "rotation", 0.06, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tw.tween_property(s, "rotation", -0.05, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tw.tween_property(s, "rotation", 0.0, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		1:  # Recken: kurze Squash-Stretch-Streckung und zurück.
			var tw := create_tween()
			tw.tween_property(s, "scale", base * Vector2(0.95, 1.06), 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			tw.tween_property(s, "scale", base * Vector2(1.03, 0.97), 0.16)
			tw.tween_property(s, "scale", base, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		2:  # Finni prüft sein Visier, die anderen nicken.
			if h["data"]["id"] == "rax":
				_visor_glint(s)
			var tw := create_tween()
			tw.tween_property(s, "rotation", 0.05, 0.16).set_trans(Tween.TRANS_SINE)
			tw.tween_property(s, "rotation", 0.0, 0.22).set_trans(Tween.TRANS_SINE)

## Kurzer blauer Lichtwisch über Rax' Visor.
func _visor_glint(s: Sprite2D) -> void:
	var g := Sprite2D.new()
	g.texture = SpriteFactory.circle(4, Color(0.6, 0.95, 1.0))
	g.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	g.position = s.position + Vector2(-14, -30)
	g.scale = Vector2(0.25, 0.7)
	g.material = Fx.additive(true)
	add_child(g)
	var tw := g.create_tween()
	tw.tween_property(g, "position:x", s.position.x + 14.0, 0.32).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(g, "scale", Vector2(1.1, 0.4), 0.32)
	tw.tween_property(g, "modulate:a", 0.0, 0.14)
	tw.tween_callback(g.queue_free)

## Kleine Ruhe-Geste eines Bosses (drohender als bei den Helden).
func _boss_antic(e: Dictionary) -> void:
	var s: Sprite2D = e["sprite"]
	var base: Vector2 = s.get_meta("base_scale", s.scale)
	match randi() % 3:
		0:  # Drohend das Gewicht verlagern + tiefes Grollen + Augen aufflammen.
			AudioManager.play_sfx("growl")
			_boss_eye_flare(e)
			var tw := create_tween()
			tw.tween_property(s, "rotation", 0.09, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tw.tween_property(s, "rotation", -0.07, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tw.tween_property(s, "rotation", 0.0, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		1:  # Schnauben: kräftiger Dunststoß aus dem Maul + Augen kurz heller.
			_boss_snort(e)
		2:  # Schulterrollen: schwerer Squash mit kleinem Bodenbeben.
			var tw := create_tween()
			tw.tween_property(s, "scale", base * Vector2(1.04, 0.95), 0.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			tw.tween_property(s, "scale", base * Vector2(0.98, 1.03), 0.22)
			tw.tween_property(s, "scale", base, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_shake_camera(0.4)

## Boss-Augen kurz hell auflodern lassen (nutzt das im Setup abgelegte "eyes").
func _boss_eye_flare(e: Dictionary) -> void:
	var s: Sprite2D = e["sprite"]
	if s.has_meta("eyes") and is_instance_valid(s.get_meta("eyes")):
		var ey: Sprite2D = s.get_meta("eyes")
		var tw := create_tween()
		tw.tween_property(ey, "modulate:a", 1.0, 0.15)
		tw.tween_property(ey, "modulate:a", 0.55, 0.5)

## Schnauben: kurzer, kräftiger Rauchstoß aus dem Maul (Themenfarbe) + Grollen
## + Augen-Flackern + kleiner Kopf-Ruck.
func _boss_snort(e: Dictionary) -> void:
	var s: Sprite2D = e["sprite"]
	AudioManager.play_sfx("growl")
	_boss_eye_flare(e)
	var face: Vector2 = Figures.anchor(e["id"], "idle", 0, "face") + Vector2(8, 12)
	var ember: Color = _style()["ember"]
	var puff := CPUParticles2D.new()
	puff.position = face
	puff.one_shot = true
	puff.explosiveness = 0.85
	puff.amount = 9
	puff.lifetime = 0.7
	puff.direction = Vector2(1, 0.25)
	puff.spread = 22.0
	puff.gravity = Vector2(6, -8)
	puff.initial_velocity_min = 8.0
	puff.initial_velocity_max = 18.0
	puff.scale_amount_min = 0.012
	puff.scale_amount_max = 0.026
	puff.color = Color(ember.r, ember.g, ember.b, 0.42)
	puff.texture = SpriteFactory.particle("smoke_07")
	puff.emitting = true
	s.add_child(puff)
	puff.create_tween().tween_callback(puff.queue_free).set_delay(1.1)
	var tw := create_tween()
	tw.tween_property(s, "rotation", -0.05, 0.1).set_trans(Tween.TRANS_SINE)
	tw.tween_property(s, "rotation", 0.0, 0.25).set_trans(Tween.TRANS_SINE)

## Eigenbewegung je Figur, im Pixelraster gerechnet (Fx.UNIT_SHADER_CODE):
##   breathe  Heben und Senken des Körpers in Kunstpixeln, rate = Atemzüge/s
##   sway     Schwanken des Oberkörpers, hem = Wehen von Saum, Tentakeln, Schweif
##   wobble   Wabbeln (Breite gegen Höhe), jitter = Motorzittern
const UNIT_MOTION := {
	"schlammschleim": {"wobble": 0.05, "rate": 0.8},
	"qualmgeist": {"hem": 2.0, "sway": 2.0, "rate": 0.40},
	"gierschlund": {"wobble": 0.03, "rate": 0.6},
	"paragraphengeist": {"hem": 2.0, "sway": 2.0, "rate": 0.36},
	"wutgeist": {"hem": 2.0, "sway": 2.0, "jitter": 1.0, "rate": 0.6},
	"schlaeger": {"jitter": 1.0, "rate": 0.9},
	"grauschemen": {"hem": 3.0, "sway": 2.0, "rate": 0.32},
	"boss": {"jitter": 1.0, "rate": 0.30},
}

## Gegner, die schweben statt zu stehen — nur sie wippen im Leerlauf.
const FLOATERS := ["qualmgeist", "wutgeist", "grauschemen", "paragraphengeist"]

## Kantenlicht der Figuren: die Leitfarbe der Arena, zurückgenommen.
func _rim_color() -> Color:
	var c: Color = THEME_STYLE[arena_theme]["banner"]
	return Color(c.r, c.g, c.b, 0.34)

## Baut einen Gegner samt Schatten und Aura und liefert seinen
## Kampf-Eintrag. Eigene Funktion, damit Bosse mitten im Kampf Verstärkung
## rufen können (Die Stille, siehe BattleBossCine._boss4_phase).
func _make_enemy(id: String, home: Vector2) -> Dictionary:
	var def: Dictionary = GameState.ENEMIES[id]
	var is_boss: bool = def.get("boss", false)
	var mul := GameState.enemy_multiplier(def.get("tier", 0))
	# Schwierigkeit: Bosse und normale Gegner bekommen ihren Faktor aus
	# GameState.BOSS_TUNING bzw. MOB_TUNING obendrauf.
	var tune: Dictionary = GameState.boss_tuning(id) if is_boss else GameState.MOB_TUNING
	var place: Array = tune["place"][mini(GameState.bosses_defeated_count(), 2)] if tune.has("place") else [1.0, 1.0]
	var e_hp: int = int(round(def["hp"] * mul * float(tune["hp"]) * float(place[0])))
	var e_atk: int = int(round(def["atk"] * mul * float(tune["atk"]) * float(place[1])))
	var e_def: int = int(round(def["def"] * mul))
	var e_gold: int = int(round(def["gold"] * mul))
	var e_xp: int = int(round(def.get("xp", 0) * mul))
	var s := Sprite2D.new()
	s.texture = Figures.picture(def["sprite"], "idle", 0)
	s.set_meta("base_scale", s.scale)
	# Der Aufstellungspunkt meint die Bodenlinie: 132 px (Boss) bzw. 70 px
	# darunter stehen die Füße, gleich wie hoch das Bild der Figur ist.
	var foot := Figures.foot(s.texture)
	home.y += (132.0 if is_boss else 70.0) - foot
	s.position = home - Vector2(500, 0)
	var um := Fx.unit_material(_rim_color())
	Fx.set_motion(um, UNIT_MOTION.get(def["sprite"], {}))
	s.material = um
	s.set_meta("unit_mat", true)
	# Nur Geister und Schwebende wippen noch; wer Beine hat, steht.
	if not is_boss and not (def["sprite"] in FLOATERS):
		s.set_meta("bob_amp", 0.0)
	var refl: Sprite2D
	var mist: CPUParticles2D = null
	if is_boss:
		_attach_shadow(s, 20, 5, foot)
		_attach_glow_pool(s, foot, _palette()["pool_enemy"])
		refl = _attach_cast_shadow(s, foot)
		_attach_boss_aura(s, def["theme"])
		_attach_boss_life(s, def["theme"], def["sprite"])
		# Träges Gewichts-Schwanken — der Koloss steht nie ganz still.
		var sway := create_tween().set_loops()
		sway.tween_property(s, "rotation", 0.015, 2.2) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		sway.tween_property(s, "rotation", -0.015, 2.2) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		_attach_shadow(s, 11, 3, foot)
		_attach_glow_pool(s, foot, _palette()["pool_enemy"])
		refl = _attach_cast_shadow(s, foot)
		mist = _attach_menace(s, home, foot)
	# Grundtönung: normale Monster stehen einen Hauch dunkler. Treffer und Wut
	# kehren über das Meta "tint" dorthin zurück.
	var tint := Color.WHITE if is_boss else Color(0.96, 0.94, 0.98)
	s.modulate = tint
	s.set_meta("tint", tint)
	add_child(s)
	return {"anim": "idle", "lock": "", "pace": randf_range(0.85, 1.2), "name": def["name"], "hp": e_hp, "max_hp": e_hp,
		"atk": e_atk, "def": e_def, "gold": e_gold, "xp": e_xp,
		"sprite": s, "home": home, "alive": true, "is_boss": is_boss,
		"id": def["sprite"], "frame": 0.0, "acts": 0, "enraged": false, "refl": refl,
		"proj": def.get("proj", ""), "mist": mist,
		"attack_line": def.get("attack_line", ""),
		"special": def.get("special", {}),
		# Boss-Mechanik: ENEMIES-Schlüssel, laufende Aufladung, Signaturzähler,
		# Goldschild (absorbiert Schaden), Mauer (Treffer bis zum Bruch).
		"key": id, "charge": "", "sig": 0, "shield": 0, "wall": 0}

## Bildnummern je Sekunde: ruhiges Atmen und Schleifen in Aktion (Deckung, Jubel).
const BREATH_PACE := 2.1
const LOOP_PACE := 6.5

## Lässt eine Figur atmen, jede in ihrem eigenen Takt ("pace"). Bildfolgen mit
## eigenem Ablauf (Schlag, Treffer, Zusammenbruch) tragen sich in "lock" ein und
## werden hier nicht angerührt.
func _breathe(u: Dictionary, delta: float) -> void:
	var anim: String = u["anim"]
	if u["lock"] == anim or not is_instance_valid(u["sprite"]):
		return
	if u["data"]["hp"] <= 0 if u.has("data") else not u["alive"]:
		return
	if is_same(u, wolf) and anim in ["idle", "weak"]:   # so matt wie Helen
		anim = "weak" if heroes[0]["data"]["hp"] * 4 <= heroes[0]["data"]["max_hp"] else "idle"
		u["anim"] = anim
	var rate: float = u["pace"] * (BREATH_PACE if anim == "idle" else LOOP_PACE)
	_show(u, anim, fposmod(u["frame"] + delta * rate, float(Figures.frames(_sheet_id(u), anim))))

## Die 3D-Bühne folgt jeder Kamerabewegung (Schwenk, Beben, Zoom).
func _process(delta: float) -> void:
	if arena != null and is_instance_valid(cam):
		arena.follow(cam)
	if breathing:
		for u: Dictionary in heroes + enemies + [wolf]:
			_breathe(u, delta)
	if not later.is_empty() and ui_state in ["menu", "target"] and Engine.get_process_frames() % 2 == 0:
		Fx.fetch(later.pop_front())
