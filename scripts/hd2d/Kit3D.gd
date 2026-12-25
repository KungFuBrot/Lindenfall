class_name Kit3D
extends RefCounted
## Baukasten der HD-2D-Kulissen: Materialien aus den gebackenen Oberflächen
## (assets/hd2d, siehe tools/bake_textures.mjs), ein Sammler für Bauteile und
## die Lichter. Alles wird per Code gebaut, es gibt keine Modelle.

const DIR := "res://assets/hd2d/"
## Kantenlänge einer Texturkachel in Welteinheiten (eine Figur ist rund 1,7 hoch).
const SPAN := {"grass": 3.2, "dirt": 3.0, "rock": 3.6, "flagstone": 4.0, "brick": 2.6,
	"redbrick": 1.9, "plate": 3.4, "wood": 2.2, "slate": 2.0, "kawara": 1.6, "marble": 4.4,
	"plaster": 3.0, "bark": 1.2, "ash": 4.0}
const ROUGH := {"plate": 0.52, "marble": 0.28, "slate": 0.75, "kawara": 0.55, "flagstone": 0.82}

static var _mats := {}

## Sparstufen für schwache Grafikeinheiten, von voll bis sparsam: "scale" Auflösung
## der 3D-Welt gegenüber dem Bild, "height" höchstens so viele Bildzeilen für alles
## (nur im Web, 0 = so viele wie der Bildschirm hat), Schlagschatten, Glühen.
const LEVELS := [
	{"scale": 1.0, "height": 0, "shadow": true, "glow": true},
	{"scale": 0.75, "height": 0, "shadow": true, "glow": true},
	{"scale": 0.75, "height": 900, "shadow": false, "glow": true},
	{"scale": 0.65, "height": 810, "shadow": false, "glow": true},
	{"scale": 0.65, "height": 675, "shadow": false, "glow": false},
	{"scale": 0.70, "height": 540, "shadow": false, "glow": false},
]
static var thrift := 0   # laufende Stufe

## Browser und Handys regeln das Bild selbst herunter, wenn es ruckelt (Main._process).
static func adaptive() -> bool:
	return OS.has_feature("web") or OS.has_feature("mobile")

## Als App lässt sich die Zeichenfläche nicht begrenzen. Dort rechnet nur die Kulisse
## so grob, als hätte das Bild "height" Zeilen; Figuren im Kampf und Schrift bleiben scharf.
static func coarser(scale: float, height: int, rows: int) -> float:
	return scale if height == 0 else scale * minf(1.0, float(height) / rows)

static func save_power(tree: SceneTree, level: int) -> void:
	thrift = level
	var scale: float = LEVELS[level]["scale"]
	if OS.has_feature("mobile"):
		scale = coarser(scale, LEVELS[level]["height"], tree.root.size.y)
	tree.root.scaling_3d_scale = scale
	for l: DirectionalLight3D in tree.get_nodes_in_group("sun"):
		_moonlight(l)
	for e: WorldEnvironment in tree.get_nodes_in_group("air"):
		e.environment.glow_enabled = LEVELS[level]["glow"]
	if OS.has_feature("web"):
		_limit_canvas(LEVELS[level]["height"])

## Die Engine richtet die Zeichenfläche nach window.devicePixelRatio. Wir geben
## einen kleineren Wert zurück, wenn das Bild mehr Zeilen hätte als erlaubt; der
## Browser vergrößert es dann weich auf das Fenster.
static func _limit_canvas(height: int) -> void:
	JavaScriptBridge.eval("""(() => {
		if (window.lindenfallRatio === undefined) {
			const own = Object.getOwnPropertyDescriptor(window, 'devicePixelRatio');
			window.lindenfallRatio = () => own && own.get ? own.get.call(window) : 1;
			Object.defineProperty(window, 'devicePixelRatio', { configurable: true, get() {
				const r = window.lindenfallRatio(), max = window.lindenfallHeight;
				return max && window.innerHeight * r > max ? max / window.innerHeight : r; } });
		}
		window.lindenfallHeight = %d;
	})()""" % height, true)

static func tex(name: String) -> Texture2D:
	return load(DIR + name + ".png")

## Oberfläche mit Normalenkarte. "tint" färbt, "opts" überschreibt Eigenschaften.
static func surface(name: String, tint := Color.WHITE, opts := {}) -> StandardMaterial3D:
	var key := "%s_%s_%s" % [name, tint.to_html(), str(opts)]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex(name)
		m.albedo_color = tint
		m.normal_enabled = true
		m.normal_texture = tex(name + "_n")
		m.roughness = ROUGH.get(name, 0.95)
		m.metallic_specular = 0.35
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.set_meta("span", float(SPAN.get(name, 2.0)))
		for k: String in opts:
			m.set(k, opts[k])
		_mats[key] = m
		if tint != Color.WHITE:
			share_ink(m, surface(name, Color.WHITE, opts), tint)
		else:
			m.vertex_color_use_as_albedo = true
			m.vertex_color_is_srgb = true
	return _mats[key]

## Gleiche Oberflächen in verschiedenen Tönen: der Builder sammelt sie unter dem
## gemeinsamen Material "base" und schreibt den Ton ("ink") in die Eckpunkte.
## Jede Fläche mit eigenem Material kostet im Web spürbar Zeit.
static func share_ink(m: Material, base: Material, ink: Color) -> void:
	if maxf(ink.r, maxf(ink.g, ink.b)) > 1.0:
		return   # Eckpunktfarben enden bei 1, hellere Töne behalten ihr Material
	m.set_meta("base", base)
	m.set_meta("ink", ink)

## Einfarbiges Material; glow > 0 leuchtet von selbst.
static func plain(color: Color, glow := 0.0, rough := 0.7, metal := 0.0) -> StandardMaterial3D:
	var key := "plain_%s_%.2f_%.2f_%.2f" % [color.to_html(), glow, rough, metal]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = rough
		m.metallic = metal
		if glow > 0.0:
			m.emission_enabled = true
			m.emission = color
			m.emission_energy_multiplier = glow
		_mats[key] = m
		if color == Color.WHITE:
			m.vertex_color_use_as_albedo = true
			m.vertex_color_is_srgb = true
		elif glow <= 0.0:
			share_ink(m, plain(Color.WHITE, 0.0, rough, metal), color)
	return _mats[key]

## Leuchtendes Papier und Glas: alle Farben teilen sich EIN unbeleuchtetes
## Material, die Farbe steht in den Eckpunkten (siehe share_ink).
static func ember(color: Color) -> StandardMaterial3D:
	var key := "ember_" + color.to_html()
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.9, 1.9, 1.9) if color == Color.WHITE else color
		_mats[key] = m
		if color == Color.WHITE:
			m.vertex_color_use_as_albedo = true
			m.vertex_color_is_srgb = true
		else:
			share_ink(m, ember(Color.WHITE), color)
	return _mats[key]

## Freigestelltes Bild als stehende Karte (Kulissenbild, Requisite, Dunst).
static func picture(texture: Texture2D, tint := Color.WHITE, additive := false,
		pixelig := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = texture
	m.albedo_color = tint
	m.disable_receive_shadows = true
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.disable_fog = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST if pixelig \
		else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return m

static func quad(parent: Node3D, pos: Vector3, size: Vector2, mat: Material) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

## ---------- Licht ----------

static func lamp(parent: Node3D, pos: Vector3, color: Color, reach: float, energy: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.omni_range = reach
	l.light_energy = energy
	l.omni_attenuation = 1.3
	l.light_specular = 0.6
	parent.add_child(l)
	return l

## Licht mit Schatten zeichnet der Renderer in einem eigenen Durchgang und damit
## heller; ohne Schatten gleicht der Faktor (nachgemessen) das wieder aus.
static func _moonlight(l: DirectionalLight3D) -> void:
	var shadow: bool = LEVELS[thrift]["shadow"]
	l.shadow_enabled = shadow
	l.light_energy = float(l.get_meta("energy")) * (1.0 if shadow else 2.4)

static func sun(parent: Node3D, dir_deg: Vector3, color: Color, energy: float, reach := 40.0) -> DirectionalLight3D:
	var l := DirectionalLight3D.new()
	l.rotation_degrees = dir_deg
	l.light_color = color
	l.light_energy = energy
	l.set_meta("energy", energy)
	l.add_to_group("sun")
	_moonlight(l)
	l.shadow_blur = 1.6
	l.shadow_bias = 0.05
	l.shadow_normal_bias = 1.2
	l.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	l.directional_shadow_max_distance = reach
	parent.add_child(l)
	return l

## Unruhiges Flackern. Erst aufrufen, wenn das Licht im Baum hängt.
static func flicker(l: Light3D) -> void:
	var e := l.light_energy
	var tw := l.create_tween().set_loops()
	for k in [0.80, 1.12, 0.92, 1.05]:
		tw.tween_property(l, "light_energy", e * k, randf_range(0.07, 0.16))

static func pulse(l: Light3D, period := 2.0) -> void:
	var e := l.light_energy
	var tw := l.create_tween().set_loops()
	for k in [1.25, 0.8]:
		tw.tween_property(l, "light_energy", e * k, period * 0.5) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

## Weicher Lichthof um eine Lampe (ersetzt Überstrahlen, kostet fast nichts).
static func halo(parent: Node3D, pos: Vector3, color: Color, size: float) -> MeshInstance3D:
	var m := picture(Fx.light_texture(), color, true)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.no_depth_test = false
	return quad(parent, pos, Vector2(size, size), m)

## Viele ruhige Lichthöfe in einem Zug; spots: [Ort, Farbe, Größe].
static func halos(parent: Node3D, spots: Array) -> void:
	if spots.is_empty():
		return
	var m := picture(Fx.light_texture(), Color.WHITE, true)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	var q := QuadMesh.new()
	q.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = q
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * float(spots[i][2])), spots[i][0]))
		mm.set_instance_color(i, spots[i][1])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

## Offenes Feuer: züngelnde Flammen, Funken, Lichthof und flackerndes Licht.
static func fire(parent: Node3D, pos: Vector3, color: Color, size := 1.0, reach := 7.0, energy := 2.4) -> void:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = 12
	p.lifetime = 0.65
	p.preprocess = 0.65
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.10 * size
	p.direction = Vector3.UP
	p.spread = 9.0
	p.gravity = Vector3(0, 1.6, 0)
	p.initial_velocity_min = 0.5 * size
	p.initial_velocity_max = 1.1 * size
	p.scale_amount_min = 0.55 * size
	p.scale_amount_max = 1.0 * size
	p.scale_amount_curve = fade_curve()
	p.color = Color(color, 0.8)
	p.mesh = particle_quad(SpriteFactory.particle("flame_02"), true)
	parent.add_child(p)
	var s := CPUParticles3D.new()
	s.position = pos
	s.amount = 8
	s.lifetime = 1.8
	s.preprocess = 1.8
	s.direction = Vector3.UP
	s.spread = 22.0
	s.gravity = Vector3(0.2, 0.5, 0)
	s.initial_velocity_min = 0.6
	s.initial_velocity_max = 1.4
	s.scale_amount_min = 0.03
	s.scale_amount_max = 0.06
	s.color = color.lightened(0.3)
	s.mesh = particle_quad(Fx.light_texture(), true)
	parent.add_child(s)
	halo(parent, pos + Vector3(0, 0.25 * size, 0), Color(color, 0.42), 2.6 * size)
	flicker(lamp(parent, pos + Vector3(0, 0.35 * size, 0.3), color, reach, energy))

## Treibende Körnchen (Staub, Asche, Glühwürmchen) in einem Quader.
static func motes(parent: Node3D, pos: Vector3, extents: Vector3, color: Color,
		count: int, size: float, drift: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = count
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.direction = drift.normalized()
	p.spread = 50.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = drift.length() * 0.5
	p.initial_velocity_max = drift.length() * 1.4
	p.scale_amount_min = size * 0.5
	p.scale_amount_max = size
	p.color = color
	p.color_ramp = fade_ramp()
	p.mesh = particle_quad(Fx.light_texture(), true)
	parent.add_child(p)
	return p

## Rauchsäule bzw. Dampf.
static func smoke(parent: Node3D, pos: Vector3, color: Color, size := 1.0, count := 12) -> void:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = count
	p.lifetime = 4.0
	p.preprocess = 4.0
	p.direction = Vector3(0.15, 1, 0)
	p.spread = 8.0
	p.gravity = Vector3(0.12, 0.05, 0)
	p.initial_velocity_min = 0.45 * size
	p.initial_velocity_max = 0.8 * size
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.scale_amount_min = 0.9 * size
	p.scale_amount_max = 1.7 * size
	p.scale_amount_curve = _grow_curve()
	p.color = color
	p.color_ramp = fade_ramp()
	p.mesh = particle_quad(SpriteFactory.particle("smoke_07"), false)
	parent.add_child(p)

## Lichtschacht: schräg stehende, additive Bahn mit weichen Rändern.
static func shaft(parent: Node3D, top: Vector3, length: float, width: float, color: Color, lean_deg: float) -> void:
	var q := quad(parent, top, Vector2(width, length), picture(_shaft_texture(), color, true))
	q.rotation_degrees.z = lean_deg
	q.position = top - q.basis.y * length * 0.5
	var tw := q.create_tween().set_loops()
	tw.tween_property(q, "transparency", 0.45, randf_range(2.4, 3.8)).set_trans(Tween.TRANS_SINE)
	tw.tween_property(q, "transparency", 0.0, randf_range(2.4, 3.8)).set_trans(Tween.TRANS_SINE)

static var _rune_tex := {}
## Eines von acht Runenzeichen, weiß mit weichem Schein.
static func rune_texture(kind: int) -> Texture2D:
	kind = kind % 8
	if not _rune_tex.has(kind):
		# Schriftzeichen aus Strichen auf einem 5x7-Gitter:
		# Feuer, Wasser, Baum, Mond, Berg, Erde, Himmel, Tor
		var strokes: Array = [
			[[2, 0, 2, 3], [2, 3, 0, 6], [2, 3, 4, 6], [0.2, 1.6, 0.7, 2.9], [3.9, 1.4, 3.1, 2.8]],
			[[2, 0, 2, 6], [2, 6, 1.3, 5.5], [0, 1.8, 1.4, 1.8], [1.4, 1.8, 0, 5], [4, 1.2, 2.3, 2.6], [2.3, 2.4, 4, 5.4]],
			[[2, 0, 2, 6], [0, 1.7, 4, 1.7], [2, 2, 0, 5], [2, 2, 4, 5]],
			[[0.9, 0, 3.4, 0], [3.4, 0, 3.4, 6], [0.9, 0, 0.8, 4], [0.8, 4, 0.1, 6], [0.9, 1.9, 3.4, 1.9], [0.9, 3.8, 3.4, 3.8]],
			[[2, 0.4, 2, 5.6], [0, 2.6, 0, 5.6], [4, 2.6, 4, 5.6], [0, 5.6, 4, 5.6]],
			[[2, 0.4, 2, 5.7], [0.7, 2.6, 3.3, 2.6], [0, 5.7, 4, 5.7]],
			[[0.6, 0.5, 3.4, 0.5], [0, 2.6, 4, 2.6], [2, 0.5, 2, 2.8], [2, 2.8, 0, 6], [2, 2.8, 4, 6]],
			[[0, 0, 0, 6], [4, 0, 4, 6], [0, 0, 1.6, 0], [1.6, 0, 1.6, 2.6], [0, 1.3, 1.6, 1.3], [0, 2.6, 1.6, 2.6], [2.4, 0, 4, 0], [2.4, 0, 2.4, 2.6], [2.4, 1.3, 4, 1.3], [2.4, 2.6, 4, 2.6]],
		][kind]
		var img := Image.create(24, 32, false, Image.FORMAT_RGBA8)
		for y in 32:
			for x in 24:
				var q := Vector2(x, y)
				var d := 99.0
				for l: Array in strokes:
					var a := Vector2(l[0] * 3.6 + 4.8, l[1] * 3.6 + 5.0)
					var b := Vector2(l[2] * 3.6 + 4.8, l[3] * 3.6 + 5.0)
					d = minf(d, q.distance_to(Geometry2D.get_closest_point_to_segment(q, a, b)))
				img.set_pixel(x, y, Color(1, 1, 1, clampf(1.6 - d, 0.0, 1.0) + 0.45 * exp(-d * 0.55)))
		_rune_tex[kind] = ImageTexture.create_from_image(img)
	return _rune_tex[kind]

static var _seal_tex: Texture2D
## Zeichnung des Bannkreises: Doppelring außen, Ring innen, Siebenstern, Striche.
static func seal_texture() -> Texture2D:
	if _seal_tex != null:
		return _seal_tex
	const N := 256
	var star: Array = []
	for k in 7:
		star.append(Vector2.from_angle(TAU * k * 3.0 / 7.0) * 0.28)
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var p := Vector2(x + 0.5, y + 0.5) / N - Vector2(0.5, 0.5)
			var r := p.length()
			var d := minf(absf(r - 0.47), minf(absf(r - 0.28), absf(r - 0.445) * 1.5))
			if r < 0.29:
				for k in 7:
					d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, star[k], star[(k + 1) % 7])))
			elif r > 0.445 and r < 0.47:
				var a := fposmod(p.angle(), TAU / 48.0) - TAU / 96.0
				d = minf(d, absf(a) * r)
			var v := clampf(1.5 - d * N, 0.0, 1.0) + 0.30 * exp(-d * 60.0)
			img.set_pixel(x, y, Color(1, 1, 1, minf(v, 1.0)))
	img.generate_mipmaps()
	_seal_tex = ImageTexture.create_from_image(img)
	return _seal_tex

## Bannkreis am Boden: drehender Lichtring mit Runen. Liefert den Ring.
static func seal(parent: Node3D, at_: Vector3, size: float, color: Color, count := 8, spin := 40.0) -> MeshInstance3D:
	var ring := quad(parent, at_ + Vector3(0, 0.045, 0), Vector2(size, size), picture(seal_texture(), Color(color, color.a * 0.75), true))
	ring.rotation.x = -PI * 0.5
	ring.create_tween().set_loops().tween_property(ring, "rotation:y", TAU * signf(spin), absf(spin)).from(0.0)
	var signs := []
	for k in count:
		var a := TAU * k / count
		signs.append([at_ + Vector3(cos(a) * size * 0.37, 0.05, sin(a) * size * 0.37), size * 0.10, k, color, true])
	Cards.runes(parent, signs)
	return ring

static func environment(parent: Node3D, sky: Color, ambient: Color, ambient_energy: float,
		fog: Color, fog_density: float) -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = ambient
	env.ambient_light_energy = ambient_energy
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.6
	if fog_density > 0.0:
		env.fog_enabled = true
		env.fog_light_color = fog
		env.fog_density = fog_density
		env.fog_sky_affect = 0.0
	env.glow_enabled = LEVELS[thrift]["glow"]
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_intensity = 0.7
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 0.9
	var we := WorldEnvironment.new()
	we.environment = env
	we.add_to_group("air")
	parent.add_child(we)
	return env

static var _quads := {}
static func particle_quad(texture: Texture2D, additive: bool) -> QuadMesh:
	var key := "%d_%s" % [texture.get_instance_id(), additive]
	if not _quads.has(key):
		var m := picture(texture, Color.WHITE, additive)
		m.vertex_color_use_as_albedo = true
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		var q := QuadMesh.new()
		q.material = m
		_quads[key] = q
	return _quads[key]

static func fade_curve() -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0, 0.5)); c.add_point(Vector2(0.25, 1.0)); c.add_point(Vector2(1, 0.0))
	return c

static func _grow_curve() -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0, 0.35)); c.add_point(Vector2(1, 1.0))
	return c

static func fade_ramp() -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.7, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	return g

static var _shaft_tex: ImageTexture
static func _shaft_texture() -> Texture2D:
	if _shaft_tex == null:
		var img := Image.create(32, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 32:
				var a := pow(sin(PI * (x + 0.5) / 32.0), 2.0) * (1.0 - y / 63.0)
				img.set_pixel(x, y, Color(1, 1, 1, a))
		_shaft_tex = ImageTexture.create_from_image(img)
	return _shaft_tex

## Sammelt Bauteile je Material und macht daraus EIN Netz mit wenigen
## Zeichenaufrufen. Die Texturlage folgt den Weltmaßen (Kit3D.SPAN), Steine
## bleiben also überall gleich groß.
class Builder:
	var share := true      # aus, wenn die Eckpunktfarbe schon etwas anderes trägt
	var _tools := {}

	func _st(mat: Material) -> SurfaceTool:
		var key: Material = mat.get_meta("base", mat) if share else mat
		if not _tools.has(key):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			_tools[key] = st
		if share:
			(_tools[key] as SurfaceTool).set_color(mat.get_meta("ink", Color.WHITE))
		return _tools[key]

	func _span(mat: Material) -> float:
		return float(mat.get_meta("span", 2.0))

	## Viereck a-b-c-d (gegen den Uhrzeigersinn von außen gesehen).
	func face(mat: Material, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv0 := Vector2.ZERO) -> void:
		var st := _st(mat)
		var s := _span(mat)
		var n := (b - a).cross(d - a).normalized()
		var w := a.distance_to(b) / s
		var h := a.distance_to(d) / s
		var ps := [a, b, c, d]
		var uv := [uv0 + Vector2(0, h), uv0 + Vector2(w, h), uv0 + Vector2(w, 0), uv0]
		for i in [0, 2, 1, 0, 3, 2]:
			st.set_normal(n)
			st.set_uv(uv[i])
			st.add_vertex(ps[i])

	## Viereck mit eigenen Texturkoordinaten (gleiche Ecken wie face).
	func quad(mat: Material, p: Array, uv: Array) -> void:
		var st := _st(mat)
		var n: Vector3 = (p[1] - p[0]).cross(p[3] - p[0])
		if n.length_squared() < 1e-9:
			n = (p[2] - p[1]).cross(p[3] - p[1])
		n = n.normalized()
		for i in [0, 2, 1, 0, 3, 2]:
			st.set_normal(n)
			st.set_uv(uv[i])
			st.add_vertex(p[i])

	## Quader um "at"; basis dreht ihn um seine Mitte.
	func box(mat: Material, at: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
		var h := size * 0.5
		var c := []
		for i in 8:
			c.append(at + basis * Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z))
		var uv := Vector2(at.x + at.z * 0.7 - h.x, -at.y - h.y) / _span(mat)
		face(mat, c[4], c[5], c[7], c[6], uv)  # vorn (+z)
		face(mat, c[1], c[0], c[2], c[3], uv)  # hinten
		face(mat, c[5], c[1], c[3], c[7], uv)  # rechts
		face(mat, c[0], c[4], c[6], c[2], uv)  # links
		face(mat, c[6], c[7], c[3], c[2], Vector2(at.x - h.x, at.z - h.z) / _span(mat))  # oben
		face(mat, c[0], c[1], c[5], c[4], uv)  # unten

	## Balken zwischen zwei Punkten.
	func beam(mat: Material, a: Vector3, b: Vector3, thick: float) -> void:
		var d := b - a
		var up := Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT
		box(mat, (a + b) * 0.5, Vector3(thick, thick, d.length()), Basis.looking_at(d, up))

	## Drehkörper: Profil aus (Radius, Höhe) von unten nach oben.
	func lathe(mat: Material, at: Vector3, profile: Array, seg := 20, basis := Basis.IDENTITY) -> void:
		var st := _st(mat)
		var s := _span(mat)
		for k in profile.size() - 1:
			var p: Vector2 = profile[k]
			var q: Vector2 = profile[k + 1]
			var slope := Vector2(q.y - p.y, p.x - q.x).normalized()
			for i in seg:
				var a0 := TAU * i / seg
				var a1 := TAU * (i + 1) / seg
				var rad := maxf(p.x, q.x)
				var v := []
				for e in [[a0, p], [a1, p], [a1, q], [a0, q]]:
					var dir := Vector3(sin(e[0]), 0, cos(e[0]))
					v.append([at + basis * (dir * e[1].x + Vector3.UP * e[1].y),
						(basis * (dir * slope.x + Vector3.UP * slope.y)).normalized(),
						Vector2(e[0] * rad / s, -e[1].y / s)])
				for j in [0, 2, 1, 0, 3, 2]:
					st.set_normal(v[j][1])
					st.set_uv(v[j][2])
					st.add_vertex(v[j][0])

	func cyl(mat: Material, at: Vector3, r: float, h: float, seg := 20, basis := Basis.IDENTITY) -> void:
		lathe(mat, at, [Vector2(0, 0), Vector2(r, 0), Vector2(r, h), Vector2(0, h)], seg, basis)

	## Rohr entlang der x-Achse bzw. in beliebiger Richtung.
	func pipe(mat: Material, a: Vector3, b: Vector3, r: float) -> void:
		var d := (b - a).normalized()
		var side := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
		var bs := Basis(side, d, side.cross(d)).orthonormalized()
		if bs.determinant() < 0.0:
			bs.x = -bs.x
		cyl(mat, a, r, a.distance_to(b), 14, bs)

	## Felsbrocken: verbeulte Kugel, unten abgeflacht.
	func boulder(mat: Material, at: Vector3, size: Vector3, seed_: int, seg := 9) -> void:
		var st := _st(mat)
		var s := _span(mat)
		var nz := FastNoiseLite.new()
		nz.seed = seed_
		nz.frequency = 0.9
		var pt := func(i: int, j: int) -> Vector3:
			var th := PI * j / seg
			var ph := TAU * (i % (seg * 2)) / (seg * 2)
			var d := Vector3(sin(th) * sin(ph), cos(th), sin(th) * cos(ph))
			var r := 1.0 + nz.get_noise_3dv(d * 1.6) * 0.75 + nz.get_noise_3dv(d * 4.5) * 0.22
			return at + d * r * size * 0.5
		for j in seg:
			for i in seg * 2:
				var a: Vector3 = pt.call(i, j + 1)
				var b: Vector3 = pt.call(i + 1, j + 1)
				var c: Vector3 = pt.call(i + 1, j)
				var e: Vector3 = pt.call(i, j)
				for tri in [[a, c, b], [a, e, c]]:
					var n: Vector3 = (tri[1] - tri[0]).cross(tri[2] - tri[0])
					if n.length_squared() < 0.0000001:
						continue
					n = -n.normalized()
					for v: Vector3 in tri:
						st.set_normal((n + (v - at).normalized() * 0.8).normalized())
						st.set_uv(Vector2(v.x + v.z * 0.6, v.y - v.z * 0.5) / s)
						st.add_vertex(v)

	## Gelände aus einer Höhenfunktion f(x, z) -> y.
	func relief(mat: Material, rect: Rect2, step: float, f: Callable) -> void:
		var st := _st(mat)
		var s := _span(mat)
		var nx := int(rect.size.x / step)
		var nz := int(rect.size.y / step)
		var hs := PackedFloat32Array()
		hs.resize((nx + 3) * (nz + 3))
		for j in nz + 3:
			for i in nx + 3:
				hs[j * (nx + 3) + i] = f.call(rect.position.x + (i - 1) * step, rect.position.y + (j - 1) * step)
		var at := func(i: int, j: int) -> float: return hs[(j + 1) * (nx + 3) + i + 1]
		for j in nz:
			for i in nx:
				for o: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					var a := i + o.x
					var b := j + o.y
					var y: float = at.call(a, b)
					var n := Vector3(at.call(a - 1, b) - at.call(a + 1, b), 2.0 * step, at.call(a, b - 1) - at.call(a, b + 1)).normalized()
					var x := rect.position.x + a * step
					var z := rect.position.y + b * step
					st.set_normal(n)
					st.set_uv(Vector2(x, z - y) / s)
					st.add_vertex(Vector3(x, y, z))

	func is_empty() -> bool:
		return _tools.is_empty()

	func commit(parent: Node3D, shadows := true) -> MeshInstance3D:
		var mesh := ArrayMesh.new()
		for mat: Material in _tools:
			var st: SurfaceTool = _tools[mat]
			st.generate_tangents()
			st.set_material(mat)
			st.commit(mesh)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		_tools.clear()
		return mi
