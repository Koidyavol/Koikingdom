extends SceneTree


func _initialize() -> void:
	call_deferred("_run_tests")


func _fail(message: String) -> void:
	push_error(message)
	quit(1)


func _run_tests() -> void:
	var world_script: Script = load("res://scripts/autoload/world_manager.gd")
	var world: Node = world_script.new()
	root.add_child(world)

	var world_errors: PackedStringArray = world.call("validate_state")
	if not world_errors.is_empty():
		_fail("Validasi kerajaan gagal: " + "; ".join(world_errors))
		return
	if (world.get("kingdoms") as Dictionary).size() != 4:
		_fail("Harus ada tepat empat kerajaan.")
		return
	world.call("advance_to_day", 2)
	if int(world.get("last_processed_day")) != 2:
		_fail("Simulasi harian kerajaan tidak maju.")
		return

	var clock_script: Script = load("res://scripts/autoload/simulation_clock.gd")
	var clock: Node = clock_script.new()
	root.add_child(clock)
	if int(clock.call("calculate_offline_minutes", 100, 3700)) != 7200:
		_fail("Konversi satu jam offline salah.")
		return
	if int(clock.call("calculate_offline_minutes", 100, 86500)) != 14400:
		_fail("Batas offline dua jam salah.")
		return
	if int(clock.call("calculate_offline_minutes", 200, 100)) != 0:
		_fail("Waktu mundur tidak boleh menghasilkan progress.")
		return

	var citizen_script: Script = load("res://scripts/autoload/citizen_manager.gd")
	var citizen: Node = citizen_script.new()
	root.add_child(citizen)
	citizen.call("apply_state", {}, 420)
	var citizen_state: Dictionary = citizen.call("get_state")
	var roster: Array = citizen_state.get("citizens", [])
	if roster.size() != 12:
		_fail("Roster awal harus berisi 12 warga.")
		return

	var seen_ids: Dictionary = {}
	for data in roster:
		var citizen_id := str(data.get("id", ""))
		if citizen_id.is_empty() or seen_ids.has(citizen_id):
			_fail("ID warga kosong atau duplikat.")
			return
		seen_ids[citizen_id] = true
		if not CitizenManager.KINGDOM_ORDER.has(str(data.get("kingdom_id", ""))):
			_fail("Warga memiliki kingdom_id yang tidak dikenal.")
			return
		if not data.has("map_x") or not data.has("map_y"):
			_fail("Koordinat peta warga belum tersimpan.")
			return

	var asteria_summary: Dictionary = citizen.call("get_summary_for_kingdom", "asteria")
	if int(asteria_summary.get("count", 0)) != 3:
		_fail("Asteria harus memiliki tiga warga contoh.")
		return

	citizen.call("advance_to_minute", 540)
	var work_summary: Dictionary = citizen.call("get_summary_for_kingdom", "asteria")
	var activity_counts: Dictionary = work_summary.get("activity_counts", {})
	if int(activity_counts.get("Bekerja", 0)) != 3:
		_fail("Tiga warga Asteria seharusnya bekerja pada pukul 09.00.")
		return

	var offline_target := 420 + 14400
	citizen.call("advance_to_minute", offline_target)
	var after_catchup: Dictionary = citizen.call("get_state")
	if int(after_catchup.get("last_processed_total_game_minutes", -1)) != offline_target:
		_fail("Penanda catch-up warga tidak sesuai target.")
		return

	var map_script: Script = load("res://scripts/world/isometric_world.gd")
	if map_script == null:
		_fail("Script peta isometrik tidak dapat dimuat.")
		return
	var map_node: Node2D = map_script.new()
	var arrival_targets: Array[Vector2] = []
	for suffix in ["001", "002", "003"]:
		var sample := {
			"id": "asteria_" + suffix,
			"kingdom_id": "asteria",
			"job": "Pedagang",
			"activity": "Bersosialisasi"
		}
		arrival_targets.append(map_node.call("get_citizen_activity_target", sample))
	for i in range(arrival_targets.size()):
		for j in range(i + 1, arrival_targets.size()):
			if arrival_targets[i].distance_to(arrival_targets[j]) < 10.0:
				_fail("Target kedatangan warga terlalu berdekatan.")
				return
	map_node.free()


	var pathfinder_script: Script = load("res://scripts/world/citizen_pathfinder.gd")
	if pathfinder_script == null:
		_fail("Modul pathfinding warga tidak dapat dimuat.")
		return
	var pathfinder: RefCounted = pathfinder_script.new()
	var obstacle_center: Vector2 = CitizenManager.KINGDOM_CENTERS["asteria"] + Vector2(-35.0, -7.0)
	var route: PackedVector2Array = pathfinder.call("find_path", Vector2(-250.0, -120.0), Vector2(-100.0, 10.0))
	if route.size() < 2:
		_fail("Pathfinding tidak menghasilkan rute.")
		return
	for waypoint in route:
		if not pathfinder.call("is_walkable", waypoint):
			_fail("Rute warga melewati area bangunan.")
			return

	var outside_route: PackedVector2Array = pathfinder.call(
		"find_path", Vector2(-250.0, -120.0), Vector2(900.0, 900.0)
	)
	if not outside_route.is_empty():
		_fail("Pathfinder tidak boleh membuat rute untuk tujuan di luar peta.")
		return
	var blocked_route: PackedVector2Array = pathfinder.call(
		"find_path", Vector2(-250.0, -120.0), obstacle_center
	)
	if blocked_route.is_empty():
		_fail("Tujuan bangunan seharusnya diarahkan ke sel jalan terdekat.")
		return
	for waypoint in blocked_route:
		if not pathfinder.call("is_walkable", waypoint):
			_fail("Rute menuju bangunan berakhir di area terlarang.")
			return

	var actor_script: Script = load("res://scripts/world/citizen_actor.gd")
	if actor_script == null:
		_fail("Script visual warga tidak dapat dimuat.")
		return

	print("KOI KINGDOM SMOKE TEST: PASS")
	quit(0)
