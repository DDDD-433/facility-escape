extends Node2D

## Facility Escape - integration scene and game loop.
## The world is simulated in ordinary 2D coordinates and rendered through a
## fixed isometric projection. This keeps movement/collision readable while
## preserving the chunky 3/4 industrial presentation.

const PlayerClass = preload("res://scripts/player/player.gd")
const EnemyClass = preload("res://scripts/enemies/enemy.gd")
const UIClass = preload("res://scripts/ui/ui.gd")
const Visuals = preload("res://scripts/effects/visuals.gd")
const AudioClass = preload("res://scripts/systems/audio_controller.gd")

const WORLD_SIZE := Vector2(1200.0, 720.0)
const TILE_SIZE := 48.0
const ISO_X := 0.86
const ISO_Y := 0.43
const PLAYER_START := Vector2(136.0, 146.0)
const POWER_SWITCH := Vector2(648.0, 112.0)
const EXTRACTION := Vector2(1052.0, 594.0)
const POWER_GATE := Rect2(720.0, 144.0, 22.0, 124.0)
const HAZARD_ZONE := Rect2(558.0, 354.0, 210.0, 154.0)
const CAMPAIGN_LENGTH := 4
const LEVEL_NAMES := ["RESEARCH ANNEX", "COOLANT DECK", "CORE ACCESS", "CONTAINMENT RING"]
const LEVEL_SUBTITLES := [
	"Sector 07 // recover the extraction route",
	"Sector 08 // breach the thermal control spine",
	"Sector 09 // reach the reactor core before containment fails",
	"Sector 10 // survive the final containment breach",
]
const LEVEL_STARTS := [Vector2(136.0, 146.0), Vector2(154.0, 584.0), Vector2(1044.0, 580.0), Vector2(1040.0, 132.0)]
const LEVEL_POWER_SWITCHES := [POWER_SWITCH, Vector2(438.0, 112.0), Vector2(1008.0, 112.0), Vector2(1040.0, 112.0)]
const LEVEL_EXTRACTIONS := [EXTRACTION, Vector2(1044.0, 580.0), Vector2(150.0, 118.0), Vector2(142.0, 604.0)]
const LEVEL_POWER_GATES := [POWER_GATE, Rect2(520.0, 158.0, 22.0, 124.0), Rect2(760.0, 204.0, 22.0, 136.0), Rect2(300.0, 178.0, 22.0, 136.0)]
const LEVEL_HAZARDS := [
	HAZARD_ZONE,
	Rect2(388.0, 300.0, 194.0, 182.0),
	Rect2(454.0, 278.0, 250.0, 164.0),
	Rect2(420.0, 340.0, 270.0, 160.0),
]
const LEVEL_ACCENTS := [Color("e8b95b"), Color("61c8cf"), Color("d578d4"), Color("e56f5d")]
const ATMOSPHERE_MOTES := [
	Vector2(96.0, 112.0), Vector2(184.0, 278.0), Vector2(286.0, 96.0), Vector2(372.0, 414.0),
	Vector2(486.0, 84.0), Vector2(592.0, 242.0), Vector2(676.0, 520.0), Vector2(768.0, 112.0),
	Vector2(846.0, 368.0), Vector2(934.0, 186.0), Vector2(1028.0, 286.0), Vector2(1108.0, 508.0),
	Vector2(218.0, 586.0), Vector2(732.0, 646.0), Vector2(1004.0, 642.0), Vector2(554.0, 612.0),
]

enum GameMode { MENU, PLAYING, PAUSED, SETTINGS, DEAD, VICTORY }

var mode: GameMode = GameMode.MENU
var player
var enemies: Array = []
var projectiles: Array = []
var effects: Array = []
var pickups: Array = []
var solid_rects: Array[Rect2] = []
var camera_center := PLAYER_START
var camera_target := PLAYER_START
var current_start := PLAYER_START
var current_power_switch := POWER_SWITCH
var current_extraction := EXTRACTION
var current_power_gate := POWER_GATE
var current_hazard_zone := HAZARD_ZONE
var level_index := 0
var level_name := LEVEL_NAMES[0]
var level_subtitle := LEVEL_SUBTITLES[0]
var level_accent: Color = LEVEL_ACCENTS[0]
var campaign_complete := false
var run_time := 0.0
var hazard_tick := 0.0
var footstep_tick := 0.0
var screen_shake_time := 0.0
var screen_shake_strength := 0.0
var screen_shake_offset := Vector2.ZERO
var screen_flash_time := 0.0
var screen_flash_color := Color.WHITE
var objective := "CLEAR INITIAL SECURITY"
var prompt := ""
var status_text := ""
var scrap_count := 0
var overdrive_charge := 0.0
var overdrive_time := 0.0
var first_wave_cleared := false
var power_restored := false
var lockdown_started := false
var lockdown_cleared := false
var elevator_ready := false
var debug_invulnerable := false
var assisted_run := false
var player_spawned := false
var initial_enemy_ids: Array[int] = []
var lockdown_enemy_ids: Array[int] = []
var next_enemy_id := 1
var floor_mesh: ArrayMesh
var floor_grid_points := PackedVector2Array()
var visual_clock := 0.0
var passive_redraw_tick := 0.0
var ui
var audio_controller: AudioClass
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rng.seed = 823742
	_configure_level()
	_setup_collision()
	_setup_audio()
	player = PlayerClass.new()
	player.reset(current_start)
	player_spawned = true
	ui = UIClass.new()
	add_child(ui)
	ui.play_pressed.connect(_on_play_pressed)
	ui.settings_pressed.connect(_on_settings_pressed)
	ui.resume_pressed.connect(_on_resume_pressed)
	ui.restart_pressed.connect(_on_restart_pressed)
	ui.main_menu_pressed.connect(_on_main_menu_pressed)
	ui.continue_pressed.connect(_on_continue_pressed)
	ui.quit_pressed.connect(_on_quit_pressed)
	ui.settings_back_pressed.connect(_on_settings_back_pressed)
	ui.settings_changed.connect(_on_settings_changed)
	_apply_saved_settings()
	if has_node("/root/SaveData"):
		ui.apply_settings(get_node("/root/SaveData").get_settings())
	ui.show_main_menu()
	if _command_line_value("--capture-menu=") != "":
		call_deferred("_capture_menu_frame")
	queue_redraw()

func _exit_tree() -> void:
	if is_instance_valid(audio_controller):
		audio_controller.shutdown()
	audio_controller = null

func _configure_level() -> void:
	level_index = clampi(level_index, 0, CAMPAIGN_LENGTH - 1)
	current_start = LEVEL_STARTS[level_index]
	current_power_switch = LEVEL_POWER_SWITCHES[level_index]
	current_extraction = LEVEL_EXTRACTIONS[level_index]
	current_power_gate = LEVEL_POWER_GATES[level_index]
	current_hazard_zone = LEVEL_HAZARDS[level_index]
	level_name = LEVEL_NAMES[level_index]
	level_subtitle = LEVEL_SUBTITLES[level_index]
	level_accent = LEVEL_ACCENTS[level_index]
	_build_floor_cache()

func _build_floor_cache() -> void:
	# The floor is static in world space. Cache its projected polygons once per
	# sector so the hot draw path only applies a camera translation each frame.
	# A single mesh replaces hundreds of per-tile draw submissions.
	var vertices := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	floor_grid_points = PackedVector2Array()
	var floor_a: Color = [Color("17232a"), Color("16282d"), Color("241d2d"), Color("2a1f26")][level_index]
	var floor_b: Color = [Color("142027"), Color("132329"), Color("1d1826"), Color("241a20")][level_index]
	var hazard_a: Color = [Color("3b2925"), Color("263d3d"), Color("38253a"), Color("4a2925")][level_index]
	var hazard_b: Color = [Color("332522"), Color("213436"), Color("2e2030"), Color("3b2322")][level_index]
	var grid_color := Color(level_accent, 0.12)
	for x in range(0, int(WORLD_SIZE.x), int(TILE_SIZE)):
		for y in range(0, int(WORLD_SIZE.y), int(TILE_SIZE)):
			var rect := Rect2(float(x), float(y), TILE_SIZE, TILE_SIZE)
			var base_points := PackedVector2Array([
				_project_world_at_origin(rect.position),
				_project_world_at_origin(Vector2(rect.end.x, rect.position.y)),
				_project_world_at_origin(rect.end),
				_project_world_at_origin(Vector2(rect.position.x, rect.end.y)),
			])
			var alt := ((x / int(TILE_SIZE)) + (y / int(TILE_SIZE))) % 2 == 0
			var color: Color = floor_a if alt else floor_b
			if current_hazard_zone.grow(10.0).intersects(rect):
				color = hazard_a if alt else hazard_b
			var base_index := vertices.size()
			vertices.append_array(base_points)
			for point_index in range(4):
				colors.append(color)
			indices.append(base_index)
			indices.append(base_index + 1)
			indices.append(base_index + 2)
			indices.append(base_index)
			indices.append(base_index + 2)
			indices.append(base_index + 3)
			floor_grid_points.append(base_points[0])
			floor_grid_points.append(base_points[1])
			floor_grid_points.append(base_points[1])
			floor_grid_points.append(base_points[2])
			floor_grid_points.append(base_points[2])
			floor_grid_points.append(base_points[3])
			floor_grid_points.append(base_points[3])
			floor_grid_points.append(base_points[0])
	var mesh_arrays: Array = []
	mesh_arrays.resize(Mesh.ARRAY_MAX)
	mesh_arrays[Mesh.ARRAY_VERTEX] = vertices
	mesh_arrays[Mesh.ARRAY_COLOR] = colors
	mesh_arrays[Mesh.ARRAY_INDEX] = indices
	floor_mesh = ArrayMesh.new()
	floor_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh_arrays)

func _command_line_value(prefix: String) -> String:
	for argument in OS.get_cmdline_args():
		if String(argument).begins_with(prefix):
			return String(argument).trim_prefix(prefix)
	return ""

func _capture_menu_frame() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var output_path := _command_line_value("--capture-menu=")
	if output_path.is_empty():
		return
	var image := get_viewport().get_texture().get_image()
	image.save_png(output_path)
	get_tree().quit()

func _setup_collision() -> void:
	# Each sector is a compact authored layout built from chunky isometric wall
	# segments. The power gate is handled separately so its state is readable.
	var interior_rects: Array[Rect2] = []
	match level_index:
		1:
			interior_rects = [
				Rect2(260.0, 30.0, 22.0, 250.0), Rect2(260.0, 404.0, 22.0, 286.0),
				Rect2(520.0, 30.0, 22.0, 128.0), Rect2(520.0, 282.0, 22.0, 408.0),
				Rect2(820.0, 30.0, 22.0, 190.0), Rect2(820.0, 344.0, 22.0, 346.0),
				Rect2(360.0, 186.0, 82.0, 38.0), Rect2(612.0, 470.0, 86.0, 34.0),
				Rect2(892.0, 178.0, 68.0, 42.0), Rect2(934.0, 508.0, 74.0, 34.0),
			]
		2:
			interior_rects = [
				Rect2(360.0, 30.0, 22.0, 214.0), Rect2(360.0, 340.0, 22.0, 350.0),
				Rect2(760.0, 30.0, 22.0, 174.0), Rect2(760.0, 340.0, 22.0, 350.0),
				Rect2(448.0, 224.0, 286.0, 22.0), Rect2(448.0, 454.0, 286.0, 22.0),
				Rect2(454.0, 280.0, 56.0, 48.0), Rect2(646.0, 322.0, 58.0, 48.0),
				Rect2(876.0, 88.0, 70.0, 54.0), Rect2(918.0, 520.0, 82.0, 38.0),
			]
		3:
			interior_rects = [
				Rect2(300.0, 30.0, 22.0, 148.0), Rect2(300.0, 314.0, 22.0, 376.0),
				Rect2(620.0, 30.0, 22.0, 204.0), Rect2(620.0, 372.0, 22.0, 318.0),
				Rect2(920.0, 30.0, 22.0, 164.0), Rect2(920.0, 330.0, 22.0, 360.0),
				Rect2(400.0, 170.0, 92.0, 34.0), Rect2(500.0, 500.0, 94.0, 38.0),
				Rect2(718.0, 104.0, 72.0, 48.0), Rect2(760.0, 516.0, 92.0, 36.0),
				Rect2(1030.0, 274.0, 70.0, 54.0),
			]
		_:
			interior_rects = [
				# Spawn room / first room divider: generous opening at the bottom.
				Rect2(320.0, 30.0, 20.0, 150.0), Rect2(320.0, 272.0, 20.0, 418.0),
				# Power room divider with a door-sized opening controlled by the first wave.
				Rect2(720.0, 30.0, 22.0, 114.0), Rect2(720.0, 268.0, 22.0, 422.0),
				# A few machinery blocks make the rooms read as authored spaces.
				Rect2(398.0, 70.0, 64.0, 34.0), Rect2(510.0, 244.0, 74.0, 28.0),
				Rect2(892.0, 74.0, 46.0, 70.0), Rect2(938.0, 358.0, 82.0, 34.0),
				Rect2(238.0, 482.0, 62.0, 40.0),
			]
	solid_rects = [
		Rect2(0.0, 0.0, WORLD_SIZE.x, 30.0),
		Rect2(0.0, WORLD_SIZE.y - 30.0, WORLD_SIZE.x, 30.0),
		Rect2(0.0, 0.0, 30.0, WORLD_SIZE.y),
		Rect2(WORLD_SIZE.x - 30.0, 0.0, 30.0, WORLD_SIZE.y),
	]
	solid_rects.append_array(interior_rects)

func _setup_audio() -> void:
	audio_controller = AudioClass.new()
	audio_controller.name = "FacilityAudio"
	add_child(audio_controller)
	audio_controller.setup()
	if level_index != 0:
		_set_music_track(level_index)

func _set_music_track(track: int) -> void:
	if is_instance_valid(audio_controller):
		audio_controller.set_music_track(track)

func _play_sfx(frequency: float, seconds := 0.09, loudness := 0.14, noisy := false) -> void:
	if is_instance_valid(audio_controller):
		audio_controller.play_sfx(frequency, seconds, loudness, noisy)

func _apply_saved_settings() -> void:
	if not has_node("/root/SaveData"):
		return
	var values: Dictionary = get_node("/root/SaveData").get_settings()
	_apply_window_settings(values)

func _apply_window_settings(values: Dictionary) -> void:
	var resolution: Vector2i = values.get("resolution", Vector2i(1280, 720))
	if resolution.x < 640 or resolution.y < 360:
		resolution = Vector2i(1280, 720)
	DisplayServer.window_set_size(resolution)
	var fullscreen: bool = bool(values.get("fullscreen", false))
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	var vsync_enabled: bool = bool(values.get("vsync", true))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync_enabled else DisplayServer.VSYNC_DISABLED)
	for bus_name in ["Master", "Music", "SFX"]:
		var idx := AudioServer.get_bus_index(bus_name)
		if idx >= 0:
			var key: String = String(bus_name).to_lower()
			var amount: float = clampf(float(values.get(key, 0.8)), 0.0, 1.0)
			AudioServer.set_bus_mute(idx, amount <= 0.0)
			AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(amount, 0.0001)))

func _on_settings_changed(values: Dictionary) -> void:
	if has_node("/root/SaveData"):
		get_node("/root/SaveData").apply_settings(values)
	_apply_window_settings(values)
	_play_sfx(480.0, 0.05, 0.08)

func _on_play_pressed() -> void:
	_start_run()

func _on_settings_pressed() -> void:
	mode = GameMode.SETTINGS
	ui.show_settings()

func _on_resume_pressed() -> void:
	if mode == GameMode.PAUSED:
		mode = GameMode.PLAYING
		ui.show_hud()
		_play_sfx(320.0, 0.05, 0.07)

func _on_restart_pressed() -> void:
	_start_run()

func _on_main_menu_pressed() -> void:
	mode = GameMode.MENU
	campaign_complete = false
	ui.show_main_menu()
	_set_music_track(0)

func _on_continue_pressed() -> void:
	if mode == GameMode.VICTORY and not campaign_complete and level_index < CAMPAIGN_LENGTH - 1:
		_start_next_level()

func _on_settings_back_pressed(destination: String) -> void:
	match destination:
		"hud":
			mode = GameMode.PLAYING
			ui.show_hud()
		"pause":
			mode = GameMode.PAUSED
			ui.show_pause()
		_:
			mode = GameMode.MENU
			ui.show_main_menu()

func _on_quit_pressed() -> void:
	get_tree().quit()

func _start_run() -> void:
	level_index = 0
	campaign_complete = false
	debug_invulnerable = false
	assisted_run = false
	mode = GameMode.PLAYING
	run_time = 0.0
	_begin_level()

func _start_next_level() -> void:
	level_index = mini(level_index + 1, CAMPAIGN_LENGTH - 1)
	_begin_level()

func _begin_level() -> void:
	_configure_level()
	_setup_collision()
	mode = GameMode.PLAYING
	hazard_tick = 0.0
	footstep_tick = 0.0
	objective = "CLEAR INITIAL SECURITY"
	prompt = ""
	status_text = ""
	ui.set_status("", Color(0.62, 0.70, 0.70))
	scrap_count = 0
	overdrive_charge = 0.0
	overdrive_time = 0.0
	first_wave_cleared = false
	power_restored = false
	lockdown_started = false
	lockdown_cleared = false
	elevator_ready = false
	initial_enemy_ids.clear()
	lockdown_enemy_ids.clear()
	enemies.clear()
	projectiles.clear()
	effects.clear()
	_configure_pickups()
	camera_center = current_start
	camera_target = current_start
	next_enemy_id = 1
	player.reset(current_start)
	_spawn_initial_wave()
	ui.show_hud()
	_set_music_track(level_index)
	_play_sfx(220.0 + level_index * 30.0, 0.18, 0.16)
	_trigger_shake(3.0, 0.18)
	queue_redraw()

func _configure_pickups() -> void:
	var pickup_sets := [
		[{"pos": Vector2(454.0, 428.0), "kind": "medkit"}, {"pos": Vector2(944.0, 344.0), "kind": "scrap"}],
		[{"pos": Vector2(408.0, 566.0), "kind": "medkit"}, {"pos": Vector2(690.0, 212.0), "kind": "scrap"}],
		[{"pos": Vector2(1028.0, 424.0), "kind": "medkit"}, {"pos": Vector2(468.0, 566.0), "kind": "scrap"}],
		[{"pos": Vector2(764.0, 320.0), "kind": "medkit"}, {"pos": Vector2(438.0, 574.0), "kind": "scrap"}, {"pos": Vector2(846.0, 286.0), "kind": "scrap"}],
	]
	pickups = []
	for pickup in pickup_sets[level_index]:
		var copy: Dictionary = pickup.duplicate()
		copy["taken"] = false
		pickups.append(copy)

func _spawn_initial_wave() -> void:
	var points: Array[Vector2]
	var types: Array[String]
	match level_index:
		1:
			# The opening wave stays on the spawn side of the sealed thermal gate.
			# The right-hand rooms become reachable only after power is restored.
			points = [Vector2(116.0, 520.0), Vector2(420.0, 92.0), Vector2(468.0, 566.0), Vector2(430.0, 360.0)]
			types = [EnemyClass.TYPE_DRONE, EnemyClass.TYPE_DRONE, EnemyClass.TYPE_DRONE, EnemyClass.TYPE_CHARGER]
		2:
			# Core Access begins in the right-hand reactor gallery; keep its first
			# wave reachable until the central gate is opened.
			points = [Vector2(1020.0, 522.0), Vector2(920.0, 180.0), Vector2(1010.0, 300.0), Vector2(1040.0, 420.0), Vector2(1010.0, 620.0)]
			types = [EnemyClass.TYPE_DRONE, EnemyClass.TYPE_DRONE, EnemyClass.TYPE_CHARGER, EnemyClass.TYPE_DRONE, EnemyClass.TYPE_CHARGER]
		3:
			points = [Vector2(1000.0, 124.0), Vector2(862.0, 218.0), Vector2(768.0, 578.0), Vector2(472.0, 590.0), Vector2(430.0, 146.0), Vector2(560.0, 386.0)]
			types = [EnemyClass.TYPE_DRONE, EnemyClass.TYPE_CHARGER, EnemyClass.TYPE_DRONE, EnemyClass.TYPE_CHARGER, EnemyClass.TYPE_DRONE, EnemyClass.TYPE_CHARGER]
		_:
			points = [Vector2(468.0, 124.0), Vector2(544.0, 190.0), Vector2(584.0, 108.0)]
			types = [EnemyClass.TYPE_DRONE, EnemyClass.TYPE_DRONE, EnemyClass.TYPE_DRONE]
	for index in points.size():
		var enemy = EnemyClass.create_charger(points[index], next_enemy_id) if types[index] == EnemyClass.TYPE_CHARGER else EnemyClass.create_drone(points[index], next_enemy_id)
		next_enemy_id += 1
		enemies.append(enemy)
		initial_enemy_ids.append(enemy.id)

func _spawn_lockdown() -> void:
	var drone_points: Array[Vector2]
	var charger_points: Array[Vector2]
	match level_index:
		1:
			drone_points = [Vector2(356.0, 330.0), Vector2(612.0, 174.0), Vector2(910.0, 284.0), Vector2(1028.0, 540.0)]
			charger_points = [Vector2(664.0, 552.0), Vector2(896.0, 424.0)]
		2:
			drone_points = [Vector2(846.0, 170.0), Vector2(1040.0, 260.0), Vector2(1010.0, 480.0), Vector2(846.0, 564.0), Vector2(468.0, 382.0)]
			charger_points = [Vector2(560.0, 178.0), Vector2(670.0, 520.0), Vector2(938.0, 384.0)]
		3:
			drone_points = [Vector2(780.0, 140.0), Vector2(1040.0, 260.0), Vector2(1010.0, 480.0), Vector2(670.0, 560.0), Vector2(388.0, 480.0)]
			charger_points = [Vector2(520.0, 170.0), Vector2(840.0, 520.0), Vector2(1060.0, 520.0)]
		_:
			drone_points = [Vector2(844.0, 392.0), Vector2(1030.0, 402.0), Vector2(1080.0, 500.0)]
			charger_points = [Vector2(886.0, 516.0), Vector2(1010.0, 620.0)]
	for point in drone_points:
		var drone = EnemyClass.create_drone(point, next_enemy_id)
		next_enemy_id += 1
		enemies.append(drone)
		lockdown_enemy_ids.append(drone.id)
	for point in charger_points:
		var charger = EnemyClass.create_charger(point, next_enemy_id)
		next_enemy_id += 1
		enemies.append(charger)
		lockdown_enemy_ids.append(charger.id)
	_set_music_track(level_index + 3)
	_play_sfx(92.0, 0.45, 0.2, true)
	_add_effect(current_power_switch, Color(1.0, 0.32, 0.16), "alarm", 1.2)
	_trigger_shake(7.0, 0.42)

func _process(delta: float) -> void:
	if not player_spawned:
		return
	visual_clock += delta
	_update_feedback(delta)
	if is_instance_valid(audio_controller):
		audio_controller.ensure_music_playing()
	if mode == GameMode.PLAYING:
		_tick_gameplay(delta)
		_update_camera(delta)
		queue_redraw()
	else:
		# Menus and pause screens still get a living background, but do not need
		# a full 60 Hz world redraw while no simulation is running.
		passive_redraw_tick -= delta
		if passive_redraw_tick <= 0.0:
			passive_redraw_tick = 0.05
			queue_redraw()

func _update_feedback(delta: float) -> void:
	screen_shake_time = maxf(screen_shake_time - delta, 0.0)
	screen_flash_time = maxf(screen_flash_time - delta, 0.0)
	if screen_shake_time <= 0.0:
		screen_shake_strength = move_toward(screen_shake_strength, 0.0, delta * 42.0)
	else:
		screen_shake_strength = maxf(screen_shake_strength, 0.0)
	if screen_shake_strength > 0.01:
		var clock := Time.get_ticks_msec() * 0.001
		screen_shake_offset = Vector2(sin(clock * 47.0), cos(clock * 59.0)) * screen_shake_strength
	else:
		screen_shake_offset = Vector2.ZERO

func _trigger_shake(amount: float, duration: float = 0.18) -> void:
	screen_shake_strength = maxf(screen_shake_strength, amount)
	screen_shake_time = maxf(screen_shake_time, duration)

func _flash_screen(color: Color, duration: float = 0.12) -> void:
	screen_flash_color = color
	screen_flash_time = maxf(screen_flash_time, duration)

func _activate_overdrive() -> void:
	if overdrive_charge < 100.0 or overdrive_time > 0.0:
		return
	overdrive_charge = 0.0
	overdrive_time = 4.5
	status_text = "OVERDRIVE ONLINE • WEAPON OUTPUT BOOSTED"
	ui.set_status(status_text, Color(1.0, 0.72, 0.28))
	_play_sfx(520.0, 0.30, 0.18)
	_add_effect(player.position, Color(1.0, 0.72, 0.28), "overdrive", 0.8)
	_trigger_shake(6.0, 0.28)
	_flash_screen(Color(1.0, 0.56, 0.16, 0.14), 0.20)

func _tick_gameplay(delta: float) -> void:
	run_time += delta
	if overdrive_time > 0.0:
		overdrive_time = maxf(overdrive_time - delta, 0.0)
		if overdrive_time <= 0.0:
			status_text = "OVERDRIVE COOLDOWN"
			ui.set_status(status_text, Color(0.62, 0.70, 0.70))
	if Input.is_action_just_pressed("overdrive"):
		_activate_overdrive()
	var mouse_world := screen_to_world(get_viewport().get_mouse_position())
	var move_input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var player_events: Dictionary = player.tick(delta, move_input, mouse_world, Input.is_action_pressed("fire"), Input.is_action_just_pressed("dash"), Callable(self, "_resolve_player_motion"))
	if bool(player_events.get("fire", false)):
		_fire_player_weapon(player_events.get("fire_origin", player.position), player_events.get("fire_direction", Vector2.RIGHT))
		_play_sfx(760.0, 0.055, 0.15)
		_trigger_shake(1.6, 0.06)
	if bool(player_events.get("dash", false)):
		_add_effect(player.position, Color(0.32, 0.84, 1.0), "dash", 0.24)
		_play_sfx(180.0, 0.12, 0.11)
		_trigger_shake(4.0, 0.16)

	if player.velocity.length() > 45.0:
		footstep_tick -= delta
		if footstep_tick <= 0.0:
			_play_sfx(110.0 + fmod(player.position.x + player.position.y, 38.0), 0.045, 0.035)
			footstep_tick = 0.23
	else:
		footstep_tick = 0.0

	for enemy in enemies:
		if not enemy.is_alive():
			enemy.tick(delta, player.position, player.velocity, Callable(self, "_resolve_enemy_motion").bind(enemy))
			continue
		var enemy_events: Dictionary = enemy.tick(delta, player.position, player.velocity, Callable(self, "_resolve_enemy_motion").bind(enemy))
		if bool(enemy_events.get("shoot", false)):
			_spawn_projectile(enemy_events.get("projectile_origin", enemy.position), enemy_events.get("projectile_direction", Vector2.LEFT), false, 12.0, 260.0, Color(1.0, 0.48, 0.22))
			_play_sfx(280.0, 0.09, 0.1)
		if bool(enemy_events.get("charge_started", false)):
			_add_effect(enemy.position, Color(1.0, 0.26, 0.12), "telegraph", 0.85)
			_play_sfx(118.0, 0.22, 0.15)
			_trigger_shake(3.0, 0.18)
		if bool(enemy_events.get("impact", false)):
			if not debug_invulnerable:
				player.take_damage(28.0, enemy.position)
			_add_effect(player.position, Color(1.0, 0.24, 0.12), "damage", 0.38)
			_play_sfx(96.0, 0.18, 0.14)
			_trigger_shake(9.0, 0.32)
			_flash_screen(Color(1.0, 0.18, 0.12, 0.18), 0.16)
	for enemy_index in range(enemies.size() - 1, -1, -1):
		var enemy = enemies[enemy_index]
		if not enemy.is_alive() and enemy.death_time <= 0.0:
			enemies.remove_at(enemy_index)

	_update_projectiles(delta)
	_update_effects(delta)
	var health_before_hazard: float = player.health
	_update_hazard(delta)
	if player.health < health_before_hazard:
		_trigger_shake(2.5, 0.12)
		_flash_screen(Color(1.0, 0.42, 0.12, 0.10), 0.12)
	if player.is_dead():
		mode = GameMode.DEAD
		ui.show_death()
		_play_sfx(74.0, 0.42, 0.18)
		_trigger_shake(12.0, 0.55)
		_flash_screen(Color(0.9, 0.12, 0.10, 0.24), 0.35)
		return
	_update_progression()
	_handle_interaction()
	ui.update_hud(player.get_health_ratio(), objective, prompt, scrap_count, lockdown_started and not lockdown_cleared, "SECTOR %02d  //  %s" % [level_index + 7, level_name], run_time, _objective_progress(), _objective_step_label(), overdrive_charge / 100.0, overdrive_time)

func _update_progression() -> void:
	if not first_wave_cleared:
		var initial_alive := false
		for enemy in enemies:
			if enemy.is_alive() and enemy.id in initial_enemy_ids:
				initial_alive = true
			if (not enemy.is_alive()) and enemy.id in initial_enemy_ids:
				# Dead enemies are retained briefly for their death feedback.
				pass
		if not initial_alive:
			first_wave_cleared = true
			objective = "ACTIVATE POWER SWITCH"
			status_text = "SECURITY WAVE CLEARED"
			ui.set_status(status_text, Color(0.4, 0.95, 0.75))
			_play_sfx(640.0, 0.16, 0.12)
			_trigger_shake(3.0, 0.18)
	if first_wave_cleared and not power_restored:
		objective = "ACTIVATE POWER SWITCH"
	if power_restored and not lockdown_cleared:
		objective = "SURVIVE SECURITY LOCKDOWN"
		var lockdown_alive := false
		for enemy in enemies:
			if enemy.is_alive() and enemy.id in lockdown_enemy_ids:
				lockdown_alive = true
		if lockdown_started and not lockdown_alive:
			lockdown_cleared = true
			elevator_ready = true
			objective = "REACH EXTRACTION ELEVATOR"
			status_text = "LOCKDOWN LIFTED • EXTRACTION ONLINE"
			ui.set_status(status_text, Color(0.45, 0.9, 1.0))
			_add_effect(current_extraction, Color(0.3, 0.95, 0.82), "victory_beacon", 1.2)
			_play_sfx(520.0, 0.35, 0.17)
			_set_music_track(level_index)
			_trigger_shake(5.0, 0.28)

func _objective_progress() -> float:
	if not first_wave_cleared:
		return 0.0
	if not power_restored:
		return 0.34
	if not lockdown_cleared:
		return 0.68
	return 1.0

func _objective_step_label() -> String:
	if not first_wave_cleared:
		return "STEP 01 / 04"
	if not power_restored:
		return "STEP 02 / 04"
	if not lockdown_cleared:
		return "STEP 03 / 04"
	return "STEP 04 / 04"

func _handle_interaction() -> void:
	prompt = ""
	var interact_pressed := Input.is_action_just_pressed("interact")
	if first_wave_cleared and not power_restored:
		var switch_distance: float = player.position.distance_to(current_power_switch)
		if switch_distance < 58.0:
			prompt = "[E] RESTORE POWER"
			if interact_pressed:
				power_restored = true
				lockdown_started = true
				objective = "SURVIVE SECURITY LOCKDOWN"
				_spawn_lockdown()
				_add_effect(current_power_switch, Color(0.98, 0.72, 0.25), "switch", 0.55)
				_play_sfx(420.0, 0.28, 0.16)
				_trigger_shake(5.0, 0.24)
		else:
			prompt = ""
	if elevator_ready:
		var elevator_distance: float = player.position.distance_to(current_extraction)
		if elevator_distance < 72.0:
			prompt = "[E] CALL EXTRACTION ELEVATOR"
			if interact_pressed:
				_complete_run()
	for pickup in pickups:
		if bool(pickup.get("taken", false)):
			continue
		if player.position.distance_to(pickup.pos) < 42.0:
			prompt = "[E] COLLECT " + ("MED GEL" if pickup.kind == "medkit" else "SALVAGE")
			if interact_pressed:
				pickup.taken = true
				scrap_count += 1
				overdrive_charge = minf(overdrive_charge + (45.0 if pickup.kind == "medkit" else 55.0), 100.0)
				if pickup.kind == "medkit":
					player.heal(22.0)
					status_text = "MED GEL APPLIED"
				else:
					status_text = "SALVAGE RECOVERED"
				if overdrive_charge >= 100.0:
					status_text = "SALVAGE FULL • OVERDRIVE READY [Q]"
				ui.set_status(status_text, Color(0.92, 0.76, 0.34))
				_add_effect(pickup.pos, Color(0.92, 0.76, 0.34), "pickup", 0.42)
				_play_sfx(860.0, 0.11, 0.1)
				_trigger_shake(2.0, 0.12)

func _complete_run() -> void:
	mode = GameMode.VICTORY
	if level_index < CAMPAIGN_LENGTH - 1:
		campaign_complete = false
		ui.show_sector_clear(level_index + 1, LEVEL_NAMES[level_index + 1], run_time)
		_set_music_track(level_index)
		_play_sfx(760.0, 0.14, 0.13)
	else:
		campaign_complete = true
		var best := 0.0
		if has_node("/root/SaveData"):
			if not assisted_run:
				get_node("/root/SaveData").record_best_time(run_time)
			best = get_node("/root/SaveData").get_best_time()
		ui.show_victory(run_time, best)
		_set_music_track(0)
		_play_sfx(880.0, 0.16, 0.13)
	_add_effect(current_extraction, Color(0.3, 0.95, 0.82), "victory_beacon", 2.0)
	_trigger_shake(8.0, 0.45)

func _update_hazard(delta: float) -> void:
	if current_hazard_zone.has_point(player.position):
		hazard_tick -= delta
		if hazard_tick <= 0.0:
			hazard_tick = 0.62
			if not debug_invulnerable:
				player.take_damage(7.0, player.position + Vector2(0.0, -1.0))
			_add_effect(player.position, Color(0.98, 0.46, 0.18), "spark", 0.22)
	else:
		hazard_tick = 0.0

func _fire_player_weapon(origin: Vector2, direction: Vector2) -> void:
	if _segment_hits_blocker(player.position, origin, 2.0):
		return
	var damage := 24.0 if overdrive_time <= 0.0 else 44.0
	var speed := 920.0 if overdrive_time <= 0.0 else 1120.0
	var shot_color := Color(0.96, 0.86, 0.48) if overdrive_time <= 0.0 else Color(1.0, 0.48, 0.20)
	_spawn_projectile(origin, direction, true, damage, speed, shot_color)
	_add_effect(origin, Color(1.0, 0.82, 0.35), "muzzle", 0.12)

func _spawn_projectile(origin: Vector2, direction: Vector2, from_player: bool, damage: float, speed: float, color: Color) -> void:
	projectiles.append({
		"pos": origin,
		"dir": direction.normalized(),
		"from_player": from_player,
		"damage": damage,
		"speed": speed,
		"color": color,
		"life": 2.0,
	})

func _update_projectiles(delta: float) -> void:
	for index in range(projectiles.size() - 1, -1, -1):
		var shot: Dictionary = projectiles[index]
		var previous_position: Vector2 = shot.pos
		var travel_time := minf(delta, maxf(float(shot.life), 0.0))
		var next_position: Vector2 = previous_position + shot.dir * float(shot.speed) * travel_time
		shot.life = maxf(float(shot.life) - delta, 0.0)
		var wall_fraction := _segment_first_blocker_fraction(previous_position, next_position, 2.0)
		var target_fraction := -1.0
		var hit_enemy = null
		if bool(shot.from_player):
			for enemy in enemies:
				if not enemy.is_alive():
					continue
				var enemy_fraction := _segment_circle_hit_fraction(previous_position, next_position, enemy.position, enemy.radius + 8.0)
				if enemy_fraction >= 0.0 and (target_fraction < 0.0 or enemy_fraction < target_fraction):
					target_fraction = enemy_fraction
					hit_enemy = enemy
		else:
			target_fraction = _segment_circle_hit_fraction(previous_position, next_position, player.position, 17.0)

		var hit_before_wall := target_fraction >= 0.0 and (wall_fraction < 0.0 or target_fraction < wall_fraction)
		var remove_shot: bool = shot.life <= 0.0 or wall_fraction >= 0.0 or not Rect2(30.0, 30.0, WORLD_SIZE.x - 60.0, WORLD_SIZE.y - 60.0).has_point(next_position)
		if hit_before_wall:
			var hit_position: Vector2 = previous_position.lerp(next_position, target_fraction)
			shot.pos = hit_position
			if bool(shot.from_player) and hit_enemy != null:
				var was_alive: bool = hit_enemy.is_alive()
				hit_enemy.take_damage(float(shot.damage), shot.dir)
				_add_effect(hit_position, Color(1.0, 0.58, 0.26), "impact", 0.28)
				if was_alive and not hit_enemy.is_alive():
					_add_effect(hit_enemy.position, Color(1.0, 0.35, 0.18), "death", 0.55)
					_play_sfx(120.0, 0.12, 0.11)
			else:
				if not debug_invulnerable:
					player.take_damage(float(shot.damage), hit_position)
				_add_effect(player.position, Color(1.0, 0.3, 0.2), "damage", 0.32)
				_play_sfx(170.0, 0.12, 0.12)
			remove_shot = true
		else:
			shot.pos = next_position
		if remove_shot:
			projectiles.remove_at(index)

func _update_effects(delta: float) -> void:
	for index in range(effects.size() - 1, -1, -1):
		effects[index].time = float(effects[index].time) - delta
		if effects[index].time <= 0.0:
			effects.remove_at(index)

func _add_effect(pos: Vector2, color: Color, kind: String, duration: float) -> void:
	effects.append({"pos": pos, "color": color, "kind": kind, "time": duration, "max": duration})

func _resolve_player_motion(target: Vector2) -> Vector2:
	return _resolve_motion(player.position, target, 14.0)

func _resolve_enemy_motion(target: Vector2, enemy) -> Vector2:
	return _resolve_motion(enemy.position, target, float(enemy.radius))

func _resolve_motion(start: Vector2, target: Vector2, radius: float) -> Vector2:
	# Resolve each axis as a swept segment. This prevents a dash or fast charger
	# from tunneling through a thin wall while retaining smooth wall sliding.
	var after_horizontal := Vector2(_resolve_horizontal(start, target.x, radius), start.y)
	var after_vertical := Vector2(after_horizontal.x, _resolve_vertical(after_horizontal, target.y, radius))
	return after_vertical

func _resolve_horizontal(start: Vector2, target_x: float, radius: float) -> float:
	var resolved_x := target_x
	var direction := signf(target_x - start.x)
	if direction != 0.0:
		for raw_rect in _collision_blockers():
			var expanded: Rect2 = raw_rect.grow(radius)
			if start.y < expanded.position.y or start.y > expanded.end.y:
				continue
			if direction > 0.0 and start.x <= expanded.position.x and target_x > expanded.position.x:
				resolved_x = minf(resolved_x, expanded.position.x - 0.01)
			elif direction < 0.0 and start.x >= expanded.end.x and target_x < expanded.end.x:
				resolved_x = maxf(resolved_x, expanded.end.x + 0.01)
	return clampf(resolved_x, 30.0 + radius, WORLD_SIZE.x - 30.0 - radius)

func _resolve_vertical(start: Vector2, target_y: float, radius: float) -> float:
	var resolved_y := target_y
	var direction := signf(target_y - start.y)
	if direction != 0.0:
		for raw_rect in _collision_blockers():
			var expanded: Rect2 = raw_rect.grow(radius)
			if start.x < expanded.position.x or start.x > expanded.end.x:
				continue
			if direction > 0.0 and start.y <= expanded.position.y and target_y > expanded.position.y:
				resolved_y = minf(resolved_y, expanded.position.y - 0.01)
			elif direction < 0.0 and start.y >= expanded.end.y and target_y < expanded.end.y:
				resolved_y = maxf(resolved_y, expanded.end.y + 0.01)
	return clampf(resolved_y, 30.0 + radius, WORLD_SIZE.y - 30.0 - radius)

func _collision_blockers() -> Array:
	var blockers: Array = solid_rects.duplicate()
	if not power_restored:
		blockers.append(current_power_gate)
	return blockers

func _segment_hits_blocker(start: Vector2, finish: Vector2, radius: float) -> bool:
	return _segment_first_blocker_fraction(start, finish, radius) >= 0.0

func _segment_first_blocker_fraction(start: Vector2, finish: Vector2, radius: float) -> float:
	if not _position_is_clear(start, radius):
		return 0.0
	var distance := start.distance_to(finish)
	var steps := maxi(1, ceili(distance / 4.0))
	for step in range(1, steps + 1):
		var fraction := float(step) / float(steps)
		var sample := start.lerp(finish, fraction)
		if not _position_is_clear(sample, radius):
			return fraction
	return -1.0

func _segment_circle_hit_fraction(start: Vector2, finish: Vector2, center: Vector2, radius: float) -> float:
	var segment := finish - start
	var segment_length_squared := segment.length_squared()
	var offset := start - center
	var start_distance_squared := offset.length_squared()
	if start_distance_squared <= radius * radius:
		return 0.0
	if segment_length_squared <= 0.0001:
		return -1.0
	var b := 2.0 * offset.dot(segment)
	var c := start_distance_squared - radius * radius
	var discriminant := b * b - 4.0 * segment_length_squared * c
	if discriminant < 0.0:
		return -1.0
	var fraction := (-b - sqrt(discriminant)) / (2.0 * segment_length_squared)
	return fraction if fraction >= 0.0 and fraction <= 1.0 else -1.0

func _position_is_clear(target: Vector2, radius: float = 2.0) -> bool:
	if target.x < 30.0 + radius or target.y < 30.0 + radius or target.x > WORLD_SIZE.x - 30.0 - radius or target.y > WORLD_SIZE.y - 30.0 - radius:
		return false
	for rect in solid_rects:
		if rect.grow(radius).has_point(target):
			return false
	if not power_restored and current_power_gate.grow(radius).has_point(target):
		return false
	return true

func _update_camera(delta: float) -> void:
	if not player_spawned:
		return
	var mouse_world := screen_to_world(get_viewport().get_mouse_position())
	var look_vector: Vector2 = (mouse_world - player.position).limit_length(120.0) * 0.14
	camera_target = player.position + look_vector
	camera_target.x = clampf(camera_target.x, 220.0, WORLD_SIZE.x - 220.0)
	camera_target.y = clampf(camera_target.y, 150.0, WORLD_SIZE.y - 150.0)
	camera_center = camera_center.lerp(camera_target, 1.0 - exp(-delta * 8.0))

func world_to_screen(world: Vector2) -> Vector2:
	var viewport := get_viewport_rect().size
	var local := world - camera_center
	return viewport * 0.5 + Vector2((local.x - local.y) * ISO_X, (local.x + local.y) * ISO_Y) + screen_shake_offset

func _project_world_at_origin(world: Vector2) -> Vector2:
	return Vector2((world.x - world.y) * ISO_X, (world.x + world.y) * ISO_Y)

func screen_to_world(screen: Vector2) -> Vector2:
	var viewport := get_viewport_rect().size
	var delta := screen - viewport * 0.5 - screen_shake_offset
	var a := delta.x / ISO_X
	var b := delta.y / ISO_Y
	return camera_center + Vector2((a + b) * 0.5, (b - a) * 0.5)

func _draw() -> void:
	var viewport := get_viewport_rect().size
	_draw_background(viewport)
	_draw_floor()
	_draw_atmosphere(viewport)
	_draw_environment()
	_draw_objects()
	_draw_entities()
	_draw_projectiles()
	_draw_effects()
	_draw_crosshair(viewport)
	# A quiet scanline treatment gives the flat procedural art a cohesive screen.
	Visuals.draw_scanlines(self, Rect2(Vector2.ZERO, viewport), 0.025)
	if screen_flash_time > 0.0:
		var flash := screen_flash_color
		flash.a *= clampf(screen_flash_time / 0.35, 0.0, 1.0)
		draw_rect(Rect2(Vector2.ZERO, viewport), flash)

func _draw_background(viewport: Vector2) -> void:
	# A stepped gradient gives the scene a deeper, more cinematic backdrop while
	# keeping the renderer on simple batched rectangles.
	var base: Color = [Color("071018"), Color("071117"), Color("0c0b17"), Color("100b12")][level_index]
	draw_rect(Rect2(Vector2.ZERO, viewport), base)
	for band in range(8):
		var ratio := float(band) / 7.0
		var band_color: Color = base.lerp(level_accent.darkened(0.82), ratio * 0.16)
		var band_rect := Rect2(0.0, viewport.y * ratio, viewport.x, viewport.y / 7.0 + 1.0)
		draw_rect(band_rect, band_color)
	# A low horizontal glow anchors the playable space beneath the HUD.
	var horizon := Color(level_accent, 0.035 + sin(visual_clock * 0.7) * 0.008)
	draw_rect(Rect2(0.0, viewport.y * 0.60, viewport.x, viewport.y * 0.40), horizon)

func _draw_atmosphere(viewport: Vector2) -> void:
	# Focused hazard bloom and practical light cones add depth without requiring
	# imported textures or a full scene-wide post-processing pass.
	var hazard_center := world_to_screen(current_hazard_zone.get_center()) + Vector2(0.0, -8.0)
	var hazard_color := level_accent
	hazard_color.a = 0.07 + sin(visual_clock * 2.2) * 0.012
	Visuals.draw_glow(self, hazard_center, 170.0, hazard_color, 3)
	var dust_color := Color(level_accent, 0.14)
	for index in range(ATMOSPHERE_MOTES.size()):
		var anchor: Vector2 = ATMOSPHERE_MOTES[index]
		var drift := Vector2(
			sin(visual_clock * (0.32 + float(index % 3) * 0.08) + anchor.x * 0.01) * 9.0,
			cos(visual_clock * (0.26 + float(index % 4) * 0.06) + anchor.y * 0.012) * 6.0
		)
		var mote_screen := world_to_screen(anchor + drift)
		var mote_alpha := 0.08 + (sin(visual_clock * 1.8 + float(index)) + 1.0) * 0.035
		var mote := Color(dust_color.r, dust_color.g, dust_color.b, mote_alpha)
		draw_circle(mote_screen, 1.2 + float(index % 2) * 0.7, mote)
	# Edge falloff keeps attention on the center of the tactical space.
	var vignette := Color(0.0, 0.015, 0.022, 0.16)
	draw_rect(Rect2(0.0, 0.0, viewport.x, 34.0), vignette)
	draw_rect(Rect2(0.0, viewport.y - 42.0, viewport.x, 42.0), Color(vignette, 0.22))
	draw_rect(Rect2(0.0, 0.0, 28.0, viewport.y), Color(vignette, 0.18))
	draw_rect(Rect2(viewport.x - 28.0, 0.0, 28.0, viewport.y), Color(vignette, 0.18))

func _draw_crosshair(viewport: Vector2) -> void:
	if mode != GameMode.PLAYING:
		return
	var cursor := get_viewport().get_mouse_position()
	if cursor.x < 0.0 or cursor.y < 0.0 or cursor.x > viewport.x or cursor.y > viewport.y:
		return
	var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.008) * 0.12
	var cross_color := Color(level_accent, 0.78)
	draw_arc(cursor, 8.0 * pulse, 0.0, TAU, 24, cross_color, 1.5)
	draw_line(cursor + Vector2(-14.0, 0.0), cursor + Vector2(-5.0, 0.0), cross_color, 1.5)
	draw_line(cursor + Vector2(5.0, 0.0), cursor + Vector2(14.0, 0.0), cross_color, 1.5)
	draw_line(cursor + Vector2(0.0, -14.0), cursor + Vector2(0.0, -5.0), cross_color, 1.5)
	draw_line(cursor + Vector2(0.0, 5.0), cursor + Vector2(0.0, 14.0), cross_color, 1.5)

func _draw_floor() -> void:
	if floor_mesh == null:
		_build_floor_cache()
	var viewport := get_viewport_rect().size
	var projection_offset := viewport * 0.5 - _project_world_at_origin(camera_center) + screen_shake_offset
	draw_set_transform(projection_offset, 0.0, Vector2.ONE)
	draw_mesh(floor_mesh, null)
	draw_multiline(floor_grid_points, Color(level_accent, 0.12), 1.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_floor_markings()

func _draw_floor_markings() -> void:
	# Painted guidance strips and warning chevrons orient the player without arrows.
	var strips: Array[Rect2]
	match level_index:
		1:
			strips = [Rect2(92.0, 524.0, 190.0, 12.0), Rect2(338.0, 248.0, 220.0, 12.0), Rect2(842.0, 292.0, 250.0, 12.0)]
		2:
			strips = [Rect2(412.0, 116.0, 250.0, 12.0), Rect2(404.0, 494.0, 260.0, 12.0), Rect2(800.0, 188.0, 220.0, 12.0)]
		3:
			strips = [Rect2(354.0, 124.0, 230.0, 12.0), Rect2(344.0, 548.0, 260.0, 12.0), Rect2(704.0, 274.0, 228.0, 12.0)]
		_:
			strips = [Rect2(350.0, 182.0, 260.0, 14.0), Rect2(782.0, 292.0, 220.0, 14.0), Rect2(790.0, 544.0, 230.0, 12.0)]
	for strip in strips:
		var points := PackedVector2Array([
			world_to_screen(strip.position),
			world_to_screen(Vector2(strip.end.x, strip.position.y)),
			world_to_screen(strip.end),
			world_to_screen(Vector2(strip.position.x, strip.end.y)),
		])
		var strip_color := level_accent
		strip_color.a = 0.27 + sin(visual_clock * 2.0 + strip.position.x * 0.01) * 0.06
		draw_colored_polygon(points, strip_color)
		draw_polyline(PackedVector2Array([points[0], points[1], points[2], points[3], points[0]]), Color(level_accent, 0.42), 1.0, true)
	for i in range(5):
		var p := Vector2(595.0 + i * 27.0, 360.0) if level_index == 0 else Vector2(470.0 + i * 27.0, 350.0 + level_index * 12.0)
		var points := PackedVector2Array([world_to_screen(p), world_to_screen(p + Vector2(12.0, 18.0)), world_to_screen(p + Vector2(24.0, 0.0))])
		var chevron_color := Color(0.92, 0.36, 0.18, 0.6)
		if level_index == 2:
			chevron_color = Color(0.86, 0.34, 0.78, 0.62)
		elif level_index == 3:
			chevron_color = Color(0.92, 0.30, 0.22, 0.66)
		draw_colored_polygon(points, chevron_color)

func _draw_environment() -> void:
	# Tall exterior walls.
	_draw_block(Rect2(0.0, 0.0, WORLD_SIZE.x, 30.0), Color("26353b"), 18.0)
	_draw_block(Rect2(0.0, WORLD_SIZE.y - 30.0, WORLD_SIZE.x, 30.0), Color("26353b"), 18.0)
	_draw_block(Rect2(0.0, 0.0, 30.0, WORLD_SIZE.y), Color("26353b"), 18.0)
	_draw_block(Rect2(WORLD_SIZE.x - 30.0, 0.0, 30.0, WORLD_SIZE.y), Color("26353b"), 18.0)
	# Room dividers and machinery are drawn from the active collision layout so
	# each sector has a genuinely different silhouette.
	var wall_color: Color = [Color("33434a"), Color("2e4d50"), Color("49344c"), Color("55363a")][level_index]
	var machine_color: Color = [Color("48575a"), Color("3e6262"), Color("654b68"), Color("70464a")][level_index]
	for rect in solid_rects:
		if rect.size.x >= WORLD_SIZE.x - 60.0 or rect.size.y >= WORLD_SIZE.y - 60.0:
			continue
		var color: Color = wall_color if rect.size.x <= 26.0 or rect.size.y <= 26.0 else machine_color
		var height := 18.0 if color == wall_color else 24.0
		_draw_block(rect, color, height)
	# Warm machinery points and cool practical lamps.
	var lamp_sets: Array = [
		[Vector2(102.0, 84.0), Vector2(410.0, 166.0), Vector2(660.0, 272.0), Vector2(850.0, 112.0), Vector2(980.0, 478.0)],
		[Vector2(120.0, 470.0), Vector2(330.0, 120.0), Vector2(610.0, 240.0), Vector2(880.0, 300.0), Vector2(1040.0, 590.0)],
		[Vector2(210.0, 112.0), Vector2(460.0, 180.0), Vector2(620.0, 500.0), Vector2(880.0, 190.0), Vector2(1080.0, 500.0)],
		[Vector2(120.0, 112.0), Vector2(438.0, 126.0), Vector2(690.0, 270.0), Vector2(860.0, 468.0), Vector2(1070.0, 590.0)],
	]
	for lamp_value in lamp_sets[level_index]:
		var lamp: Vector2 = lamp_value
		var lamp_screen := world_to_screen(lamp)
		var glow := level_accent
		glow.a = 0.055 + sin(visual_clock * 2.4 + lamp.x) * 0.012
		var beam := PackedVector2Array([
			lamp_screen + Vector2(-13.0, -10.0), lamp_screen + Vector2(13.0, -10.0),
			lamp_screen + Vector2(60.0, 92.0), lamp_screen + Vector2(-60.0, 92.0),
		])
		draw_colored_polygon(beam, Color(level_accent, 0.018 + glow.a * 0.20))
		draw_circle(lamp_screen + Vector2(0.0, -12.0), 18.0, glow)
		draw_circle(lamp_screen + Vector2(0.0, -12.0), 4.0, level_accent)
		draw_circle(lamp_screen + Vector2(0.0, -12.0), 1.4, Color.WHITE)
	# Power door frame and animated panel.
	var door_color := Color("5e8978") if power_restored else Color("9a4033")
	var gate := current_power_gate
	if power_restored:
		# Leave the opening visually readable once the sliding door retracts.
		_draw_block(Rect2(gate.position.x - 6.0, gate.position.y - 8.0, gate.size.x + 12.0, 18.0), door_color, 27.0)
		_draw_block(Rect2(gate.position.x - 6.0, gate.end.y - 10.0, gate.size.x + 12.0, 18.0), door_color, 27.0)
		var door_points := PackedVector2Array([
			world_to_screen(gate.position), world_to_screen(Vector2(gate.end.x, gate.position.y)),
			world_to_screen(gate.end), world_to_screen(Vector2(gate.position.x, gate.end.y)),
		])
		var open_color := Color(0.16, 0.32, 0.3, 0.5)
		draw_colored_polygon(door_points, open_color)
	else:
		_draw_block(gate.grow(6.0), door_color, 27.0)
		var seam := world_to_screen(gate.position + Vector2(gate.size.x * 0.5, 12.0))
		draw_line(seam, seam + Vector2(0.0, minf(gate.size.y - 24.0, 88.0)), Color(0.92, 0.26, 0.18, 0.85), 3.0)
	# Hazard plates.
	var hazard_points := PackedVector2Array([
		world_to_screen(current_hazard_zone.position), world_to_screen(Vector2(current_hazard_zone.end.x, current_hazard_zone.position.y)),
		world_to_screen(current_hazard_zone.end), world_to_screen(Vector2(current_hazard_zone.position.x, current_hazard_zone.end.y)),
	])
	var hazard_line := level_accent
	hazard_line.a = 0.68
	draw_polyline(PackedVector2Array([hazard_points[0], hazard_points[1], hazard_points[2], hazard_points[3], hazard_points[0]]), hazard_line, 2.0)
	draw_string(ThemeDB.fallback_font, world_to_screen(Vector2(54.0, 52.0)) + Vector2(0.0, -18.0), level_name, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, Color(0.72, 0.82, 0.8, 0.58))

func _draw_block(rect: Rect2, color: Color, height: float) -> void:
	var top := PackedVector2Array([
		world_to_screen(rect.position),
		world_to_screen(Vector2(rect.end.x, rect.position.y)),
		world_to_screen(rect.end),
		world_to_screen(Vector2(rect.position.x, rect.end.y)),
	])
	var down := Vector2(0.0, height)
	var side_a := color.darkened(0.35)
	var side_b := color.darkened(0.18)
	draw_colored_polygon(PackedVector2Array([top[3], top[2], top[2] + down, top[3] + down]), side_a)
	draw_colored_polygon(PackedVector2Array([top[2], top[1], top[1] + down, top[2] + down]), side_b)
	draw_colored_polygon(top, color)
	draw_polyline(PackedVector2Array([top[0], top[1], top[2], top[3], top[0]]), Color(0.72, 0.82, 0.78, 0.32), 1.0)
	# Small inset seams and corner lights make the authored geometry read as
	# machinery instead of untextured collision rectangles.
	if rect.size.x > 36.0 or rect.size.y > 36.0:
		var detail_center := world_to_screen(rect.position + rect.size * 0.5) - Vector2(0.0, height * 0.18)
		var detail_color := Color(level_accent, 0.22)
		draw_line(detail_center + Vector2(-12.0, 0.0), detail_center + Vector2(12.0, 0.0), detail_color, 1.0)
		draw_line(detail_center + Vector2(-7.0, 4.0), detail_center + Vector2(7.0, 4.0), Color(detail_color, 0.12), 1.0)
		draw_circle(detail_center + Vector2(-16.0, -2.0), 1.8, Color(level_accent, 0.62))
		draw_circle(detail_center + Vector2(16.0, 2.0), 1.8, Color(level_accent, 0.34))

func _draw_objects() -> void:
	var clock := Time.get_ticks_msec() * 0.001
	var switch_screen := world_to_screen(current_power_switch)
	var switch_color := Color("72d2a0") if power_restored else Color("f0b34d")
	var switch_pulse := 1.0 + sin(clock * 4.0) * 0.1
	Visuals.draw_glow(self, switch_screen + Vector2(0.0, -9.0), 20.0 * switch_pulse, Color(switch_color, 0.18), 4)
	draw_rect(Rect2(switch_screen + Vector2(-12.0, -23.0), Vector2(24.0, 19.0)), Color("293b3d"), true)
	draw_rect(Rect2(switch_screen + Vector2(-7.0, -18.0), Vector2(14.0, 9.0)), switch_color, true)
	draw_line(switch_screen + Vector2(0.0, -5.0), switch_screen + Vector2(0.0, 6.0), switch_color, 3.0)
	draw_string(ThemeDB.fallback_font, switch_screen + Vector2(-48.0, -34.0), "POWER CONTROL", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, Color(0.76, 0.84, 0.8, 0.68))

	var elevator_screen := world_to_screen(current_extraction)
	var elevator_color := Color("51d8b2") if elevator_ready else Color("3a5860")
	var elevator_pulse := 1.0 + sin(clock * 2.8 + 1.0) * 0.14
	Visuals.draw_glow(self, elevator_screen + Vector2(0.0, -7.0), 32.0 * elevator_pulse, Color(elevator_color, 0.14), 5)
	var elevator_points := PackedVector2Array([
		elevator_screen + Vector2(-48.0, 6.0), elevator_screen + Vector2(0.0, -20.0),
		elevator_screen + Vector2(48.0, 6.0), elevator_screen + Vector2(0.0, 33.0),
	])
	draw_colored_polygon(elevator_points, Color(0.09, 0.16, 0.18, 0.92))
	draw_polyline(PackedVector2Array([elevator_points[0], elevator_points[1], elevator_points[2], elevator_points[3], elevator_points[0]]), elevator_color, 2.0)
	draw_string(ThemeDB.fallback_font, elevator_screen + Vector2(-40.0, -28.0), "EXTRACTION", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, elevator_color)

	for pickup in pickups:
		if bool(pickup.get("taken", false)):
			continue
		var bob := sin(clock * 3.6 + pickup.pos.x * 0.01) * 3.0
		var pickup_screen := world_to_screen(pickup.pos) + Vector2(0.0, bob)
		var pickup_color := Color("6ed7b4") if pickup.kind == "medkit" else Color("d4a34c")
		Visuals.draw_glow(self, pickup_screen + Vector2(0.0, -8.0), 14.0, Color(pickup_color, 0.12), 3)
		draw_circle(pickup_screen + Vector2(0.0, -9.0), 8.0, pickup_color)
		draw_line(pickup_screen + Vector2(-4.0, -9.0), pickup_screen + Vector2(4.0, -9.0), Color("142027"), 2.0)

func _draw_entities() -> void:
	# Isometric depth follows x+y, not raw y. Include the player in the same
	# sort so overlapping silhouettes remain stable while moving diagonally.
	var sorted_entities: Array = []
	for enemy in enemies:
		if not enemy.is_alive() and enemy.death_time <= 0.0:
			continue
		sorted_entities.append({"depth": enemy.position.x + enemy.position.y, "kind": "enemy", "value": enemy})
	if player != null and not player.is_dead():
		sorted_entities.append({"depth": player.position.x + player.position.y, "kind": "player", "value": player})
	sorted_entities.sort_custom(func(a, b): return float(a["depth"]) < float(b["depth"]))
	for entity in sorted_entities:
		if entity["kind"] == "player":
			_draw_player()
		else:
			_draw_enemy(entity["value"])

func _draw_enemy(enemy) -> void:
	var clock := Time.get_ticks_msec() * 0.001
	var bob_amount := 1.8 if enemy.is_alive() else 0.0
	var bob := sin(clock * 5.0 + float(enemy.id) * 0.7) * bob_amount
	var screen := world_to_screen(enemy.position) + Vector2(0.0, bob)
	var color: Color = enemy.preferred_draw_color()
	var flash: float = enemy.hurt_flash
	if flash > 0.0:
		color = Color.WHITE
	if not enemy.is_alive():
		color.a = clampf(enemy.death_time / 0.35, 0.0, 1.0)
	Visuals.draw_shadow(self, screen + Vector2(0.0, 4.0 - bob), 18.0 if enemy.enemy_type == "charger" else 14.0, 7.0, 0.32 * color.a)
	if enemy.enemy_type == "drone":
		var body := PackedVector2Array([screen + Vector2(0.0, -20.0), screen + Vector2(21.0, -5.0), screen + Vector2(0.0, 12.0), screen + Vector2(-21.0, -5.0)])
		draw_colored_polygon(body, Color("1b2930"))
		draw_polyline(PackedVector2Array([body[0], body[1], body[2], body[3], body[0]]), color, 3.0)
		draw_circle(screen + Vector2(0.0, -5.0), 5.0, color)
		draw_line(screen + Vector2(-13.0, -2.0), screen + Vector2(13.0, -2.0), Color(0.9, 0.36, 0.22, 0.8), 2.0)
	else:
		var body := PackedVector2Array([screen + Vector2(0.0, -24.0), screen + Vector2(22.0, 11.0), screen + Vector2(0.0, 19.0), screen + Vector2(-22.0, 11.0)])
		draw_colored_polygon(body, Color("2a2327"))
		draw_polyline(PackedVector2Array([body[0], body[1], body[2], body[3], body[0]]), color, 4.0)
		draw_line(screen + Vector2(-10.0, 4.0), screen + Vector2(10.0, 4.0), color, 3.0)
		if enemy.state == "TELEGRAPH":
			draw_arc(screen + Vector2(0.0, 2.0), 30.0, 0.0, TAU, 32, Color(1.0, 0.24, 0.12, 0.82), 3.0)
			draw_arc(screen + Vector2(0.0, 2.0), 36.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(enemy.state_time / 0.75, 0.0, 1.0), 24, Color(1.0, 0.8, 0.32, 0.95), 4.0)
	# Health pips are deliberately small; combat silhouette stays primary.
	if enemy.is_alive() and enemy.get_health_ratio() < 0.99:
		var bar_pos := screen + Vector2(-20.0, -30.0)
		Visuals.draw_bar(self, bar_pos, Vector2(40.0, 4.0), enemy.get_health_ratio(), Color(0.1, 0.12, 0.14, 0.8), color)

func _draw_player() -> void:
	if player == null or player.is_dead():
		return
	var clock := Time.get_ticks_msec() * 0.001
	var movement_ratio := clampf(player.velocity.length() / 230.0, 0.0, 1.0)
	var bob := sin(clock * (7.0 + movement_ratio * 4.0)) * (1.0 + movement_ratio * 2.0)
	var recoil: Vector2 = player.facing * (-4.0 if player.recoil_time > 0.0 else 0.0)
	var screen := world_to_screen(player.position) + Vector2(0.0, bob)
	if overdrive_time > 0.0:
		var surge := 1.0 + sin(clock * 12.0) * 0.14
		Visuals.draw_glow(self, screen + Vector2(0.0, -6.0), 28.0 * surge, Color(1.0, 0.52, 0.18, 0.20), 5)
		draw_arc(screen + Vector2(0.0, -5.0), 25.0 * surge, 0.0, TAU, 24, Color(1.0, 0.66, 0.22, 0.72), 2.0)
	Visuals.draw_shadow(self, screen + Vector2(0.0, 6.0 - bob), 17.0 + movement_ratio * 2.0, 7.0, 0.35)
	var body_color := Color("65b9c4") if player.invulnerable_time <= 0.0 else Color("d7f3e8")
	var body := PackedVector2Array([screen + Vector2(0.0, -24.0) + recoil, screen + Vector2(17.0, 4.0) + recoil, screen + Vector2(0.0, 18.0) + recoil, screen + Vector2(-17.0, 4.0) + recoil])
	draw_colored_polygon(body, Color("18272d"))
	draw_polyline(PackedVector2Array([body[0], body[1], body[2], body[3], body[0]]), body_color, 3.0)
	var aim_dir: Vector2 = player.facing
	var aim_screen_direction := Vector2((aim_dir.x - aim_dir.y) * ISO_X, (aim_dir.x + aim_dir.y) * ISO_Y).normalized()
	draw_line(screen + Vector2(0.0, -6.0) + recoil, screen + aim_screen_direction * 28.0 + Vector2(0.0, -6.0) + recoil, level_accent, 4.0)
	draw_circle(screen + Vector2(0.0, -8.0), 5.0, body_color)
	if player.muzzle_flash_time > 0.0:
		var flash_pos := screen + aim_screen_direction * 31.0 + Vector2(0.0, -6.0)
		draw_circle(flash_pos, 10.0, Color(1.0, 0.76, 0.28, player.muzzle_flash_time / 0.12))

func _draw_projectiles() -> void:
	for shot in projectiles:
		var pos := world_to_screen(shot.pos)
		var tail := world_to_screen(shot.pos - shot.dir * (16.0 if shot.from_player else 9.0))
		var glow: Color = shot.color
		glow.a = 0.18
		draw_line(tail, pos, glow, 7.0 if shot.from_player else 5.0)
		draw_line(tail, pos, shot.color, 3.0 if shot.from_player else 2.0)
		draw_circle(pos, 3.5 if shot.from_player else 4.0, shot.color)

func _draw_effects() -> void:
	for fx in effects:
		var pos := world_to_screen(fx.pos)
		var ratio := clampf(float(fx.time) / float(fx.max), 0.0, 1.0)
		var color: Color = fx.color
		color.a *= ratio
		if fx.kind == "muzzle":
			draw_circle(pos, 16.0 * ratio + 4.0, color)
		elif fx.kind == "impact" or fx.kind == "damage":
			draw_arc(pos, 12.0 + (1.0 - ratio) * 15.0, 0.0, TAU, 16, color, 3.0)
		elif fx.kind == "death" or fx.kind == "burst":
			for ray in range(8):
				var direction := Vector2.from_angle(TAU * float(ray) / 8.0)
				draw_line(pos, pos + direction * (18.0 + (1.0 - ratio) * 28.0), color, 3.0)
		elif fx.kind == "telegraph":
			draw_arc(pos, 30.0 + (1.0 - ratio) * 9.0, 0.0, TAU, 32, color, 3.0)
		elif fx.kind == "switch":
			draw_circle(pos + Vector2(0.0, -9.0), 18.0 * (1.0 - ratio), color)
		elif fx.kind == "pickup":
			draw_arc(pos + Vector2(0.0, -9.0), 14.0 + (1.0 - ratio) * 24.0, 0.0, TAU, 24, color, 3.0)
		elif fx.kind == "dash":
			draw_arc(pos, 20.0 + (1.0 - ratio) * 16.0, 0.0, TAU, 24, color, 3.0)
		elif fx.kind == "alarm":
			draw_arc(pos, 26.0 + sin(Time.get_ticks_msec() * 0.01) * 5.0, 0.0, TAU, 30, color, 4.0)
		elif fx.kind == "overdrive":
			draw_arc(pos, 24.0 + (1.0 - ratio) * 30.0, 0.0, TAU, 28, color, 4.0)
		elif fx.kind == "victory_beacon":
			draw_arc(pos, 28.0 + (1.0 - ratio) * 46.0, 0.0, TAU, 32, color, 3.0)
		else:
			draw_circle(pos, 8.0 * ratio, color)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if mode == GameMode.PLAYING:
			mode = GameMode.PAUSED
			ui.show_pause()
			_play_sfx(250.0, 0.05, 0.07)
		elif mode == GameMode.PAUSED:
			_on_resume_pressed()
	if event is InputEventKey and event.pressed and event.keycode == KEY_F3:
		if not OS.is_debug_build() or mode != GameMode.PLAYING:
			return
		debug_invulnerable = not debug_invulnerable
		if debug_invulnerable:
			assisted_run = true
		status_text = "DEBUG INVULNERABILITY " + ("ON" if debug_invulnerable else "OFF")
		ui.set_status(status_text, Color(1.0, 0.58, 0.24))
