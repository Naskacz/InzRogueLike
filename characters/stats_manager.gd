extends Node
class_name StatsManager

signal stats_changed
signal leveled_up(new_level: int)

@export var base_data: CharacterStats
@export var is_player: bool = false
@export var current_level: int = 1
@export var current_xp: int = 0

var meta_bonuses: Dictionary = {}
var run_bonuses: Dictionary = {}

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	if is_player:
		_apply_meta_progression()
		
# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	pass
#func sum_item_bonus(property_name: String) -> float:
#	var total = 0.0
#	for item in equipped_items:
#		if property_name in item:
#			var value = item.get(property_name)
#			if value != null:
#				total+=value
#	return total

func get_total_strength() -> int:
	return base_data.strength +  (current_level-1)* base_data.strength_gain + int(get_bonus("strength"))
func get_total_intellect() -> int:
	return base_data.intellect +  (current_level-1)*base_data.intellect_gain + int(get_bonus("intellect"))
func get_total_agility() -> int:
	return base_data.agility +  (current_level-1)*base_data.agility_gain + int(get_bonus("agility"))
func get_total_movement_speed() -> int:
	return base_data.movement_speed + get_total_agility()*2 + int(get_bonus("movement_speed"))
	
func get_total_max_health() -> int:
	return base_data.max_health + (current_level-1) * base_data.max_health_gain + int(get_total_strength()*0.1) + int(get_bonus("max_health"))
func get_total_armor()-> int:
	return base_data.armor + int(get_bonus("armor"))
func get_total_resistance()-> int:
	return base_data.resistance + int(get_bonus("resistance"))

func get_total_xp_multiplier() -> float:
	return base_data.xp_multiplier + get_total_intellect()*0.2 + get_bonus("xp_multiplier")
	
func add_xp(amount: int):
	current_xp += ceil(amount*get_total_xp_multiplier())
	while current_xp >= get_required_xp():
		current_xp -= get_required_xp()
		level_up()
	stats_changed.emit()
func get_required_xp() -> int:
	return current_level * 100
func level_up():
	current_level += 1
	stats_changed.emit()
	leveled_up.emit(current_level)
func get_total_attack_damage() -> int:
	var base = base_data.attack_damage
	var scaling = max(get_total_strength()*0.5, get_total_agility()*0.2)
	var result = base + scaling + get_bonus("attack_damage")
	return int(result)
func get_total_magic_damage() -> int:
	var base = base_data.magic_damage
	var scaling = get_total_intellect()
	var result = base + scaling + get_bonus("magic_damage")
	return int(result)
func get_total_attack_speed() -> float:
	var base = base_data.attack_speed
	var scaling = get_total_agility()*0.05
	var result = base + scaling + get_bonus("attack_speed")
	return result
func get_total_crit_chance() -> float:
	return base_data.crit_chance + get_bonus("crit_chance")
#func get_total_life_steal() -> int:
	#return base_data.lifesteal + get_bonus("life_steal")
func get_total_armor_penetration() -> int:
	return base_data.armor_penetration + int(get_bonus("armor_penetration"))
func get_total_resistance_penetration() -> int:
	return base_data.resistance_penetration + int(get_bonus("resistance_penetration"))
func get_total_physical_crit_multiplier() -> float:
	var base = base_data.physical_crit_multiplier
	var scaling = max(get_total_strength()*0.1, get_total_agility()*0.05)
	var result = base + scaling + get_bonus("physical_crit_multiplier")
	return result
func get_total_magic_crit_multiplier() -> float:
	var base = base_data.magic_crit_multiplier
	var scaling = get_total_intellect()*0.2
	var result = base + scaling + get_bonus("magic_crit_multiplier")
	return result
func get_run_gained_stats() -> Dictionary:
	var gained := run_bonuses.duplicate()
	gained["strength"] = gained.get("strength", 0.0) + (current_level - 1) * base_data.strength_gain
	gained["intellect"] = gained.get("intellect", 0.0) + (current_level - 1) * base_data.intellect_gain
	gained["agility"] = gained.get("agility", 0.0) + (current_level - 1) * base_data.agility_gain
	gained["max_health"] = gained.get("max_health", 0.0) + (current_level - 1) * base_data.max_health_gain
	return gained
	
func _apply_meta_progression() -> void:
	meta_bonuses.clear()
	if Engine.has_singleton("MetaProgression") or get_node_or_null("/root/MetaProgression"):
		for stat_name in MetaProgression.permanent_bonuses.keys():
			meta_bonuses[stat_name] = MetaProgression.get_bonus(stat_name)
	stats_changed.emit()

func get_meta_bonus(stat_name: String) -> float:
	return meta_bonuses.get(stat_name, 0.0)
	
func get_bonus(stat_name: String) -> float:
	return run_bonuses.get(stat_name, 0.0) + meta_bonuses.get(stat_name, 0.0)
	
func add_run_bonus(stat_name: String, amount: float) -> void:
	run_bonuses[stat_name] = run_bonuses.get(stat_name, 0.0) + amount
	stats_changed.emit()
