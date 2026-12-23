class_name DevTools
extends Node
## Prüfläufe ohne Spieler, gesteuert über Umgebungsvariablen (siehe CLAUDE.md,
## "Befehle"): Bildtour durch alle Karten und Arenen, Angriffsfilme
## (BattleShowcase) und Serien von Bot-Kämpfen für das Balancing.

var main: Main

static func wanted() -> bool:
	return BattleShowcase.wanted() or OS.get_environment("AUTOBATTLE") != "" or OS.get_environment("SHOT") != "" or OS.get_environment("SCENE") != "" or StoryBot.wanted()

func run(root: Main) -> void:
	main = root
	if OS.get_environment("AUTOBATTLE") != "":
		_auto_series()
	elif StoryBot.wanted():
		var player := StoryBot.new()
		add_child(player)
		player.run(main)
	elif BattleShowcase.wanted():
		_film_battle()
	elif OS.get_environment("SCENE") != "":
		_film_scene()
	else:
		main.show_title()
		_shot_tour()

## Öffnet den Kampf für die Angriffsfilme. env FOES=hetzer,wutgeist wählt andere
## Übungsgegner, FOEMAP die Arena, BOSSKEY den Boss.
func _film_battle() -> void:
	main.goto_map("town", "start")
	await get_tree().create_timer(0.5).timeout
	if OS.get_environment("BOSSSHOT") != "":
		var boss := OS.get_environment("BOSSKEY")
		if boss == "":
			boss = "boss"
		main.start_battle([boss], boss.replace("boss", "dungeon"), Vector2i(4, 10))
		return
	var foes := OS.get_environment("FOES")
	var arena := OS.get_environment("FOEMAP")
	main.start_battle(Array(foes.split(",")) if foes != "" else ["schlammschleim", "qualmgeist", "muellgnom"],
		arena if arena != "" else "dungeon", Vector2i(4, 10))

## Filmt eine Zwischenszene: env SCENE=intro (Name der Funktion in Tale),
## SCENEID=boss (für memory), SCENEDIR=Zielordner, SCENESTEP=0.8 (Sekunden je Bild).
func _film_scene() -> void:
	var dir := OS.get_environment("SCENEDIR")
	DirAccess.make_dir_recursive_absolute(dir)
	var step := float(OS.get_environment("SCENESTEP")) if OS.get_environment("SCENESTEP") != "" else 0.8
	var over := [false]
	var play := func() -> void:
		var story := Callable(Tale, OS.get_environment("SCENE"))
		if OS.get_environment("SCENEID") != "":
			story = story.bind(OS.get_environment("SCENEID"))
		await main.play_scene(story)
		over[0] = true
	play.call()
	var n := 0
	var asked := 1
	while not over[0]:
		await get_tree().create_timer(step).timeout
		get_viewport().get_texture().get_image().save_png("%s/%03d.png" % [dir, n])
		n += 1
		var scene := main.current_screen as Cinema
		if scene != null and not scene._choices.is_empty():
			scene._answered.emit(asked)   # erst falsch, dann der Reihe nach weiter
			asked += 1
	print("SCENE %s: %.1f s" % [OS.get_environment("SCENE"), n * step])
	get_tree().quit()

## Stationen der Bildtour: Feld [Karte, Startpunkt, Kachel] oder Kampf
## [Gegner, Karte, Wartezeit]. "title", "intro", "dialog" und "boss_touch"
## haben eigene Schritte in _shot_tour.
const TOUR_FIELDS := {
	"town": ["town", "start", Vector2i(-1, -1)],
	"town_houses": ["town", "", Vector2i(9, 5)],
	"world": ["world", "from_town", Vector2i(-1, -1)],
	"world_east": ["world", "", Vector2i(16, 9)],
	"world_keep": ["world", "", Vector2i(6, 12)],
	"dungeon": ["dungeon", "entrance", Vector2i(-1, -1)],
	"dungeon_mid": ["dungeon", "", Vector2i(12, 6)],
	"dungeon2": ["dungeon2", "", Vector2i(6, 5)],
	"dungeon3": ["dungeon3", "", Vector2i(6, 5)],
	"dungeon4": ["dungeon4", "", Vector2i(8, 6)],
}
const TOUR_BATTLES := {
	"battle_toxic": [["schlammschleim", "qualmgeist", "muellgnom"], "dungeon", 2.6],
	"battle_gold": [["gierschlund", "zinshund", "paragraphengeist"], "dungeon2", 2.6],
	"battle_hate": [["hetzer", "schlaeger", "hassprediger"], "dungeon3", 2.6],
	"battle_void": [["hohlgaenger", "grauschemen", "namenlose"], "dungeon4", 2.6],
	"battle_boss": [["boss"], "dungeon", 7.0],
	"battle_boss2": [["boss2"], "dungeon2", 7.0],
	"battle_boss3": [["boss3"], "dungeon3", 7.0],
	"battle_boss4": [["boss4"], "dungeon4", 7.0],
}

## Bildtour (env SHOT=Zielordner). SHOTONLY="town,battle_toxic" beschränkt sie
## auf einzelne Stationen — so lassen sich mehrere Teile parallel aufnehmen.
func _shot_tour() -> void:
	var only := OS.get_environment("SHOTONLY").split(",", false)
	var want := func(id: String) -> bool: return only.is_empty() or only.has(id)
	await get_tree().create_timer(2.0 if want.call("title") else 0.6).timeout
	if want.call("title"):
		_snap("title")
	if want.call("intro"):
		main.play_scene(Tale.intro)
		await get_tree().create_timer(6.0).timeout
		_snap("intro")
	for id: String in TOUR_FIELDS:
		if want.call(id):
			var f: Array = TOUR_FIELDS[id]
			await main.goto_map(f[0], f[1], f[2])
			await get_tree().create_timer(1.0).timeout
			_snap(id)
	if want.call("dialog"):
		# Vor den Ältesten stellen und ansprechen.
		await main.goto_map("town", "", Vector2i(7, 5))
		(main.current_screen as Field).facing = Vector2i(0, -1)
		(main.current_screen as Field)._try_interact()
		await get_tree().create_timer(1.4).timeout
		_snap("dialog")
	if want.call("boss_touch"):
		# Berührungs-Test: in den Boss hineinlaufen muss den Kampf starten.
		await main.goto_map("dungeon", "", Vector2i(17, 10))
		await get_tree().create_timer(0.8).timeout
		_snap("boss_before_touch")
		(main.current_screen as Field)._try_step(Vector2i(1, 0))
		await get_tree().create_timer(3.0).timeout
		print("boss_touch: ", "ok" if main.current_screen is Battle else "FEHLER, kein Kampf")
	for id: String in TOUR_BATTLES:
		if want.call(id):
			var b: Array = TOUR_BATTLES[id]
			await main.start_battle(b[0], b[1], Vector2i(4, 10))
			await get_tree().create_timer(b[2]).timeout
			_snap(id)
	get_tree().quit()

func _snap(shot_name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(OS.get_environment("SHOT") + "/" + shot_name + ".png")

## ---------- Balancing-Lauf (env AUTOBATTLE) ----------
## Lässt einen Bot die Bosskämpfe im Zeitraffer durchspielen und druckt je
## Boss und Bot Siegquote und Rundenzahl. Läuft headless:
##   AUTOBATTLE=all|boss|boss2|boss3|boss4   welche Bosse
##   AUTOBOT=smart|naive                     nur ein Bot (Standard: beide)
##   AUTORUNS=20                             Läufe je Boss und Bot
##   AUTOLEVEL=-1                            Stufe relativ zur erwarteten
##   AUTOPLACE=0..2                          Platz in der Reihenfolge der Plagen
##   AUTOSPEED=40                            Zeitraffer-Faktor
##   AUTOTUNE="hp=1.6,atk=1.1"               Stellschrauben überschreiben
func _auto_series() -> void:
	var which := OS.get_environment("AUTOBATTLE")
	var ids: Array = ["boss", "boss2", "boss3", "boss4"] if which == "all" else [which]
	var bots: Array = ["smart", "naive"]
	if OS.get_environment("AUTOBOT") != "":
		bots = [OS.get_environment("AUTOBOT")]
	var runs := maxi(int(OS.get_environment("AUTORUNS")), 1) if OS.get_environment("AUTORUNS") != "" else 20
	var delta := int(OS.get_environment("AUTOLEVEL"))
	var place := int(OS.get_environment("AUTOPLACE")) if OS.get_environment("AUTOPLACE") != "" else -1
	var speed := float(OS.get_environment("AUTOSPEED")) if OS.get_environment("AUTOSPEED") != "" else 40.0
	Engine.time_scale = speed
	for pair: String in OS.get_environment("AUTOTUNE").split(",", false):
		var kv := pair.split("=")
		if kv.size() == 2:
			GameState.tuning_override[kv[0].strip_edges()] = float(kv[1])
	for id: String in ids:
		for bot: String in bots:
			var wins := 0
			var rounds_all := 0
			var rounds_win := 0
			var stuck := 0
			var standing := 0
			var boss_left := 0.0
			for r in runs:
				GameState.sim_setup(id, delta, place)
				var res: Dictionary = await _auto_one(id, bot)
				rounds_all += int(res["rounds"])
				boss_left += float(res["boss_left"])
				if res["stuck"]:
					stuck += 1
				elif res["win"]:
					wins += 1
					rounds_win += int(res["rounds"])
					standing += int(res["standing"])
			var lvl: int = int(GameState.SIM_SETUP[id]["level"]) + delta
			print("AUTOBATTLE %-5s %-5s L%-2d  wins %2d/%-2d (%3.0f%%)  boss-hp-left %3.0f%%  rounds avg %4.1f  win-rounds %4.1f  standing %3.1f  stuck %d" % [
				id, bot, lvl, wins, runs, 100.0 * wins / runs, 100.0 * boss_left / runs,
				float(rounds_all) / runs,
				float(rounds_win) / maxi(wins, 1),
				float(standing) / maxi(wins, 1), stuck])
	Engine.time_scale = 1.0
	get_tree().quit()

## Ein einzelner Bot-Kampf. "stuck" meldet einen Kampf, der nicht zu Ende kam.
func _auto_one(id: String, bot: String) -> Dictionary:
	main.clear_screen()
	await get_tree().process_frame
	var battle := Battle.new()
	battle.enemy_ids = [id]
	battle.arena_theme = Main.ARENA_THEME[id.replace("boss", "dungeon")]
	battle.auto_mode = bot
	var outcome := {"done": false, "win": false}
	battle.finished.connect(func(v: bool):
		outcome["done"] = true
		outcome["win"] = v)
	main.add_child(battle)
	main.current_screen = battle
	battle.begin()
	var started := Time.get_ticks_msec()
	while not outcome["done"] and Time.get_ticks_msec() - started < 120000:
		await get_tree().process_frame
	var standing := 0
	for m in GameState.party:
		if m["hp"] > 0:
			standing += 1
	var left := 0.0
	for e in battle.enemies:
		if e["is_boss"]:
			left = clampf(float(e["hp"]) / float(e["max_hp"]), 0.0, 1.0)
	return {"win": outcome["win"], "rounds": battle.round_no, "standing": standing,
		"stuck": not outcome["done"], "boss_left": left}
