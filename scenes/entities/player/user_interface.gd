extends CanvasLayer

@onready var health_bar: ProgressBar = %HealthBar
@onready var health_label: Label = %HealthLabel
@onready var full_stats_panel: Control = %FullStats
@onready var xp_bar: ProgressBar = %XPBar

@onready var death_screen: Control = %DeathScreen
@onready var pause_menu: Control = %PauseMenu
@onready var level_up_screen: Control = %LevelUpScreen
@onready var card_buttons: Array[Button] = [%Card1, %Card2, %Card3]
#FullStats
@onready var strength: Label = %strength
@onready var intellect: Label = %intellect
@onready var agility: Label = %agility
@onready var movement_speed: Label = %movement_speed
@onready var max_health: Label = %max_health
@onready var armor: Label = %armor
@onready var resistance: Label = %resistance
@onready var current_level: Label = %current_level
@onready var current_xp: Label = %current_xp
@onready var required_xp: Label = %required_xp
@onready var xp_multiplier: Label = %xp_multiplier
@onready var attack_damage: Label = %attack_damage
@onready var magic_damage: Label = %magic_damage
@onready var attack_speed: Label = %attack_speed
@onready var crit_chance: Label = %crit_chance
@onready var armor_penetration: Label = %armor_penetration
@onready var resistance_penetration: Label = %resistance_penetration
@onready var physical_crit_multiplier: Label = %physical_crit_multiplier
@onready var magic_crit_multiplier: Label = %magic_crit_multiplier
#BasicStats
@onready var attack_damage_value: Label = %AttackDamageValue
@onready var defense_value: Label = %DefenseValue
@onready var movement_speed_value: Label = %MovementSpeedValue
@onready var attack_speed_value: Label = %AttackSpeedValue

@onready var death_counter_label: Label = %DeathCounter
@onready var dungeon_level_label: Label = %DungeonLevel
@onready var saved_stats_label: RichTextLabel = %SavedStats
@onready var dungeon_completed: ColorRect = %DungeonCompleted


const STAT_DISPLAY: Array[Dictionary] = [
	{ "stat": "strength", "title": "Strength", "is_float": false },
	{ "stat": "intellect", "title": "Intellect", "is_float": false },
	{ "stat": "agility", "title": "Agility", "is_float": false },
	{ "stat": "max_health", "title": "Max Health", "is_float": false },
	{ "stat": "armor", "title": "Armor", "is_float": false },
	{ "stat": "resistance", "title": "Resistance", "is_float": false },
	{ "stat": "attack_damage", "title": "Attack Damage", "is_float": false },
	{ "stat": "magic_damage", "title": "Magic Damage", "is_float": false },
	{ "stat": "attack_speed", "title": "Attack Speed", "is_float": true },
	{ "stat": "movement_speed", "title": "Movement Speed", "is_float": false },
	{ "stat": "crit_chance", "title": "Crit Chance", "is_float": true },
	{ "stat": "physical_crit_multiplier", "title": "Physical Crit Multiplier", "is_float": true },
	{ "stat": "magic_crit_multiplier", "title": "Magic Crit Multiplier", "is_float": true },
	{ "stat": "armor_penetration", "title": "Armor Penetration", "is_float": false },
	{ "stat": "resistance_penetration", "title": "Resistance Penetration", "is_float": false },
	{ "stat": "xp_multiplier", "title": "XP Multiplier", "is_float": true },
]

var _player_stats: Node = null
var _player_health: Node = null
var _is_dead: bool = false
var _current_choices: Array[Dictionary] = []
var _pending_level_ups: int = 0

func _ready() -> void:
	_reset_ui_state()
	
	%RestartButton.pressed.connect(_on_restart_pressed)
	%QuitButton.pressed.connect(_on_quit_pressed)
	%ResumeButton.pressed.connect(_toggle_pause)
	%PauseRestartButton.pressed.connect(_on_restart_pressed)
	%PauseQuitButton.pressed.connect(_on_quit_pressed)
	%PauseMainMenuButton.pressed.connect(_on_main_menu_pressed)
	%MainMenuButton.pressed.connect(_on_main_menu_pressed)
	%CompletedRestartButton.pressed.connect(_on_restart_pressed)
	%CompletedMainMenuButton.pressed.connect(_on_main_menu_pressed)
	%CompletedQuitButton.pressed.connect(_on_quit_pressed)
	
	for i in range(card_buttons.size()):
		card_buttons[i].pressed.connect(_on_card_pressed.bind(i))
		
	await get_tree().process_frame
	var player = get_tree().get_first_node_in_group("Player")
	if is_instance_valid(player):
		bind_player(player)
	var generator = get_tree().get_first_node_in_group("DungeonGenerator")
	if generator:
		if generator.has_signal("floor_changed"):
			generator.floor_changed.connect(_on_floor_changed)
		if "current_floor" in generator:
			_on_floor_changed(generator.current_floor)
func _on_floor_changed(new_floor: int) -> void:
	dungeon_level_label.text = "Floor: %d" % new_floor
func _reset_ui_state() -> void:
	_is_dead = false
	_pending_level_ups = 0
	_current_choices.clear()
	level_up_screen.visible = false
	full_stats_panel.visible = false
	death_screen.visible = false
	pause_menu.visible = false
	get_tree().paused = false

func bind_player(player: Node) -> void:
	_reset_ui_state()
	_player_health = player.get_node_or_null("HealthComponent")
	_player_stats = player.get_node_or_null("StatsManager")
	if _player_health:
		if not _player_health.health_changed.is_connected(_on_health_changed):
			_player_health.health_changed.connect(_on_health_changed)
		if _player_health.has_signal("died") and not _player_health.died.is_connected(_on_player_died):
			_player_health.died.connect(_on_player_died)
		if "current_health" in _player_health and "max_health" in _player_health:
			_on_health_changed(_player_health.current_health, _player_health.max_health)

	if _player_stats:
		if _player_stats.has_signal("stats_changed") and not _player_stats.stats_changed.is_connected(_update_all_stats):
			_player_stats.stats_changed.connect(_update_all_stats)
		if _player_stats.has_signal("leveled_up") and not _player_stats.leveled_up.is_connected(_on_player_leveled_up):
			_player_stats.leveled_up.connect(_on_player_leveled_up)
		_update_stats_display()
		_update_all_stats()
		_update_death_counter(MetaProgression.get_deaths())
func _on_player_leveled_up(_new_level: int) -> void:
	if _is_dead:
		return
	if is_instance_valid(_player_stats) and is_instance_valid(_player_health):
		var new_max_hp: int = _player_stats.get_total_max_health()
		var level_diff: int = max(0, new_max_hp - _player_health.max_health)
		if level_diff > 0:
			_player_health.max_health = new_max_hp
			_player_health.current_health += level_diff
			_on_health_changed(_player_health.current_health, _player_health.max_health)
	_pending_level_ups +=1
	
	if not level_up_screen.visible:
		_show_next_level_up_screen()

func _show_next_level_up_screen() -> void:
	full_stats_panel.visible = false
	pause_menu.visible = false
	
	var excluded: Array[String] = []
	if is_instance_valid(_player_stats) and _player_stats.base_data:
		excluded = _player_stats.base_data.excluded_upgrades
		
	_current_choices = UpgradePool.roll_three_upgrades(excluded, _player_stats)
	
	for i in range(card_buttons.size()):
		var btn: Button = card_buttons[i]
		var choice: Dictionary = _current_choices[i]
		
		var value_str: String = ("+%.2f" % choice["value"]) if choice["is_float"] else ("+%d" % int(choice["value"]))
		btn.text = "[%s]\n\n%s\n%s" % [choice["rarity_name"].to_upper(), choice["title"], value_str]
		btn.modulate = choice["color"]
	
	level_up_screen.visible = true
	get_tree().paused = true

func _on_card_pressed(card_index: int) -> void:
	if card_index < 0 or card_index >= _current_choices.size():
		return
		
	var chosen: Dictionary = _current_choices[card_index]
	
	if is_instance_valid(_player_stats):
		var old_max_hp: int = _player_stats.get_total_max_health()
		_player_stats.add_run_bonus(chosen["stat"], chosen["value"])
		
		var new_max_hp: int = _player_stats.get_total_max_health()
		if new_max_hp > old_max_hp and is_instance_valid(_player_health):
			var diff: float = float(new_max_hp - old_max_hp)
			if "max_health" in _player_health and "current_health" in _player_health:
				_player_health.max_health = new_max_hp
				_player_health.current_health += diff
				_on_health_changed(_player_health.current_health, _player_health.max_health)
	_pending_level_ups -= 1
	if _pending_level_ups > 0:
		_show_next_level_up_screen()
	else: 
		level_up_screen.visible = false
		get_tree().paused = false
	
func _unhandled_input(event: InputEvent) -> void:
	if level_up_screen.visible or _is_dead:
		return
	if event.is_action_pressed("pause_game") and not _is_dead:
		_toggle_pause()
		get_viewport().set_input_as_handled()

func _input(event: InputEvent) -> void:
	if _is_dead:
		return
	if event.is_action_pressed("toggle_stats"):
		full_stats_panel.visible = true
		_update_stats_display()
		get_viewport().set_input_as_handled()
	elif event.is_action_released("toggle_stats"):
		full_stats_panel.visible = false
		get_viewport().set_input_as_handled()

func _toggle_pause() -> void:
	var new_pause_state := not get_tree().paused
	get_tree().paused = new_pause_state
	pause_menu.visible = new_pause_state
	if new_pause_state:
		full_stats_panel.visible = false
		
func _on_player_died() -> void:
	_is_dead = true
	var old_bonuses: Dictionary = _player_stats.meta_bonuses.duplicate() if _player_stats != null else {}
	MetaProgression.register_death()
	_update_death_counter(MetaProgression.get_deaths())
	var new_bonuses: Dictionary = MetaProgression.get_bonuses_for()
	_update_saved_stats_label(old_bonuses, new_bonuses)
	full_stats_panel.visible = false
	pause_menu.visible = false
	death_screen.visible = true
	level_up_screen.visible = false
	get_tree().paused = true

func _update_saved_stats_label(old_bonuses: Dictionary, new_bonuses: Dictionary) -> void:
	saved_stats_label.bbcode_enabled = true
	var lines: PackedStringArray = []

	for entry in STAT_DISPLAY:
		var stat_name: String = entry["stat"]
		var is_float: bool = entry["is_float"]
		var old_val: float = float(old_bonuses.get(stat_name, 0.0))
		var new_val: float = float(new_bonuses.get(stat_name, 0.0))
		var added_val: float = maxf(0.0, snappedf(new_val - old_val, 0.001))

		var old_text := _format_bonus_value(old_val, is_float)
		if added_val > 0.0:
			var added_text := _format_bonus_value(added_val, is_float)
			lines.append("%s: %s [color=#7CFC00] + %s[/color]" % [entry["title"], old_text, added_text])
		else:
			lines.append("%s: %s + 0" % [entry["title"], old_text])

	saved_stats_label.text = "\n".join(lines)

func _format_bonus_value(value: float, is_float: bool) -> String:
	var rounded := snappedf(value, 0.001)
	if is_zero_approx(rounded):
		return "0"
	if not is_float and is_equal_approx(rounded, round(rounded)):
		return str(roundi(rounded))
	return str(rounded)

func _update_death_counter(value: int) -> void:
	death_counter_label.text = "deaths: " + str(value)
	
func _on_restart_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()
	
func _on_main_menu_pressed() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/character_selection.tscn")
	
func _on_quit_pressed() -> void:
	get_tree().quit()
	
func _on_health_changed(current: float, max_hp: float) -> void:
	health_bar.max_value = max_hp
	health_bar.value = current
	health_label.text = "%d / %d" % [ceil(current), ceil(max_hp)]

func _update_stats_display() -> void:
	if not is_instance_valid(_player_stats):
		return
	if is_instance_valid(xp_bar):
		xp_bar.max_value = _player_stats.get_required_xp()
		xp_bar.value = _player_stats.current_xp
	attack_damage_value.text = str(int(_player_stats.get_total_attack_damage())) + "|" + str(int(_player_stats.get_total_magic_damage()))
	defense_value.text = str(int(_player_stats.get_total_armor())) + "|" + str(int(_player_stats.get_total_resistance()))
	movement_speed_value.text = str(int(_player_stats.get_total_movement_speed()))
	attack_speed_value.text = "%.2f" % _player_stats.get_total_attack_speed()
	
func _update_all_stats() -> void:
	if not is_instance_valid(_player_stats):
		return
	_update_stats_display()
	strength.text = "strength: " + str(int(_player_stats.get_total_strength()))
	intellect.text = "intellect: " + str(int(_player_stats.get_total_intellect()))
	agility.text = "agility: " + str(int(_player_stats.get_total_agility()))
	movement_speed.text = "movement speed: " + str(int(_player_stats.get_total_movement_speed()))
	max_health.text = "max health: " + str(int(_player_stats.get_total_max_health()))
	armor.text = "armor: " + str(int(_player_stats.get_total_armor()))
	resistance.text = "resistance: " + str(int(_player_stats.get_total_resistance()))
	current_level.text = "current level: " + str(int(_player_stats.current_level))
	current_xp.text = "current xp: " + str(int(_player_stats.current_xp))
	required_xp.text = "required xp: " + str(int(_player_stats.get_required_xp()))
	xp_multiplier.text = "xp multiplier: %.2f" % _player_stats.get_total_xp_multiplier()
	attack_damage.text = "attack damage: " + str(round(_player_stats.get_total_attack_damage()))
	magic_damage.text = "magic damage: " + str(int(_player_stats.get_total_magic_damage()))
	attack_speed.text = "attack speed: %.2f" % _player_stats.get_total_attack_speed()
	armor_penetration.text = "armor penetration: " + str(int(_player_stats.get_total_armor_penetration()))
	resistance_penetration.text = "resistance penetration: " + str(int(_player_stats.get_total_resistance_penetration()))
	crit_chance.text = "crit chance: %.2f" % _player_stats.get_total_crit_chance()
	physical_crit_multiplier.text = "physical crit multiplier: %.2f" % _player_stats.get_total_physical_crit_multiplier()
	magic_crit_multiplier.text = "magic crit multiplier: %.2f" % _player_stats.get_total_magic_crit_multiplier()

func show_dungeon_completed(text: String = "Dungeon finished!") -> void:
	var profession = null
	match _player_stats.base_data.profession:
		1: profession = "warrior"
		2: profession = "mage"
		3: profession = "hunter"
	if profession:
		MetaProgression.reset_class_stats(profession)
	full_stats_panel.visible = false
	pause_menu.visible = false
	death_screen.visible = false
	level_up_screen.visible = false
	dungeon_completed.visible = true
	get_tree().paused = true
	
	
