extends SceneTree

## Logic-level progression regression. This is deliberately separate from the
## packaged-exe launch checks: it verifies that the authored progression cannot
## softlock while the native input bridge is unavailable in this environment.

const MainScene = preload("res://main.tscn")

var failures: Array[String] = []
var main

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	await process_frame
	main = MainScene.instantiate()
	root.add_child(main)
	await process_frame
	var initial_settings: Dictionary = main.ui._collect_settings()
	var saved_settings: Dictionary = get_root().get_node("SaveData").get_settings()
	_expect(
		bool(initial_settings.get("vsync", false)) == bool(saved_settings.get("vsync", true)),
		"saved VSync setting should initialize without assuming the player's preferred value"
	)
	main._start_run()
	_expect(main.enemies.size() == 3, "initial wave should contain three drones")
	_expect(main.objective == "CLEAR INITIAL SECURITY", "initial objective should be clear security")
	main._start_run()
	_expect(main.enemies.size() == 3, "restarting should replace, not accumulate, the initial wave")

	for enemy in main.enemies:
		enemy.take_damage(999.0, Vector2.RIGHT)
	main._update_progression()
	_expect(main.first_wave_cleared, "initial wave should unlock progression")
	_expect(main.objective == "ACTIVATE POWER SWITCH", "power switch objective should follow first wave")

	main.power_restored = true
	main.lockdown_started = true
	main._spawn_lockdown()
	_expect(main.lockdown_enemy_ids.size() == 5, "lockdown should spawn three drones and two chargers")
	main._update_progression()
	_expect(not main.lockdown_cleared, "lockdown should remain active while enemies live")

	for enemy in main.enemies:
		if enemy.id in main.lockdown_enemy_ids:
			enemy.take_damage(999.0, Vector2.RIGHT)
	main._update_progression()
	_expect(main.lockdown_cleared, "lockdown should clear after the final encounter")
	_expect(main.elevator_ready, "extraction elevator should unlock after lockdown")

	main._complete_run()
	_expect(main.mode == main.GameMode.VICTORY, "completion should route to victory mode")

	if failures.is_empty():
		print("QA_PROGRESSION_PASS: wave, power, lockdown, extraction, victory")
		main.queue_free()
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		print("QA_PROGRESSION_FAILURES=%d" % failures.size())
		main.queue_free()
		quit(1)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
