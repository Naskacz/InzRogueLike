extends CharacterBody2D

@onready var stats_manager = $StatsManager
@onready var sprite = $AnimatedSprite2D
var _cooldown: float = 0.0
var _is_dead: bool = false

func _ready():
	if GameManager.selected_stats:
		stats_manager.base_data = GameManager.selected_stats
	$HealthComponent.setup(stats_manager.get_total_max_health())
	$HealthComponent.died.connect(_on_died)
	if stats_manager.base_data and stats_manager.base_data.character_animations:
		sprite.sprite_frames = stats_manager.base_data.character_animations
		$AnimatedSprite2D.scale = stats_manager.base_data.sprite_scale
		sprite.play("idle")
	var ui = get_tree().get_first_node_in_group("UserInterface")
	if ui: 
		ui.bind_player(self)

func _physics_process(_delta):
	var dir := Vector2.ZERO
	dir.x = Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left")
	dir.y = Input.get_action_strength("ui_down") - Input.get_action_strength("ui_up")

	if dir.length() > 0:
		var current_speed = stats_manager.get_total_movement_speed()
		velocity = dir.normalized() * current_speed
		move_and_slide()
		_update_animation(dir)
	else:
		sprite.play("idle")
		velocity = Vector2.ZERO 
	if _cooldown > 0.0:
		_cooldown -= _delta

func _update_animation(dir: Vector2):
	if dir.x > 0:
		sprite.play("walk_right")
	elif dir.x < 0:
		sprite.play("walk_left")
	elif dir.y < 0:
		sprite.play("walk_up")
	elif dir.y > 0:
		sprite.play("walk_down")
	else:
		sprite.play("idle")

func _input(event):
	if event.is_action_pressed("attack") and not event.is_echo() and _cooldown <=0.0: 
		attack()

func attack():
	if stats_manager.base_data == null or stats_manager.base_data.attack_scene == null:
		push_warning("Player has no stats/attack_scene assigned; attack skipped.")
		return
	var scene = stats_manager.base_data.attack_scene
	var attack_instance = scene.instantiate()
	var direction = (get_global_mouse_position() - global_position).normalized()
	var offset = 40 
	
	attack_instance.attacker_stats = self.stats_manager

	if attack_instance.speed <= 0:
		add_child(attack_instance) 
		attack_instance.position = direction * offset 
	else:
		get_parent().add_child(attack_instance) 
		attack_instance.global_position = global_position + (direction * offset)
		attack_instance.direction = direction
	
	attack_instance.rotation = direction.angle()
	
	var attack_speed = stats_manager.get_total_attack_speed()
	_cooldown = 1/attack_speed
	
func _on_died() -> void:
	if _is_dead:
		return
	_is_dead = true
	var gained: Dictionary = $StatsManager.get_run_gained_stats()
	print("Zapisuję statystyki z runa: ", gained) # <--- TEST W KONSOLI!
	MetaProgression.bank_run_stats(gained)
	print("Stan MetaProgression po zapisie: ", MetaProgression.permanent_bonuses)

func _on_stats_manager_stats_changed() -> void:
	pass # Replace with function body.


func _on_health_component_died() -> void:
	pass # Replace with function body.
