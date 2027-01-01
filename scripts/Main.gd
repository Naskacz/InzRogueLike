extends Node2D

@export var starting_room_scene: PackedScene
@export var boss_room_scenes: Array[PackedScene]
@export var room_scenes: Array[PackedScene]
@export var player_scene: PackedScene
@export var number_of_rooms: int = 15
@export var room_size: Vector2 = Vector2(640, 360) * 2
@export var max_layout_attempts: int = 200
@export var max_floors: int = 3
@export var floor_themes: Array[FloorTheme] = []
@onready var user_interface: CanvasLayer = $UserInterface
@onready var nav_region: NavigationRegion2D = $NavigationRegion2D
const DIRS = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
const DOOR_NAMES = {
	Vector2i.UP: "DoorUp",
	Vector2i.DOWN: "DoorDown",
	Vector2i.LEFT: "DoorLeft",
	Vector2i.RIGHT: "DoorRight",
}

var game_ready: bool = false
var room_registry: Dictionary = {}
var room_instances: Dictionary = {}
var current_floor: int = 1
var current_theme: FloorTheme = null
var player: Node2D = null


signal floor_changed(new_floor: int)

func _ready() -> void:
	analyze_room_scenes()
	current_theme = get_current_theme()
	generate_dungeon()
	floor_changed.emit(current_floor)

func get_current_theme() -> FloorTheme:
	if floor_themes.is_empty():
		return null
	return floor_themes[clampi(current_floor - 1, 0, floor_themes.size() - 1)]

func analyze_room_scenes() -> void:
	var all_scenes: Array[PackedScene] = []
	all_scenes.append_array(room_scenes)
	all_scenes.append_array(boss_room_scenes)
	if starting_room_scene != null:
		all_scenes.append(starting_room_scene)

	for scene in all_scenes:
		if scene == null or room_registry.has(scene.resource_path):
			continue
		var instance = scene.instantiate()
		var doors := {}
		for d in DIRS:
			doors[d] = instance.has_node(DOOR_NAMES[d])
		room_registry[scene.resource_path] = doors
		instance.free()

func get_matching_scenes(candidates: Array[PackedScene], grid_pos: Vector2i) -> Array[PackedScene]:
	var result: Array[PackedScene] = []
	for scene in candidates:
		if scene == null or not room_registry.has(scene.resource_path):
			continue
		var doors = room_registry[scene.resource_path]
		var fits := true
		for d in DIRS:
			if doors[d] != room_instances.has(grid_pos + d):
				fits = false
				break
		if fits:
			result.append(scene)
	return result

func count_neighbors(cell: Vector2i) -> int:
	var n := 0
	for d in DIRS:
		if room_instances.has(cell + d):
			n += 1
	return n

func distance_from_start(cell: Vector2i) -> int:
	return abs(cell.x) + abs(cell.y)

func build_layout() -> Array[Vector2i]:
	var start := Vector2i.ZERO
	var cells: Array[Vector2i] = [start]
	for d in DIRS:
		cells.append(start + d)
	while cells.size() < number_of_rooms:
		var base = cells[randi() % cells.size()]
		var dir = DIRS[randi() % DIRS.size()]
		var next_cell: Vector2i = base + dir
		if not cells.has(next_cell):
			cells.append(next_cell)
	return cells

func assign_scenes(cells: Array[Vector2i]) -> Array:
	room_instances.clear()
	for c in cells:
		room_instances[c] = true

	var start := Vector2i.ZERO
	var assignment: Array = []

	var start_pool: Array[PackedScene] = []
	if starting_room_scene != null:
		start_pool.append(starting_room_scene)
	start_pool.append_array(room_scenes)
	var start_options := get_matching_scenes(start_pool, start)
	if start_options.is_empty():
		return []
	var start_scene: PackedScene = starting_room_scene if start_options.has(starting_room_scene) else start_options.pick_random()
	assignment.append({"pos": start, "scene": start_scene, "label": "StartRoom"})

	var boss_pool: Array[PackedScene] = []
	boss_pool.append_array(boss_room_scenes)

	var boss_candidates: Array[Vector2i] = []
	for c in cells:
		if c == start:
			continue
		if count_neighbors(c) != 1:
			continue
		if get_matching_scenes(boss_pool, c).is_empty():
			continue
		boss_candidates.append(c)
	if boss_candidates.is_empty():
		return []
	boss_candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return distance_from_start(a) > distance_from_start(b))
	var boss_pos: Vector2i = boss_candidates[0]
	var boss_scene: PackedScene = get_matching_scenes(boss_pool, boss_pos).pick_random()
	assignment.append({"pos": boss_pos, "scene": boss_scene, "label": "BossRoom"})

	for c in cells:
		if c == start or c == boss_pos:
			continue
		var options := get_matching_scenes(room_scenes, c)
		if options.is_empty():
			return []
		assignment.append({"pos": c, "scene": options.pick_random(), "label": "Room"})

	return assignment

func spawn_dungeon(assignment: Array) -> void:
	game_ready = false
	var start_center := room_size / 2
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("Player")
	if is_instance_valid(player):
		player.global_position = start_center
	var min_grid := Vector2i.ZERO
	var max_grid := Vector2i.ZERO
	for entry in assignment:
		var pos: Vector2i = entry["pos"]
		min_grid.x = min(min_grid.x, pos.x)
		min_grid.y = min(min_grid.y, pos.y)
		max_grid.x = max(max_grid.x, pos.x)
		max_grid.y = max(max_grid.y, pos.y)

		var room = entry["scene"].instantiate()
		room.position = Vector2(pos.x * room_size.x, pos.y * room_size.y)
		room.name = entry["label"] + "_" + str(pos.x) + "_" + str(pos.y)
		if current_theme:
			_apply_theme_to_room(room, current_theme)
		nav_region.add_child(room)
	await get_tree().physics_frame
	if nav_region:
		_bake_dungeon_navigation(min_grid, max_grid)
	if not is_instance_valid(player) and player_scene != null:
		player = player_scene.instantiate()
		player.global_position = start_center
		add_child(player)
	var camera = $Camera2D
	if camera:
		camera.global_position = start_center
	await get_tree().create_timer(0.4).timeout
	game_ready = true

func _apply_theme_to_room(room: Node, theme: FloorTheme) -> void:
	var bg := room.find_child("Background", true, false) as Polygon2D
	if bg and theme.background_texture:
		bg.texture = theme.background_texture
		bg.color = Color.WHITE
		bg.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED

	var fl := room.find_child("Floor", true, false) as Polygon2D
	if fl and theme.floor_texture:
		fl.texture = theme.floor_texture
		fl.color = Color.WHITE
		fl.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED

	if room.has_method("apply_floor_theme"):
		room.apply_floor_theme(theme)

func _bake_dungeon_navigation(min_grid: Vector2i, max_grid: Vector2i) -> void:
	var nav_poly := nav_region.navigation_polygon
	if not nav_poly:
		nav_poly = NavigationPolygon.new()
		nav_region.navigation_polygon = nav_poly

	nav_poly.clear_outlines()

	var top_left := Vector2(min_grid.x * room_size.x, min_grid.y * room_size.y)
	var bottom_right := Vector2((max_grid.x + 1) * room_size.x, (max_grid.y + 1) * room_size.y)

	var outline := PackedVector2Array([
		top_left,
		Vector2(bottom_right.x, top_left.y),
		bottom_right,
		Vector2(top_left.x, bottom_right.y)
	])

	nav_poly.add_outline(outline)
	nav_region.bake_navigation_polygon(false)

func generate_dungeon() -> void:
	for _attempt in range(max_layout_attempts):
		var cells := build_layout()
		var assignment := assign_scenes(cells)
		if not assignment.is_empty():
			spawn_dungeon(assignment)
			return
	push_error("Nie udało się wygenerować układu bez drzwi prowadzących w ścianę lub poza mapę.")

func advance_to_next_floor() -> void:
	if current_floor >= max_floors:
		_on_dungeon_completed()
		return
	current_floor += 1
	current_theme = get_current_theme()
	floor_changed.emit(current_floor)
	_clear_current_floor()
	await get_tree().process_frame
	generate_dungeon()

func _clear_current_floor() -> void:
	game_ready = false
	for child in nav_region.get_children():
		child.queue_free()

	var enemies_container = get_node_or_null("Enemies")
	if enemies_container:
		for child in enemies_container.get_children():
			child.queue_free()

func _on_dungeon_completed() -> void:
	user_interface.show_dungeon_completed()
	return
