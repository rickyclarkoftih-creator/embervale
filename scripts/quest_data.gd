class_name QuestData
extends RefCounted

# Original quest chain for Threnvale. No WoW names, text, or assets.
# type: "kill" counts mob_kind kills; "collect" counts pickup_kind pickups.
const QUESTS: Array = [
	{
		"id": "q1_thornbacks",
		"title": "Thornbacks in the Meadow",
		"giver": "Elder Mira",
		"text": "Thornback boars are rooting up the herb beds. Drive off 3 of them.",
		"type": "kill",
		"target_kind": "thornback_boar",
		"needed": 3,
		"xp": 60,
		"gold": 8,
	},
	{
		"id": "q2_sunpetal",
		"title": "Sunpetal for the Sick",
		"giver": "Elder Mira",
		"text": "Gather 5 Sunpetal blooms from the meadow. Press F beside a glowing flower.",
		"type": "collect",
		"target_kind": "sunpetal",
		"needed": 5,
		"xp": 70,
		"gold": 10,
	},
	{
		"id": "q3_duskfangs",
		"title": "Duskfangs at the Treeline",
		"giver": "Elder Mira",
		"text": "Duskfang wolves are circling the village. Slay 4 of them.",
		"type": "kill",
		"target_kind": "duskfang_wolf",
		"needed": 4,
		"xp": 110,
		"gold": 16,
	},
	{
		"id": "q4_ember_shards",
		"title": "Ember Shards",
		"giver": "Elder Mira",
		"text": "Bring me 3 Ember Shards from the standing stones. Press F to collect.",
		"type": "collect",
		"target_kind": "ember_shard",
		"needed": 3,
		"xp": 120,
		"gold": 20,
	},
	{
		"id": "q5_old_bristle",
		"title": "Old Bristle",
		"giver": "Elder Mira",
		"text": "Old Bristle, the huge thornback, leads the herd. Defeat him and Threnvale breathes again.",
		"type": "kill",
		"target_kind": "old_bristle",
		"needed": 1,
		"xp": 220,
		"gold": 50,
	},
]

static func count() -> int:
	return QUESTS.size()

static func get_quest(index: int) -> Dictionary:
	if index < 0 or index >= QUESTS.size():
		return {}
	return QUESTS[index]
