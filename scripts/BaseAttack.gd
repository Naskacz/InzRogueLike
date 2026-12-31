extends Area2D

@export var stun_duration: float = 0.0
@export var speed: float = 0.0
@export var damage_category = Enums.DamageCategory.PHYSICAL
@export var can_destroy_projectiles: bool = false

var _attacker_body: Node = null
var _attacker_snapshot: Dictionary = {}
var direction: Vector2 = Vector2.ZERO
var hit_targets: Array = []

func _ready() -> void:
	if direction != Vector2.ZERO:
		rotation = direction.angle()
	if has_node("AnimatedSprite2D"):
		var sprite = $AnimatedSprite2D
		sprite.play("default")
		#sprite.animation_finished.connect(queue_free)
	elif speed <= 0.0:
		get_tree().create_timer(0.2).timeout.connect(queue_free)

func setup(attacker: Node, stats: StatsManager) -> void:
	_attacker_body = attacker
	_attacker_snapshot = CombatFormulas.create_snapshot(stats)

func _physics_process(delta: float) -> void:
	if speed > 0.0:
		global_position += direction * speed * delta

func _on_area_entered(area: Area2D) -> void:
	if area.is_in_group("EnemyProjectile"):
		if can_destroy_projectiles:
			area.queue_free()
		return

	var body = area.get_parent()
	if not is_instance_valid(body):
		return
	if is_instance_valid(_attacker_body) and body == _attacker_body:
		return

	var health = body.get_node_or_null("HealthComponent")
	var target_stats = body.get_node_or_null("StatsManager")

	if body not in hit_targets and health and target_stats:
		hit_targets.append(body)
		var result = CombatFormulas.calculate_damage_from_snapshot(_attacker_snapshot, target_stats, damage_category)
		var final_dmg: int = result.amount
		var is_ranged: bool = speed > 0.0
		if body.has_method("modify_incoming_damage"):
			var hit_from: Vector2 = global_position - direction.normalized() * 50.0 if speed > 0.0 else (_attacker_body.global_position if is_instance_valid(_attacker_body) else global_position)
			final_dmg = body.modify_incoming_damage(final_dmg, hit_from, is_ranged)
		health.take_damage(final_dmg, result.is_crit)
		if stun_duration > 0.0 and is_instance_valid(body) and not body.is_queued_for_deletion() and body.has_method("apply_stun"):
			body.apply_stun(stun_duration)
		if speed > 0.0:
			queue_free()

func _on_body_entered(body: Node2D) -> void:
	if is_instance_valid(_attacker_body) and body == _attacker_body:
		return
	if speed > 0.0:
		queue_free()
