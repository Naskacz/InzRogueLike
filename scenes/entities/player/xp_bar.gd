extends ProgressBar


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	var fill_style := StyleBoxFlat.new()
	fill_style.bg_color = Color(0.2, 0.8, 1.0)
	add_theme_stylebox_override("fill", fill_style)
	add_theme_color_override("font_color", Color.WHITE)


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	pass
