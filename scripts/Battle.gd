class_name Battle
extends BattleEnemyActions
## Rundenbasierter Kampf im Seitenformat (Helden rechts, Gegner links).
## Diese Datei enthaelt den Ablauf: _ready, Rundenschleife, Heldenzug,
## Faehigkeiten-Menue, Sieg/Niederlage sowie die Screenshot-Showcases.
## Teil der Battle-Vererbungskette (siehe CLAUDE.md):
## BattleBase > BattleFx > BattleStage > BattleUi > BattleBossCine > BattleDamage
## > BattleHeroActions > BattleRaxActions > BattleSummons > BattleEnemyActions > Battle

func _ready() -> void:
	for id in enemy_ids:
		if GameState.ENEMIES[id].get("boss", false):
			boss_def = GameState.ENEMIES[id]
	_build_scene()
	_build_ui()
	if OS.get_environment("SPELLSHOT") != "":
		_spell_showcase()
	elif OS.get_environment("BOSSSHOT") != "":
		_boss_showcase()
	elif OS.get_environment("MENUSHOT") != "":
		_menu_showcase()
	else:
		_run_battle()

## Debug: öffnet Milos volle Fähigkeitenliste (mit gesperrten Einträgen) und
## fährt sie per Tastatur rauf und runter — prüft Auto-Scroll + Überspringen
## gesperrter Einträge. env MENUSHOT=Zielordner.
func _menu_showcase() -> void:
	var dir := OS.get_environment("MENUSHOT")
	for i in heroes.size():
		heroes[i]["bob"] = _idle_bob(heroes[i]["sprite"], 2.0)
	# Milo hat die längste Liste (5? bzw. 2 aktiv + 3 gesperrte Summons + Ult + Zurück).
	_ability_menu(heroes[1])  # bewusst NICHT awaiten: öffnet das Menü und wartet
	await get_tree().create_timer(0.35).timeout
	_snap(dir, "menu_top")
	for i in 7:
		_menu_move(1)
		await get_tree().create_timer(0.16).timeout
		_snap(dir, "menu_down_%d" % i)
	for i in 7:
		_menu_move(-1)
		await get_tree().create_timer(0.16).timeout
		_snap(dir, "menu_up_%d" % i)
	get_tree().quit()

## Debug: filmt Angriffe als Bildstreifen (alle FILM_STEP Sekunden ein Bild),
## damit sich Bewegungsabläufe beurteilen lassen. env SPELLSHOT=Zielordner für
## Helden und Monster, BOSSSHOT für den Boss; SPELLONLY=attack,gun wählt aus.
const FILM_STEP := 0.11
var _filming := false

func _film(dir: String, shot: String) -> void:
	_filming = true
	var pics: Array[Image] = []
	while _filming and pics.size() < 80:
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if img != null:
			img.convert(Image.FORMAT_RGB8)
			img.resize(384, 216, Image.INTERPOLATE_BILINEAR)
			pics.append(img)
		await get_tree().create_timer(FILM_STEP, true, false, true).timeout
	if pics.is_empty() or not DirAccess.dir_exists_absolute(dir):
		return
	var cols := 5
	var sheet := Image.create(384 * cols, 216 * ceili(pics.size() / float(cols)), false, Image.FORMAT_RGB8)
	for k in pics.size():
		sheet.blit_rect(pics[k], Rect2i(0, 0, 384, 216), Vector2i((k % cols) * 384, (k / cols) * 216))
	sheet.save_png(dir + "/" + shot + ".png")

func _run_showcase(dir: String, acts: Dictionary) -> void:
	for u in heroes + enemies:
		(u["sprite"] as Sprite2D).position = u["home"]
		(u["sprite"] as Sprite2D).modulate.a = 1.0
	_start_idle_animations()
	for h in heroes:
		h["data"]["mp"] = 99
	await get_tree().create_timer(0.6).timeout
	var only := OS.get_environment("SPELLONLY")
	for key: String in acts:
		if only != "" and not key in only.split(","):
			continue
		for u in heroes:
			u["data"]["hp"] = 999
			u["data"]["max_hp"] = 999
			u["status"] = {}
		for e in enemies:
			e["hp"] = 99999
			e["max_hp"] = 99999
		_film(dir, key)
		await (acts[key] as Callable).call()
		await get_tree().create_timer(0.25).timeout
		_filming = false
		await get_tree().create_timer(0.35).timeout
	get_tree().quit()

func _boss_showcase() -> void:
	var e: Dictionary = enemies[0]
	if boss_bar_holder != null:
		boss_bar_holder.modulate.a = 1.0
	round_no = 1
	boss_def = boss_def.duplicate()
	boss_def["intro"] = []   # der Wortwechsel gehört nicht in den Film
	_run_showcase(OS.get_environment("BOSSSHOT"), {
		"boss_entrance": func(): await _boss_entrance(),
		"boss_attack": func(): await _boss_attack(e, heroes[0]); _rest(e),
		"boss_attack2": func(): await _boss_attack(e, heroes[2]); _rest(e),
		"boss_sig": func(): await _boss_signature(e, heroes); _rest(e),
		"boss_sig2": func(): await _boss_signature(e, heroes); _rest(e),
		"boss_charge": func(): await _boss_charge(e, "aoe"); e["charge"] = ""; _end_charge_fx(e); _refresh_boss_note(e),
		"boss_aoe": func(): await _boss_aoe(e, heroes); _rest(e),
		"boss_ult": func(): await _boss_ultimate(e, heroes, 0); _rest(e),
		"boss_ult2": func(): await _boss_ultimate(e, heroes, 1); _rest(e),
		"boss_rage": func(): await _boss_enrage(e),
		"boss_death": func(): await _boss_death(e),
	})

func _spell_showcase() -> void:
	var ab := func(i: int, k: int) -> Dictionary: return heroes[i]["data"]["abilities"][k]
	var sm := func(k: int) -> Dictionary: return heroes[1]["data"]["summons"][k]
	var acts := {
		"attack": func(): await _hero_attack(heroes[0], enemies[2]),
		"whirl": func(): await _whirl_all(heroes[0], ab.call(0, 0)),
		"stormcut": func(): await _storm_cut(heroes[0], ab.call(0, 1), enemies[1]),
		"pierce": func(): await _pierce(heroes[0], ab.call(0, 2), enemies[1]),
		"dance": func(): await _blade_dance(heroes[0], ab.call(0, 3), enemies[1]),
		"bladestorm": func(): await _blade_storm(heroes[0], ab.call(0, 4)),
		"starblade": func(): await _ultimate_serena(heroes[0]),
		"staff": func(): await _hero_attack(heroes[1], enemies[2]),
		"fireball": func(): await _fireball(heroes[1], ab.call(1, 0), enemies[0]),
		"heal": func(): await _heal_ally(heroes[1], ab.call(1, 1), heroes[0]),
		"meteor": func(): await _meteor_rain(heroes[1], ab.call(1, 2)),
		"ifrit": func(): await _summon_ifrit(heroes[1], sm.call(0)),
		"leviathan": func(): await _summon_leviathan(heroes[1], sm.call(1)),
		"bahamut": func(): await _summon_bahamut(heroes[1], sm.call(2)),
		"gun": func(): await _rax_gun(heroes[2], enemies[1]),
		"laser": func(): await _laser(heroes[2], ab.call(2, 0), enemies[1]),
		"repair": func(): await _repair_ally(heroes[2], ab.call(2, 1), heroes[1]),
		"rockets": func(): await _rocket_all(heroes[2], ab.call(2, 2)),
		"nuke": func(): await _nuke(heroes[2], ab.call(2, 3)),
		"lance": func(): await _plasma_lance(heroes[2], ab.call(2, 4), enemies[1]),
		"orbital": func(): await _ultimate_rax(heroes[2]),
	}
	for i in enemies.size():
		var e: Dictionary = enemies[i]
		acts["foe%d" % i] = func():
			if e["proj"] != "":
				await _enemy_ranged(e, heroes[i % 3])
			else:
				await _enemy_melee(e, heroes[i % 3])
			_rest(e)
		acts["foe%d_special" % i] = func(): await _enemy_special(e, heroes); _rest(e)
	_run_showcase(OS.get_environment("SPELLSHOT"), acts)

func _snap(dir: String, shot_name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir + "/" + shot_name + ".png")

func _run_battle() -> void:
	# Gestaffelter Einmarsch: alle gleiten nacheinander eingeblendet an ihre
	# Position, dann beginnt das Idle-Wippen.
	await get_tree().create_timer(0.15).timeout
	var units: Array = heroes + enemies
	for i in units.size():
		var u: Dictionary = units[i]
		var s: Sprite2D = u["sprite"]
		s.modulate.a = 0.0
		# Der Boss marschiert nicht ein — er bekommt seinen großen Auftritt.
		if u.get("is_boss", false):
			s.position = u["home"]
			continue
		get_tree().create_timer(0.02 + i * 0.09).timeout.connect(_march_in.bind(u))
	await get_tree().create_timer(0.75 + units.size() * 0.09).timeout
	for i in heroes.size():
		heroes[i]["bob"] = _idle_bob(heroes[i]["sprite"], 2.0 + i * 0.3)
	for i in enemies.size():
		if not enemies[i]["is_boss"]:
			enemies[i]["bob"] = _idle_bob(enemies[i]["sprite"], 1.6 + i * 0.25)
	_start_idle_animations()
	_start_idle_antics()
	_camera_idle()
	if not boss_def.is_empty():
		await _boss_entrance()
	else:
		_say("Monsters attack!")
	await get_tree().create_timer(0.9).timeout
	while true:
		round_no += 1
		for h in heroes:
			if h["data"]["hp"] <= 0 or not _any_enemy_alive():
				continue
			# Gift zehrt, Statuszähler laufen ab — vor der Befehlswahl.
			await _tick_status(h)
			# Nur wer dran ist, steht in voller Farbe da — alle anderen sind
			# ausgegraut. Das ersetzt den früheren Pfeil über der Figur.
			for other in heroes:
				_set_spent(other, other != h)
			_ready_pose(h, true)
			var fled: bool = await _hero_turn(h)
			_ready_pose(h, false)
			_set_spent(h, true)
			if fled:
				finished.emit(true)
				return
			if not _any_enemy_alive():
				await _victory()
				return
		# Die Gegner sind am Zug — dann ist kein Held mehr "verbraucht".
		for h in heroes:
			_set_spent(h, false)
		for e in enemies:
			if not e["alive"]:
				continue
			# Bosse handeln mehrfach pro Runde (GameState.BOSS_TUNING).
			var acts: int = int(GameState.boss_tuning(e["key"])["actions"]) if e["is_boss"] else 1
			for slot in acts:
				if not e["alive"] or not GameState.party_alive():
					break
				await _enemy_turn(e, slot, slot == acts - 1)
			if not GameState.party_alive():
				await _defeat()
				return

## Einmarsch: Helden laufen in ihre Stellung, Gegner setzen in zwei Sprüngen
## heran, Schwebende gleiten.
func _march_in(u: Dictionary) -> void:
	var s: Sprite2D = u["sprite"]
	create_tween().tween_property(s, "modulate:a", 1.0, 0.25)
	if u.has("data"):
		_sprint(u, u["home"], 0.55)
		return
	var from := s.position
	var home: Vector2 = u["home"]
	var hop: float = 6.0 if u["id"] in FLOATERS else 30.0
	var tw := create_tween()
	tw.tween_method(func(t: float):
		s.position = from.lerp(home, t) - Vector2(0, absf(sin(t * TAU)) * hop), 0.0, 1.0, 0.6) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		_body(u, [[4.0, 0.16, 0.06], [0.0, -0.05, 0.10], [0.0, 0.0, 0.12]])
		_step_dust(home + Vector2(0, Figures.foot(s.texture))))

func _hero_turn(h: Dictionary) -> bool:
	var d: Dictionary = h["data"]
	# Zu Beginn des eigenen Zuges verfällt die Deckung des letzten Zuges.
	_end_defend(h)
	var silenced := _has_status(h, "silenced")
	var tries := 0
	while true:
		# Balancing-Bot: Zug vorausplanen. Scheitert ein Plan zweimal (z. B. an
		# einer Regel, die der Bot nicht kennt), geht er als Notnagel in Deckung.
		if auto_mode != "":
			tries += 1
			auto_queue = _bot_plan(h) if tries <= 2 else [2]
		var cmd: int = await _menu([d["name"] + ":  Attack",
			"Ability (sealed)" if silenced else "Ability",
			"Defend", "Item", "Flee"], h, [1] if silenced else [])
		match cmd:
			0:
				var t := await _pick_enemy()
				if t < 0: continue
				_pause_bob(h)
				# Rax feuert statt eines Nahkampfschlags sein MG auf das Ziel.
				if h["data"]["id"] == "rax":
					await _rax_gun(h, enemies[t])
				else:
					await _hero_attack(h, enemies[t])
				_resume_bob(h, 2.0)
				return false
			1:
				if silenced:
					_say("%s is silenced — abilities are sealed!" % d["name"])
					AudioManager.play_sfx("error")
					continue
				var used_ab: bool = await _ability_menu(h)
				if used_ab: return false
			2:
				await _defend(h)
				return false
			3:
				var used: bool = await _item_menu(h)
				if used: return false
			4:
				_say("Trying to flee ...")
				await get_tree().create_timer(0.6).timeout
				if randf() < 0.6:
					_say("Got away safely!")
					AudioManager.play_sfx("flee")
					await get_tree().create_timer(0.8).timeout
					return true
				_say("Couldn't escape!")
				await get_tree().create_timer(0.7).timeout
				return false
	return false

## Verteidigen: Der Held greift diesen Zug nicht an, geht in Deckung und nimmt
## bis zum nächsten eigenen Zug deutlich weniger Schaden. Ein schimmerndes
## Schild bleibt als Anzeige vor ihm stehen.
func _defend(h: Dictionary) -> void:
	h["defending"] = true
	# Deckungspose hält bis zum nächsten eigenen Zug.
	_pose(h, "block", 6.0)
	# Deckung ist kein verlorener Zug: wer sich sammelt, gewinnt etwas MP zurück.
	var hd: Dictionary = h["data"]
	var regain := mini(maxi(int(hd["max_mp"] * 0.12), 2), hd["max_mp"] - hd["mp"])
	hd["mp"] += regain
	if regain > 0:
		_float_text((h["sprite"] as Sprite2D).position + Vector2(0, -30), "+%d MP" % regain,
			Color(0.55, 0.7, 1.0), 22)
		_refresh_party()
	_say("%s takes cover and gathers focus — the next hit will be softened." % hd["name"])
	AudioManager.play_sfx("charge")
	var s: Sprite2D = h["sprite"]
	var base: Vector2 = s.get_meta("base_scale", s.scale)
	# Kurze Brems-/Duck-Pose: leicht zurück, breiter Stand.
	var tw := create_tween()
	tw.tween_property(s, "scale", base * Vector2(1.1, 0.9), 0.15).set_trans(Tween.TRANS_SINE)
	tw.tween_property(s, "scale", base, 0.2).set_trans(Tween.TRANS_SINE)
	# Schild vor dem Helden (zur Gegnerseite = links) — additives Wappenschild.
	_end_defend_node(h)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var shield := Node2D.new()
	var pts := PackedVector2Array([Vector2(-11, -14), Vector2(11, -14),
		Vector2(11, 4), Vector2(0, 16), Vector2(-11, 4)])
	var body := Polygon2D.new()
	body.polygon = pts
	body.color = Color(0.35, 0.65, 1.0, 0.45)
	shield.add_child(body)
	var edge := Line2D.new()
	edge.points = pts
	edge.closed = true
	edge.width = 2.0
	edge.default_color = Color(0.75, 0.9, 1.0)
	shield.add_child(edge)
	shield.material = mat
	shield.scale = Vector2(2.3, 2.3)
	shield.modulate = Color(1, 1, 1, 0.0)
	var fh := Figures.foot(s.texture) * s.scale.y
	shield.position = s.position + Vector2(-fh * 0.55, -fh * 0.3)
	shield.z_index = 3
	add_child(shield)
	h["guard"] = shield
	var st := shield.create_tween().set_loops()
	st.tween_property(shield, "modulate:a", 0.9, 0.5).set_trans(Tween.TRANS_SINE)
	st.tween_property(shield, "modulate:a", 0.5, 0.5).set_trans(Tween.TRANS_SINE)
	_burst(shield.position, Color(0.6, 0.85, 1.0), 10, 90)
	await get_tree().create_timer(0.6).timeout

## Untermenü: Fähigkeiten, Beschwörungen (Milo) oder die Ultimative wählen.
func _ability_menu(h: Dictionary) -> bool:
	var d: Dictionary = h["data"]
	var abilities: Array = d["abilities"]
	var summons: Array = d.get("summons", [])
	var ult: Dictionary = d.get("ultimate", {})
	var has_ult: bool = not ult.is_empty()
	var entries := []
	var dim := []
	for ab in abilities:
		if not GameState.skill_unlocked(d, ab):
			dim.append(entries.size())
			entries.append("%s — %s" % [ab["name"], GameState.skill_lock_hint(d, ab)])
		elif ab.get("once", false) and _once_used(h, ab):
			dim.append(entries.size())
			entries.append("%s — already used" % ab["name"])
		else:
			entries.append("%s (%d MP) — %s" % [ab["name"], ab["cost"], ab["desc"]])
	for sm in summons:
		if not GameState.skill_unlocked(d, sm):
			dim.append(entries.size())
			entries.append("◈ %s — %s" % [sm["name"], GameState.skill_lock_hint(d, sm)])
		elif sm.get("once", false) and _once_used(h, sm):
			dim.append(entries.size())
			entries.append("◈ %s — already summoned" % sm["name"])
		else:
			entries.append("◈ %s (%d MP) — %s" % [sm["name"], sm["cost"], sm["desc"]])
	var ult_idx := -1
	if has_ult:
		ult_idx = entries.size()
		entries.append("★ %s — %s" % [ult["name"],
			"already used" if h["ult_used"] else ult["desc"]])
	entries.append("Back")
	var pick: int = await _menu(entries, h, dim)
	if pick < 0:  # B/X = Zurück
		return false
	if pick >= abilities.size() and pick < abilities.size() + summons.size():
		var sm: Dictionary = summons[pick - abilities.size()]
		if not GameState.skill_unlocked(d, sm):
			_say("%s is still %s!" % [sm["name"], GameState.skill_lock_hint(d, sm)])
			AudioManager.play_sfx("error")
			return false
		if sm.get("once", false) and _once_used(h, sm):
			_say("%s has already been summoned this battle!" % sm["name"])
			AudioManager.play_sfx("error")
			return false
		if d["mp"] < sm["cost"]:
			_say("Not enough MP!")
			AudioManager.play_sfx("error")
			return false
		d["mp"] -= sm["cost"]
		if sm.get("once", false):
			_mark_once_used(h, sm)
		_refresh_party()
		match sm["id"]:
			"ifrit": await _summon_ifrit(h, sm)
			"leviathan": await _summon_leviathan(h, sm)
			"bahamut": await _summon_bahamut(h, sm)
		return true
	if has_ult and pick == ult_idx:
		if h["ult_used"]:
			_say("Your ultimate power is already spent this battle!")
			AudioManager.play_sfx("error")
			return false
		h["ult_used"] = true
		match d["id"]:
			"serena": await _ultimate_serena(h)
			"rax": await _ultimate_rax(h)
		return true
	if pick >= abilities.size():  # „Zurück"
		return false
	var ab: Dictionary = abilities[pick]
	if not GameState.skill_unlocked(d, ab):
		_say("%s is still %s!" % [ab["name"], GameState.skill_lock_hint(d, ab)])
		AudioManager.play_sfx("error")
		return false
	if ab.get("once", false) and _once_used(h, ab):
		_say("%s is already spent this battle!" % ab["name"])
		AudioManager.play_sfx("error")
		return false
	if d["mp"] < ab["cost"]:
		_say("Not enough MP!")
		AudioManager.play_sfx("error")
		return false
	if ab.get("once", false):
		_mark_once_used(h, ab)
	match ab["target"]:
		"all":
			d["mp"] -= ab["cost"]
			_refresh_party()
			_pause_bob(h)
			match ab["kind"]:
				"rocket": await _rocket_all(h, ab)
				"nuke": await _nuke(h, ab)
				"meteor": await _meteor_rain(h, ab)
				"bladestorm": await _blade_storm(h, ab)
				_: await _whirl_all(h, ab)
			_resume_bob(h, 2.0)
		"one":
			var t: int = await _pick_enemy()
			if t < 0: return false
			d["mp"] -= ab["cost"]
			_refresh_party()
			_pause_bob(h)
			match ab["kind"]:
				"magic": await _fireball(h, ab, enemies[t])
				"beam": await _laser(h, ab, enemies[t])
				"dance": await _blade_dance(h, ab, enemies[t])
				"stormcut": await _storm_cut(h, ab, enemies[t])
				"lance": await _plasma_lance(h, ab, enemies[t])
				_: await _pierce(h, ab, enemies[t])
			_resume_bob(h, 2.0)
		"ally":
			var a: int = await _menu(_ally_entries(), h)
			if a < 0:  # B/X = Zurück, ohne MP zu verbrauchen
				return false
			# Gefallene holt nur ein Revive zurück; Isolierte erreicht nichts.
			if heroes[a]["data"]["hp"] <= 0:
				_say("%s has fallen — only a Revive can help now." % heroes[a]["data"]["name"])
				AudioManager.play_sfx("error")
				return false
			if _has_status(heroes[a], "isolated"):
				_say("%s is cut off — nothing gets through!" % heroes[a]["data"]["name"])
				AudioManager.play_sfx("error")
				return false
			d["mp"] -= ab["cost"]
			_refresh_party()
			_pause_bob(h)
			if ab["kind"] == "repair":
				await _repair_ally(h, ab, heroes[a])
			else:
				await _heal_ally(h, ab, heroes[a])
			_resume_bob(h, 2.0)
			_cure_poison(heroes[a])
			_restore_if_revived(heroes[a])
	return true

func _victory() -> void:
	var gold := 0
	var xp := 0
	for e in enemies:
		gold += e["gold"]
		xp += e.get("xp", 0)
	GameState.gold += gold
	var level_ups: Array = GameState.award_xp(xp)
	AudioManager.play_music("victory")
	_victory_banner()
	if not boss_def.is_empty():
		_say("%s is defeated!  %d gold, %d XP!" % [boss_def["name"], gold, xp])
	else:
		_say("Victory!  Looted %d gold and %d XP!" % [gold, xp])
	# Münzregen über den Helden
	for i in 14:
		var coin := Sprite2D.new()
		coin.texture = SpriteFactory.circle(4, Color(1.0, 0.85, 0.25))
		coin.position = Vector2(randf_range(600, 820), randf_range(-40, 60))
		add_child(coin)
		var ct := create_tween()
		ct.tween_interval(randf_range(0.0, 0.5))
		ct.tween_property(coin, "position:y", 360.0, randf_range(0.5, 0.9)) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		ct.tween_property(coin, "modulate:a", 0.0, 0.25)
		ct.tween_callback(coin.queue_free)
	# Siegesjubel: die Überlebenden hüpfen zweimal mit Squash-Landung und recken
	# triumphierend die Waffe. Bob vorher anhalten, damit die Sprünge sauber von
	# der Grundhöhe (home.y) starten statt gegen das Wippen zu kämpfen.
	for h in heroes:
		if h["data"]["hp"] <= 0:
			continue
		_pause_bob(h)
		_pose(h, "cheer", 1.4)   # Arme hoch, solange die Sprünge laufen
		var s: Sprite2D = h["sprite"]
		var base: Vector2 = s.get_meta("base_scale", s.scale)
		var home_y: float = h["home"].y
		var tw := create_tween()
		for j in 2:
			tw.tween_property(s, "position:y", home_y - 34.0, 0.22) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(s, "scale", base * Vector2(0.95, 1.07), 0.22)
			tw.tween_property(s, "position:y", home_y, 0.24) \
				.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(s, "scale", base, 0.24) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(2.0).timeout
	# Stufenaufstiege feiern (heilt voll, LP/MP-Leisten aktualisieren).
	if not level_ups.is_empty():
		_refresh_party()
		for up in level_ups:
			AudioManager.play_sfx("heal")
			_say("%s reaches level %d!" % [up["name"], up["level"]])
			for h in heroes:
				if h["data"]["name"] == up["name"]:
					_sparkle(h["sprite"].position, Color(1.0, 0.92, 0.4))
					_cast_circle(h["sprite"].position + Vector2(0, 40), Color(1.0, 0.9, 0.45))
			await get_tree().create_timer(1.5).timeout
			if up.has("unlock"):
				AudioManager.play_sfx("summon")
				_say("%s can now summon %s!" % [up["name"], up["unlock"]])
				await get_tree().create_timer(1.8).timeout
	# Boss-Siege schalten den Fortschritt frei.
	if enemy_ids.has("boss4"):
		GameState.boss4_defeated = true
	elif enemy_ids.has("boss3"):
		GameState.boss3_defeated = true
		GameState.apply_blessing3()
		_refresh_party()
		AudioManager.play_sfx("heal")
		for h in heroes:
			_sparkle(h["sprite"].position, Color(1.0, 0.95, 0.7))
			_cast_circle(h["sprite"].position + Vector2(0, 40), Color(1.0, 0.95, 0.7))
		_say("The shadow scatters. Down in the courtyard, neighbors are talking again — the Blessing of United Hearts flows through you!")
		await get_tree().create_timer(2.4).timeout
		await _announce_unlocked_tier()
		if GameState.boss_defeated and GameState.boss2_defeated:
			_say("But the last plague brings no peace — in the north, a gray rift tears open without a sound.")
			await get_tree().create_timer(2.4).timeout
			_say("No bird sings near it anymore. What waits there neither hates nor loves: the Void.")
			await get_tree().create_timer(2.4).timeout
	elif enemy_ids.has("boss2"):
		GameState.boss2_defeated = true
		GameState.apply_blessing2()
		_refresh_party()
		AudioManager.play_sfx("heal")
		for h in heroes:
			_sparkle(h["sprite"].position, Color(1.0, 0.9, 0.4))
			_cast_circle(h["sprite"].position + Vector2(0, 40), Color(1.0, 0.9, 0.4))
		_say("The Prince's hoard flows back into the valley — field by field, house by house. The Blessing of Shared Prosperity strengthens you!")
		await get_tree().create_timer(2.4).timeout
		await _announce_unlocked_tier()
		if GameState.boss_defeated and GameState.boss3_defeated:
			_say("And in the north a gray rift tears open — the Void awaits.")
			await get_tree().create_timer(2.4).timeout
	elif enemy_ids.has("boss"):
		GameState.boss_defeated = true
		GameState.apply_blessing()
		_refresh_party()
		AudioManager.play_sfx("heal")
		for h in heroes:
			_sparkle(h["sprite"].position, Color(0.7, 1.0, 0.5))
			_cast_circle(h["sprite"].position + Vector2(0, 40), Color(0.7, 1.0, 0.5))
		_say("The sludge drains away, and for the first time in years the air smells of rain — the Blessing of Clear Water flows through you!")
		await get_tree().create_timer(2.4).timeout
		await _announce_unlocked_tier()
		if GameState.boss2_defeated and GameState.boss3_defeated:
			_say("And in the north a gray rift tears open — the Void awaits.")
			await get_tree().create_timer(2.4).timeout
	finished.emit(true)

## Verkündet die gerade freigeschaltete Fähigkeits-Stufe. Da die Siegel jetzt
## nach ANZAHL der Bosssiege fallen (nicht nach bestimmtem Boss), richtet sich
## die Meldung nach dem neuen Zählerstand — egal welcher Dungeon zuerst fiel.
func _announce_unlocked_tier() -> void:
	var n: int = GameState.bosses_defeated_count()
	var names := {
		1: "Focus Pierce, Rocket Salvo and Ifrit's Pact",
		2: "Blade Dance, Nuke and Leviathan's Pact",
		3: "Blade Storm, Plasma Lance and Bahamut's Pact",
	}
	if names.has(n):
		_say("A seal shatters — %s awaken!" % names[n])
		await get_tree().create_timer(2.4).timeout

## Großes „SIEG!“-Banner, das ins Bild ploppt.
func _victory_banner() -> void:
	var banner := Label.new()
	banner.text = "VICTORY!"
	banner.add_theme_font_size_override("font_size", 64)
	banner.add_theme_color_override("font_color", Color(1.0, 0.88, 0.25))
	banner.add_theme_color_override("font_outline_color", Color(0.35, 0.2, 0.0))
	banner.add_theme_constant_override("outline_size", 12)
	banner.custom_minimum_size = Vector2(960, 0)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.position = Vector2(0, 130)
	banner.pivot_offset = Vector2(480, 40)
	banner.scale = Vector2(0.2, 0.2)
	banner.modulate.a = 0.0
	ui_layer.add_child(banner)
	var tw := create_tween()
	tw.tween_property(banner, "modulate:a", 1.0, 0.15)
	tw.parallel().tween_property(banner, "scale", Vector2.ONE, 0.4) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.3)
	tw.tween_property(banner, "modulate:a", 0.0, 0.4)
	tw.tween_callback(banner.queue_free)

func _defeat() -> void:
	_say("The party has fallen ...")
	AudioManager.play_music("defeat")
	await get_tree().create_timer(2.5).timeout
	finished.emit(false)

## ---------- Balancing-Bot (env AUTOBATTLE, siehe Main._auto_series) ----------
## Liefert die Menü-Antworten für einen ganzen Heldenzug. Hauptmenü:
## 0 Attack, 1 Ability, 2 Defend, 3 Item. Fähigkeiten-Menü: erst die
## Fähigkeiten, dann die Beschwörungen, dann die Ultimative.
##   "smart" spielt wie ein aufmerksamer Mensch: holt Gefallene zurück, geht
##           bei angekündigten Großangriffen in Deckung, heilt rechtzeitig.
##   "naive" drischt nur drauf — damit lässt sich belegen, dass Taktik nötig ist.

## Geschätzte Wucht je Fähigkeitsart (Mehrfachtreffer stehen nicht in "power").
const BOT_SCORE := {"dance": 62, "pierce": 30, "lance": 48, "nuke": 50}

func _bot_plan(h: Dictionary) -> Array:
	if auto_mode != "smart":
		return _bot_offense(h, false)
	var d: Dictionary = h["data"]
	var inv: Dictionary = GameState.inventory
	# 1) Gefallene zurückholen.
	if inv.get("Revive", 0) > 0:
		for i in heroes.size():
			if heroes[i]["data"]["hp"] <= 0 and not _has_status(heroes[i], "isolated"):
				return _bot_item("Revive", i)
	var charging := false
	for e in enemies:
		if e["alive"] and String(e.get("charge", "")) != "":
			charging = true
	# 2) Heilen: schwächstes erreichbares Mitglied — vor einem Großangriff früher.
	var low := -1
	var low_ratio := 1.0
	for i in heroes.size():
		var hd: Dictionary = heroes[i]["data"]
		if hd["hp"] <= 0 or _has_status(heroes[i], "isolated"):
			continue
		var ratio := float(hd["hp"]) / float(hd["max_hp"])
		if ratio < low_ratio:
			low_ratio = ratio
			low = i
	# Vor einem Großangriff nur im Notfall heilen (wer in Deckung geht, übersteht
	# ihn auch angeschlagen) — sonst heilen sich alle gegenseitig, statt sich zu
	# schützen.
	if low >= 0 and low_ratio < (0.3 if charging else 0.4):
		var heal := _bot_heal(h, low)
		if not heal.is_empty():
			return heal
	# 3) Angekündigter Großangriff: in Deckung.
	if charging:
		return [2]
	# 4) Leere Zauberer füllen nach.
	if d["id"] != "serena" and d["mp"] < 5 and inv.get("Ether", 0) > 0:
		return _bot_item("Ether", heroes.find(h))
	return _bot_offense(h, true)

func _bot_item(item_name: String, target: int) -> Array:
	return [3, GameState.inventory.keys().find(item_name), target]

func _bot_heal(h: Dictionary, target: int) -> Array:
	var d: Dictionary = h["data"]
	if not _has_status(h, "silenced"):
		var abilities: Array = d["abilities"]
		for i in abilities.size():
			var ab: Dictionary = abilities[i]
			if ab["target"] == "ally" and GameState.skill_unlocked(d, ab) and d["mp"] >= ab["cost"]:
				return [1, i, target]
	var td: Dictionary = heroes[target]["data"]
	var inv: Dictionary = GameState.inventory
	if inv.get("Elixir", 0) > 0 and td["max_hp"] - td["hp"] > 60:
		return _bot_item("Elixir", target)
	if inv.get("Potion", 0) > 0:
		return _bot_item("Potion", target)
	if inv.get("Elixir", 0) > 0:
		return _bot_item("Elixir", target)
	return []

## Stärkster bezahlbarer Angriff. keep_reserve: Heiler behalten MP für eine Heilung.
func _bot_offense(h: Dictionary, keep_reserve: bool) -> Array:
	var d: Dictionary = h["data"]
	var alive := []
	for i in enemies.size():
		if enemies[i]["alive"]:
			alive.append(i)
	# Ziel: erst die Verstärkung (wenig LP), dann der Boss.
	var tgt: int = alive[0]
	for i: int in alive:
		if enemies[i]["hp"] < enemies[tgt]["hp"]:
			tgt = i
	var pick_target := [tgt] if alive.size() > 1 else []
	if _has_status(h, "silenced"):
		return [0] + pick_target
	var abilities: Array = d["abilities"]
	var summons: Array = d.get("summons", [])
	if not (d.get("ultimate", {}) as Dictionary).is_empty() and not h["ult_used"]:
		return [1, abilities.size() + summons.size()]
	var reserve := 0
	if keep_reserve:
		for ab: Dictionary in abilities:
			if ab["target"] == "ally" and GameState.skill_unlocked(d, ab):
				reserve = ab["cost"]
	for i in range(summons.size() - 1, -1, -1):
		var sm: Dictionary = summons[i]
		if GameState.skill_unlocked(d, sm) and not _once_used(h, sm) \
				and d["mp"] - sm["cost"] >= reserve:
			return [1, abilities.size() + i]
	var best := -1
	var best_score := 0.0
	for i in abilities.size():
		var ab: Dictionary = abilities[i]
		if ab["target"] == "ally" or not GameState.skill_unlocked(d, ab):
			continue
		if ab.get("once", false) and _once_used(h, ab):
			continue
		if d["mp"] - ab["cost"] < reserve:
			continue
		var score: float = float(BOT_SCORE.get(ab["kind"], ab["power"]))
		if ab["target"] == "all":
			score *= float(alive.size()) if alive.size() > 1 else 0.85
		# MP nicht verschleudern: teure Zauber müssen sich lohnen.
		score -= float(ab["cost"]) * 0.6
		if score > best_score:
			best_score = score
			best = i
	if best < 0:
		return [0] + pick_target
	if abilities[best]["target"] == "one":
		return [1, best] + pick_target
	return [1, best]
