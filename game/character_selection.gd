extends Control

@export var warrior_stats: CharacterStats
@export var mage_stats: CharacterStats
@export var hunter_stats: CharacterStats
func _ready() -> void:
	%ResetWarriorButton.pressed.connect(func(): _on_reset_class_pressed("warrior"))
	%ResetMageButton.pressed.connect(func(): _on_reset_class_pressed("mage"))
	%ResetHunterButton.pressed.connect(func(): _on_reset_class_pressed("hunter"))
	
func _on_warrior_button_pressed():
	MetaProgression.current_class = "warrior"
	_start_game(warrior_stats)
	
func _on_mage_button_pressed():
	MetaProgression.current_class = "mage"
	_start_game(mage_stats)
	
func _on_hunter_button_pressed():
	MetaProgression.current_class = "hunter"
	_start_game(hunter_stats)
	
func _start_game(stats: CharacterStats):
	GameManager.selected_stats = stats
	get_tree().change_scene_to_file("res://scenes/Main.tscn")


func _on_reset_class_pressed(class_id: String) -> void:
	MetaProgression.reset_class_stats(class_id)
