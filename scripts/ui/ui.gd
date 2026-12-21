extends CanvasLayer
class_name FacilityUI

const UIFactory = preload("res://scripts/ui/ui_factory.gd")

signal play_pressed
signal settings_pressed
signal resume_pressed
signal restart_pressed
signal main_menu_pressed
signal continue_pressed
signal quit_pressed
signal settings_back_pressed(destination: String)
signal settings_changed(settings: Dictionary)

const COLOR_BACKGROUND := UIFactory.COLOR_BACKGROUND
const COLOR_PANEL := UIFactory.COLOR_PANEL
const COLOR_PANEL_RAISED := UIFactory.COLOR_PANEL_RAISED
const COLOR_PANEL_SOFT := UIFactory.COLOR_PANEL_SOFT
const COLOR_BUTTON := UIFactory.COLOR_BUTTON
const COLOR_BUTTON_HOVER := UIFactory.COLOR_BUTTON_HOVER
const COLOR_BORDER := UIFactory.COLOR_BORDER
const COLOR_BORDER_SOFT := UIFactory.COLOR_BORDER_SOFT
const COLOR_ACCENT := UIFactory.COLOR_ACCENT
const COLOR_ACCENT_BRIGHT := UIFactory.COLOR_ACCENT_BRIGHT
const COLOR_TEAL := UIFactory.COLOR_TEAL
const COLOR_HEALTH := UIFactory.COLOR_HEALTH
const COLOR_DANGER := UIFactory.COLOR_DANGER
const COLOR_WARNING := UIFactory.COLOR_WARNING
const COLOR_TEXT := UIFactory.COLOR_TEXT
const COLOR_TEXT_MUTED := UIFactory.COLOR_TEXT_MUTED
const COLOR_TEXT_DIM := UIFactory.COLOR_TEXT_DIM
const COLOR_TRACK := UIFactory.COLOR_TRACK

var _root: Control
var _backdrop: ColorRect
var _modal_tint: ColorRect
var _pages: Dictionary = {}
var _current_view := ""
var _settings_return_view := "main_menu"

var _hud_health_bar: ProgressBar
var _hud_health_label: Label
var _hud_sector_label: Label
var _hud_time_label: Label
var _hud_objective_label: Label
var _hud_stage_label: Label
var _hud_stage_bar: ProgressBar
var _hud_prompt_label: Label
var _hud_prompt_panel: PanelContainer
var _hud_scrap_label: Label
var _hud_overdrive_label: Label
var _hud_overdrive_bar: ProgressBar
var _hud_controls_label: Label
var _hud_lockdown_label: Label
var _hud_lockdown_dot: ColorRect
var _hud_status_panel: PanelContainer
var _hud_status_label: Label

var _fullscreen_option: OptionButton
var _resolution_option: OptionButton
var _vsync_option: OptionButton
var _master_slider: HSlider
var _music_slider: HSlider
var _sfx_slider: HSlider

var _victory_time_label: Label
var _victory_best_label: Label
var _victory_best_caption_label: Label
var _victory_title_label: Label
var _victory_subtitle_label: Label
var _victory_route_label: Label
var _victory_continue_button: Button
var _victory_menu_button: Button
var _victory_restart_button: Button

var _resolution_values: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1600, 900),
	Vector2i(1920, 1080)
]


func _ready() -> void:
	layer = 100

	_root = Control.new()
	_root.name = "FacilityUIRoot"
	_set_full_rect(_root)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_backdrop = ColorRect.new()
	_backdrop.name = "MenuBackdrop"
	_set_full_rect(_backdrop)
	_backdrop.color = COLOR_BACKGROUND
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_backdrop)
	_build_backdrop_details()

	_modal_tint = ColorRect.new()
	_modal_tint.name = "ModalTint"
	_set_full_rect(_modal_tint)
	_modal_tint.color = Color(0.008, 0.016, 0.020, 0.78)
	_modal_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_modal_tint)

	_build_hud()
	_build_main_menu()
	_build_pause()
	_build_settings()
	_build_death()
	_build_victory()

	show_main_menu()


func show_main_menu() -> void:
	_show_view("main_menu", true, false, "main_play_button")


func show_hud() -> void:
	_show_view("hud", false, false)


func show_pause() -> void:
	_show_view("pause", false, true, "pause_resume_button")


func show_settings() -> void:
	if _current_view != "settings" and not _current_view.is_empty():
		_settings_return_view = _current_view
	_show_view("settings", false, true, "settings_fullscreen_option")


func show_death() -> void:
	_show_view("death", false, true, "death_restart_button")


func show_victory(completion_seconds: float, best_seconds: float) -> void:
	if is_instance_valid(_victory_title_label):
		_victory_title_label.text = "FACILITY SECURED"
		_victory_subtitle_label.text = "Extraction lift reached. The operation is complete."
		_victory_route_label.text = "CAMPAIGN COMPLETE  //  04 SECTORS SECURED"
	if is_instance_valid(_victory_time_label):
		_victory_time_label.text = _format_time(completion_seconds)
	if is_instance_valid(_victory_best_label):
		if best_seconds > 0.0:
			_victory_best_label.text = _format_time(best_seconds)
		else:
			_victory_best_label.text = "—"
	if is_instance_valid(_victory_best_caption_label):
		_victory_best_caption_label.text = "BEST RECORDED TIME"
	if is_instance_valid(_victory_continue_button):
		_victory_continue_button.visible = false
	if is_instance_valid(_victory_menu_button):
		_victory_menu_button.text = "RETURN TO MAIN MENU"
	if is_instance_valid(_victory_restart_button):
		_victory_restart_button.text = "RUN IT AGAIN"
	_show_view("victory", false, true, "victory_main_menu_button")

func show_sector_clear(next_index: int, next_name: String, elapsed_seconds: float) -> void:
	if is_instance_valid(_victory_title_label):
		_victory_title_label.text = "SECTOR %02d CLEARED" % (next_index + 6)
		_victory_subtitle_label.text = "The route is open. A deeper system is waking up."
		_victory_route_label.text = "NEXT SECTOR  %02d  //  04-SECTOR CAMPAIGN" % (next_index + 7)
	if is_instance_valid(_victory_time_label):
		_victory_time_label.text = _format_time(elapsed_seconds)
	if is_instance_valid(_victory_best_label):
		_victory_best_label.text = "SECTOR %02d  //  %s" % [next_index + 7, next_name]
	if is_instance_valid(_victory_best_caption_label):
		_victory_best_caption_label.text = "NEXT DESTINATION"
	if is_instance_valid(_victory_continue_button):
		_victory_continue_button.text = "ENTER SECTOR %02d" % (next_index + 7)
		_victory_continue_button.visible = true
	if is_instance_valid(_victory_menu_button):
		_victory_menu_button.text = "RETURN TO MAIN MENU"
	if is_instance_valid(_victory_restart_button):
		_victory_restart_button.text = "RESTART CAMPAIGN"
	_show_view("victory", false, true, "victory_continue_button")


func update_hud(health_ratio: float, objective: String, prompt: String, scrap_count: int, lockdown: bool, sector_label: String = "", elapsed_seconds: float = 0.0, objective_progress: float = 0.0, objective_step: String = "", overdrive_ratio: float = 0.0, overdrive_seconds: float = 0.0) -> void:
	if is_instance_valid(_hud_health_bar):
		var clamped_health := clampf(health_ratio, 0.0, 1.0)
		_hud_health_bar.value = clamped_health * 100.0
		_hud_health_label.text = "HEALTH  %03d%%" % roundi(clamped_health * 100.0)
	if is_instance_valid(_hud_sector_label) and not sector_label.is_empty():
		_hud_sector_label.text = sector_label
	if is_instance_valid(_hud_time_label):
		_hud_time_label.text = "RUN  %s" % _format_time(elapsed_seconds)
	if is_instance_valid(_hud_objective_label):
		_hud_objective_label.text = objective if not objective.is_empty() else "NO ACTIVE OBJECTIVE"
	if is_instance_valid(_hud_stage_label):
		_hud_stage_label.text = objective_step if not objective_step.is_empty() else "STEP 01 / 04"
	if is_instance_valid(_hud_stage_bar):
		_hud_stage_bar.value = clampf(objective_progress, 0.0, 1.0) * 100.0
	if is_instance_valid(_hud_prompt_label):
		_hud_prompt_label.text = prompt
		_hud_prompt_panel.visible = not prompt.is_empty()
	if is_instance_valid(_hud_scrap_label):
		_hud_scrap_label.text = "SCRAP  %02d" % maxi(scrap_count, 0)
	if is_instance_valid(_hud_overdrive_label) and is_instance_valid(_hud_overdrive_bar):
		var charge := clampf(overdrive_ratio, 0.0, 1.0)
		if overdrive_seconds > 0.0:
			_hud_overdrive_label.text = "OVERDRIVE  %.1fs" % overdrive_seconds
			_hud_overdrive_label.add_theme_color_override("font_color", COLOR_ACCENT_BRIGHT)
			_hud_overdrive_bar.value = clampf(overdrive_seconds / 4.5, 0.0, 1.0) * 100.0
		elif charge >= 0.999:
			_hud_overdrive_label.text = "OVERDRIVE READY  //  [Q]"
			_hud_overdrive_label.add_theme_color_override("font_color", COLOR_ACCENT_BRIGHT)
			_hud_overdrive_bar.value = 100.0
		else:
			_hud_overdrive_label.text = "OVERDRIVE  %02d%%" % roundi(charge * 100.0)
			_hud_overdrive_label.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
			_hud_overdrive_bar.value = charge * 100.0
	if is_instance_valid(_hud_lockdown_label):
		_hud_lockdown_label.text = "LOCKDOWN ACTIVE" if lockdown else "LOCKDOWN CLEAR"
		_hud_lockdown_label.add_theme_color_override("font_color", COLOR_DANGER if lockdown else COLOR_TEAL)
	if is_instance_valid(_hud_lockdown_dot):
		_hud_lockdown_dot.color = COLOR_DANGER if lockdown else COLOR_TEAL


func apply_settings(values: Dictionary) -> void:
	if not is_instance_valid(_fullscreen_option):
		return
	_fullscreen_option.set_block_signals(true)
	_resolution_option.set_block_signals(true)
	_vsync_option.set_block_signals(true)
	_master_slider.set_block_signals(true)
	_music_slider.set_block_signals(true)
	_sfx_slider.set_block_signals(true)
	_fullscreen_option.select(1 if bool(values.get("fullscreen", false)) else 0)
	var requested: Vector2i = values.get("resolution", Vector2i(1280, 720))
	var resolution_index := 0
	for index in _resolution_values.size():
		if _resolution_values[index] == requested:
			resolution_index = index
	_resolution_option.select(resolution_index)
	# VSync adds On at index 0 (ID 1) and Off at index 1 (ID 0).
	_vsync_option.select(0 if bool(values.get("vsync", true)) else 1)
	_master_slider.value = clampf(float(values.get("master", 0.8)), 0.0, 1.0) * 100.0
	_music_slider.value = clampf(float(values.get("music", 0.55)), 0.0, 1.0) * 100.0
	_sfx_slider.value = clampf(float(values.get("sfx", 0.8)), 0.0, 1.0) * 100.0
	_fullscreen_option.set_block_signals(false)
	_resolution_option.set_block_signals(false)
	_vsync_option.set_block_signals(false)
	_master_slider.set_block_signals(false)
	_music_slider.set_block_signals(false)
	_sfx_slider.set_block_signals(false)


func set_status(text: String, color: Color) -> void:
	if not is_instance_valid(_hud_status_panel) or not is_instance_valid(_hud_status_label):
		return
	_hud_status_label.text = text
	_hud_status_label.add_theme_color_override("font_color", color)
	_hud_status_panel.visible = not text.is_empty()


func close_all() -> void:
	for page_name in _pages:
		var page: Control = _pages[page_name]
		page.visible = false
	_backdrop.visible = false
	_modal_tint.visible = false
	_current_view = ""


func _show_view(view_name: String, show_backdrop: bool, show_tint: bool, focus_node_name: String = "") -> void:
	for page_name in _pages:
		var page: Control = _pages[page_name]
		page.visible = page_name == view_name

	_backdrop.visible = show_backdrop
	_modal_tint.visible = show_tint
	_current_view = view_name

	if not focus_node_name.is_empty():
		var focus_node := _root.find_child(focus_node_name, true, false)
		if focus_node is Control:
			(focus_node as Control).call_deferred("grab_focus")


func _build_backdrop_details() -> void:
	var top_rule := ColorRect.new()
	top_rule.color = COLOR_ACCENT
	top_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_rule.anchor_left = 0.0
	top_rule.anchor_right = 1.0
	top_rule.anchor_top = 0.0
	top_rule.anchor_bottom = 0.0
	top_rule.offset_left = 34.0
	top_rule.offset_right = -34.0
	top_rule.offset_top = 26.0
	top_rule.offset_bottom = 28.0
	_backdrop.add_child(top_rule)

	var bottom_rule := ColorRect.new()
	bottom_rule.color = COLOR_BORDER_SOFT
	bottom_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_rule.anchor_left = 0.0
	bottom_rule.anchor_right = 1.0
	bottom_rule.anchor_top = 1.0
	bottom_rule.anchor_bottom = 1.0
	bottom_rule.offset_left = 34.0
	bottom_rule.offset_right = -34.0
	bottom_rule.offset_top = -28.0
	bottom_rule.offset_bottom = -26.0
	_backdrop.add_child(bottom_rule)

	var left_marker := ColorRect.new()
	left_marker.color = COLOR_TEAL
	left_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_marker.anchor_left = 0.0
	left_marker.anchor_right = 0.0
	left_marker.anchor_top = 0.0
	left_marker.anchor_bottom = 0.0
	left_marker.offset_left = 34.0
	left_marker.offset_right = 39.0
	left_marker.offset_top = 26.0
	left_marker.offset_bottom = 76.0
	_backdrop.add_child(left_marker)


func _build_main_menu() -> void:
	var page := _new_page("main_menu")

	var header := _make_label("FACILITY ESCAPE  //  CAMPAIGN 01", 13, COLOR_TEXT_MUTED)
	_place_control(header, 0.0, 0.0, 0.0, 0.0, 44.0, 42.0, 390.0, 68.0)
	page.add_child(header)

	var build_label := _make_label("LOCAL OPERATIONS BUILD 04.7", 11, COLOR_TEXT_DIM)
	build_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place_control(build_label, 1.0, 0.0, 1.0, 0.0, -330.0, 42.0, -44.0, 66.0)
	page.add_child(build_label)

	var column := _make_dialog_content(page, Vector2(600.0, 590.0), "FACILITY ESCAPE", "A four-sector survival operation in a compromised industrial site.")

	var mission_card := PanelContainer.new()
	mission_card.name = "MissionCard"
	mission_card.add_theme_stylebox_override("panel", _make_style(COLOR_PANEL_SOFT, COLOR_BORDER_SOFT, 4, 1))
	mission_card.custom_minimum_size = Vector2(0.0, 72.0)
	column.add_child(mission_card)
	var mission_margin := _make_margin_container(14.0, 14.0, 12.0, 12.0)
	mission_card.add_child(mission_margin)
	var mission_row := HBoxContainer.new()
	mission_row.add_theme_constant_override("separation", 14)
	mission_margin.add_child(mission_row)
	var mission_marker := ColorRect.new()
	mission_marker.color = COLOR_ACCENT
	mission_marker.custom_minimum_size = Vector2(4.0, 0.0)
	mission_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mission_row.add_child(mission_marker)
	var mission_copy := VBoxContainer.new()
	mission_copy.add_theme_constant_override("separation", 3)
	mission_row.add_child(mission_copy)
	mission_copy.add_child(_make_label("PRIMARY DIRECTIVE", 11, COLOR_ACCENT_BRIGHT))
	mission_copy.add_child(_make_label("Reach the extraction lift before the facility seals.", 14, COLOR_TEXT))

	column.add_child(_make_spacer(5.0))

	var route_card := PanelContainer.new()
	route_card.name = "CampaignRouteCard"
	route_card.add_theme_stylebox_override("panel", _make_style(COLOR_PANEL_SOFT, COLOR_BORDER_SOFT, 4, 1))
	route_card.custom_minimum_size = Vector2(0.0, 76.0)
	column.add_child(route_card)
	var route_margin := _make_margin_container(14.0, 14.0, 10.0, 10.0)
	route_card.add_child(route_margin)
	var route_column := VBoxContainer.new()
	route_column.add_theme_constant_override("separation", 7)
	route_margin.add_child(route_column)
	route_column.add_child(_make_label("CAMPAIGN ROUTE  //  4 SECTORS", 10, COLOR_ACCENT_BRIGHT))
	var route_row := HBoxContainer.new()
	route_row.add_theme_constant_override("separation", 6)
	route_column.add_child(route_row)
	var route_names := ["07  ANNEX", "08  DECK", "09  CORE", "10  RING"]
	for route_index in route_names.size():
		var route_chip := PanelContainer.new()
		route_chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		route_chip.custom_minimum_size = Vector2(0.0, 28.0)
		var chip_border := COLOR_ACCENT if route_index == 0 else COLOR_BORDER_SOFT
		var chip_fill := Color(0.13, 0.10, 0.065, 0.98) if route_index == 0 else COLOR_BUTTON
		route_chip.add_theme_stylebox_override("panel", _make_style(chip_fill, chip_border, 3, 1))
		var chip_margin := _make_margin_container(6.0, 6.0, 4.0, 4.0)
		route_chip.add_child(chip_margin)
		var chip_label := _make_label(route_names[route_index], 10, COLOR_ACCENT_BRIGHT if route_index == 0 else COLOR_TEXT_MUTED)
		chip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip_margin.add_child(chip_label)
		route_row.add_child(route_chip)

	column.add_child(_make_spacer(5.0))

	var play_button := _make_button("BEGIN OPERATION", true)
	play_button.name = "main_play_button"
	play_button.pressed.connect(_on_play_pressed)
	column.add_child(play_button)

	var settings_button := _make_button("SETTINGS")
	settings_button.name = "main_settings_button"
	settings_button.pressed.connect(_on_settings_pressed)
	column.add_child(settings_button)

	var quit_button := _make_button("QUIT TO DESKTOP")
	quit_button.name = "main_quit_button"
	quit_button.pressed.connect(_on_quit_pressed)
	column.add_child(quit_button)

	var footer := _make_label("WASD MOVE     LMB FIRE     SPACE DASH     E USE     Q SURGE     ESC PAUSE", 10, COLOR_TEXT_DIM)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_make_spacer(3.0))
	column.add_child(footer)


func _build_hud() -> void:
	var page := _new_page("hud")
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var status_header := _make_label("LIVE FACILITY LINK", 11, COLOR_TEXT_DIM)
	_place_control(status_header, 0.0, 0.0, 0.0, 0.0, 38.0, 26.0, 250.0, 45.0)
	page.add_child(status_header)
	_hud_sector_label = _make_label("SECTOR 07  //  RESEARCH ANNEX", 12, COLOR_ACCENT_BRIGHT)
	_place_control(_hud_sector_label, 0.0, 0.0, 0.0, 0.0, 38.0, 43.0, 420.0, 62.0)
	page.add_child(_hud_sector_label)
	_hud_time_label = _make_label("RUN  00:00.00", 11, COLOR_TEXT_DIM)
	_hud_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place_control(_hud_time_label, 1.0, 0.0, 1.0, 0.0, -260.0, 26.0, -34.0, 45.0)
	page.add_child(_hud_time_label)

	var vitals_panel := PanelContainer.new()
	vitals_panel.name = "VitalsPanel"
	_set_top_left(vitals_panel, 34.0, 56.0, 342.0, 198.0)
	vitals_panel.add_theme_stylebox_override("panel", _make_style(COLOR_PANEL, COLOR_BORDER, 5, 1))
	vitals_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(vitals_panel)
	var vitals_margin := _make_margin_container(16.0, 16.0, 13.0, 13.0)
	vitals_panel.add_child(vitals_margin)
	var vitals_column := VBoxContainer.new()
	vitals_column.add_theme_constant_override("separation", 9)
	vitals_margin.add_child(vitals_column)

	var vitals_heading := _make_label("VITALS", 11, COLOR_ACCENT_BRIGHT)
	vitals_column.add_child(vitals_heading)
	_hud_health_label = _make_label("HEALTH  100%", 13, COLOR_TEXT)
	vitals_column.add_child(_hud_health_label)
	_hud_health_bar = ProgressBar.new()
	_hud_health_bar.name = "HealthBar"
	_hud_health_bar.min_value = 0.0
	_hud_health_bar.max_value = 100.0
	_hud_health_bar.value = 100.0
	_hud_health_bar.show_percentage = false
	_hud_health_bar.custom_minimum_size = Vector2(0.0, 12.0)
	_hud_health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_health_bar.add_theme_stylebox_override("background", _make_style(COLOR_TRACK, COLOR_BORDER_SOFT, 3, 1))
	_hud_health_bar.add_theme_stylebox_override("fill", _make_style(COLOR_HEALTH, COLOR_HEALTH, 3, 0))
	vitals_column.add_child(_hud_health_bar)
	_hud_scrap_label = _make_label("SCRAP  00", 12, COLOR_TEXT_MUTED)
	vitals_column.add_child(_hud_scrap_label)
	var overdrive_divider := _make_divider()
	overdrive_divider.custom_minimum_size = Vector2(0.0, 1.0)
	vitals_column.add_child(overdrive_divider)
	_hud_overdrive_label = _make_label("OVERDRIVE  00%", 11, COLOR_TEXT_MUTED)
	vitals_column.add_child(_hud_overdrive_label)
	_hud_overdrive_bar = ProgressBar.new()
	_hud_overdrive_bar.name = "OverdriveBar"
	_hud_overdrive_bar.min_value = 0.0
	_hud_overdrive_bar.max_value = 100.0
	_hud_overdrive_bar.value = 0.0
	_hud_overdrive_bar.show_percentage = false
	_hud_overdrive_bar.custom_minimum_size = Vector2(0.0, 8.0)
	_hud_overdrive_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_overdrive_bar.add_theme_stylebox_override("background", _make_style(COLOR_TRACK, COLOR_BORDER_SOFT, 3, 1))
	_hud_overdrive_bar.add_theme_stylebox_override("fill", _make_style(COLOR_ACCENT, COLOR_ACCENT, 3, 0))
	vitals_column.add_child(_hud_overdrive_bar)

	var objective_panel := PanelContainer.new()
	objective_panel.name = "ObjectivePanel"
	_set_top_center(objective_panel, 28.0, 24.0, 430.0, 128.0)
	objective_panel.add_theme_stylebox_override("panel", _make_style(Color(0.035, 0.055, 0.062, 0.94), COLOR_BORDER_SOFT, 4, 1))
	objective_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(objective_panel)
	var objective_margin := _make_margin_container(18.0, 18.0, 12.0, 12.0)
	objective_panel.add_child(objective_margin)
	var objective_column := VBoxContainer.new()
	objective_column.add_theme_constant_override("separation", 4)
	objective_margin.add_child(objective_column)
	objective_column.add_child(_make_label("CURRENT OBJECTIVE", 10, COLOR_ACCENT_BRIGHT))
	_hud_objective_label = _make_label("NO ACTIVE OBJECTIVE", 15, COLOR_TEXT)
	_hud_objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective_column.add_child(_hud_objective_label)
	_hud_stage_label = _make_label("STEP 01 / 04", 10, COLOR_TEXT_MUTED)
	objective_column.add_child(_hud_stage_label)
	_hud_stage_bar = ProgressBar.new()
	_hud_stage_bar.name = "ObjectiveStageBar"
	_hud_stage_bar.min_value = 0.0
	_hud_stage_bar.max_value = 100.0
	_hud_stage_bar.value = 0.0
	_hud_stage_bar.show_percentage = false
	_hud_stage_bar.custom_minimum_size = Vector2(0.0, 7.0)
	_hud_stage_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_stage_bar.add_theme_stylebox_override("background", _make_style(COLOR_TRACK, COLOR_BORDER_SOFT, 3, 1))
	_hud_stage_bar.add_theme_stylebox_override("fill", _make_style(COLOR_ACCENT, COLOR_ACCENT, 3, 0))
	objective_column.add_child(_hud_stage_bar)

	var lockdown_panel := PanelContainer.new()
	lockdown_panel.name = "LockdownPanel"
	_set_top_right(lockdown_panel, 34.0, 28.0, 272.0, 62.0)
	lockdown_panel.add_theme_stylebox_override("panel", _make_style(COLOR_PANEL, COLOR_BORDER_SOFT, 4, 1))
	lockdown_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(lockdown_panel)
	var lockdown_margin := _make_margin_container(13.0, 13.0, 10.0, 10.0)
	lockdown_panel.add_child(lockdown_margin)
	var lockdown_row := HBoxContainer.new()
	lockdown_row.add_theme_constant_override("separation", 9)
	lockdown_margin.add_child(lockdown_row)
	_hud_lockdown_dot = ColorRect.new()
	_hud_lockdown_dot.color = COLOR_TEAL
	_hud_lockdown_dot.custom_minimum_size = Vector2(7.0, 7.0)
	_hud_lockdown_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lockdown_row.add_child(_hud_lockdown_dot)
	_hud_lockdown_label = _make_label("LOCKDOWN CLEAR", 11, COLOR_TEAL)
	lockdown_row.add_child(_hud_lockdown_label)

	_hud_status_panel = PanelContainer.new()
	_hud_status_panel.name = "StatusPanel"
	_set_top_right(_hud_status_panel, 34.0, 100.0, 330.0, 55.0)
	_hud_status_panel.add_theme_stylebox_override("panel", _make_style(COLOR_PANEL_SOFT, COLOR_BORDER_SOFT, 4, 1))
	_hud_status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_status_panel.visible = false
	page.add_child(_hud_status_panel)
	var status_margin := _make_margin_container(13.0, 13.0, 9.0, 9.0)
	_hud_status_panel.add_child(status_margin)
	_hud_status_label = _make_label("", 12, COLOR_WARNING)
	_hud_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status_margin.add_child(_hud_status_label)

	_hud_prompt_panel = PanelContainer.new()
	_hud_prompt_panel.name = "PromptPanel"
	_set_bottom_center(_hud_prompt_panel, 42.0, 28.0, 580.0, 62.0)
	_hud_prompt_panel.add_theme_stylebox_override("panel", _make_style(Color(0.035, 0.055, 0.062, 0.96), COLOR_BORDER, 4, 1))
	_hud_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(_hud_prompt_panel)
	var prompt_margin := _make_margin_container(18.0, 18.0, 11.0, 11.0)
	_hud_prompt_panel.add_child(prompt_margin)
	_hud_prompt_label = _make_label("", 13, COLOR_TEXT)
	_hud_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_margin.add_child(_hud_prompt_label)
	_hud_prompt_panel.visible = false

	var controls_panel := PanelContainer.new()
	controls_panel.name = "ControlsPanel"
	_set_bottom_left(controls_panel, 34.0, 28.0, 340.0, 34.0)
	controls_panel.add_theme_stylebox_override("panel", _make_style(Color(0.035, 0.055, 0.062, 0.92), COLOR_BORDER_SOFT, 4, 1))
	controls_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(controls_panel)
	var controls_margin := _make_margin_container(10.0, 10.0, 7.0, 7.0)
	controls_panel.add_child(controls_margin)
	_hud_controls_label = _make_label("WASD MOVE  •  LMB FIRE  •  SPACE DASH  •  E USE  •  Q SURGE", 9, COLOR_TEXT_DIM)
	_hud_controls_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls_margin.add_child(_hud_controls_label)


func _build_pause() -> void:
	var page := _new_page("pause")
	var column := _make_dialog_content(page, Vector2(500.0, 520.0), "SYSTEM PAUSED", "Threats suspended. Resume when you are ready.")

	var status_card := PanelContainer.new()
	status_card.add_theme_stylebox_override("panel", _make_style(COLOR_PANEL_SOFT, COLOR_BORDER_SOFT, 4, 1))
	status_card.custom_minimum_size = Vector2(0.0, 56.0)
	column.add_child(status_card)
	var status_margin := _make_margin_container(13.0, 13.0, 10.0, 10.0)
	status_card.add_child(status_margin)
	var status_copy := _make_label("INPUT LINK STANDBY  //  THREATS FROZEN", 11, COLOR_TEAL)
	status_copy.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_margin.add_child(status_copy)

	column.add_child(_make_spacer(5.0))
	var resume_button := _make_button("RESUME OPERATION", true)
	resume_button.name = "pause_resume_button"
	resume_button.pressed.connect(_on_resume_pressed)
	column.add_child(resume_button)

	var settings_button := _make_button("SETTINGS")
	settings_button.name = "pause_settings_button"
	settings_button.pressed.connect(_on_settings_pressed)
	column.add_child(settings_button)

	var restart_button := _make_button("RESTART OPERATION")
	restart_button.name = "pause_restart_button"
	restart_button.pressed.connect(_on_restart_pressed)
	column.add_child(restart_button)

	var menu_button := _make_button("RETURN TO MAIN MENU")
	menu_button.name = "pause_main_menu_button"
	menu_button.pressed.connect(_on_main_menu_pressed)
	column.add_child(menu_button)


func _build_settings() -> void:
	var page := _new_page("settings")
	var panel := _make_center_panel(page, Vector2(760.0, 640.0))
	var margin := _make_margin_container(30.0, 30.0, 26.0, 26.0)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 9)
	margin.add_child(column)

	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 14)
	column.add_child(header_row)
	var header_marker := ColorRect.new()
	header_marker.color = COLOR_ACCENT
	header_marker.custom_minimum_size = Vector2(4.0, 48.0)
	header_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_row.add_child(header_marker)
	var header_copy := VBoxContainer.new()
	header_copy.add_theme_constant_override("separation", 2)
	header_row.add_child(header_copy)
	header_copy.add_child(_make_label("SYSTEM SETTINGS", 24, COLOR_TEXT))
	header_copy.add_child(_make_label("Tune the facility link for this station.", 12, COLOR_TEXT_MUTED))

	column.add_child(_make_spacer(2.0))
	column.add_child(_make_divider())
	column.add_child(_make_spacer(4.0))

	_fullscreen_option = _make_option_button()
	_fullscreen_option.name = "settings_fullscreen_option"
	_fullscreen_option.add_item("Windowed", 0)
	_fullscreen_option.add_item("Fullscreen", 1)
	_fullscreen_option.select(0)
	_fullscreen_option.item_selected.connect(_on_setting_option_changed)
	column.add_child(_make_settings_row("DISPLAY MODE", "Choose how the facility occupies the display.", _fullscreen_option))

	_resolution_option = _make_option_button()
	_resolution_option.name = "settings_resolution_option"
	for index in _resolution_values.size():
		var resolution := _resolution_values[index]
		_resolution_option.add_item("%d × %d" % [resolution.x, resolution.y], index)
	_resolution_option.select(0)
	_resolution_option.item_selected.connect(_on_setting_option_changed)
	column.add_child(_make_settings_row("RESOLUTION", "Viewport size used in windowed mode.", _resolution_option))

	_vsync_option = _make_option_button()
	_vsync_option.name = "settings_vsync_option"
	_vsync_option.add_item("On", 1)
	_vsync_option.add_item("Off", 0)
	_vsync_option.select(0)
	_vsync_option.item_selected.connect(_on_setting_option_changed)
	column.add_child(_make_settings_row("VERTICAL SYNC", "Reduce tearing by matching the display refresh.", _vsync_option))

	_master_slider = _make_slider(80.0)
	_master_slider.name = "settings_master_slider"
	_master_slider.value_changed.connect(_on_setting_slider_changed)
	column.add_child(_make_settings_row("MASTER VOLUME", "Overall output level for the operation.", _master_slider))

	_music_slider = _make_slider(65.0)
	_music_slider.name = "settings_music_slider"
	_music_slider.value_changed.connect(_on_setting_slider_changed)
	column.add_child(_make_settings_row("MUSIC VOLUME", "Ambient systems and facility score.", _music_slider))

	_sfx_slider = _make_slider(85.0)
	_sfx_slider.name = "settings_sfx_slider"
	_sfx_slider.value_changed.connect(_on_setting_slider_changed)
	column.add_child(_make_settings_row("SFX VOLUME", "Movement, weapons, alerts, and interactions.", _sfx_slider))

	column.add_child(_make_spacer(4.0))
	var note := _make_label("Changes are applied immediately to the active session.", 11, COLOR_TEXT_DIM)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(note)
	column.add_child(_make_spacer(2.0))

	var back_button := _make_button("BACK", true)
	back_button.name = "settings_back_button"
	back_button.pressed.connect(_on_settings_back_pressed)
	column.add_child(back_button)


func _build_death() -> void:
	var page := _new_page("death")
	var column := _make_dialog_content(page, Vector2(520.0, 470.0), "SIGNAL LOST", "The facility link has gone silent.")

	var alert_card := PanelContainer.new()
	alert_card.add_theme_stylebox_override("panel", _make_style(Color(0.130, 0.060, 0.060, 0.98), Color(0.420, 0.145, 0.135, 1.0), 4, 1))
	alert_card.custom_minimum_size = Vector2(0.0, 70.0)
	column.add_child(alert_card)
	var alert_margin := _make_margin_container(14.0, 14.0, 12.0, 12.0)
	alert_card.add_child(alert_margin)
	var alert_label := _make_label("CRITICAL FAILURE  //  OPERATOR DOWN", 12, COLOR_DANGER)
	alert_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	alert_margin.add_child(alert_label)

	column.add_child(_make_spacer(7.0))
	var restart_button := _make_button("RESTART OPERATION", true)
	restart_button.name = "death_restart_button"
	restart_button.pressed.connect(_on_restart_pressed)
	column.add_child(restart_button)

	var menu_button := _make_button("RETURN TO MAIN MENU")
	menu_button.name = "death_main_menu_button"
	menu_button.pressed.connect(_on_main_menu_pressed)
	column.add_child(menu_button)


func _build_victory() -> void:
	var page := _new_page("victory")
	var column := _make_dialog_content(page, Vector2(560.0, 500.0), "FACILITY SECURED", "Extraction lift reached. The operation is complete.")
	_victory_title_label = column.get_node("DialogTitle") as Label
	_victory_subtitle_label = column.get_node("DialogSubtitle") as Label
	_victory_route_label = _make_label("CAMPAIGN ROUTE  //  04 SECTORS", 10, COLOR_ACCENT_BRIGHT)
	column.add_child(_victory_route_label)
	column.add_child(_make_spacer(2.0))

	var stats_card := PanelContainer.new()
	stats_card.add_theme_stylebox_override("panel", _make_style(COLOR_PANEL_SOFT, COLOR_BORDER_SOFT, 4, 1))
	stats_card.custom_minimum_size = Vector2(0.0, 112.0)
	column.add_child(stats_card)
	var stats_margin := _make_margin_container(15.0, 15.0, 13.0, 13.0)
	stats_card.add_child(stats_margin)
	var stats_column := VBoxContainer.new()
	stats_column.add_theme_constant_override("separation", 8)
	stats_margin.add_child(stats_column)
	var completion_row := _make_stat_row("COMPLETION TIME")
	_victory_time_label = completion_row.get_node("Value") as Label
	stats_column.add_child(completion_row)
	var best_row := _make_stat_row("BEST RECORDED TIME")
	_victory_best_caption_label = best_row.get_child(0) as Label
	_victory_best_label = best_row.get_node("Value") as Label
	stats_column.add_child(best_row)

	column.add_child(_make_spacer(8.0))
	_victory_continue_button = _make_button("ENTER NEXT SECTOR", true)
	_victory_continue_button.name = "victory_continue_button"
	_victory_continue_button.pressed.connect(_on_continue_pressed)
	_victory_continue_button.visible = false
	column.add_child(_victory_continue_button)

	_victory_menu_button = _make_button("RETURN TO MAIN MENU", true)
	_victory_menu_button.name = "victory_main_menu_button"
	_victory_menu_button.pressed.connect(_on_main_menu_pressed)
	column.add_child(_victory_menu_button)

	_victory_restart_button = _make_button("RUN IT AGAIN")
	_victory_restart_button.name = "victory_restart_button"
	_victory_restart_button.pressed.connect(_on_restart_pressed)
	column.add_child(_victory_restart_button)


func _make_dialog_content(page: Control, size: Vector2, title_text: String, subtitle_text: String) -> VBoxContainer:
	var panel := _make_center_panel(page, size)
	var margin := _make_margin_container(30.0, 30.0, 28.0, 28.0)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)

	var accent_bar := ColorRect.new()
	accent_bar.color = COLOR_ACCENT
	accent_bar.custom_minimum_size = Vector2(0.0, 4.0)
	accent_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(accent_bar)
	column.add_child(_make_spacer(3.0))

	var title := _make_label(title_text, 28, COLOR_TEXT)
	title.name = "DialogTitle"
	column.add_child(title)
	var subtitle := _make_label(subtitle_text, 13, COLOR_TEXT_MUTED)
	subtitle.name = "DialogSubtitle"
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(subtitle)
	column.add_child(_make_spacer(5.0))
	column.add_child(_make_divider())
	column.add_child(_make_spacer(2.0))
	return column


func _make_stat_row(caption: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = caption.replace(" ", "") + "Row"
	row.add_theme_constant_override("separation", 12)
	var label := _make_label(caption, 11, COLOR_TEXT_MUTED)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var value := _make_label("—", 16, COLOR_ACCENT_BRIGHT)
	value.name = "Value"
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	return row


func _make_settings_row(caption: String, description: String, control: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0.0, 54.0)
	row.add_theme_constant_override("separation", 18)

	var copy := VBoxContainer.new()
	copy.custom_minimum_size = Vector2(255.0, 0.0)
	copy.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	copy.add_theme_constant_override("separation", 2)
	row.add_child(copy)
	copy.add_child(_make_label(caption, 12, COLOR_TEXT))
	var detail := _make_label(description, 10, COLOR_TEXT_DIM)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	copy.add_child(detail)

	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	return row


func _make_slider(initial_value: float) -> HSlider:
	return UIFactory.make_slider(initial_value)


func _make_option_button() -> OptionButton:
	return UIFactory.make_option_button()


func _make_button(caption: String, accent: bool = false) -> Button:
	return UIFactory.make_button(caption, accent)


func _make_center_panel(parent: Control, size: Vector2) -> PanelContainer:
	return UIFactory.make_center_panel(parent, size)


func _make_margin_container(left: float, right: float, top: float, bottom: float) -> MarginContainer:
	return UIFactory.make_margin_container(left, right, top, bottom)


func _make_label(label_text: String, font_size: int = 14, color: Color = COLOR_TEXT) -> Label:
	return UIFactory.make_label(label_text, font_size, color)


func _make_divider() -> ColorRect:
	return UIFactory.make_divider()


func _make_spacer(height: float) -> Control:
	return UIFactory.make_spacer(height)


func _make_style(fill: Color, border: Color, radius: int = 4, border_width: int = 1) -> StyleBoxFlat:
	return UIFactory.make_style(fill, border, radius, border_width)


func _new_page(page_name: String) -> Control:
	var page := Control.new()
	page.name = page_name.capitalize() + "Page"
	_set_full_rect(page)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(page)
	_pages[page_name] = page
	return page


func _set_full_rect(control: Control) -> void:
	UIFactory.set_full_rect(control)


func _set_top_left(control: Control, x: float, y: float, width: float, height: float) -> void:
	UIFactory.set_top_left(control, x, y, width, height)


func _set_top_center(control: Control, x: float, y: float, width: float, height: float) -> void:
	UIFactory.set_top_center(control, x, y, width, height)


func _set_top_right(control: Control, right: float, y: float, width: float, height: float) -> void:
	UIFactory.set_top_right(control, right, y, width, height)


func _set_bottom_center(control: Control, bottom: float, bottom_gap: float, width: float, height: float) -> void:
	UIFactory.set_bottom_center(control, bottom, bottom_gap, width, height)


func _set_bottom_left(control: Control, left: float, bottom: float, width: float, height: float) -> void:
	UIFactory.set_bottom_left(control, left, bottom, width, height)


func _place_control(control: Control, anchor_left: float, anchor_top: float, anchor_right: float, anchor_bottom: float, left: float, top: float, right: float, bottom: float) -> void:
	UIFactory.place_control(control, anchor_left, anchor_top, anchor_right, anchor_bottom, left, top, right, bottom)


func _format_time(seconds: float) -> String:
	return UIFactory.format_time(seconds)


func _collect_settings() -> Dictionary:
	var resolution_index := clampi(_resolution_option.selected, 0, _resolution_values.size() - 1)
	return {
		"fullscreen": _fullscreen_option.get_selected_id() == 1,
		"resolution": _resolution_values[resolution_index],
		"vsync": _vsync_option.get_selected_id() == 1,
		"master": _master_slider.value / 100.0,
		"music": _music_slider.value / 100.0,
		"sfx": _sfx_slider.value / 100.0
	}


func _emit_settings_changed() -> void:
	settings_changed.emit(_collect_settings())


func _on_setting_option_changed(_index: int) -> void:
	_emit_settings_changed()


func _on_setting_slider_changed(_value: float) -> void:
	_emit_settings_changed()


func _on_settings_back_pressed() -> void:
	var destination := _settings_return_view
	if destination.is_empty() or not _pages.has(destination):
		destination = "main_menu"
	settings_back_pressed.emit(destination)


func _on_play_pressed() -> void:
	play_pressed.emit()


func _on_settings_pressed() -> void:
	settings_pressed.emit()


func _on_resume_pressed() -> void:
	resume_pressed.emit()


func _on_restart_pressed() -> void:
	restart_pressed.emit()


func _on_main_menu_pressed() -> void:
	main_menu_pressed.emit()


func _on_continue_pressed() -> void:
	continue_pressed.emit()


func _on_quit_pressed() -> void:
	quit_pressed.emit()
