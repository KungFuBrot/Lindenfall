class_name Spire
extends Chapter
## Kapitel "The House That Counts Everything": Prüflichter wandern durch drei
## Hallen. Wen sie erfassen, der zahlt und steht wieder am Anfang der Halle.
## In den Nischen der zweiten Halle ist man sicher.

const FINE := 15
const REACH := 0.92        # ab diesem Abstand sieht das Licht die Heldin
const HALLS := [Vector2i(2, 1), Vector2i(18, 5), Vector2i(1, 9)]   # Anfang jeder Halle
# Lichter: [Weg (x, z) von, nach, Dauer hin und zurück, Versatz 0..1, Größe]
const LIGHTS := [
	[Vector2(6.5, 1.5), Vector2(6.5, 3.7), 3.4, 0.0, 1.0],
	[Vector2(10.5, 3.7), Vector2(10.5, 1.5), 3.0, 0.2, 1.0],
	[Vector2(14.5, 1.5), Vector2(14.5, 3.7), 2.7, 0.6, 1.0],
	[Vector2(16.4, 6.1), Vector2(5.6, 6.1), 9.0, 0.25, 1.25],
	[Vector2(7.5, 9.5), Vector2(7.5, 11.7), 2.8, 0.1, 1.0],
	[Vector2(11.5, 11.7), Vector2(11.5, 9.5), 2.5, 0.5, 1.0],
]

var beams: Array = []      # [Knoten, Angaben]

func setup() -> void:
	# Die Nischen der zweiten Halle schimmern schwach.
	for x: int in [5, 9, 13, 17]:
		world.decal(Fx.light_texture(), Vector3(x + 0.5, 0, 7.4), Vector2(1.5, 1.5), Color(0.40, 0.62, 1.0, 0.55), true)
	for l: Array in LIGHTS:
		var size: float = l[4]
		var n := Node3D.new()
		world.add_child(n)
		var disc := Kit3D.quad(n, Vector3(0, 0.05, 0), Vector2.ONE * 2.5 * size, Kit3D.picture(Fx.light_texture(), Color(1.0, 0.90, 0.52, 0.95), true))
		disc.rotation.x = -PI * 0.5
		var ring := Kit3D.quad(n, Vector3(0, 0.06, 0), Vector2.ONE * 2.1 * size, Kit3D.picture(Kit3D.seal_texture(), Color(1.0, 0.72, 0.26, 0.8), true))
		ring.rotation.x = -PI * 0.5
		ring.create_tween().set_loops().tween_property(ring, "rotation:y", TAU, 9.0).from(0.0)
		# Lichtkegel von oben
		var cone := Kit3D.quad(n, Vector3(0, 1.9, -0.1), Vector2(1.5 * size, 3.8), Kit3D.picture(Kit3D._shaft_texture(), Color(1.0, 0.86, 0.46, 0.34), true))
		cone.rotation.x = -0.25
		Kit3D.lamp(n, Vector3(0, 1.2, 0.2), Color(1.0, 0.86, 0.50), 2.8 * size, 1.6)
		beams.append([n, l])
	tick(0.0)

func goal() -> String:
	return "Cross the halls unseen. When a light comes, hide in a gap."

func _where(l: Array) -> Vector3:
	var t := fposmod(clock / float(l[2]) + float(l[3]), 1.0)
	var k := 0.5 - 0.5 * cos(t * TAU)
	var p: Vector2 = (l[0] as Vector2).lerp(l[1], k)
	return Vector3(p.x, 0, p.y)

func _process(delta: float) -> void:
	super(delta)
	for b: Array in beams:
		(b[0] as Node3D).position = _where(b[1])

func tick(_delta: float) -> void:
	for b: Array in beams:
		var p := _where(b[1])
		var d := Vector2(field.player.position.x - p.x, field.player.position.z - p.z)
		if d.length() < REACH * float((b[1] as Array)[4]):
			_audited()
			return

## Anfang der Halle, in der die Gruppe gerade ist.
func _hall() -> Vector2i:
	var y := field.player_tile.y
	return HALLS[0] if y <= 4 else (HALLS[1] if y <= 7 else HALLS[2])

func _audited() -> void:
	field.state = "locked"
	var fee := mini(FINE, GameState.gold)
	GameState.gold -= fee
	AudioManager.play_sfx("caught")
	field.notice("AUDITED!  Being seen: %d gold." % fee if fee > 0 else "AUDITED!  Nothing left to take.", Color(1.0, 0.78, 0.34))
	var main := GameState.main
	await main._fade(1.0, 0.35)
	field.teleport(_hall())
	field._refresh_hud()
	await main._fade(0.0, 0.35)
	field.state = "move"
