extends CharacterBody2D
class_name BaseEnemy

@onready var nav_agent: NavigationAgent2D = $NavigationAgent2D
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var stats_manager = $StatsManager
@onready var health_component = $HealthComponent
@onready var health_bar = get_node_or_null("HealthBar")
@onready var contact_area: Area2D = get_node_or_null("Area2D")

@export var xp_reward: float = 100.0
@export var damage_category: Enums.DamageCategory = Enums.DamageCategory.PHYSICAL
@export var enable_contact_damage: bool = true
@export var attack_scene: PackedScene
@export var post_contact_pause: float = 0.25

var stun_timer: float = 0.0
var player: Node2D = null
var _player_in_contact: Node2D = null
var damage_cooldown: float = 0.0
var _last_hp: int = -1
var _is_dead: bool = false
var _contact_pause_timer: float = 0.0

func _ready() -> void:
	if contact_area:
		contact_area.body_entered.connect(_on_contact_body_entered)
		contact_area.body_exited.connect(_on_contact_body_exited)
	health_component.health_changed.connect(_on_health_changed)
	health_component.died.connect(_on_died)
	health_component.setup(stats_manager.get_total_max_health())
	player = get_tree().get_first_node_in_group("Player")

func _on_health_changed(current, max_hp) -> void:
	if health_bar:
		health_bar.max_value = max_hp
		health_bar.value = current
	if _last_hp >= 0 and current < _last_hp:
		_on_damaged(_last_hp - current)
	_last_hp = current

func _on_damaged(_amount: int) -> void:
	pass

func _physics_process(delta: float) -> void:
	if _is_dead:
		return
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("Player")
		return

	if damage_cooldown > 0.0:
		damage_cooldown -= delta
	if _contact_pause_timer > 0.0:
		_contact_pause_timer = maxf(0.0, _contact_pause_timer - delta)
	if stun_timer > 0.0:
		stun_timer -= delta
		velocity = Vector2.ZERO
		move_and_slide()
		_update_animation()
		return
	if _contact_pause_timer > 0.0:
		velocity = Vector2.ZERO
		move_and_slide()
		_update_animation()
		return
	_navigate_to(player.global_position)
	_update_animation()

	if enable_contact_damage and is_instance_valid(_player_in_contact) and damage_cooldown <= 0.0:
		_deal_contact_damage(_player_in_contact)
		damage_cooldown = _get_attack_cooldown()

func _navigate_to(target_pos: Vector2, speed_multiplier: float = 1.0) -> void:
	nav_agent.target_position = target_pos
	var direction: Vector2 = Vector2.ZERO
	var next_pos: Vector2 = nav_agent.get_next_path_position()
	if not nav_agent.is_navigation_finished() and next_pos.distance_to(global_position) > 2.0:
		direction = global_position.direction_to(next_pos)

	var speed: float = stats_manager.get_total_movement_speed() * speed_multiplier
	velocity = direction * speed
	move_and_slide()

	if direction != Vector2.ZERO and is_on_wall() and get_real_velocity().length() < speed * 0.2:
		var wall_normal := get_wall_normal()
		var slide_dir := Vector2(-wall_normal.y, wall_normal.x)
		if slide_dir.dot(direction) < 0.0:
			slide_dir = -slide_dir
		velocity = slide_dir * speed
		move_and_slide()

func apply_stun(duration: float = 0.5) -> void:
	stun_timer = maxf(stun_timer, duration)

func _on_contact_body_entered(body: Node2D) -> void:
	if body.is_in_group("Player"):
		_player_in_contact = body

func _on_contact_body_exited(body: Node2D) -> void:
	if body == _player_in_contact:
		_player_in_contact = null

func _deal_contact_damage(target: Node2D) -> void:
	var health = target.get_node_or_null("HealthComponent")
	var target_stats = target.get_node_or_null("StatsManager")
	if health and target_stats and stats_manager:
		var result = CombatFormulas.calculate_damage(stats_manager, target_stats, damage_category)
		health.take_damage(result.amount)
		if post_contact_pause > 0.0:
			_contact_pause_timer = post_contact_pause

func _on_died() -> void:
	if _is_dead:
		return
	_is_dead = true
	if is_instance_valid(player):
		var player_stats = player.get_node_or_null("StatsManager")
		if player_stats:
			player_stats.add_xp(xp_reward)
	queue_free()

func _update_animation() -> void:
	if not sprite:
		return
	if velocity.x > 0:
		sprite.play("walk_right")
	elif velocity.x < 0:
		sprite.play("walk_left")
	elif velocity.y > 0:
		sprite.play("walk_down")
	elif velocity.y < 0:
		sprite.play("walk_up")
	else:
		sprite.play("idle")

func _get_attack_cooldown() -> float:
	var atk_spd := maxf(0.1, float(stats_manager.get_total_attack_speed()))
	return 1.0 / atk_spd

func modify_incoming_damage(amount: int, _source_pos: Vector2, _is_ranged: bool = false) -> int:
	return amount
