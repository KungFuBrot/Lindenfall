class_name MapData
## ASCII-Karten; "foes" sind sichtbare Gegner, "chests" Truhen, "rest"
## die Schreinlaterne vor dem Boss (siehe Chapter).
## Legende:
##  g Gras, t Baum, p Weg, w Wasser, b Brücke, m Berg,
##  R Gebäude (Grundfläche), W Hauswand, D Tür, L die große Linde, f Fabrikboden, # Fabrikwand,
##  i Marmorboden, I Turmwand, y Festungsboden, Y Festungswand,
##  n Leere-Boden, N Leere-Wand,
##  1 bis 4 Giftrinnen (sperrbar, siehe Smokeworks),
##  T Stadt (Portal), C Schlotwerk (Portal), F Konzernturm (Portal),
##  H Hassfestung (Portal), V Die Leere (Portal), X Dungeon-Ausgang (Portal)

const WALKABLE := ["g", "p", "b", "f", "i", "y", "n", "T", "C", "F", "H", "V", "X", "1", "2", "3", "4"]

const MAPS := {
	"town": {
		"name": "Lindenhain",
		"ground": "grass",
		"rows": [
			"tttttttttttttttttttt",
			"tttttttttttttttttttt",
			"tgRRRRRgggggRRRRRggt",
			"tgWWDWWgggggWWDWWggt",
			"tggggggggggggggggggt",
			"tggggpppppppppppgggt",
			"tggggpggggggggpggggt",
			"tggggpgggLLgggpggggt",
			"tggggpggggggggpggggt",
			"tggggpppppppppppgggt",
			"tgggggggggpggggggggt",
			"tgggggggggpggggggggt",
			"tggggggggggggggggggt",
			"ttttttttttpttttttttt",
		],
		"spawns": {"start": Vector2i(10, 11), "from_world": Vector2i(10, 12)},
		"portals": [
			{"pos": Vector2i(10, 13), "to": "world", "spawn": "from_town"},
		],
		# Was sie sagen, steht in Tale.TALK. "after": kommt erst nach diesem Sieg.
		"npcs": [
			{"id": "npc_elder", "pos": Vector2i(7, 4)},
			{"id": "npc_kid", "pos": Vector2i(12, 8)},
			{"id": "npc_shop", "pos": Vector2i(15, 4), "shop": true},
			{"id": "npc_smith", "pos": Vector2i(3, 6), "after": "boss_defeated"},
			{"id": "npc_trader", "pos": Vector2i(17, 7), "after": "boss2_defeated"},
			{"id": "npc_warden", "pos": Vector2i(12, 12), "after": "boss3_defeated"},
		],
	},
	"world": {
		"name": "World Map",
		"ground": "grass",
		"rows": [
			"mmmmmmmmmmmmmmmmmmmmmm",
			"mggggtgggggwwggmmmmmmm",
			"mRRRgggVgggwwggmmmFmmm",
			"mgTggggggggwwgggggpggm",
			"mgpggggggggwwgggggpggm",
			"mgpppppppppbbppppppggm",
			"mgggggggpggwwgpggggggm",
			"mggtggggpggwwgpggggggm",
			"mgggggggpggwwgpggggggm",
			"mgggggggpggwwgpmmmmmmm",
			"mgggggggpggwwgpmmmmmmm",
			"mggRRRggpggwwgpmmCmmmm",
			"mggRRRggpggwwgppppgggm",
			"mgggHgggpggwwggggtgggm",
			"mgggpppppggwwggggggggm",
			"mmmmmmmmmmmmmmmmmmmmmm",
		],
		"spawns": {"from_town": Vector2i(2, 4), "from_dungeon": Vector2i(17, 12),
			"from_dungeon2": Vector2i(18, 3), "from_dungeon3": Vector2i(4, 14),
			"from_dungeon4": Vector2i(7, 3)},
		"portals": [
			{"pos": Vector2i(2, 3), "to": "town", "spawn": "from_world"},
			{"pos": Vector2i(17, 11), "to": "dungeon", "spawn": "entrance"},
			{"pos": Vector2i(18, 2), "to": "dungeon2", "spawn": "entrance"},
			{"pos": Vector2i(4, 13), "to": "dungeon3", "spawn": "entrance"},
			{"pos": Vector2i(7, 2), "to": "dungeon4", "spawn": "entrance",
				"locked_until": "all_bosses", "locked_name": "Gray Rift",
				"locked_msg": "A hair-thin crack in the air. No sound comes out of it, not even your own. It is waiting for something. Three vows still hold it shut."},
		],
		"npcs": [],
	},
	"dungeon": {
		"name": "The Smokeworks",
		"ground": "floor",
		"rows": [
			"######################",
			"#Xffff#fffffff#ffffff#",
			"#fffff#fffffff#ffffff#",
			"#fffff1ff##fff3ffffff#",
			"#fffff1ff##fff3ffffff#",
			"#fffff#fffffff#ff##ff#",
			"#ff#######44###ffffff#",
			"#fffff#fffffff#ffffff#",
			"#fffff2fffffff#ffffff#",
			"#fffff2ff##fff#ffffff#",
			"#fffff#fffffff#ffffff#",
			"#fffff#fffffff#ffffff#",
			"######################",
		],
		"foes": [
			[Vector2i(8, 2), ["qualmgeist", "schlammschleim"]],
			[Vector2i(12, 8), ["schlammschleim", "schlammschleim", "qualmgeist"]],
			[Vector2i(17, 7), ["muellgnom", "qualmgeist"]],
		],
		"chests": [[Vector2i(13, 11), "Ether"]],
		"rest": Vector2i(20, 7),
		"spawns": {"entrance": Vector2i(2, 1)},
		"portals": [
			{"pos": Vector2i(1, 1), "to": "world", "spawn": "from_dungeon"},
		],
		"npcs": [],
	},
	"dungeon2": {
		"name": "The Corporate Spire",
		"ground": "ice",
		"rows": [
			"IIIIIIIIIIIIIIIIIIIIII",
			"IXiiiiiiiiiiiiiiiiiiiI",
			"IiiiiiiiiiiiiiiiiiiiiI",
			"IiiiiiiiiiiiiiiiiiiiiI",
			"IIIIIIIIIIIIIIIIIIiIII",
			"IiiiiiiiiiiiiiiiiiiiiI",
			"IiiiiiiiiiiiiiiiiiiiiI",
			"IiiIIiIIIiIIIiIIIiIIII",
			"IiIIIIIIIIIIIIIIIIIIII",
			"IiiiiiiiiiiiiiiiiiiiiI",
			"IiiiiiiiiiiiiiiiiiiiiI",
			"IiiiiiiiiiiiiiiiiiiiiI",
			"IIIIIIIIIIIIIIIIIIIIII",
		],
		"foes": [
			[Vector2i(18, 3), ["zinshund", "paragraphengeist"]],
			[Vector2i(2, 6), ["gierschlund", "paragraphengeist"]],
			[Vector2i(14, 10), ["zinshund", "gierschlund", "paragraphengeist"]],
		],
		"chests": [[Vector2i(20, 1), "Elixir"]],
		"rest": Vector2i(16, 9),
		"spawns": {"entrance": Vector2i(2, 1)},
		"portals": [
			{"pos": Vector2i(1, 1), "to": "world", "spawn": "from_dungeon2"},
		],
		"npcs": [],
	},
	"dungeon3": {
		"name": "The Hate Fortress",
		"ground": "hfloor",
		"rows": [
			"YYYYYYYYYYYYYYYYYYYYYY",
			"YXyyyYyyyyyyyyyyyyyyyY",
			"YyyyyYyyyyyyyyyyyyyyyY",
			"YyyyyYyyyyyyyyyyyyyyyY",
			"YyyYYYYYYYYYYYYYYyyyyY",
			"YyyyyYyyyyyyyyyyyyyyyY",
			"YyyyyyyyyyyyyyyyyyyyyY",
			"YyyyyYyyyyyyyyyyyyyyyY",
			"YyyyyYYYYYYYYYYYYyyyyY",
			"YyyyyYyyyyyyyyyyyyyyyY",
			"YyyyyYyyyyyyyyyyyyyyyY",
			"YyyyyYyyyyyyyyyyyyyyyY",
			"YYYYYYYYYYYYYYYYYYYYYY",
		],
		"foes": [
			[Vector2i(2, 4), ["hetzer", "wutgeist"]],
			[Vector2i(18, 5), ["schlaeger", "wutgeist"]],
			[Vector2i(3, 9), ["hassprediger", "hetzer"]],
		],
		"chests": [[Vector2i(2, 11), "Revive"], [Vector2i(20, 1), "Ether"]],
		"rest": Vector2i(20, 8),
		"spawns": {"entrance": Vector2i(2, 1)},
		"portals": [
			{"pos": Vector2i(1, 1), "to": "world", "spawn": "from_dungeon3"},
		],
		"npcs": [],
	},
	"dungeon4": {
		"name": "The Void",
		"ground": "void",
		"rows": [
			"NNNNNNNNNNNNNNNNNNNNNN",
			"NXnnnnnnnnnnnnnnnnnnnN",
			"NnnnnnnnnnnnnnnnnnnnnN",
			"NnnnnnNnnnnnnnnNnnnnnN",
			"NnnnnnnnnnnnnnnnnnnnnN",
			"NnnnnnnnnnnnnnnnnnnnnN",
			"NnnnnnnnnnnnnnnnnnnnnN",
			"NnnnnnnnnnnnnnnnnnnnnN",
			"NnnnnNnnnnnnnnnnNnnnnN",
			"NnnnnnnnnnnnnnnnnnnnnN",
			"NnnnnnnnnnnnnnnnnnnnnN",
			"NnnnnnnnnnnnnnnnnnnnnN",
			"NNNNNNNNNNNNNNNNNNNNNN",
		],
		"foes": [
			[Vector2i(14, 5), ["grauschemen", "hohlgaenger"]],
			[Vector2i(8, 4), ["namenlose", "hohlgaenger"]],
		],
		"rest": Vector2i(15, 11),
		"spawns": {"entrance": Vector2i(2, 1)},
		"portals": [
			{"pos": Vector2i(1, 1), "to": "world", "spawn": "from_dungeon4"},
		],
		"npcs": [],
	},
}

static func get_map(id: String) -> Dictionary:
	return MAPS[id]

static func is_walkable(map: Dictionary, pos: Vector2i) -> bool:
	var rows: Array = map["rows"]
	if pos.y < 0 or pos.y >= rows.size():
		return false
	var row: String = rows[pos.y]
	if pos.x < 0 or pos.x >= row.length():
		return false
	return row[pos.x] in WALKABLE
