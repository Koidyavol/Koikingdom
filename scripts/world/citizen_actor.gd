extends Node2D

const WALK_SPEED := 54.0

var citizen: Dictionary = {}
var target_position := Vector2.ZERO
var _waypoints := PackedVector2Array()
var _waypoint_index := 0
var is_selected := false


func configure(data: Dictionary) -> void:
	citizen = data
	position = Vector2(float(citizen.get("map_x", 0.0)), float(citizen.get("map_y", 0.0)))
	target_position = position
	z_index = clampi(int(position.y), -1000, 1000)
	queue_redraw()


func set_destination(destination: Vector2) -> void:
	_waypoints = PackedVector2Array([destination])
	_waypoint_index = 0
	target_position = destination


func set_path(path: PackedVector2Array) -> void:
	_waypoints = path
	_waypoint_index = 0
	if _waypoints.is_empty():
		return
	target_position = _waypoints[0]


func set_selected(value: bool) -> void:
	if is_selected == value:
		return
	is_selected = value
	queue_redraw()


func _process(delta: float) -> void:
	if _waypoint_index >= _waypoints.size():
		return
	var difference := _waypoints[_waypoint_index] - position
	var distance := difference.length()
	var step := WALK_SPEED * maxf(delta, 0.0)
	if distance <= maxf(step, 0.75):
		position = _waypoints[_waypoint_index]
		_waypoint_index += 1
		if _waypoint_index < _waypoints.size():
			target_position = _waypoints[_waypoint_index]
	else:
		position += difference.normalized() * step
	citizen["map_x"] = position.x
	citizen["map_y"] = position.y
	z_index = clampi(int(position.y), -1000, 1000)
	queue_redraw()


func _draw() -> void:
	draw_circle(Vector2(0.0, 13.0), 7.0, Color(0.02, 0.03, 0.04, 0.24))
	draw_rect(Rect2(-5.0, 0.0, 10.0, 12.0), _get_clothing_color())
	draw_circle(Vector2(0.0, -5.0), 5.2, Color("#f0c9a7"))
	draw_arc(Vector2(0.0, -5.0), 5.4, PI, TAU, 16, Color("#332b32"), 2.0, true)
	if is_selected:
		draw_arc(Vector2(0.0, 5.0), 12.0, 0.0, TAU, 24, Color("#f2d48a"), 2.0, true)


func _get_clothing_color() -> Color:
	match str(citizen.get("job", "")):
		"Petani":
			return Color("#6f9c68")
		"Pedagang":
			return Color("#c28a52")
		"Penjaga":
			return Color("#7188ae")
		"Tabib":
			return Color("#d6d6c6")
		"Pelajar":
			return Color("#8e7caf")
		_:
			return Color("#8b9a9e")
