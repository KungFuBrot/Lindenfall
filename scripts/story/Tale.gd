class_name Tale
extends RefCounted
## Die Geschichte als Abfolge von Szenen (Regie: Cinema) und die Gespräche, die
## sich mit dem Fortschritt ändern.
##
## Kern: Vor zwanzig Wintern ging ein Kind in den Schnee und kam nicht zurück.
## Vier Menschen gaben sich die Schuld. Drei schworen, dass so etwas nie wieder
## geschieht: der Schmied (nie wieder Kälte), der Händler (nie wieder ein Verlust),
## der Torwächter (nie wieder jemand durchs Tor). Der Vierte, Theobald, nahm ihren
## Namen vom Baum, damit niemand trauern muss. So lernte die Stille, Namen zu nehmen.
##
## Warum Menschen zu Dämonen werden: Fällt der Name vom Baum, vergisst man, wer man
## ist. Übrig bleibt nur, was man geschworen hat; dann legt sich eine Maske auf das
## leere Gesicht. Wer beim Namen gerufen wird, kommt zurück.
##
## Helen und Janosch sind Dämonenjäger. Helen weiß nicht, woher sie stammt (sie war
## das kranke Mädchen, das Kind war Mira, ihre Schwester). Yuki, ihr Wolf, trägt
## Miras Schal. Finni wurde von Konrad gebaut, dem verschwundenen Schmied, und zieht
## mit, um ihn zu finden. Ob Janosch ein Engel ist, bleibt offen: es wird nie gesagt.

const TREE := Vector3(10.0, 0, 7.45)
const GOLD := Color(1.0, 0.72, 0.36)

# Kapitelnamen: beim ersten Betreten eingeblendet; "sign" ist Bildschmuck.
const CHAPTERS := {
	"dungeon": {"title": "The Fire That Never Sleeps", "place": "The Smokeworks", "sign": "炎", "tint": Color(0.72, 1.0, 0.45)},
	"dungeon2": {"title": "The House That Counts Everything", "place": "The Corporate Spire", "sign": "金", "tint": Color(1.0, 0.82, 0.40)},
	"dungeon3": {"title": "The Gate That Never Opens", "place": "The Hate Fortress", "sign": "門", "tint": Color(1.0, 0.42, 0.30)},
	"dungeon4": {"title": "The Name No One Says", "place": "The Void", "sign": "名", "tint": Color(0.74, 0.84, 1.0)},
}

## ---------- Requisiten ----------

## Namenszettel in der Krone der Linde. glow: Schein der Zettel (0 = verblasst).
static func names(land: Land3D, glow: float, count := 26) -> void:
	var spots := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 20
	for i in count:
		var a := TAU * i / count
		var r := rng.randf_range(0.7, 1.55)
		var p := TREE + Vector3(cos(a) * r, rng.randf_range(1.95, 2.55), 0.35 + absf(sin(a)) * r * 0.75)
		spots.append([p, rng.randf_range(0.30, 0.42), rng.randf_range(-0.12, 0.12)])
	Shrine.ofuda(land, spots)
	if glow > 0.0:
		var halos := []
		for i in range(0, count, 2):
			halos.append([(spots[i][0] as Vector3) + Vector3(0, 0, 0.1), Color(GOLD, 0.30 * glow), 0.8])
		Kit3D.halos(land, halos)
		Kit3D.pulse(Kit3D.lamp(land, TREE + Vector3(0, 1.9, 1.7), GOLD, 5.0, 1.5 * glow), 3.0)

## Ein einzelner, leerer Zettel, der taumelnd zu Boden sinkt. Liefert das Blatt.
static func _falling(c: Cinema, from: Vector3, to: Vector3, secs: float, size := 0.34) -> MeshInstance3D:
	var q := Kit3D.quad(c.land, from, Vector2(0.42, 1.0) * size, Kit3D.plain(Color(0.94, 0.92, 0.86), 0.5, 0.9))
	(q.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	var spin := randf() * TAU
	q.create_tween().tween_method(func(t: float) -> void:
		var p := from.lerp(to, t)
		var loose := 1.0 - t * t
		q.position = p + Vector3(sin(t * 9.0 + spin) * 0.34 * loose, 0, 0)
		q.rotation = Vector3(-1.35 * t, sin(t * 7.0 + spin) * 0.9 * loose, cos(t * 9.0 + spin) * 0.7 * loose), 0.0, 1.0, secs)
	return q

## Handlaterne als Licht an einer Figur.
static func _carry(a: Cinema.Actor, reach := 3.4, energy := 1.6) -> OmniLight3D:
	var l := Kit3D.lamp(a.f, Vector3(0.2, 0.7, 0.6), GOLD, reach, energy)
	Kit3D.flicker(l)
	return l

## Münzregen im Konzernturm.
static func _coin_rain(c: Cinema, at: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.position = at + Vector3(0, 4.2, 0)
	p.amount = 70
	p.lifetime = 2.2
	p.preprocess = 1.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(3.4, 0.4, 1.4)
	p.gravity = Vector3(0, -3.2, 0)
	p.direction = Vector3.DOWN
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.2
	var disc := CylinderMesh.new()
	disc.top_radius = 0.07
	disc.bottom_radius = 0.07
	disc.height = 0.02
	disc.radial_segments = 10
	disc.material = Kit3D.plain(Color(1.0, 0.78, 0.30), 0.5, 0.3, 0.6)
	p.mesh = disc
	p.particle_flag_rotate_y = true
	p.angle_max = 360.0
	c.land.add_child(p)

## Großes Pinselzeichen hinter der Schrift.
static func brush(ui: Node, sign_: String, at: Vector2, size: float, tint: Color) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Fx.fetch("res://assets/glyphs/ink_%x.png" % sign_.unicode_at(0))
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.size = Vector2.ONE * size
	t.position = at - t.size * 0.5
	t.pivot_offset = t.size * 0.5
	t.modulate = tint
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(t)
	return t

## Die Gruppe steht beisammen: Helen vorn, Yuki bei ihr. Liefert die vier.
static func _hunters(c: Cinema, x: float, z: float, look := "side") -> Array[Cinema.Actor]:
	var k := 1.0 if look != "left" else -1.0
	var out: Array[Cinema.Actor] = []
	for e: Array in [["serena", 0.0, 0.0], ["wolf", 0.55, 0.95], ["milo", -1.25, -0.35], ["rax", -1.45, 0.85]]:
		out.append(c.actor(e[0], x + float(e[1]) * k, z + float(e[2]), look))
	return out

## Die Maske schwebt, rötlich angeleuchtet, ohne Bodenschatten.
static func _mask(c: Cinema, at: Vector3) -> Cinema.Actor:
	var mask := c.actor("fx", at.x, at.z, "side", "mask", 5.0)
	mask.f.position = at
	(mask.f.get_child(0) as Node3D).visible = false
	Kit3D.lamp(mask.f, Vector3(0, 0, 0.7), Color(1.0, 0.24, 0.16), 3.4, 2.2)
	AudioManager.play_sfx("possess")
	return mask

## Ein Mensch ohne Namen: der Zettel fällt leer herab, eine Maske senkt sich, und
## was er geschworen hat, nimmt seine Gestalt an. "who" steht schon im Bild.
static func _possess(c: Cinema, who: Cinema.Actor, boss: String, tint: Color) -> void:
	var at := who.f.position
	who.look("down")
	AudioManager.play_sfx("paper")
	_falling(c, at + Vector3(-0.5, 3.4, 0.5), at + Vector3(-0.35, 0.08, 0.7), 2.0)
	await c.hold(1.7)
	var mask := _mask(c, at + Vector3(0, 3.6, 0.12))
	mask.f.create_tween().tween_property(mask.f, "position:y", at.y + 1.62, 1.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	c.saturate(0.75, 1.5)
	for i in 3:
		Kit3D.smoke(c.land, at + Vector3((i - 1) * 0.5, 0.1, -0.1), Color(0.03, 0.02, 0.05, 0.85), 1.0, 14)
	await c.hold(1.75)
	who.f.create_tween().tween_method(func(t: float) -> void: who.f.tint(Color.WHITE.lerp(Color(0.02, 0.01, 0.03), t)), 0.0, 1.0, 0.5)
	c.shake(0.08)
	await c.hold(0.55)
	AudioManager.play_sfx("roar")
	c.flash(tint, 0.8)
	c.shake(0.20)
	who.f.visible = false
	mask.f.visible = false
	var demon := c.actor(boss, at.x, at.z, who.dir if who.dir == "left" else "side", "idle", 2.4)
	# Zurückweichen, bis Hut und Hörner ganz im Bild sind
	c.ride(c._cam_at, c.view(at + Vector3(0, 2.0, 0), 10.2), 1.1, c.cam.fov, 37.0)
	demon.f.ghost(Color(tint, 0.9))
	demon.f.create_tween().tween_method(func(t: float) -> void: demon.f.ghost(Color(tint, 0.9 * (1.0 - t))), 0.0, 1.0, 1.4)
	demon.play("roar", 9.0, true)
	Kit3D.lamp(c.land, at + Vector3(0, 1.6, 1.8), tint, 6.0, 2.4)
	c.saturate(0.16, 0.6)
	await c.hold(1.9)

## ---------- Eröffnung ----------
## Drei Akte: Der Winter, in dem ein Kind verschwand. Der Abend, an dem Konrad sich
## vergaß. Elf Tage später kommen die Jäger. Wer die vierte Laterne trug und wie das
## Kind hieß, bleibt offen: das erzählen erst "confession" und "naming".

static func intro(c: Cinema) -> void:
	AudioManager.hush(1.2)
	await _winter(c)
	await _autumn(c)
	await _hunters_come(c)

static func _winter(c: Cinema) -> void:
	await _lost_child(c)
	await _four_lanterns(c)

static func _autumn(c: Cinema) -> void:
	await _last_supper(c)
	await _masks(c)
	await _cold_soup(c)

## 1 Der Baum der Namen und das Kind, das hinausgeht.
static func _lost_child(c: Cinema) -> void:
	await c.stage("town", true)
	names(c.land, 1.0)
	AudioManager.play_sfx("wind")
	AudioManager.play_sfx("lullaby")
	var child := c.actor("npc_mira", 8.7, 9.0, "up")
	var light := _carry(child)
	# Was die Rückblenden später erklären, ist hier schon zu sehen: Konrads Feuer
	# brennt noch, und am Tor steht jemand.
	var beacon := _hearth(c, 6.4, 6.7)
	var keeper := c.actor("npc_warden", 12.7, 6.7, "left")
	keeper.f.tint(Color(0.10, 0.12, 0.22))
	# Zwischen den leuchtenden Zetteln hindurch hinab auf den Platz
	c.ride(c.view(TREE + Vector3(0.9, 2.45, 1.0), 6.2), c.view(TREE + Vector3(-0.4, 1.35, 1.2), 9.4), 13.0, 22.0, 30.0)
	c.curtain(0.0, 2.2)
	await c.hold(1.4)
	await c.tell("In Lindenhain, every name hangs in the old linden tree.", 4.2)
	await c.tell("When a child is born, its name is tied to a branch.", 3.8)
	await c.tell("As long as the tree remembers you, you cannot be lost.", 4.0)
	c.ride(c.view(Vector3(9.0, 0.60, 9.0), 9.0), c.view(Vector3(8.8, 0.55, 9.0), 9.0), 9.0, 19.0, 16.5)
	await c.say("A child", "Good evening, tree. Is my name still up there? Hold on to it, please. I have a long way to go tonight.")
	child.f.hop(0.12)
	await c.say("A child", "I'll be back before the soup gets cold!")
	c.hush()
	# Durch das Tor hinaus; das Licht ist noch zu sehen, als sie es nicht mehr ist
	c.walk(child, 13.5, 7.1, 5.0)
	c.ride(c.view(Vector3(10.2, 1.1, 8.6), 9.2), c.view(Vector3(13.8, 1.3, 6.6), 9.2), 7.6, 24.0, 27.0)
	c.caption("Twenty winters ago, on the longest night of the year, a child walked out into the snow.")
	await c.hold(4.9)
	AudioManager.play_sfx("wind")
	c.walk(child, 16.0, 5.7, 3.4)
	keeper.look("side")
	child.f.fade_to(0.0, 2.6)
	light.create_tween().tween_property(light, "omni_range", 1.6, 3.0)
	await c.hold(2.8)
	c.caption("Her lantern was the last thing anyone saw.")
	light.create_tween().tween_property(light, "light_energy", 0.0, 2.4)
	await c.hold(3.4)
	c.caption("")
	await c.curtain(1.0, 0.8)
	child.f.visible = false
	keeper.f.visible = false
	beacon.visible = false

## 2 Vier suchen, drei schwören, der Vierte geht allein zum Baum.
static func _four_lanterns(c: Cinema) -> void:
	var seekers: Array[Cinema.Actor] = []
	for q: Array in [["npc_smith", 4.6, 9.5], ["npc_trader", 6.1, 10.4], ["npc_warden", 7.7, 9.4], ["npc_elder", 3.1, 10.3]]:
		var a := c.actor(q[0], q[1], q[2])
		a.f.tint(Color(0.42, 0.46, 0.66))
		_carry(a, 3.0, 1.9)
		c.walk(a, float(q[1]) + 5.4, q[2], 7.2)
		seekers.append(a)
	c.ride(c.view(TREE + Vector3(-3.2, 0.9, 1.6), 8.4), c.view(TREE + Vector3(0.6, 0.9, 1.6), 8.4), 7.4, 36.0)
	c.curtain(0.0, 0.9)
	await c.tell("Four people went out to look for her.", 3.4)
	await c.tell("They called until they had no voices left.", 3.4)
	await c.curtain(1.0, 0.7)
	c.caption("")
	# Im Morgengrauen: jeder für sich
	var places: Array[Vector3] = [Vector3(6.9, 0, 9.5), Vector3(8.9, 0, 10.0), Vector3(10.9, 0, 9.5)]
	for i in 3:
		seekers[i].f.position = c.ground(places[i].x, places[i].z)
		seekers[i].look("down")
		seekers[i].play("stand", 1.4)
		seekers[i].f.tint(Color(0.86, 0.88, 1.0))
	seekers[3].f.visible = false
	c.ride(c.view(Vector3(8.9, 1.2, 9.2), 9.0), c.view(Vector3(8.9, 1.0, 9.4), 9.0), 5.0, 31.0, 28.0)
	c.curtain(0.0, 0.9)
	await c.tell("In the morning they came back without her. Each of them believed it was his fault.", 4.8)
	var oaths := [["Konrad", "No one in this valley will ever be cold again. I swear it."],
		["Aldric", "Nothing will ever be lost again. I swear it."],
		["Wendel", "No one will ever pass this gate again. I swear it."]]
	for i in 3:
		var at: Vector3 = places[i] + Vector3(-0.25, 0.42, 0)
		c.ride(c.view(at, 9.0), c.view(at + Vector3(-0.12, 0, 0), 9.0), 6.0, 14.5, 13.5)
		await c.say(oaths[i][0], oaths[i][1])
	c.hush()
	await c.curtain(1.0, 0.5)
	for i in 3:
		seekers[i].f.visible = false
	# Der Vierte: nur ein Umriss. Ein Name löst sich, sein Licht verlischt.
	var fourth := seekers[3]
	fourth.f.visible = true
	fourth.f.position = c.ground(9.6, 9.0)
	fourth.look("up")
	fourth.play("stand", 1.2)
	fourth.f.tint(Color(0.05, 0.06, 0.12))
	c.ride(c.view(TREE + Vector3(-0.1, 2.0, 1.4), 8.6), c.view(TREE + Vector3(-0.1, 1.1, 1.5), 8.6), 7.0, 26.0, 22.0)
	c.curtain(0.0, 0.7)
	c.caption("The fourth swore nothing. He went to the tree alone.")
	await c.hold(2.6)
	AudioManager.play_sfx("paper")
	var slip := _falling(c, TREE + Vector3(-0.2, 2.5, 1.9), c.ground(9.75, 9.3) + Vector3(0, 0.75, 0), 3.0)
	var glow := Kit3D.lamp(slip, Vector3(0, 0, 0.4), GOLD, 2.6, 2.4)
	await c.hold(2.9)
	glow.create_tween().tween_property(glow, "light_energy", 0.0, 1.2)
	c.saturate(0.8, 1.4)
	await c.hold(1.0)
	await c.tell("By noon, no one remembered whom they had been looking for.", 4.4)

## 3 Zwanzig Winter später: Konrad vergisst erst, warum, dann, wer er ist.
static func _last_supper(c: Cinema) -> void:
	await c.card("Twenty winters later", c.stage.bind("town"), 1.4)
	AudioManager.play_music("town")
	names(c.land, 0.35, 20)
	var hearth := _hearth(c, 6.2, 7.6)
	_kettle(hearth, Vector3(0, 1.0, 0.1))
	var konrad := c.actor("npc_smith", 8.0, 7.8, "left")
	var finni := c.actor("rax", 5.0, 8.1)
	c.ride(c.view(Vector3(6.5, 0.9, 7.8), 9.4), c.view(Vector3(6.6, 0.6, 7.8), 9.2), 14.0, 26.0, 20.0)
	await c.curtain(0.0, 0.9)
	await c.hold(0.6)
	await c.say("Finni", "The soup is ready, Konrad. You have been working for two days.")
	await c.say("Konrad", "One more house, little stove. No one may be cold. I swore it once ...", true)
	konrad.look("side")
	await c.say("Konrad", "... Odd. I don't remember why.", true)
	konrad.look("left")
	await c.say("Finni", "Then sit. Remembering is easier with soup.")
	await c.say("Konrad", "Keep it warm for me. I only want to look at the tree. I'll be right back.", true)
	c.hush()
	c.walk(konrad, 12.4, 8.9, 4.6)
	c.ride(c.view(Vector3(6.6, 0.6, 7.8), 9.2), c.view(Vector3(7.2, 0.9, 7.8), 9.2), 4.0, 20.0, 24.0)
	await c.hold(2.0)
	finni.f.hop(0.05)
	await c.say("Finni", "Keeping things warm is what I am for.")
	c.hush()
	AudioManager.hush(2.0)
	await c.curtain(1.0, 0.6)
	hearth.visible = false
	finni.f.visible = false
	# Unter der Linde
	konrad.f.visible = false
	konrad = c.actor("npc_smith", 8.6, 9.3)
	c.walk(konrad, 11.4, 9.4, 3.0)
	c.ride(c.view(TREE + Vector3(0.0, 1.7, 1.6), 8.6), c.view(TREE + Vector3(1.0, 1.1, 1.9), 8.6), 8.0, 36.0, 29.0)
	AudioManager.play_sfx("wind")
	for i in 4:
		_falling(c, TREE + Vector3(randf_range(-1.6, 1.8), randf_range(2.4, 3.6), randf_range(1.0, 2.0)),
			TREE + Vector3(randf_range(-2.4, 2.2), 0.1, randf_range(1.6, 3.2)), randf_range(3.6, 6.5), 0.32)
	c.curtain(0.0, 0.7)
	await c.tell("That autumn, the names had begun to fall by themselves.", 3.6)
	konrad.look("up")
	await c.say("Konrad", "It hung right there. My name. It began with ... What did it begin with?")
	c.hush()
	c.ride(c.view(TREE + Vector3(1.0, 1.1, 1.9), 8.6), c.view(TREE + Vector3(1.3, 1.45, 1.9), 8.6), 7.0, 29.0, 34.0)
	c.caption("Whose name falls, forgets who he is. Only his oath is left ...")
	_later(c, 3.6, c.caption.bind("... and something else moves in."))
	await _possess(c, konrad, "boss", Color(0.72, 1.0, 0.34))
	await c.hold(0.7)

## 4 Die beiden anderen, kürzer: man weiß jetzt, was geschieht.
static func _masks(c: Cinema) -> void:
	await c.card("\"Nothing will ever be lost again.\"", c.stage.bind("dungeon2", false, 13.0), 1.0)
	_coin_rain(c, Vector3(11.4, 0, 10.4))
	await _turn(c, "npc_trader", "boss2", Vector3(11.4, 0, 10.6), Color(1.0, 0.80, 0.32), "coin_hit")
	await c.card("\"No one will ever pass this gate again.\"", c.stage.bind("dungeon3", false, 13.0), 1.0)
	for x: float in [16.6, 19.8]:
		Kit3D.fire(c.land, Vector3(x, 0, 5.6), Color(1.0, 0.34, 0.16), 1.5, 6.5, 2.6)
	await _turn(c, "npc_warden", "boss3", Vector3(18.2, 0, 6.6), Color(1.0, 0.34, 0.24), "stone_rise")

## 5 Finni sucht Konrad und findet nur einen leeren Zettel.
static func _cold_soup(c: Cinema) -> void:
	await c.card("The next evening", c.stage.bind("town"), 0.9)
	names(c.land, 0.0, 16)
	AudioManager.play_sfx("wind")
	var slip := Kit3D.quad(c.land, c.ground(11.1, 10.0) + Vector3(0, 0.05, 0), Vector2(0.42, 1.0) * 0.34, Kit3D.plain(Color(0.94, 0.92, 0.86), 0.7, 0.9))
	slip.rotation = Vector3(-1.35, 0.3, 0.25)
	Kit3D.lamp(c.land, Vector3(11.1, 0.7, 10.6), Color(0.80, 0.86, 1.0), 2.2, 1.0)
	var finni := c.actor("rax", 5.4, 9.5)
	var greta := c.actor("npc_shop", 15.4, 9.2, "left")
	c.walk(finni, 8.6, 9.6, 3.6)
	c.ride(c.view(Vector3(8.0, 1.2, 9.4), 9.0), c.view(Vector3(10.6, 0.65, 9.6), 9.0), 9.0, 32.0, 22.0)
	await c.curtain(0.0, 0.9)
	await c.hold(1.0)
	await c.say("Finni", "Konrad? The soup is getting cold.")
	c.hush()
	c.walk(finni, 10.4, 9.7, 2.4)
	await c.hold(2.8)
	await c.say("Finni", "... Konrad?")
	c.hush()
	c.walk(greta, 12.2, 9.4, 2.4)
	await c.hold(1.8)
	await c.say("Greta", "He isn't here, Finni. There is only that thing in the Smokeworks now.", true)
	finni.look("down")
	await c.say("Finni", "This paper had his name on it. Now it is blank.")
	finni.look("side")
	await c.say("Greta", "I have sent for the hunters. They will need eleven days to get here.", true)
	await c.say("Finni", "Then I will keep the soup warm for eleven days.")
	c.hush()
	await c.hold(0.8)

## 6 Elf Tage später am Tor: eine Fratze, ein Wolf, zwei Jäger.
static func _hunters_come(c: Cinema) -> void:
	await c.card("Eleven days later", c.stage.bind("town"), 1.2)
	names(c.land, 0.0, 12)
	var finni := c.actor("rax", 10.4, 9.5)
	_kettle(c.land, c.ground(11.2, 9.8))
	c.ride(c.view(Vector3(10.8, 0.9, 9.4), 9.0), c.view(Vector3(9.2, 0.95, 9.4), 9.0), 4.6, 25.0, 28.0)
	c.curtain(0.0, 0.8)
	await c.hold(1.9)
	AudioManager.play_sfx("astray")
	var demon := c.actor("wutgeist", 4.6, 9.4, "side", "idle", 6.0)
	demon.f.scale = Vector3.ONE / 1.1
	Kit3D.lamp(demon.f, Vector3(0, 0.9, 0.8), Color(1.0, 0.26, 0.14), 3.6, 2.4)
	demon.f.fade(0.0)
	demon.f.fade_to(1.0, 1.2)
	demon.f.create_tween().tween_method(func(t: float) -> void: demon.f.position = c.ground(lerpf(4.6, 8.0, t), 9.4), 0.0, 1.0, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await c.hold(1.7)
	finni.look("left")
	await c.say("Finni", "Good evening. If you are Konrad, please say so now.")
	c.hush()
	demon.play("special", 9.0)
	AudioManager.play_sfx("growl")
	await c.hold(0.6)
	# Der Wolf ist schneller
	AudioManager.play_sfx("growl_wolf")
	var yuki := c.actor("wolf", 16.6, 10.0, "left")
	yuki.play("lope", 24.0)
	yuki.f.create_tween().tween_method(func(t: float) -> void:
		var up := clampf((t - 0.62) / 0.38, 0.0, 1.0)
		yuki.f.position = c.ground(lerpf(16.6, 8.75, t), lerpf(10.0, 9.55, t)) + Vector3(0, sin(up * PI) * 0.75, 0), 0.0, 1.0, 1.05)
	_later(c, 0.66, yuki.play.bind("bite", 16.0, true, 3.0))
	await c.hold(1.0)
	AudioManager.play_sfx("bite")
	c.flash(Color(1.0, 0.90, 0.86), 0.35)
	c.shake(0.14)
	demon.play("hit", 10.0, true)
	demon.f.create_tween().tween_method(func(t: float) -> void: demon.f.position = c.ground(lerpf(8.0, 6.7, t), 9.4), 0.0, 1.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var helen := c.actor("serena", 16.4, 9.2, "left")
	helen.play("run", 16.0)
	helen.f.create_tween().tween_method(func(t: float) -> void: helen.f.position = c.ground(lerpf(16.4, 7.9, t), 9.2), 0.0, 1.0, 0.95)
	await c.hold(0.55)
	yuki.play("block", 7.0)
	_later(c, 0.12, AudioManager.play_sfx.bind("katana_draw"))
	_later(c, 0.22, helen.play.bind("attack", 17.0, true, 3.0))
	_later(c, 0.68, helen.play.bind("noto", 10.0, true))   # Klinge zurück in die Scheide
	await c.hold(0.52)
	AudioManager.play_sfx("katana_heavy")
	c.flash(Color(0.86, 0.94, 1.0), 0.5)
	c.shake(0.18)
	demon.play("down", 9.0, true)
	demon.f.fade_to(0.0, 1.3)
	Kit3D.motes(c.land, demon.f.position + Vector3(0, 0.9, 0.3), Vector3(0.4, 0.5, 0.2), Color(1.0, 0.86, 0.80, 1.0), 30, 0.15, Vector3(0.1, 0.6, 0.1))
	var janosch := c.actor("milo", 16.6, 9.0, "left")
	c.walk(janosch, 12.4, 8.9, 4.4)
	await c.hold(1.5)
	helen.play("stand", 2.0)
	yuki.play("idle", 7.0)
	c.ride(c.view(Vector3(9.2, 0.95, 9.4), 9.0), c.view(Vector3(10.0, 0.62, 9.3), 9.0), 5.0, 28.0, 25.0)
	await c.say("Helen", "Yuki. Enough. It's gone.", true)
	c.hush()
	yuki.look("side")
	yuki.play("stand", 2.0)
	helen.look("side")
	finni.look("left")
	AudioManager.play_music("title")
	await c.hold(0.7)
	await c.say("Finni", "Thank you. You must be the hunters. There is soup. It is eleven days old, but it is warm.")
	finni.look("side")
	await c.say("Janosch", "Eleven days. We should have walked faster.", true)
	await c.say("Finni", "It is for my maker. Konrad, the smith. He went to look at this tree, and only a blank name was left.")
	c.hush()
	helen.look("up")
	c.ride(c.view(Vector3(8.3, 0.62, 9.2), 9.0), c.view(Vector3(8.2, 0.80, 9.2), 9.0), 8.0, 17.0, 16.0)
	await c.hold(1.2)
	await c.say("Helen", "Strange. I've never been here before. Why do I know this tree?", true)
	c.ride(c.view(Vector3(12.0, 0.55, 8.9), 9.0), c.view(Vector3(11.9, 0.55, 8.9), 9.0), 5.0, 17.0, 16.0)
	await c.say("Janosch", "... You must have seen one like it.", true)
	c.ride(c.view(Vector3(10.0, 0.62, 9.3), 9.0), c.view(Vector3(9.9, 0.62, 9.3), 9.0), 8.0, 25.0, 24.0)
	helen.look("side")
	finni.look("left")
	await c.say("Helen", "We'll find him. Can you walk?", true)
	await c.say("Finni", "He insisted on legs. I now believe he knew why.")
	c.hush()
	# Yuki heult, die Kamera steigt in die Krone, der Titel erscheint
	yuki.play("howl", 9.0, true)
	AudioManager.play_sfx("howl")
	for i in 7:
		_falling(c, TREE + Vector3(randf_range(-2.0, 2.0), randf_range(2.8, 4.4), randf_range(0.8, 1.8)),
			TREE + Vector3(randf_range(-2.8, 2.8), 0.12, randf_range(1.2, 3.2)), randf_range(5.0, 9.0), 0.30)
	c.ride(c.view(Vector3(10.0, 0.62, 9.3), 9.0), TREE + Vector3(-0.2, 5.9, 9.0), 5.0, 25.0, 30.0)
	await c.hold(2.4)
	c.flash(Color(1.0, 0.94, 0.86), 0.9)
	AudioManager.play_sfx("stamp")
	var board := Control.new()
	board.position = Vector2(150, 96)
	c.ui.add_child(board)
	Title.logo(board)
	await c.hold(3.8)
	board.create_tween().tween_property(board, "modulate:a", 0.0, 0.6)
	await c.curtain(1.0, 0.7)

## Konrads Suppenkessel: gusseisern, mit Henkel, dampft.
static func _kettle(parent: Node3D, at: Vector3) -> void:
	var b := Kit3D.Builder.new()
	var iron := Kit3D.plain(Color(0.13, 0.12, 0.14), 0.0, 0.45, 0.6)
	b.lathe(iron, at, [Vector2(0.05, 0.02), Vector2(0.17, 0.05), Vector2(0.24, 0.16), Vector2(0.22, 0.27), Vector2(0.16, 0.32), Vector2(0.18, 0.34), Vector2(0.05, 0.38), Vector2(0.0, 0.42)], 16)
	for i in 6:
		var a := PI * i / 6.0
		var z := PI * (i + 1) / 6.0
		b.beam(iron, at + Vector3(cos(a) * 0.21, 0.27 + sin(a) * 0.24, 0), at + Vector3(cos(z) * 0.21, 0.27 + sin(z) * 0.24, 0), 0.025)
	b.commit(parent)
	Kit3D.smoke(parent, at + Vector3(0, 0.45, 0), Color(0.86, 0.90, 1.0, 0.20), 0.32, 8)

## Feuerschale mit Glut. "visible" löscht alles.
static func _hearth(c: Cinema, x: float, z: float) -> Node3D:
	var hearth := Node3D.new()
	c.land.add_child(hearth)
	hearth.position = c.ground(x, z)
	var bowl := Kit3D.Builder.new()
	var iron := Kit3D.plain(Color(0.10, 0.09, 0.10), 0.0, 0.6, 0.4)
	bowl.lathe(iron, Vector3.ZERO, [Vector2(0.34, 0), Vector2(0.12, 0.14), Vector2(0.10, 0.70), Vector2(0.52, 1.05), Vector2(0.46, 1.05), Vector2(0, 0.90)], 14)
	bowl.commit(hearth)
	Kit3D.fire(hearth, Vector3(0, 1.10, 0), Color(1.0, 0.56, 0.22), 1.5, 9.0, 4.2)
	return hearth

## Ruft etwas nach einigen Sekunden auf, ohne zu warten; endet mit der Szene.
static func _later(c: Cinema, secs: float, what: Callable) -> void:
	var tw := c.create_tween()
	tw.tween_interval(secs)
	tw.tween_callback(what)

## Jemand wird zur Plage, in Kurzfassung: die Maske senkt sich, Gebrüll, Beben.
static func _turn(c: Cinema, who: String, boss: String, at: Vector3, tint: Color, sound: String) -> void:
	Kit3D.lamp(c.land, at + Vector3(-1.4, 1.8, 2.2), Color(1.0, 0.92, 0.84), 5.0, 1.7)
	var man := c.actor(who, at.x, at.z, "down")
	c.ride(c.view(at + Vector3(0, 1.1, 0), 9.0), c.view(at + Vector3(0, 1.3, 0), 9.0), 2.6, 21.0, 24.0)
	c.curtain(0.0, 0.5)
	await c.hold(0.7)
	var mask := _mask(c, at + Vector3(0, 2.9, 0.12))
	mask.f.create_tween().tween_property(mask.f, "position:y", at.y + 1.62, 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await c.hold(1.2)
	man.f.create_tween().tween_method(func(t: float) -> void: man.f.tint(Color.WHITE.lerp(Color(0.02, 0.01, 0.03), t)), 0.0, 1.0, 0.4)
	await c.hold(0.5)
	man.f.visible = false
	mask.f.visible = false
	c.flash(tint, 0.7)
	AudioManager.play_sfx("roar")
	AudioManager.play_sfx(sound)
	c.shake(0.16)
	c.actor(boss, at.x, at.z).play("roar", 9.0, true)
	c.ride(c.view(at + Vector3(0, 2.0, 0), 9.8), c.view(at + Vector3(0, 1.9, 0), 9.4), 3.0, 36.0, 35.0)
	await c.hold(2.5)

## ---------- Rückblenden: wer die Plagen einmal waren ----------

static func memory(c: Cinema, id: String) -> void:
	AudioManager.hush(1.5)
	match id:
		"boss": await _beacon(c)
		"boss2": await _half_measure(c)
		"boss3": await _open_gate(c)

## Konrad, der Schmied: ließ das Leuchtfeuer ausgehen.
static func _beacon(c: Cinema) -> void:
	await c.card("What the Baron had forgotten", c.stage.bind("town", true))
	AudioManager.play_sfx("wind")
	var hearth := _hearth(c, 6.4, 6.7)
	var konrad := c.actor("npc_smith", 7.5, 6.9, "left")
	var mira := c.actor("npc_mira", 4.9, 8.6)
	var light := _carry(mira)
	c.ride(Vector3(6.6, 3.2, 15.2), Vector3(7.6, 2.9, 14.4), 14.0, 34.0)
	await c.curtain(0.0, 0.8)
	c.walk(mira, 9.6, 8.9, 5.0)
	await c.tell("The longest night of that winter. A beacon burned at the forge.", 3.4)
	mira.look("up")
	await c.say("A child", "Leave the light on, Mister Konrad! I'm coming right back!")
	c.hush()
	c.walk(mira, 14.6, 9.4, 4.6)
	await c.tell("The wind was loud. He did not hear her.", 2.6)
	mira.f.fade_to(0.0, 1.4)
	light.create_tween().tween_property(light, "light_energy", 0.0, 1.4)
	await c.say("Konrad", "Coal is dear. And who would be out in a night like this?", true)
	c.hush()
	hearth.visible = false
	Kit3D.smoke(c.land, hearth.position + Vector3(0, 1.1, 0), Color(0.5, 0.52, 0.6, 0.5), 0.8, 10)
	AudioManager.play_sfx("sizzle")
	c.saturate(0.85, 1.0)
	await c.tell("It was the only light you could see from the forest.", 3.2)
	await c.curtain(1.0, 0.5)
	# Danach: der kleine Ofen auf Beinen
	hearth.visible = true
	konrad.f.position = c.ground(8.2, 6.9)
	var finni := c.actor("rax", 9.4, 7.6, "left")
	AudioManager.play_sfx("fire")
	c.saturate(0.34, 0.1)
	c.ride(Vector3(8.2, 2.8, 14.0), Vector3(8.8, 2.7, 13.2), 9.0, 34.0)
	await c.curtain(0.0, 0.5)
	konrad.look("side")
	await c.say("Konrad", "You'll have a fire inside that never goes out, little stove. And legs. Now go and find her.", true)
	await c.say("Konrad", "And I swear: no one in this valley will ever be cold again.", true)
	c.hush()
	c.walk(finni, 14.8, 8.8, 4.0)
	await c.hold(2.0)
	# Die Nacht, in der sein Name fiel
	await c.card("Twenty years he kept that oath. Then his name fell.", c.stage.bind("town"), 1.2)
	names(c.land, 0.0, 16)
	var smith := c.actor("npc_smith", 11.4, 9.4, "left")
	c.ride(Vector3(11.9, 3.5, 14.9), Vector3(11.3, 3.5, 15.1), 9.0, 44.0)
	await c.curtain(0.0, 0.5)
	await c.say("Konrad", "Keep it burning ... for whom? Who am I ... doing this for?")
	c.hush()
	await _possess(c, smith, "boss", Color(0.72, 1.0, 0.34))
	# Heute
	await c.card("Now the mask is broken.", c.stage.bind("dungeon"), 0.6)
	AudioManager.play_music("town")
	_circle(c, "npc_smith")
	await c.curtain(0.0, 0.6)
	await c.say("Finni", "Konrad. Search complete. You are late for supper by eleven days.")
	await c.say("Konrad", "Little stove ... you found me? I sent you to find someone else. Someone small.", true)
	await c.say("Helen", "Who was she? What was her name?")
	await c.say("Konrad", "It began with ... \"Mi\". The rest is gone. As if someone had cut it out of me.", true)
	await c.curtain(1.0, 0.5)

## Aldric, der Händler: verkaufte ihr nur ein halbes Maß Öl.
static func _half_measure(c: Cinema) -> void:
	await c.card("What the Prince had written off", c.stage.bind("town", true))
	AudioManager.play_sfx("wind")
	var aldric := c.actor("npc_trader", 15.4, 6.1, "left")
	var mira := c.actor("npc_mira", 13.0, 6.5)
	Kit3D.lamp(c.land, Vector3(15.6, 1.8, 7.0), GOLD, 5.0, 1.8)
	c.ride(Vector3(13.6, 3.0, 14.0), Vector3(14.4, 2.7, 12.9), 14.0, 34.0)
	await c.curtain(0.0, 0.8)
	c.walk(mira, 14.3, 6.4, 1.6)
	await c.hold(1.5)
	await c.say("A child", "Lamp oil, please. For a long way. My sister has a fever, and the healer lives past the forest.")
	await c.say("Aldric", "That coin buys half a measure, child. A price is a price.", true)
	mira.look("down")
	await c.say("A child", "... Then I'll walk fast.")
	c.hush()
	AudioManager.play_sfx("coin")
	_carry(mira)
	c.walk(mira, 9.4, 8.6, 5.0)
	c.ride(Vector3(14.4, 2.7, 12.9), Vector3(12.6, 2.9, 14.0), 6.0, 34.0)
	await c.tell("Half a measure burns for one hour. The forest takes two.", 3.8)
	mira.f.fade_to(0.0, 1.0)
	aldric.look("down")
	await c.say("Aldric", "I counted out every drop. I could have just filled the lamp.", true)
	await c.say("Aldric", "I swear: whatever this valley owns, I will keep it. Nothing will ever run out again.", true)
	await c.card("He counted for twenty years. Then his name fell.", c.stage.bind("dungeon2"), 1.2)
	var clerk := c.actor("npc_trader", 12.0, 10.4, "left")
	c.ride(Vector3(11.4, 4.0, 19.0), Vector3(11.8, 4.0, 18.8), 8.0, 38.0)
	await c.curtain(0.0, 0.5)
	await c.say("Aldric", "Nine hundred doors, nine hundred wells ... and in this column? Whose name goes here?")
	c.hush()
	await _possess(c, clerk, "boss2", Color(1.0, 0.80, 0.32))
	await c.card("Now the mask is broken.", c.stage.bind("dungeon2"), 0.6)
	AudioManager.play_music("town")
	_circle(c, "npc_trader")
	await c.curtain(0.0, 0.6)
	await c.say("Aldric", "The first line in my ledger. \"Lamp oil, half a measure. Paid by\" ... and then the ink is gone.", true)
	await c.say("Janosch", "Not all of it. Four letters. The last two are \"ra\".")
	await c.say("Helen", "A sister with a fever. Why are my hands shaking?")
	await c.curtain(1.0, 0.5)

## Wendel, der Torwächter: ließ sie hinaus.
static func _open_gate(c: Cinema) -> void:
	await c.card("What the Divider had locked away", c.stage.bind("town", true))
	AudioManager.play_sfx("wind")
	var wendel := c.actor("npc_warden", 12.9, 7.2, "left")
	var mira := c.actor("npc_mira", 10.9, 8.0)
	var light := _carry(mira)
	Kit3D.lamp(c.land, Vector3(13.4, 1.9, 7.6), GOLD, 5.0, 1.6)
	c.ride(Vector3(11.8, 3.0, 14.6), Vector3(12.8, 2.8, 13.6), 14.0, 34.0)
	await c.curtain(0.0, 0.8)
	c.walk(mira, 12.0, 7.6, 1.4)
	await c.hold(1.2)
	await c.say("Wendel", "Nobody goes out tonight. Elder's orders.", true)
	await c.say("A child", "Just to the healer and back. Before soup! Please, Wendel!")
	await c.say("Wendel", "... Quick, then. I'll leave the gate open for you.", true)
	c.hush()
	wendel.look("side")
	c.walk(mira, 13.9, 6.7, 1.8)
	await c.hold(1.7)
	c.walk(mira, 15.9, 5.9, 2.6)
	mira.f.fade_to(0.0, 2.4)
	light.create_tween().tween_property(light, "light_energy", 0.0, 2.4)
	await c.tell("He stood there until sunrise.", 2.6)
	AudioManager.play_sfx("gate")
	c.shake(0.05)
	await c.tell("Then he closed the gate, and never opened it for anyone again.", 3.2)
	await c.say("Wendel", "One word. \"No.\" That's all it would have taken. I swear I'll say it to everyone from now on.", true)
	await c.card("He said no for twenty years. Then his name fell.", c.stage.bind("dungeon3"), 1.2)
	var guard := c.actor("npc_warden", 18.2, 10.2, "left")
	Kit3D.lamp(c.land, Vector3(17.6, 1.8, 11.8), Color(1.0, 0.74, 0.56), 5.0, 1.8)
	c.ride(Vector3(17.4, 3.9, 18.9), Vector3(17.9, 3.9, 18.6), 8.0, 37.0)
	await c.curtain(0.0, 0.5)
	await c.say("Wendel", "Halt. Who goes there? ... Who ... stands here?")
	c.hush()
	await _possess(c, guard, "boss3", Color(1.0, 0.34, 0.24))
	await c.card("Now the mask is broken.", c.stage.bind("dungeon3"), 0.6)
	AudioManager.play_music("town")
	_circle(c, "npc_warden")
	await c.curtain(0.0, 0.6)
	await c.say("Wendel", "She signed the gate book. Four big, crooked letters. The page is white now.", true)
	await c.say("Wendel", "There was a man that night. White coat. He asked me to let him follow her. I sent him away.", true)
	await c.say("Janosch", "... It was snowing. You couldn't have known.")
	await c.say("Wendel", "That was twenty years ago, sir. You haven't aged a day.", true)
	await c.say("Janosch", "Good soap.")
	await c.curtain(1.0, 0.5)

## Die Gefährten stehen um den, der einmal eine Plage war.
static func _circle(c: Cinema, id: String) -> void:
	_hunters(c, 16.4, 10.0)
	c.actor(id, 18.3, 10.2, "left")
	Kit3D.lamp(c.land, Vector3(17.3, 1.8, 11.6), Color(1.0, 0.86, 0.66), 5.0, 1.8)
	c.ride(Vector3(16.8, 2.7, 17.4), Vector3(17.2, 2.4, 16.4), 14.0)

## ---------- Zwischenspiele im Dorf ----------

## Nach der zweiten Plage: Pias Name fällt, die Maske kommt für sie. Wer beim Namen
## gerufen wird, bleibt.
static func fading(c: Cinema) -> void:
	await c.card("That night, eleven more names fell. One of them was short.", c.stage.bind("town"))
	names(c.land, 0.0, 14)
	var pia := c.actor("npc_kid", 11.6, 9.8, "down")
	var elder := c.actor("npc_elder", 14.6, 8.9, "left")
	c.ride(TREE + Vector3(1.2, 2.9, 7.9), TREE + Vector3(1.0, 2.4, 7.3), 7.0, 38.0, 36.0)
	await c.curtain(0.0, 0.7)
	AudioManager.play_sfx("paper")
	_falling(c, Vector3(11.2, 3.6, 10.3), Vector3(11.1, 0.1, 10.6), 2.0)
	await c.hold(1.4)
	await c.say("Pia", "Five skips is my record. No one has ... no one ... who has five skips?", true)
	c.hush()
	var mask := _mask(c, Vector3(11.6, 3.4, 9.95))
	mask.f.create_tween().tween_property(mask.f, "position:y", 1.45, 2.6).set_trans(Tween.TRANS_SINE)
	c.saturate(0.75, 1.6)
	c.caption("Whose name falls, forgets who she is. And something else moves in.")
	await c.hold(1.7)
	var helen := c.actor("serena", 5.6, 9.6)
	var yuki := c.actor("wolf", 5.0, 10.2)
	c.caption("")
	yuki.play("lope", 22.0)
	helen.play("run", 16.0)
	helen.f.create_tween().tween_property(helen.f, "position:x", 9.2, 0.75)
	AudioManager.play_sfx("growl_wolf")
	var leap := yuki.f.create_tween()
	leap.tween_method(func(t: float) -> void: yuki.f.position = c.ground(lerpf(5.0, 12.75, t), 10.05) + Vector3(0, maxf(sin((t - 0.45) / 0.55 * PI), 0.0) * 1.1 if t > 0.45 else 0.0, 0), 0.0, 1.0, 0.85)
	await c.hold(0.72)
	AudioManager.play_sfx("bite")
	AudioManager.play_sfx("block")
	c.flash(Color(1.0, 0.9, 0.86), 0.4)
	c.shake(0.12)
	mask.f.visible = false
	Kit3D.motes(c.land, Vector3(11.7, 1.4, 10.1), Vector3(0.4, 0.4, 0.2), Color(1.0, 0.95, 0.92, 1.0), 26, 0.16, Vector3(0.4, -0.5, 0.2))
	c.saturate(0.16, 0.8)
	await c.hold(0.35)
	yuki.play("stand", 2.0)
	yuki.look("left")
	helen.play("stand", 2.0)
	c.actor("milo", 7.8, 9.2)
	c.actor("rax", 7.4, 10.3)
	await c.say("Helen", "PIA! Your name is Pia! Five skips, on the river, last summer!")
	pia.look("left")
	pia.f.hop(0.2)
	await c.say("Pia", "... Pia. Yes. That's me. Can you say it again?", true)
	await c.say("Janosch", "So that is how it works. Someone has to call them. In time.")
	elder.look("left")
	await c.say("Elder Theobald", "Let it go, child. What you don't remember can't hurt you.", true)
	await c.say("Janosch", "Did you hear that? He isn't comforting her. He is asking her.")
	await c.curtain(1.0, 0.5)

## Nach der dritten Plage: Theobald gesteht, und im Norden reißt es auf.
static func confession(c: Cinema) -> void:
	await c.card("Four lanterns searched that night.", c.stage.bind("town"))
	names(c.land, 0.0, 8)
	var elder := c.actor("npc_elder", 10.6, 9.0, "up")
	_hunters(c, 8.4, 9.5)
	c.ride(TREE + Vector3(-0.2, 3.2, 8.8), TREE + Vector3(-0.1, 2.5, 7.0), 16.0)
	await c.curtain(0.0, 0.7)
	await c.say("Helen", "Konrad. Aldric. Wendel. Who carried the fourth lantern, Theobald?")
	elder.look("left")
	await c.say("Elder Theobald", "I did.", true)
	await c.say("Elder Theobald", "At dawn there was a girl with a fever, asking for her little sister. Again and again. I couldn't bear it.", true)
	await c.say("Elder Theobald", "So I climbed up and took the name off the tree. By noon, no one was crying. No one knew why they ever had.", true)
	await c.say("Janosch", "You didn't bury the grief. You fed it.")
	await c.say("Elder Theobald", "But the tree learned it from me. Now it lets go of every name. And whoever has none, the masks come for.", true)
	await c.say("Elder Theobald", "In spring, hunters took the girl along. She was strong. She had a wolf by then. It came out of the snow with a red scarf.", true)
	await c.say("Helen", "... Yuki has always worn that scarf.")
	c.hush()
	AudioManager.hush(0.6)
	AudioManager.play_sfx("astray")
	AudioManager.play_sfx("stone_rise")
	c.shake(0.14)
	await c.hold(1.2)
	await c.card("In the north, the silence opened.", c.stage.bind("world"))
	AudioManager.play_sfx("wind")
	c.ride(Vector3(7.5, 3.4, 13.0), Vector3(7.5, 2.7, 9.6), 5.0)
	await c.curtain(0.0, 0.6)
	await c.hold(1.4)
	AudioManager.play_sfx("astray")
	c.shake(0.08)
	await c.hold(2.4)
	await c.curtain(1.0, 0.5)

## ---------- Das Ende: ein Name ----------

static func naming(c: Cinema) -> void:
	AudioManager.hush(1.0)
	await c.card("...", c.stage.bind("dungeon4"), 0.6)
	c.saturate(0.85, 0.1)
	var silence := c.actor("boss4", 13.6, 5.6, "left", "idle", 2.0)
	silence.f.fade(0.55)
	var helen := c.actor("serena", 9.4, 8.6)
	var janosch := c.actor("milo", 7.6, 8.1)
	c.actor("rax", 7.4, 9.3)
	var yuki := c.actor("wolf", 9.0, 9.7)
	c.ride(Vector3(10.4, 3.9, 17.6), Vector3(10.8, 3.2, 16.0), 10.0, 32.0)
	await c.curtain(0.0, 0.8)
	await c.say("The Silence", "It makes no difference. Tomorrow you will have forgotten this, too.", true)
	c.hush()
	var mira := c.actor("npc_mira", 11.7, 8.5, "left")
	mira.f.ghost(Color(0.62, 0.80, 1.0, 1.0))
	mira.f.fade(0.0)
	mira.f.fade_to(0.85, 1.6)
	Kit3D.lamp(mira.f, Vector3(0, 0.8, 0.6), GOLD, 4.0, 1.8)
	AudioManager.play_sfx("way")
	await c.hold(1.8)
	await c.say("A child", "Did the fever go away?", true)
	await c.say("Helen", "... It did. I woke up and asked for someone. And no one knew who I meant.")
	await c.say("Helen", "You went out there for me.")
	c.hush()
	await c.tell("The charm in her hand is still blank. It has room for four letters.", 2.8)
	c.caption("Say her name.")
	const WORDS := ["Mina", "Nora", "Mira", "Mara"]
	while true:
		var k: int = await c.choose(WORDS)
		if WORDS[k] == "Mira":
			break
		c.caption("")
		AudioManager.play_sfx("astray")
		mira.f.fade_to(0.4, 0.4)
		await c.say("A child", "Almost! Mister Konrad knew how it starts. And it's in Aldric's book how it ends.", true)
		c.hush()
		mira.f.fade_to(0.85, 0.4)
		c.caption("Say her name.")
	c.caption("")
	AudioManager.play_sfx("lullaby")
	c.flash(Color(1.0, 0.92, 0.74), 1.4)
	c.saturate(0.0, 2.0)
	silence.f.fade_to(0.0, 2.4)
	mira.f.fade_to(1.0, 0.8)
	mira.f.ghost(Color(1.0, 0.84, 0.56, 0.35))
	var bloom := Kit3D.motes(c.land, Vector3(11, 1.2, 8), Vector3(7, 1.2, 4), Color(1.0, 0.86, 0.50, 1.0), 90, 0.10, Vector3(0.05, 0.35, 0))
	bloom.lifetime = 5.0
	mira.f.hop(0.25, 2)
	await c.hold(1.6)
	await c.say("Mira", "You remembered! And Yuki, you found her! I told you to!", true)
	c.hush()
	c.walk(yuki, 10.6, 9.2, 0.9)
	await c.hold(1.1)
	mira.look("left")
	await c.say("Mira", "And you're the man with the light. You walked behind me the whole way, so I wouldn't be scared.", true)
	janosch.look("side")
	await c.say("Janosch", "... You must be thinking of someone else.")
	await c.say("Mira", "I was on my way back, Helen. The whole time.", true)
	await c.say("Helen", "I know. Come on, Mira. The soup is getting cold.")
	c.hush()
	c.walk(mira, 9.9, 9.6, 1.2, "left")
	await c.hold(1.3)
	c.walk(helen, 3.6, 10.0, 6.0, "left")
	c.walk(mira, 4.4, 10.2, 6.0, "left")
	c.walk(yuki, 4.9, 10.9, 6.0, "left")
	for a in c.actors:
		if a.id in ["milo", "rax"]:
			c.walk(a, a.f.position.x - 5.6, a.f.position.z, 6.0, "left")
	c.ride(Vector3(10.8, 3.2, 16.0), Vector3(8.0, 3.4, 16.6), 6.0, 32.0)
	await c.hold(3.8)
	c.flash(Color(1.0, 0.96, 0.88), 3.0)
	await c.curtain(1.0, 1.4)

## ---------- Gespräche im Dorf ----------

# Je Figur die Zeilen nach Zahl der gefallenen Plagen.
const TALK := {
	"npc_elder": [
		["You are the hunters. Good. I am Theobald. I look after the tree. I used to, anyway.",
			"Three of our people are gone, and three demons have come. I can count, thank you.",
			"The Smokeworks in the east. The Corporate Spire in the northeast. The Fortress in the southwest. Take them in any order.",
			"Have we met, young woman? ... No. No, of course not. Forget I asked."],
		["So there was a man under the mask. I had hoped you wouldn't find that out.",
			"A child, you say? No. No, I wouldn't know anything about a child."],
		["You called her name, and the mask broke. So simple. All these years, so simple.",
			"Stop digging in that winter, Helen. I closed that door for a reason."],
		["The rift is north of the village. I would go myself, but it already has most of me.",
			"When you find her ... tell her the tree was wrong to listen to me."]],
	"npc_kid": [
		["Are you real demon hunters? Is that a real wolf? Can I touch him?",
			"My record is five skips! On the river, before it got dirty.",
			"The tree is dropping names. When yours falls, you go strange, and then you go away. Mine is still up there. I check every morning."],
		["Konrad's workshop has been so quiet. And then one of the demons went quiet, too.",
			"I'm practicing my name every night, just in case. Pia, Pia, Pia."],
		["Greta wrote it on my hand. P, I, A. So I can always look.",
			"Yuki let me hug him. He smells like snow."],
		["If you find whoever takes the names, tell them I need mine back.",
			"Then I'll show you the best skipping spot. Promise!"]],
	"npc_shop": [
		["You came! I wrote that letter three times. Hunters still pay the same as everyone, though. No fine print.",
			"The things out there wear masks. Ever wonder what's under them? I try not to. I may have sold them bread."],
		["You brought one back! As a person! I'll put the kettle on for the others, then.",
			"What do you need?"],
		["I wrote the girl's name on her hand. And on the door. And on the cat.",
			"What do you need?"],
		["If you're going into that gray thing, you're not going empty-handed.",
			"Come back and complain about my prices, you hear?"]],
	"npc_smith": [
		["I let the beacon go out to save one bucket of coal. One bucket.",
			"I forgot my own name, but not the fire. That's all that was left of me, in there. The fire.",
			"Take care of my little stove. He walks better than I built him."]],
	"npc_trader": [
		["I am giving it back. House by house. It takes longer than taking did.",
			"She paid in full, you know. I'm the one who still owes."]],
	"npc_warden": [
		["The gate is open. I still check it every hour. Old habit.",
			"Your friend in the white coat. I would swear he stood at my gate that night. He says I'm mistaken. He smiled, though."]],
}
const WHO := {"npc_elder": "Elder Theobald", "npc_kid": "Pia", "npc_shop": "Greta", "npc_smith": "Konrad", "npc_trader": "Aldric", "npc_warden": "Wendel"}

static func lines(id: String) -> Array:
	var all: Array = TALK[id]
	return (all[mini(GameState.bosses_defeated_count(), all.size() - 1)] as Array).map(func(t: String) -> Array: return [WHO[id], t])

## Ziel in Dorf und Überwelt.
static func goal() -> String:
	var open := []
	if not GameState.boss_defeated:
		open.append("Smokeworks (east)")
	if not GameState.boss2_defeated:
		open.append("Spire (northeast)")
	if not GameState.boss3_defeated:
		open.append("Fortress (southwest)")
	return "Enter the gray rift in the north." if open.is_empty() else "Hunt the demons: " + ", ".join(open)
