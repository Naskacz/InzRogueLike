extends Area2D

var attacker_stats: StatsManager 
var direction = Vector2.ZERO
@export var speed: float = 0.0
@export var damage_category = Enums.DamageCategory.PHYSICAL
var hit_targets: Array = []

func _ready() -> void:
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

func _on_area_entered(area: Area2D) -> void:
	var body = area.get_parent()
	if not body:
		return
	if attacker_stats and body == attacker_stats.get_parent():
		return
	var health = body.get_node_or_null("HealthComponent")
	var target_stats = body.get_node_or_null("StatsManager")

	if body not in hit_targets and health and target_stats:
		hit_targets.append(body)
		var result = CombatFormulas.calculate_damage(attacker_stats, target_stats, damage_category)
		health.take_damage(result.amount, result.is_crit)
		if body.has_method("apply_stun"):
			body.apply_stun(0.2)
		if speed > 0:
			queue_free()


func _on_body_entered(body: Node2D) -> void:
	if attacker_stats and body == attacker_stats.get_parent():
		return
	if speed > 0:
		queue_free()
