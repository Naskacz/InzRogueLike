extends Node

# Słownik przechowujący stałe bonusy (dziedziczone z podejścia na podejście)
# Klucz = nazwa statystyki, Wartość = skumulowany stały bonus
var permanent_bonuses: Dictionary = {
	"strength": 0.0,
	"intellect": 0.0,
	"agility": 0.0,
	"max_health": 0.0,
	"armor": 0.0,
	"resistance": 0.0,
	"movement_speed": 0.0,
	"attack_damage": 0.0,
	"magic_damage": 0.0,
	"attack_speed": 0.0,
	"life_steal": 0.0,
	"armor_penetration": 0.0,
	"resistance_penetration": 0.0,
	"crit_chance": 0.0,
	"xp_multiplier": 0.0,
}

const RETENTION_RATE: float = 0.5 # 50% zachowywanych statystyk

var death_counter: int = 0

func bank_run_stats(run_gained_stats: Dictionary) -> void:
	for stat_name in run_gained_stats.keys():
		if permanent_bonuses.has(stat_name):
			var gained: float = float(run_gained_stats[stat_name])
			if gained > 0.0:
				permanent_bonuses[stat_name] += gained * RETENTION_RATE

func get_bonus(stat_name: String) -> float:
	return permanent_bonuses.get(stat_name, 0.0)

func reset_all() -> void:
	for key in permanent_bonuses.keys():
		permanent_bonuses[key] = 0.0

func register_death() -> void:
	death_counter+=1
