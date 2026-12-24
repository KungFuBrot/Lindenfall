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
	f._mat = Fx.material(FieldShaders.FIGURE)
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
	var at := tex as AtlasTexture
	var whole: Vector2 = at.get_meta("sheet")
	_mat.set_shader_parameter("tex", at.atlas)
	_mat.set_shader_parameter("region", Vector4(at.region.position.x / whole.x, at.region.position.y / whole.y,
		at.region.size.x / whole.x, at.region.size.y / whole.y))
	_fit()

## Größe und Lage der Karte: das Blatt enthält nur den bemalten Ausschnitt.
func _fit() -> void:
	var at := _shown as AtlasTexture
	var off := at.margin.position + at.region.size * 0.5 - at.get_size() * 0.5
	var size := Vector2(at.region.size.x, at.region.size.y * _stretch) * UNIT
	var place := Vector3(-off.x if flip_h else off.x, (Figures.foot(at) - off.y) * _stretch, 0) * UNIT
	if _quad.size != size:
		_quad.size = size
	if _quad.center_offset != place:
		_quad.center_offset = place

## Geisterhaftes Leuchten; Alpha 0 schaltet es ab.
func ghost(color: Color) -> void:
	_mat.set_shader_parameter("ghost", color)

## Färbt die Figur (Schattenriss, Erinnerung).
func tint(color: Color) -> void:
	_mat.set_shader_parameter("tint", color)

## 1 = ganz da, 0 = fort; dazwischen löst sich die Figur in ein Raster auf.
func fade(amount: float) -> void:
	_mat.set_shader_parameter("fade", amount)
	visible = amount > 0.01

func fade_to(amount: float, secs: float) -> void:
	visible = true
	create_tween().tween_method(fade, float(_mat.get_shader_parameter("fade") if _mat.get_shader_parameter("fade") != null else 1.0), amount, secs)

func _set_flip(v: bool) -> void:
	if v == flip_h:
		return
	flip_h = v
	_mat.set_shader_parameter("flip", 1.0 if v else 0.0)
	if _shown != null:
		_fit()

## Kleiner Hüpfer (Kind, Freude, Schreck).
func hop(height := 0.22, times := 1) -> void:
	var y := position.y
	var tw := create_tween()
	for i in times:
		tw.tween_property(self, "position:y", y + height, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(self, "position:y", y, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
