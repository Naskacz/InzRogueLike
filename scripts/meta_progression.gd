extends Node

const SAVE_PATH := "user://meta_progression.json"
const RETENTION_RATE: float = 0.5 

var permanent_bonuses: Dictionary = {
	"warrior": {},
	"mage": {},
	"hunter": {},
}
var current_class: String = "warrior"
var death_counters: Dictionary = {
	"warrior": 0,
	"mage": 0,
	"hunter": 0,
}

func _ready() -> void:
	load_data()

func bank_run_stats(gained: Dictionary, class_id: String = current_class) -> void:
	if not permanent_bonuses.has(class_id):
		permanent_bonuses[class_id] = {}
	for stat in gained:
		permanent_bonuses[class_id][stat] = permanent_bonuses[class_id].get(stat, 0.0) + float(gained[stat]) * RETENTION_RATE
	save_data()

func save_data() -> void:
	var data := {
		"death_counters": death_counters,
		"permanent_bonuses": permanent_bonuses,
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if not file:
		push_error("Nie udało się otworzyć pliku do zapisu: %s" % SAVE_PATH)
		return
	file.store_string(JSON.stringify(data, "\t"))

func load_data() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not file:
		push_error("Nie udało się otworzyć pliku do odczytu: %s" % SAVE_PATH)
		return
	var parsed_data = JSON.parse_string(file.get_as_text())
	if typeof(parsed_data) != TYPE_DICTIONARY:
		push_warning("Uszkodzony plik zapisu, używam wartości domyślnych.")
		return
	death_counters = parsed_data.get("death_counters", {
		"warrior": 0,
		"mage": 0,
		"hunter": 0,
	})
	permanent_bonuses = parsed_data.get("permanent_bonuses", {
		"warrior": {},
		"mage": {},
		"hunter": {},
	})
func register_death(class_id: String = current_class) -> void:
	death_counters[class_id] = int(death_counters.get(class_id, 0)) + 1
	save_data()
	
func reset_class_stats(class_id: String) -> void:
	permanent_bonuses[class_id] = {}
	death_counters[class_id] = 0
	save_data()
	print("Zresetowano statystyki i śmierci dla klasy: ", class_id)
	
func get_deaths(class_id: String = current_class) -> int:
	return int(death_counters.get(class_id, 0))
	
func get_bonuses_for(class_id: String = current_class) -> Dictionary:
	return permanent_bonuses.get(class_id, {})

func get_bonus(stat_name: String) -> float:
	return float(get_bonuses_for(current_class).get(stat_name, 0.0))

func reset_all() -> void:
	for key in permanent_bonuses.keys():
		permanent_bonuses[key] = {}
	for key in death_counters.keys():
		death_counters[key] = 0
	save_data()
