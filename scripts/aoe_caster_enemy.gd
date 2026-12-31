extends BaseEnemy
class_name AoECasterEnemy

enum State { MOVE, TELEGRAPH, COOLDOWN }

@export_group("AoE Settings")
@export var lock_on_player: bool = true
@export var attack_range: float = 340.0
@export var telegraph_duration: float = 0.85
@export var aoe_radius: float = 85.0
@export var aoe_damage_multiplier: float = 1.0
@export var aoe_color: Color = Color(0.7, 0.25, 1.0)
@export var puddle_scene: PackedScene 
@export var can_be_interrupted: bool =  true

var _state: State = State.MOVE
var _state_timer: float = 0.0
var _aoe_target_pos: Vector2 = Vector2.ZERO
var _aoe_progress: float = 0.0
var _aoe_fx_timer: float = 0.0

func _ready() -> void:
	super._ready()
	_state_timer = randf_range(0.5, 1.2)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("Player")
		return

	if _aoe_fx_timer > 0.0:
		_aoe_fx_timer -= delta
		queue_redraw()

	if stun_timer > 0.0:
		stun_timer -= delta
		if can_be_interrupted:
			if _state == State.TELEGRAPH:
				_state = State.COOLDOWN
				_state_timer = _get_attack_cooldown() * 0.5
				if sprite:
					sprite.modulate = Color.WHITE
				queue_redraw()
			velocity = Vector2.ZERO
			move_and_slide()
			return

	_state_timer -= delta
	match _state:
		State.MOVE:
			_process_move()
		State.TELEGRAPH:
			velocity = Vector2.ZERO
			if sprite and sprite.sprite_frames.has_animation("cast"):
				sprite.play("cast")
			else:
				_update_animation()
			_aoe_progress = 1.0 - max(0.0, _state_timer / max(0.01, telegraph_duration))
			queue_redraw()
			if _state_timer <= 0.0:
				if sprite:
					sprite.modulate = Color.WHITE
				_trigger_aoe()
				_state = State.COOLDOWN
				_state_timer = _get_attack_cooldown()
		State.COOLDOWN:
			velocity = Vector2.ZERO
			_update_animation()
			if _state_timer <= 0.0:
				_state = State.MOVE

func _process_move() -> void:
	var dist := global_position.distance_to(player.global_position)
	if dist > attack_range:
		nav_agent.target_position = player.global_position
		var next_pos: Vector2 = nav_agent.get_next_path_position()
		var dir := Vector2.ZERO
		if not nav_agent.is_navigation_finished() and next_pos.distance_to(global_position) > 2.0:
			dir = global_position.direction_to(next_pos)
		velocity = dir * stats_manager.get_total_movement_speed()
		move_and_slide()
	else:
		velocity = Vector2.ZERO
	_update_animation()

	if dist <= attack_range and _state_timer <= 0.0:
		_aoe_target_pos = player.global_position if lock_on_player else global_position
		_aoe_progress = 0.0
		_state = State.TELEGRAPH
		_state_timer = telegraph_duration
		if sprite:
			sprite.modulate = aoe_color.lightened(0.4)
		queue_redraw()

func _trigger_aoe() -> void:
	_aoe_fx_timer = 0.25
	queue_redraw()

	if is_instance_valid(player) and _aoe_target_pos.distance_to(player.global_position) <= aoe_radius:
		var health = player.get_node_or_null("HealthComponent")
		var target_stats = player.get_node_or_null("StatsManager")
		if health and target_stats:
			var result = CombatFormulas.calculate_damage(stats_manager, target_stats, damage_category)
			health.take_damage(int(result.amount * aoe_damage_multiplier), result.is_crit)

	if puddle_scene:
		var puddle = puddle_scene.instantiate()
		puddle.global_position = _aoe_target_pos
		if puddle.has_method("setup"):
			puddle.setup(self, stats_manager)
		get_tree().current_scene.add_child(puddle)

func _draw() -> void:
	var local_pos := to_local(_aoe_target_pos)
	if _state == State.TELEGRAPH:
		draw_circle(local_pos, aoe_radius, Color(aoe_color.r, aoe_color.g, aoe_color.b, 0.16))
		draw_circle(local_pos, aoe_radius * _aoe_progress, Color(aoe_color.r, aoe_color.g, aoe_color.b, 0.32))
		draw_arc(local_pos, aoe_radius, 0.0, TAU, 40, Color(aoe_color.r, aoe_color.g, aoe_color.b, 0.9), 2.5)
	elif _aoe_fx_timer > 0.0:
		var alpha := _aoe_fx_timer / 0.25
		draw_circle(local_pos, aoe_radius, Color(aoe_color.r, aoe_color.g, aoe_color.b, 0.5 * alpha))
		draw_arc(local_pos, aoe_radius, 0.0, TAU, 40, Color(1.0, 1.0, 1.0, alpha), 3.5)
