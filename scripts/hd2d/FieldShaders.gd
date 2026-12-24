class_name FieldShaders
extends RefCounted
## Shader der begehbaren 3D-Welt (Land3D, Figure3D).
##
## "hero" ist die Lage der Heldin: alles, was zwischen ihr und der Kamera
## steht, löst sich um sie herum in ein feines Raster auf (veil), damit die
## Gruppe nie hinter Bäumen oder Mauern verschwindet.

const VEIL := "
uniform vec3 hero = vec3(0.0, -99.0, 0.0);
uniform float veil_reach = 1.5;
bool veil(vec3 w, vec3 eye, vec2 frag) {
	vec3 to = hero - eye;
	vec3 d = w - eye;
	float t = dot(d, to) / dot(to, to);
	if (t > 0.975) { return false; }
	float r = length(d - to * t);
	float hide = 0.86 * smoothstep(veil_reach, veil_reach * 0.45, r) * smoothstep(0.975, 0.94, t);
	float dither = fract(52.9829189 * fract(dot(floor(frag * 0.5), vec2(0.06711056, 0.00583715))));
	return dither < hide;
}
"

## Schneedecke für die Winterszenen (Land3D.winter): alles, was nach oben zeigt,
## wird weiß.
const SNOW := "
uniform float snow = 0.0;
vec3 snowed(vec3 c, float up, float fray) {
	return mix(c, vec3(0.34, 0.42, 0.62) * (0.84 + 0.16 * fray), snow * smoothstep(0.30, 0.62, up + fray * 0.22));
}
"

const CLOUDS := "
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float cloud = 0.0;
float cloud_shade(vec2 p) {
	float n = texture(noise_tex, p * 0.021 + vec2(TIME * 0.0045, TIME * 0.0022)).r;
	return 1.0 - cloud * smoothstep(0.50, 0.66, n);
}
"

## Gelände: Wiese, Weg, Fels und Ufer nach der Geländekarte "splat"
## (r Weg, g Wasser, b Fels, a verseucht), Ränder vom Rauschen ausgefranst.
const TERRAIN := "
shader_type spatial;
uniform sampler2D splat : filter_linear, repeat_disable;
uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_n : filter_linear_mipmap, repeat_enable;
uniform vec4 area;
uniform vec4 grass_tint : source_color = vec4(1.0);
uniform vec4 dirt_tint : source_color = vec4(1.0);
uniform vec4 rock_tint : source_color = vec4(1.0);
varying vec3 wp;
varying vec3 wn;
" + CLOUDS + SNOW + "
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
}
void fragment() {
	vec4 s = texture(splat, (wp.xz - area.xy) / area.zw);
	float n1 = texture(noise_tex, wp.xz * 0.23).r - 0.5;
	float n2 = texture(noise_tex, wp.xz * 0.045 + 0.37).r;
	float n3 = texture(noise_tex, wp.xz * 0.9).r - 0.5;
	float fray = n1 * 0.55 + n3 * 0.35;
	vec3 n = normalize(wn);
	float steep = smoothstep(0.90, 0.72, n.y + fray * 0.12);

	vec3 grass = texture(grass_tex, wp.xz / 3.2).rgb * grass_tint.rgb;
	grass *= mix(vec3(0.72, 0.80, 0.74), vec3(1.22, 1.14, 0.86), smoothstep(0.30, 0.70, n2));
	vec3 dirt = texture(dirt_tex, wp.xz / 3.0).rgb * dirt_tint.rgb;
	vec2 side = abs(n.x) > abs(n.z) ? vec2(wp.z, -wp.y) : vec2(wp.x, -wp.y);
	vec2 ruv = (n.y > 0.72 ? wp.xz : side) / 3.6;
	vec3 rock = texture(rock_tex, ruv).rgb * rock_tint.rgb;

	float path = smoothstep(0.40, 0.56, s.r + fray * 0.42);
	float shore = smoothstep(0.16, 0.34, s.g + fray * 0.22);
	float stone = max(steep, smoothstep(0.52, 0.70, s.b + fray * 0.5));
	stone *= 1.0 - 0.75 * smoothstep(0.86, 0.96, n.y) * smoothstep(0.42, 0.60, n2 + n1 * 0.4);
	vec3 col = mix(grass, dirt, max(path, shore));
	col = mix(col, rock, stone);
	col = mix(col, dirt * vec3(0.55, 0.58, 0.40), smoothstep(0.35, 0.75, s.a + fray * 0.6) * 0.8);
	col *= 1.0 - 0.50 * smoothstep(0.32, 0.62, s.g);                 // nasser Ufersaum
	col *= 1.0 - 0.30 * smoothstep(0.30, 0.44, s.r + fray * 0.42) * (1.0 - path); // Wegkante
	col = snowed(col, n.y - path * 0.28, n1 + n2);
	ALBEDO = col * cloud_shade(wp.xz);

	vec3 dn = texture(dirt_n, wp.xz / 3.0).rgb * 2.0 - 1.0;
	vec3 rn = texture(rock_n, ruv).rgb * 2.0 - 1.0;
	vec2 bump = mix(dn.xy * mix(0.35, 0.9, path), rn.xy * 1.1, stone);
	vec3 bent = n.y > 0.72 ? vec3(bump.x, 0.0, -bump.y)
		: (abs(n.x) > abs(n.z) ? vec3(0.0, bump.y, bump.x) : vec3(bump.x, bump.y, 0.0));
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + bent), 0.0)).xyz);
	ROUGHNESS = mix(0.95, 0.45, smoothstep(0.34, 0.50, s.g));
	SPECULAR = 0.25;
}
"

## Mauern, Dächer, Böden: Oberfläche mit Normalenkarte, dazu der Schleier.
const SOLID := "
shader_type spatial;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float rough = 0.95;
uniform float metal = 0.0;
varying vec3 wp;
varying float rise;
" + VEIL + SNOW + "
void vertex() {
	rise = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	if (!IN_SHADOW_PASS && veil(wp, CAMERA_POSITION_WORLD, FRAGCOORD.xy)) { discard; }
	ALBEDO = snowed(texture(tex, UV).rgb * tint.rgb * COLOR.rgb, rise, 0.5);
	NORMAL_MAP = texture(tex_n, UV).rgb;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.35;
}
"

## Dieselbe Fläche als Instanzen (Baumstämme) braucht nichts Eigenes; Laub:
## Blattkarten mit Wind, nach außen gebogenen Normalen und Durchlicht.
const FOLIAGE := "
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float wind = 1.0;
uniform float glow = 0.0;   // Leuchtlaub der alten Linde
varying vec3 wp;
varying vec3 out_n;
" + VEIL + SNOW + "
void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float h = max(VERTEX.y, 0.0);
	float gust = 0.6 + 0.4 * sin(TIME * 0.45 + root.x * 0.22 - root.z * 0.15);
	float sway = sin(TIME * 1.15 + root.x * 0.7 + root.z * 0.5) * 0.028 * h * gust;
	float flutter = sin(TIME * 4.2 + VERTEX.x * 5.0 + VERTEX.y * 6.0 + root.x) * 0.020 * gust;
	VERTEX.x += (sway + flutter) * wind;
	VERTEX.y += flutter * 0.6 * wind;
	out_n = (MODEL_NORMAL_MATRIX * NORMAL);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec4 t = texture(tex, UV);
	if (t.a < 0.45) { discard; }
	if (!IN_SHADOW_PASS && veil(wp, CAMERA_POSITION_WORLD, FRAGCOORD.xy)) { discard; }
	ALBEDO = snowed(t.rgb * COLOR.rgb, normalize(out_n).y + 0.16, t.g);
	NORMAL = normalize((VIEW_MATRIX * vec4(out_n, 0.0)).xyz);
	BACKLIGHT = t.rgb * COLOR.rgb * 0.55;
	EMISSION = t.rgb * COLOR.rgb * glow * (0.75 + 0.25 * sin(TIME * 0.9 + wp.x));
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
}
"

## Halme und Blumen: wehen im Wind und weichen der Heldin aus.
const GRASS := "
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 hero = vec3(0.0, -99.0, 0.0);
varying float tip;
varying vec3 wp;
" + CLOUDS + "
void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	tip = 1.0 - UV.y;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = sin(TIME * 1.6 - root.x * 0.55 - root.z * 0.3) + 0.5 * sin(TIME * 3.7 + root.x * 2.1);
	w.x += gust * 0.05 * tip;
	vec2 away = root.xz - hero.xz;
	float near = smoothstep(0.75, 0.1, length(away));
	w.xz += normalize(away + 0.001) * near * 0.26 * tip;
	w.y -= near * 0.10 * tip;
	wp = root;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	NORMAL = normalize((inverse(MODEL_MATRIX) * vec4(0.0, 1.0, 0.25, 0.0)).xyz);
}
void fragment() {
	vec4 t = texture(tex, UV);
	if (t.a < 0.4) { discard; }
	ALBEDO = t.rgb * COLOR.rgb * mix(0.55, 1.15, tip) * cloud_shade(wp.xz);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.25, 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
"

## Figuren: Bild auf einer stehenden Karte. Das Licht zählt ohne
## Einfallswinkel, sonst wäre eine Figur mit der Lampe im Rücken schwarz.
const FIGURE := "
shader_type spatial;
render_mode cull_disabled, shadows_disabled, specular_disabled, depth_prepass_alpha;
uniform sampler2D tex : source_color, filter_linear, repeat_disable;
uniform vec4 region = vec4(0.0, 0.0, 1.0, 1.0);
uniform float flip = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float gain = 1.0;
uniform vec4 ghost : source_color = vec4(0.0);   // Geist: Farbe und Deckkraft des Leuchtens
uniform float fade = 1.0;
void fragment() {
	vec2 uv = UV;
	if (flip > 0.5) { uv.x = 1.0 - uv.x; }
	vec4 t = texture(tex, region.xy + uv * region.zw);
	// Umriss auf rund einen Bildpunkt schärfen: glatt, aber nicht verwaschen
	float edge = clamp((t.a - 0.5) / max(fwidth(t.a), 0.001) + 0.5, 0.0, 1.0);
	if (edge < 0.02) { discard; }
	ALPHA = edge;
	if (fade < 1.0 && fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy * 0.5), vec2(0.06711056, 0.00583715)))) > fade) { discard; }
	EMISSION = (ghost.rgb * 0.45 + t.rgb * ghost.rgb) * ghost.a;
	ALBEDO = t.rgb * tint.rgb * (1.0 - ghost.a * 0.7);
}
void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * gain * 0.17;
}
"

static var _noise: Texture2D
## Kachelbares Rauschen für Geländeränder und Wolkenschatten.
static func noise() -> Texture2D:
	if _noise == null:
		var n := FastNoiseLite.new()
		n.frequency = 0.03
		n.fractal_octaves = 4
		var img := n.get_seamless_image(256, 256)
		img.generate_mipmaps()
		_noise = ImageTexture.create_from_image(img)
	return _noise
