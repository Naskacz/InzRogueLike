extends Area2D
class_name AcidPuddle

@export var duration: float = 4.0
@export var initial_delay: float = 0.35
@export var tick_interval: float = 0.5
@export var tick_damage_multiplier: float = 0.3
@export var fade_out_duration: float = 0.6
@export var damage_category: Enums.DamageCategory = Enums.DamageCategory.MAGIC

@export_group("Visuals (fallback _draw)")
@export var draw_fallback_visual: bool = true
@export var radius: float = 75.0
@export var puddle_color: Color = Color(0.28, 0.9, 0.2, 0.42)

var _attacker_snapshot: Dictionary = {}
var _player_in_puddle: Node2D = null
var _life_timer: float = 0.0
var _tick_timer: float = 0.0
var _pulse_time: float = 0.0

func _ready() -> void:
	z_index = 0
	_life_timer = duration
	_tick_timer = initial_delay
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	queue_redraw()

func setup(_attacker: Node, stats: StatsManager) -> void:
	if stats:
		_attacker_snapshot = CombatFormulas.create_snapshot(stats)

func _physics_process(delta: float) -> void:
	_life_timer -= delta
	_pulse_time += delta

	if _life_timer <= 0.0:
		queue_free()
		return

	if _life_timer < fade_out_duration:
		modulate.a = clampf(_life_timer / maxf(0.01, fade_out_duration), 0.0, 1.0)

	if _tick_timer > 0.0:
		_tick_timer -= delta

	if is_instance_valid(_player_in_puddle) and _tick_timer <= 0.0:
		_deal_tick_damage(_player_in_puddle)
		_tick_timer = tick_interval

	if draw_fallback_visual:
		queue_redraw()

func _deal_tick_damage(target: Node2D) -> void:
	if _attacker_snapshot.is_empty():
		return
	var health = target.get_node_or_null("HealthComponent")
	var target_stats = target.get_node_or_null("StatsManager")
	if health and target_stats:
		var result = CombatFormulas.calculate_damage_from_snapshot(_attacker_snapshot, target_stats, damage_category)
		var tick_dmg := maxi(1, int(result.amount * tick_damage_multiplier))
		health.take_damage(tick_dmg, false)

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("Player"):
		_player_in_puddle = body

func _on_body_exited(body: Node2D) -> void:
	if body == _player_in_puddle:
		_player_in_puddle = null

func _draw() -> void:
	if not draw_fallback_visual:
		return
	var pulse := 1.0 + sin(_pulse_time * 4.0) * 0.04
	draw_circle(Vector2.ZERO, radius * pulse, puddle_color)
	draw_arc(Vector2.ZERO, radius * pulse, 0.0, TAU, 36, Color(puddle_color.r, 1.0, puddle_color.b, 0.85), 2.5)
