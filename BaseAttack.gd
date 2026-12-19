extends Area2D

var _attacker_body: Node = null
var _attacker_snapshot: Dictionary = {} 
var direction = Vector2.ZERO
@export var stun_duration: float = 0.1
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
func setup(attacker: Node, stats: StatsManager) -> void:
	_attacker_body = attacker
	_attacker_snapshot = CombatFormulas.create_snapshot(stats)
	
func _physics_process(delta: float) -> void:
	if speed > 0:
		global_position += direction * speed * delta

func _on_area_entered(area: Area2D) -> void:
	var body = area.get_parent()
	if not body:
		return
	if is_instance_valid(_attacker_body) and body == _attacker_body:
		return

	var health = body.get_node_or_null("HealthComponent")
	var target_stats = body.get_node_or_null("StatsManager")

	if body not in hit_targets and health and target_stats:
		hit_targets.append(body)
		var result = CombatFormulas.calculate_damage_from_snapshot(_attacker_snapshot, target_stats, damage_category)
		health.take_damage(result.amount, result.is_crit)
		if body.has_method("apply_stun"):
			body.apply_stun(stun_duration)
		if speed > 0:
			queue_free()


func _on_body_entered(body: Node2D) -> void:
	if is_instance_valid(_attacker_body) and body == _attacker_body:
		return
	if speed > 0:
		queue_free()
