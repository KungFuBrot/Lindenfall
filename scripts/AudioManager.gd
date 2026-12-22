extends Node
## Musik und Geräusche. Geräusche kommen aus Dateien (play_sfx), Musik ebenso;
## für die Jingles ohne Datei springt ein kleiner Chiptune-Synth ein.
## Jeder Song hat bis zu 4 Spuren: Lead (Chorus-Square), Harmonie-Pad (Dreieck),
## Bass (Dreieck) und Schlagzeug (Kick/Snare/HiHat), dazu ein leichtes Echo.

const RATE := 22050

var music_player: AudioStreamPlayer
var sfx_players: Array = []
var sfx_next := 0
var _music_cache := {}
var _sfx_cache := {}
var current_music := ""

# Noten als [MIDI, Schläge], -1 = Pause. "drums": 1 Zeichen pro halbem Schlag
# (k = Kick, s = Snare, h = HiHat, . = Pause); das Pattern loopt.
const SONGS := {
	# „Am Lagerfeuer" — C-Dur, ruhig-heroisch (I-V-vi-IV), fürs Titelbild.
	"title": {"bpm": 90, "loop": true,
		"mel": [[67, 1], [72, 1], [74, 0.5], [76, 0.5], [74, 1],
			[71, 1], [72, 0.5], [74, 0.5], [72, 1], [67, 1],
			[69, 1], [72, 1], [76, 1], [77, 1],
			[76, 2], [74, 1], [72, 1],
			[76, 1], [79, 1], [77, 0.5], [76, 0.5], [74, 1],
			[74, 1], [71, 0.5], [72, 0.5], [74, 1], [67, 1],
			[69, 1], [72, 1], [74, 0.5], [72, 0.5], [69, 1],
			[72, 2], [74, 1], [71, 1]],
		"harm": [[64, 4], [62, 4], [60, 4], [57, 4],
			[64, 4], [62, 4], [57, 4], [53, 2], [55, 2]],
		"bass": [[36, 2], [43, 2], [31, 2], [38, 2], [33, 2], [40, 2], [29, 2], [36, 2],
			[36, 2], [43, 2], [31, 2], [38, 2], [33, 2], [40, 2], [29, 2], [31, 2]],
		"drums": "k...h.s."},
	# „Marktplatz am Morgen" — F-Dur, freundlich schunkelnd (I-vi-IV-V).
	"town": {"bpm": 104, "loop": true,
		"mel": [[69, 0.5], [70, 0.5], [72, 1], [69, 1], [65, 1],
			[67, 0.5], [69, 0.5], [70, 1], [67, 1], [62, 1],
			[65, 0.5], [67, 0.5], [69, 1], [70, 1], [74, 1],
			[72, 1.5], [71, 0.5], [72, 1], [-1, 1],
			[77, 1], [76, 0.5], [74, 0.5], [72, 1], [70, 1],
			[69, 1], [70, 0.5], [69, 0.5], [67, 1], [65, 1],
			[67, 1], [69, 0.5], [67, 0.5], [64, 1], [67, 1],
			[65, 2.5], [-1, 1.5]],
		"harm": [[53, 4], [50, 4], [46, 4], [48, 4], [53, 4], [50, 4], [55, 2], [48, 2], [53, 4]],
		"bass": [[41, 1], [48, 1], [41, 1], [45, 1], [38, 1], [45, 1], [38, 1], [36, 1],
			[34, 1], [41, 1], [34, 1], [36, 1], [36, 1], [43, 1], [40, 1], [36, 1],
			[41, 1], [48, 1], [41, 1], [45, 1], [38, 1], [45, 1], [38, 1], [41, 1],
			[43, 2], [36, 2], [41, 2], [41, 2]],
		"drums": "k.h.s.h."},
	# „Weite" — D-dorisch, getragen-abenteuerlich, viel Raum.
	"world": {"bpm": 92, "loop": true,
		"mel": [[62, 1], [64, 0.5], [65, 0.5], [67, 1.5], [69, 0.5],
			[67, 1], [65, 0.5], [64, 0.5], [60, 2],
			[62, 1], [65, 1], [69, 1], [71, 1],
			[70, 1], [69, 0.5], [67, 0.5], [64, 2],
			[74, 1.5], [72, 0.5], [69, 1], [67, 1],
			[69, 1], [70, 0.5], [72, 0.5], [69, 2],
			[67, 1], [65, 0.5], [64, 0.5], [62, 1], [60, 1],
			[62, 3], [-1, 1]],
		"harm": [[50, 4], [48, 4], [50, 4], [46, 2], [48, 2], [50, 4], [53, 4], [55, 4], [50, 4]],
		"bass": [[38, 2], [45, 2], [36, 2], [43, 2], [38, 2], [45, 2], [34, 2], [36, 2],
			[38, 2], [45, 2], [41, 2], [48, 2], [43, 2], [50, 2], [38, 2], [38, 2]],
		"drums": "k...h.s."},
	# „Schlotwerk" — E-phrygisch, karg und drohend, lange Pausen.
	"dungeon": {"bpm": 66, "loop": true,
		"mel": [[-1, 2], [64, 1.5], [65, 0.5], [64, 2], [62, 2],
			[59, 1.5], [60, 0.5], [59, 2], [-1, 2], [55, 2],
			[64, 1.5], [67, 0.5], [65, 2], [64, 1], [62, 1], [60, 1], [59, 1],
			[57, 4], [-1, 4]],
		"harm": [[40, 8], [41, 8], [40, 8], [38, 8]],
		"bass": [[28, 8], [29, 8], [28, 8], [26, 8]],
		"drums": "k.......s......."},
	# „Konzernturm" — a-Moll, glasig kühle Marmor-Melodie, ohne Schlagzeug.
	"dungeon2": {"bpm": 76, "loop": true,
		"mel": [[76, 1], [74, 0.5], [72, 0.5], [71, 1], [69, 1],
			[71, 1.5], [67, 0.5], [64, 2],
			[65, 1], [69, 1], [72, 1], [77, 1],
			[76, 2], [71, 2],
			[74, 1], [72, 0.5], [71, 0.5], [72, 1], [69, 1],
			[67, 1], [71, 1], [74, 1], [79, 1],
			[77, 2], [76, 1], [75, 1],
			[69, 3], [-1, 1]],
		"harm": [[57, 4], [52, 4], [53, 4], [52, 4], [57, 4], [55, 4], [53, 2], [52, 2], [57, 4]],
		"bass": [[33, 4], [40, 4], [41, 4], [40, 4], [33, 4], [43, 4], [41, 2], [40, 2], [33, 4]],
		"drums": ""},
	# „Klingentanz" — melodischer Techno in a-Moll (Am-F-C-G): Four-on-the-Floor,
	# pumpender Oktavbass, perlendes 16tel-Arpeggio, schwebender Lead darüber.
	"battle": {"bpm": 150, "loop": true,
		"mel": [[76, 2], [74, 0.5], [72, 0.5], [74, 1],
			[72, 1.5], [69, 0.5], [72, 1], [74, 1],
			[76, 1], [79, 1], [77, 0.5], [76, 0.5], [74, 1],
			[74, 1.5], [71, 0.5], [74, 1], [76, 1],
			[81, 2], [79, 0.5], [77, 0.5], [76, 1],
			[77, 1], [76, 0.5], [74, 0.5], [72, 1], [69, 1],
			[72, 1], [74, 0.5], [76, 0.5], [79, 1], [77, 0.5], [76, 0.5],
			[74, 2], [71, 1], [72, 0.5], [74, 0.5]],
		"harm": [[57, 4], [53, 4], [60, 4], [55, 4]],
		"arp": [[69, 0.25], [72, 0.25], [76, 0.25], [72, 0.25], [69, 0.25], [72, 0.25], [76, 0.25], [72, 0.25],
			[69, 0.25], [72, 0.25], [76, 0.25], [72, 0.25], [69, 0.25], [72, 0.25], [76, 0.25], [72, 0.25],
			[69, 0.25], [72, 0.25], [77, 0.25], [72, 0.25], [69, 0.25], [72, 0.25], [77, 0.25], [72, 0.25],
			[69, 0.25], [72, 0.25], [77, 0.25], [72, 0.25], [69, 0.25], [72, 0.25], [77, 0.25], [72, 0.25],
			[67, 0.25], [72, 0.25], [76, 0.25], [72, 0.25], [67, 0.25], [72, 0.25], [76, 0.25], [72, 0.25],
			[67, 0.25], [72, 0.25], [76, 0.25], [72, 0.25], [67, 0.25], [72, 0.25], [76, 0.25], [72, 0.25],
			[67, 0.25], [71, 0.25], [74, 0.25], [71, 0.25], [67, 0.25], [71, 0.25], [74, 0.25], [71, 0.25],
			[67, 0.25], [71, 0.25], [74, 0.25], [71, 0.25], [67, 0.25], [71, 0.25], [74, 0.25], [71, 0.25]],
		"bass": [[33, 0.5], [45, 0.5], [33, 0.5], [45, 0.5], [33, 0.5], [45, 0.5], [33, 0.5], [45, 0.5],
			[29, 0.5], [41, 0.5], [29, 0.5], [41, 0.5], [29, 0.5], [41, 0.5], [29, 0.5], [41, 0.5],
			[36, 0.5], [48, 0.5], [36, 0.5], [48, 0.5], [36, 0.5], [48, 0.5], [36, 0.5], [48, 0.5],
			[31, 0.5], [43, 0.5], [31, 0.5], [43, 0.5], [31, 0.5], [43, 0.5], [31, 0.5], [43, 0.5]],
		"drums": "khBhkhBh"},
	# „Schlotbaron" — d-phrygisch, stampfendes Riff mit chromatischen Reibungen.
	"boss": {"bpm": 148, "loop": true,
		"mel": [[62, 0.5], [62, 0.5], [63, 0.5], [62, 0.5], [65, 1], [62, 0.5], [61, 0.5],
			[62, 0.5], [62, 0.5], [63, 0.5], [65, 0.5], [68, 1], [67, 0.5], [65, 0.5],
			[70, 1], [68, 0.5], [67, 0.5], [65, 0.5], [63, 0.5], [62, 1],
			[63, 1], [62, 0.5], [60, 0.5], [58, 2],
			[74, 0.5], [-1, 0.5], [74, 0.5], [75, 0.5], [74, 0.5], [72, 0.5], [70, 1],
			[68, 0.5], [70, 0.5], [72, 0.5], [74, 0.5], [75, 1], [74, 0.5], [72, 0.5],
			[70, 0.5], [68, 0.5], [67, 0.5], [65, 0.5], [63, 0.5], [65, 0.5], [62, 1],
			[62, 1], [63, 1], [62, 2]],
		"harm": [[50, 4], [51, 4], [50, 4], [46, 4], [50, 4], [51, 4], [48, 4], [50, 4]],
		"arp": [[62, 0.25], [65, 0.25], [69, 0.25], [65, 0.25], [62, 0.25], [65, 0.25], [69, 0.25], [65, 0.25],
			[62, 0.25], [65, 0.25], [69, 0.25], [65, 0.25], [62, 0.25], [65, 0.25], [69, 0.25], [65, 0.25],
			[63, 0.25], [67, 0.25], [70, 0.25], [67, 0.25], [63, 0.25], [67, 0.25], [70, 0.25], [67, 0.25],
			[63, 0.25], [67, 0.25], [70, 0.25], [67, 0.25], [63, 0.25], [67, 0.25], [70, 0.25], [67, 0.25]],
		"bass": [[26, 0.5], [38, 0.5], [26, 0.5], [38, 0.5], [26, 0.5], [38, 0.5], [26, 0.5], [38, 0.5],
			[27, 0.5], [39, 0.5], [27, 0.5], [39, 0.5], [27, 0.5], [39, 0.5], [27, 0.5], [39, 0.5],
			[26, 0.5], [38, 0.5], [26, 0.5], [38, 0.5], [26, 0.5], [38, 0.5], [26, 0.5], [38, 0.5],
			[34, 0.5], [46, 0.5], [34, 0.5], [46, 0.5], [34, 0.5], [46, 0.5], [34, 0.5], [46, 0.5],
			[26, 0.5], [38, 0.5], [26, 0.5], [38, 0.5], [26, 0.5], [38, 0.5], [26, 0.5], [38, 0.5],
			[27, 0.5], [39, 0.5], [27, 0.5], [39, 0.5], [27, 0.5], [39, 0.5], [27, 0.5], [39, 0.5],
			[24, 0.5], [36, 0.5], [24, 0.5], [36, 0.5], [24, 0.5], [36, 0.5], [24, 0.5], [36, 0.5],
			[26, 0.5], [38, 0.5], [26, 0.5], [38, 0.5], [26, 0.5], [38, 0.5], [26, 0.5], [38, 0.5]],
		"drums": "kkBhkhBh"},
	# „Monopolfürst" — e-Moll episch mit hohem Gegenlauf und Leitton-Schluss.
	"boss2": {"bpm": 152, "loop": true,
		"mel": [[64, 0.5], [64, 0.5], [67, 0.5], [71, 0.5], [72, 1], [71, 0.5], [67, 0.5],
			[69, 0.5], [71, 0.5], [72, 0.5], [74, 0.5], [71, 1], [67, 1],
			[76, 1], [74, 0.5], [72, 0.5], [74, 0.5], [72, 0.5], [71, 0.5], [69, 0.5],
			[71, 1.5], [66, 0.5], [64, 2],
			[72, 0.5], [74, 0.5], [76, 0.5], [79, 0.5], [78, 1], [76, 0.5], [74, 0.5],
			[76, 0.5], [74, 0.5], [72, 0.5], [71, 0.5], [72, 1], [69, 1],
			[67, 0.5], [69, 0.5], [71, 0.5], [72, 0.5], [74, 0.5], [76, 0.5], [78, 0.5], [79, 0.5],
			[76, 2], [75, 1], [71, 1]],
		"harm": [[52, 4], [48, 4], [50, 4], [47, 4], [52, 4], [48, 4], [50, 2], [51, 2], [52, 4]],
		"bass": [[28, 0.5], [40, 0.5], [28, 0.5], [40, 0.5], [28, 0.5], [40, 0.5], [28, 0.5], [40, 0.5],
			[24, 0.5], [36, 0.5], [24, 0.5], [36, 0.5], [24, 0.5], [36, 0.5], [24, 0.5], [36, 0.5],
			[26, 0.5], [38, 0.5], [26, 0.5], [38, 0.5], [26, 0.5], [38, 0.5], [26, 0.5], [38, 0.5],
			[23, 0.5], [35, 0.5], [23, 0.5], [35, 0.5], [23, 0.5], [35, 0.5], [23, 0.5], [35, 0.5]],
		"drums": "khBhkhBh"},
	# „Hassfestung" — E-phrygisch, dumpfer Marsch über bösem Halbton-Drone.
	"dungeon3": {"bpm": 100, "loop": true,
		"mel": [[52, 1], [52, 0.5], [52, 0.5], [53, 1], [52, 1],
			[55, 1], [53, 0.5], [52, 0.5], [53, 2],
			[52, 1], [52, 0.5], [52, 0.5], [55, 1], [57, 1],
			[59, 1], [57, 0.5], [55, 0.5], [53, 1], [52, 1],
			[64, 1], [62, 0.5], [60, 0.5], [62, 1], [59, 1],
			[60, 1], [59, 0.5], [57, 0.5], [59, 1], [55, 1],
			[57, 1], [59, 0.5], [60, 0.5], [59, 1], [53, 1],
			[52, 2], [53, 1], [52, 1]],
		"harm": [[40, 8], [41, 8]],
		"bass": [[28, 0.5], [28, 0.5], [35, 0.5], [28, 0.5],
			[28, 0.5], [33, 0.5], [35, 0.5], [31, 0.5]],
		"drums": "k.k.s.k."},
	# „Der Spalter" — A-phrygisch, hetzendes Riff, das sich immer höher schraubt.
	"boss3": {"bpm": 158, "loop": true,
		"mel": [[57, 0.5], [57, 0.5], [58, 0.5], [57, 0.5], [60, 1], [58, 0.5], [57, 0.5],
			[57, 0.5], [58, 0.5], [60, 0.5], [62, 0.5], [65, 1], [64, 0.5], [62, 0.5],
			[64, 1], [62, 0.5], [60, 0.5], [62, 0.5], [60, 0.5], [58, 1],
			[58, 1], [57, 0.5], [55, 0.5], [57, 2],
			[69, 0.5], [-1, 0.5], [69, 0.5], [70, 0.5], [69, 0.5], [67, 0.5], [65, 1],
			[64, 0.5], [65, 0.5], [67, 0.5], [69, 0.5], [70, 1], [69, 0.5], [67, 0.5],
			[65, 0.5], [64, 0.5], [62, 0.5], [60, 0.5], [62, 0.5], [64, 0.5], [58, 1],
			[57, 1], [58, 1], [57, 2]],
		"harm": [[45, 4], [46, 4], [45, 4], [43, 2], [46, 2]],
		"arp": [[69, 0.25], [72, 0.25], [76, 0.25], [72, 0.25], [69, 0.25], [72, 0.25], [76, 0.25], [72, 0.25],
			[69, 0.25], [72, 0.25], [76, 0.25], [72, 0.25], [69, 0.25], [72, 0.25], [76, 0.25], [72, 0.25],
			[70, 0.25], [74, 0.25], [77, 0.25], [74, 0.25], [70, 0.25], [74, 0.25], [77, 0.25], [74, 0.25],
			[70, 0.25], [74, 0.25], [77, 0.25], [74, 0.25], [70, 0.25], [74, 0.25], [77, 0.25], [74, 0.25],
			[69, 0.25], [72, 0.25], [76, 0.25], [72, 0.25], [69, 0.25], [72, 0.25], [76, 0.25], [72, 0.25],
			[69, 0.25], [72, 0.25], [76, 0.25], [72, 0.25], [69, 0.25], [72, 0.25], [76, 0.25], [72, 0.25],
			[67, 0.25], [71, 0.25], [74, 0.25], [71, 0.25], [67, 0.25], [71, 0.25], [74, 0.25], [71, 0.25],
			[70, 0.25], [74, 0.25], [77, 0.25], [74, 0.25], [70, 0.25], [74, 0.25], [77, 0.25], [74, 0.25]],
		"bass": [[33, 0.5], [45, 0.5], [33, 0.5], [45, 0.5], [33, 0.5], [45, 0.5], [33, 0.5], [45, 0.5],
			[34, 0.5], [46, 0.5], [34, 0.5], [46, 0.5], [34, 0.5], [46, 0.5], [34, 0.5], [46, 0.5],
			[33, 0.5], [45, 0.5], [33, 0.5], [45, 0.5], [33, 0.5], [45, 0.5], [33, 0.5], [45, 0.5],
			[31, 0.5], [43, 0.5], [31, 0.5], [43, 0.5], [34, 0.5], [46, 0.5], [34, 0.5], [46, 0.5]],
		"drums": "kkBhkkBh"},
	# „Die Leere" — sehr langsam, karg, unaufgelöst. Weite Pausen, tiefer Drone:
	# musikalische Einsamkeit, in der nichts irgendwohin strebt.
	"dungeon4": {"bpm": 58, "loop": true,
		"mel": [[-1, 2], [69, 3], [-1, 1], [67, 2], [-1, 2],
			[64, 3], [-1, 1], [65, 2], [-1, 2],
			[62, 3], [-1, 1], [60, 2], [-1, 2],
			[57, 4], [-1, 4]],
		"harm": [[45, 8], [43, 8], [41, 8], [45, 10]],
		"bass": [[33, 4], [-1, 4], [31, 4], [-1, 4], [29, 4], [-1, 4], [33, 4], [-1, 2], [33, 2]],
		"drums": ""},
	# „Die Stille" — Ganzton-Skala (kein Leitton, keine Auflösung): eine kühle,
	# gleichgültige Boss-Musik, die weder wütet noch tröstet, nur unaufhaltsam pulst.
	"boss4": {"bpm": 112, "loop": true,
		"mel": [[72, 1], [74, 1], [76, 1.5], [78, 0.5], [76, 1], [74, 1],
			[70, 1], [72, 1], [74, 1.5], [76, 0.5], [74, 1], [72, 1],
			[68, 1], [70, 1], [72, 1.5], [74, 0.5], [72, 1], [70, 1],
			[76, 2], [74, 1], [72, 1], [70, 2], [68, 2]],
		"harm": [[60, 4], [62, 4], [64, 4], [66, 4], [60, 4], [64, 2], [62, 2]],
		"bass": [[36, 1], [36, 1], [38, 1], [38, 1], [36, 1], [36, 1], [34, 1], [34, 1]],
		"drums": "k...k...k...k..."},
	# Sieg-Fanfare — C-Dur, kurzer Aufschwung mit Oktavsprung.
	"victory": {"bpm": 132, "loop": false,
		"mel": [[67, 0.5], [72, 0.5], [76, 0.5], [79, 1.5], [76, 0.5], [79, 2],
			[-1, 0.5], [77, 0.5], [79, 0.5], [81, 0.5], [84, 2.5]],
		"harm": [[64, 2], [60, 2], [65, 2], [67, 1], [72, 3]],
		"bass": [[48, 1], [43, 1], [41, 1], [45, 1], [43, 1], [41, 1], [43, 2], [48, 2]],
		"drums": ""},
	# Abspann — C-Dur, ruhig absteigende Seufzer-Linie.
	"ending": {"bpm": 84, "loop": true,
		"mel": [[76, 1.5], [77, 0.5], [76, 1], [72, 1],
			[74, 1.5], [76, 0.5], [74, 1], [71, 1],
			[72, 1], [74, 0.5], [72, 0.5], [71, 1], [69, 1],
			[67, 2], [69, 1], [71, 1], [72, 4]],
		"harm": [[60, 4], [57, 4], [53, 4], [55, 4], [60, 4]],
		"bass": [[48, 2], [55, 2], [45, 2], [52, 2], [41, 2], [48, 2], [43, 2], [50, 2], [48, 4]],
		"drums": ""},
	# Niederlage — a-Moll, chromatisch sinkend.
	"defeat": {"bpm": 60, "loop": false,
		"mel": [[69, 2], [68, 2], [67, 2], [65, 2], [64, 3], [-1, 1]],
		"harm": [[57, 4], [53, 4], [52, 4]],
		"bass": [[33, 4], [29, 4], [28, 4]],
		"drums": ""},
}

func _ready() -> void:
	music_player = AudioStreamPlayer.new()
	music_player.bus = "Master"
	# Echte Musikstücke sind kräftiger gemastert als der Synth — etwas leiser
	# fahren, damit die SFX durchkommen.
	music_player.volume_db = -9.0
	add_child(music_player)
	for i in 16:   # eine MG-Garbe samt Einschlägen braucht viele Stimmen zugleich
		var p := AudioStreamPlayer.new()
		p.volume_db = -4.0
		add_child(p)
		sfx_players.append(p)

## Echte Musikstücke (CC0, Juhani Junkala — siehe assets/music/LICENSE.txt).
## Wo eine Datei existiert, spielt sie; sonst greift der Chiptune-Synth
## (z. B. für die kurzen Sieg-/Niederlage-Jingles).
const MUSIC_DIR := "res://assets/music/"

func play_music(id: String) -> void:
	if id == current_music:
		return
	var path := MUSIC_DIR + id + ".ogg"
	if ResourceLoader.exists(path):
		current_music = id
		var stream: AudioStream = load(path)
		if stream is AudioStreamOggVorbis:
			stream.loop = true
		music_player.stream = stream
		music_player.play()
		return
	if not SONGS.has(id):
		return
	current_music = id
	if not _music_cache.has(id):
		_music_cache[id] = _render_song(SONGS[id])
	music_player.stream = _music_cache[id]
	music_player.play()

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
	if song.has("harm"):
		_render_track(mix, song["harm"], spb, 0.10, "pad")
	# Optionale Arpeggio-Spur: perlende 16tel für treibende Kampf-Tracks.
	if song.has("arp"):
		_render_track(mix, song["arp"], spb, 0.085, "square")
	_render_track(mix, song["bass"], spb, 0.28, "bass")
	if song.get("drums", "") != "":
		_render_drums(mix, song["drums"], spb, 0.30)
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
	return _to_wav(mix, song["loop"])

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
						"tri":
							v = 4.0 * absf(fmod(ph, 1.0) - 0.5) - 1.0
						_:
							v = 0.7 if fmod(ph, 1.0) < 0.5 else -0.7
					var env := 1.0
					if i < attack: env = float(i) / attack
					elif i > body:
						var rel := maxf(1.0 - float(i - body) / (length - body), 0.0)
						env = rel * rel
					mix[idx] += v * vol * env
			pos += length
			if pos >= total:
				return

## Schlagzeugspur: Pattern loopt, ein Zeichen pro halbem Schlag.
func _render_drums(mix: PackedFloat32Array, pattern: String, spb: float, vol: float) -> void:
	var total := mix.size()
	var step := int(0.5 * spb * RATE)
	var pos := 0
	var idx := 0
	while pos < total:
		var ch := pattern[idx % pattern.length()]
		match ch:
			"k": _drum_hit(mix, pos, 0.11, vol * 1.2, "kick")
			"s": _drum_hit(mix, pos, 0.09, vol * 0.8, "snare")
			"h": _drum_hit(mix, pos, 0.03, vol * 0.35, "hat")
			"B":
				# Kick + Snare gleichzeitig — der Backbeat im Four-on-the-Floor.
				_drum_hit(mix, pos, 0.11, vol * 1.1, "kick")
				_drum_hit(mix, pos, 0.09, vol * 0.75, "snare")
		pos += step
		idx += 1

func _drum_hit(mix: PackedFloat32Array, start: int, dur: float, vol: float, kind: String) -> void:
	var n := int(dur * RATE)
	var phase := 0.0
	var last := 0.0
	for i in n:
		var idx := start + i
		if idx >= mix.size():
			return
		var t := float(i) / n
		var v: float
		match kind:
			"kick":
				# Pitch-Sweep + kurzer Klick am Anfang für Attack.
				phase += lerpf(160.0, 42.0, t) / RATE
				v = sin(phase * TAU)
				if i < 30:
					v += randf_range(-0.5, 0.5)
			"snare":
				v = randf_range(-1.0, 1.0) * 0.6 \
					+ sin(float(i) * 190.0 / RATE * TAU) * 0.35 \
					+ sin(float(i) * 285.0 / RATE * TAU) * 0.15
			_:
				# HiHat: differenziertes Rauschen = Hochpass, klingt metallischer.
				var wn := randf_range(-1.0, 1.0)
				v = (wn - last) * 1.4
				last = wn
		mix[idx] += v * vol * (1.0 - t) * (1.0 - t)

func _to_wav(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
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
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = samples.size()
	return wav
