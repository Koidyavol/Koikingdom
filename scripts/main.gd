extends Control

const ISOMETRIC_WORLD_SCRIPT = preload("res://scripts/world/isometric_world.gd")
const BACKGROUND_COLOR := Color("#111b24")
const PANEL_COLOR := Color("#243641")
const ACCENT_COLOR := Color("#e1c486")
const MAIN_TEXT_COLOR := Color("#f3f0e8")
const MUTED_TEXT_COLOR := Color("#b5c0c4")

var _clock_label: Label
var _status_label: Label
var _citizen_label: Label
var _world_host: Control
var _world_view: Node2D
var _kingdom_labels: Dictionary = {}
var _save_elapsed := 0.0


func _ready() -> void:
	var saved := SaveManager.load_game()
	var clock_data: Variant = saved.get("clock", {})
	var world_data: Variant = saved.get("world", {})
	var citizen_data: Variant = saved.get("citizens", {})

	SimulationClock.apply_state(clock_data if clock_data is Dictionary else {})
	WorldManager.apply_state(world_data if world_data is Dictionary else {})
	CitizenManager.apply_state(
		citizen_data if citizen_data is Dictionary else {},
		SimulationClock.total_game_minutes
	)

	if not SimulationClock.day_changed.is_connected(WorldManager.advance_to_day):
		SimulationClock.day_changed.connect(WorldManager.advance_to_day)
	WorldManager.advance_to_day(SimulationClock.get_day_number())

	if not SimulationClock.minute_advanced.is_connected(CitizenManager.advance_to_minute):
		SimulationClock.minute_advanced.connect(CitizenManager.advance_to_minute)

	var meta: Dictionary = saved.get("meta", {})
	var last_saved_unix := int(meta.get("last_unix_timestamp", 0))
	if last_saved_unix > 0:
		SimulationClock.apply_offline_progress(last_saved_unix)

	_build_ui()
	if not SimulationClock.minute_advanced.is_connected(_refresh_ui):
		SimulationClock.minute_advanced.connect(_refresh_ui)
	_refresh_ui()


func _process(delta: float) -> void:
	_save_elapsed += delta
	if _save_elapsed >= 30.0:
		_save_elapsed = 0.0
		_save_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()


func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = BACKGROUND_COLOR
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	margin.add_child(layout)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	layout.add_child(header)

	var title := Label.new()
	title.text = "KOI KINGDOM"
	title.add_theme_color_override("font_color", ACCENT_COLOR)
	title.add_theme_font_size_override("font_size", 25)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	_clock_label = Label.new()
	_clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_clock_label.add_theme_color_override("font_color", MAIN_TEXT_COLOR)
	_clock_label.add_theme_font_size_override("font_size", 18)
	header.add_child(_clock_label)

	_status_label = Label.new()
	_status_label.text = "Dunia otonom · ketuk penduduk untuk melihat profil"
	_status_label.add_theme_color_override("font_color", MUTED_TEXT_COLOR)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(_status_label)

	_world_host = Control.new()
	_world_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_world_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_world_host.custom_minimum_size = Vector2(0.0, 330.0)
	_world_host.clip_contents = true
	layout.add_child(_world_host)

	_world_view = ISOMETRIC_WORLD_SCRIPT.new()
	_world_view.connect("citizen_selected", Callable(self, "_on_citizen_selected"))
	_world_host.add_child(_world_view)
	_world_host.resized.connect(_position_world)
	call_deferred("_position_world")

	var summary_grid := GridContainer.new()
	summary_grid.columns = 4
	summary_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary_grid.add_theme_constant_override("h_separation", 8)
	summary_grid.add_theme_constant_override("v_separation", 6)
	layout.add_child(summary_grid)

	for kingdom_id in WorldManager.KINGDOM_ORDER:
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var style := StyleBoxFlat.new()
		style.bg_color = PANEL_COLOR
		style.set_corner_radius_all(9)
		style.set_content_margin_all(8)
		panel.add_theme_stylebox_override("panel", style)
		summary_grid.add_child(panel)

		var label := Label.new()
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_color_override("font_color", MAIN_TEXT_COLOR)
		label.add_theme_font_size_override("font_size", 12)
		panel.add_child(label)
		_kingdom_labels[kingdom_id] = label

	_citizen_label = Label.new()
	_citizen_label.text = "Belum ada penduduk dipilih."
	_citizen_label.add_theme_color_override("font_color", ACCENT_COLOR)
	_citizen_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(_citizen_label)


func _position_world() -> void:
	if is_instance_valid(_world_view) and is_instance_valid(_world_host):
		_world_view.position = _world_host.size * 0.5


func _refresh_ui(_value: Variant = null) -> void:
	if _clock_label == null:
		return

	_clock_label.text = "Hari %d · %s" % [
		SimulationClock.get_day_number(),
		SimulationClock.get_clock_text()
	]

	for kingdom_id in WorldManager.KINGDOM_ORDER:
		var label: Label = _kingdom_labels.get(kingdom_id)
		if label == null:
			continue
		var kingdom := WorldManager.get_kingdom(kingdom_id)
		var summary := CitizenManager.get_summary_for_kingdom(kingdom_id)
		var activities: Dictionary = summary.get("activity_counts", {})
		label.text = "%s\nPopulasi %d · NPC %d\nPangan %d · Emas %d\nKerja %d · Sosial %d" % [
			str(kingdom.get("name", kingdom_id)),
			int(kingdom.get("population", 0)),
			int(summary.get("count", 0)),
			int(kingdom.get("food", 0)),
			int(kingdom.get("treasury", 0)),
			int(activities.get("Bekerja", 0)),
			int(activities.get("Bersosialisasi", 0))
		]


func _on_citizen_selected(citizen_id: String) -> void:
	for citizen in CitizenManager.citizens:
		if str(citizen.get("id", "")) != citizen_id:
			continue
		_citizen_label.text = "%s · %s, %d tahun · %s · %s | Lapar %.0f%% · Energi %.0f%% · Sosial %.0f%%" % [
			str(citizen.get("name", "Warga")),
			str(citizen.get("gender", "-")),
			int(citizen.get("age", 0)),
			str(citizen.get("job", "Warga")),
			str(citizen.get("activity_detail", citizen.get("activity", "Santai"))),
			float(citizen.get("hunger", 0.0)),
			float(citizen.get("energy", 0.0)),
			float(citizen.get("social", 0.0))
		]
		return


func _save_game() -> void:
	SaveManager.save_game(
		SimulationClock.get_state(),
		WorldManager.get_state(),
		CitizenManager.get_state()
	)
