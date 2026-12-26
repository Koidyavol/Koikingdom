extends RefCounted
class_name CitizenPathfinder

const STEP := 24.0
const MIN_X := -360.0
const MAX_X := 360.0
const MIN_Y := -192.0
const MAX_Y := 216.0
const COLS := 31
const ROWS := 18

var _astar := AStar2D.new()
var _valid := {}


func _init() -> void:
	_build_graph()


func find_path(from_position: Vector2, to_position: Vector2) -> PackedVector2Array:
	var start_cell := _nearest_walkable_cell(from_position)
	var end_cell := _nearest_walkable_cell(to_position)
	if start_cell.x < 0 or end_cell.x < 0:
		return PackedVector2Array()

	var start_id := _cell_id(start_cell.x, start_cell.y)
	var end_id := _cell_id(end_cell.x, end_cell.y)
	if start_id == end_id:
		if is_walkable(to_position):
			return PackedVector2Array([to_position])
		return PackedVector2Array([_cell_position(end_cell.x, end_cell.y)])

	var ids := _astar.get_id_path(start_id, end_id)
	if ids.is_empty():
		# Gagal menemukan jalur berarti aktor harus berhenti, bukan bergerak lurus
		# menembus penghalang sebagai fallback.
		return PackedVector2Array()

	var result := PackedVector2Array()
	for point_id in ids:
		result.append(_cell_position(point_id % COLS, int(point_id / COLS)))

	if is_walkable(to_position):
		result[result.size() - 1] = to_position
	return result


func is_walkable(point: Vector2) -> bool:
	return not _is_blocked(point)


func _build_graph() -> void:
	for y in range(ROWS):
		for x in range(COLS):
			var point := _cell_position(x, y)
			if _is_blocked(point):
				continue
			var point_id := _cell_id(x, y)
			_valid[point_id] = true
			_astar.add_point(point_id, point)

	for y in range(ROWS):
		for x in range(COLS):
			var point_id := _cell_id(x, y)
			if not _valid.has(point_id):
				continue
			for offset in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1)]:
				var nx := x + offset.x
				var ny := y + offset.y
				if nx < 0 or nx >= COLS or ny < 0 or ny >= ROWS:
					continue
				var neighbor_id := _cell_id(nx, ny)
				if not _valid.has(neighbor_id):
					continue
				if offset.x != 0 and offset.y != 0:
					if not _valid.has(_cell_id(x + offset.x, y)) or not _valid.has(_cell_id(x, y + offset.y)):
						continue
				_astar.connect_points(point_id, neighbor_id, true)


func _nearest_walkable_cell(point: Vector2) -> Vector2i:
	if point.x < MIN_X or point.x > MAX_X or point.y < MIN_Y or point.y > MAX_Y:
		return Vector2i(-1, -1)

	var gx := clampi(roundi((point.x - MIN_X) / STEP), 0, COLS - 1)
	var gy := clampi(roundi((point.y - MIN_Y) / STEP), 0, ROWS - 1)
	if _valid.has(_cell_id(gx, gy)):
		return Vector2i(gx, gy)

	var best := Vector2i(-1, -1)
	var best_distance := INF
	for y in range(ROWS):
		for x in range(COLS):
			var point_id := _cell_id(x, y)
			if not _valid.has(point_id):
				continue
			var distance := _cell_position(x, y).distance_squared_to(point)
			if distance < best_distance:
				best_distance = distance
				best = Vector2i(x, y)
	return best


func _is_blocked(point: Vector2) -> bool:
	if point.x < MIN_X or point.x > MAX_X or point.y < MIN_Y or point.y > MAX_Y:
		return true
	for center in CitizenManager.KINGDOM_CENTERS.values():
		for building_offset in [Vector2(-35.0, -7.0), Vector2(35.0, -7.0), Vector2(0.0, 38.0)]:
			var building: Vector2 = center + building_offset
			if absf(point.x - building.x) < 20.0 and point.y >= building.y - 25.0 and point.y <= building.y + 13.0:
				return true
	return false


func _cell_position(x: int, y: int) -> Vector2:
	return Vector2(MIN_X + float(x) * STEP, MIN_Y + float(y) * STEP)


func _cell_id(x: int, y: int) -> int:
	return y * COLS + x
