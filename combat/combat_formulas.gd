class_name CombatFormulas

static func create_snapshot(attacker: StatsManager) -> Dictionary:
	return {
		"attack_damage": attacker.get_total_attack_damage(),
		"magic_damage": attacker.get_total_magic_damage(),
		"crit_chance": attacker.get_total_crit_chance(),
		"physical_crit_multiplier": attacker.get_total_physical_crit_multiplier(),
		"magic_crit_multiplier": attacker.get_total_magic_crit_multiplier(),
		"armor_penetration": attacker.get_total_armor_penetration(),
		"resistance_penetration": attacker.get_total_resistance_penetration(),
	}

static func calculate_damage(attacker: StatsManager, defender: StatsManager, category: Enums.DamageCategory) -> Dictionary:
	return calculate_damage_from_snapshot(create_snapshot(attacker), defender, category)

static func calculate_damage_from_snapshot(attacker_data: Dictionary, defender: StatsManager, category: Enums.DamageCategory) -> Dictionary:
	match category:
		Enums.DamageCategory.PHYSICAL:
			return _calculate_physical(attacker_data, defender)
		Enums.DamageCategory.MAGIC:
			return _calculate_magic(attacker_data, defender)
		Enums.DamageCategory.HYBRID:
			return _calculate_hybrid(attacker_data, defender)
		_:
			return {"amount": 0, "is_crit": false, "type": "none"}

static func _calculate_physical(attacker_data: Dictionary, defender: StatsManager) -> Dictionary:
	var dmg: float = float(attacker_data.get("attack_damage", 0))
	var is_crit: bool = randf() <= float(attacker_data.get("crit_chance", 0.0))
	if is_crit:
		dmg *= float(attacker_data.get("physical_crit_multiplier", 1.5))

	var defender_armor: int = defender.get_total_armor()
	var armor_penetration: int = int(attacker_data.get("armor_penetration", 0))
	var effective_armor: int = max(0, defender_armor - armor_penetration)
	var final_dmg: int = max(1, roundi(dmg - effective_armor))

	return {
		"amount": final_dmg,
		"is_crit": is_crit,
		"type": "physical"
	}

static func _calculate_magic(attacker_data: Dictionary, defender: StatsManager) -> Dictionary:
	var dmg: float = float(attacker_data.get("magic_damage", 0))
	var is_crit: bool = randf() <= float(attacker_data.get("crit_chance", 0.0))
	if is_crit:
		dmg *= float(attacker_data.get("magic_crit_multiplier", 1.5))

	var defender_resistance: int = defender.get_total_resistance()
	var resistance_penetration: int = int(attacker_data.get("resistance_penetration", 0))
	var effective_resistance: int = max(0, defender_resistance - resistance_penetration)
	var final_dmg: int = max(1, roundi(dmg - effective_resistance))

	return {
		"amount": final_dmg,
		"is_crit": is_crit,
		"type": "magic"
	}

static func _calculate_hybrid(attacker_data: Dictionary, defender: StatsManager) -> Dictionary:
	var phys_result = _calculate_physical(attacker_data, defender)
	var mag_result = _calculate_magic(attacker_data, defender)

	return {
		"amount": phys_result.amount + mag_result.amount,
		"is_crit": phys_result.is_crit or mag_result.is_crit,
		"is_crit_physical": phys_result.is_crit,
		"is_crit_magic": mag_result.is_crit,
		"type": "hybrid",
		"breakdown": {
			"physical": phys_result.amount,
			"magic": mag_result.amount
		}
	}
