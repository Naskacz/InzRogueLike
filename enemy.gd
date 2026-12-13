extends CharacterBody2D


@onready var nav_agent: NavigationAgent2D = $NavigationAgent2D
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var stats_manager = $StatsManager
@export var xp_reward: float = 100.0
var damage_category = Enums.DamageCategory.PHYSICAL
var player
var _player_in_contact: Node2D = null
var damage_cooldown = 0
func _ready(): 
	$Area2D.body_entered.connect(_on_contact_body_entered)
	$Area2D.body_exited.connect(_on_contact_body_exited)
	$HealthComponent.health_changed.connect(_on_health_changed)
	$HealthComponent.died.connect(_on_died)
	$HealthComponent.setup($StatsManager.get_total_max_health())
	player = get_tree().get_first_node_in_group("Player")
	
func _on_health_changed(current, max_hp):
	$HealthBar.max_value = max_hp
	$HealthBar.value = current
func _physics_process(_delta: float) -> void:
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("Player")
		return
	# Nawigacja
	nav_agent.target_position = player.global_position
	var direction: Vector2
	var next_pos: Vector2 = nav_agent.get_next_path_position()
	if not nav_agent.is_navigation_finished() and next_pos.distance_to(global_position) > 2.0:
		direction = global_position.direction_to(next_pos)
	var speed = stats_manager.get_total_movement_speed()
	velocity = direction * speed
	move_and_slide()
	if is_on_wall() and get_real_velocity().length() < speed * 0.2:
		var wall_normal := get_wall_normal()
		var slide_dir := Vector2(-wall_normal.y, wall_normal.x)
		if slide_dir.dot(direction) < 0:
			slide_dir = -slide_dir
		velocity = slide_dir * speed
		move_and_slide()
	_update_animation()
	# Zadawanie obrażeń
	if damage_cooldown > 0.0:
		damage_cooldown -= _delta
	if is_instance_valid(_player_in_contact) and damage_cooldown <=0:
		_deal_contact_damage(_player_in_contact)
		var attack_speed = stats_manager.get_total_attack_speed()
		damage_cooldown = 1/float(attack_speed)
	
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
		
func _on_died() -> void:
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
	else: sprite.play("idle")
