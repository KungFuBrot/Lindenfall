extends Node
## Musik und Geräusche aus Dateien. Nur die beiden Jingles nach dem Kampf (Sieg,
## Niederlage) rechnet ein kleiner Chiptune-Synth: Lead, Harmonie und Bass mit
## leichtem Echo.

const RATE := 22050
const MUSIC_DB := -9.0

var music_player: AudioStreamPlayer
var sfx_players: Array = []
var sfx_next := 0
var _music_cache := {}   # gerechnete Jingles
var _sfx_cache := {}
var current_music := ""

# Die Jingles nach dem Kampf: Noten als [MIDI, Schläge], -1 = Pause.
const JINGLES := {
	# Sieg-Fanfare — C-Dur, kurzer Aufschwung mit Oktavsprung.
	"victory": {"bpm": 132,
		"mel": [[67, 0.5], [72, 0.5], [76, 0.5], [79, 1.5], [76, 0.5], [79, 2],
			[-1, 0.5], [77, 0.5], [79, 0.5], [81, 0.5], [84, 2.5]],
		"harm": [[64, 2], [60, 2], [65, 2], [67, 1], [72, 3]],
		"bass": [[48, 1], [43, 1], [41, 1], [45, 1], [43, 1], [41, 1], [43, 2], [48, 2]]},
	# Niederlage — a-Moll, chromatisch sinkend.
	"defeat": {"bpm": 60,
		"mel": [[69, 2], [68, 2], [67, 2], [65, 2], [64, 3], [-1, 1]],
		"harm": [[57, 4], [53, 4], [52, 4]],
		"bass": [[33, 4], [29, 4], [28, 4]]},
}

func _ready() -> void:
	music_player = AudioStreamPlayer.new()
	music_player.bus = "Master"
	# Echte Musikstücke sind kräftiger gemastert als der Synth — etwas leiser
	# fahren, damit die SFX durchkommen.
	music_player.volume_db = MUSIC_DB
	add_child(music_player)
	for i in 16:   # eine MG-Garbe samt Einschlägen braucht viele Stimmen zugleich
		var p := AudioStreamPlayer.new()
		p.volume_db = -4.0
		add_child(p)
		sfx_players.append(p)

## Echte Musikstücke (CC0, Juhani Junkala — siehe assets/music/LICENSE.txt).
## Jede Karte und jeder Kampf heißt wie seine Datei; "victory" und "defeat"
## stehen in JINGLES.
const MUSIC_DIR := "res://assets/music/"

var _hush: Tween

func play_music(id: String) -> void:
	if id == current_music:
		return
	if _hush != null:
		_hush.kill()
		_hush = null
		music_player.volume_db = MUSIC_DB
	var path := MUSIC_DIR + id + ".ogg"
	if ResourceLoader.exists(path):
		current_music = id
		var stream: AudioStream = load(path)
		if stream is AudioStreamOggVorbis:
			stream.loop = true
		music_player.stream = stream
		music_player.play()
		return
	if not JINGLES.has(id):
		return
	current_music = id
	if not _music_cache.has(id):
		_music_cache[id] = _render_song(JINGLES[id])
	music_player.stream = _music_cache[id]
	music_player.play()

## Blendet die Musik aus (Zwischenszenen).
func hush(secs := 1.0) -> void:
	current_music = ""
	_hush = create_tween()
	_hush.tween_property(music_player, "volume_db", -50.0, secs)
	_hush.tween_callback(music_player.stop)

## Geräusche, in dieser Reihenfolge gesucht: die eigenen Angriffsklänge
## (assets/sfx_own, gebacken von tools/sounds), dann Aufnahmen (CC0, Kenney und
## artisticdude — siehe assets/sfx/LICENSE.txt).
## Gibt es mehrere Fassungen (name_1, name_2 …), wechseln sie sich ab, und die
## Tonhöhe schwankt leicht: so klingt kein Schlag wie der vorige.
const OWN_DIR := "res://assets/sfx_own/"
const SFX_DIR := "res://assets/sfx/"
var _last := {}   # zuletzt gespielte Fassung je Klang

func play_sfx(id: String) -> void:
	if not _sfx_cache.has(id):
		_sfx_cache[id] = _find_sfx(id)
	var takes: Array = _sfx_cache[id]
	if takes.is_empty():
		return
	var k := randi() % takes.size()
	if takes.size() > 1 and k == int(_last.get(id, -1)):
		k = (k + 1) % takes.size()
	_last[id] = k
	var p: AudioStreamPlayer = sfx_players[sfx_next]
	sfx_next = (sfx_next + 1) % sfx_players.size()
	p.stream = takes[k]
	p.pitch_scale = randf_range(0.96, 1.04) if takes.size() > 1 else 1.0
	p.play()

func _find_sfx(id: String) -> Array:
	if ResourceLoader.exists(OWN_DIR + id + ".wav"):
		return [load(OWN_DIR + id + ".wav")]
	var takes := []
	while ResourceLoader.exists(OWN_DIR + "%s_%d.wav" % [id, takes.size() + 1]):
		takes.append(load(OWN_DIR + "%s_%d.wav" % [id, takes.size() + 1]))
	if not takes.is_empty():
		return takes
	if ResourceLoader.exists(SFX_DIR + id + ".ogg"):
		return [load(SFX_DIR + id + ".ogg")]
	push_error("Geräusch fehlt: " + id)
	return []

## ---------- Synthese ----------

static func _freq(midi: float) -> float:
	return 440.0 * pow(2.0, (midi - 69.0) / 12.0)

func _render_song(song: Dictionary) -> AudioStreamWAV:
	var bpm: float = song["bpm"]
	var spb := 60.0 / bpm  # Sekunden pro Schlag
	var total_beats := 0.0
	for n in song["mel"]:
		total_beats += n[1]
	var total := int(total_beats * spb * RATE)
	var mix := PackedFloat32Array()
	mix.resize(total)
	_render_track(mix, song["mel"], spb, 0.16, "lead")
	_render_track(mix, song["harm"], spb, 0.10, "pad")
	_render_track(mix, song["bass"], spb, 0.28, "bass")
	# Zwei Echo-Stufen (punktierte Achtel + Viertel) geben Raumtiefe.
	var d1 := int(0.375 * spb * RATE)
	var d2 := int(0.75 * spb * RATE)
	if d1 > 0:
		for i in range(d1, total):
			mix[i] += mix[i - d1] * 0.22
	if d2 > 0:
		for i in range(d2, total):
			mix[i] += mix[i - d2] * 0.10
	# Sanfter Tiefpass nimmt das digitale Kratzen, weiche Sättigung
	# klebt die Stimmen zusammen (Analog-„Glue").
	var lp := 0.0
	for i in total:
		lp += 0.55 * (mix[i] - lp)
		var x := lp * 1.25
		mix[i] = x / (1.0 + absf(x)) * 1.1
	return _to_wav(mix)

func _render_track(mix: PackedFloat32Array, notes: Array, spb: float, vol: float, wave: String) -> void:
	var pos := 0
	var total := mix.size()
	while pos < total:
		for n in notes:
			var length := int(n[1] * spb * RATE)
			if n[0] >= 0:
				var f := _freq(n[0])
				var attack := int((0.018 if wave == "pad" else 0.006) * RATE)
				var body := int(length * 0.82)
				# Phase pro Sample aufintegrieren — nur so bleibt das Vibrato
				# über lange Noten stabil (fmod(t*f*vib) driftet mit t weg).
				var ph := 0.0
				for i in length:
					var idx := pos + i
					if idx >= total:
						return
					var t := float(i) / RATE
					# Dezentes Vibrato, das erst nach dem Anschlag einschwingt.
					var vib := 1.0 + 0.004 * sin(TAU * 5.5 * t) * minf(t * 3.0, 1.0)
					ph += f * vib / RATE
					var v: float
					match wave:
						"lead":
							# Zwei verstimmte Sägezähne + leises Oktav-Rechteck:
							# breiter Chorus-Lead statt dünnem Piepen.
							var p1 := fmod(ph, 1.0)
							var p2 := fmod(ph * 1.006 + 0.3, 1.0)
							var p3 := fmod(ph * 0.5, 1.0)
							v = (p1 - 0.5) * 0.9 + (p2 - 0.5) * 0.7 \
								+ (0.25 if p3 < 0.5 else -0.25)
						"pad":
							# Zwei verstimmte Dreiecke = weiches, schwebendes Pad.
							var q1 := fmod(ph, 1.0)
							var q2 := fmod(ph * 1.012 + 0.5, 1.0)
							v = (4.0 * absf(q1 - 0.5) - 1.0) * 0.6 \
								+ (4.0 * absf(q2 - 0.5) - 1.0) * 0.5
						"bass":
							# Runder Bass: Sinus + Dreieck-Oberton + Sub-Oktave
							# (halbe Frequenz) für spürbares Fundament.
							v = sin(TAU * ph) * 0.8 \
								+ (4.0 * absf(fmod(ph, 1.0) - 0.5) - 1.0) * 0.3 \
								+ sin(TAU * ph * 0.5) * 0.55
					var env := 1.0
					if i < attack: env = float(i) / attack
					elif i > body:
						var rel := maxf(1.0 - float(i - body) / (length - body), 0.0)
						env = rel * rel
					mix[idx] += v * vol * env
			pos += length
			if pos >= total:
				return

func _to_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var v := int(clampf(samples[i], -1.0, 1.0) * 32000.0)
		bytes.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	return wav
