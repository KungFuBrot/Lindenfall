class_name Battle
extends BattleBossUltimates
## Rundenbasierter Kampf im Seitenformat (Helden rechts, Gegner links).
## Diese Datei enthält den Ablauf: Rundenschleife, Heldenzug, Fähigkeiten-Menü,
## Sieg und Niederlage, Gegnerzug mit der Zuglogik der Bosse.
## Teil der Battle-Vererbungskette (siehe CLAUDE.md).

func _ready() -> void:
	for id in enemy_ids:
		if GameState.ENEMIES[id].get("boss", false):
			boss_def = GameState.ENEMIES[id]
	_build_scene()
	_build_ui()
	if BattleShowcase.wanted():
		var show := BattleShowcase.new()
		add_child(show)
		show.run(self)
	else:
		_run_battle()

func _run_battle() -> void:
	# Gestaffelter Einmarsch: alle gleiten nacheinander eingeblendet an ihre
	# Position, dann beginnt das Idle-Wippen.
	await _wait(0.15)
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
	await _wait(0.75 + units.size() * 0.09)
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
	await _wait(0.9)
	while true:
		round_no += 1
		for h in heroes:
			if h["data"]["hp"] <= 0 or _alive_enemies().is_empty():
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
			if _alive_enemies().is_empty():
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
				await _enemy_turn(e, slot == acts - 1)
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
			auto_queue = BattleBot.plan(self, h) if tries <= 2 else [2]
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
				await _wait(0.6)
				if randf() < 0.6:
					_say("Got away safely!")
					AudioManager.play_sfx("flee")
					await _wait(0.8)
					return true
				_say("Couldn't escape!")
				await _wait(0.7)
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
	shield.material = Fx.additive(true)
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
	await _wait(0.6)

## Sagt ab: Meldung und Fehlerton. Liefert false = der Zug ist nicht verbraucht.
func _refuse(text: String) -> bool:
	_say(text)
	AudioManager.play_sfx("error")
	return false

## Untermenü: Fähigkeiten, Beschwörungen (Milo) oder die Ultimative wählen.
func _ability_menu(h: Dictionary) -> bool:
	var d: Dictionary = h["data"]
	var abilities: Array = d["abilities"]
	var summons: Array = d.get("summons", [])
	var ult: Dictionary = d.get("ultimate", {})
	var has_ult: bool = not ult.is_empty()
	var entries := []
	var dim := []
	for ab: Dictionary in abilities + summons:
		var label: String = ("◈ " if summons.has(ab) else "") + ab["name"]
		if not GameState.skill_unlocked(ab):
			dim.append(entries.size())
			entries.append("%s — %s" % [label, GameState.skill_lock_hint(ab)])
		elif _once_used(h, ab):
			dim.append(entries.size())
			entries.append("%s — already %s" % [label, "summoned" if summons.has(ab) else "used"])
		else:
			entries.append("%s (%d MP) — %s" % [label, ab["cost"], ab["desc"]])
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
		if not GameState.skill_unlocked(sm):
			return _refuse("%s is still %s!" % [sm["name"], GameState.skill_lock_hint(sm)])
		if _once_used(h, sm):
			return _refuse("%s has already been summoned this battle!" % sm["name"])
		if d["mp"] < sm["cost"]:
			return _refuse("Not enough MP!")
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
			return _refuse("Your ultimate power is already spent this battle!")
		h["ult_used"] = true
		match d["id"]:
			"serena": await _ultimate_serena(h)
			"rax": await _ultimate_rax(h)
		return true
	if pick >= abilities.size():  # „Zurück"
		return false
	var ab: Dictionary = abilities[pick]
	if not GameState.skill_unlocked(ab):
		return _refuse("%s is still %s!" % [ab["name"], GameState.skill_lock_hint(ab)])
	if _once_used(h, ab):
		return _refuse("%s is already spent this battle!" % ab["name"])
	if d["mp"] < ab["cost"]:
		return _refuse("Not enough MP!")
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
				return _refuse("%s has fallen — only a Revive can help now." % heroes[a]["data"]["name"])
			if _has_status(heroes[a], "isolated"):
				return _refuse("%s is cut off — nothing gets through!" % heroes[a]["data"]["name"])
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
	_banner("VICTORY!", 64, Color(1.0, 0.88, 0.25), 130, 0.2, [0.15, 0.4, 1.3, 0.4], 12, Color(0.35, 0.2, 0.0))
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
	await _wait(2.0)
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
			await _wait(1.5)
	# Boss-Siege schalten den Fortschritt frei.
	if enemy_ids.has("boss4"):
		GameState.boss4_defeated = true
	for id: String in BOSS_REWARD:
		if enemy_ids.has(id):
			await _boss_reward(id)
	finished.emit(true)

## Was nach einem Bosssieg geschieht: Lichtfarbe, Meldung, und was die Gruppe
## sieht, wenn damit die dritte Plage gefallen ist.
const BOSS_REWARD := {
	"boss": {"glow": Color(0.7, 1.0, 0.5),
		"line": "The sludge drains away, and for the first time in years the air smells of rain — the Blessing of Clear Water flows through you!",
		"rift": ["And in the north a gray rift tears open — the Void awaits."]},
	"boss2": {"glow": Color(1.0, 0.9, 0.4),
		"line": "The Prince's hoard flows back into the valley — field by field, house by house. The Blessing of Shared Prosperity strengthens you!",
		"rift": ["And in the north a gray rift tears open — the Void awaits."]},
	"boss3": {"glow": Color(1.0, 0.95, 0.7),
		"line": "The shadow scatters. Down in the courtyard, neighbors are talking again — the Blessing of United Hearts flows through you!",
		"rift": ["But the last plague brings no peace — in the north, a gray rift tears open without a sound.",
			"No bird sings near it anymore. What waits there neither hates nor loves: the Void."]},
}

func _boss_reward(id: String) -> void:
	var reward: Dictionary = BOSS_REWARD[id]
	GameState.set(id + "_defeated", true)
	GameState.apply_blessing(id)
	_refresh_party()
	AudioManager.play_sfx("heal")
	for h in heroes:
		_sparkle(h["sprite"].position, reward["glow"])
		_cast_circle(h["sprite"].position + Vector2(0, 40), reward["glow"])
	_say(reward["line"])
	await _wait(2.4)
	await _announce_unlocked_tier()
	if GameState.bosses_defeated_count() == 3:
		for line: String in reward["rift"]:
			_say(line)
			await _wait(2.4)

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
		await _wait(2.4)

func _defeat() -> void:
	_say("The party has fallen ...")
	AudioManager.play_music("defeat")
	await _wait(2.5)
	finished.emit(false)

## ---------- Gegnerzüge ----------

## Ein Gegnerzug. last: letzte Aktion dieser Runde — Bosse handeln mehrfach und
## laden Großangriffe nur mit ihr auf, damit die Helden eine volle Runde Zeit
## zum Reagieren haben.
func _enemy_turn(e: Dictionary, last: bool) -> void:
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
		var handled: bool = await _boss_plan(e, alive_heroes, last)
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

## Entscheidet die Boss-Aktion. Rückgabe true = Aktion ist erledigt, false =
## der Aufrufer führt den gewöhnlichen Angriff aus.
##   1. Aufgeladenes wird mit der ERSTEN Aktion der Folgerunde entfesselt.
##   2. Mit der LETZTEN Aktion einer Runde wird aufgeladen: Ultimates in der
##      Wut-Phase, sonst jede zweite Runde der Flächenangriff.
##   3. Jede dritte freie Aktion ist der Signaturzug des Bosses.
func _boss_plan(e: Dictionary, targets: Array, last: bool) -> bool:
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
		var next := "aoe"
		if e["enraged"] and not e.get("ult_used", false):
			next = "ult1"
			e["ult_used"] = true
			e["ult_round"] = round_no
		elif e["enraged"] and not e.get("ult2_used", false) \
				and (round_no - int(e.get("ult_round", 0)) >= 3 or e["hp"] < e["max_hp"] * 0.2):
			next = "ult2"
			e["ult2_used"] = true
		await _boss_charge(e, next)
		return true
	e["sig"] = int(e.get("sig", 0)) + 1
	if int(e["sig"]) % 3 == 2:
		await _boss_signature(e, targets)
		return true
	return false
