extends SceneTree

## Five simulated minutes through the real scene loop, with no wall-clock wait.
## This catches growth in short-lived gameplay collections without relying on
## a platform-specific memory or frame-rate measurement.

const MainScene = preload("res://main.tscn")
const EnemyClass = preload("res://scripts/enemies/enemy.gd")
const STEP := 1.0 / 60.0
const TICKS := 18000
const MAX_ENEMIES := 24
const MAX_CORPSES := 12
const MAX_PROJECTILES := 128
const MAX_EFFECTS := 256
const DIRECTIONS := ["move_right", "move_down", "move_left", "move_up"]

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var main = MainScene.instantiate()
	root.add_child(main)
	await process_frame
	main.set_process(false)
	main._start_run()
	main.debug_invulnerable = true

	var peak_enemies := 0
	var peak_corpses := 0
	var peak_projectiles := 0
	var peak_effects := 0
	var processed_ticks := 0
	for tick in range(TICKS):
		if tick % 90 == 0:
			_release_movement()
			Input.action_press(DIRECTIONS[int(tick / 90) % DIRECTIONS.size()])
		if tick % 120 == 0:
			if int(tick / 120) % 2 == 0:
				Input.action_press("fire")
			else:
				Input.action_release("fire")
		# Repeated corpses expose fade/removal leaks even if shots miss while
		# aiming is unavailable in a headless viewport.
		if tick > 0 and tick % 180 == 0:
			var corpse = EnemyClass.create_drone(Vector2(180.0, 110.0), 10000 + tick)
			corpse.take_damage(999.0, Vector2.RIGHT)
			main.enemies.append(corpse)
		main._process(STEP)
		processed_ticks += 1
		var corpse_count := 0
		for enemy in main.enemies:
			if not enemy.is_alive():
				corpse_count += 1
		peak_enemies = maxi(peak_enemies, main.enemies.size())
		peak_corpses = maxi(peak_corpses, corpse_count)
		peak_projectiles = maxi(peak_projectiles, main.projectiles.size())
		peak_effects = maxi(peak_effects, main.effects.size())
		if peak_enemies > MAX_ENEMIES or peak_corpses > MAX_CORPSES or peak_projectiles > MAX_PROJECTILES or peak_effects > MAX_EFFECTS:
			failures.append("transient collection exceeded soak bound at tick %d" % tick)
			break

	_release_movement()
	Input.action_release("fire")
	_expect(processed_ticks == TICKS, "soak should complete all five simulated minutes")
	_expect(main.mode == main.GameMode.PLAYING, "soak should remain in gameplay")
	_expect(absf(main.run_time - 300.0) < 0.1, "run clock should advance by five simulated minutes")
	main.queue_free()
	if failures.is_empty():
		print("QA_SOAK_PASS: ticks=%d peaks enemies=%d corpses=%d projectiles=%d effects=%d" % [processed_ticks, peak_enemies, peak_corpses, peak_projectiles, peak_effects])
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		print("QA_SOAK_FAILURES=%d" % failures.size())
		quit(1)


func _release_movement() -> void:
	for action in DIRECTIONS:
		Input.action_release(action)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
