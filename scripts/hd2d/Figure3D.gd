class_name Figure3D
extends MeshInstance3D
## Pixelfigur in der 3D-Welt: aufrecht stehende Karte mit dem Figurenbild. Damit
## sie unter der geneigten Kamera nicht gestaucht wirkt, ist sie um genau diese
## Verkürzung gestreckt; ein Blattpixel ist so ein Bildschirmpixel.

const UNIT := 1.0 / 64.0   # Welteinheiten je Blattpixel (128er-Zelle = 2 Kacheln)

var flip_h := false: set = _set_flip
var _mat: ShaderMaterial
var _quad := QuadMesh.new()
var _stretch := 1.0
var _shown: Texture2D

static func create(parent: Node3D, pitch: float, shadow_w := 0.95) -> Figure3D:
	var f := Figure3D.new()
	f._stretch = 1.0 / cos(deg_to_rad(pitch))
	f._mat = FieldShaders.make(FieldShaders.FIGURE, {"phase": randf() * TAU})
	f.mesh = f._quad
	f.material_override = f._mat
	parent.add_child(f)
	# Weicher Fußschatten; den Schlagschatten wirft die Karte selbst.
	var blob := Kit3D.quad(f, Vector3(0, 0.03, 0.02), Vector2(shadow_w, shadow_w * 0.55),
		Kit3D.picture(Fx.light_texture(), Color(0, 0, 0, 0.75)))
	blob.rotation.x = -PI * 0.5
	return f

func show_frame(tex: Texture2D) -> void:
	if tex == null or tex == _shown:
		return
	_shown = tex
	var size := tex.get_size()
	var region := Rect2(Vector2.ZERO, Vector2.ONE)
	var sheet := tex
	if tex is AtlasTexture:
		sheet = (tex as AtlasTexture).atlas
		var whole := sheet.get_size()
		region = Rect2((tex as AtlasTexture).region.position / whole, (tex as AtlasTexture).region.size / whole)
	_mat.set_shader_parameter("tex", sheet)
	_mat.set_shader_parameter("region", Vector4(region.position.x, region.position.y, region.size.x, region.size.y))
	var s := Vector2(size.x, size.y * _stretch) * UNIT
	if _quad.size != s:
		_quad.size = s
		_quad.center_offset = Vector3(0, Figures.foot(tex) * _stretch * UNIT, 0)

func _set_flip(v: bool) -> void:
	flip_h = v
	_mat.set_shader_parameter("flip", 1.0 if v else 0.0)

func param(key: String, value: Variant) -> void:
	_mat.set_shader_parameter(key, value)

## Kleiner Hüpfer (Kind, Freude, Schreck).
func hop(height := 0.22, times := 1) -> void:
	var y := position.y
	var tw := create_tween()
	for i in times:
		tw.tween_property(self, "position:y", y + height, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(self, "position:y", y, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
