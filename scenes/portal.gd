extends Area2D

signal entered

var _triggered: bool = false

func _ready() -> void:
	return

func _on_body_entered(body: Node2D) -> void:
	if _triggered or not body.is_in_group("Player"):
		return
	_triggered = true
	entered.emit()
	queue_free()
