class_name FacilityAudioController
extends Node

## Owns generated audio, bounded caches, reusable voices, and their lifecycle.
## Add this node to the scene tree before calling setup().

const SFX_POOL_SIZE := 24
const SFX_STREAM_CACHE_LIMIT := 64
const MAX_TRACK_INDEX := 6

var ambience_player: AudioStreamPlayer
var music_player: AudioStreamPlayer
var sfx_root: Node
var sfx_pool: Array[AudioStreamPlayer] = []
var sfx_stream_cache: Dictionary = {}
var sfx_cache_order: Array[String] = []
var sfx_pool_cursor := 0
var bgm_cache: Dictionary = {}
var initialized := false


func setup(force_headless := false) -> void:
	if initialized:
		return
	# Normal headless gameplay checks avoid generating streams. Audio regressions
	# can opt in with a Dummy driver; bounded windowed launches always use audio.
	if DisplayServer.get_name().to_lower() == "headless" and not force_headless:
		return
	sfx_root = Node.new()
	sfx_root.name = "SFXPlayers"
	add_child(sfx_root)
	for pool_index in range(SFX_POOL_SIZE):
		var pooled_player := AudioStreamPlayer.new()
		pooled_player.name = "SFX_%02d" % pool_index
		pooled_player.bus = "SFX"
		sfx_root.add_child(pooled_player)
		sfx_pool.append(pooled_player)

	ambience_player = AudioStreamPlayer.new()
	ambience_player.name = "FacilityAmbience"
	ambience_player.bus = "Music"
	ambience_player.stream = _make_tone(58.0, 2.4, 0.045, true, true)
	add_child(ambience_player)
	ambience_player.play()
	music_player = AudioStreamPlayer.new()
	music_player.name = "FacilityScore"
	music_player.bus = "Music"
	music_player.volume_db = -5.0
	add_child(music_player)
	initialized = true
	set_music_track(0)


func set_music_track(track: int) -> void:
	if not is_instance_valid(music_player):
		return
	var cache_key := clampi(track, 0, MAX_TRACK_INDEX)
	if not bgm_cache.has(cache_key):
		bgm_cache[cache_key] = _make_bgm(cache_key)
	music_player.stop()
	music_player.stream = bgm_cache[cache_key]
	music_player.play()


func ensure_music_playing() -> void:
	if is_instance_valid(music_player) and not music_player.playing:
		music_player.play()


func play_sfx(frequency: float, seconds := 0.09, loudness := 0.14, noisy := false) -> void:
	if not is_instance_valid(sfx_root) or sfx_pool.is_empty():
		return
	# Footstep pitch has a position-derived input. Quantizing it keeps movement
	# from retaining an effectively unbounded number of generated streams.
	var frequency_bucket := roundi(frequency / 4.0)
	var cached_frequency := float(frequency_bucket * 4)
	var cache_key := "%d|%.3f|%.3f|%s" % [frequency_bucket, seconds, loudness, noisy]
	if not sfx_stream_cache.has(cache_key):
		if sfx_stream_cache.size() >= SFX_STREAM_CACHE_LIMIT:
			var oldest_key: String = sfx_cache_order.pop_front()
			sfx_stream_cache.erase(oldest_key)
		sfx_stream_cache[cache_key] = _make_tone(cached_frequency, seconds, loudness, noisy)
		sfx_cache_order.append(cache_key)
	var player_sfx: AudioStreamPlayer = sfx_pool[sfx_pool_cursor]
	sfx_pool_cursor = (sfx_pool_cursor + 1) % sfx_pool.size()
	player_sfx.stop()
	player_sfx.stream = sfx_stream_cache[cache_key]
	player_sfx.play()


func shutdown() -> void:
	# Explicitly release generated streams before the audio server shuts down.
	# This is safe both for explicit teardown and the node's exit-tree callback.
	if is_instance_valid(ambience_player):
		var ambience_to_free: AudioStreamPlayer = ambience_player
		ambience_player = null
		_release_audio_player(ambience_to_free)
	if is_instance_valid(music_player):
		var music_to_free: AudioStreamPlayer = music_player
		music_player = null
		_release_audio_player(music_to_free)
	if is_instance_valid(sfx_root):
		var sfx_to_free: Node = sfx_root
		sfx_root = null
		for child in sfx_to_free.get_children():
			if child is AudioStreamPlayer:
				_release_audio_player(child as AudioStreamPlayer)
		sfx_to_free.free()
	sfx_pool.clear()
	sfx_stream_cache.clear()
	sfx_cache_order.clear()
	sfx_pool_cursor = 0
	bgm_cache.clear()
	initialized = false


func _exit_tree() -> void:
	shutdown()


func _release_audio_player(player_node: AudioStreamPlayer) -> void:
	if not is_instance_valid(player_node):
		return
	# Querying a stream that never started logs an engine error.
	if player_node.playing:
		var playback: AudioStreamPlayback = player_node.get_stream_playback()
		if playback != null:
			playback.stop()
	player_node.stop()
	player_node.stream = null
	player_node.free()


func _make_tone(frequency: float, seconds: float, loudness: float, noisy := false, looping := false) -> AudioStreamWAV:
	var sample_rate := 22050
	var sample_count := maxi(1, int(seconds * sample_rate))
	var data := PackedByteArray()
	data.resize(sample_count * 2)
	var local_rng := RandomNumberGenerator.new()
	local_rng.seed = int(frequency * 100.0 + seconds * 17.0)
	for i in range(sample_count):
		var t := float(i) / float(sample_rate)
		var envelope := minf(1.0, t * 30.0) * minf(1.0, (seconds - t) * 28.0)
		var wave := sin(TAU * frequency * t)
		if noisy:
			wave = wave * 0.55 + (local_rng.randf_range(-1.0, 1.0) * 0.12)
		data.encode_s16(i * 2, clampi(int(wave * envelope * loudness * 32767.0), -32767, 32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = data
	if looping:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = sample_count
	return stream


func _make_bgm(track: int) -> AudioStreamWAV:
	var sample_rate := 22050
	var seconds := 8.0
	var sample_count := int(seconds * sample_rate)
	var data := PackedByteArray()
	data.resize(sample_count * 2)
	var roots := [55.0, 65.41, 73.42, 82.41]
	var root: float = roots[clampi(track, 0, roots.size() - 1)]
	var tempo := 92.0 + float(track % 3) * 8.0
	var beat := 60.0 / tempo
	for i in range(sample_count):
		var t := float(i) / float(sample_rate)
		var step := int(floor(t / beat)) % 8
		var pulse := fmod(t, beat)
		var half_pulse := fmod(t, beat * 0.5)
		var bass_note := root * (1.0 if step % 4 < 2 else 0.75)
		var bass := sin(TAU * bass_note * t) * 0.17
		var pad := sin(TAU * root * 2.0 * t) * 0.045 + sin(TAU * root * 3.0 * t) * 0.025
		var lead_note: float = root * float([4.0, 5.0, 6.0, 5.0, 4.0, 7.0, 6.0, 5.0][step])
		var lead_env := exp(-half_pulse * 8.0)
		var lead := sin(TAU * lead_note * t) * lead_env * 0.085
		var kick := sin(TAU * (root * 1.6 + 70.0 * (1.0 - pulse / beat)) * pulse) * exp(-pulse * 18.0) * 0.22
		var hat_env := exp(-half_pulse * 34.0)
		var hat := sin(TAU * (900.0 + float(track) * 120.0) * t) * hat_env * 0.018
		var wave := bass + pad + lead + kick + hat
		data.encode_s16(i * 2, clampi(int(wave * 32767.0), -32767, 32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = data
	return stream
