extends BaseEnemy
class_name RangedEnemy

enum State { MOVE, AIM, COOLDOWN, FLEE }

@export_group("Ranged Settings")
@export var attack_range: float = 280.0
@export var retreat_range: float = 0.0 
@export var telegraph_duration: float = 0.3
@export var projectile_count: int = 1
@export var projectile_spread_deg: float = 15.0
@export var projectile_speed_override: float = 0.0
@export var aim_line: Line2D

@export_group("Flee Settings")
@export var enable_flee: bool = true
@export var only_flee_from_warrior: bool = true
@export var flee_duration: float = 1.1
@export var flee_cooldown: float = 4.0
@export var flee_speed_multiplier: float = 0.55
@export var hit_slow_duration: float = 1.5
@export var hit_slow_multiplier: float = 0.7

var _state: State = State.MOVE
var _state_timer: float = 0.0
var _flee_cooldown_timer: float = 0.0
var _aim_dir: Vector2 = Vector2.RIGHT
var _flee_dir: Vector2 = Vector2.RIGHT
var _hit_slow_timer: float = 0.0

func _ready() -> void:
	super._ready()
	if aim_line:
		aim_line.visible = false
	_state_timer = randf_range(0.3, 0.9)

func _physics_process(delta: float) -> void:
	if _is_dead:
		return
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("Player")
		return

	if _flee_cooldown_timer > 0.0:
		_flee_cooldown_timer -= delta
	if _hit_slow_timer > 0.0:
		_hit_slow_timer = maxf(0.0, _hit_slow_timer - delta)
	if stun_timer > 0.0:
		stun_timer -= delta
		if _state == State.AIM:
			_cancel_aim()
			_state = State.MOVE
			_state_timer = 0.35
		velocity = Vector2.ZERO
		move_and_slide()
		_update_animation()
		return

	_state_timer -= delta

	var dist := global_position.distance_to(player.global_position)

	match _state:
		State.MOVE:
			_process_move(dist)
		State.AIM:
			velocity = Vector2.ZERO
			_update_animation()
			if _state_timer <= 0.0:
				_fire_projectiles()
				_cancel_aim()
				_state = State.COOLDOWN
				_state_timer = _get_attack_cooldown()
		State.COOLDOWN:
			velocity = Vector2.ZERO
			_update_animation()
			if _state_timer <= 0.0:
				_state = State.MOVE
		State.FLEE:
			_process_flee()

func _process_move(dist: float) -> void:
	var slow_mult := hit_slow_multiplier if _hit_slow_timer > 0.0 else 1.0
	if dist > attack_range:
		_navigate_to(player.global_position, slow_mult)
	elif not enable_flee and retreat_range > 0.0 and dist < retreat_range:
		var away := player.global_position.direction_to(global_position)
		velocity = away * (stats_manager.get_total_movement_speed() * 0.8 * slow_mult)
		move_and_slide()
	else:
		velocity = Vector2.ZERO

	_update_animation()

	if dist <= attack_range and _state_timer <= 0.0:
		_start_aim()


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
		_state_timer = 0.5

func _on_damaged(_amount: int) -> void:
	if _is_dead:
		return
	_hit_slow_timer = hit_slow_duration
	if enable_flee:
		_trigger_flee()

func _is_warrior_player() -> bool:
	if not only_flee_from_warrior:
		return true
	return MetaProgression.current_class == "warrior"

func _trigger_flee() -> void:
	if not is_instance_valid(player) or not _is_warrior_player():
		return
	if _state == State.FLEE or _flee_cooldown_timer > 0.0:
		return

	_cancel_aim()
	_state = State.FLEE
	_state_timer = flee_duration
	_flee_cooldown_timer = flee_cooldown
	_flee_dir = _pick_flee_direction()
	if sprite:
		sprite.modulate = Color(0.75, 0.9, 1.0)

func _pick_flee_direction() -> Vector2:
	var away := player.global_position.direction_to(global_position)
	if away == Vector2.ZERO:
		away = Vector2.RIGHT
	for angle_deg in [0.0, 55.0, -55.0, 95.0, -95.0, 140.0, -140.0]:
		var candidate := away.rotated(deg_to_rad(angle_deg))
		if not test_move(global_transform, candidate * 28.0):
			return candidate
	return away

func _start_aim() -> void:
	var dir := global_position.direction_to(player.global_position)
	_aim_dir = dir if dir != Vector2.ZERO else Vector2.RIGHT
	_state = State.AIM
	_state_timer = telegraph_duration
	velocity = Vector2.ZERO

	if aim_line:
		aim_line.clear_points()
		aim_line.add_point(Vector2.ZERO)
		aim_line.add_point(_aim_dir * attack_range)
		aim_line.visible = true
	if sprite:
		sprite.modulate = Color(1.0, 0.7, 0.4)

func _cancel_aim() -> void:
	if aim_line:
		aim_line.visible = false
	if sprite:
		sprite.modulate = Color.WHITE

func _fire_projectiles() -> void:
	if not attack_scene:
		return
	var base_angle := _aim_dir.angle()
	for i in range(projectile_count):
		var t := 0.0 if projectile_count == 1 else float(i) / float(projectile_count - 1) - 0.5
		var angle := base_angle + deg_to_rad(t * projectile_spread_deg)
		var proj = attack_scene.instantiate()
		proj.global_position = global_position
		proj.direction = Vector2.from_angle(angle)
		proj.rotation = angle
		proj.setup(self, stats_manager)
		proj.damage_category = damage_category
		if projectile_speed_override > 0.0 and "speed" in proj:
			proj.speed = projectile_speed_override
		get_tree().current_scene.add_child(proj)
