extends SceneTree

## Regression checks for the release-gate collision fixes. These target the
## same resolver used by the packaged game, including dash-length wall sweeps.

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

	main.power_restored = false
	var gate_stop: Vector2 = main._resolve_motion(Vector2(700.0, 200.0), Vector2(800.0, 200.0), 14.0)
	_expect(gate_stop.x < 706.1, "closed power gate should stop a swept dash")

	var divider_stop: Vector2 = main._resolve_motion(Vector2(300.0, 100.0), Vector2(398.0, 100.0), 14.0)
	_expect(divider_stop.x < 306.1, "solid divider should stop a swept dash")
	_expect(main._segment_hits_blocker(Vector2(300.0, 100.0), Vector2(398.0, 100.0), 2.0), "projectile sweep should detect a thin divider")

	main.power_restored = true
	var open_gate: Vector2 = main._resolve_motion(Vector2(700.0, 200.0), Vector2(800.0, 200.0), 14.0)
	_expect(open_gate.x > 799.0, "powered gate should allow passage")

	var charger_stop: Vector2 = main._resolve_motion(Vector2(1150.0, 360.0), Vector2(1190.0, 360.0), 18.0)
	_expect(charger_stop.x <= 1152.1, "charger should respect its larger boundary radius")

	if failures.is_empty():
		print("QA_COLLISION_PASS: gate, divider, projectile sweep, charger bounds")
		main.queue_free()
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		print("QA_COLLISION_FAILURES=%d" % failures.size())
		main.queue_free()
		quit(1)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
