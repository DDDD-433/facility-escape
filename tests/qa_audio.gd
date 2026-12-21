extends SceneTree

## Exercises generated audio under Godot's headless Dummy driver without
## requiring or opening a physical audio device.

const AudioClass = preload("res://scripts/systems/audio_controller.gd")

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var audio = AudioClass.new()
	root.add_child(audio)
	audio.setup(true)
	_expect(audio.initialized, "forced headless setup should initialize audio")
	_expect(audio.sfx_pool.size() == audio.SFX_POOL_SIZE, "audio setup should create the fixed SFX voice pool")
	_expect(audio.ambience_player.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "machine ambience should loop")

	audio.play_sfx(92.0, 0.45, 0.2, true)
	var first_voice: AudioStreamPlayer = audio.sfx_pool[0]
	_expect(first_voice.stream.loop_mode == AudioStreamWAV.LOOP_DISABLED, "alarm SFX should end instead of looping")
	for index in range(120):
		audio.play_sfx(80.0 + float(index) * 7.0, 0.045, 0.035)
	_expect(audio.sfx_stream_cache.size() <= audio.SFX_STREAM_CACHE_LIMIT, "generated SFX cache should stay bounded")
	_expect(audio.sfx_cache_order.size() == audio.sfx_stream_cache.size(), "SFX FIFO keys should match the cache")

	audio.set_music_track(3)
	_expect(audio.bgm_cache.has(3) and audio.music_player.playing, "sector music should be generated and played")
	audio.music_player.stop()
	audio.ensure_music_playing()
	_expect(audio.music_player.playing, "music health check should restart a stopped track")
	audio.shutdown()
	audio.shutdown()
	_expect(not audio.initialized, "shutdown should be idempotent and clear initialization")
	_expect(audio.sfx_stream_cache.is_empty() and audio.bgm_cache.is_empty(), "shutdown should release stream caches")
	_expect(audio.get_child_count() == 0, "shutdown should detach every audio player")
	audio.setup(true)
	_expect(audio.initialized, "audio controller should support setup after shutdown")
	audio.shutdown()
	await create_timer(0.5).timeout
	audio.free()
	if failures.is_empty():
		print("QA_AUDIO_PASS: dummy-driver generation, bounded cache, loops, playback, shutdown")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		print("QA_AUDIO_FAILURES=%d" % failures.size())
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
