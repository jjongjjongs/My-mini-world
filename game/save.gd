class_name SaveData
extends RefCounted
## Everything the player keeps between sessions, stored in user://miniworld_save.json.

const PATH := "user://miniworld_save.json"

var nickname := ""
var look := {}
var coins := 50
var inventory := {}      # furniture id -> count not placed
var furniture := []      # [{id, x, z, rot}]
var wall := 0
var floor_style := 0
var best := {}           # minigame -> best score
var fish := {}           # fish name -> how many caught
var bag := {}            # things picked up (shells, clovers) -> how many
var last_claim := ""     # the day the mailbox present was last opened
var streak := 0          # days in a row the mailbox was opened
var settings := {"sound": true, "music": true}


static func color_to(c: Color) -> String:
	return c.to_html(false)


func to_dict() -> Dictionary:
	var l := {}
	for k in look:
		l[k] = color_to(look[k]) if look[k] is Color else look[k]
	return {
		"nickname": nickname, "look": l, "coins": coins, "inventory": inventory, "furniture": furniture,
		"wall": wall, "floor": floor_style, "best": best, "fish": fish, "settings": settings,
		"bag": bag, "last_claim": last_claim, "streak": streak,
	}


func from_dict(d: Dictionary) -> void:
	nickname = str(d.get("nickname", ""))
	coins = int(d.get("coins", 50))
	inventory = d.get("inventory", {})
	furniture = d.get("furniture", [])
	wall = int(d.get("wall", 0))
	floor_style = int(d.get("floor", 0))
	best = d.get("best", {})
	fish = d.get("fish", {})
	bag = d.get("bag", {})
	last_claim = str(d.get("last_claim", ""))
	streak = int(d.get("streak", 0))
	settings.merge(d.get("settings", {}), true)
	look = {}
	var defaults := Avatar.default_look()
	var raw: Dictionary = d.get("look", {})
	for k in defaults:
		if not raw.has(k):
			look[k] = defaults[k]
		elif defaults[k] is Color:
			look[k] = Color.html(str(raw[k]))
		elif defaults[k] is int:
			look[k] = int(raw[k])
		else:
			look[k] = str(raw[k])


func save() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(to_dict()))


static func load_or_new() -> SaveData:
	var s := SaveData.new()
	s.look = Avatar.default_look()
	if FileAccess.file_exists(PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary:
			s.from_dict(parsed)
	return s


func has_profile() -> bool:
	return nickname != ""
