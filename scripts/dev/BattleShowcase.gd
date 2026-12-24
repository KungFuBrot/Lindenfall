class_name BattleShowcase
extends Node
## Prüfaufnahmen: spielt einzelne Angriffe ohne Rundenschleife ab und filmt sie
## als Bildstreifen. Hängt als Kind im Kampf (siehe Battle._ready); die
## Umgebungsvariablen stehen in CLAUDE.md unter "Befehle".

const FILM_STEP := 0.11   # Sekunden zwischen zwei Bildern

var b: Battle
var _filming := false

static func wanted() -> bool:
	for key in ["SPELLSHOT", "BOSSSHOT", "MENUSHOT"]:
		if OS.get_environment(key) != "":
			return true
	return false

func run(battle: Battle) -> void:
	b = battle
	if OS.get_environment("SPELLSHOT") != "":
		_spell_showcase()
	elif OS.get_environment("BOSSSHOT") != "":
		_boss_showcase()
	else:
		_menu_showcase()

## Öffnet Milos volle Fähigkeitenliste (mit gesperrten Einträgen) und
## fährt sie per Tastatur rauf und runter — prüft Auto-Scroll + Überspringen
## gesperrter Einträge. env MENUSHOT=Zielordner.
func _menu_showcase() -> void:
	var dir := OS.get_environment("MENUSHOT")
	for i in b.heroes.size():
		b.heroes[i]["bob"] = b._idle_bob(b.heroes[i]["sprite"], 2.0)
	# Milo hat die längste Liste.
	b._ability_menu(b.heroes[1])  # bewusst NICHT awaiten: öffnet das Menü und wartet
	await b._wait(0.35)
	_snap(dir, "menu_top")
	for i in 7:
		b._menu_move(1)
		await b._wait(0.16)
		_snap(dir, "menu_down_%d" % i)
	for i in 7:
		b._menu_move(-1)
		await b._wait(0.16)
		_snap(dir, "menu_up_%d" % i)
	get_tree().quit()

## Filmt den ganzen Schirm als Bogen aus kleinen Bildern, bis _filming endet.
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
	for u in b.heroes + b.enemies + [b.wolf]:
		(u["sprite"] as Sprite2D).position = u["home"]
		(u["sprite"] as Sprite2D).modulate.a = 1.0
	b._start_idle_animations()
	for h in b.heroes:
		h["data"]["mp"] = 99
	await b._wait(0.6)
	var only := OS.get_environment("SPELLONLY")
	for key: String in acts:
		if only != "" and not key in only.split(","):
			continue
		for u in b.heroes:
			u["data"]["hp"] = 999
			u["data"]["max_hp"] = 999
			u["status"] = {}
		for e in b.enemies:
			e["hp"] = 99999
			e["max_hp"] = 99999
		_film(dir, key)
		await (acts[key] as Callable).call()
		await b._wait(0.25)
		_filming = false
		await b._wait(0.35)
	get_tree().quit()

func _boss_showcase() -> void:
	var e: Dictionary = b.enemies[0]
	if b.boss_bar_holder != null:
		b.boss_bar_holder.modulate.a = 1.0
	b.round_no = 1
	b.boss_def = b.boss_def.duplicate()
	b.boss_def["intro"] = []   # der Wortwechsel gehört nicht in den Film
	_run_showcase(OS.get_environment("BOSSSHOT"), {
		"boss_entrance": func(): await b._boss_entrance(),
		"boss_attack": func(): await b._boss_attack(e, b.heroes[0]); b._rest(e),
		"boss_attack2": func(): await b._boss_attack(e, b.heroes[2]); b._rest(e),
		"boss_sig": func(): await b._boss_signature(e, b.heroes); b._rest(e),
		"boss_sig2": func(): await b._boss_signature(e, b.heroes); b._rest(e),
		"boss_charge": func(): await b._boss_charge(e, "aoe"); e["charge"] = ""; b._end_charge_fx(e); b._refresh_boss_note(e),
		"boss_aoe": func(): await b._boss_aoe(e, b.heroes); b._rest(e),
		"boss_ult": func(): await b._boss_ultimate(e, b.heroes, 0); b._rest(e),
		"boss_ult2": func(): await b._boss_ultimate(e, b.heroes, 1); b._rest(e),
		"boss_rage": func(): await b._boss_enrage(e),
		"boss_death": func(): await b._boss_death(e),
	})

func _spell_showcase() -> void:
	var ab := func(i: int, k: int) -> Dictionary: return b.heroes[i]["data"]["abilities"][k]
	var sm := func(k: int) -> Dictionary: return b.heroes[1]["data"]["summons"][k]
	var acts := {
		"attack": func(): await b._hero_attack(b.heroes[0], b.enemies[2]),
		"whirl": func(): await b._whirl_all(b.heroes[0], ab.call(0, 0)),
		"stormcut": func(): await b._storm_cut(b.heroes[0], ab.call(0, 1), b.enemies[1]),
		"pierce": func(): await b._pierce(b.heroes[0], ab.call(0, 3), b.enemies[1]),
		"dance": func(): await b._blade_dance(b.heroes[0], ab.call(0, 4), b.enemies[1]),
		"bladestorm": func(): await b._blade_storm(b.heroes[0], ab.call(0, 5)),
		"moonfang": func(): await b._moonfang(b.heroes[0], ab.call(0, 2), b.enemies[1]),
		"starblade": func(): await b._ultimate_serena(b.heroes[0]),
		"staff": func(): await b._hero_attack(b.heroes[1], b.enemies[2]),
		"fireball": func(): await b._fireball(b.heroes[1], ab.call(1, 0), b.enemies[0]),
		"heal": func(): await b._heal_ally(b.heroes[1], ab.call(1, 1), b.heroes[0]),
		"meteor": func(): await b._meteor_rain(b.heroes[1], ab.call(1, 2)),
		"ifrit": func(): await b._summon_ifrit(b.heroes[1], sm.call(0)),
		"leviathan": func(): await b._summon_leviathan(b.heroes[1], sm.call(1)),
		"bahamut": func(): await b._summon_bahamut(b.heroes[1], sm.call(2)),
		"gun": func(): await b._rax_gun(b.heroes[2], b.enemies[1]),
		"laser": func(): await b._laser(b.heroes[2], ab.call(2, 0), b.enemies[1]),
		"repair": func(): await b._repair_ally(b.heroes[2], ab.call(2, 1), b.heroes[1]),
		"rockets": func(): await b._rocket_all(b.heroes[2], ab.call(2, 2)),
		"nuke": func(): await b._nuke(b.heroes[2], ab.call(2, 3)),
		"lance": func(): await b._plasma_lance(b.heroes[2], ab.call(2, 4), b.enemies[1]),
		"orbital": func(): await b._ultimate_rax(b.heroes[2]),
	}
	for i in b.enemies.size():
		var e: Dictionary = b.enemies[i]
		acts["foe%d" % i] = func():
			if e["proj"] != "":
				await b._enemy_ranged(e, b.heroes[i % 3])
			else:
				await b._enemy_melee(e, b.heroes[i % 3])
			b._rest(e)
		acts["foe%d_special" % i] = func(): await b._enemy_special(e, b.heroes); b._rest(e)
	_run_showcase(OS.get_environment("SPELLSHOT"), acts)

func _snap(dir: String, shot_name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir + "/" + shot_name + ".png")
