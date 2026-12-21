extends SceneTree

## Focused scene regressions. Fixed simulation steps and a save spy make these
## checks deterministic and keep best-time checks off the player's user:// save.

const MainScene = preload("res://main.tscn")
const EnemyClass = preload("res://scripts/enemies/enemy.gd")

class SaveSpy:
	extends Node
	var record_calls := 0
	func record_best_time(_seconds: Variant) -> void:
		record_calls += 1
	func get_best_time() -> float:
		return 0.0

var failures: Array[String] = []
var main
var save_spy: SaveSpy
var original_save: Node


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	main = MainScene.instantiate()
	root.add_child(main)
	await process_frame
	main.set_process(false)
	original_save = root.get_node_or_null("SaveData")
	if original_save != null:
		root.remove_child(original_save)
	save_spy = SaveSpy.new()
	save_spy.name = "SaveData"
	root.add_child(save_spy)

	_test_volume_mute()
	_test_projectile_crossings()
	_test_corpse_expiry()
	await _test_pickup_charge()
	await _test_lethal_extraction()
	_test_restart_status()
	_test_debug_record()

	Input.action_release("interact")
	main.queue_free()
	root.remove_child(save_spy)
	save_spy.free()
	if original_save != null:
		root.add_child(original_save)
	if failures.is_empty():
		print("QA_GAMEPLAY_EDGES_PASS: projectiles, corpses, pickups, extraction, restart, debug record")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		print("QA_GAMEPLAY_EDGES_FAILURES=%d" % failures.size())
		quit(1)


func _test_volume_mute() -> void:
	main._apply_window_settings({"master": 0.0, "music": 0.0, "sfx": 0.0})
	for bus_name in ["Master", "Music", "SFX"]:
		var bus_index := AudioServer.get_bus_index(bus_name)
		_expect(AudioServer.is_bus_mute(bus_index), "%s volume at zero should mute the bus" % bus_name)
	main._apply_window_settings({"master": 0.5, "music": 0.5, "sfx": 0.5})
	for bus_name in ["Master", "Music", "SFX"]:
		var bus_index := AudioServer.get_bus_index(bus_name)
		_expect(not AudioServer.is_bus_mute(bus_index), "%s should unmute when volume rises" % bus_name)


func _test_projectile_crossings() -> void:
	main._start_run()
	var target = EnemyClass.create_drone(Vector2(160.0, 100.0), 500)
	main.enemies = [target]
	main._spawn_projectile(Vector2(100.0, 100.0), Vector2.RIGHT, true, 100.0, 800.0, Color.WHITE)
	main._update_projectiles(0.1)
	_expect(not target.is_alive(), "fast player shot should hit an enemy crossed between frames")

	main._start_run()
	target = EnemyClass.create_drone(Vector2(380.0, 100.0), 502)
	main.enemies = [target]
	main._spawn_projectile(Vector2(280.0, 100.0), Vector2.RIGHT, true, 100.0, 800.0, Color.WHITE)
	main._update_projectiles(0.1)
	_expect(target.is_alive(), "player shot should stop at a divider before reaching an enemy behind it")

	main.enemies.clear()
	main.projectiles.clear()
	main.player.reset(Vector2(160.0, 130.0))
	main._spawn_projectile(Vector2(100.0, 130.0), Vector2.RIGHT, false, 150.0, 800.0, Color.WHITE)
	main._update_projectiles(0.1)
	_expect(main.player.is_dead(), "fast enemy shot should hit a player crossed between frames")


func _test_corpse_expiry() -> void:
	main._start_run()
	var corpse = EnemyClass.create_drone(Vector2(180.0, 110.0), 501)
	corpse.take_damage(999.0, Vector2.RIGHT)
	main.enemies = [corpse]
	main._tick_gameplay(0.40)
	_expect(not main.enemies.has(corpse), "dead enemy should be removed after its fade duration")


func _test_pickup_charge() -> void:
	for sector in range(3):
		main.level_index = sector
		main._begin_level()
		for pickup in main.pickups:
			main.player.reset(pickup.pos)
			Input.action_press("interact")
			main._handle_interaction()
			Input.action_release("interact")
			await process_frame
		_expect(main.overdrive_charge >= 100.0, "sector %02d pickups should fill Overdrive" % [sector + 7])
		main._activate_overdrive()
		_expect(main.overdrive_time > 0.0, "sector %02d should activate Overdrive after pickups" % [sector + 7])


func _test_lethal_extraction() -> void:
	main.level_index = 3
	main._begin_level()
	main.elevator_ready = true
	main.player.reset(main.current_extraction)
	main.player.health = 1.0
	main.projectiles.clear()
	main._spawn_projectile(main.current_extraction - Vector2(60.0, 0.0), Vector2.RIGHT, false, 20.0, 1000.0, Color.WHITE)
	var records_before: int = save_spy.record_calls
	await process_frame
	Input.action_press("interact")
	main._tick_gameplay(0.12)
	Input.action_release("interact")
	_expect(main.player.is_dead() and main.mode == main.GameMode.DEAD, "lethal hit should show death even when extraction is pressed")
	_expect(save_spy.record_calls == records_before, "lethal extraction frame must not record a best time")


func _test_restart_status() -> void:
	main.ui.set_status("STALE STATUS", Color.WHITE)
	main._start_run()
	_expect(main.status_text.is_empty(), "restart should clear the game status")
	_expect(main.ui._hud_status_label.text.is_empty() and not main.ui._hud_status_panel.visible, "restart should clear the displayed status")
	_expect(not main.debug_invulnerable, "restart should disable debug invulnerability")


func _test_debug_record() -> void:
	var f3 := InputEventKey.new()
	f3.keycode = KEY_F3
	f3.pressed = true
	main._input(f3)
	var debug_was_available: bool = main.debug_invulnerable
	if debug_was_available:
		main._input(f3)
		_expect(not main.debug_invulnerable, "second F3 press should turn debug invulnerability off")
	main.level_index = 3
	main._begin_level()
	var records_before: int = save_spy.record_calls
	main._complete_run()
	if debug_was_available:
		_expect(save_spy.record_calls == records_before, "a run that used debug invulnerability must not set a record")
	else:
		_expect(save_spy.record_calls == records_before + 1, "a normal final completion should request a record")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
