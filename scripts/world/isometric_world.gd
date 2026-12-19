extends Node2D

signal citizen_selected(citizen_id: String)

const CITIZEN_ACTOR_SCRIPT = preload("res://scripts/world/citizen_actor.gd")
const PATHFINDER_SCRIPT = preload("res://scripts/world/citizen_pathfinder.gd")
const TILE_WIDTH := 64.0
const TILE_HEIGHT := 32.0
const MAP_COLUMNS := 14
const MAP_ROWS := 10
const KINGDOM_NAMES := {
	"asteria": "Asteria",
	"mizuhara": "Mizuhara",
	"verdantia": "Verdantia",
	"drakemont": "Drakemont"
}
const KINGDOM_COLORS := {
	"asteria": Color("#b6a16c"),
	"mizuhara": Color("#7195bd"),
	"verdantia": Color("#77a47c"),
	"drakemont": Color("#bd806b")
}

var _actors: Dictionary = {}
var _pathfinder: RefCounted
var _route_refresh_elapsed := 0.0
var _selected_id := ""

# Offset target agar warga tidak menumpuk pada satu titik aktivitas.
const ARRIVAL_OFFSETS := [
	Vector2(-18.0, -10.0),
	Vector2(0.0, -14.0),
	Vector2(18.0, -10.0),
	Vector2(-22.0, 4.0),
	Vector2(22.0, 4.0),
	Vector2(-12.0, 16.0),
	Vector2(12.0, 16.0),
	Vector2(0.0, 22.0)
]


func _ready() -> void:
	_pathfinder = PATHFINDER_SCRIPT.new()
	_spawn_citizens()
	if not SimulationClock.minute_advanced.is_connected(_on_minute_advanced):
		SimulationClock.minute_advanced.connect(_on_minute_advanced)
	queue_redraw()


func _exit_tree() -> void:
	if SimulationClock.minute_advanced.is_connected(_on_minute_advanced):
		SimulationClock.minute_advanced.disconnect(_on_minute_advanced)


func _process(delta: float) -> void:
	_route_refresh_elapsed += delta
	if _route_refresh_elapsed >= 0.4:
		_route_refresh_elapsed = 0.0
		_refresh_routes()


func _draw() -> void:
	_draw_isometric_ground()
	for kingdom_id in CitizenManager.KINGDOM_ORDER:
		var center: Vector2 = CitizenManager.KINGDOM_CENTERS.get(kingdom_id, Vector2.ZERO)
		_draw_settlement(center, KINGDOM_COLORS.get(kingdom_id, Color("#a0a0a0")))


func _draw_isometric_ground() -> void:
	var tile_index := 0
	for x in range(MAP_COLUMNS):
		for y in range(MAP_ROWS):
			var center := Vector2(
				float(x - y) * TILE_WIDTH * 0.5,
				float(x + y) * TILE_HEIGHT * 0.5
			) - Vector2(0.0, 180.0)
			var points := PackedVector2Array([
				center + Vector2(0.0, -TILE_HEIGHT * 0.5),
				center + Vector2(TILE_WIDTH * 0.5, 0.0),
				center + Vector2(0.0, TILE_HEIGHT * 0.5),
				center + Vector2(-TILE_WIDTH * 0.5, 0.0)
			])
			var ground_color := Color("#344b45") if tile_index % 2 == 0 else Color("#3a5149")
			draw_colored_polygon(points, ground_color)
			var outline := PackedVector2Array([
				points[0], points[1], points[2], points[3], points[0]
			])
			draw_polyline(outline, Color("#52675c"), 1.0, true)
			tile_index += 1


func _draw_settlement(center: Vector2, accent: Color) -> void:
	var plaza := PackedVector2Array([
		center + Vector2(0.0, -18.0),
		center + Vector2(34.0, 0.0),
		center + Vector2(0.0, 18.0),
		center + Vector2(-34.0, 0.0)
	])
	draw_colored_polygon(plaza, Color("#657b69"))
	_draw_building(center + Vector2(-35.0, -7.0), accent)
	_draw_building(center + Vector2(35.0, -7.0), accent.darkened(0.12))
	_draw_building(center + Vector2(0.0, 38.0), accent.lightened(0.10))
	draw_circle(center + Vector2(-61.0, 28.0), 8.0, Color("#547b59"))
	draw_circle(center + Vector2(61.0, 28.0), 8.0, Color("#547b59"))
	draw_circle(center + Vector2(-61.0, 28.0), 4.0, Color("#7da66e"))
	draw_circle(center + Vector2(61.0, 28.0), 4.0, Color("#7da66e"))


func _draw_building(base: Vector2, accent: Color) -> void:
	draw_rect(Rect2(base + Vector2(-13.0, -7.0), Vector2(26.0, 18.0)), Color("#d4c7a6"))
	var roof := PackedVector2Array([
		base + Vector2(-17.0, -7.0),
		base + Vector2(0.0, -22.0),
		base + Vector2(17.0, -7.0)
	])
	draw_colored_polygon(roof, accent)
	draw_rect(Rect2(base + Vector2(-3.0, 3.0), Vector2(6.0, 8.0)), Color("#604b3d"))


func _spawn_citizens() -> void:
	for citizen in CitizenManager.citizens:
		var citizen_id := str(citizen.get("id", ""))
		if citizen_id.is_empty() or _actors.has(citizen_id):
			continue
		var actor = CITIZEN_ACTOR_SCRIPT.new()
		actor.configure(citizen)
		add_child(actor)
		_actors[citizen_id] = actor
		_assign_route(actor, citizen, true)


func _on_minute_advanced(_total_game_minutes: int) -> void:
	_refresh_routes()


func _refresh_routes() -> void:
	for citizen_id in _actors:
		var actor = _actors[citizen_id]
		if not is_instance_valid(actor):
			continue
		var citizen: Variant = actor.get("citizen")
		if citizen is Dictionary:
			_assign_route(actor, citizen, false)


func _assign_route(actor: Node2D, citizen: Dictionary, force: bool) -> void:
	var activity := str(citizen.get("activity", "Santai"))
	var job := str(citizen.get("job", ""))
	var route_key := activity + "|" + job
	if not force and str(actor.get_meta("route_key", "")) == route_key:
		return
	actor.set_meta("route_key", route_key)
	actor.call("set_path", _pathfinder.call("find_path", actor.position, get_citizen_activity_target(citizen)))


func get_citizen_activity_target(citizen: Dictionary) -> Vector2:
	var base_target := get_activity_target(
		str(citizen.get("kingdom_id", "")),
		str(citizen.get("job", "")),
		str(citizen.get("activity", "Santai"))
	)
	var citizen_id := str(citizen.get("id", ""))	
	var id_parts := citizen_id.split("_")
	var suffix := id_parts[id_parts.size() - 1] if not id_parts.is_empty() else citizen_id
	var slot := absi(suffix.to_int()) % ARRIVAL_OFFSETS.size()
	return base_target + ARRIVAL_OFFSETS[slot]


func get_activity_target(kingdom_id: String, job: String, activity: String) -> Vector2:
	var center: Vector2 = CitizenManager.KINGDOM_CENTERS.get(kingdom_id, Vector2.ZERO)
	var offset := Vector2(-24.0, 34.0)
	match activity:
		"Tidur":
			offset = Vector2(-34.0, 22.0)
		"Makan":
			offset = Vector2(20.0, 26.0)
		"Bersosialisasi":
			offset = Vector2(0.0, 46.0)
		"Bekerja":
			match job:
				"Petani":
					offset = Vector2(50.0, 14.0)
				"Pedagang":
					offset = Vector2(54.0, -16.0)
				"Penjaga":
					offset = Vector2(-54.0, -16.0)
				"Tabib":
					offset = Vector2(0.0, -48.0)
				"Pelajar":
					offset = Vector2(30.0, -48.0)
				_:
					offset = Vector2(0.0, -24.0)
	return center + offset


func _input(event: InputEvent) -> void:
	var screen_position := Vector2.ZERO
	var should_select := false
	if event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			screen_position = event.position
			should_select = true
	elif event is InputEventScreenTouch:
		if event.pressed:
			screen_position = event.position
			should_select = true
	if should_select:
		_select_citizen_at(to_local(screen_position))


func _select_citizen_at(local_position: Vector2) -> void:
	var nearest_id := ""
	var nearest_distance := 22.0
	for citizen_id in _actors:
		var actor: Node2D = _actors[citizen_id]
		if not is_instance_valid(actor):
			continue
		var distance := actor.position.distance_to(local_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest_id = str(citizen_id)
	if nearest_id.is_empty():
		return
	if not _selected_id.is_empty() and _actors.has(_selected_id):
		_actors[_selected_id].call("set_selected", false)
	_selected_id = nearest_id
	_actors[_selected_id].call("set_selected", true)
	citizen_selected.emit(_selected_id)
	get_viewport().set_input_as_handled()
