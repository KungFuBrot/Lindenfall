class_name Cards
extends RefCounted
## Viele kleine, bewegte Karten in EINEM Zeichenbefehl (Runen, Nebel, Falter,
## Vögel). Die Bewegung rechnet der Shader. Im Web kostet jeder Zeichenbefehl
## spürbar Prozessorzeit; einzeln gebaut machten sie ein Drittel davon aus.

const RUNE := "
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D tex : source_color, filter_linear, repeat_disable;
varying flat vec4 own;   // x Zeichen, y Phase, z Tempo
void vertex() { own = INSTANCE_CUSTOM; }
void fragment() {
	vec4 t = texture(tex, vec2((own.x + UV.x) / 8.0, UV.y));
	ALBEDO = COLOR.rgb;
	ALPHA = t.a * COLOR.a * (0.65 + 0.35 * sin(TIME * own.z + own.y));
}
"

const MIST := "
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 tint : source_color;
void vertex() { VERTEX.x += INSTANCE_CUSTOM.x * sin(TIME * INSTANCE_CUSTOM.z + INSTANCE_CUSTOM.y); }
void fragment() {
	vec4 t = texture(tex, UV) * tint;
	ALBEDO = t.rgb;
	ALPHA = t.a;
}
"

## Flügelpaar: die Karte knickt in der Mitte und schlägt.
const WINGS := "
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float beat = 35.0;
uniform float lift = 0.45;
uniform float swing = 0.65;
uniform bool round_tips = true;
void vertex() {
	float a = lift + swing * sin(TIME * beat + INSTANCE_CUSTOM.y);
	VERTEX = vec3(VERTEX.x * cos(a), abs(VERTEX.x) * sin(a), VERTEX.y);
}
void fragment() {
	if (round_tips && length(vec2(fract(UV.x * 2.0), UV.y) - 0.5) > 0.5) { discard; }
	ALBEDO = COLOR.rgb;
}
"

## items: [Transform3D, Farbe, Zusatzwerte]; Farben hier schon linear.
static func _field(parent: Node3D, mesh: Mesh, items: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = items.size()
	for i in items.size():
		mm.set_instance_transform(i, items[i][0])
		mm.set_instance_color(i, (items[i][1] as Color).srgb_to_linear())
		mm.set_instance_custom_data(i, items[i][2])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static var _rune_mesh: QuadMesh

## Glimmende Runen; spots: [Ort, Größe, Zeichen, Farbe, liegt flach?].
static func runes(parent: Node3D, spots: Array) -> void:
	if spots.is_empty():
		return
	if _rune_mesh == null:
		var strip := Image.create(24 * 8, 32, false, Image.FORMAT_RGBA8)
		for k in 8:
			strip.blit_rect(Kit3D.rune_texture(k).get_image(), Rect2i(0, 0, 24, 32), Vector2i(24 * k, 0))
		_rune_mesh = QuadMesh.new()
		_rune_mesh.material = FieldShaders.make(RUNE, {"tex": ImageTexture.create_from_image(strip)})
	var items := []
	for s: Array in spots:
		var turn := Basis(Vector3.RIGHT, -PI * 0.5) if s[4] else Basis.IDENTITY
		items.append([Transform3D(turn * Basis.from_scale(Vector3(s[1] * 0.75, s[1], 1.0)), s[0]), s[3],
			Color(int(s[2]) % 8, randf() * TAU, randf_range(1.2, 2.2), 0.0)])
	_field(parent, _rune_mesh, items)

## Träge ziehende Dunstbank aus einigen großen, weichen Karten.
static func mist(parent: Node3D, pos: Vector3, width: float, color: Color, n: int, height: float) -> void:
	var q := QuadMesh.new()
	var m := FieldShaders.make(MIST, {"tex": SpriteFactory.particle("smoke_04"), "tint": color})
	m.render_priority = -1
	q.material = m
	var items := []
	for i in n:
		var x := pos.x - width * 0.5 + width * (i + 0.5) / n
		var wide := width / n * 2.6
		items.append([Transform3D(Basis.from_scale(Vector3(wide, height, 1.0)), Vector3(x, pos.y, pos.z + (i % 2) * 0.4)),
			Color.WHITE, Color(width * 0.06 / wide, i * 1.9, PI / (7.0 + i * 1.7), 0.0)])
	_field(parent, q, items)

## Flügelpaare (Falter, Vögel): Spannweite, Tiefe, Shaderwerte.
static func wings(parent: Node3D, spots: Array, span: float, chord: float, params: Dictionary) -> MultiMeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(span, chord)
	q.subdivide_width = 1
	q.material = FieldShaders.make(WINGS, params)
	var items := []
	for s: Array in spots:
		items.append([s[0], s[1], Color(0.0, randf() * TAU, 0.0, 0.0)])
	return _field(parent, q, items)
