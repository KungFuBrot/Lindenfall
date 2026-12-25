class_name Field
extends Node2D
## Erkundungsmodus: baut die Karte aus MapData, steuert Heldin + Begleiter,
## Gespräche und Shop. Was ein Kapitel besonders macht, steht in Chapter.
## Die Welt selbst (Gelände, Häuser, Mauern, Licht, Kamera) baut Land3D,
## die Figuren sind Figure3D; dieser Knoten trägt nur Regeln und Oberfläche.

const STEP_TIME := 0.18      # Sekunden je Kachel in vollem Lauf
const WOLF_PACE := 1.65     # Yukis Galopp im Verhältnis dazu: so rutschen die Pfoten nicht
const WALK_PACE := 13.3      # Bildnummern je Sekunde beim Gehen und im Stand
const STAND_PACE := 2.0

# Feld-Bosse: welcher Boss in welchem Dungeon thront (bis sein Flag gesetzt ist).
const FIELD_BOSSES := {
	"dungeon": {"id": "boss", "tile": Vector2i(18, 10), "flag": "boss_defeated",
		"glow": Color(0.45, 1.0, 0.20)},
	"dungeon2": {"id": "boss2", "tile": Vector2i(18, 10), "flag": "boss2_defeated",
		"glow": Color(1.0, 0.80, 0.20)},
	"dungeon3": {"id": "boss3", "tile": Vector2i(18, 10), "flag": "boss3_defeated",
		"glow": Color(1.0, 0.25, 0.10)},
	"dungeon4": {"id": "boss4", "tile": Vector2i(18, 10), "flag": "boss4_defeated",
		"glow": Color(0.70, 0.76, 0.90)},
}

var map_id := "town"
var spawn_id := "start"
var exact_pos := Vector2i(-1, -1)

var map: Dictionary
var world: Land3D
var player_tile: Vector2i
var facing := Vector2i(0, 1)
var moving := false
var stride := 0.0        # Fortschritt des laufenden Schritts, 0 bis 1
var speed := 0.0         # Anteil des vollen Lauftempos
var legs: Array = []     # [Figur, von, nach] für den laufenden Schritt
var walk_phase := 0.0    # Stand der Gehbewegung
var clock := 0.0         # Zeit seit dem Betreten, taktet das Atmen
var boss_figure: Figure3D
var boss_things: Array = []  # Figur, Schein und Licht des Bosses
var boss_node := {}
var idle_time := 0.0     # wie lange die Gruppe schon steht
var chapter: Chapter         # Regeln des Kapitels, null in Dorf und Überwelt
var truce := 0               # so viele Schritte lang greift niemand an (nach einem Kampf)
var ids := ["serena", "milo", "rax"]   # wer vorn geht, wer folgt
var split := false           # die Gefährten sind getrennt, nur der erste läuft
var apart_facing := {}       # Blickrichtung der Wartenden
var lantern: OmniLight3D
var state := "move"  # move | dialogue | shop | locked (Übergang läuft)

var player: Figure3D
var follower: Figure3D
var follower_tile: Vector2i
var follower2: Figure3D       # zweiter Begleiter (Roboter Rax)
var follower2_tile: Vector2i
var wolf: Figure3D            # Yuki läuft immer gleich hinter Helen
var wolf_tile: Vector2i
var wolf_heading := Vector2i.ZERO
var heading := Vector2i.ZERO    # Laufrichtungen der beiden Begleiter
var heading2 := Vector2i.ZERO
var npc_nodes := {}  # Vector2i -> npc dict
var npc_sprites: Array = []  # [{s, id, pos}] — damit sich Dorfbewohner zur Gruppe drehen können

# UI
var ui: CanvasLayer
var dialog: DialogBand
var dialog_lines: Array = []   # je Zeile [Name, Text]
var dialog_then := Callable()  # was nach dem letzten Satz geschieht
var ask_words: Array = []      # laufende Frage: Antworten und ihre Zeilen
var ask_labels: Array[Label] = []
var ask_index := 0
var toast: Label
var shop_panel: PanelContainer
var shop_labels: Array = []
var shop_gold: Label
var shop_index := 0
var moths: Array[Node3D] = []   # Nachtfalter, gezeichnet über moth_field
var moth_field: MultiMesh
var goo: ShaderMaterial         # ein Schlamm für alle Pfützen
var bubble_spots := PackedVector3Array()
var hud: Label

func _ready() -> void:
	map = MapData.get_map(map_id)
	world = Land3D.create(map_id)
	add_child(world)
	_spawn_npcs()
	_spawn_party()
	_build_ui()
	_add_exit_markers()
	_add_ambience()
	_add_plague_signs()
	chapter = Chapter.create(map_id)
	if chapter != null:
		add_child(chapter)
		chapter.begin(self)
	_refresh_hud()

func _tile_noise(x: int, y: int) -> float:
	return fposmod(sin(float(x) * 12.9898 + float(y) * 78.233) * 43758.5453, 1.0)

## Übergänge sichtbar machen: offene Ausgänge glimmen ruhig am Boden,
## versiegelte tragen eine Barriere in der Farbe ihres Ziels.
func _add_exit_markers() -> void:
	for portal in map["portals"]:
		var at := world.spot(portal["pos"])
		if portal.has("locked_until") and not GameState.is_unlocked(portal["locked_until"]):
			var bar := Kit3D.halo(world, at + Vector3(0, 0.8, 0.1), Color(0.62, 0.66, 0.78, 0.55), 1.8)
			_breathe(bar, Vector3.ONE, Vector3.ONE * 1.25, 0.8)
			continue
		var mark := world.decal(Fx.light_texture(), at, Vector2(1.5, 1.0), Color(1.0, 0.90, 0.58, 0.55), true)
		_breathe(mark, Vector3.ONE, Vector3(1.3, 1.3, 1.0), 1.1)

## Endloses, ruhiges An- und Abschwellen.
func _breathe(n: Node3D, a: Vector3, b: Vector3, half: float) -> void:
	var tw := n.create_tween().set_loops()
	tw.tween_property(n, "scale", b, half).from(a).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(n, "scale", a, half).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

## Umgebungspartikel je Karte, dazu die Laterne der Gruppe in den Dungeons.
func _add_ambience() -> void:
	var mid := Vector3(world.w * 0.5, 1.2, world.h * 0.5)
	var box := Vector3(world.w * 0.5, 1.2, world.h * 0.5)
	match map_id:
		"town", "world":
			_butterflies()
			_birds()
		"dungeon":
			Kit3D.motes(world, mid, box, Color(0.62, 0.95, 0.40, 0.6), 50, 0.08, Vector3(0.03, 0.16, 0))
			Cards.mist(world, Vector3(mid.x, 0.35, mid.z + 1.0), 26.0, Color(0.52, 0.66, 0.34, 0.10), 5, 2.2)
		"dungeon2":
			Kit3D.motes(world, mid + Vector3(0, 1, 0), box, Color(1.0, 0.86, 0.46, 0.9), 50, 0.05, Vector3(0.03, -0.12, 0))
		"dungeon3":
			Kit3D.motes(world, mid, box, Color(1.0, 0.46, 0.20, 0.9), 50, 0.06, Vector3(-0.14, 0.30, 0))
			Cards.mist(world, Vector3(mid.x, 0.35, mid.z + 1.0), 26.0, Color(0.50, 0.22, 0.18, 0.10), 5, 2.2)
	# Die Laterne der Gruppe hebt sie überall aus dem Dunkel.
	var c: Color = Color(1.0, 0.80, 0.54) if world.outdoor() else Dungeon3D.LOOKS[map_id]["lantern"]
	lantern = Kit3D.lamp(player, Vector3(0, 1.7, 0.9), c, 5.2, 1.1 if world.outdoor() else 1.5)

## ---------- Plagen-Spuren (Story-Schicht) ----------
## Sichtbare Zeichen der drei Plagen in Dorf und Überwelt: vergiftetes Wasser,
## Geldeintreiber & verarmtes Volk, Krieg & Gewalt. Jede besiegte Plage nimmt
## ihre Spuren mit — die Welt heilt sichtbar mit jedem Sieg.
## (Den kippenden Fluss und die qualmenden Schlote färbt Land3D selbst.)
func _add_plague_signs() -> void:
	var b := Kit3D.Builder.new()
	if map_id == "town":
		if not GameState.boss_defeated:
			for t: Vector2i in [Vector2i(3, 10), Vector2i(2, 7), Vector2i(6, 11),
					Vector2i(16, 10), Vector2i(13, 12), Vector2i(7, 12)]:
				_place_prop(b, "sludge", t)
			for t: Vector2i in [Vector2i(2, 12), Vector2i(17, 11)]:
				_place_prop(b, "barrel", t)
			Kit3D.pulse(Kit3D.lamp(world, Vector3(4, 0.7, 11.5), Color(0.55, 0.95, 0.35), 3.0, 0.9), 1.8)
		if not GameState.boss2_defeated:
			# Pfändungsbescheide an den Haustüren, beschlagnahmter Hausrat davor.
			for x in [4.5, 14.5]:
				var note := Kit3D.quad(world, Vector3(x + 0.05, 0.86, 4.02), Vector2(0.30, 0.36),
					Kit3D.picture(SpriteFactory.prop("notice"), Color.WHITE, false, true))
				note.rotation.z = 0.06
			for t: Vector2i in [Vector2i(5, 4), Vector2i(12, 4)]:
				_place_prop(b, "crate", t)
			for t: Vector2i in [Vector2i(6, 4), Vector2i(13, 4)]:
				_place_prop(b, "coins", t)
		if not GameState.boss3_defeated:
			# Hinterm Südwestwald steht Kriegsrauch, Glutasche weht herein.
			Kit3D.smoke(world, Vector3(1.0, 0.4, 14.4), Color(0.16, 0.13, 0.14, 0.6), 1.7, 16)
			Kit3D.smoke(world, Vector3(4.2, 0.0, 15.0), Color(0.22, 0.18, 0.18, 0.5), 1.4, 14)
			Kit3D.halo(world, Vector3(2.6, 0.6, 14.4), Color(1.0, 0.34, 0.14, 0.42), 5.0)
			Kit3D.motes(world, Vector3(4, 1.0, 12), Vector3(3, 0.8, 1.5), Color(1.0, 0.48, 0.20, 0.9), 14, 0.06, Vector3(0.32, 0.22, 0))
			for t: Vector2i in [Vector2i(4, 11), Vector2i(6, 12)]:
				_place_prop(b, "crack", t)
			_place_prop(b, "bones", Vector2i(3, 12))
	elif map_id == "world":
		if not GameState.boss_defeated:
			for t: Vector2i in [Vector2i(10, 3), Vector2i(13, 4), Vector2i(10, 7),
					Vector2i(13, 8), Vector2i(10, 10), Vector2i(13, 13), Vector2i(10, 13)]:
				_place_prop(b, "sludge", t)
			for z in [3.0, 7.5, 10.5, 13.0]:
				_toxic_bubbles(Vector3(12.0, -0.22, z))
		if not GameState.boss2_defeated:
			# Tributstraße zum Konzernturm: Zollkisten und eingetriebene Münzen.
			for t: Vector2i in [Vector2i(17, 3), Vector2i(19, 4), Vector2i(17, 6), Vector2i(20, 5)]:
				_place_prop(b, "crate", t)
			for t: Vector2i in [Vector2i(19, 3), Vector2i(17, 4), Vector2i(19, 6), Vector2i(16, 4), Vector2i(20, 3)]:
				_place_prop(b, "coins", t)
			Kit3D.motes(world, Vector3(18.5, 1.2, 4.5), Vector3(1.6, 1.0, 1.6), Color(1.0, 0.84, 0.42, 0.9), 24, 0.06, Vector3(0.02, 0.14, 0))
		if not GameState.boss3_defeated:
			# Kriegsgebiet rund um die Festung: Rauch, Risse, Gebeine, Glut.
			for p: Vector3 in [Vector3(2.4, 0, 12.6), Vector3(6.6, 0, 11.6), Vector3(1.6, 0, 14.4)]:
				Kit3D.smoke(world, p, Color(0.15, 0.12, 0.13, 0.6), 1.2, 14)
				Kit3D.fire(world, p + Vector3(0, 0.05, 0), Color(1.0, 0.42, 0.14), 0.5, 2.6, 1.1)
			for t: Vector2i in [Vector2i(2, 13), Vector2i(7, 12), Vector2i(6, 13), Vector2i(3, 14), Vector2i(2, 10)]:
				_place_prop(b, "crack", t)
			for t: Vector2i in [Vector2i(6, 12), Vector2i(1, 13), Vector2i(7, 13), Vector2i(5, 10)]:
				_place_prop(b, "bones", t)
			Kit3D.motes(world, Vector3(4.5, 1.0, 13), Vector3(3.5, 1.0, 1.8), Color(1.0, 0.48, 0.20, 0.9), 26, 0.06, Vector3(0.24, 0.26, 0))
	if not b.is_empty():
		b.commit(world)
	if not bubble_spots.is_empty():
		var p := Kit3D.motes(world, Vector3.ZERO, Vector3.ONE, Color(0.62, 0.92, 0.32, 0.9),
			bubble_spots.size() / 2, 0.10, Vector3(0, 0.07, 0))
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
		p.emission_points = bubble_spots

## Kleinkram am Boden, pseudo-zufällig versetzt, damit kein Raster entsteht.
func _place_prop(b: Kit3D.Builder, kind: String, t: Vector2i) -> void:
	var n := _tile_noise(t.x, t.y)
	var p := Vector3(t.x + 0.28 + fposmod(n * 7.7, 0.44), 0, t.y + 0.24 + fposmod(n * 3.9, 0.30))
	p.y = world.height(p.x, p.z)
	var turn := Basis(Vector3.UP, n * TAU)
	match kind:
		"crate":
			var wood := world.solid("wood", Color(0.86, 0.68, 0.50))
			var edge := world.solid("wood", Color(0.52, 0.38, 0.28))
			for c: Array in [[Vector3.ZERO, 0.52], [Vector3(0.36, 0, 0.16), 0.34]]:
				var s: float = c[1]
				var o: Vector3 = p + turn * (c[0] as Vector3) + Vector3(0, s * 0.5, 0)
				b.box(wood, o, Vector3.ONE * s, turn)
				for y in [-0.5, 0.5]:
					b.box(edge, o + Vector3(0, y * (s - 0.05), 0), Vector3(s + 0.04, 0.07, s + 0.04), turn)
		"barrel":
			var steel := world.solid("plate", Color(0.56, 0.62, 0.36))
			b.lathe(steel, p, [Vector2(0.24, 0), Vector2(0.24, 0.62), Vector2(0.20, 0.66), Vector2(0, 0.66)], 14)
			for y in [0.18, 0.42]:
				b.cyl(world.solid("plate", Color(0.34, 0.30, 0.26)), p + Vector3(0, y, 0), 0.26, 0.05, 14)
			b.box(Kit3D.plain(Color(0.66, 1.0, 0.30), 1.4), p + Vector3(0, 0.32, 0.24), Vector3(0.16, 0.12, 0.03))
			_place_prop(b, "sludge", t)
		"coins":
			Dungeon3D.coins(b, p, 0.26, 16)
		"sludge":
			if goo == null:
				goo = Fx.liquid_material(Color(0.12, 0.17, 0.03), Color(0.55, 0.72, 0.24), Vector2(0.04, 0.03))
			for i in 3:
				var o := turn * Vector3(cos(i * 2.1), 0, sin(i * 2.1)) * 0.26
				b.lathe(goo, p + o + Vector3(0, 0.005 + i * 0.004, 0), [Vector2(0.30 - i * 0.05, 0), Vector2(0.27 - i * 0.05, 0.03), Vector2(0, 0.035)], 12)
			_toxic_bubbles(p + Vector3(0, 0.05, 0))
		"crack", "bones":
			world.decal(SpriteFactory.prop(kind), p, Vector2(1.0, 0.9) if kind == "crack" else Vector2(0.7, 0.65),
				Color(1, 1, 1, 0.9), false, true)

## Giftblasen, die träge aus verseuchtem Wasser oder Schlamm aufsteigen.
func _toxic_bubbles(at: Vector3) -> void:
	for i in 12:
		bubble_spots.append(at + Vector3(randf_range(-0.5, 0.5), randf_range(0.07, 0.17), randf_range(-0.4, 0.4)))

## ---------- Figuren ----------

func _spawn_npcs() -> void:
	for npc: Dictionary in map["npcs"]:
		if npc.has("after") and not GameState.get(npc["after"]):
			continue   # kommt erst, wenn seine Plage gefallen ist
		var s := Figure3D.create(world, world.pitch)
		s.show_frame(Figures.field(npc["id"], false, 0, "down"))
		s.position = world.spot(npc["pos"])
		npc_nodes[npc["pos"]] = npc
		npc_sprites.append({"s": s, "id": npc["id"], "pos": npc["pos"], "phase": randf() * 6.0, "next": randf_range(2.0, 6.0), "look": "", "until": 0.0})
	# Boss thront hinten im Dungeon, bis er besiegt ist.
	if FIELD_BOSSES.has(map_id):
		var cfg: Dictionary = FIELD_BOSSES[map_id]
		if GameState.get(cfg["flag"]):
			return
		var boss_tile: Vector2i = cfg["tile"]
		var boss_id: String = cfg["id"]
		var glow: Color = cfg["glow"]
		var bs := Figure3D.create(world, world.pitch, 2.0)
		bs.show_frame(Figures.picture(boss_id, "idle", 0))
		bs.position = world.spot(boss_tile)
		# Glühen unter dem Boss macht schon von Weitem klar: Gefahr!
		var ring := world.decal(Fx.light_texture(), bs.position, Vector2(3.4, 2.6), Color(glow, 0.55), true)
		_breathe(ring, Vector3.ONE, Vector3(1.3, 1.3, 1.0), 0.9)
		var light := Kit3D.lamp(world, bs.position + Vector3(0, 1.2, 1.2), glow, 5.0, 1.8)
		Kit3D.pulse(light, 1.8)
		var sparks := Kit3D.motes(world, bs.position + Vector3(0, 0.8, 0), Vector3(1.2, 0.7, 0.6), Color(glow, 0.9), 16, 0.07, Vector3(0, 0.30, 0))
		boss_figure = bs
		boss_things = [bs, ring, light, sparks]
		boss_node = {"boss": true, "battle_id": boss_id,
			"name": GameState.ENEMIES[boss_id]["name"], "pos": boss_tile}
		npc_nodes[boss_tile] = boss_node

func _spawn_party() -> void:
	player_tile = exact_pos if exact_pos.x >= 0 else map["spawns"][spawn_id]
	var beside := _free_beside(player_tile)
	follower_tile = beside[0]
	follower2_tile = beside[1]
	wolf_tile = beside[2]
	wolf = Figure3D.create(world, world.pitch, 1.3)
	wolf.position = _place(wolf_tile, 0)
	player = Figure3D.create(world, world.pitch)
	follower = Figure3D.create(world, world.pitch)
	follower2 = Figure3D.create(world, world.pitch)
	player.position = _place(player_tile, 0)
	follower.position = _place(follower_tile, 1)
	follower2.position = _place(follower2_tile, 2)
	_update_sprites()
	world.follow(player.position, 0.0, Vector3.ZERO, true)

## Drei freie Kacheln um den Startpunkt für das Gefolge (sonst dieselbe).
func _free_beside(t: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if out.size() < 3 and MapData.is_walkable(map, t + d) and not npc_nodes.has(t + d) and not map["portals"].any(func(p: Dictionary) -> bool: return p["pos"] == t + d):
			out.append(t + d)
	while out.size() < 3:
		out.append(t)
	return out

## Standpunkt in der Marschordnung: auf derselben Kachel steht der Hintermann
## einen Hauch weiter hinten, damit sich die Karten nicht überschneiden.
func _place(t: Vector2i, rank: int) -> Vector3:
	return world.spot(t) - Vector3(0, 0, rank * 0.06)

## Kleiner Staubstoß dort, wo der Fuß abstößt. Ohne ihn wirkt Bewegung wie
## Gleiten auf Eis — der Abdruck verkauft das Gewicht.
func _step_dust(pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.position = pos + Vector3(0, 0.06, 0)
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 5
	p.lifetime = 0.5
	p.direction = Vector3.UP
	p.spread = 70.0
	p.gravity = Vector3(0, -0.4, 0)
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.7
	p.scale_amount_min = 0.12
	p.scale_amount_max = 0.28
	p.color = Color(0.80, 0.72, 0.60, 0.40)
	p.color_ramp = Kit3D.fade_ramp()
	p.mesh = Kit3D.particle_quad(Fx.light_texture(), false)
	p.emitting = true
	world.add_child(p)
	p.finished.connect(p.queue_free)

func _dir_name(d: Vector2i) -> String:
	if d.y > 0: return "down"
	if d.y < 0: return "up"
	return "side"

func _update_sprites() -> void:
	# Blickrichtung: nach oben/unten gibt es eigene Ansichten (Rücken bzw.
	# Gesicht), seitwärts wird die Seitenansicht gespiegelt.
	_show_walker(player, ids[0], facing)
	var wd := wolf_heading if moving else _wolf_owner_tile() - wolf_tile
	_show_wolf(wd if wd != Vector2i.ZERO else facing)
	if split:
		# Wer wartet, steht still und schaut dorthin, wo er zuletzt hinsah.
		for r: Array in [[follower, ids[1]], [follower2, ids[2]]]:
			_show_still(r[0], r[1], apart_facing.get(r[1], Vector2i(0, 1)))
		return
	# Das Gefolge schaut beim Gehen in seine Laufrichtung, im Stand zum Vordermann.
	var fd := heading if moving else wolf_tile - follower_tile
	if fd == Vector2i.ZERO:
		fd = facing
	var fd2 := heading2 if moving else follower_tile - follower2_tile
	if fd2 == Vector2i.ZERO:
		fd2 = fd
	_show_walker(follower, ids[1], _glance(1, fd))
	_show_walker(follower2, ids[2], _glance(2, fd2))

func _show_walker(f: Figure3D, id: String, d: Vector2i) -> void:
	var view := _dir_name(d)
	f.show_frame(Figures.field(id, moving, walk_phase if moving else clock * STAND_PACE, view))
	f.flip_h = view == "side" and d.x < 0

## Wo Helen steht: Yuki schaut zu ihr und läuft nur mit ihr.
func _wolf_owner_tile() -> Vector2i:
	return tile_of("serena")

func _show_wolf(d: Vector2i) -> void:
	var view := _dir_name(d)
	var goes: bool = moving and (not split or ids[0] == "serena")
	wolf.show_frame(Figures.field("wolf", goes, walk_phase * WOLF_PACE if goes else clock * STAND_PACE, view))
	wolf.flip_h = view == "side" and d.x < 0

func _show_still(f: Figure3D, id: String, d: Vector2i) -> void:
	var view := _dir_name(d)
	f.show_frame(Figures.field(id, false, clock * STAND_PACE, view))
	f.flip_h = view == "side" and d.x < 0

func _process(delta: float) -> void:
	clock += delta
	idle_time = 0.0 if moving else idle_time + delta
	_sync_moths()
	if moving:
		_walk(delta)
	elif state == "move" and _held() != Vector2i.ZERO:
		speed = 0.6   # aus dem Stand kurz anlaufen
		_try_step(_held())
	world.follow(player.position, delta, Vector3(facing.x, 0, facing.y) * (0.6 if moving else 0.0))
	_npc_life(delta)
	_update_sprites()
	if boss_figure != null:
		boss_figure.show_frame(Figures.picture(FIELD_BOSSES[map_id]["id"], "idle", clock * STAND_PACE * 1.2))

## Richtung, in die gerade gedrückt wird.
func _held() -> Vector2i:
	if Input.is_action_pressed("move_up"): return Vector2i(0, -1)
	if Input.is_action_pressed("move_down"): return Vector2i(0, 1)
	if Input.is_action_pressed("move_left"): return Vector2i(-1, 0)
	if Input.is_action_pressed("move_right"): return Vector2i(1, 0)
	return Vector2i.ZERO

## Führt den laufenden Schritt weiter. Bleibt die Taste gedrückt, geht der Rest
## der Zeit nahtlos in den nächsten Schritt; sonst rollt die Gruppe aus.
func _walk(delta: float) -> void:
	var on := state == "move" and _held() != Vector2i.ZERO
	speed = move_toward(speed, 1.0 if on else 0.6, delta * 5.0)
	walk_phase += delta * WALK_PACE * speed
	stride += delta * speed / STEP_TIME
	while stride >= 1.0 and moving:
		stride -= 1.0
		for l: Array in legs:
			(l[0] as Figure3D).position = l[2]
		moving = false
		_after_step()
		if state == "move" and _held() != Vector2i.ZERO:
			_try_step(_held())
	if moving:
		for l: Array in legs:
			(l[0] as Figure3D).position = (l[1] as Vector3).lerp(l[2], stride)
	else:
		stride = 0.0

## Antworten und Waren lassen sich auch antippen; im Laden kauft erst der zweite Tipp.
func _input(event: InputEvent) -> void:
	if state == "ask":
		var hit := TouchControls.row_hit(get_tree(), event, ask_labels.slice(1))
		if hit >= 0:
			_ask_point(hit)
			_ask_done()
	elif state == "shop":
		var hit := TouchControls.row_hit(get_tree(), event, shop_labels.map(func(e: Array) -> Label: return e[0]))
		if hit >= 0 and hit != shop_index:
			_shop_move(hit - shop_index)
		elif hit >= 0:
			_shop_buy()

func _unhandled_input(event: InputEvent) -> void:
	if state == "ask":
		if event.is_action_pressed("move_up"): _ask_point(ask_index - 1)
		elif event.is_action_pressed("move_down"): _ask_point(ask_index + 1)
		elif event.is_action_pressed("confirm"): _ask_done()
		return
	if event.is_action_pressed("confirm"):
		match state:
			"move": _try_interact()
			"dialogue": _advance_dialogue()
			"shop": _shop_buy()
	elif event.is_action_pressed("cancel") and state == "shop":
		_close_shop()
	elif event.is_action_pressed("cancel") and chapter != null:
		chapter.cancel()
	elif state == "shop":
		if event.is_action_pressed("move_up"): _shop_move(-1)
		elif event.is_action_pressed("move_down"): _shop_move(1)

func _try_step(dir: Vector2i) -> void:
	facing = dir
	var target := player_tile + dir
	if npc_nodes.has(target):
		# In den Boss hineinlaufen startet den Kampf direkt (Bestätigen geht weiterhin auch).
		var npc: Dictionary = npc_nodes[target]
		if npc.get("boss", false):
			state = "locked"
			GameState.main.start_battle([npc["battle_id"]], map_id, player_tile)
			return
		_update_sprites()
		return
	if not MapData.is_walkable(map, target):
		_update_sprites()
		return
	if chapter != null and chapter.blocks(target):
		chapter.bump(target)
		_update_sprites()
		return
	moving = true
	if split:
		legs = [[player, player.position, _place(target, 0)]]
		if ids[0] == "serena":
			_wolf_follows()
		AudioManager.play_sfx("step")
		_step_dust(player.position)
		player_tile = target
		return
	legs = [[player, player.position, _place(target, 0)], [follower, follower.position, _place(wolf_tile, 1)],
		[follower2, follower2.position, _place(follower_tile, 2)]]
	AudioManager.play_sfx("step")
	_step_dust(player.position)
	heading = wolf_tile - follower_tile
	heading2 = follower_tile - follower2_tile
	follower2_tile = follower_tile
	follower_tile = wolf_tile
	_wolf_follows()
	player_tile = target

## Yuki rückt auf die Kachel nach, die Helen gerade verlässt.
func _wolf_follows() -> void:
	legs.append([wolf, wolf.position, _place(player_tile, 0)])
	wolf_heading = player_tile - wolf_tile
	wolf_tile = player_tile

func _after_step() -> void:
	for portal in map["portals"]:
		if portal["pos"] == player_tile:
			# Versiegelte Portale (z. B. Frostgrotte) erst nach Freischaltung.
			if portal.has("locked_until") and not GameState.is_unlocked(portal["locked_until"]):
				AudioManager.play_sfx("error")
				talk([[portal.get("locked_name", "Barrier"), portal["locked_msg"]]])
				return
			state = "locked"  # Eingaben sperren während des Wechsels
			GameState.main.goto_map(portal["to"], portal["spawn"])
			return
	if chapter != null:
		chapter.stepped(player_tile)

func _try_interact() -> void:
	var target := player_tile + facing
	if chapter != null and chapter.use(target):
		return
	if not npc_nodes.has(target):
		return
	var npc: Dictionary = npc_nodes[target]
	if npc.get("boss", false):
		state = "locked"
		GameState.main.start_battle([npc["battle_id"]], map_id, player_tile)
		return
	AudioManager.play_sfx("menu")
	talk(Tale.lines(npc["id"]), _open_shop if npc.get("shop", false) else Callable())

## Gespräch aus Zeilen [Name, Text]; danach läuft "then", falls gesetzt.
func talk(lines: Array, then := Callable()) -> void:
	dialog_lines = lines.duplicate()
	dialog_then = then
	state = "dialogue"
	_advance_dialogue()

func _advance_dialogue() -> void:
	# Tippt der Text noch, zeigt die erste Bestätigung ihn ganz — erst die
	# zweite blättert weiter.
	if dialog.typing():
		dialog.finish()
		return
	if dialog_lines.is_empty():
		dialog.close()
		state = "move"
		if dialog_then.is_valid():
			dialog_then.call()
		return
	var line: Array = dialog_lines.pop_front()
	dialog.say(line[0], line[1], DialogBand.NAMES.get(line[0], ""))

## Frage mit zwei oder mehr Antworten; "then" bekommt den gewählten Text.
func ask(question: String, answers: Array, then: Callable) -> void:
	state = "ask"
	ask_words = [answers, then]
	ask_labels = [Fx.headline(question, 24, Color(0.80, 0.88, 1.0), 170, 8)]
	for i in answers.size():
		ask_labels.append(Fx.headline(answers[i], 28, Color.WHITE, 226 + i * 46, 8))
	for l in ask_labels:
		ui.add_child(l)
	_ask_point(0)

func _ask_point(k: int) -> void:
	ask_index = posmod(k, ask_labels.size() - 1)
	for i in ask_labels.size() - 1:
		ask_labels[i + 1].add_theme_color_override("font_color", Color(1.0, 0.88, 0.5) if i == ask_index else Color(0.62, 0.66, 0.80))
	AudioManager.play_sfx("menu")

func _ask_done() -> void:
	for l in ask_labels:
		l.queue_free()
	ask_labels.clear()
	state = "locked"
	(ask_words[1] as Callable).call(ask_words[0][ask_index])

## Kurze Meldung über dem Geschehen.
func notice(text: String, color := Color.WHITE) -> void:
	if is_instance_valid(toast):
		toast.queue_free()
	toast = Fx.headline(text, 20, color, 398, 7)
	ui.add_child(toast)
	var tw := toast.create_tween()
	tw.tween_property(toast, "modulate:a", 1.0, 0.18).from(0.0)
	tw.tween_interval(1.4 + text.length() * 0.03)
	tw.tween_property(toast, "modulate:a", 0.0, 0.5)
	tw.tween_callback(toast.queue_free)

## Kapitelüberschrift: Pinselzeichen, Name, Ort. Stört das Laufen nicht.
func announce(info: Dictionary) -> void:
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(box)
	var tint: Color = info["tint"]
	var sign_ := Tale.brush(box, info["sign"], Vector2(480, 172), 190, Color(tint, 0.55))
	box.add_child(Fx.headline(info["title"], 34, Color(1.0, 0.96, 0.90), 142, 12))
	box.add_child(Fx.headline(info["place"], 20, tint, 190, 8))
	box.modulate.a = 0.0
	var tw := box.create_tween()
	tw.tween_interval(0.5)
	tw.tween_callback(AudioManager.play_sfx.bind("stamp"))
	tw.tween_property(box, "modulate:a", 1.0, 0.25)
	tw.parallel().tween_property(sign_, "scale", Vector2.ONE, 0.3).from(Vector2.ONE * 1.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.4)
	tw.tween_property(box, "modulate:a", 0.0, 0.8)
	tw.tween_callback(box.queue_free)

## ---------- Aufstellung (für die Kapitel) ----------

## Setzt die Gruppe ohne Schritt auf eine andere Kachel.
func teleport(t: Vector2i) -> void:
	moving = false
	stride = 0.0
	speed = 0.0
	player_tile = t
	var beside := _free_beside(t)
	follower_tile = beside[0]
	follower2_tile = beside[1]
	wolf_tile = beside[2]
	wolf_heading = Vector2i.ZERO
	wolf.position = _place(wolf_tile, 0)
	heading = Vector2i.ZERO
	heading2 = Vector2i.ZERO
	player.position = _place(player_tile, 0)
	follower.position = _place(follower_tile, 1)
	follower2.position = _place(follower2_tile, 2)
	_update_sprites()
	world.follow(player.position, 0.0, Vector3.ZERO, true)

func tile_of(id: String) -> Vector2i:
	return [player_tile, follower_tile, follower2_tile][ids.find(id)]

## Trennt die Gefährten: jede*r steht auf einer eigenen Kachel.
func go_separate(tiles: Dictionary, lead := "serena") -> void:
	moving = false
	stride = 0.0
	split = true
	player_tile = tiles[ids[0]]
	follower_tile = tiles[ids[1]]
	follower2_tile = tiles[ids[2]]
	player.position = _place(player_tile, 0)
	follower.position = _place(follower_tile, 0)
	follower2.position = _place(follower2_tile, 0)
	wolf_tile = tile_of("serena") + Vector2i(0, 1)
	if not MapData.is_walkable(map, wolf_tile):
		wolf_tile = tile_of("serena")
	wolf.position = _place(wolf_tile, 0)
	while ids[0] != lead:
		next_lead()
	_update_sprites()
	world.follow(player.position, 0.0, Vector3.ZERO, true)
	_refresh_hud()

## Wechselt reihum, wer gerade läuft; Figuren, Kacheln und Laterne ziehen mit.
func next_lead() -> void:
	apart_facing[ids[0]] = facing
	ids = [ids[1], ids[2], ids[0]]
	var f := player
	player = follower
	follower = follower2
	follower2 = f
	var t := player_tile
	player_tile = follower_tile
	follower_tile = follower2_tile
	follower2_tile = t
	facing = apart_facing.get(ids[0], Vector2i(0, 1))
	lantern.reparent(player, false)
	_refresh_hud()

## Führt alle wieder zusammen, Helen vorn.
func go_together(t: Vector2i) -> void:
	while ids[0] != "serena":
		next_lead()
	split = false
	teleport(t)
	_refresh_hud()

## Blendet den Boss samt Schein ein oder aus (Die Leere zeigt ihn erst zuletzt).
func boss_visible(on: bool) -> void:
	if boss_figure == null:
		return
	for n: Node3D in boss_things:
		n.visible = on
	if on:
		npc_nodes[boss_node["pos"]] = boss_node
	else:
		npc_nodes.erase(boss_node["pos"])

## ---------- UI ----------

# Color-Grade je Karte: [oben (Licht), unten (Schatten)] — HD-2D-Filmlook.
const GRADES := {
	"town": [Color(0.45, 0.62, 1.0, 0.07), Color(0.03, 0.03, 0.12, 0.20)],
	"world": [Color(0.45, 0.60, 1.0, 0.07), Color(0.03, 0.03, 0.12, 0.20)],
	"dungeon": [Color(0.60, 0.95, 0.35, 0.08), Color(0.04, 0.12, 0.03, 0.20)],
	"dungeon2": [Color(1.0, 0.88, 0.50, 0.09), Color(0.12, 0.08, 0.02, 0.16)],
	"dungeon3": [Color(1.0, 0.45, 0.30, 0.08), Color(0.10, 0.02, 0.02, 0.20)],
	"dungeon4": [Color(0.72, 0.78, 0.92, 0.07), Color(0.05, 0.06, 0.12, 0.18)],
}

func _build_ui() -> void:
	ui = CanvasLayer.new()
	ui.layer = 10
	add_child(ui)

	# Tiefenunschärfe, Farbstimmung und dunkler Rand zuerst, damit HUD und
	# Textboxen scharf bleiben.
	ui.add_child(Fx.finish([4.5, 3.0, 0.5, 0.16], GRADES[map_id]))

	hud = Label.new()
	hud.position = Vector2(12, 8)
	hud.add_theme_font_size_override("font_size", 18)
	ui.add_child(hud)
	_refresh_hud()

	dialog = DialogBand.new()
	ui.add_child(dialog)

	shop_panel = _make_panel(Rect2(280, 140, 400, 220))
	var svb := VBoxContainer.new()
	shop_panel.add_child(svb)
	var title := Label.new()
	title.text = TouchControls.named(get_tree(), "— Greta's Shop —   (Z: Buy, X: Back)")
	title.add_theme_font_size_override("font_size", 16)
	svb.add_child(title)
	shop_gold = Label.new()
	shop_gold.add_theme_font_size_override("font_size", 16)
	shop_gold.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	svb.add_child(shop_gold)
	for item_name in GameState.ITEMS:
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 20)
		svb.add_child(l)
		shop_labels.append([l, item_name])

func _make_panel(rect: Rect2) -> PanelContainer:
	var p := PanelContainer.new()
	p.position = rect.position
	p.custom_minimum_size = rect.size
	p.add_theme_stylebox_override("panel", Fx.panel_style(0.94, 14))
	p.visible = false
	ui.add_child(p)
	return p

func _refresh_hud() -> void:
	hud.text = "%s   |   Gold: %d" % [map["name"], GameState.gold]
	var goal := chapter.goal() if chapter != null else Tale.goal()
	if goal != "":
		hud.text += "\n" + goal

func _open_shop() -> void:
	state = "shop"
	shop_index = 0
	shop_panel.visible = true
	_refresh_shop()

func _refresh_shop() -> void:
	shop_gold.text = "Gold: %d" % GameState.gold
	for i in shop_labels.size():
		var l: Label = shop_labels[i][0]
		var item_name: String = shop_labels[i][1]
		var item: Dictionary = GameState.ITEMS[item_name]
		var cursor := "> " if i == shop_index else "  "
		var owned: int = GameState.inventory.get(item_name, 0)
		l.text = "%s%s  %d G  (owned: %d) — %s" % [cursor, item_name, item["price"], owned, item["desc"]]
		l.add_theme_color_override("font_color", Color.WHITE if i == shop_index else Color(0.7, 0.7, 0.75))

func _shop_move(delta: int) -> void:
	shop_index = clampi(shop_index + delta, 0, shop_labels.size() - 1)
	AudioManager.play_sfx("menu")
	_refresh_shop()

func _shop_buy() -> void:
	var item_name: String = shop_labels[shop_index][1]
	var price: int = GameState.ITEMS[item_name]["price"]
	if GameState.gold >= price:
		GameState.gold -= price
		GameState.add_item(item_name)
		AudioManager.play_sfx("buy")
	else:
		AudioManager.play_sfx("error")
	_refresh_shop()
	_refresh_hud()

func _close_shop() -> void:
	shop_panel.visible = false
	state = "move"
	AudioManager.play_sfx("menu")

## ---------- Leben in der Welt ----------

## Dorfbewohner drehen sich in der Nähe zur Heldin; sonst schauen sie sich um,
## und Pia hüpft vor Ungeduld.
func _npc_life(delta: float) -> void:
	for n: Dictionary in npc_sprites:
		var s: Figure3D = n["s"]
		if not is_instance_valid(s):
			continue
		n["next"] -= delta
		n["until"] -= delta
		if n["next"] <= 0.0:
			n["next"] = randf_range(2.5, 6.0)
			n["until"] = randf_range(1.0, 2.4)
			n["look"] = ["left", "right", "down", "down"].pick_random()
			if n["id"] == "npc_kid":
				s.hop(0.24, 2)
		var d: Vector2i = player_tile - (n["pos"] as Vector2i)
		var dir := "down"
		var flip := false
		if absi(d.x) + absi(d.y) <= 4:
			if absi(d.x) > absi(d.y):
				dir = "side"
				flip = d.x < 0
			elif d.y < 0:
				dir = "up"
		elif n["until"] > 0.0 and n["look"] != "down":
			dir = "side"
			flip = n["look"] == "left"
		s.show_frame(Figures.field(n["id"], false, clock * STAND_PACE + n["phase"], dir))
		s.flip_h = flip

## Steht die Gruppe länger, schauen sich die Begleiter um, statt starr auf den
## Rücken der Heldin zu blicken.
func _glance(rank: int, fallback: Vector2i) -> Vector2i:
	if moving or idle_time < 2.5:
		return fallback
	var k := int((idle_time + rank * 1.3) / 2.2) + rank * 3
	return [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), fallback][k % 5]

## Leuchtende Nachtfalter über der Wiese — winzig, aber sie nehmen der Karte
## das Standbildhafte.
func _butterflies() -> void:
	var tints := [Color(0.55, 0.95, 1.0), Color(0.80, 0.66, 1.0), Color(0.62, 1.0, 0.80), Color(0.85, 0.92, 1.0)]
	var spots := []
	for i in 9:
		var body := Node3D.new()
		body.position = Vector3(randf_range(2, world.w - 2), 0.8, randf_range(4, world.h - 2))
		world.add_child(body)
		moths.append(body)
		spots.append([body.transform, tints[i % 4]])
		_butterfly_hop(body)
	var mi := Cards.wings(world, spots, 0.20, 0.11, {})
	mi.custom_aabb = AABB(Vector3(0, -1, 0), Vector3(world.w, 5, world.h))
	moth_field = mi.multimesh

## Die Falter fliegen als leere Knoten; gezeichnet werden sie in einem Zug.
func _sync_moths() -> void:
	for i in moths.size():
		moth_field.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, 0.6), moths[i].position))

func _butterfly_hop(b: Node3D) -> void:
	if not is_instance_valid(b):
		return
	var to := b.position + Vector3(randf_range(-1.7, 1.7), 0, randf_range(-1.2, 1.2))
	to.x = clampf(to.x, 1.5, world.w - 1.5)
	to.z = clampf(to.z, 3.0, world.h - 1.5)
	to.y = world.height(to.x, to.z) + randf_range(0.35, 1.3)
	var tw := b.create_tween()
	tw.tween_property(b, "position", to, randf_range(0.9, 1.8)) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_interval(randf_range(0.0, 0.8))
	tw.tween_callback(_butterfly_hop.bind(b))

## Ab und zu zieht ein kleiner Vogelschwarm über das Tal; sein Schatten
## streift über die Wiese.
func _birds() -> void:
	var flock := Node3D.new()
	world.add_child(flock)
	var spots := []
	for i in 5:
		spots.append([Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-absf(i - 2.0) * 0.75, sin(i * 2.0) * 0.2, (i - 2.0) * 0.65)),
			Color(0.10, 0.10, 0.14)])
	var mi := Cards.wings(flock, spots, 0.64, 0.13, {"beat": 18.0, "lift": 0.10, "swing": 0.55, "round_tips": false})
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	_birds_pass(flock, true)

func _birds_pass(flock: Node3D, first := false) -> void:
	if not is_instance_valid(flock):
		return
	var z := randf_range(3.0, world.h - 3.0)
	flock.position = Vector3(-16, 4.6, z)
	flock.rotation.y = randf_range(-0.12, 0.12)
	var tw := flock.create_tween()
	tw.tween_interval(randf_range(1.0, 3.0) if first else randf_range(9.0, 20.0))
	tw.tween_property(flock, "position", Vector3(world.w + 16, 5.2, z - 2.0), 13.0)
	tw.tween_callback(_birds_pass.bind(flock))
