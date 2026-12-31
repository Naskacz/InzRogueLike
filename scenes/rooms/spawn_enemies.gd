extends Node2D

@export var enemy_scenes: Array[PackedScene] = []
@export var boss_scene: PackedScene
@export var portal_scene: PackedScene

@onready var spawn_points: Node2D = get_node_or_null("SpawnPoints")
@onready var boss_spawn: Marker2D = get_node_or_null("BossSpawn")
@onready var boss_door: StaticBody2D = get_node_or_null("BossDoor")
@onready var room_area: Area2D = $RoomArea

@export var hp_scale_per_floor: float = 1
@export var damage_defense_scale_per_floor: float = 1

var _has_spawned: bool = false
var floor_theme: FloorTheme = null

func _ready() -> void:
	room_area.body_entered.connect(_on_room_area_body_entered)

func apply_floor_theme(theme: FloorTheme) -> void:
	floor_theme = theme

func _get_active_enemy_scenes() -> Array[PackedScene]:
	if floor_theme and not floor_theme.enemy_scenes.is_empty():
		return floor_theme.enemy_scenes
	return enemy_scenes

func _on_room_area_body_entered(body: Node2D) -> void:
	if _has_spawned or not body.is_in_group("Player"):
		return
	var generator = get_tree().get_first_node_in_group("DungeonGenerator")
	if not generator or not generator.game_ready:
		return

	var active_enemies := _get_active_enemy_scenes()
	if active_enemies.is_empty() and not (boss_spawn and boss_scene):
		push_warning("Brak przypisanych scen enemy_scenes w pokoju: " + name)
		return

	_has_spawned = true
	_spawn_all_enemies()

func _spawn_all_enemies() -> void:
	var floor_num := _get_current_floor()
	var container = get_tree().get_first_node_in_group("EnemiesContainer")
	var active_enemies := _get_active_enemy_scenes()

	if spawn_points and not active_enemies.is_empty():
		for marker in spawn_points.get_children():
			if marker is Marker2D:
				var enemy = active_enemies.pick_random().instantiate()
				if container:
					container.add_child.call_deferred(enemy)
				else:
					get_tree().current_scene.add_child.call_deferred(enemy)
				enemy.set_deferred("global_position", marker.global_position)
				call_deferred("_scale_enemy_for_floor", enemy, floor_num)

	if boss_spawn and boss_scene:
		var boss = boss_scene.instantiate()
		if container:
			container.add_child.call_deferred(boss)
		else:
			get_tree().current_scene.add_child.call_deferred(boss)
		boss.set_deferred("global_position", boss_spawn.global_position)
		call_deferred("_scale_enemy_for_floor", boss, floor_num)
		if boss_door:
			boss_door.close_door()
		if boss.has_signal("died"):
			boss.died.connect(func(): _on_boss_defeated(boss))

func _on_boss_defeated(boss: Node2D) -> void:
	if boss_door:
		boss_door.open_door()

	if not portal_scene:
		return

	var portal = portal_scene.instantiate()
	portal.global_position = boss.global_position
	var generator = get_tree().get_first_node_in_group("DungeonGenerator")
	if generator and generator.has_method("advance_to_next_floor"):
		portal.entered.connect(generator.advance_to_next_floor)
	get_tree().current_scene.add_child.call_deferred(portal)

func _get_current_floor() -> int:
	var generator = get_tree().get_first_node_in_group("DungeonGenerator")
	if generator and "current_floor" in generator:
		return generator.current_floor
	return 1

func _scale_enemy_for_floor(enemy: Node, floor_num: int) -> void:
	if floor_num <= 1:
		return

	var hp_bonus_mult := (floor_num - 1) * hp_scale_per_floor
	var dmg_def_bonus_mult := (floor_num - 1) * damage_defense_scale_per_floor

	var stats: StatsManager = enemy.get_node_or_null("StatsManager")
	if stats:
		stats.add_run_bonus("attack_damage", stats.get_total_attack_damage() * dmg_def_bonus_mult)
		stats.add_run_bonus("magic_damage", stats.get_total_magic_damage() * dmg_def_bonus_mult)
		stats.add_run_bonus("armor", stats.get_total_armor() * dmg_def_bonus_mult)
		stats.add_run_bonus("resistance", stats.get_total_resistance() * dmg_def_bonus_mult)
		stats.add_run_bonus("max_health", stats.get_total_max_health() * hp_bonus_mult)

	var health = enemy.get_node_or_null("HealthComponent")
	if health and "max_health" in health:
		if stats:
			health.max_health = stats.get_total_max_health()
		else:
			health.max_health = int(round(health.max_health * (1.0 + hp_bonus_mult)))
		if "current_health" in health:
			health.current_health = health.max_health
