extends BaseEnemy
class_name BomberEnemy

enum State { CHASE, FUSE }

@export_group("Bomber Settings")
@export var trigger_range: float = 70.0
@export var explosion_radius: float = 105.0
@export var fuse_duration: float = 0.75
@export var explosion_damage_multiplier: float = 1.8
@export var speed_multiplier: float = 1.25
@export var damage_other_enemies: bool = true

var _state: State = State.CHASE
var _fuse_timer: float = 0.0
var _has_exploded: bool = false

func _physics_process(delta: float) -> void:
	if _has_exploded:
		return
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("Player")
		return

	if stun_timer > 0.0:
		stun_timer -= delta
		velocity = Vector2.ZERO
		move_and_slide()
		return

	match _state:
		State.CHASE:
			nav_agent.target_position = player.global_position
			var next_pos: Vector2 = nav_agent.get_next_path_position()
			var dir := Vector2.ZERO
			if not nav_agent.is_navigation_finished() and next_pos.distance_to(global_position) > 2.0:
				dir = global_position.direction_to(next_pos)
			velocity = dir * (stats_manager.get_total_movement_speed() * speed_multiplier)
			move_and_slide()
			_update_animation()

			if global_position.distance_to(player.global_position) <= trigger_range:
				_state = State.FUSE
				_fuse_timer = fuse_duration
		State.FUSE:
			velocity = Vector2.ZERO
			_fuse_timer -= delta
			if sprite:
				var flash := sin((1.0 - max(0.0, _fuse_timer / fuse_duration)) * PI * 10.0) > 0.0
				sprite.modulate = Color(1.0, 0.25, 0.25) if flash else Color.WHITE
			queue_redraw()
			if _fuse_timer <= 0.0:
				_explode()

func _explode() -> void:
	if _has_exploded:
		return
	_has_exploded = true

	if is_instance_valid(player) and global_position.distance_to(player.global_position) <= explosion_radius:
		_apply_explosion_damage(player)

	if damage_other_enemies:
		var container = get_tree().get_first_node_in_group("EnemiesContainer")
		if container:
			for child in container.get_children():
				if child != self and child is Node2D and child.global_position.distance_to(global_position) <= explosion_radius:
					_apply_explosion_damage(child)

	_on_died()

func _apply_explosion_damage(target: Node) -> void:
	var health = target.get_node_or_null("HealthComponent")
	var target_stats = target.get_node_or_null("StatsManager")
	if health and target_stats:
		var result = CombatFormulas.calculate_damage(stats_manager, target_stats, damage_category)
		health.take_damage(int(result.amount * explosion_damage_multiplier), result.is_crit)

func _draw() -> void:
	if _state == State.FUSE:
		var progress: float = 1.0 - max(0.0, _fuse_timer / max(0.01, fuse_duration))
		draw_circle(Vector2.ZERO, explosion_radius, Color(1.0, 0.35, 0.1, 0.15))
		draw_circle(Vector2.ZERO, explosion_radius * progress, Color(1.0, 0.35, 0.1, 0.35))
		draw_arc(Vector2.ZERO, explosion_radius, 0.0, TAU, 36, Color(1.0, 0.25, 0.1, 0.95), 2.5)
