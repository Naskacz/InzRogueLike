extends Node
class_name StatsManager

signal stats_changed
signal leveled_up(new_level: int)

@export var base_data: CharacterStats
@export var is_player: bool = false
@export var current_level: int = 1
@export var current_xp: int = 0

const MAX_MOVEMENT_SPEED: int = 360
const MAX_ATTACK_SPEED: float = 3.0
const MAX_CRIT_CHANCE: float = 0.75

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
	return base_data.strength + (current_level - 1) * base_data.strength_gain + ceili(get_bonus("strength"))

func get_total_intellect() -> int:
	return base_data.intellect + (current_level - 1) * base_data.intellect_gain + ceili(get_bonus("intellect"))

func get_total_agility() -> int:
	return base_data.agility + (current_level - 1) * base_data.agility_gain + ceili(get_bonus("agility"))

func get_total_movement_speed() -> int:
	return mini(MAX_MOVEMENT_SPEED, ceili(base_data.movement_speed + get_total_agility() * 0.5 + get_bonus("movement_speed")))

func get_total_max_health() -> int:
	return ceili(base_data.max_health + (current_level - 1) * base_data.max_health_gain + get_total_strength() * 3.0 + get_bonus("max_health"))

func get_total_armor() -> int:
	return (base_data.armor + ceili(get_bonus("armor")))

func get_total_resistance() -> int:
	return (base_data.resistance + ceili(get_bonus("resistance")))

func get_total_xp_multiplier() -> float:
	return base_data.xp_multiplier + get_total_intellect() * 0.02 + get_bonus("xp_multiplier")
	
func add_xp(amount: int):
	current_xp += ceili(amount*get_total_xp_multiplier())
	while current_xp >= get_required_xp():
		current_xp -= get_required_xp()
		level_up()
	stats_changed.emit()
func get_required_xp() -> int:
	return int(80 * pow(current_level, 1.35))
func level_up():
	current_level += 1
	stats_changed.emit()
	leveled_up.emit(current_level)
func get_total_attack_damage() -> int:
	var scaling = max(get_total_strength() * 0.75, get_total_agility() * 0.5)
	return ceili(base_data.attack_damage + scaling + get_bonus("attack_damage"))

func get_total_magic_damage() -> int:
	return ceili(base_data.magic_damage + get_total_intellect() * 1 + get_bonus("magic_damage"))

func get_total_attack_speed() -> float:
	return minf(MAX_ATTACK_SPEED, (base_data.attack_speed + get_total_agility() * 0.02 + get_bonus("attack_speed")))

func get_total_crit_chance() -> float:
	return minf(MAX_CRIT_CHANCE, base_data.crit_chance + get_bonus("crit_chance"))

func get_total_physical_crit_multiplier() -> float:
	var base = base_data.physical_crit_multiplier
	var scaling = max(get_total_strength()*0.02, get_total_agility()*0.02)
	var result = base + scaling + get_bonus("physical_crit_multiplier")
	return result
	
func get_total_magic_crit_multiplier() -> float:
	var base = base_data.magic_crit_multiplier
	var scaling = get_total_intellect()*0.02
	var result = base + scaling + get_bonus("magic_crit_multiplier")
	return result
	
func get_total_armor_penetration() -> int:
	return ceili(base_data.armor_penetration + get_bonus("armor_penetration"))

func get_total_resistance_penetration() -> int:
	return ceili(base_data.resistance_penetration + get_bonus("resistance_penetration"))

func get_run_gained_stats() -> Dictionary:
	var gained := run_bonuses.duplicate()
	gained["strength"] = gained.get("strength", 0.0) + (current_level - 1) * base_data.strength_gain
	gained["intellect"] = gained.get("intellect", 0.0) + (current_level - 1) * base_data.intellect_gain
	gained["agility"] = gained.get("agility", 0.0) + (current_level - 1) * base_data.agility_gain
	gained["max_health"] = gained.get("max_health", 0.0) + (current_level - 1) * base_data.max_health_gain
	return gained
	
func _apply_meta_progression() -> void:
	meta_bonuses.clear()
	if get_node_or_null("/root/MetaProgression"):
		var class_bonuses: Dictionary = MetaProgression.get_bonuses_for()
		for stat_name in class_bonuses.keys():
			meta_bonuses[stat_name] = float(class_bonuses[stat_name])
	stats_changed.emit()

func get_meta_bonus(stat_name: String) -> float:
	return meta_bonuses.get(stat_name, 0.0)
	
func get_bonus(stat_name: String) -> float:
	return run_bonuses.get(stat_name, 0.0) + meta_bonuses.get(stat_name, 0.0)
	
func add_run_bonus(stat_name: String, amount: float) -> void:
	run_bonuses[stat_name] = run_bonuses.get(stat_name, 0.0) + amount
	stats_changed.emit()

func is_stat_capped(stat_name: String) -> bool:
	match stat_name:
		"movement_speed":
			return get_total_movement_speed() >= MAX_MOVEMENT_SPEED
		"attack_speed":
			return get_total_attack_speed() >= MAX_ATTACK_SPEED - 0.0001
		"crit_chance":
			return get_total_crit_chance() >= MAX_CRIT_CHANCE - 0.0001
		_:
			return false
func get_capped_stats() -> Array[String]:
	var capped: Array[String] = []
	for stat_name in ["movement_speed", "attack_speed", "crit_chance"]:
		if is_stat_capped(stat_name):
			capped.append(stat_name)
	return capped
