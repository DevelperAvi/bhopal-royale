extends Node

const SAVE_PATH := "user://profile.save"
const XP_PER_LEVEL := 500

var xp: int = 0
var level: int = 1
var matches_played: int = 0
var total_kills: int = 0
var best_placement: int = 999
var last_xp_gain: int = 0
var last_leveled_up: bool = false
var last_placement: int = 0   # 0 = no match played yet
var last_kills: int = 0
var last_won: bool = false
var permissions_granted: bool = false
var player_name: String = ""
var selected_character_id: String = Avatar.default_id()
var selected_map_id: String = "bhopal_royale"
var selected_weapon_id: String = ""
var selected_vehicle_id: String = "thar"

func _ready() -> void:
	load_profile()

func load_profile() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return
	var data = f.get_var()
	f.close()
	if typeof(data) == TYPE_DICTIONARY:
		xp = data.get("xp", 0)
		level = data.get("level", 1)
		matches_played = data.get("matches_played", 0)
		total_kills = data.get("total_kills", 0)
		best_placement = data.get("best_placement", 999)
		permissions_granted = bool(data.get("permissions_granted", false))
		player_name = String(data.get("player_name", ""))
		selected_character_id = String(data.get("selected_character_id", Avatar.default_id()))
		if not Avatar.is_look(selected_character_id):
			selected_character_id = Avatar.default_id() # old fixed outfits -> new fighter
		selected_map_id = String(data.get("selected_map_id", "bhopal_royale"))
		selected_weapon_id = String(data.get("selected_weapon_id", ""))
		selected_vehicle_id = String(data.get("selected_vehicle_id", "thar"))
		last_placement = int(data.get("last_placement", 0))
		last_kills = int(data.get("last_kills", 0))
		last_won = bool(data.get("last_won", false))
		last_xp_gain = int(data.get("last_xp_gain", 0))

func save_profile() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if not f:
		return
	f.store_var({
		"xp": xp, "level": level, "matches_played": matches_played,
		"total_kills": total_kills, "best_placement": best_placement,
		"permissions_granted": permissions_granted,
		"player_name": player_name,
		"selected_character_id": selected_character_id,
		"selected_map_id": selected_map_id,
		"selected_weapon_id": selected_weapon_id,
		"selected_vehicle_id": selected_vehicle_id,
		"last_placement": last_placement, "last_kills": last_kills,
		"last_won": last_won, "last_xp_gain": last_xp_gain
	})
	f.close()

func record_match(match_kills: int, placement: int, won: bool) -> void:
	last_placement = placement
	last_kills = match_kills
	last_won = won
	matches_played += 1
	total_kills += match_kills
	best_placement = min(best_placement, placement)

	var gained := 50 + match_kills * 25 + (200 if won else 0)
	last_xp_gain = gained
	last_leveled_up = false
	xp += gained
	while xp >= level * XP_PER_LEVEL:
		xp -= level * XP_PER_LEVEL
		level += 1
		last_leveled_up = true
	save_profile()

func xp_for_next_level() -> int:
	return level * XP_PER_LEVEL
