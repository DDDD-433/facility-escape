extends SceneTree

## Headless input integration check. The real scene, input map, game loop, and
## menu signals are exercised with fixed time steps. Combat is made harmless so
## this checks controls and transitions without depending on wall-clock timing.

const MainScene = preload("res://main.tscn")
const STEP := 0.016

var failures: Array[String] = []
var main


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	main = MainScene.instantiate()
	root.add_child(main)
	await process_frame
	main.set_process(false)
	main.debug_invulnerable = true

	_expect(main.mode == main.GameMode.MENU, "scene should open at the main menu")
	_press_button("main_settings_button")
	_expect(main.mode == main.GameMode.SETTINGS and main.ui._current_view == "settings", "menu settings button should open settings")
	_press_button("settings_back_button")
	_expect(main.mode == main.GameMode.MENU and main.ui._current_view == "main_menu", "settings back should return to the menu")
	_press_button("main_play_button")
	_expect(main.mode == main.GameMode.PLAYING and main.ui._current_view == "hud", "play button should begin the run")

	var start: Vector2 = main.player.position
	Input.action_press("move_right")
	main._tick_gameplay(0.1)
	Input.action_release("move_right")
	_expect(main.player.position.x > start.x, "move_right should move the player through the game loop")
	await process_frame

	var before_dash: Vector2 = main.player.position
	Input.action_press("dash")
	main._tick_gameplay(STEP)
	Input.action_release("dash")
	_expect(main.player.dash_cooldown > 0.0 and main.player.position.distance_to(before_dash) > 1.0, "dash action should start a dash")
	await process_frame

	Input.action_press("fire")
	main._tick_gameplay(STEP)
	Input.action_release("fire")
	var player_shot := false
	for shot in main.projectiles:
		if bool(shot.from_player):
			player_shot = true
	_expect(player_shot, "fire action should create a player projectile")
	await process_frame

	_send_action("pause", true)
	_expect(main.mode == main.GameMode.PAUSED and main.ui._current_view == "pause", "pause action should open the pause menu")
	_send_action("pause", false)
	var paused_position: Vector2 = main.player.position
	main._process(0.1)
	_expect(main.player.position.is_equal_approx(paused_position), "pause should stop gameplay movement")
	_press_button("pause_settings_button")
	_expect(main.mode == main.GameMode.SETTINGS, "pause settings button should open settings")
	_press_button("settings_back_button")
	_expect(main.mode == main.GameMode.PAUSED and main.ui._current_view == "pause", "settings back should return to pause")
	_press_button("pause_resume_button")
	_expect(main.mode == main.GameMode.PLAYING and main.ui._current_view == "hud", "resume button should return to gameplay")

	for enemy in main.enemies:
		enemy.take_damage(999.0, Vector2.RIGHT)
	main._update_progression()
	_expect(main.first_wave_cleared, "clearing the opening wave should enable the power switch")
	main.player.reset(main.current_power_switch)
	await process_frame
	Input.action_press("interact")
	main._tick_gameplay(STEP)
	Input.action_release("interact")
	_expect(main.power_restored and main.lockdown_started, "interact action should restore power and start lockdown")
	await process_frame

	for enemy in main.enemies:
		if enemy.id in main.lockdown_enemy_ids:
			enemy.take_damage(999.0, Vector2.RIGHT)
	main._update_progression()
	_expect(main.elevator_ready, "clearing lockdown should enable extraction")
	main.player.reset(main.current_extraction)
	Input.action_press("interact")
	main._tick_gameplay(STEP)
	Input.action_release("interact")
	_expect(main.mode == main.GameMode.VICTORY and main.ui._current_view == "victory", "interact action should reach the sector clear screen")
	_press_button("victory_continue_button")
	_expect(main.mode == main.GameMode.PLAYING and main.level_index == 1, "continue button should start the next sector")

	for action in ["move_right", "dash", "fire", "interact", "pause"]:
		Input.action_release(action)
	main.queue_free()
	if failures.is_empty():
		print("QA_INPUT_FLOW_PASS: menu, controls, pause/settings, power, extraction, continue")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		print("QA_INPUT_FLOW_FAILURES=%d" % failures.size())
		quit(1)


func _press_button(node_name: String) -> void:
	var node = main.ui.find_child(node_name, true, false)
	if node is Button:
		(node as Button).pressed.emit()
	else:
		_fail("missing UI button: " + node_name)


func _send_action(action: String, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_fail(message)


func _fail(message: String) -> void:
	failures.append(message)
