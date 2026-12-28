extends BaseEnemy
class_name ShieldbearerEnemy

enum State { ADVANCE, WINDUP, BASH, COOLDOWN }

@export_group("Shield Settings")
@export var advance_speed_multiplier: float = 0.72
@export var turn_speed: float = 1.6             
@export var shield_arc_deg: float = 120.0
@export var shield_radius: float = 34.0
@export var front_damage_reduction: float = 0.65 
@export var backstab_visual_dot: float = -0.2

@export_group("Bash Settings")
@export var bash_trigger_range: float = 78.0
@export var bash_speed: float = 280.0
@export var windup_duration: float = 0.55
@export var bash_duration: float = 0.22
@export var bash_damage_multiplier: float = 1.2

var _state: State = State.ADVANCE
var _state_timer: float = 0.0
var _facing_dir: Vector2 = Vector2.RIGHT
var _bash_hit_done: bool = false
var _shield_flash_timer: float = 0.0
var _backstab_flash_timer: float = 0.0

func _ready() -> void:
	super._ready()
	queue_redraw()

func _physics_process(delta: float) -> void:
	if _is_dead:
		return
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("Player")
		return

	var needs_redraw := false
	if _shield_flash_timer > 0.0:
		_shield_flash_timer = maxf(0.0, _shield_flash_timer - delta)
		needs_redraw = true
	if _backstab_flash_timer > 0.0:
		_backstab_flash_timer = maxf(0.0, _backstab_flash_timer - delta)
		if _backstab_flash_timer == 0.0 and sprite:
			sprite.modulate = Color.WHITE

	if stun_timer > 0.0:
		stun_timer -= delta
		velocity = Vector2.ZERO
		move_and_slide()
		_update_animation()
		if _state == State.WINDUP or _state == State.BASH:
			_state = State.COOLDOWN
			_state_timer = 0.45
		if needs_redraw:
			queue_redraw()
		return

	_state_timer -= delta

	match _state:
		State.ADVANCE:
			_process_advance(delta)
			needs_redraw = true
		State.WINDUP:
			velocity = Vector2.ZERO
			_update_animation()
			needs_redraw = true
			if _state_timer <= 0.0:
				_bash_hit_done = false
				_state = State.BASH
				_state_timer = bash_duration
		State.BASH:
			_process_bash()
			needs_redraw = true
		State.COOLDOWN:
			velocity = Vector2.ZERO
			_update_animation()
			if _state_timer <= 0.0:
				if sprite:
					sprite.modulate = Color.WHITE
				_state = State.ADVANCE

	if needs_redraw:
		queue_redraw()

func _process_advance(delta: float) -> void:
	var to_player := global_position.direction_to(player.global_position)
	if to_player != Vector2.ZERO:
		var new_angle := lerp_angle(_facing_dir.angle(), to_player.angle(), clampf(turn_speed * delta, 0.0, 1.0))
		_facing_dir = Vector2.from_angle(new_angle)

	_navigate_to(player.global_position, advance_speed_multiplier)
	_update_animation()

	if global_position.distance_to(player.global_position) <= bash_trigger_range:
		_state = State.WINDUP
		_state_timer = windup_duration
		if sprite:
			sprite.modulate = Color(1.0, 0.78, 0.55)

func _process_bash() -> void:
	velocity = _facing_dir * bash_speed
	move_and_slide()
	_update_animation()

	if not _bash_hit_done:
		var dist := global_position.distance_to(player.global_position)
		var to_player := global_position.direction_to(player.global_position)
		var half_arc := deg_to_rad(shield_arc_deg * 0.55)
		if dist <= bash_trigger_range + 15.0 and to_player != Vector2.ZERO and absf(angle_difference(_facing_dir.angle(), to_player.angle())) <= half_arc:
			_deal_bash_damage()

	if _state_timer <= 0.0:
		if sprite:
			sprite.modulate = Color.WHITE
		_state = State.COOLDOWN
		_state_timer = _get_attack_cooldown()

func _deal_bash_damage() -> void:
	_bash_hit_done = true
	var health = player.get_node_or_null("HealthComponent")
	var target_stats = player.get_node_or_null("StatsManager")
	if health and target_stats:
		var result = CombatFormulas.calculate_damage(stats_manager, target_stats, damage_category)
		health.take_damage(int(result.amount * bash_damage_multiplier), result.is_crit)

# Publiczny helper — możesz go też wywołać bezpośrednio ze skryptu pocisku gracza
func is_blocking_from(source_pos: Vector2) -> bool:
	if _is_dead or stun_timer > 0.0:
		return false
	var to_source := global_position.direction_to(source_pos)
	if to_source == Vector2.ZERO:
		return false
	return absf(angle_difference(_facing_dir.angle(), to_source.angle())) <= deg_to_rad(shield_arc_deg * 0.5)

func _on_damaged(amount: int) -> void:
	if _is_dead or not is_instance_valid(player) or amount <= 0:
		return

	if is_blocking_from(player.global_position):
		var refund := clampi(roundi(amount * front_damage_reduction), 0, maxi(0, amount - 1))
		if refund > 0:
			call_deferred("_refund_blocked_damage", refund)
		_shield_flash_timer = 0.16
		queue_redraw()
	else:
		var to_player := global_position.direction_to(player.global_position)
		if to_player != Vector2.ZERO and _facing_dir.dot(to_player) <= backstab_visual_dot:
			_backstab_flash_timer = 0.16
			if sprite:
				sprite.modulate = Color(1.0, 0.9, 0.35)

func _refund_blocked_damage(refund: int) -> void:
	if _is_dead or not health_component:
		return
	if "current_health" in health_component and "max_health" in health_component:
		health_component.current_health = mini(health_component.max_health, health_component.current_health + refund)
		health_component.health_changed.emit(health_component.current_health, health_component.max_health)

func _draw() -> void:
	var half_arc := deg_to_rad(shield_arc_deg * 0.5)
	var center_angle := _facing_dir.angle()
	var color := Color(0.55, 0.85, 1.0, 0.95) if _shield_flash_timer > 0.0 else Color(0.75, 0.82, 0.92, 0.78)
	if _state == State.WINDUP or _state == State.BASH:
		color = Color(1.0, 0.45, 0.25, 0.92)
	var thickness := 7.0 if _shield_flash_timer > 0.0 else 4.5
	draw_arc(Vector2.ZERO, shield_radius, center_angle - half_arc, center_angle + half_arc, 24, color, thickness)
