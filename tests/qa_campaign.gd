extends SceneTree

## Full authored campaign regression, including the final containment sector
## and the salvage-powered Overdrive ability.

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
	main._start_run()

	_expect(main.level_index == 0, "campaign should begin in sector 07")
	_expect(main.enemies.size() == 3, "sector 07 should open with three enemies")
	_clear_current_sector()
	_expect(not main.campaign_complete, "sector 07 should route to a transition")

	main._on_continue_pressed()
	_expect(main.level_index == 1, "continue should enter sector 08")
	_expect(main.level_name == "COOLANT DECK", "sector 08 should use the coolant deck layout")
	_clear_current_sector()

	main._on_continue_pressed()
	_expect(main.level_index == 2, "continue should enter sector 09")
	_expect(main.level_name == "CORE ACCESS", "sector 09 should use the core access layout")
	_clear_current_sector()

	main._on_continue_pressed()
	_expect(main.level_index == 3, "continue should enter sector 10")
	_expect(main.level_name == "CONTAINMENT RING", "sector 10 should use the containment ring layout")
	_expect(main.enemies.size() == 6, "sector 10 should open with six enemies")
	for pickup in main.pickups:
		main.player.position = pickup.pos
		Input.action_press("interact")
		main._handle_interaction()
		Input.action_release("interact")
	_expect(main.overdrive_charge >= 100.0, "sector 10 pickup set should charge Overdrive")
	main._activate_overdrive()
	_expect(main.overdrive_charge == 0.0, "Overdrive should consume a full charge")
	_expect(main.overdrive_time > 0.0, "Overdrive should start its timed boost")
	_clear_current_sector()
	_expect(main.campaign_complete, "sector 10 should complete the campaign")
	_expect(main.ui._current_view == "victory", "final completion should show victory UI")

	if failures.is_empty():
		print("QA_CAMPAIGN_PASS: four sectors, transitions, containment ring, overdrive, final victory")
		main.queue_free()
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		print("QA_CAMPAIGN_FAILURES=%d" % failures.size())
		main.queue_free()
		quit(1)

func _clear_current_sector() -> void:
	_expect(main.enemies.size() > 0, "each sector should spawn an opening wave")
	for enemy in main.enemies:
		enemy.take_damage(999.0, Vector2.RIGHT)
	main._update_progression()
	_expect(main.first_wave_cleared, "opening wave should clear")
	main.player.position = main.current_power_switch
	Input.action_press("interact")
	main._handle_interaction()
	Input.action_release("interact")
	_expect(main.power_restored, "power should restore")
	_expect(main.lockdown_started, "power restore should start lockdown")
	for enemy in main.enemies:
		if enemy.id in main.lockdown_enemy_ids:
			enemy.take_damage(999.0, Vector2.RIGHT)
	main._update_progression()
	_expect(main.elevator_ready, "lockdown should unlock extraction")
	main.player.position = main.current_extraction
	Input.action_press("interact")
	main._handle_interaction()
	Input.action_release("interact")
	_expect(main.mode == main.GameMode.VICTORY, "extraction should reach transition or victory")

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
