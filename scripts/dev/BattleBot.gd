class_name BattleBot
extends RefCounted
## Balancing-Bot (env AUTOBATTLE, siehe DevTools): liefert die Menü-Antworten für
## einen ganzen Heldenzug. Hauptmenü: 0 Attack, 1 Ability, 2 Defend, 3 Item.
## Fähigkeiten-Menü: erst die Fähigkeiten, dann die Beschwörungen, dann die
## Ultimative.
##   "smart" spielt wie ein aufmerksamer Mensch: holt Gefallene zurück, geht
##           bei angekündigten Großangriffen in Deckung, heilt rechtzeitig.
##   "naive" drischt nur drauf — damit lässt sich belegen, dass Taktik nötig ist.

## Geschätzte Wucht je Fähigkeitsart (Mehrfachtreffer stehen nicht in "power").
const SCORE := {"moonfang": 36, "dance": 62, "pierce": 30, "lance": 48, "nuke": 50}

static func plan(b: BattleBase, h: Dictionary) -> Array:
	if b.auto_mode != "smart":
		return _offense(b, h, false)
	var d: Dictionary = h["data"]
	var inv: Dictionary = GameState.inventory
	# 1) Gefallene zurückholen.
	if inv.get("Revive", 0) > 0:
		for i in b.heroes.size():
			if b.heroes[i]["data"]["hp"] <= 0 and not b._has_status(b.heroes[i], "isolated"):
				return _item("Revive", i)
	var charging := false
	for e in b.enemies:
		if e["alive"] and String(e.get("charge", "")) != "":
			charging = true
	# 2) Heilen: schwächstes erreichbares Mitglied — vor einem Großangriff früher.
	var low := -1
	var low_ratio := 1.0
	for i in b.heroes.size():
		var hd: Dictionary = b.heroes[i]["data"]
		if hd["hp"] <= 0 or b._has_status(b.heroes[i], "isolated"):
			continue
		var ratio := float(hd["hp"]) / float(hd["max_hp"])
		if ratio < low_ratio:
			low_ratio = ratio
			low = i
	# Vor einem Großangriff nur im Notfall heilen (wer in Deckung geht, übersteht
	# ihn auch angeschlagen) — sonst heilen sich alle gegenseitig, statt sich zu
	# schützen.
	if low >= 0 and low_ratio < (0.3 if charging else 0.4):
		var heal := _heal(b, h, low)
		if not heal.is_empty():
			return heal
	# 3) Angekündigter Großangriff: in Deckung.
	if charging:
		return [2]
	# 4) Leere Zauberer füllen nach.
	if d["id"] != "serena" and d["mp"] < 5 and inv.get("Ether", 0) > 0:
		return _item("Ether", b.heroes.find(h))
	return _offense(b, h, true)

static func _item(item_name: String, target: int) -> Array:
	return [3, GameState.inventory.keys().find(item_name), target]

static func _heal(b: BattleBase, h: Dictionary, target: int) -> Array:
	var d: Dictionary = h["data"]
	if not b._has_status(h, "silenced"):
		var abilities: Array = d["abilities"]
		for i in abilities.size():
			var ab: Dictionary = abilities[i]
			if ab["target"] == "ally" and GameState.skill_unlocked(ab) and d["mp"] >= ab["cost"]:
				return [1, i, target]
	var td: Dictionary = b.heroes[target]["data"]
	var inv: Dictionary = GameState.inventory
	if inv.get("Elixir", 0) > 0 and td["max_hp"] - td["hp"] > 60:
		return _item("Elixir", target)
	if inv.get("Potion", 0) > 0:
		return _item("Potion", target)
	if inv.get("Elixir", 0) > 0:
		return _item("Elixir", target)
	return []

## Stärkster bezahlbarer Angriff. keep_reserve: Heiler behalten MP für eine Heilung.
static func _offense(b: BattleBase, h: Dictionary, keep_reserve: bool) -> Array:
	var d: Dictionary = h["data"]
	var alive := []
	for i in b.enemies.size():
		if b.enemies[i]["alive"]:
			alive.append(i)
	# Ziel: erst die Verstärkung (wenig LP), dann der Boss.
	var tgt: int = alive[0]
	for i: int in alive:
		if b.enemies[i]["hp"] < b.enemies[tgt]["hp"]:
			tgt = i
	var pick_target := [tgt] if alive.size() > 1 else []
	if b._has_status(h, "silenced"):
		return [0] + pick_target
	var abilities: Array = d["abilities"]
	var summons: Array = d.get("summons", [])
	if not (d.get("ultimate", {}) as Dictionary).is_empty() and not h["ult_used"]:
		return [1, abilities.size() + summons.size()]
	var reserve := 0
	if keep_reserve:
		for ab: Dictionary in abilities:
			if ab["target"] == "ally" and GameState.skill_unlocked(ab):
				reserve = ab["cost"]
	for i in range(summons.size() - 1, -1, -1):
		var sm: Dictionary = summons[i]
		if GameState.skill_unlocked(sm) and not b._once_used(h, sm) \
				and d["mp"] - sm["cost"] >= reserve:
			return [1, abilities.size() + i]
	var best := -1
	var best_score := 0.0
	for i in abilities.size():
		var ab: Dictionary = abilities[i]
		if ab["target"] == "ally" or not GameState.skill_unlocked(ab):
			continue
		if b._once_used(h, ab):
			continue
		if d["mp"] - ab["cost"] < reserve:
			continue
		var score: float = float(SCORE.get(ab["kind"], ab["power"]))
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
