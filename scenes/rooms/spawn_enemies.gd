extends Node2D

@export var enemy_scenes: Array[PackedScene] = []
@export var boss_scene: PackedScene
@export var portal_scene: PackedScene

@onready var spawn_points: Node2D = get_node_or_null("SpawnPoints")
@onready var boss_spawn: Marker2D = get_node_or_null("BossSpawn")
@onready var boss_door: StaticBody2D = get_node_or_null("BossDoor")
@onready var room_area: Area2D = $RoomArea

var _has_spawned: bool = false

func _ready() -> void:
	room_area.body_entered.connect(_on_room_area_body_entered)

func _on_room_area_body_entered(body: Node2D) -> void:
	if _has_spawned or not body.is_in_group("Player"):
		return
	var generator = get_tree().get_first_node_in_group("DungeonGenerator")
	if not generator or not generator.game_ready:
		return
	if not enemy_scenes:
		push_warning("Brak przypisanej scen enemy_scenes w pokoju: " + name)
		return
	
	_has_spawned = true
	_spawn_all_enemies()

func _spawn_all_enemies() -> void:
	for marker in spawn_points.get_children():
		
		if marker is Marker2D:
			var enemy = enemy_scenes.pick_random().instantiate()
			var container = get_tree().get_first_node_in_group("EnemiesContainer")
			if container:
				container.add_child.call_deferred(enemy)
			else:
				get_tree().current_scene.add_child.call_deferred(enemy)
			enemy.set_deferred("global_position", marker.global_position)		
	if boss_spawn and boss_scene:
		var marker = boss_spawn
		var boss = boss_scene.instantiate()
		var container = get_tree().get_first_node_in_group("EnemiesContainer")
		if container:
			container.add_child.call_deferred(boss)
		else:
			get_tree().current_scene.add_child.call_deferred(boss)
		boss.set_deferred("global_position", marker.global_position)
		
		if boss_door:
			boss_door.close_door()
			if boss.has_signal("died"):
				boss.died.connect(func():_on_boss_defeated(boss))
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
