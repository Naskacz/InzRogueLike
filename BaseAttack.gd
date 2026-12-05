extends Area2D

var attacker_stats: StatsManager 
var direction = Vector2.ZERO
@export var speed: float = 0.0
var damage_category = Enums.DamageCategory.PHYSICAL
var hit_targets: Array = []

func _ready() -> void:
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if has_node("AnimatedSprite2D"):
		var sprite = $AnimatedSprite2D
		sprite.play("default")
		sprite.animation_finished.connect(queue_free)
	else:
		if speed <= 0:
			get_tree().create_timer(0.2).timeout.connect(queue_free)

func _physics_process(delta: float) -> void:
	if speed > 0:
		global_position += direction * speed * delta

func _on_body_entered(body: Node2D) -> void:
	if attacker_stats and body == attacker_stats.get_parent():
		return
	var health = body.get_node_or_null("HealthComponent")
	var target_stats = body.get_node_or_null("StatsManager")
	if body not in hit_targets:
		if  health and target_stats:
			hit_targets.append(body)
			var result = CombatFormulas.calculate_damage(attacker_stats, target_stats, damage_category)
			health.take_damage(result.amount)
		elif speed > 0: queue_free()
		if speed > 0:
			queue_free()
