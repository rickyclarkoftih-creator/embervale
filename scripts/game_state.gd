class_name GameState
extends RefCounted

signal changed
signal leveled_up(new_level: int)
signal quest_completed(quest: Dictionary)
signal quest_progressed(quest: Dictionary, progress: int)

const SAVE_PATH := "user://threnvale_save.json"
const XP_PER_LEVEL_BASE := 100

var level: int = 1
var xp: int = 0
var gold: int = 0
var quest_index: int = 0 ## Next quest to accept / current quest.
var quest_active: bool = false
var quest_progress: int = 0
var quest_ready_to_turn_in: bool = false
var inventory: Dictionary = {} ## item_name -> count
var kills: int = 0

func xp_for_next_level() -> int:
	return XP_PER_LEVEL_BASE * level

func current_quest() -> Dictionary:
	return QuestData.get_quest(quest_index)

func accept_quest() -> Dictionary:
	var quest := current_quest()
	if quest.is_empty() or quest_active:
		return {}
	quest_active = true
	quest_progress = 0
	quest_ready_to_turn_in = false
	changed.emit()
	return quest

func record_event(event_type: String, kind: String) -> void:
	# event_type is "kill" or "collect"; kind matches quest target_kind.
	if event_type == "kill":
		kills += 1
	if not quest_active or quest_ready_to_turn_in:
		changed.emit()
		return
	var quest := current_quest()
	if quest.is_empty():
		return
	if String(quest.get("type", "")) == event_type and String(quest.get("target_kind", "")) == kind:
		quest_progress = mini(quest_progress + 1, int(quest.get("needed", 1)))
		quest_progressed.emit(quest, quest_progress)
		if quest_progress >= int(quest.get("needed", 1)):
			quest_ready_to_turn_in = true
	changed.emit()

func turn_in_quest() -> Dictionary:
	if not quest_active or not quest_ready_to_turn_in:
		return {}
	var quest := current_quest()
	quest_active = false
	quest_ready_to_turn_in = false
	quest_progress = 0
	quest_index += 1
	add_gold(int(quest.get("gold", 0)))
	add_xp(int(quest.get("xp", 0)))
	quest_completed.emit(quest)
	changed.emit()
	save_game()
	return quest

func add_gold(amount: int) -> void:
	gold += amount
	changed.emit()

func add_item(item_name: String, count: int = 1) -> void:
	inventory[item_name] = int(inventory.get(item_name, 0)) + count
	changed.emit()

func add_xp(amount: int) -> void:
	xp += amount
	while xp >= xp_for_next_level():
		xp -= xp_for_next_level()
		level += 1
		leveled_up.emit(level)
	changed.emit()

func to_dict() -> Dictionary:
	return {
		"version": 1,
		"level": level,
		"xp": xp,
		"gold": gold,
		"quest_index": quest_index,
		"quest_active": quest_active,
		"quest_progress": quest_progress,
		"quest_ready_to_turn_in": quest_ready_to_turn_in,
		"inventory": inventory,
		"kills": kills,
	}

func from_dict(data: Dictionary) -> void:
	level = maxi(1, int(data.get("level", 1)))
	xp = maxi(0, int(data.get("xp", 0)))
	gold = maxi(0, int(data.get("gold", 0)))
	quest_index = clampi(int(data.get("quest_index", 0)), 0, QuestData.count())
	quest_active = bool(data.get("quest_active", false))
	quest_progress = maxi(0, int(data.get("quest_progress", 0)))
	quest_ready_to_turn_in = bool(data.get("quest_ready_to_turn_in", false))
	inventory = data.get("inventory", {})
	kills = maxi(0, int(data.get("kills", 0)))
	changed.emit()

func save_game() -> bool:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Threnvale: could not open save file for writing")
		return false
	file.store_string(JSON.stringify(to_dict(), "\t"))
	file.close()
	return true

func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	from_dict(parsed)
	return true

func reset() -> void:
	level = 1
	xp = 0
	gold = 0
	quest_index = 0
	quest_active = false
	quest_progress = 0
	quest_ready_to_turn_in = false
	inventory = {}
	kills = 0
	changed.emit()
