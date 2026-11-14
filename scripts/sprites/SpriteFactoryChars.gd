class_name SpriteFactoryChars
extends SpriteFactoryLib
## Helden- und Roboter-Sprites: Feld-/Kampfgrafiken, Waffen, Posen,
## Raketen/Meteor/Bombe.
## Teil der SpriteFactory-Kette: SpriteFactoryLib > SpriteFactoryChars > SpriteFactory.

# Feldfigur aus dem CC0-Pack (Idle-Pose). dir wird ignoriert (DTII blickt
# nach rechts; das Feld spiegelt für „links").
static func character(id: String, dir: String, frame: int) -> Texture2D:
	return field_char(id, false, frame, dir)

## Feldfigur mit Zustand: laufend → Gehzyklus, sonst Atmen. Karte und Kampf
## zeigen dieselben LPC-Figuren; der Aufrufer stellt sie auf FIELD_CHAR_SCALE.
static func field_char(id: String, walking: bool, frame: int, dir := "side") -> Texture2D:
	return LpcSprites.field(id, walking, frame, dir)

## ---------- Detaillierte Kampf-Sprites der Helden (blicken nach links) ----------

## Kampf-Sprite eines Helden aus dem CC0-Pack (16x28, idle f0..f3).
static func hero_battle(id: String) -> Texture2D:
	return hero_battle_frame(id, 0)

## Kampfsprite eines Helden aus den LPC-Blättern (Posen siehe
## LpcSprites.HERO_ANIM); im Kampf einheitlich auf LpcSprites.BATTLE_SCALE.
static func hero_battle_frame(id: String, frame: int, anim := "idle") -> Texture2D:
	return LpcSprites.hero(id, frame, anim)

## Richtige Rakete (blickt nach rechts, Drehung übernimmt die Flugbahn):
## Metallrumpf mit Lichtkante, roter Bugkegel, Leitwerk, Ring-Details;
## 2 Abgas-Frames — der große weiche Feuerschweif kommt zur Laufzeit
## als additives Kenney-Flammen-Sprite dazu.
static func rocket(frame: int) -> Texture2D:
	var key := "rocket_%d" % (frame % 2)
	if _cache.has(key):
		return _cache[key]
	var hull := Color(0.80, 0.82, 0.87); var lite := Color(0.95, 0.96, 1.0)
	var dark := Color(0.42, 0.45, 0.53); var joint := Color(0.25, 0.27, 0.33)
	var nose := Color(0.85, 0.22, 0.16); var nose_l := Color(1.0, 0.45, 0.35)
	var fin := Color(0.55, 0.58, 0.66)
	var img := _img(22, 10)
	# Rumpf (leicht spindelförmig): Mitte 4px hoch, Enden 2px
	img.fill_rect(Rect2i(5, 3, 11, 4), hull)
	img.fill_rect(Rect2i(5, 3, 11, 1), lite)      # Lichtkante oben
	img.fill_rect(Rect2i(5, 6, 11, 1), dark)      # Schattenkante unten
	# Bugkegel (zugespitzt)
	img.fill_rect(Rect2i(16, 3, 2, 4), nose)
	img.fill_rect(Rect2i(16, 3, 2, 1), nose_l)
	img.fill_rect(Rect2i(18, 4, 2, 2), nose)
	img.set_pixel(20, 4, nose); img.set_pixel(20, 5, nose)
	img.set_pixel(21, 4, nose_l)
	# Trennring + Bullauge
	img.fill_rect(Rect2i(15, 3, 1, 4), joint)
	img.set_pixel(12, 4, Color(0.45, 0.96, 1.0)); img.set_pixel(12, 5, Color(0.25, 0.6, 0.75))
	# Leitwerk hinten (oben/unten ausgestellt)
	img.fill_rect(Rect2i(4, 1, 3, 2), fin); img.set_pixel(4, 0, fin)
	img.fill_rect(Rect2i(4, 7, 3, 2), fin); img.set_pixel(4, 9, fin)
	img.fill_rect(Rect2i(5, 2, 2, 1), dark); img.fill_rect(Rect2i(5, 7, 2, 1), dark)
	# Heckplatte + Düse
	img.fill_rect(Rect2i(4, 3, 1, 4), joint)
	img.fill_rect(Rect2i(3, 4, 1, 2), joint)
	# Abgas-Kern direkt an der Düse (2 Frames, der weiche Rest ist Laufzeit-FX)
	if frame % 2 == 0:
		img.fill_rect(Rect2i(1, 4, 2, 2), Color(1.0, 0.85, 0.35))
		img.set_pixel(0, 4, Color(1.0, 0.55, 0.15)); img.set_pixel(0, 5, Color(1.0, 0.55, 0.15))
	else:
		img.fill_rect(Rect2i(1, 4, 2, 2), Color(1.0, 0.62, 0.2))
	var t := _tex(_outlined(img))
	_cache[key] = t
	return t

## Unregelmäßiger Gesteinsbrocken für den Meteorregen: grauer Fels mit
## Poren, Lichtkante oben rechts und glühendem Saum unten links (Flugfront).
static func meteor_rock(variant: int) -> Texture2D:
	var key := "meteor_%d" % (variant % 4)
	if _cache.has(key):
		return _cache[key]
	var base := Color(0.42, 0.38, 0.35); var dark := Color(0.26, 0.23, 0.21)
	var lite := Color(0.58, 0.54, 0.50); var glow := Color(1.0, 0.55, 0.15)
	var w := 16; var hh := 13
	var img := _img(w, hh)
	var rs := RandomNumberGenerator.new()
	rs.seed = 991 + variant
	for y in hh:
		for x in w:
			var dx := (x - w * 0.5 + 0.5) / (w * 0.46)
			var dy := (y - hh * 0.5 + 0.5) / (hh * 0.46)
			var edge := dx * dx + dy * dy + rs.randf_range(-0.16, 0.16)
			if edge <= 1.0:
				var c := base
				if rs.randf() < 0.18:
					c = dark
				elif dx * 0.6 - dy * 0.8 > 0.35:
					c = lite  # Licht von oben rechts
				img.set_pixel(x, y, c)
	# Poren/Krater
	for i in 3 + variant % 2:
		var px := rs.randi_range(3, w - 4)
		var py := rs.randi_range(3, hh - 4)
		img.set_pixel(px, py, dark)
		img.set_pixel(px + 1, py, dark)
	# Glutsaum unten links (in Flugrichtung)
	for y in hh:
		for x in w:
			if img.get_pixel(x, y).a > 0:
				var lx := x - 1; var ly := y + 1
				var open_l := lx < 0 or img.get_pixel(lx, y).a == 0.0
				var open_b := ly >= hh or img.get_pixel(x, ly).a == 0.0
				if open_l or open_b:
					if (x + y * 2) % 3 != 0:
						img.set_pixel(x, y, glow)
	var t := _tex(_outlined(img))
	_cache[key] = t
	return t

## Fallende Fliegerbombe (Spitze unten), rot blinkendes Zünderlicht.
static func bomb(frame: int) -> Texture2D:
	var key := "bomb_%d" % (frame % 2)
	if _cache.has(key):
		return _cache[key]
	var body := Color(0.30, 0.33, 0.38); var lite := Color(0.48, 0.52, 0.58)
	var fin := Color(0.20, 0.22, 0.26); var warn := Color(0.95, 0.80, 0.20)
	var img := _img(10, 16)
	# Leitwerk oben
	img.fill_rect(Rect2i(1, 0, 2, 4), fin); img.fill_rect(Rect2i(7, 0, 2, 4), fin)
	img.fill_rect(Rect2i(4, 0, 2, 3), fin)
	# Korpus
	img.fill_rect(Rect2i(2, 3, 6, 9), body)
	img.fill_rect(Rect2i(2, 3, 1, 9), lite)
	img.fill_rect(Rect2i(3, 12, 4, 2), body)
	img.fill_rect(Rect2i(4, 14, 2, 2), body)  # Spitze
	# Warnstreifen + Zünderlicht
	img.fill_rect(Rect2i(2, 7, 6, 1), warn)
	var blink := Color(1.0, 0.25, 0.2) if frame % 2 == 0 else Color(0.45, 0.12, 0.1)
	img.set_pixel(5, 5, blink)
	var t := _tex(_outlined(img))
	_cache[key] = t
	return t

## ---------- Beschwörungen: Ifrit & Leviathan (prozedural) ----------
## Große Kino-Sprites für Milos Beschwörungen. Bewusst die größte Leinwand im
## Spiel (Ifrit 40x48), damit die Nearest-Skalierung im Kampf scharf bleibt.
## Der Leviathan ist modular (Kopf/Segment/Schwanz) — der Kampf setzt ihn zur
## Laufzeit entlang einer Kurve zusammen, so schlängelt er wirklich.
## Beide blicken nach rechts (im Kampf steht der Beschworene links der Gegner).
