extends BaseEnemy
class_name Boss

enum State { CHASE, TELEGRAPH, ATTACK, COOLDOWN }
enum AttackType { CHARGE, PROJECTILE_FAN, AOE_BURST }

@export_group("Boss Settings")
@export var charge_speed: float = 550.0
@export var charge_duration: float = 0.8
@export var telegraph_duration: float = 0.9
@export var cooldown_duration: float = 0.1
@export var aoe_radius: float = 370.0
@export var aoe_damage_multiplier: float = 1.4
@export var projectile_count: int = 4
@export var projectile_spread_deg: float = 30.0

@export_group("Scenes & Nodes")
@export var telegraph_line: Line2D

var _state: State = State.CHASE
var _current_attack: AttackType = AttackType.CHARGE
var _last_attack: int = -1
var _state_timer: float = 0.0
var _attack_dir: Vector2 = Vector2.ZERO
var _aoe_draw_progress: float = 0.0
var _aoe_timer: float = 0.0
var _aoe_target_pos: Vector2 = Vector2.ZERO

signal died

func _ready() -> void:
	super._ready()
	if telegraph_line:
		telegraph_line.visible = false
	_state_timer = 1.5

func apply_stun(_duration: float = 0.5) -> void:
	pass

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("Player")
		return

	if damage_cooldown > 0.0:
		damage_cooldown -= delta

	if stun_timer > 0.0:
		stun_timer -= delta
		velocity = Vector2.ZERO
		move_and_slide()
		return
	_state_timer -= delta
	if _aoe_timer> 0.0:
		_aoe_timer -= delta
		queue_redraw()
	
	match _state:
		State.CHASE:
			_process_chase()
		State.TELEGRAPH:
			_process_telegraph()
		State.ATTACK:
			_process_attack()
		State.COOLDOWN:
			velocity = Vector2.ZERO
			_update_animation()
			if _state_timer <= 0.0:
				_state = State.CHASE
				_state_timer = 1.2

	if is_instance_valid(_player_in_contact) and damage_cooldown <= 0.0:
		_deal_contact_damage(_player_in_contact)
		var atk_spd = stats_manager.get_total_attack_speed()
		damage_cooldown = 1.0 / max(0.1, float(atk_spd))

func _process_chase() -> void:
	nav_agent.target_position = player.global_position
	var next_pos: Vector2 = nav_agent.get_next_path_position()
	var direction := Vector2.ZERO
	if not nav_agent.is_navigation_finished() and next_pos.distance_to(global_position) > 2.0:
		direction = global_position.direction_to(next_pos)

	velocity = direction * stats_manager.get_total_movement_speed()
	move_and_slide()
	_update_animation()

	if _state_timer <= 0.0:
		_start_next_attack()

func _start_next_attack() -> void:
	var options: Array[AttackType] = [
		AttackType.CHARGE,
		AttackType.PROJECTILE_FAN,
		AttackType.AOE_BURST
	]
	if _last_attack != -1:
		options.erase(_last_attack)
	_current_attack = options.pick_random()
	_last_attack = _current_attack

	_attack_dir = global_position.direction_to(player.global_position)
	_state = State.TELEGRAPH
	_state_timer = telegraph_duration
	velocity = Vector2.ZERO

	if _current_attack == AttackType.AOE_BURST:
		_aoe_target_pos = player.global_position
	if _current_attack == AttackType.CHARGE and telegraph_line:
		telegraph_line.clear_points()
		telegraph_line.add_point(Vector2.ZERO)
		telegraph_line.add_point(_attack_dir * (charge_speed * charge_duration))
		telegraph_line.visible = true

	if sprite:
		sprite.modulate = Color(1.0, 0.55, 0.55)

func _process_telegraph() -> void:
	velocity = Vector2.ZERO
	_update_animation()
	if _current_attack == AttackType.AOE_BURST:
		_aoe_draw_progress = 1.0 - max(0.0, _state_timer / telegraph_duration)
		queue_redraw()
	if _state_timer <= 0.0:
		if telegraph_line:
			telegraph_line.visible = false
		if sprite:
			sprite.modulate = Color.WHITE
		_enter_attack_state()

func _enter_attack_state() -> void:
	_state = State.ATTACK
	match _current_attack:
		AttackType.CHARGE:
			_state_timer = charge_duration
		AttackType.PROJECTILE_FAN:
			_fire_projectile_fan()
			_state_timer = 0.2
		AttackType.AOE_BURST:
			_do_aoe_burst()
			_state_timer = 0.25

func _process_attack() -> void:
	match _current_attack:
		AttackType.CHARGE:
			velocity = _attack_dir * charge_speed
			move_and_slide()
			_update_animation()
		_:
			velocity = Vector2.ZERO

	if _state_timer <= 0.0:
		_state = State.COOLDOWN
		_state_timer = cooldown_duration

func _fire_projectile_fan() -> void:
	if not attack_scene:
		return
	var base_angle := _attack_dir.angle()

	for i in range(projectile_count):
		var t := 0.0 if projectile_count == 1 else float(i) / float(projectile_count - 1) - 0.5
		var angle := base_angle + deg_to_rad(t * projectile_spread_deg)
		var proj = attack_scene.instantiate()
		proj.global_position = global_position
		proj.direction = Vector2.from_angle(angle)
		proj.damage_category = Enums.DamageCategory.MAGIC
		proj.setup(self, stats_manager)
		get_tree().current_scene.add_child(proj)

func _do_aoe_burst() -> void:
	_aoe_timer = 0.25
	queue_redraw()
	if not is_instance_valid(player):
		return
	if _aoe_target_pos.distance_to(player.global_position) <= aoe_radius:
		var health = player.get_node_or_null("HealthComponent")
		var target_stats = player.get_node_or_null("StatsManager")
		if health and target_stats:
			var result = CombatFormulas.calculate_damage(stats_manager, target_stats, Enums.DamageCategory.HYBRID)
			health.take_damage(int(result.amount * aoe_damage_multiplier), result.is_crit)

func _on_died() -> void:
	died.emit()
	super._on_died()

func _draw() -> void:
	var local_pos:= to_local(_aoe_target_pos)
	if _state == State.TELEGRAPH and _current_attack == AttackType.AOE_BURST:
		draw_circle(local_pos, aoe_radius, Color(1.0, 0.2, 0.2, 0.15))
		draw_circle(local_pos, aoe_radius * _aoe_draw_progress, Color(1.0, 0.2, 0.2, 0.3))
		draw_arc(local_pos, aoe_radius, 0.0, TAU, 48, Color(1.0, 0.2, 0.2, 0.9), 2.5)
	elif _aoe_timer > 0.0:
		var alpha := _aoe_timer / 0.25
		draw_circle(local_pos, aoe_radius, Color(1.0, 0.5, 0.1, 0.45 * alpha))
		draw_arc(local_pos, aoe_radius, 0.0, TAU, 48, Color(1.0, 0.9, 0.3, alpha), 4.0)
