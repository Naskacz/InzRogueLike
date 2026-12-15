extends Node
class_name HealthComponent

signal health_changed(current_health, max_health)
signal died

var max_health: int
var current_health: int

func setup(max_hp: int):
	max_health = max_hp
	current_health = max_hp
	health_changed.emit(current_health, max_health)

func take_damage(amount: int):
	if current_health <= 0:
		died.emit()
		return # already dead, don't emit `died` again
	current_health -= amount
	print("Otrzymano obrażenia: ", amount, " Pozostało HP: ", current_health)
	health_changed.emit(current_health, max_health)
	if current_health <= 0:
		died.emit()


func _on_health_changed(current_health: Variant, max_health: Variant) -> void:
	pass # Replace with function body.
