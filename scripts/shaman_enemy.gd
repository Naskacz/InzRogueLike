extends BaseEnemy
class_name ShamanEnemy

enum State { POSITION, CHANNEL_HEAL, CHANNEL_SUMMON, FLEE, COOLDOWN }

@export_group("Shaman Settings")
@export var preferred_range: float = 250.0
@export var channel_duration: float = 0.95
@export var heal_radius: float = 200.0
@export var heal_amount: int = 25
@export var max_heal_targets: int = 3
@export var interrupt_melee_range: float = 120.0

@export_group("Summon Settings")
@export var summon_scene: PackedScene
@export var summon_count: int = 2
@export var max_summons: int = 1
@export var summon_radius: float = 56.0
@export var kill_summons_on_death: bool = false
@export_flags_2d_physics var wall_collision_mask: int = 1

@export_group("Flee Settings")
@export var flee_duration: float = 1.0
@export var flee_cooldown: float = 4.5
@export var flee_speed_multiplier: float = 0.55
@export var hit_slow_duration: float = 1.5
@export var hit_slow_multiplier: float = 0.7

var _state: State = State.POSITION
var _state_timer: float = 0.0
var _action_cd_timer: float = 0.0
var _flee_cd_timer: float = 0.0
var _flee_dir: Vector2 = Vector2.RIGHT
var _heal_targets: Array[Node2D] = []
var _alive_summons: Array[Node] = []
var _hit_slow_timer: float = 0.0
var _total_summoned: int = 0

func _ready() -> void:
	super._ready()
	_action_cd_timer = randf_range(0.8, 1.6)

func _physics_process(delta: float) -> void:
	if _is_dead:
		return
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("Player")
		return

	if _action_cd_timer > 0.0:
		_action_cd_timer -= delta
	if _flee_cd_timer > 0.0:
		_flee_cd_timer -= delta
	if _hit_slow_timer > 0.0:
		_hit_slow_timer = maxf(0.0, _hit_slow_timer - delta)
	if stun_timer > 0.0:
		stun_timer -= delta
		velocity = Vector2.ZERO
		move_and_slide()
		_update_animation()
		return

	_state_timer -= delta
	var dist := global_position.distance_to(player.global_position)

	match _state:
		State.POSITION:
			_process_position(dist)
		State.CHANNEL_HEAL:
			velocity = Vector2.ZERO
			sprite.play("cast")
			queue_redraw()
			if _state_timer <= 0.0:
				_finish_heal()
				_enter_cooldown()
		State.CHANNEL_SUMMON:
			velocity = Vector2.ZERO
			sprite.play("cast")
			queue_redraw()
			if _state_timer <= 0.0:
				_finish_summon()
				_enter_cooldown()
		State.FLEE:
			_process_flee()
		State.COOLDOWN:
			velocity = Vector2.ZERO
			_update_animation()
			if _state_timer <= 0.0:
				_state = State.POSITION

func _process_position(dist: float) -> void:
	if dist > preferred_range + 45.0:
		var slow_mult := hit_slow_multiplier if _hit_slow_timer > 0.0 else 1.0
		_navigate_to(player.global_position, slow_mult)
	else:
		velocity = Vector2.ZERO
	_update_animation()

	if _action_cd_timer <= 0.0:
		_try_start_action()



func _try_start_action() -> void:
	_prune_summons()
	var injured := _find_injured_allies()
	if not injured.is_empty():
		_heal_targets = injured
		_state = State.CHANNEL_HEAL
		_state_timer = channel_duration
		if sprite:
			sprite.modulate = Color(0.55, 1.0, 0.65)
		queue_redraw()
		return

	if summon_scene and _total_summoned < max_summons:
		_state = State.CHANNEL_SUMMON
		_state_timer = channel_duration
		if sprite:
			sprite.modulate = Color(0.85, 0.55, 1.0)
		queue_redraw()
		return

	_action_cd_timer = 0.6

func _find_injured_allies() -> Array[Node2D]:
	var result: Array[Node2D] = []
	var container = get_tree().get_first_node_in_group("EnemiesContainer")
	if not container:
		return result

	for child in container.get_children():
		if child == self or not (child is Node2D):
			continue
		if child.global_position.distance_to(global_position) > heal_radius:
			continue
		var hc = child.get_node_or_null("HealthComponent")
		if hc and "current_health" in hc and "max_health" in hc and hc.current_health < hc.max_health:
			result.append(child)
			if result.size() >= max_heal_targets:
				break
	return result

func _finish_heal() -> void:
	for ally in _heal_targets:
		if not is_instance_valid(ally):
			continue
		var hc = ally.get_node_or_null("HealthComponent")
		if not hc:
			continue
		if hc.has_method("heal"):
			hc.heal(heal_amount)
		elif "current_health" in hc and "max_health" in hc:
			hc.current_health = mini(hc.max_health, hc.current_health + heal_amount)
			hc.health_changed.emit(hc.current_health, hc.max_health)
	_heal_targets.clear()

func _finish_summon() -> void:
	if not summon_scene:
		return
	var to_spawn := mini(summon_count, max_summons - _total_summoned)
	if to_spawn <= 0:
		return
	var container = get_tree().get_first_node_in_group("EnemiesContainer")
	var parent_node: Node = container if container else get_tree().current_scene

	for i in range(to_spawn):
		var angle := (TAU / float(maxi(1, to_spawn))) * i + randf_range(-0.35, 0.35)
		var desired_pos := global_position + Vector2.from_angle(angle) * summon_radius
		var spawn_pos := _validate_spawn_pos(desired_pos)
		var minion = summon_scene.instantiate()
		parent_node.add_child.call_deferred(minion)
		minion.set_deferred("global_position", spawn_pos)
		_alive_summons.append(minion)
		_total_summoned += 1

func _validate_spawn_pos(desired_pos: Vector2) -> Vector2:
	var query := PhysicsRayQueryParameters2D.create(global_position, desired_pos, wall_collision_mask)
	query.exclude = [get_rid()]
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var dir := global_position.direction_to(hit.position)
		return hit.position - dir * 16.0
	return desired_pos

func _prune_summons() -> void:
	_alive_summons = _alive_summons.filter(func(s): return is_instance_valid(s) and not s.is_queued_for_deletion())

func _enter_cooldown() -> void:
	if sprite:
		sprite.modulate = Color.WHITE
	_action_cd_timer = _get_attack_cooldown()
	_state = State.COOLDOWN
	_state_timer = 0.45
	queue_redraw()

func _on_damaged(_amount: int) -> void:
	if _is_dead or not is_instance_valid(player):
		return
	_hit_slow_timer = hit_slow_duration
	var dist := global_position.distance_to(player.global_position)
	if (_state == State.CHANNEL_HEAL or _state == State.CHANNEL_SUMMON) and dist <= interrupt_melee_range:
		_heal_targets.clear()
		if sprite:
			sprite.modulate = Color.WHITE
		_action_cd_timer = _get_attack_cooldown() * 0.7
		_state = State.POSITION
		queue_redraw()
		apply_stun(0.3)
		_trigger_flee()
	elif _state == State.POSITION or _state == State.COOLDOWN:
		_trigger_flee()

func _trigger_flee() -> void:
	if _state == State.FLEE or _flee_cd_timer > 0.0:
		return
	_heal_targets.clear()
	_state = State.FLEE
	_state_timer = flee_duration
	_flee_cd_timer = flee_cooldown
	_flee_dir = _pick_flee_direction()
	if sprite:
		sprite.modulate = Color(0.75, 0.9, 1.0)
	queue_redraw()

func _process_flee() -> void:
	if is_on_wall() or test_move(global_transform, _flee_dir * 20.0):
		_flee_dir = _pick_flee_direction()
	else:
		var away := player.global_position.direction_to(global_position)
		if away != Vector2.ZERO:
			_flee_dir = _flee_dir.lerp(away, 0.08).normalized()

	velocity = _flee_dir * (stats_manager.get_total_movement_speed() * flee_speed_multiplier)
	move_and_slide()
	_update_animation()

	if _state_timer <= 0.0:
		if sprite:
			sprite.modulate = Color.WHITE
		_state = State.COOLDOWN
		_state_timer = 0.4

func _pick_flee_direction() -> Vector2:
	var away := player.global_position.direction_to(global_position)
	if away == Vector2.ZERO:
		away = Vector2.RIGHT
	for angle_deg in [0.0, 55.0, -55.0, 95.0, -95.0, 140.0, -140.0]:
		var candidate := away.rotated(deg_to_rad(angle_deg))
		if not test_move(global_transform, candidate * 28.0):
			return candidate
	return away

func _on_died() -> void:
	if kill_summons_on_death:
		for minion in _alive_summons:
			if is_instance_valid(minion):
				minion.queue_free()
	_alive_summons.clear()
	_heal_targets.clear()
	super._on_died()

func _draw() -> void:
	if _state == State.CHANNEL_HEAL:
		var progress := clampf(1.0 - _state_timer / maxf(0.01, channel_duration), 0.0, 1.0)
		draw_arc(Vector2.ZERO, heal_radius * progress, 0.0, TAU, 36, Color(0.3, 1.0, 0.5, 0.65), 2.5)
		for ally in _heal_targets:
			if is_instance_valid(ally):
				draw_line(Vector2.ZERO, to_local(ally.global_position), Color(0.35, 1.0, 0.55, 0.85), 3.0)
	elif _state == State.CHANNEL_SUMMON:
		var progress := clampf(1.0 - _state_timer / maxf(0.01, channel_duration), 0.0, 1.0)
		draw_circle(Vector2.ZERO, summon_radius * progress, Color(0.7, 0.3, 1.0, 0.18))
		draw_arc(Vector2.ZERO, summon_radius, 0.0, TAU, 32, Color(0.85, 0.45, 1.0, 0.9), 2.5)
