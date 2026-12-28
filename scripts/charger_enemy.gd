extends BaseEnemy
class_name ChargerEnemy

enum State { CHASE, TELEGRAPH, CHARGE, STUNNED, COOLDOWN }

@export_group("Charger Settings")
@export var trigger_range: float = 280.0
@export var charge_speed: float = 460.0
@export var charge_duration: float = 0.65
@export var telegraph_duration: float = 0.55
@export var wall_stun_duration: float = 1.2
@export var charge_damage_multiplier: float = 1.3
@export var telegraph_line: Line2D

var _state: State = State.CHASE
var _state_timer: float = 0.0
var _charge_dir: Vector2 = Vector2.RIGHT
var _hit_player: bool = false

func _ready() -> void:
	super._ready()
	if telegraph_line:
		telegraph_line.visible = false
	_state_timer = 0.6

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("Player")
		return

	if stun_timer > 0.0:
		stun_timer -= delta
		_hide_telegraph()
		velocity = Vector2.ZERO
		move_and_slide()
		return

	_state_timer -= delta
	match _state:
		State.CHASE:
			_process_chase()
		State.TELEGRAPH:
			velocity = Vector2.ZERO
			_update_animation()
			if _state_timer <= 0.0:
				_hide_telegraph()
				_hit_player = false
				_state = State.CHARGE
				_state_timer = charge_duration
		State.CHARGE:
			_process_charge()
		State.STUNNED:
			velocity = Vector2.ZERO
			if _state_timer <= 0.0:
				if sprite:
					sprite.modulate = Color.WHITE
				_state = State.CHASE
				_state_timer = 0.5
		State.COOLDOWN:
			velocity = Vector2.ZERO
			_update_animation()
			if _state_timer <= 0.0:
				_state = State.CHASE
				_state_timer = _get_attack_cooldown()

func _process_chase() -> void:
	nav_agent.target_position = player.global_position
	var next_pos: Vector2 = nav_agent.get_next_path_position()
	var dir := Vector2.ZERO
	if not nav_agent.is_navigation_finished() and next_pos.distance_to(global_position) > 2.0:
		dir = global_position.direction_to(next_pos)
	velocity = dir * stats_manager.get_total_movement_speed()
	move_and_slide()
	_update_animation()

	if global_position.distance_to(player.global_position) <= trigger_range and _state_timer <= 0.0:
		var charge_dir := global_position.direction_to(player.global_position)
		_charge_dir = charge_dir if charge_dir != Vector2.ZERO else Vector2.RIGHT
		_state = State.TELEGRAPH
		_state_timer = telegraph_duration
		if telegraph_line:
			telegraph_line.clear_points()
			telegraph_line.add_point(Vector2.ZERO)
			telegraph_line.add_point(_charge_dir * (charge_speed * charge_duration))
			telegraph_line.visible = true
		if sprite:
			sprite.modulate = Color(1.0, 0.5, 0.5)

func _process_charge() -> void:
	velocity = _charge_dir * charge_speed
	move_and_slide()
	_update_animation()

	if not _hit_player and is_instance_valid(_player_in_contact):
		_hit_player_with_charge()
		return

	for i in range(get_slide_collision_count()):
		var collider := get_slide_collision(i).get_collider()
		if collider == player and not _hit_player:
			_hit_player_with_charge()
			return
		elif not (collider is CharacterBody2D):
			_state = State.STUNNED
			_state_timer = wall_stun_duration
			if sprite:
				sprite.modulate = Color(0.55, 0.75, 1.0)
			return

	if _state_timer <= 0.0:
		_state = State.COOLDOWN
		_state_timer = 0.6

func _hit_player_with_charge() -> void:
	_hit_player = true
	var health = player.get_node_or_null("HealthComponent")
	var target_stats = player.get_node_or_null("StatsManager")
	if health and target_stats:
		var result = CombatFormulas.calculate_damage(stats_manager, target_stats, damage_category)
		health.take_damage(int(result.amount * charge_damage_multiplier), result.is_crit)
	_state = State.COOLDOWN
	_state_timer = 0.6

func _hide_telegraph() -> void:
	if telegraph_line:
		telegraph_line.visible = false
	if sprite:
		sprite.modulate = Color.WHITE
