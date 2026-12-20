extends StaticBody2D

@onready var collision: CollisionShape2D = $CollisionShape2D
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	open_door()
	pass # Replace with function body.

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	pass

func close_door() -> void:
	visible = true
	collision.set_deferred("disabled", false)

func open_door() -> void:
	visible = false
	collision.set_deferred("disabled", true)
