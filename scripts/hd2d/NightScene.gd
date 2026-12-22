class_name NightScene
extends Node3D
## Kulisse für Titel, Vorgeschichte und Abspann: die alte Linde bei Nacht, die
## drei Gefährten am Feuer, dahinter das schlafende Dorf. Die Kamera schwebt
## langsam zwischen zwei Standpunkten.

const PITCH := 15.0
const LINDEN := Vector3(10.0, 0, 7.45)

var land: Land3D
var _figures: Array = []
var _frame := 0

## stand: Plätze der drei Helden relativ zur Linde (x, z, Blick nach links?)
static func create(from: Vector3, to: Vector3, secs: float, stand: Array) -> NightScene:
	var n := NightScene.new()
	n.set_meta("cam", [from, to, secs])
	n.set_meta("stand", stand)
	return n

func _ready() -> void:
	land = Land3D.create("town")
	land.staged = true
	add_child(land)
	land.unveil()
	var c: Array = get_meta("cam")
	var cam := land.cam
	cam.rotation = Vector3(-deg_to_rad(PITCH), 0, 0)
	cam.position = LINDEN + c[0]
	var tw := create_tween().set_loops()
	tw.tween_property(cam, "position", LINDEN + c[1], c[2]).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(cam, "position", LINDEN + c[0], c[2]).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var ids := ["serena", "milo", "rax"]
	var stand: Array = get_meta("stand")
	for i in ids.size():
		var p: Array = stand[i]
		var f := Figure3D.create(land, PITCH)
		var at := LINDEN + Vector3(p[0], 0, p[1])
		f.position = Vector3(at.x, land.height(at.x, at.z), at.z)
		f.flip_h = p[2]
		_figures.append([f, ids[i]])
	_tick()
	var t := Timer.new()
	t.wait_time = 0.3
	t.autostart = true
	t.timeout.connect(_tick)
	add_child(t)

func _tick() -> void:
	_frame += 1
	for f: Array in _figures:
		(f[0] as Figure3D).show_frame(Figures.field(f[1], false, _frame, "side"))

## Lagerfeuer am Fuß der Linde.
func campfire(x: float, z: float) -> void:
	var at := LINDEN + Vector3(x, 0, z)
	at.y = land.height(at.x, at.z)
	var b := Kit3D.Builder.new()
	var wood := Kit3D.surface("bark", Color(0.6, 0.5, 0.45))
	for a in [0.4, 1.5, 2.6]:
		var d := Vector3(cos(a), 0, sin(a)) * 0.34
		b.beam(wood, at - d + Vector3(0, 0.05, 0), at + d + Vector3(0, 0.12, 0), 0.09)
	b.commit(land)
	Kit3D.fire(land, at + Vector3(0, 0.12, 0), Color(1.0, 0.62, 0.30), 0.75, 6.5, 2.6)
