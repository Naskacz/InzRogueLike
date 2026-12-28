extends Node
class_name HealthComponent

signal health_changed(current_health: float, max_health: float)
signal died

@onready var damage_taken = %DamageTaken
@onready var damage_timer = %DamageTimer

var max_health: int
var current_health: int

func setup(max_hp: int):
	max_health = max_hp
	current_health = max_hp
	health_changed.emit(current_health, max_health)

func take_damage(amount: int, is_crit: bool = false):
	if current_health <= 0:
		died.emit()
		return
	current_health -= amount
	damage_taken.visible = true
	damage_timer.start()
	if is_crit:
		damage_taken.text = "-"+str(amount) + "!"
	else: 
		damage_taken.text = "-"+str(amount)
	print("Otrzymano obrażenia: ", amount, " Pozostało HP: ", current_health)
	health_changed.emit(current_health, max_health)
	if current_health <= 0:
		died.emit()

#func _on_health_changed(current_health: Variant, max_health: Variant) -> void:
	#pass # Replace with function body.


func _on_damage_timer_timeout() -> void:
	damage_taken.visible = false
	pass
