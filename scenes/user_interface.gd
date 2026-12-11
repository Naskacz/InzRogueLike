extends CanvasLayer

@onready var health_bar: ProgressBar = $MarginContainer/VBoxContainer/HealthBar
@onready var health_label: Label = $MarginContainer/VBoxContainer/HealthBar/HealthLabel

@onready var attack_damage_value: Label = $MarginContainer/VBoxContainer/StatsPanel/StatsGrid/AttackDamageValue
@onready var defense_value: Label = $MarginContainer/VBoxContainer/StatsPanel/StatsGrid/DefenseValue
@onready var movement_speed_value: Label = $MarginContainer/VBoxContainer/StatsPanel/StatsGrid/MovementSpeedValue
@onready var attack_speed_value: Label = $MarginContainer/VBoxContainer/StatsPanel/StatsGrid/AttackSpeedValue

var _player_stats: Node = null
var _player_health: Node = null

func _ready() -> void:
	await get_tree().process_frame
	_connect_to_player()

func _connect_to_player() -> void:
	var player = get_tree().get_first_node_in_group("Player")
	if not is_instance_valid(player):
		return

	_player_health = player.get_node_or_null("HealthComponent")
	_player_stats = player.get_node_or_null("StatsManager")

	if _player_health:
		_player_health.health_changed.connect(_on_health_changed)
		if "current_health" in _player_health and "max_health" in _player_health:
			_on_health_changed(_player_health.current_health, _player_health.max_health)

	if _player_stats:
		if _player_stats.has_signal("stats_changed"):
			_player_stats.stats_changed.connect(_update_stats_display)
		_update_stats_display()

func _on_health_changed(current: float, max_hp: float) -> void:
	health_bar.max_value = max_hp
	health_bar.value = current
	health_label.text = "%d / %d" % [ceil(current), ceil(max_hp)]

func _update_stats_display() -> void:
	if not is_instance_valid(_player_stats):
		return
	attack_damage_value.text = str(int(_player_stats.get_total_attack_damage())) + "|" + str(int(_player_stats.get_total_magic_damage()))
	defense_value.text = str(int(_player_stats.get_total_armor())) + "|" + str(int(_player_stats.get_total_resistance()))
	movement_speed_value.text = str(int(_player_stats.get_total_movement_speed()))
	attack_speed_value.text = "%.2f" % _player_stats.get_total_attack_speed()
