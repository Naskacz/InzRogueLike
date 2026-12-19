extends Node2D

@export var enemy_scenes: Array[PackedScene] = []
@export var boss_scene: PackedScene

@onready var spawn_points: Node2D = get_node_or_null("SpawnPoints")
@onready var boss_spawn: Marker2D = get_node_or_null("BossSpawn")
@onready var room_area: Area2D = $RoomArea

var _has_spawned: bool = false

func _ready() -> void:
	room_area.body_entered.connect(_on_room_area_body_entered)

func _on_room_area_body_entered(body: Node2D) -> void:
	if _has_spawned or not body.is_in_group("Player"):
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
			enemy.global_position = marker.global_position
			get_tree().current_scene.add_child.call_deferred(enemy)
	if boss_spawn:
		var marker = boss_spawn
		var boss = boss_scene.instantiate()
		boss.global_position = marker.global_position
		get_tree().current_scene.add_child.call_deferred(boss)
	
