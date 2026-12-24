class_name Hollow
extends Chapter
## Kapitel "The Name No One Says": Die Leere führt im Kreis. Nur wohin die
## Lindenblüten wehen, geht es weiter. Unterwegs verschwinden die Gefährten, weil
## die Stille ihre Namen nimmt; am Ende holt Helen sie zurück, indem sie sie ruft.

const DIRS := {"up": Vector2i(0, -1), "right": Vector2i(1, 0), "down": Vector2i(0, 1), "left": Vector2i(-1, 0)}
const WAY := ["right", "up", "left", "up"]          # richtiger Ausgang je Runde
const EXITS := {"up": [Vector2i(10, 1), Vector2i(11, 1)], "right": [Vector2i(20, 6), Vector2i(20, 5)],
	"down": [Vector2i(10, 11), Vector2i(11, 11)], "left": [Vector2i(1, 6), Vector2i(1, 5)]}
const VOICES := [
	"\"... it's dark. Follow the blossoms ...\"",
	"\"... I promised I'd be back before soup ...\"",
	"\"... my sister has a fever. The healer lives past the forest ...\"",
	"\"... Helen? Can you still hear me? ...\""]

var petals: CPUParticles3D
var ghost: Figure3D

func setup() -> void:
	if not s.has("round"):
		s["round"] = 0
	for dir: String in EXITS:
		for t: Vector2i in EXITS[dir]:
			var mark := world.decal(Fx.light_texture(), Vector3(t.x + 0.5, 0, t.y + 0.5), Vector2(1.6, 1.4), Color(0.62, 0.76, 1.0, 0.5), true)
			field._breathe(mark, Vector3.ONE, Vector3(1.25, 1.25, 1.0), 1.4)
	petals = CPUParticles3D.new()
	petals.amount = 90
	petals.lifetime = 5.0
	petals.preprocess = 5.0
	petals.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	petals.emission_box_extents = Vector3(11, 0.8, 6.5)
	petals.position = Vector3(11, 1.0, 6.5)
	petals.gravity = Vector3.ZERO
	petals.spread = 9.0
	petals.initial_velocity_min = 1.7
	petals.initial_velocity_max = 2.9
	petals.angle_max = 360.0
	petals.angular_velocity_max = 160.0
	petals.scale_amount_min = 0.10
	petals.scale_amount_max = 0.20
	petals.color = Color(1.0, 0.92, 0.56)
	petals.color_ramp = Kit3D.fade_ramp()
	petals.mesh = Kit3D.particle_quad(Fx.petal_texture(), true)
	world.add_child(petals)
	ghost = Figure3D.create(world, world.pitch)
	ghost.ghost(Color(0.62, 0.80, 1.0, 1.0))
	Kit3D.lamp(ghost, Vector3(0, 0.8, 0.6), Color(1.0, 0.78, 0.46), 3.4, 1.4)
	_dress()

func goal() -> String:
	if int(s["round"]) >= WAY.size():
		return "She is behind the Silence. Get past it." if not GameState.boss4_defeated else ""
	return "The way loops. Watch where the blossoms drift."

func alone() -> bool:
	return int(s["round"]) >= WAY.size() and not s.get("called", false)

## Stellt die Runde dar: Blütenwind, Miras Gestalt am rechten Ausgang, und wer
## von den Gefährten noch da ist.
func _dress() -> void:
	var k: int = s["round"]
	var here := k < WAY.size()
	if k >= 2:   # ab hier gehört die Leere der Stille allein
		dismiss_foes()
	petals.emitting = here
	petals.visible = here
	if here:
		var d: Vector2i = DIRS[WAY[k]]
		petals.direction = Vector3(d.x, 0.02, d.y)
		petals.restart()
		var t: Vector2i = EXITS[WAY[k]][0]
		ghost.position = world.spot(t)
	ghost.visible = here and k < 3
	field.follower2.visible = k < 2 or s.get("called", false)
	field.follower.visible = k < 3 or s.get("called", false)
	field.boss_visible(k >= WAY.size() and s.get("called", false))
	field._refresh_hud()

func _process(delta: float) -> void:
	super(delta)
	if ghost.visible:
		ghost.show_frame(Figures.field("npc_mira", false, clock * 2.0, "down"))
		# Sie löst sich auf, wenn man ihr nahe kommt.
		var far := ghost.position.distance_to(field.player.position)
		ghost.fade(clampf((far - 1.6) / 2.2, 0.02, 0.9))

func stepped(t: Vector2i) -> bool:
	if super(t):
		return true
	var k: int = s["round"]
	if k >= WAY.size():
		return false
	for dir: String in EXITS:
		if (EXITS[dir] as Array).has(t):
			_pass(dir)
			return true
	return false

func _pass(dir: String) -> void:
	field.state = "locked"
	var right: bool = dir == WAY[int(s["round"])]
	AudioManager.play_sfx("way" if right else "astray")
	await GameState.main._fade(1.0, 0.45)
	s["round"] = int(s["round"]) + 1 if right else maxi(int(s["round"]) - 1, 0)
	var k: int = s["round"]
	# Man kommt auf der Gegenseite wieder heraus.
	var back: String = {"up": "down", "down": "up", "left": "right", "right": "left"}[dir]
	field.teleport((EXITS[back][0] as Vector2i) - (DIRS[back] as Vector2i) * 2)
	_dress()
	await get_tree().create_timer(0.25).timeout
	await GameState.main._fade(0.0, 0.6)
	if not right:
		field.notice("The same stones again. You have lost ground.", Color(0.78, 0.84, 1.0))
		field.state = "move"
		return
	var lines: Array = [["", VOICES[k - 1]]]
	match k:
		1: lines.append(["Janosch", "A child's voice. Out here?"])
		2: lines.append(["Helen", "Finni, how far does your ... Finni?"])
		3: lines.append(["Helen", "There was someone else with me. A white coat. A dry remark. Why can't I ..."])
		4: lines += [["The Silence", "You see. It does not hurt. You came alone. You have always been alone."],
			["", "(Yuki stands in front of two empty places and will not move.)"],
			["Helen", "Then who is he waiting for? ... My pack holds three cups. Three."]]
	field.talk(lines, _call_them if k == 4 else Callable())

## Helen erinnert sich: die Namen holen die Gefährten zurück.
func _call_them() -> void:
	field.state = "locked"
	field.ask("Who walks with you?", [["No one.", "Finni and Janosch."], ["Finni and Janosch.", "No one."]].pick_random(), func(answer: String) -> void:
		if answer == "No one.":
			AudioManager.play_sfx("astray")
			field.talk([["The Silence", "Good. Then lie down."], ["Helen", "... no. That's not right. Think."]], _call_them)
			return
		s["called"] = true
		AudioManager.play_sfx("way")
		_dress()
		for f: Figure3D in [field.follower, field.follower2]:
			f.fade(0.0)
			f.fade_to(1.0, 1.2)
		field.talk([["Finni", "Present. I have been shouting for eleven minutes."],
			["Janosch", "So have I. Say our names again, would you? Just to be safe."],
			["The Silence", "..."],
			["Helen", "That's its trick. It doesn't kill you. It waits until no one says your name."]]))
