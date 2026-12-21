extends SceneTree

## Persistence regression for settings and best completion time. The QA nodes
## use a unique temporary user:// file and never touch the player's save.

const SaveClass = preload("res://scripts/systems/save_data.gd")

func _init() -> void:
	var qa_save_path := "user://facility_escape_qa_save_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var first = SaveClass.new()
	first.set("_save_path", qa_save_path)
	first._ready()
	first.apply_settings({
		"fullscreen": true,
		"resolution": Vector2i(1920, 1080),
		"vsync": false,
		"master": 0.4,
		"music": 0.2,
		"sfx": 0.6,
	})
	first.record_best_time(42.5)

	var second = SaveClass.new()
	second.set("_save_path", qa_save_path)
	second._ready()
	var settings: Dictionary = second.get_settings()
	var failures: Array[String] = []
	if not bool(settings.get("fullscreen", false)):
		failures.append("fullscreen did not persist")
	if settings.get("resolution", Vector2i.ZERO) != Vector2i(1920, 1080):
		failures.append("resolution did not persist")
	if bool(settings.get("vsync", true)):
		failures.append("vsync did not persist")
	if absf(float(settings.get("master", 0.0)) - 0.4) > 0.001:
		failures.append("master volume did not persist")
	if absf(second.get_best_time() - 42.5) > 0.001:
		failures.append("best time did not persist")
	first.free()
	second.free()
	if FileAccess.file_exists(qa_save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(qa_save_path))

	if failures.is_empty():
		print("QA_SAVE_PASS: settings and best time persisted")
		quit(0)
		return
	for failure in failures:
		push_error(failure)
	print("QA_SAVE_FAILURES=%d" % failures.size())
	quit(1)
