class_name BattleUi
extends BattleStage
## Kampf-UI: Partyleiste, Bossleiste, Auswahlmenüs, Zielwahl, Item-Menü,
## Eingabe-Handling (_unhandled_input).
## Teil der Battle-Vererbungskette (siehe CLAUDE.md).

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui_layer = layer
	get_tree().call_group("touch_pad", "fight_mode", true)
	tree_exiting.connect(func() -> void: get_tree().call_group("touch_pad", "fight_mode", false))
	# Tiefenunschärfe, Farbstimmung und dunkler Rand: nur die Bühne, die Fenster
	# kommen später obendrauf.
	var pal := _palette()
	layer.add_child(Fx.finish([2.2, 1.6, 0.46, 0.28], [pal["grade_top"], pal["grade_bottom"]]))
	# Zwei getrennte Felder statt eines Kastens über die ganze Breite: der
	# Boden der Arena bleibt dazwischen sichtbar.
	var menu_panel := PanelContainer.new()
	menu_panel.position = Vector2(20, 380)
	menu_panel.custom_minimum_size = Vector2(476, 148)
	menu_panel.add_theme_stylebox_override("panel", Fx.panel_style(0.72, 10))
	layer.add_child(menu_panel)
	var party_panel := PanelContainer.new()
	party_panel.position = Vector2(520, 380)
	party_panel.custom_minimum_size = Vector2(420, 148)
	party_panel.add_theme_stylebox_override("panel", Fx.panel_style(0.72, 10))
	layer.add_child(party_panel)
	command_panels = [menu_panel, party_panel]
	menu_panel.modulate.a = 0.0
	# Menü in einem ScrollContainer: bei vielen Einträgen (z. B. Milos volle
	# Fähigkeitenliste) rollt der Ausschnitt mit, damit die Auswahl immer
	# sichtbar bleibt statt unten aus dem Panel zu laufen.
	menu_scroll_c = ScrollContainer.new()
	# Feste Breite: lange Einträge brechen um, statt die Party-Leiste nach
	# rechts aus dem Bild zu schieben.
	menu_scroll_c.custom_minimum_size = Vector2(456, 128)
	menu_scroll_c.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	menu_scroll_c.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	# Weder Rahmen noch Scrollbalken dürfen Tastatur-Fokus greifen — sonst
	# verschluckt der Scrollbalken die Hoch/Runter-Eingaben der Menüführung.
	menu_scroll_c.focus_mode = Control.FOCUS_NONE
	menu_scroll_c.get_v_scroll_bar().focus_mode = Control.FOCUS_NONE
	menu_panel.add_child(menu_scroll_c)
	menu_box = VBoxContainer.new()
	menu_box.custom_minimum_size = Vector2(444, 0)
	menu_box.add_theme_constant_override("separation", 0)
	menu_scroll_c.add_child(menu_box)
	party_box = VBoxContainer.new()
	party_box.add_theme_constant_override("separation", 5)
	party_panel.add_child(party_box)
	for h in heroes:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		party_box.add_child(row)
		# Porträt, gerahmt, blickt wie im Kampf nach links.
		var pf := PanelContainer.new()
		var pstyle := StyleBoxFlat.new()
		pstyle.bg_color = Color(0.22, 0.17, 0.34, 0.80)
		pstyle.border_color = Color(0.90, 0.74, 0.46, 0.7)
		pstyle.set_border_width_all(1)
		pstyle.set_corner_radius_all(2)
		pstyle.set_content_margin_all(2)
		pf.add_theme_stylebox_override("panel", pstyle)
		row.add_child(pf)
		var port := TextureRect.new()
		# Kopf aus dem großen Gesprächsporträt
		port.texture = Figures.crop("face", h["data"]["id"], Rect2(34, 22, 92, 92))
		port.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		port.custom_minimum_size = Vector2(34, 34)
		# Ohne das bestimmt die Textur die Zeilenhöhe —
		# dann rutscht die dritte Party-Zeile unten aus dem Bild.
		port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		port.flip_h = true
		pf.add_child(port)
		if h["data"]["id"] == "serena":
			_wolf_badge(port)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 2)
		col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(col)
		# Name, Stufe, LP, MP, Zustand: feste Spalten, damit nichts springt
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 0)
		col.add_child(line)
		h["cells"] = []
		for wide: int in [70, 50, 104, 86, 60]:
			var l := Label.new()
			l.add_theme_font_size_override("font_size", 16)
			l.custom_minimum_size.x = wide
			line.add_child(l)
			(h["cells"] as Array).append(l)
		var bars := HBoxContainer.new()
		bars.add_theme_constant_override("separation", 10)
		col.add_child(bars)
		h["hp_fill"] = _make_bar(bars, BAR_W, 10, Color(0.35, 0.95, 0.45))
		h["mp_fill"] = _make_bar(bars, MP_BAR_W, 10, Color(0.35, 0.55, 1.0), Color(0.65, 0.75, 1.0, 0.85))
	msg_label = Label.new()
	msg_label.position = Vector2(24, 58 if boss_def.is_empty() else 84)  # Bosse: unter Leiste und Zustandszeile
	msg_label.visible = false
	msg_label.add_theme_stylebox_override("normal", Fx.ribbon_style(0.72, 8))
	# Lange Sätze (Boss-Dialoge) brechen um statt rechts aus dem Bild zu laufen.
	msg_label.custom_minimum_size = Vector2(900, 0)
	msg_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg_label.add_theme_font_size_override("font_size", 20)
	msg_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	layer.add_child(msg_label)
	cursor = Polygon2D.new()
	cursor.polygon = PackedVector2Array([Vector2(0, 0), Vector2(16, 8), Vector2(0, 16)])
	cursor.color = Color(1.0, 0.9, 0.3)
	cursor.visible = false
	add_child(cursor)
	var pulse := create_tween().set_loops()
	pulse.tween_property(cursor, "scale", Vector2(1.3, 1.3), 0.35) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pulse.tween_property(cursor, "scale", Vector2.ONE, 0.35) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if not boss_def.is_empty():
		_build_boss_bar()
	_refresh_party()

## Yukis Kopf in der Ecke von Helens Porträt: eine Leiste für beide.
func _wolf_badge(port: Control) -> void:
	var badge := TextureRect.new()
	badge.texture = Figures.crop("face", "wolf", Rect2(28, 40, 96, 96))
	badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	badge.flip_h = true
	badge.position = Vector2(14, 14)
	badge.size = Vector2(24, 24)
	port.add_child(badge)

## Kleine Statusleiste (dunkler Rahmen + farbige Füllung); liefert die Füllung.
## Dahinter liegt eine „Ghost"-Füllung, die Verluste verzögert nachzieht —
## der klassische Damage-Lag-Balken.
func _make_bar(parent: Control, w: int, h: int, color: Color,
		ghost_color := Color(1.0, 0.55, 0.4, 0.85)) -> ColorRect:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(w, h)
	parent.add_child(holder)
	var bg := ColorRect.new()
	bg.size = Vector2(w, h)
	bg.color = Color(0, 0, 0, 0.6)
	holder.add_child(bg)
	var ghost := ColorRect.new()
	ghost.position = Vector2(1, 1)
	ghost.size = Vector2(w - 2, h - 2)
	ghost.color = ghost_color
	holder.add_child(ghost)
	var fill := ColorRect.new()
	fill.position = Vector2(1, 1)
	fill.size = Vector2(w - 2, h - 2)
	fill.color = color
	holder.add_child(fill)
	fill.set_meta("ghost", ghost)
	return fill

## Große Boss-HP-Leiste oben in der Mitte (erscheint beim Auftritt).
func _build_boss_bar() -> void:
	boss_bar_holder = Control.new()
	boss_bar_holder.position = Vector2(270, 44)
	boss_bar_holder.modulate.a = 0.0
	ui_layer.add_child(boss_bar_holder)
	var st := _style()
	var name_l := Label.new()
	name_l.text = "☠  %s  ☠" % boss_def["name"].to_upper()
	name_l.position = Vector2(0, -30)
	name_l.custom_minimum_size = Vector2(420, 0)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.add_theme_font_size_override("font_size", 20)
	name_l.add_theme_color_override("font_color", st["banner"])
	name_l.add_theme_color_override("font_outline_color", (st["banner_outline"] as Color).darkened(0.7))
	name_l.add_theme_constant_override("outline_size", 10)
	boss_bar_holder.add_child(name_l)
	var bg := ColorRect.new()
	bg.size = Vector2(420, 16)
	bg.color = Color(0, 0, 0, 0.7)
	boss_bar_holder.add_child(bg)
	var border := ColorRect.new()
	border.size = Vector2(424, 20)
	border.position = Vector2(-2, -2)
	border.color = st["bar_border"]
	border.show_behind_parent = true
	bg.add_child(border)
	boss_bar_fill = ColorRect.new()
	boss_bar_fill.position = Vector2(1, 1)
	boss_bar_fill.size = Vector2(418, 14)
	boss_bar_fill.color = st["bar"]
	bg.add_child(boss_bar_fill)
	# Zustandszeile unter der Leiste: Aufladen, Goldschild, Mauer.
	boss_note = Label.new()
	boss_note.position = Vector2(0, 18)
	boss_note.custom_minimum_size = Vector2(420, 0)
	boss_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_note.add_theme_font_size_override("font_size", 15)
	boss_note.add_theme_color_override("font_color", Color(1.0, 0.92, 0.6))
	boss_note.add_theme_color_override("font_outline_color", Color.BLACK)
	boss_note.add_theme_constant_override("outline_size", 5)
	boss_bar_holder.add_child(boss_note)

## Schreibt den aktuellen Boss-Zustand unter die Leiste (leer = nichts Besonderes).
func _refresh_boss_note(e: Dictionary) -> void:
	if boss_note == null:
		return
	var parts := []
	if String(e.get("charge", "")) != "":
		parts.append("CHARGING %s - DEFEND!" % String(e.get("charge_name", "")).to_upper())
	if int(e.get("shield", 0)) > 0:
		parts.append("GOLD SHIELD %d" % int(e["shield"]))
	if int(e.get("wall", 0)) > 0:
		parts.append("WALL OF HATE x%d" % int(e["wall"]))
	boss_note.text = "   ".join(parts)

## ---------- Statuseffekte der Helden ----------
const STATUS_TEXT := {"poison": "Poisoned!", "isolated": "Cut off!", "silenced": "Silenced!"}
const STATUS_COLOR := {"poison": Color(0.6, 1.0, 0.35), "isolated": Color(1.0, 0.5, 0.4),
	"silenced": Color(0.8, 0.85, 0.95)}

## Kürzel hinter der Party-Zeile, z. B. "  [PSN 2] [MUTE 1]".
func _status_tags(h: Dictionary) -> String:
	var out := ""
	var stt: Dictionary = h.get("status", {})
	for k: String in stt:
		if int(stt[k]) > 0:
			out += " [%s %d]" % [STATUS_TAG.get(k, k), int(stt[k])]
	return (" " + out) if out != "" else ""

func _add_status(h: Dictionary, st: String, turns: int) -> void:
	if h["data"]["hp"] <= 0:
		return
	if not h.has("status"):
		h["status"] = {}
	h["status"][st] = maxi(int(h["status"].get(st, 0)), turns)
	_float_text(h["sprite"].position + Vector2(0, -36), STATUS_TEXT.get(st, st),
		STATUS_COLOR.get(st, Color.WHITE), 22)
	_refresh_party()

## Jede Heilung spült das Gift aus.
func _cure_poison(h: Dictionary) -> void:
	if _has_status(h, "poison"):
		h["status"].erase("poison")
		_float_text(h["sprite"].position + Vector2(0, -36), "Cured", Color(0.7, 1.0, 0.8), 20)
		_refresh_party()

## Zu Beginn des eigenen Zuges: Gift zehrt (tötet aber nie), Zähler laufen ab.
func _tick_status(h: Dictionary) -> void:
	var stt: Dictionary = h.get("status", {})
	if stt.is_empty() or h["data"]["hp"] <= 0:
		return
	if _has_status(h, "poison"):
		var d: Dictionary = h["data"]
		var dmg := mini(maxi(int(d["max_hp"] * 0.07), 3), d["hp"] - 1)
		if dmg > 0:
			d["hp"] -= dmg
			_say("The poison eats at %s." % d["name"])
			_float_text(h["sprite"].position, str(dmg), Color(0.6, 1.0, 0.35), 24)
			_burst(h["sprite"].position, Color(0.5, 0.95, 0.3), 6, 70)
			AudioManager.play_sfx("splat")
			await _wait(0.55)
	for k: String in stt.keys():
		stt[k] = int(stt[k]) - 1
		if int(stt[k]) <= 0:
			stt.erase(k)
	_refresh_party()

func _refresh_party() -> void:
	for h in heroes:
		var d: Dictionary = h["data"]
		var texts := [d["name"], "Lv %d" % d.get("level", 1), "HP %d/%d" % [d["hp"], d["max_hp"]], "MP %d/%d" % [d["mp"], d["max_mp"]], _status_tags(h).strip_edges()]
		for i in texts.size():
			var l: Label = h["cells"][i]
			l.text = texts[i]
			l.add_theme_color_override("font_color", Color(1, 0.4, 0.4) if d["hp"] <= d["max_hp"] / 4 else Color.WHITE)
		var hp_ratio: float = float(d["hp"]) / float(d["max_hp"])
		(h["hp_fill"] as ColorRect).color = Color(0.35, 0.95, 0.45) if hp_ratio > 0.5 \
			else (Color(0.95, 0.8, 0.25) if hp_ratio > 0.25 else Color(0.95, 0.3, 0.2))
		_slide_bar(h["hp_fill"], BAR_W, hp_ratio)
		_slide_bar(h["mp_fill"], MP_BAR_W, float(d["mp"]) / float(d["max_mp"]))

## Fährt einen Balken auf seinen neuen Füllstand (0 bis 1); der helle Rest
## dahinter (siehe _make_bar) zieht verzögert nach.
func _slide_bar(fill: ColorRect, full: int, share: float) -> void:
	var wide := (full - 2) * clampf(share, 0.0, 1.0)
	fill.create_tween().tween_property(fill, "size:x", wide, 0.35) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_lag_ghost(fill, wide)

## Zieht die Ghost-Füllung eines Balkens mit Verzögerung nach.
func _lag_ghost(fill: ColorRect, target_w: float) -> void:
	var ghost: ColorRect = fill.get_meta("ghost")
	var tw := ghost.create_tween()
	tw.tween_interval(0.4)
	tw.tween_property(ghost, "size:x", target_w, 0.45) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _refresh_boss_bar(e: Dictionary) -> void:
	if boss_bar_fill == null:
		return
	var ratio := clampf(float(e["hp"]) / e["max_hp"], 0.0, 1.0)
	var tw := boss_bar_fill.create_tween()
	tw.tween_property(boss_bar_fill, "size:x", 418.0 * ratio, 0.4) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

## Sagt ab: Meldung und Fehlerton. Liefert false = der Zug ist nicht verbraucht.
func _refuse(text: String) -> bool:
	_say(text)
	AudioManager.play_sfx("error")
	return false

## Auswahl-Einträge „Für <Name>" für alle Party-Mitglieder (beliebige Größe).
func _ally_entries() -> Array:
	var names := []
	for hh in heroes:
		names.append("For " + hh["data"]["name"])
	return names

## Zeigt ein Auswahlmenü und wartet auf die Antwort: Nummer des Eintrags oder -1
## für Zurück. dim_indices = gesperrte Einträge.
func _menu(entries: Array, h: Dictionary, dim_indices: Array = []) -> int:
	# Balancing-Bot: die Antwort steht schon in der Warteschlange.
	if auto_mode != "":
		await get_tree().process_frame
		return int(auto_queue.pop_front()) if not auto_queue.is_empty() else -1
	if h["data"]["hp"] > 0:
		(h["sprite"] as Sprite2D).modulate = Color.WHITE
	current_menu = entries
	menu_dim = dim_indices
	# Vorauswahl ist immer die oberste AKTIVE (nicht gesperrte) Fähigkeit.
	menu_index = _first_selectable()
	ui_state = "menu"
	menu_scroll_c.scroll_vertical = 0
	_build_menu_rows()
	_refresh_menu_highlight()
	# Erst nach dem Layout der frisch erzeugten Labels lässt sich die
	# Scrollposition sauber setzen — sonst landet ensure_control_visible daneben
	# (der aktive Eintrag rutschte oben aus dem Rahmen). Zwei Frames warten,
	# dann den aktiven Eintrag exakt an den oberen Rand rollen.
	menu_box.modulate.a = 0.0
	await get_tree().process_frame
	await get_tree().process_frame
	_scroll_active_to_top()
	var fade := menu_box.create_tween()
	fade.tween_property(menu_box, "modulate:a", 1.0, 0.15)
	await _choice_made
	_clear_menu()
	return choice

## Erster nicht gesperrter (aktiver) Menüeintrag — die Standard-Vorauswahl.
func _first_selectable() -> int:
	for i in current_menu.size():
		if not menu_dim.has(i):
			return i
	return 0

## Nächster aktiver Eintrag ab `from` in Richtung `delta` (überspringt gesperrte).
## Gibt `from` zurück, wenn in dieser Richtung nichts Aktives mehr kommt.
func _next_selectable(from: int, delta: int) -> int:
	var i := from + delta
	while i >= 0 and i < current_menu.size():
		if not menu_dim.has(i):
			return i
		i += delta
	return from

## Verbrauchter Zug: die Figur wird leicht ausgegraut, bis die Runde herum ist.
## Wer in voller Farbe steht, ist am Zug.
## Gefallene bleiben unberührt — die haben ihre eigene Einfärbung.
func _set_spent(h: Dictionary, spent: bool) -> void:
	if h.is_empty() or not is_instance_valid(h["sprite"]):
		return
	if h["data"]["hp"] <= 0:
		return
	var s: Sprite2D = h["sprite"]
	var tone := Color(0.62, 0.64, 0.74) if spent else Color.WHITE
	s.create_tween().tween_property(s, "modulate", tone, 0.25) \
		.set_trans(Tween.TRANS_SINE)

## Kampfbereitschaft: wer am Zug ist, tritt einen Schritt vor und richtet sich auf.
## Umschließt den ganzen Zug (in _run_battle), damit es nicht bei jedem Untermenü
## zuckt.
func _ready_pose(h: Dictionary, on: bool) -> void:
	if h["data"]["hp"] <= 0:
		return
	var s: Sprite2D = h["sprite"]
	var base: Vector2 = s.get_meta("base_scale", s.scale)
	var tw := create_tween()
	if on:
		tw.tween_property(s, "position:x", h["home"].x - 18.0, 0.22) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(s, "scale", base * Vector2(1.05, 1.05), 0.22) \
			.set_trans(Tween.TRANS_SINE)
	else:
		tw.tween_property(s, "position:x", h["home"].x, 0.2) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.parallel().tween_property(s, "scale", base, 0.2).set_trans(Tween.TRANS_SINE)

## Baut die Menü-Zeilen EINMAL beim Öffnen auf. (Bei jeder Navigation nur den
## Highlight ändern statt alles neu zu erzeugen — sonst geraten Layout und
## Auto-Scroll durcheinander, und man kann z. B. nicht mehr nach oben rollen.)
func _build_menu_rows() -> void:
	for c in menu_box.get_children():
		c.queue_free()
	menu_rows = []
	# Zum Antippen braucht jede Zeile Platz für einen Finger.
	var big := TouchControls.on_screen(get_tree())
	var tall := 210.0 if big else 128.0
	menu_scroll_c.custom_minimum_size.y = tall
	command_panels[0].custom_minimum_size.y = tall + 20.0
	command_panels[0].size.y = tall + 20.0
	command_panels[0].position.y = 508.0 - tall
	for i in current_menu.size():
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 18 if big else 17)
		l.custom_minimum_size = Vector2(444, 42 if big else 0)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_constant_override("line_spacing", 0)
		menu_box.add_child(l)
		menu_rows.append(l)
	_show_menu_panel(true)

## Aktualisiert nur Text/Farbe je Zeile (das Scrollen erledigen die Aufrufer).
func _refresh_menu_highlight() -> void:
	for i in menu_rows.size():
		var l: Label = menu_rows[i]
		l.text = ("> " if i == menu_index else "  ") + str(current_menu[i])
		var col := Color.WHITE if i == menu_index else Color(0.65, 0.65, 0.72)
		if menu_dim.has(i):
			# Gesperrte Einträge bleiben durchgängig gedämpft (nie vorgewählt).
			col = Color(0.42, 0.42, 0.5)
		l.add_theme_color_override("font_color", col)

## Rollt den aktiven Eintrag exakt an den OBEREN Rand (beim Öffnen des Menüs).
func _scroll_active_to_top() -> void:
	if menu_index < menu_rows.size():
		menu_scroll_c.scroll_vertical = int((menu_rows[menu_index] as Control).position.y)

## Rollt minimal, damit der aktive Eintrag sichtbar bleibt (bei Navigation).
func _scroll_keep_visible() -> void:
	if menu_index < menu_rows.size():
		menu_scroll_c.ensure_control_visible(menu_rows[menu_index])

func _clear_menu() -> void:
	ui_state = "none"
	for c in menu_box.get_children():
		c.queue_free()
	menu_rows = []
	cursor.visible = false
	_show_menu_panel(false)

## Das Menüfeld ist nur da, solange etwas zu wählen ist: während der Angriffe
## gehört die Fläche der Bühne.
func _show_menu_panel(on: bool) -> void:
	var p: Control = command_panels[0]
	if on:
		p.modulate.a = 1.0
		return
	# Erst im nächsten Bild prüfen: beim Wechsel zwischen zwei Menüs nicht blinken.
	await get_tree().process_frame
	if menu_rows.is_empty() and p.modulate.a > 0.9:
		p.create_tween().tween_property(p, "modulate:a", 0.0, 0.14)

func _pick_enemy() -> int:
	var alive := []
	for i in enemies.size():
		if enemies[i]["alive"]:
			alive.append(i)
	if alive.size() == 1:
		return alive[0]
	if auto_mode != "":
		await get_tree().process_frame
		var want: int = int(auto_queue.pop_front()) if not auto_queue.is_empty() else alive[0]
		return want if alive.has(want) else alive[0]
	current_menu = alive
	menu_index = 0
	ui_state = "target"
	_update_cursor()
	_say("Tap a target (B: Back)" if TouchControls.on_screen(get_tree()) else "Choose a target (Z: OK, X: Back)")
	await _choice_made
	cursor.visible = false
	_clear_outlines()
	ui_state = "none"
	_say("")
	return choice

func _update_cursor() -> void:
	var e: Dictionary = enemies[current_menu[menu_index]]
	var s: Sprite2D = e["sprite"]
	var half_w: float = s.texture.get_width() * s.scale.x * 0.5
	cursor.visible = true
	cursor.position = s.position + Vector2(-half_w - 24, -10)
	# Das gewählte Ziel bekommt zusätzlich einen hellen Umriss.
	_clear_outlines()
	_set_outline(s, Color(1.0, 0.92, 0.35, 1.0))

func _item_menu(h: Dictionary) -> bool:
	if GameState.inventory.is_empty():
		return _refuse("No items!")
	var names := GameState.inventory.keys()
	var entries := []
	for n in names:
		entries.append("%s x%d" % [n, GameState.inventory[n]])
	entries.append("Back")
	var pick: int = await _menu(entries, h)
	if pick < 0 or pick >= names.size():
		return false
	var target: int = await _menu(_ally_entries(), h)
	if target < 0:  # B/X = Zurück
		return false
	var item_name: String = names[pick]
	var item: Dictionary = GameState.ITEMS[item_name]
	var td: Dictionary = heroes[target]["data"]
	var is_revive: bool = item.get("revive", false)
	var fallen: bool = td["hp"] <= 0
	# Gefallene holt nur ein Revive zurück; Isolierte erreicht gar nichts.
	var refuse := ""
	if _has_status(heroes[target], "isolated") and (is_revive or item["hp"] > 0):
		refuse = "%s is cut off — nothing gets through!" % td["name"]
	elif is_revive and not fallen:
		refuse = "%s is still standing." % td["name"]
	elif fallen and not is_revive:
		refuse = "%s has fallen — only a Revive can help now." % td["name"]
	if refuse != "":
		_refuse(refuse)
		await _wait(0.8)
		return false
	GameState.use_item(item_name)
	if is_revive:
		td["hp"] = maxi(int(td["max_hp"] * 0.5), 1)
		heroes[target]["status"] = {}
	td["hp"] = mini(td["hp"] + item["hp"], td["max_hp"])
	td["mp"] = mini(td["mp"] + item["mp"], td["max_mp"])
	if item["hp"] > 0:
		_cure_poison(heroes[target])
	# Falls das Item einen Gefallenen zurückholt: aufrappeln lassen.
	_restore_if_revived(heroes[target])
	AudioManager.play_sfx("heal")
	_sparkle(heroes[target]["sprite"].position, Color(0.4, 1.0, 0.5))
	_float_text(heroes[target]["sprite"].position, "+" + item_name, Color(0.5, 1.0, 0.6))
	_say("%s uses %s on %s." % [h["data"]["name"], item_name, td["name"]])
	_refresh_party()
	await _wait(0.8)
	return true

## Antippen oder Anklicken. Gewählt wird erst beim Loslassen, damit sich eine lange
## Liste mit dem Finger rollen lässt.
func _input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT:
		return
	if click.pressed:
		_pressed_at = click.position
	elif click.position.distance_to(_pressed_at) < 14.0:
		if ui_state == "menu":
			_tap_menu(click.position)
		elif ui_state == "target":
			_tap_enemy(click.position)

func _tap_menu(at: Vector2) -> void:
	if not menu_scroll_c.get_global_rect().has_point(at):
		return
	for i in menu_rows.size():
		if not (menu_rows[i] as Control).get_global_rect().has_point(at):
			continue
		if menu_dim.has(i):
			AudioManager.play_sfx("error")
			return
		menu_index = i
		_refresh_menu_highlight()
		_choose(i)
		return

## Trifft der Finger mehrere Gegner, zählt der mit der näheren Mitte.
func _tap_enemy(at: Vector2) -> void:
	var best := -1
	var near := INF
	for i: int in current_menu:
		var s: Sprite2D = enemies[i]["sprite"]
		var box := s.get_global_transform_with_canvas() * s.get_rect()
		var d := box.get_center().distance_to(at)
		if box.grow(16.0).has_point(at) and d < near:
			near = d
			best = i
	if best >= 0:
		_choose(best)

func _choose(what: int) -> void:
	choice = what
	AudioManager.play_sfx("menu")
	_choice_made.emit()

func _unhandled_input(event: InputEvent) -> void:
	if ui_state == "menu":
		if event.is_action_pressed("move_up"): _menu_move(-1)
		elif event.is_action_pressed("move_down"): _menu_move(1)
		elif event.is_action_pressed("confirm"):
			_choose(menu_index)
		elif event.is_action_pressed("cancel"):
			# B / X ist immer Zurück bzw. Überspringen.
			_choose(-1)
	elif ui_state == "target":
		if event.is_action_pressed("move_up") or event.is_action_pressed("move_left"):
			menu_index = (menu_index - 1 + current_menu.size()) % current_menu.size()
			AudioManager.play_sfx("menu")
			_update_cursor()
		elif event.is_action_pressed("move_down") or event.is_action_pressed("move_right"):
			menu_index = (menu_index + 1) % current_menu.size()
			AudioManager.play_sfx("menu")
			_update_cursor()
		elif event.is_action_pressed("confirm"):
			_choose(current_menu[menu_index])
		elif event.is_action_pressed("cancel"):
			choice = -1
			_choice_made.emit()

func _menu_move(delta: int) -> void:
	var ni := _next_selectable(menu_index, delta)
	if ni == menu_index:
		return  # kein weiterer aktiver Eintrag in dieser Richtung
	menu_index = ni
	AudioManager.play_sfx("menu")
	_refresh_menu_highlight()
	_scroll_keep_visible()
