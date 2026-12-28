extends BaseEnemy
class_name ShadowLeaperEnemy

enum State { STALK, CROUCH_TELEGRAPH, LEAP, RECOVERY }

@export_group("Leap Settings")
@export var leap_min_range: float = 115.0
@export var leap_max_range: float = 340.0
@export var telegraph_duration: float = 0.55
@export var leap_duration: float = 0.34
@export var leap_arc_height: float = 55.0
@export var landing_radius: float = 68.0
@export var recovery_duration: float = 0.65
@export var leap_damage_multiplier: float = 1.25
@export var interrupt_melee_range: float = 110.0
@export_flags_2d_physics var wall_collision_mask: int = 1

var _state: State = State.STALK
var _state_timer: float = 0.0
var _leap_cooldown_timer: float = 0.0
var _leap_start_pos: Vector2 = Vector2.ZERO
var _leap_target_pos: Vector2 = Vector2.ZERO
var _base_sprite_y: float = 0.0
var _landing_fx_timer: float = 0.0

func _ready() -> void:
	super._ready()
	if sprite:
		_base_sprite_y = sprite.position.y
	_leap_cooldown_timer = randf_range(0.5, 1.3)

func _physics_process(delta: float) -> void:
	if _is_dead:
		return
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("Player")
		return

	if _leap_cooldown_timer > 0.0:
		_leap_cooldown_timer -= delta
	if _landing_fx_timer > 0.0:
		_landing_fx_timer = maxf(0.0, _landing_fx_timer - delta)
		queue_redraw()

	if stun_timer > 0.0:
		stun_timer -= delta
		_reset_sprite_height()
		if _state == State.CROUCH_TELEGRAPH or _state == State.LEAP:
			_state = State.RECOVERY
			_state_timer = 0.35
			if sprite:
				sprite.modulate = Color.WHITE
			queue_redraw()
		velocity = Vector2.ZERO
		move_and_slide()
		_update_animation()
		return

	_state_timer -= delta

	match _state:
		State.STALK:
			_process_stalk()
		State.CROUCH_TELEGRAPH:
			velocity = Vector2.ZERO
			_update_animation()
			queue_redraw()
			if _state_timer <= 0.0:
				_enter_leap()
		State.LEAP:
			_process_leap()
		State.RECOVERY:
			velocity = Vector2.ZERO
			_update_animation()
			if _state_timer <= 0.0:
				if sprite:
					sprite.modulate = Color.WHITE
				_state = State.STALK

func _process_stalk() -> void:
	var dist := global_position.distance_to(player.global_position)
	_navigate_to(player.global_position)
	_update_animation()

	if _leap_cooldown_timer <= 0.0 and dist >= leap_min_range and dist <= leap_max_range:
		_start_leap_telegraph()

func _start_leap_telegraph() -> void:
	_leap_start_pos = global_position
	_leap_target_pos = _clamp_target_inside_walls(player.global_position)
	_state = State.CROUCH_TELEGRAPH
	_state_timer = telegraph_duration
	_leap_cooldown_timer = _get_attack_cooldown()
	velocity = Vector2.ZERO
	if sprite:
		sprite.modulate = Color(0.65, 0.4, 1.0)
	queue_redraw()

func _enter_leap() -> void:
	_leap_start_pos = global_position
	_state = State.LEAP
	_state_timer = leap_duration
	if sprite:
		sprite.modulate = Color(0.45, 0.25, 0.85, 0.85)

func _process_leap() -> void:
	var t := clampf(1.0 - _state_timer / maxf(0.01, leap_duration), 0.0, 1.0)
	global_position = _leap_start_pos.lerp(_leap_target_pos, t)
	if sprite:
		sprite.position.y = _base_sprite_y - sin(t * PI) * leap_arc_height
	queue_redraw()

	if _state_timer <= 0.0:
		_reset_sprite_height()
		_do_landing_impact()
		_state = State.RECOVERY
		_state_timer = recovery_duration
		if sprite:
			sprite.modulate = Color(0.85, 0.85, 0.95)

func _do_landing_impact() -> void:
	_landing_fx_timer = 0.25
	queue_redraw()
	if not is_instance_valid(player):
		return
	if global_position.distance_to(player.global_position) <= landing_radius:
		var health = player.get_node_or_null("HealthComponent")
		var target_stats = player.get_node_or_null("StatsManager")
		if health and target_stats:
			var result = CombatFormulas.calculate_damage(stats_manager, target_stats, damage_category)
			health.take_damage(int(result.amount * leap_damage_multiplier), result.is_crit)

func _clamp_target_inside_walls(desired_pos: Vector2) -> Vector2:
	var query := PhysicsRayQueryParameters2D.create(global_position, desired_pos, wall_collision_mask)
	var exclude_list: Array[RID] = [get_rid()]
	if player is CollisionObject2D:
		exclude_list.append(player.get_rid())
	query.exclude = exclude_list

	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var dir := global_position.direction_to(hit.position)
		return hit.position - dir * 20.0
	return desired_pos

func _on_damaged(_amount: int) -> void:
	if _is_dead or not is_instance_valid(player):
		return
	# Uderzenie z bliska przerywa przygotowanie do skoku
	if _state == State.CROUCH_TELEGRAPH and global_position.distance_to(player.global_position) <= interrupt_melee_range:
		apply_stun(0.3)

func _reset_sprite_height() -> void:
	if sprite:
		sprite.position.y = _base_sprite_y

func _on_died() -> void:
	_reset_sprite_height()
	super._on_died()

func _draw() -> void:
	var local_target := to_local(_leap_target_pos)
	if _state == State.CROUCH_TELEGRAPH:
		var progress := clampf(1.0 - _state_timer / maxf(0.01, telegraph_duration), 0.0, 1.0)
		draw_line(Vector2.ZERO, local_target, Color(0.6, 0.3, 1.0, 0.4), 2.0)
		draw_circle(local_target, landing_radius, Color(0.55, 0.2, 0.95, 0.16))
		draw_circle(local_target, landing_radius * progress, Color(0.65, 0.25, 1.0, 0.32))
		draw_arc(local_target, landing_radius, 0.0, TAU, 32, Color(0.8, 0.45, 1.0, 0.9), 2.2)
	elif _state == State.LEAP:
		draw_arc(local_target, landing_radius, 0.0, TAU, 32, Color(0.85, 0.5, 1.0, 0.8), 2.5)
	elif _landing_fx_timer > 0.0:
		var alpha := _landing_fx_timer / 0.25
		draw_circle(Vector2.ZERO, landing_radius, Color(0.65, 0.3, 1.0, 0.45 * alpha))
		draw_arc(Vector2.ZERO, landing_radius, 0.0, TAU, 32, Color(1.0, 0.85, 1.0, alpha), 3.5)
