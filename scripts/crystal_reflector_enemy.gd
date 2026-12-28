extends BaseEnemy
class_name CrystalReflectorEnemy

enum State { CHASE, CHARGE_AURA, REFLECT_ACTIVE, COOLDOWN }

@export_group("Reflector Settings")
@export var move_speed_multiplier: float = 0.78
@export var aura_charge_duration: float = 0.5
@export var aura_active_duration: float = 1.8
@export var aura_cooldown: float = 4.2
@export var hits_to_trigger_aura: int = 3
@export var melee_break_range: float = 105.0
@export var shatter_stun_duration: float = 1.1
@export var ranged_damage_reduction: float = 0.75
@export var aura_radius: float = 42.0
@export var reflect_shot_cooldown: float = 0.35
@export var reflect_area: Area2D # opcjonalne Area2D przechwytujące pociski z grupy "PlayerProjectile"

var _state: State = State.CHASE
var _state_timer: float = 0.0
var _aura_cooldown_timer: float = 0.0
var _reflect_cd_timer: float = 0.0
var _hits_taken: int = 0
var _aura_rot: float = 0.0

func _ready() -> void:
	super._ready()
	_aura_cooldown_timer = 1.5
	if reflect_area:
		reflect_area.area_entered.connect(_on_reflect_area_entered)

func _physics_process(delta: float) -> void:
	if _is_dead:
		return
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("Player")
		return

	if _aura_cooldown_timer > 0.0:
		_aura_cooldown_timer -= delta
	if _reflect_cd_timer > 0.0:
		_reflect_cd_timer -= delta

	if stun_timer > 0.0:
		stun_timer -= delta
		velocity = Vector2.ZERO
		move_and_slide()
		_update_animation()
		return

	_state_timer -= delta

	match _state:
		State.CHASE:
			_navigate_to(player.global_position, move_speed_multiplier)
			_update_animation()
			if _aura_cooldown_timer <= 0.0:
				_start_aura_charge()
		State.CHARGE_AURA:
			velocity = Vector2.ZERO
			_aura_rot += delta * 4.0
			_update_animation()
			queue_redraw()
			if _state_timer <= 0.0:
				_state = State.REFLECT_ACTIVE
				_state_timer = aura_active_duration
				if sprite:
					sprite.modulate = Color(0.55, 0.95, 1.0)
				queue_redraw()
		State.REFLECT_ACTIVE:
			_navigate_to(player.global_position, move_speed_multiplier * 0.45)
			_aura_rot += delta * 2.2
			_update_animation()
			queue_redraw()
			if _state_timer <= 0.0:
				_end_aura()
		State.COOLDOWN:
			_navigate_to(player.global_position, move_speed_multiplier)
			_update_animation()
			if _state_timer <= 0.0:
				_state = State.CHASE

func _start_aura_charge() -> void:
	_hits_taken = 0
	_state = State.CHARGE_AURA
	_state_timer = aura_charge_duration
	if sprite:
		sprite.modulate = Color(0.75, 0.9, 1.0)
	queue_redraw()

func _end_aura() -> void:
	_state = State.COOLDOWN
	_state_timer = 0.6
	_aura_cooldown_timer = aura_cooldown
	_hits_taken = 0
	if sprite:
		sprite.modulate = Color.WHITE
	queue_redraw()

func _shatter_aura() -> void:
	_end_aura()
	apply_stun(shatter_stun_duration)
	if sprite:
		sprite.modulate = Color(1.0, 0.6, 0.9)

func _on_damaged(amount: int) -> void:
	if _is_dead or not is_instance_valid(player) or amount <= 0:
		return

	var dist := global_position.distance_to(player.global_position)
	if _state == State.REFLECT_ACTIVE:
		if dist <= melee_break_range:
			_shatter_aura()
			return
		var refund := clampi(roundi(amount * ranged_damage_reduction), 0, maxi(0, amount - 1))
		if refund > 0:
			call_deferred("_refund_blocked_damage", refund)
		if _reflect_cd_timer <= 0.0:
			_reflect_cd_timer = reflect_shot_cooldown
			call_deferred("_fire_reflect_shard")
	elif _state == State.CHASE:
		_hits_taken += 1
		if _hits_taken >= hits_to_trigger_aura and _aura_cooldown_timer <= 0.0:
			_start_aura_charge()

func _on_reflect_area_entered(area: Area2D) -> void:
	if _is_dead or _state != State.REFLECT_ACTIVE:
		return
	if area.is_in_group("PlayerProjectile"):
		area.queue_free()
		if _reflect_cd_timer <= 0.0:
			_reflect_cd_timer = reflect_shot_cooldown
			call_deferred("_fire_reflect_shard")

func _fire_reflect_shard() -> void:
	if _is_dead or not attack_scene or not is_instance_valid(player):
		return
	var dir := global_position.direction_to(player.global_position)
	if dir == Vector2.ZERO:
		return
	var proj = attack_scene.instantiate()
	proj.global_position = global_position + dir * 24.0
	if "direction" in proj:
		proj.direction = dir
	if proj.has_method("setup"):
		proj.setup(self, stats_manager)
	if "damage_category" in proj:
		proj.damage_category = damage_category
	get_tree().current_scene.add_child(proj)

func _refund_blocked_damage(refund: int) -> void:
	if _is_dead or not health_component:
		return
	if "current_health" in health_component and "max_health" in health_component:
		health_component.current_health = mini(health_component.max_health, health_component.current_health + refund)
		health_component.health_changed.emit(health_component.current_health, health_component.max_health)

func _draw() -> void:
	if _state != State.CHARGE_AURA and _state != State.REFLECT_ACTIVE:
		return

	var points := PackedVector2Array()
	var sides := 6
	for i in range(sides):
		var angle := _aura_rot + (TAU / float(sides)) * i
		points.append(Vector2.from_angle(angle) * aura_radius)

	if _state == State.CHARGE_AURA:
		var pulse := 0.35 + 0.3 * sin(_aura_rot * 4.0)
		draw_arc(Vector2.ZERO, aura_radius, 0.0, TAU, 32, Color(0.55, 0.9, 1.0, pulse), 2.5)
	else:
		draw_colored_polygon(points, Color(0.25, 0.85, 1.0, 0.16))
		points.append(points[0])
		draw_polyline(points, Color(0.55, 0.98, 1.0, 0.95), 3.0)
