extends ProgressBar

@export var health_component: HealthComponent

func _ready() -> void:
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color(0.1, 0.5, 0.1)
	add_theme_stylebox_override("background", bg_style)

	var fill_style := StyleBoxFlat.new()
	fill_style.bg_color = Color(0.2, 0.8, 0.2)
	add_theme_stylebox_override("fill", fill_style)
	add_theme_color_override("font_color", Color.WHITE)

	if health_component == null:
		var player := get_tree().get_first_node_in_group("Player")
		if player:
			health_component = player.get_node_or_null("HealthComponent")

	if health_component:
		health_component.health_changed.connect(_on_health_changed)
		max_value = health_component.max_health
		value = health_component.current_health

func _on_health_changed(current_health: int, max_health: int) -> void:
	max_value = max_health
	value = current_health
