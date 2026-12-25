class_name BattleBase
extends Node2D
## Fundament des Kampfes: Zustand, Aufstellung, Farben je Boss-Thema, Textband
## und Kleinst-Helfer.
## Teil der Battle-Vererbungskette (siehe CLAUDE.md).

@warning_ignore("unused_signal")   # beide sendet erst eine spätere Klasse der Kette
signal finished(victory: bool)
@warning_ignore("unused_signal")
signal _choice_made

const BAR_W := 170      # Breite der LP- und MP-Leisten
const MP_BAR_W := 110

# Kampf-Aufstellung (Zickzack in der Tiefe): Serena vordere Reihe oben,
# Milo hintere Reihe Mitte, Rax vordere Reihe unten; jeweils der Mittelpunkt.
# Milo steht weit genug rechts und Rax weit genug links, dass Milos Vortreten
# niemanden überlappt.
const BATTLE_FORMATION := {
	"serena": Vector2(692, 178),
	"milo": Vector2(842, 236),
	"rax": Vector2(662, 306),
}
const WOLF_HOME := Vector2(590, 226)   # Yuki steht eine Wolfslänge vor Helen

var enemy_ids: Array = []
var escaped := false       # die Gruppe ist geflohen
var arena_theme := "toxic"  # "toxic" | "gold" | "hate" | "void" — von Main anhand der Karte gesetzt

# Inszenierungs-Farben je Boss-Thema (Banner, Blitze, Wut-Phase, Auren).
const THEME_STYLE := {
	"toxic": {"flash": Color(0.45, 1.0, 0.25, 0.40), "banner": Color(0.60, 1.0, 0.35),
		"banner_outline": Color(0.05, 0.18, 0.03), "bar": Color(0.45, 0.95, 0.25),
		"bar_border": Color(0.20, 0.45, 0.10), "rage": Color(0.6, 1.5, 0.45),
		"aura": Color(0.45, 1.0, 0.15, 0.30), "ember": Color(0.55, 1.0, 0.20, 0.8),
		"burst": Color(0.55, 1.0, 0.30)},
	"gold": {"flash": Color(1.0, 0.85, 0.25, 0.40), "banner": Color(1.0, 0.87, 0.35),
		"banner_outline": Color(0.25, 0.15, 0.02), "bar": Color(1.0, 0.80, 0.20),
		"bar_border": Color(0.50, 0.35, 0.08), "rage": Color(1.6, 1.2, 0.5),
		"aura": Color(1.0, 0.75, 0.15, 0.30), "ember": Color(1.0, 0.85, 0.25, 0.8),
		"burst": Color(1.0, 0.85, 0.35)},
	"hate": {"flash": Color(1.0, 0.15, 0.10, 0.40), "banner": Color(1.0, 0.45, 0.35),
		"banner_outline": Color(0.28, 0.03, 0.03), "bar": Color(0.95, 0.20, 0.15),
		"bar_border": Color(0.55, 0.10, 0.08), "rage": Color(1.7, 0.45, 0.35),
		"aura": Color(1.0, 0.15, 0.05, 0.30), "ember": Color(1.0, 0.25, 0.08, 0.8),
		"burst": Color(1.0, 0.40, 0.30)},
	# Die Leere: kalt, entsättigt, gefühllos — blasses Grau mit einem Hauch Blau.
	"void": {"flash": Color(0.80, 0.84, 0.90, 0.38), "banner": Color(0.82, 0.86, 0.92),
		"banner_outline": Color(0.12, 0.13, 0.16), "bar": Color(0.72, 0.78, 0.86),
		"bar_border": Color(0.32, 0.36, 0.42), "rage": Color(0.85, 0.90, 1.0),
		"aura": Color(0.70, 0.76, 0.85, 0.26), "ember": Color(0.78, 0.83, 0.92, 0.7),
		"burst": Color(0.80, 0.85, 0.92)},
}

var boss_def := {}         # ENEMIES-Definition des Bosses in diesem Kampf (falls vorhanden)
var heroes := []   # {data, sprite, home, cells, hp_fill, mp_fill}
## Yuki, Helens Wolf: kämpft mit ihr, teilt ihre Lebenspunkte und hat keinen
## eigenen Zug. Aufgebaut wie ein Gegner (id, alive), damit alle Bausteine passen.
var wolf := {}
var enemies := []  # {name, hp, max_hp, atk, def, gold, sprite, home, alive, ...}

var ui_state := "none"  # none | menu | target | item | ally
var menu_index := 0
var choice := -1
var menu_labels: Array = []
var current_menu: Array = []
var menu_dim: Array = []  # Indizes gesperrter (grauer) Menüeinträge

var msg_label: Label
var command_panels: Array[Control] = []   # Menü- und Gruppenfeld (im Kino-Bild ausgeblendet)
var menu_box: VBoxContainer
var menu_scroll_c: ScrollContainer   # scrollbarer Rahmen um das Auswahlmenü
var _pressed_at := Vector2.INF        # wo der Finger aufgesetzt hat
var menu_rows: Array = []            # aktuelle Zeilen-Labels (für Auto-Scroll)
var party_box: VBoxContainer
var cursor: Polygon2D
var cam: Camera2D
var cam_idle: Tween
var live_lights := 0  # Deckel für kurzlebige Zauberlichter (Web-Performance)
var shock_live := false
var ui_layer: CanvasLayer
var boss_bar_fill: ColorRect
var boss_bar_holder: Control
var boss_note: Label       # Zeile unter der Boss-Leiste: Aufladen, Schild, Mauer
var round_no := 0          # laufende Rundennummer (1 = erste Runde)

## Balancing-Bot (env AUTOBATTLE): "" = Mensch spielt, sonst "smart" | "naive".
## Der Bot plant den ganzen Zug voraus und legt die Menü-Antworten in die
## Warteschlange; _menu und _pick_enemy ziehen sie dort ab.
var auto_mode := ""
var auto_queue: Array = []

## Statuseffekte der Helden: h["status"] = {name: verbleibende Züge}.
##   poison   Schaden zu Beginn des eigenen Zuges, endet durch jede Heilung
##   isolated kann weder geheilt noch wiederbelebt werden
##   silenced Fähigkeiten-Menü gesperrt
const STATUS_TAG := {"poison": "PSN", "isolated": "CUT", "silenced": "MUTE"}

## Thema des Bosses in diesem Kampf, ohne Boss das der Arena.
func _theme() -> String:
	return boss_def.get("theme", arena_theme)

## Farben des aktuellen Themas.
func _style() -> Dictionary:
	return THEME_STYLE[_theme()]

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

## Löscht einen Effekt nach "sec" Sekunden (Partikel ausklingen lassen).
func _expire(n: Node, sec: float) -> void:
	get_tree().create_timer(sec).timeout.connect(n.queue_free)

func _has_status(h: Dictionary, st: String) -> bool:
	return int((h.get("status", {}) as Dictionary).get(st, 0)) > 0

func _say(text: String) -> void:
	msg_label.text = text
	msg_label.visible = text != ""   # das Textband verschwindet mit dem Text
	# Balancing-Lauf mit env AUTOLOG: Kampfprotokoll samt LP-Stand mitschreiben.
	if auto_mode != "" and text != "" and OS.get_environment("AUTOLOG") != "":
		var hp := []
		for h in heroes:
			hp.append("%d/%d" % [h["data"]["hp"], h["data"]["mp"]])
		var ehp := []
		for e in enemies:
			if e["alive"]:
				ehp.append(str(e["hp"]))
		print("  R%-2d [%s | %s] %s" % [round_no, " ".join(hp), " ".join(ehp), text])

## Beendet die Deckung (verfällt zu Beginn des nächsten eigenen Zuges).
func _end_defend(h: Dictionary) -> void:
	h["defending"] = false
	_end_defend_node(h)

func _end_defend_node(h: Dictionary) -> void:
	if h.get("guard") != null and is_instance_valid(h["guard"]):
		var g: Node = h["guard"]
		var ft := g.create_tween()
		ft.tween_property(g, "modulate:a", 0.0, 0.2)
		ft.tween_callback(g.queue_free)
	h["guard"] = null

## Einmal-pro-Kampf-Fähigkeiten (z. B. Nuke): Nutzung je Held in h["used_once"]
## (Array der Fähigkeitsnamen) vermerken.
func _once_used(h: Dictionary, ab: Dictionary) -> bool:
	return ab["name"] in h.get("used_once", [])

func _mark_once_used(h: Dictionary, ab: Dictionary) -> void:
	if not h.has("used_once"):
		h["used_once"] = []
	if not (ab["name"] in h["used_once"]):
		h["used_once"].append(ab["name"])

## Gehört der Wolf zu dieser Figur?
func _has_wolf(u: Dictionary) -> bool:
	return not wolf.is_empty() and u.has("data") and u["data"]["id"] == "serena"

func _alive_enemies() -> Array:
	return enemies.filter(func(e: Dictionary) -> bool: return e["alive"])
