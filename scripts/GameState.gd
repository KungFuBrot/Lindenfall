extends Node
## Globaler Spielzustand: Party, Gold, Inventar, Item-/Gegner-Definitionen.

var main: Main = null
var gold := 120
var inventory := {}  # name -> anzahl
var party := []      # Array aus Dictionaries (siehe reset_party)
var boss_defeated := false   # Schlotbaron (Schlotwerk)
var boss2_defeated := false  # Monopolfürst (Konzernturm)
var boss3_defeated := false  # Der Spalter (Hassfestung) — alle drei öffnen Die Leere
var boss4_defeated := false  # Die Stille (Die Leere) — beendet das Spiel
var progress := {}           # Stand je Kapitel (Chapter): Ventile, besiegte Gegner, Truhen

const ITEMS := {
	"Potion": {"price": 20, "desc": "Restores 30 HP.", "hp": 30, "mp": 0},
	"Ether": {"price": 35, "desc": "Restores 12 MP.", "hp": 0, "mp": 12},
	"Elixir": {"price": 90, "desc": "Restores 100 HP.", "hp": 100, "mp": 0},
	# Einziger Weg, Gefallene im Kampf zurückzuholen — Heilzauber und Tränke
	# wirken auf Ohnmächtige nicht mehr.
	"Revive": {"price": 60, "desc": "Revives a fallen ally at half HP.", "hp": 0, "mp": 0,
		"revive": true},
}

## ---------- Schwierigkeit ----------
## Stellschrauben für das Balancing (per AUTOBATTLE-Bot eingemessen, siehe
## docs/optik-und-bosse-plan.md). Die Grundwerte in ENEMIES bleiben
## unangetastet; hier wird nur multipliziert.
##   hp/atk   Faktor auf die (bereits dungeon-skalierten) Bosswerte
##   actions  Aktionen pro Runde
##   rage_at  LP-Anteil, unter dem die Wut-Phase beginnt
##   rage_atk Angriffsfaktor in der Wut-Phase
##   aoe      Angriffsfaktor des angekündigten Flächenangriffs
##   ult      Angriffsfaktoren der beiden Ultimates
##   place    [LP, Angriff] je Platz in der Reihenfolge der drei Plagen, obendrauf:
##            der Schlotbaron schlüge spät angetroffen sonst viel zu hart zu, der
##            Monopolfürst fiele als erster zu leicht (messen mit AUTOPLACE)
##   gap      Runden Luft zwischen einem Großangriff und dem nächsten Aufladen
const BOSS_TUNING := {
	"boss":  {"hp": 1.4, "atk": 1.2, "actions": 2, "rage_at": 0.5, "rage_atk": 1.15, "aoe": 2.6, "ult": [2.6, 3.1], "gap": 2, "place": [[1.0, 1.0], [1.0, 0.80], [1.15, 0.78]]},
	"boss2": {"hp": 1.8, "atk": 1.2, "actions": 2, "rage_at": 0.5, "rage_atk": 1.15, "aoe": 2.8, "ult": [2.8, 3.35], "gap": 2, "place": [[1.09, 1.12], [1.0, 1.0], [1.10, 0.92]]},
	"boss3": {"hp": 2.85, "atk": 1.5, "actions": 2, "rage_at": 0.5, "rage_atk": 1.15, "aoe": 2.7, "ult": [2.7, 3.2], "gap": 2, "place": [[0.95, 0.90], [1.0, 0.92], [0.97, 0.91]]},
	"boss4": {"hp": 3.0, "atk": 1.58, "actions": 2, "rage_at": 0.5, "rage_atk": 1.15, "aoe": 2.6, "ult": [2.6, 3.1], "gap": 2},
}
## Normale Gegner: leicht angehoben, damit auch der Weg zum Boss zehrt.
const MOB_TUNING := {"hp": 1.15, "atk": 1.15}

## Nur für Balancing-Läufe: env AUTOTUNE="hp=1.6,atk=1.1" überschreibt einzelne
## Werte, damit sich Stellschrauben ohne Dateiänderung durchprobieren lassen.
var tuning_override := {}

func boss_tuning(id: String) -> Dictionary:
	var base: Dictionary = BOSS_TUNING.get(id, BOSS_TUNING["boss"])
	if tuning_override.is_empty():
		return base
	var out := base.duplicate(true)
	for k: String in tuning_override:
		if k == "ult":
			out["ult"] = [float(tuning_override[k]), float(tuning_override[k]) * 1.2]
		else:
			out[k] = tuning_override[k]
	return out

# Bosse tragen "boss": true plus Inszenierungs-Daten (Thema, Musik, Texte).
# "proj" gibt Fernkämpfern ihre Spezialattacke (sludge/smog/coin/page/hate),
# "attack_line" ersetzt den Standard-Angriffstext.
# "special" ist die benannte Spezialattacke normaler Monster (alle 3 Züge):
#   kind = barrage (Geschoss-Salve auf alle) / frenzy (Mehrfach-Sturm auf einen)
#        / slam (Sprung-Bodenschlag auf alle) / drain (Lebensentzug + Selbstheilung).
const ENEMIES := {
	# --- Schlotwerk: die Umweltverschmutzer ---
	"schlammschleim": {"name": "Sludge Slime", "hp": 26, "atk": 7, "def": 2, "tier": 0,
		"gold": 8, "xp": 7, "sprite": "schlammschleim", "proj": "sludge",
		"attack_line": "%s spits toxic sludge at %s!",
		"special": {"name": "Sludge Flood", "kind": "barrage"}},
	"qualmgeist": {"name": "Smog Wraith", "hp": 20, "atk": 9, "def": 1, "tier": 0,
		"gold": 10, "xp": 8, "sprite": "qualmgeist", "proj": "smog",
		"attack_line": "%s wraps %s in acrid smog!",
		"special": {"name": "Choking Cloud", "kind": "barrage"}},
	"muellgnom": {"name": "Scrap Gnome", "hp": 40, "atk": 11, "def": 4, "tier": 0,
		"gold": 18, "xp": 15, "sprite": "muellgnom",
		"attack_line": "%s hurls rusty scrap at %s!",
		"special": {"name": "Scrap Avalanche", "kind": "slam"}},
	"boss": {"name": "Smokestack Baron", "hp": 450, "atk": 20, "def": 6, "gold": 500, "xp": 130, "tier": 0,
		"sprite": "boss", "boss": true, "theme": "toxic", "song": "boss",
		"entrance_line": "The sludge churns — something enormous heaves itself out of the settling tank!",
		"intro": [
			["Smokestack Baron", "Who is letting the cold in?! Do you know what happens when this fire goes out?"],
			["Finni", "Voice match: 94 percent. ... Konrad? It is me. You built me."],
			["Smokestack Baron", "There is no Konrad! There is only the FIRE! And it never sleeps!"],
			["Helen", "There's a man under that mask. Hold still, smith. This will hurt."],
		],
		"aoe_name": "Toxic Flood", "ultimate_name": "Black Sky",
		"ultimate2_name": "Core Meltdown"},
	# --- Konzernturm: die Kapitalisten ---
	"gierschlund": {"name": "Greedmaw", "hp": 55, "atk": 18, "def": 5, "tier": 1,
		"gold": 30, "xp": 22, "sprite": "gierschlund", "proj": "coin",
		"attack_line": "%s flings red-hot coins at %s!",
		"special": {"name": "Coin Fountain", "kind": "barrage"}},
	"paragraphengeist": {"name": "Clause Phantom", "hp": 48, "atk": 20, "def": 3, "tier": 1,
		"gold": 34, "xp": 24, "sprite": "paragraphengeist", "proj": "page",
		"attack_line": "%s slaps %s with a cease-and-desist!",
		"special": {"name": "Class Action", "kind": "barrage"}},
	"zinshund": {"name": "Interest Hound", "hp": 58, "atk": 17, "def": 6, "tier": 1,
		"gold": 36, "xp": 23, "sprite": "zinshund",
		"attack_line": "%s collects debts from %s!",
		"special": {"name": "Compound Interest", "kind": "frenzy"}},
	"boss2": {"name": "Monopoly Prince", "hp": 560, "atk": 26, "def": 8, "gold": 1200, "xp": 190, "tier": 1,
		"sprite": "boss2", "boss": true, "theme": "gold", "song": "boss2",
		"entrance_line": "Gold dust trickles from the chandeliers — the executive floor descends in person!",
		"intro": [
			["Monopoly Prince", "Every breath in this house is entered in the books. You already owe me for nine hundred and four."],
			["Finni", "Calculation complete: you own 97 percent of this valley and 0 percent of its decency."],
			["Monopoly Prince", "What is mine cannot be lost! Do you understand? NOTHING gets lost in here!"],
			["Janosch", "You did, Aldric. Your name fell, and greed moved into the empty house."],
		],
		"aoe_name": "Coin Hail", "ultimate_name": "Hostile Takeover",
		"ultimate2_name": "Market Crash"},
	# --- Hassfestung: die Rassisten und Nationalisten ---
	"hetzer": {"name": "Rabble-Rouser", "hp": 72, "atk": 25, "def": 6, "tier": 2,
		"gold": 30, "xp": 34, "sprite": "hetzer", "proj": "hate",
		"attack_line": "%s pelts %s with venomous slogans!",
		"special": {"name": "Slogan Storm", "kind": "barrage"}},
	"wutgeist": {"name": "Rage Wraith", "hp": 60, "atk": 28, "def": 4, "tier": 2,
		"gold": 28, "xp": 36, "sprite": "wutgeist",
		"attack_line": "%s lunges at %s, blind with rage!",
		"special": {"name": "Blind Fury", "kind": "frenzy"}},
	"schlaeger": {"name": "Bruiser", "hp": 88, "atk": 26, "def": 9, "tier": 2,
		"gold": 34, "xp": 40, "sprite": "schlaeger",
		"attack_line": "%s winds up a brutal blow at %s!",
		"special": {"name": "Earthshaker", "kind": "slam"}},
	"hassprediger": {"name": "Hate Preacher", "hp": 66, "atk": 30, "def": 5, "tier": 2,
		"gold": 36, "xp": 42, "sprite": "hassprediger", "proj": "hate",
		"attack_line": "%s hurls a curse of pure hate at %s!",
		"special": {"name": "Mass Anathema", "kind": "barrage"}},
	"boss3": {"name": "The Divider", "hp": 680, "atk": 33, "def": 10, "gold": 900, "xp": 280, "tier": 2,
		"sprite": "boss3", "boss": true, "theme": "hate", "song": "boss3",
		"entrance_line": "The embers thicken into a shadow — it is taking shape!",
		"intro": [
			["The Divider", "No one gets in! No one gets out! Behind a wall, nobody goes missing!"],
			["Janosch", "Hello again, gatekeeper. You wear your fear on the outside now."],
			["The Divider", "I know no one! I divided them ALL! Village against village! Brother against brother!"],
			["Helen", "And yet we stand here side by side. Two hunters, a stove and a wolf. It didn't work."],
		],
		"aoe_name": "Hate Tirade", "ultimate_name": "Wall of Hate",
		"ultimate2_name": "Fault Line"},
	# --- Die Leere: keine Emotionen, Einsamkeit, Gleichgültigkeit ---
	"hohlgaenger": {"name": "Hollow Walker", "hp": 96, "atk": 30, "def": 8, "tier": 3,
		"gold": 40, "xp": 48, "sprite": "hohlgaenger",
		"attack_line": "%s attacks %s without a flicker of feeling.",
		"special": {"name": "Soul Siphon", "kind": "drain"}},
	"grauschemen": {"name": "Gray Shade", "hp": 84, "atk": 33, "def": 6, "tier": 3,
		"gold": 42, "xp": 50, "sprite": "grauschemen",
		"attack_line": "%s brushes %s with icy indifference.",
		"special": {"name": "Cold Embrace", "kind": "drain"}},
	"namenlose": {"name": "The Nameless", "hp": 110, "atk": 31, "def": 11, "tier": 3,
		"gold": 44, "xp": 54, "sprite": "namenlose",
		"attack_line": "%s strikes at %s as if no one were there.",
		"special": {"name": "Erasure", "kind": "drain"}},
	"boss4": {"name": "The Silence", "hp": 860, "atk": 38, "def": 12, "gold": 0, "xp": 400, "tier": 3,
		"sprite": "boss4", "boss": true, "theme": "void", "song": "boss4",
		"attack_line": "%s tears the void open beneath %s.",
		"entrance_line": "Every sound dies. Something tall unfolds its legs. Half a mask looks straight through you.",
		"intro": [
			["The Silence", "..."],
			["Helen", "Give them back. All the names."],
			["The Silence", "They asked me to take them. Every one of them, once, in the dark: let me forget. I am only being kind."],
			["Helen", "That isn't kindness. That's just quiet."],
		],
		"aoe_name": "Gray Veil", "ultimate_name": "The Great Forgetting",
		"ultimate2_name": "Oblivion"},
}

## Beute gewöhnlicher Kämpfe, malgenommen: je Kapitel stehen nur zwei bis drei
## Gegnergruppen auf der Karte, die Stufen für den Boss sollen trotzdem reichen.
const FOE_BOUNTY := 1.6

## Nutzer-Einstellungen (überleben Neustarts via user://settings.cfg).
var touch_pad := true  # Bildschirm-Tasten (D-Pad) anzeigen — Standard: an
var thrift := 0  # zuletzt nötige Sparstufe des Bildes (Kit3D.LEVELS)
var debug_mode := false  # schaltet alle Fähigkeiten und Dungeons frei — Standard: aus

func _ready() -> void:
	_load_settings()
	reset_party()

func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://settings.cfg") == OK:
		touch_pad = cfg.get_value("input", "touch_pad", true)
		debug_mode = cfg.get_value("debug", "enabled", false)
		thrift = clampi(cfg.get_value("video", "thrift", 0), 0, Kit3D.LEVELS.size() - 1)

func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load("user://settings.cfg")  # bestehende Werte bewahren
	cfg.set_value("input", "touch_pad", touch_pad)
	cfg.set_value("debug", "enabled", debug_mode)
	cfg.set_value("video", "thrift", thrift)
	cfg.save("user://settings.cfg")

func set_touch_pad(value: bool) -> void:
	touch_pad = value
	_save_settings()
	if main != null and is_instance_valid(main.touch):
		main.touch.apply_setting()

func set_debug_mode(value: bool) -> void:
	debug_mode = value
	_save_settings()

func remember_thrift(level: int) -> void:
	thrift = level
	_save_settings()

## Kompletter Neustart (nach dem Abspann): alles zurück auf Anfang.
func reset_all() -> void:
	gold = 120
	boss_defeated = false
	boss2_defeated = false
	boss3_defeated = false
	boss4_defeated = false
	progress = {}
	reset_party()

## Portal-Sperre: einfache Boss-Flags werden direkt gelesen; der Sonderfall
## „all_bosses" verlangt, dass alle drei Plagen gefallen sind (öffnet Die Leere).
func is_unlocked(flag: String) -> bool:
	if debug_mode:
		return true
	if flag == "all_bosses":
		return boss_defeated and boss2_defeated and boss3_defeated
	return get(flag)

func reset_party() -> void:
	inventory = {"Potion": 3, "Ether": 1, "Revive": 1}
	party = [
		{
			"id": "serena", "name": "Helen",
			"level": 1, "xp": 0,
			"hp": 60, "max_hp": 60, "mp": 10, "max_mp": 10,
			"atk": 14, "mag": 4, "def": 6,
			"abilities": [
				{"name": "Blade Whirl", "cost": 4, "target": "all",
					"power": 10, "kind": "phys",
					"desc": "Hits all enemies."},
				{"name": "Storm Cut", "cost": 2, "target": "one",
					"power": 13, "kind": "stormcut",
					"desc": "A swift single strike."},
				{"name": "Moonfang", "cost": 6, "target": "one",
					"power": 20, "kind": "moonfang",
					"desc": "Helen and Yuki strike as one."},
				{"name": "Focus Pierce", "cost": 3, "target": "one",
					"power": 16, "kind": "pierce", "unlock_bosses": 1,
					"desc": "Pierces through defense."},
				{"name": "Blade Dance", "cost": 8, "target": "one",
					"power": 6, "kind": "dance", "unlock_bosses": 2,
					"desc": "Five lightning cuts in a star, then the falling strike."},
				{"name": "Blade Storm", "cost": 12, "target": "all",
					"power": 20, "kind": "bladestorm", "unlock_bosses": 3,
					"desc": "A tearing hurricane of blades over all foes."},
			],
			"ultimate": {"name": "Starblade",
				"desc": "Blades of light tear all foes apart. (1x per battle)"},
		},
		{
			"id": "milo", "name": "Janosch",
			"level": 1, "xp": 0,
			"hp": 42, "max_hp": 42, "mp": 24, "max_mp": 24,
			"atk": 6, "mag": 16, "def": 4,
			"abilities": [
				{"name": "Fireball", "cost": 5, "target": "one",
					"power": 26, "kind": "magic",
					"desc": "A powerful fire spell."},
				{"name": "Healing Light", "cost": 4, "target": "ally",
					"power": 28, "kind": "heal",
					"desc": "Heals one ally."},
				{"name": "Meteor Rain", "cost": 16, "target": "all",
					"power": 32, "kind": "meteor",
					"desc": "Burning meteors rain on all foes."},
			],
			"summons": [
				{"id": "ifrit", "name": "Ifrit",
					"cost": 16, "power": 34,
					"unlock_bosses": 1, "once": true,
					"desc": "Fire demon — Hellfire on all enemies. (1x per battle)"},
				{"id": "leviathan", "name": "Leviathan",
					"cost": 24, "power": 38,
					"unlock_bosses": 2, "once": true,
					"desc": "Sea serpent — Deluge on all enemies. (1x per battle)"},
				{"id": "bahamut", "name": "Bahamut",
					"cost": 32, "power": 52,
					"unlock_bosses": 3, "once": true,
					"desc": "Dragon king — Megaflare shatters all enemies. (1x per battle)"},
			],
		},
		{
			"id": "rax", "name": "Finni",
			"level": 1, "xp": 0,
			"hp": 72, "max_hp": 72, "mp": 16, "max_mp": 16,
			"atk": 12, "mag": 12, "def": 10,
			"abilities": [
				{"name": "Laser Burst", "cost": 4, "target": "one",
					"power": 22, "kind": "beam",
					"desc": "A focused energy beam."},
				{"name": "Repair", "cost": 4, "target": "ally",
					"power": 30, "kind": "repair",
					"desc": "Nanite repair heals one ally."},
				{"name": "Rocket Salvo", "cost": 7, "target": "all",
					"power": 15, "kind": "rocket", "unlock_bosses": 1,
					"desc": "Rockets on all enemies."},
				{"name": "Nuke", "cost": 14, "target": "all",
					"power": 46, "kind": "nuke", "unlock_bosses": 2, "once": true,
					"desc": "Tactical warhead — devastates the battlefield. (1x per battle)"},
				{"name": "Plasma Lance", "cost": 11, "target": "one",
					"power": 44, "kind": "lance", "unlock_bosses": 3,
					"desc": "A focused plasma lance punches clean through one target."},
			],
			"ultimate": {"name": "Orbital Laser",
				"desc": "A beam from orbit annihilates all foes. (1x per battle)"},
		},
	]
	# Besiegte Bosse hinterlassen dauerhafte Segnungen — sie überstehen auch
	# Niederlagen, sonst wären die späteren Dungeons unschaffbar.
	for id: String in BLESSINGS:
		if get(id + "_defeated"):
			apply_blessing(id)

## Segnungen, die jeder Bosssieg der ganzen Gruppe schenkt: der reine Fluss, der
## geteilte Wohlstand, die geeinten Herzen. Jede heilt auch voll.
const BLESSINGS := {
	"boss": {"max_hp": 35, "max_mp": 12, "atk": 6, "mag": 8, "def": 3},
	"boss2": {"max_hp": 30, "max_mp": 10, "atk": 5, "mag": 6, "def": 3},
	"boss3": {"max_hp": 30, "max_mp": 10, "atk": 5, "mag": 6, "def": 4},
}

func apply_blessing(id: String) -> void:
	for member: Dictionary in party:
		_grow(member, BLESSINGS[id])

## Hebt die Werte eines Mitglieds an und füllt LP und MP auf.
func _grow(member: Dictionary, gain: Dictionary) -> void:
	for k: String in gain:
		member[k] += gain[k]
	member["hp"] = member["max_hp"]
	member["mp"] = member["max_mp"]

## ---------- Stufenaufstieg (Level-System) ----------

# Benötigte EP, um von der angegebenen Stufe zur nächsten aufzusteigen.
func xp_to_next(level: int) -> int:
	return 30 + (level - 1) * 35

# Wachstum pro Stufe je Held: Serena kämpferisch, Milo magisch.
const LEVEL_GROWTH := {
	"serena": {"max_hp": 9, "max_mp": 2, "atk": 3, "mag": 1, "def": 2},
	"milo": {"max_hp": 6, "max_mp": 4, "atk": 1, "mag": 3, "def": 1},
	"rax": {"max_hp": 9, "max_mp": 3, "atk": 2, "mag": 2, "def": 3},
}

# Verteilt EP an alle, auch an Gefallene: bei so wenigen Kämpfen fiele sonst
# jemand dauerhaft zurück. Rückgabe: Liste der Aufstiege [{name, level}] für die
# Kampf-Meldung. Ein Aufstieg heilt voll und stellt Gefallene wieder auf.
func award_xp(amount: int) -> Array:
	var ups := []
	for m in party:
		m["xp"] = m["xp"] + amount
		while m["xp"] >= xp_to_next(m["level"]):
			m["xp"] -= xp_to_next(m["level"])
			m["level"] += 1
			_grow(m, LEVEL_GROWTH[m["id"]])
			ups.append({"name": m["name"], "level": m["level"]})
	return ups

## ---------- Fähigkeiten-Siegel ----------
## Mächtige Fähigkeiten sind anfangs versiegelt; die Siegel fallen mit JEDEM
## Boss-Sieg — unabhängig davon, welcher Dungeon zuerst fällt. Jeder Held hat
## drei versiegelte Fähigkeiten (`unlock_bosses` 1/2/3): der erste Bosssieg
## löst Stufe 1, der zweite Stufe 2, der dritte Stufe 3. Im letzten Dungeon
## (nach allen drei Bossen) steht damit alles zur Verfügung.

## Anzahl der bisher gefallenen Haupt-Bosse (0-3, boss4 zählt nicht mit).
func bosses_defeated_count() -> int:
	var c := 0
	if boss_defeated: c += 1
	if boss2_defeated: c += 1
	if boss3_defeated: c += 1
	return c

func skill_unlocked(ab: Dictionary) -> bool:
	return debug_mode or bosses_defeated_count() >= ab.get("unlock_bosses", 0)

## Kurzer Hinweis, warum eine Fähigkeit noch gesperrt ist.
func skill_lock_hint(ab: Dictionary) -> String:
	return "sealed until the %s boss victory" % ["", "first", "second", "third"][ab["unlock_bosses"]]

## ---------- Gegner-Skalierung ----------
## Am Anfang sind ALLE Dungeon-Gegner gleich stark: die von Haus aus höheren
## Grundwerte der späteren Dungeons werden über ihre Stufe (`tier`) wieder auf
## das Einstiegsniveau normiert. Mit jedem besiegten Dungeon wächst der Wert
## der noch offenen Dungeons — egal, in welcher Reihenfolge man vorgeht.
const _TIER_BASE := [1.0, 1.9, 2.5, 3.4]  # native Stärke je Herkunfts-Dungeon
const _DUNGEON_GROWTH := 0.75  # Zuwachs je bereits erledigtem Dungeon

func enemy_multiplier(tier: int) -> float:
	var growth := 1.0 + _DUNGEON_GROWTH * float(bosses_defeated_count())
	return growth / _TIER_BASE[clampi(tier, 0, 3)]

## Rast an einer Schreinlaterne: alle stehen wieder mit vollen Werten da.
func rest() -> void:
	for m: Dictionary in party:
		_grow(m, {})

func add_item(item_name: String, count := 1) -> void:
	inventory[item_name] = inventory.get(item_name, 0) + count

func use_item(item_name: String) -> bool:
	if inventory.get(item_name, 0) <= 0:
		return false
	inventory[item_name] -= 1
	if inventory[item_name] <= 0:
		inventory.erase(item_name)
	return true

func party_alive() -> bool:
	for member in party:
		if member["hp"] > 0:
			return true
	return false

## ---------- Kampf-Schnappschuss ----------
## Vor jedem Kampf wird der Stand gemerkt. Nach einer Niederlage geht es von
## dort weiter: verbrauchte Items
## kommen zurück, und jede*r steht mit mindestens halben LP/MP wieder auf.
func snapshot() -> Dictionary:
	return {"party": party.duplicate(true), "inventory": inventory.duplicate(true), "gold": gold}

func restore(snap: Dictionary) -> void:
	if snap.is_empty():
		return
	party = (snap["party"] as Array).duplicate(true)
	inventory = (snap["inventory"] as Dictionary).duplicate(true)
	gold = snap["gold"]
	for m in party:
		m["hp"] = maxi(m["hp"], int(m["max_hp"] * 0.5))
		m["mp"] = maxi(m["mp"], int(m["max_mp"] * 0.5))

## ---------- Balancing-Bot (AUTOBATTLE) ----------
## Stellt die Gruppe so auf, wie sie erwartungsgemäß vor dem jeweiligen Boss
## steht: Bosse in Reihenfolge, Stufe aus den EP eines normalen Durchlaufs
## (rund fünf Zufallskämpfe je Dungeon plus die Boss-EP davor).
const SIM_SETUP := {
	"boss":  {"done": 0, "level": 3, "inv": {"Potion": 5, "Ether": 2, "Revive": 1}},
	"boss2": {"done": 1, "level": 5, "inv": {"Potion": 6, "Ether": 3, "Revive": 2, "Elixir": 1}},
	"boss3": {"done": 2, "level": 8, "inv": {"Potion": 6, "Ether": 4, "Revive": 2, "Elixir": 2}},
	"boss4": {"done": 3, "level": 10, "inv": {"Potion": 6, "Ether": 4, "Revive": 3, "Elixir": 3}},
}

## place = 0 bis 2 lässt den Boss an anderer Stelle der Reihenfolge antreten.
func sim_setup(boss_id: String, level_delta := 0, place := -1) -> void:
	var cfg: Dictionary = SIM_SETUP[boss_id if place < 0 else ["boss", "boss2", "boss3"][place]]
	var done: int = cfg["done"]
	for id: String in ["boss", "boss2", "boss3", "boss4"]:
		set(id + "_defeated", false)
	for id: String in ["boss", "boss2", "boss3"]:
		if id != boss_id and bosses_defeated_count() < done:
			set(id + "_defeated", true)
	debug_mode = false
	reset_party()  # Grundwerte + Segnungen der bereits gefallenen Bosse
	var target: int = maxi(int(cfg["level"]) + level_delta, 1)
	for m in party:
		for i in target - 1:
			m["level"] += 1
			_grow(m, LEVEL_GROWTH[m["id"]])
	inventory = (cfg["inv"] as Dictionary).duplicate(true)
