class_name Fx
extends RefCounted
## Bildeffekte für das ganze Spiel: Shader (Tiefenunschärfe, Figuren, Zerfall,
## Stoßwelle, Anime-Effekte, 3D-Flächen), 2D-Lampen und das Aussehen der
## Oberfläche. material() baut aus einem Shader-Quelltext ein Material.

static var _shaders := {}

## Material zu einem Shader-Quelltext; jeder Shader wird nur einmal übersetzt.
static func material(code: String, params := {}) -> ShaderMaterial:
	if not _shaders.has(code):
		var sh := Shader.new()
		sh.code = code
		_shaders[code] = sh
	var m := ShaderMaterial.new()
	m.shader = _shaders[code]
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	return m

static var _kept := {}

## Lädt eine Datei und behält sie im Speicher. Laden kostet einige Millisekunden;
## der Kampf ruft es für alles, was er brauchen könnte, vorab auf
## (BattleStage._fetch_ahead), sonst stockt der erste Auftritt einer Bewegung.
static func fetch(path: String) -> Resource:
	if not _kept.has(path):
		_kept[path] = load(path)
	return _kept[path]

# Nachbearbeitung der Bühne in EINEM Durchgang; jeder weitere kostet im Vollbild
# mehrere Millisekunden, und der Kompatibilitäts-Renderer kopiert den Schirm je
# Ebene ohnehin nur einmal:
#   Unschärfe   wächst quadratisch mit dem Abstand zum Fokusband, oben (fern)
#               stärker als unten (nah), wie bei einer Miniaturaufnahme
#   Farbe       Entsättigung, Kontrast, kühle Schatten und warme Lichter, Filmkorn
#   Stimmung    Farbverlauf grade_top -> grade_bottom, dann dunkler Rand
const FINISH_SHADER_CODE := "
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float top_blur = 3.0;
uniform float bottom_blur = 2.2;
uniform float focus_center = 0.5;
uniform float focus_width = 0.18;
uniform vec4 grade_top : source_color = vec4(0.0);
uniform vec4 grade_bottom : source_color = vec4(0.0);
uniform float vignette = 0.55;
uniform float desat : hint_range(0.0, 1.0) = 0.16;
uniform float contrast = 1.06;
uniform float grain = 0.02;

void fragment() {
	float d = abs(SCREEN_UV.y - focus_center) - focus_width;
	float t = clamp(d / 0.35, 0.0, 1.0);
	t *= t;
	float radius = t * (SCREEN_UV.y < focus_center ? top_blur : bottom_blur);
	vec2 px = SCREEN_PIXEL_SIZE * radius;
	const vec2 taps[12] = {
		vec2(-0.326, -0.406), vec2(-0.840, -0.074), vec2(-0.696, 0.457),
		vec2(-0.203, 0.621), vec2(0.962, -0.195), vec2(0.473, -0.480),
		vec2(0.519, 0.767), vec2(0.185, -0.893), vec2(0.507, 0.064),
		vec2(0.896, 0.412), vec2(-0.322, -0.933), vec2(-0.792, -0.598)
	};
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	if (radius > 0.25) {   // im Fokusband bleibt es bei einem Zugriff
		for (int i = 0; i < 12; i++) {
			c += texture(screen_tex, SCREEN_UV + taps[i] * px).rgb;
		}
		c /= 13.0;
	}
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, vec3(lum), desat);
	c = (c - 0.5) * contrast + 0.5;
	c += (0.5 - lum) * vec3(-0.02, 0.0, 0.035);
	float g = fract(sin(dot(floor(SCREEN_UV * vec2(960.0, 540.0))
		+ vec2(TIME * 173.0, TIME * 311.0), vec2(127.1, 311.7))) * 43758.5453) - 0.5;
	c += g * grain;
	vec4 tone = mix(grade_top, grade_bottom, SCREEN_UV.y);
	c = mix(c, tone.rgb, tone.a);
	float edge = clamp((length((SCREEN_UV - 0.5) * vec2(960.0, 540.0)) / 550.7 - 0.55) / 0.45, 0.0, 1.0);
	COLOR = vec4(c * (1.0 - edge * edge * vignette), 1.0);
}
"

static var _light_tex: ImageTexture

## Vollbild-Rechteck für die Nachbearbeitung; als erstes Kind der UI-CanvasLayer
## einhängen, damit HUD und Textboxen scharf bleiben. blur = [oben, unten, Mitte
## des Fokusbands, halbe Breite], grade = [Licht oben, Schatten unten].
static func finish(blur: Array, grade: Array) -> ColorRect:
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.material = material(FINISH_SHADER_CODE, {"top_blur": blur[0], "bottom_blur": blur[1],
		"focus_center": blur[2], "focus_width": blur[3], "grade_top": grade[0], "grade_bottom": grade[1]})
	return rect

## Bild über den ganzen Schirm (Vignette), ohne Eingaben zu fangen.
static func screen_layer(tex: Texture2D) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

## Zentrierte Schriftzeile über die ganze Breite, mit Umriss.
static func headline(text: String, size: int, color: Color, y: float, edge := 6, edge_color := Color.BLACK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", edge_color)
	l.add_theme_constant_override("outline_size", edge)
	l.custom_minimum_size = Vector2(960, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(0, y)
	return l

## Endloses, ruhiges Blinken eines Hinweises.
static func blink(n: CanvasItem) -> void:
	var tw := n.create_tween().set_loops()
	for a: float in [0.35, 1.0]:
		tw.tween_property(n, "modulate:a", a, 0.9) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

# Wasser-Shimmer: helle Wellenlinien wandern in Weltkoordinaten über alle
# Wasserkacheln hinweg (nicht pro Kachel wiederholt), plus leichtes Wogen.
const WATER_SHADER_CODE := "
shader_type canvas_item;
varying vec2 world_pos;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}
void fragment() {
	// COLOR enthält hier bereits Textur * Modulate/Polygonfarbe — so funktioniert
	// das Material auch auf untexturierten, eingefärbten Polygonen (Flutwelle).
	vec4 col = COLOR;
	float w = sin(world_pos.x * 0.13 + TIME * 1.1)
			+ sin(world_pos.y * 0.19 - TIME * 0.8)
			+ sin((world_pos.x + world_pos.y) * 0.09 + TIME * 0.6);
	w /= 3.0;
	float crest = smoothstep(0.55, 1.0, w);
	float trough = smoothstep(0.55, 1.0, -w);
	col.rgb += crest * vec3(0.16, 0.20, 0.24) * col.a;
	col.rgb -= trough * vec3(0.05, 0.07, 0.09) * col.a;
	COLOR = col;
}
"

# Zerfall in Pixelblöcken (passend zur Pixel-Art): progress 0→1 löst den
# Körper auf, die Zerfallskante glüht kurz in edge_color.
const DISSOLVE_SHADER_CODE := "
shader_type canvas_item;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 edge_color : source_color = vec4(1.0, 0.62, 0.25, 1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec4 col = COLOR;
	float n = hash(floor(UV / TEXTURE_PIXEL_SIZE / 7.0));
	float d = n - progress * 1.15;
	if (d < 0.0) {
		col.a = 0.0;
	} else if (d < 0.14 && col.a > 0.05) {
		col.rgb = edge_color.rgb * 1.6;
	}
	COLOR = col;
}
"

## Pro sterbender Figur ein eigenes Material (progress wird pro Instanz getweent).
static func dissolve_material(edge := Color(1.0, 0.62, 0.25)) -> ShaderMaterial:
	return material(DISSOLVE_SHADER_CODE, {"progress": 0.0, "edge_color": edge})

# Radiale Screen-Stoßwelle mit chromatischer Aberration auf dem Ring.
const SHOCKWAVE_SHADER_CODE := "
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform vec2 center = vec2(0.5, 0.5);
uniform float radius = 0.0;
uniform float width = 0.09;
uniform float strength = 0.035;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = uv - center;
	d.x *= 1.777;
	float dist = length(d);
	float ring = 1.0 - smoothstep(0.0, width, abs(dist - radius));
	vec2 dir = normalize(d + vec2(0.00001));
	dir.x /= 1.777;
	vec2 off = dir * ring * strength * (1.0 - radius);
	vec3 col;
	col.r = texture(screen_tex, uv - off * 1.6).r;
	col.g = texture(screen_tex, uv - off).g;
	col.b = texture(screen_tex, uv - off * 0.4).b;
	COLOR = vec4(col, smoothstep(0.0, 0.35, ring));   // nur der Ring, nicht das ganze Bild
}
"

# Aufsteigendes Hitzeflimmern (UV-Wobble) für Feuer-Momente.
const HAZE_SHADER_CODE := "
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float strength = 0.004;

void fragment() {
	vec2 uv = SCREEN_UV;
	uv.x += sin(uv.y * 70.0 + TIME * 9.0) * strength;
	uv.y += cos(uv.x * 55.0 + TIME * 6.0) * strength * 0.5;
	vec2 rim = smoothstep(vec2(0.0), vec2(0.18), UV) * smoothstep(vec2(0.0), vec2(0.18), 1.0 - UV);
	COLOR = vec4(texture(screen_tex, uv).rgb, rim.x * rim.y);
}
"

## Pro Stoßwelle ein eigenes Material (center/radius werden getweent).
static func shockwave_material() -> ShaderMaterial:
	return material(SHOCKWAVE_SHADER_CODE)

static func heat_haze_material() -> ShaderMaterial:
	return material(HAZE_SHADER_CODE)

static var _water_mat: ShaderMaterial

## Gemeinsames Wasser-Material (einmalig erzeugt) für alle Wasserkacheln.
static func water_material() -> ShaderMaterial:
	if _water_mat == null:
		_water_mat = material(WATER_SHADER_CODE)
	return _water_mat

static var _additive := {}

## Gemeinsames Material für alles, was sein Licht auf das Bild dahinter addiert.
## lit: von den 2D-Lampen mitbeleuchtet, sonst immer gleich hell.
static func additive(lit := false) -> CanvasItemMaterial:
	if not _additive.has(lit):
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		if not lit:
			m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		_additive[lit] = m
	return _additive[lit]

## Weiche radiale Falloff-Textur für PointLight2D (smoothstep, 128 px).
static func light_texture() -> Texture2D:
	if _light_tex != null:
		return _light_tex
	var s := 128
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var d := Vector2(x - 63.5, y - 63.5).length() / 64.0
			var v := clampf(1.0 - d, 0.0, 1.0)
			v = v * v * (3.0 - 2.0 * v)
			img.set_pixel(x, y, Color(1, 1, 1, v))
	_light_tex = ImageTexture.create_from_image(img)
	return _light_tex

## radius = Weltpixel bis zum Lichtrand.
static func point_light(color: Color, radius: float, energy := 1.0) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = light_texture()
	l.color = color
	l.energy = energy
	l.texture_scale = radius / 64.0
	l.blend_mode = Light2D.BLEND_MODE_ADD
	return l

## Unruhiges Fackelflackern. Erst aufrufen, wenn das Licht im Baum hängt.
static func flicker(l: PointLight2D, base_energy: float) -> void:
	var tw := l.create_tween().set_loops()
	tw.tween_property(l, "energy", base_energy * (0.78 + randf() * 0.12), 0.09 + randf() * 0.08)
	tw.tween_property(l, "energy", base_energy * (1.08 + randf() * 0.14), 0.11 + randf() * 0.09)
	tw.tween_property(l, "energy", base_energy * 0.92, 0.08 + randf() * 0.06)

## Ruhiges An- und Abschwellen, z. B. für Kristalle.
static func pulse(l: PointLight2D, base_energy: float, period := 1.6) -> void:
	var tw := l.create_tween().set_loops()
	tw.tween_property(l, "energy", base_energy * 1.25, period * 0.5) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(l, "energy", base_energy * 0.8, period * 0.5) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

# ---------- Figuren-Shader (Kampf) ----------
# Ein Material je Kämpfer:
#   flash        weißer Trefferblitz (funktioniert auch im Web, wo es kein
#                HDR-Überstrahlen gibt)
#   rim_col      Kantenlicht in der Arenafarbe an der dem Licht zugewandten
#                Seite — bindet die Figur in die Szene ein
#   outline_col  Umriss für die Zielauswahl
#   breathe, sway, hem, wobble, jitter   Eigenbewegung (BattleStage.UNIT_MOTION)
#   bend, squash Haltung aus den Posen (BattleFx._body): Oberkörper lehnt sich
#                um "bend" Kunstpixel vor, "squash" staucht (>0) oder streckt (<0)
# Verschoben wird jede Bildzeile für sich und stufenlos: im Vollbild sind das
# feinere Schritte als ein Kunstpixel, die Pixel selbst bleiben scharf. PAD
# vergrößert die Zeichenfläche, damit nichts am Bildrand abgeschnitten wird.
# "texel" = Bildschirmpixel je Kunstpixel.
const UNIT_SHADER_CODE := "
shader_type canvas_item;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_col : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 rim_col : source_color = vec4(0.0, 0.0, 0.0, 0.0);
uniform vec2 rim_dir = vec2(-1.0, -1.0);
uniform vec4 outline_col : source_color = vec4(0.0, 0.0, 0.0, 0.0);
uniform float texel = 1.0;
uniform float breathe = 0.0;
uniform float sway = 0.0;
uniform float hem = 0.0;
uniform float wobble = 0.0;
uniform float jitter = 0.0;
uniform float bend = 0.0;
uniform float squash = 0.0;
uniform float rate = 0.4;
uniform float phase = 0.0;
const float PAD = 28.0;
varying vec4 v_col;

void vertex() {
	// Ecke 0..1 der Zeichenfläche in Texturrichtung (Reihenfolge der Engine).
	vec2 corner = vec2(VERTEX_ID == 2 || VERTEX_ID == 3 ? 1.0 : -1.0,
		VERTEX_ID == 1 || VERTEX_ID == 2 ? 1.0 : -1.0);
	VERTEX += sign(VERTEX) * PAD;
	UV += corner * PAD * TEXTURE_PIXEL_SIZE;
	v_col = COLOR;
}

float inside(vec2 uv, vec4 r) {
	return step(r.x, uv.x) * step(r.y, uv.y) * step(uv.x, r.x + r.z) * step(uv.y, r.y + r.w);
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE * texel;
	vec4 r = vec4(REGION_RECT.xy, abs(REGION_RECT.zw));  // gespiegelt = negative Breite
	// Zeile von unten (0 = Füße, 1 = Scheitel) und Takt der Eigenbewegung
	float up = clamp((r.y + r.w - UV.y) / r.w, 0.0, 1.0);
	float t = (TIME * rate + phase) * 6.2832;
	float wave = sin(t);
	float shift = (bend + sway * sin(t * 0.5)) * up * up;
	shift += hem * sin(up * 11.0 - t * 1.6) * smoothstep(0.55, 0.05, up);
	shift += jitter * step(0.5, fract(TIME * 9.0 + phase)) * step(0.35, up);
	float tall = squash + wobble * wave;
	vec2 uv = UV;
	uv.x -= shift * px.x;
	float wide = 1.0 + tall * 0.7;
	float cx = r.x + r.z * 0.5;
	uv.x = cx + (uv.x - cx) / wide;
	float foot = r.y + r.w;
	uv.y = foot - (foot - uv.y) / max(1.0 - tall, 0.2);
	uv.y -= breathe * (0.5 + 0.5 * wave) * smoothstep(0.15, 0.6, up) * px.y;
	vec4 tex = texture(TEXTURE, uv) * inside(uv, r);
	vec4 col = tex * v_col;
	if (rim_col.a > 0.0 && tex.a > 0.5) {
		float open = 1.0 - texture(TEXTURE, uv + rim_dir * px).a * inside(uv + rim_dir * px, r);
		col.rgb += rim_col.rgb * rim_col.a * open;
	}
	col.rgb = mix(col.rgb, flash_col.rgb, flash * step(0.05, tex.a));
	if (outline_col.a > 0.0 && tex.a < 0.1) {
		vec2 e = vec2(px.x, 0.0), f = vec2(0.0, px.y);
		float n = texture(TEXTURE, uv + e).a * inside(uv + e, r)
			+ texture(TEXTURE, uv - e).a * inside(uv - e, r)
			+ texture(TEXTURE, uv + f).a * inside(uv + f, r)
			+ texture(TEXTURE, uv - f).a * inside(uv - f, r);
		if (n > 0.5) {
			col = outline_col;
		}
	}
	COLOR = col;
}
"

static func unit_material(rim := Color(0, 0, 0, 0)) -> ShaderMaterial:
	return material(UNIT_SHADER_CODE, {"rim_col": rim, "bend": 0.0, "squash": 0.0})

## Geisterbild (BattleAnime._echo): Helligkeit wird zu leuchtendem Farbton, der
## Umriss glimmt, feine Streifen laufen aufwärts.
const SPIRIT_SHADER_CODE := """
shader_type canvas_item;
render_mode blend_add, unshaded;
uniform vec4 tint : source_color = vec4(0.4, 0.6, 1.0, 1.0);
varying vec4 v_col;
void vertex() { v_col = COLOR; }
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE;
	float open = 4.0 - texture(TEXTURE, UV + vec2(px.x, 0.0)).a - texture(TEXTURE, UV - vec2(px.x, 0.0)).a
		- texture(TEXTURE, UV + vec2(0.0, px.y)).a - texture(TEXTURE, UV - vec2(0.0, px.y)).a;
	float l = dot(t.rgb, vec3(0.3, 0.59, 0.11));
	float band = 0.85 + 0.15 * sin(UV.y / px.y * 0.8 + TIME * 14.0);
	vec3 c = mix(tint.rgb * 0.35, tint.rgb * 1.5 + 0.15, l) * band + tint.rgb * min(open, 1.0) * 0.9;
	COLOR = vec4(c, t.a * v_col.a);
}
"""
static func spirit_material(tint: Color) -> ShaderMaterial:
	return material(SPIRIT_SHADER_CODE, {"tint": tint})

# ---------- Anime-Effekte (BattleAnime) ----------
# Fokuslinien im Zwölfer-Takt. mode 0: Strahlen zum Mittelpunkt, 1: Tempolinien.
const FOCUS_SHADER_CODE := """
shader_type canvas_item;
render_mode unshaded;
uniform vec2 center = vec2(0.5);
uniform vec4 ray : source_color = vec4(1.0);
uniform vec4 back : source_color = vec4(0.0, 0.0, 0.05, 0.8);
uniform int mode = 0;
varying float alpha;
float hash(float n) { return fract(sin(n * 91.345) * 47453.5453); }
void vertex() { alpha = COLOR.a; }
void fragment() {
	float tick = floor(TIME * 14.0);
	vec2 uv = floor(UV * vec2(480.0, 270.0)) / vec2(480.0, 270.0);
	vec4 c = back;
	if (mode == 0) {
		vec2 d = (uv - center) * vec2(1.7, 1.0);
		float r = length(d), a = atan(d.y, d.x) / 6.2832 + 0.5;
		for (int k = 0; k < 2; k++) {
			float n = k == 0 ? 190.0 : 96.0;
			float i = floor(a * n), h = hash(i + tick * 7.0 + float(k) * 31.0);
			float w = abs(fract(a * n) - 0.5) * 2.0;
			float from = 0.22 + h * 0.55;
			float on = step(0.45, h) * step(w, (r - from) * 1.7) * step(from, r);
			c = mix(c, vec4(ray.rgb, 1.0), on * ray.a * (k == 0 ? 0.55 : 0.95));
		}
		c.a = mix(back.a, c.a, smoothstep(0.05, 0.4, r));
	} else {
		for (int k = 0; k < 2; k++) {
			float n = k == 0 ? 135.0 : 54.0, i = floor(UV.y * n), h = hash(i + float(k) * 50.0), h2 = hash(i + 17.0);
			float x = fract(UV.x * (0.35 + h2 * 0.4) + (center.x < 0.5 ? 1.0 : -1.0) * TIME * (1.8 + h * 3.4) + h * 9.0);
			float len = 0.25 + h2 * 0.45, q = (x - 0.2) / len;
			float w = 1.0 - abs(fract(UV.y * n) - 0.5) * 2.0;           // zu beiden Enden spitz
			float on = step(0.62 - float(k) * -0.12, h) * step(0.0, q) * step(q, 1.0) * step(1.0 - sin(q * 3.1416), w);
			c = mix(c, vec4(ray.rgb, 1.0), on * ray.a * (k == 0 ? 0.55 : 0.85));
		}
	}
	COLOR = vec4(c.rgb, c.a * alpha);
}
"""
# Sichel zwischen zwei versetzten Kreisen; p läuft 0..1 (aufreißen, auslaufen).
const CRESCENT_SHADER_CODE := """
shader_type canvas_item;
render_mode unshaded, blend_add;
uniform vec4 tint : source_color = vec4(0.5, 0.8, 1.0, 1.0);
uniform float p = 0.0;
void fragment() {
	vec2 v = (floor(UV * 110.0) + 0.5) / 110.0 * 2.0 - 1.0;
	float r = length(v), q = length(v - vec2(-0.20, 0.0));
	float a = atan(v.y, v.x) / 2.6;                       // -1..1 entlang des Bogens
	float head = mix(-1.1, 1.3, smoothstep(0.0, 0.45, p)), tail = mix(-1.4, 1.2, smoothstep(0.25, 1.0, p));
	float along = smoothstep(tail, tail + 0.55, a) * step(a, head) * smoothstep(1.0, 0.75, abs(a));
	float inner = mix(0.70, 0.93, p);
	float band = smoothstep(1.0, 0.97, r) * smoothstep(inner, inner + 0.10, q);
	float k = along * band;
	vec3 c = mix(tint.rgb, vec3(1.0), smoothstep(0.45, 0.9, k * smoothstep(0.80, 0.98, r)));
	COLOR = vec4(c * step(0.12, k), min(k * 1.6, 1.0) * tint.a);
}
"""
const BEAM_SHADER_CODE := """
shader_type canvas_item;
render_mode unshaded, blend_add;
uniform vec4 tint : source_color = vec4(0.4, 0.9, 1.0, 1.0);
void fragment() {
	float x = UV.x, y = (UV.y - 0.5) * 2.0;
	float wob = 0.10 * sin(x * 40.0 - TIME * 60.0) + 0.07 * sin(x * 93.0 - TIME * 85.0);
	float d = abs(y) * (1.0 + wob);
	float start = smoothstep(0.0, 0.03, x);
	float core = step(d, 0.30), mid = step(d, 0.52), hull = step(d, 0.80) * step(0.5, fract(x * 22.0 - TIME * 16.0 + y * 0.6) + 0.35);
	vec3 c = tint.rgb * hull * 0.45 + tint.rgb * mid * 0.8 + vec3(1.0) * core;
	COLOR = vec4(c, clamp(hull * 0.6 + mid + core, 0.0, 1.0) * start);
}
"""
static func focus_material(center: Vector2, ray: Color, back: Color, mode := 0) -> ShaderMaterial:
	return material(FOCUS_SHADER_CODE, {"center": center, "ray": ray, "back": back, "mode": mode})

static func crescent_material(tint: Color) -> ShaderMaterial:
	return material(CRESCENT_SHADER_CODE, {"tint": tint, "p": 0.0})

static func beam_material(tint: Color) -> ShaderMaterial:
	return material(BEAM_SHADER_CODE, {"tint": tint})

## Harte Scheibe mit dunklem Rand (Mond, Auge).
static func disc_texture(radius: int, color: Color) -> Texture2D:
	return SpriteFactory.radial(radius, [0.0, 1.0 - 3.0 / radius, 1.0], [color, color.darkened(0.35), Color(color, 0.0)], true)

static var _petal_tex: Texture2D
## Kleines Blütenblatt (7x5) für Heilung und Wind.
static func petal_texture() -> Texture2D:
	if _petal_tex == null:
		var img := Image.create(7, 5, false, Image.FORMAT_RGBA8)
		for y in 5:
			for x in 7:
				var d := Vector2((x - 3.0) / 3.4, (y - 2.0) / 2.3)
				if d.length() < 1.0 and not (x == 6 and y == 2):
					img.set_pixel(x, y, Color(1, 1, 1) if y < 3 else Color(0.82, 0.76, 0.86))
		_petal_tex = ImageTexture.create_from_image(img)
	return _petal_tex

## Trägt die Figur gerade den Figuren-Shader (nicht den Zerfall)?
static func is_unit(m: Material) -> bool:
	return m is ShaderMaterial and (m as ShaderMaterial).shader == _shaders.get(UNIT_SHADER_CODE)

## Eigenbewegung einer Figur setzen (siehe BattleStage.UNIT_MOTION).
static func set_motion(m: ShaderMaterial, motion: Dictionary) -> void:
	for k: String in motion:
		m.set_shader_parameter(k, motion[k])
	m.set_shader_parameter("phase", randf())

static var _warm := false

## Lässt die Effekt-Shader einmal übersetzen, in der schwarzen Blende vor dem
## ersten Kampf: sonst steht das Bild (vor allem im Browser) beim ersten Einsatz
## jedes Effekts kurz still. Jede Art zu zeichnen ist eine eigene Fassung.
static func warm_up(parent: Node2D) -> void:
	if _warm:
		return
	_warm = true
	var box := Node2D.new()
	box.position = Vector2(480, 270)
	parent.add_child(box)
	for m: Material in [additive(), additive(true), focus_material(Vector2(0.5, 0.5), Color.WHITE, Color.BLACK),
			crescent_material(Color.WHITE), beam_material(Color.WHITE), spirit_material(Color.WHITE),
			dissolve_material(), water_material(), shockwave_material(), heat_haze_material()]:
		var flat := Sprite2D.new()
		flat.texture = petal_texture()
		var shape := Polygon2D.new()
		shape.polygon = PackedVector2Array([Vector2.ZERO, Vector2(3, 0), Vector2(0, 3)])
		var dots := CPUParticles2D.new()
		dots.texture = petal_texture()
		dots.amount = 1
		for n: CanvasItem in [flat, shape, dots]:
			n.material = m
			box.add_child(n)
	box.add_child(point_light(Color.WHITE, 40.0))
	for i in 3:
		await parent.get_tree().process_frame
	box.queue_free()

# ---------- Flächen der 3D-Kulissen ----------
# Flüssigkeit (Fluss, Giftrinne): zwei gegenläufige Wellenmuster aus der
# Weltlage, helle Kämme. "murk" = Tiefe, "crest" = Glanz.
const LIQUID_SHADER_CODE := "
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform vec4 murk : source_color = vec4(0.05, 0.15, 0.2, 1.0);
uniform vec4 crest : source_color = vec4(0.6, 0.8, 0.9, 1.0);
uniform vec2 flow = vec2(0.25, 0.0);
uniform float fall = 0.0;   // 1 = senkrechte Fläche (Wasserfall)
varying vec3 wp;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = (fall > 0.5 ? vec2(wp.x * 2.2, -wp.y) : wp.xz) - flow * TIME;
	float a = vn(p * vec2(1.6, 2.6) + TIME * 0.15);
	float b = vn(p * vec2(3.7, 5.5) - TIME * 0.32 + a * 1.4);
	float v = a * 0.6 + b * 0.4;
	float line = smoothstep(0.045, 0.0, abs(v - 0.52)) * 0.75;
	ALBEDO = mix(murk.rgb, crest.rgb, clamp(v * v * 0.55 + line, 0.0, 1.0));
}
"

static func liquid_material(murk: Color, crest: Color, flow := Vector2(0.25, 0.0)) -> ShaderMaterial:
	return material(LIQUID_SHADER_CODE, {"murk": murk, "crest": crest, "flow": flow})

# Stoffbahn: hängt oben fest, unten weht sie; Saum und Zeichen in Gold,
# unten zu zwei Zungen ausgeschnitten.
const CLOTH_SHADER_CODE := "
shader_type spatial;
render_mode cull_disabled;
uniform vec4 tint : source_color = vec4(0.6, 0.05, 0.05, 1.0);
uniform vec4 sign_col : source_color = vec4(0.95, 0.90, 0.80, 1.0);
uniform sampler2D sign_tex : filter_linear, repeat_disable;
void vertex() {
	float k = UV.y;
	float w = sin(TIME * 1.7 + UV.y * 5.0 + UV.x * 2.0 + MODEL_MATRIX[3].x) * 0.10 * k;
	VERTEX.z += w;
	VERTEX.x += sin(TIME * 0.9 + MODEL_MATRIX[3].x) * 0.05 * k * k;
}
void fragment() {
	vec2 c = abs(UV - vec2(0.5, 0.0));
	if (UV.y > 0.86 + c.x * 0.28) { discard; }
	float fold = 0.72 + 0.28 * sin(UV.x * 19.0 + UV.y * 1.5);
	vec3 col = tint.rgb * fold;
	// Schriftzeichen in Tusche auf hellem Feld, dunkler Saum
	vec2 g = (UV - vec2(0.17, 0.10)) / vec2(0.66, 0.44);
	float field = step(0.0, g.x) * step(g.x, 1.0) * step(0.0, g.y) * step(g.y, 1.0);
	float ink = smoothstep(0.35, 0.75, texture(sign_tex, clamp(g, 0.0, 1.0)).a) * field;
	float hem = step(0.40, c.x) * step(c.x, 0.45);
	ALBEDO = mix(mix(col, sign_col.rgb * fold, ink), vec3(0.04, 0.02, 0.03), hem);
	ROUGHNESS = 0.95;
}
"

static func cloth_material(tint: Color, sign_ := 0, ink := Color(0.95, 0.90, 0.80)) -> ShaderMaterial:
	return material(CLOTH_SHADER_CODE, {"tint": tint, "sign_col": ink, "sign_tex": Kit3D.rune_texture(sign_)})

# Gemalte Fernkulisse: Farbleiter nach Helligkeit, dazu Unschärfe,
# damit die Pixelbilder hinter der scharfen Bühne fern wirken.
const SCENERY_SHADER_CODE := "
shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, cull_disabled;
uniform sampler2D picture : source_color, filter_linear, repeat_enable;
uniform vec4 c_dark : source_color;
uniform vec4 c_mid : source_color;
uniform vec4 c_light : source_color;
uniform float keep = 0.2;
uniform float blur = 1.0;
uniform vec4 window = vec4(0.0, 0.0, 1.0, 1.0);  // Bildausschnitt
void fragment() {
	vec2 uv = window.xy + UV * window.zw;
	vec2 px = blur / vec2(textureSize(picture, 0));
	vec4 t = texture(picture, uv) * 2.0;
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.785;
		t += texture(picture, uv + vec2(cos(a), sin(a)) * px * (i % 2 == 0 ? 1.0 : 0.5));
	}
	t /= 10.0;
	float l = dot(t.rgb, vec3(0.299, 0.587, 0.114));
	vec3 g = l < 0.4 ? mix(c_dark.rgb, c_mid.rgb, l * 2.5) : mix(c_mid.rgb, c_light.rgb, (l - 0.4) * 1.67);
	ALBEDO = mix(g, t.rgb, keep);
	ALPHA = t.a;
}
"

static func scenery_material(picture: Texture2D, dark: Color, mid: Color, light: Color,
		keep := 0.15, blur := 1.0) -> ShaderMaterial:
	return material(SCENERY_SHADER_CODE, {"picture": picture, "c_dark": dark, "c_mid": mid, "c_light": light, "keep": keep, "blur": blur})

# ---------- Oberfläche ----------

static var _ui_font: Font
static var _panel_tex := {}

## Pixelschrift für die ganze Oberfläche (DotGothic16, SIL OFL 1.1) — die
## klassische JRPG-Textschrift; lateinische Zeichen sind gleich breit, die
## Symbole der Spieltexte (Sterne, Rauten, Pfeile) bringt sie selbst mit.
## Was ihr fehlt, kommt weiter aus der Standardschrift der Engine.
static func ui_font() -> Font:
	if _ui_font == null:
		var p := "res://assets/fonts/DotGothic16.ttf"
		if ResourceLoader.exists(p):
			var f: FontFile = load(p)
			# Ligaturen aus: die Verbindung "fi" dieser Schrift liest sich wie ein
			# anderer Buchstabe ("fire" sah aus wie "Are").
			var ts := TextServerManager.get_primary_interface()
			if ts != null:
				f.opentype_feature_overrides = {
					ts.name_to_tag("liga"): 0, ts.name_to_tag("clig"): 0,
					ts.name_to_tag("dlig"): 0, ts.name_to_tag("calt"): 0}
			var fb: Font = ThemeDB.fallback_font
			if fb != null and fb != f:
				f.fallbacks = [fb]
			_ui_font = f
	return _ui_font

## Einmal beim Start: Schrift und Fensterrahmen als Standard für alle
## Bedienelemente setzen — die Oberfläche entsteht überall per Code, so greift
## es ohne Änderung an jeder einzelnen Stelle.
static func install_ui_theme() -> void:
	var th := ThemeDB.get_default_theme()
	var f := ui_font()
	if th == null:
		return
	if f != null:
		var old: Font = th.default_font
		if old != null and old != f and f is FontFile:
			(f as FontFile).fallbacks = [old]
		th.default_font = f
	th.set_stylebox("panel", "PanelContainer", panel_style())

## Fensterfläche: durchscheinender Schwarzlack, der nach unten dunkler wird,
## feine Goldlinie und Zinnober-Winkel in den Ecken. "alpha" steuert die
## Deckkraft des Feldes.
static func panel_style(alpha := 0.80, margin := 14) -> StyleBoxTexture:
	return _box_style("panel_%.2f" % alpha, margin, func(x: int, y: int, n: int) -> Color:
		var ex := mini(x, n - 1 - x)
		var ey := mini(y, n - 1 - y)
		var d := mini(ex, ey)
		var v := float(y) / (n - 1)
		var gold := Color(0.90, 0.74, 0.46)
		# Winkel: zwei Pixel stark, zehn lang, an der Spitze angefasst
		if ex + ey >= 2 and d < 2 and maxi(ex, ey) < 10:
			return Color(0.92, 0.26, 0.17, 0.95)
		if d < 2:
			return Color(0.02, 0.01, 0.03, alpha * 0.6) if d == 0 or ex + ey < 2 else Color(gold, 0.62 if y < n / 2 else 0.34)
		if d == 4 and maxi(ex, ey) < 9 and maxi(ex, ey) > 4:
			return Color(gold, 0.45)
		return Color(0.13, 0.12, 0.24, alpha).lerp(Color(0.025, 0.02, 0.055, minf(alpha + 0.08, 1.0)), v), Vector4(11, 11, 11, 11))

## Textband als Pinselstrich (Dialog, Kampfmeldungen): satter Ansatz, der
## nach rechts in einzelne Borstenspuren ausläuft.
static func ribbon_style(alpha := 0.82, margin := 14, to_left := false) -> StyleBoxTexture:
	return _box_style("ribbon_%.2f_%s" % [alpha, to_left], margin, func(x: int, y: int, n: int) -> Color:
		var u := float(n - 1 - x if to_left else x) / (n - 1)
		var v := float(y) / (n - 1)
		# Jede Zeile ist eine Borste: unterschiedlich lang, unterschiedlich satt
		var bristle := fposmod(sin(floorf(y * 0.8) * 12.9898) * 43758.5, 1.0)
		var rim := minf(v, 1.0 - v)
		var end := 0.80 + bristle * 0.20 - (0.24 if rim < 0.10 else 0.0)
		var fade := 1.0 - smoothstep(end - 0.16, end, u)
		if rim < 0.05:
			fade *= 0.35 + 0.65 * bristle
		var c := Color(0.13, 0.11, 0.22).lerp(Color(0.02, 0.015, 0.045), v)
		if y == n - 4 or y == n - 3:
			return Color(0.90, 0.27, 0.17, 0.80 * (1.0 - smoothstep(0.30, 0.86, u)))
		return Color(c, (alpha + 0.08) * fade), Vector4(2, 2, 2, 5))

static func _box_style(key: String, margin: int, paint: Callable, edge := Vector4(3, 3, 3, 3)) -> StyleBoxTexture:
	if not _panel_tex.has(key):
		var n := 64
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				img.set_pixel(x, y, paint.call(x, y, n))
		_panel_tex[key] = ImageTexture.create_from_image(img)
	var sb := StyleBoxTexture.new()
	sb.texture = _panel_tex[key]
	sb.texture_margin_left = edge.x
	sb.texture_margin_top = edge.y
	sb.texture_margin_right = edge.z
	sb.texture_margin_bottom = edge.w
	sb.set_content_margin_all(margin)
	return sb

# Blenden: 1 = Iris (Kreis schließt sich zur Mitte), 2 = Rautenraster, das
# diagonal über das Bild läuft. progress 0 = offen, 1 = ganz zu.
const WIPE_SHADER_CODE := "
shader_type canvas_item;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform int mode = 1;
uniform vec2 center = vec2(0.5, 0.5);

void fragment() {
	float a = 0.0;
	if (mode == 1) {
		vec2 d = (UV - center) * vec2(16.0 / 9.0, 1.0);
		// in groben Stufen, damit der Rand pixelig bleibt
		d = floor(d * 135.0) / 135.0;
		a = step((1.0 - progress) * 1.25, length(d));
	} else {
		vec2 grid = vec2(24.0, 13.5);
		vec2 cell = floor(UV * grid);
		vec2 f = fract(UV * grid) - 0.5;
		float delay = (cell.x + cell.y) / (grid.x + grid.y) * 0.6;
		float local = clamp((progress - delay) / 0.4, 0.0, 1.0);
		a = step(abs(f.x) + abs(f.y), local * 1.02);
	}
	COLOR = vec4(0.0, 0.0, 0.0, a);
}
"

static func wipe_material(mode: int) -> ShaderMaterial:
	return material(WIPE_SHADER_CODE, {"mode": mode, "progress": 0.0})
