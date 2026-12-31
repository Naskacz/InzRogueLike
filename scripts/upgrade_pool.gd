class_name UpgradePool
extends RefCounted

const RARITIES := [
	{ "name": "Common", "weight": 74, "multiplier": 1.0, "color": Color.WHITE },
	{ "name": "Rare", "weight": 20, "multiplier": 1.5, "color": Color.DODGER_BLUE },
	{ "name": "Epic", "weight": 5, "multiplier": 2.25, "color": Color.MEDIUM_PURPLE },
	{ "name": "Legendary", "weight": 1, "multiplier": 3.0, "color": Color.GOLD },
]
const UPGRADE_POOL := [
	{ "stat": "strength", "title": "Strength", "base_value": 2.0, "is_float": false },
	{ "stat": "intellect", "title": "Intellect", "base_value": 2.0, "is_float": false },
	{ "stat": "agility", "title": "Agility", "base_value": 2.0, "is_float": false },
	{ "stat": "max_health", "title": "Max Health", "base_value": 25.0, "is_float": false },
	{ "stat": "armor", "title": "Armor", "base_value": 1.0, "is_float": false },
	{ "stat": "resistance", "title": "Resistance", "base_value": 1.0, "is_float": false },
	{ "stat": "attack_damage", "title": "Attack Damage", "base_value": 3.0, "is_float": false },
	{ "stat": "magic_damage", "title": "Magic Damage", "base_value": 3.0, "is_float": false },
	{ "stat": "attack_speed", "title": "Attack Speed", "base_value": 0.07, "is_float": true },
	{ "stat": "movement_speed", "title": "Movement Speed", "base_value": 8.0, "is_float": false },
	{ "stat": "crit_chance", "title": "Crit Chance", "base_value": 0.05, "is_float": true },
	{ "stat": "physical_crit_multiplier", "title": "Physical Crit Multiplier", "base_value": 0.15, "is_float": true },
	{ "stat": "magic_crit_multiplier", "title": "Magic Crit Multiplier", "base_value": 0.15, "is_float": true },
	{ "stat": "armor_penetration", "title": "Armor Penetration", "base_value": 4.0, "is_float": false },
	{ "stat": "resistance_penetration", "title": "Resistance Penetration", "base_value": 4.0, "is_float": false },
	{ "stat": "xp_multiplier", "title": "XP Multiplier", "base_value": 0.15, "is_float": true },
	
	#{ "stat": "life_steal", "title": "Life Steal", "base_value": 2.0, "is_float": false },
]
static func roll_three_upgrades(excluded_stats: Array[String] = [], stats: StatsManager = null) -> Array[Dictionary]:
	var excluded: Array[String] = []
	excluded.append_array(excluded_stats)
	if stats != null:
		excluded.append_array(stats.get_capped_stats())
	var available: Array[Dictionary] = []
	for item in UPGRADE_POOL:
		if not excluded_stats.has(item["stat"]):
			available.append(item)
	available.shuffle()
	var choices: Array[Dictionary] = []
	for i in range(min(3, available.size())):
		var base_item: Dictionary = available[i]
		var rarity: Dictionary = _roll_rarity()
		
		var final_value: float = base_item["base_value"] * rarity["multiplier"]
		if not base_item["is_float"]:
			final_value = round(final_value)
		else:
			final_value = snapped(final_value, 0.01)

		choices.append({
			"stat": base_item["stat"],
			"title": base_item["title"],
			"rarity_name": rarity["name"],
			"color": rarity["color"],
			"value": final_value,
			"is_float": base_item["is_float"]
		})
	return choices

static func _roll_rarity() -> Dictionary:
	var total_weight := 0
	for r in RARITIES:
		total_weight += r["weight"]
	
	var roll := randi_range(1, total_weight)
	var cumulative := 0
	for r in RARITIES:
		cumulative += r["weight"]
		if roll <= cumulative:
			return r
	return RARITIES[0]
