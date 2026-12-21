class_name FacilitySaveData
extends Node

signal settings_changed
signal best_time_changed

const SAVE_PATH: String = "user://facility_escape_save.json"

var _save_path: String = SAVE_PATH

const DEFAULT_FULLSCREEN: bool = false
const DEFAULT_RESOLUTION: Vector2i = Vector2i(1280, 720)
const DEFAULT_VSYNC: bool = true
const DEFAULT_MASTER: float = 0.8
const DEFAULT_MUSIC: float = 0.55
const DEFAULT_SFX: float = 0.8
const DEFAULT_BEST_TIME: float = 0.0

const DEFAULT_SETTINGS: Dictionary = {
	"fullscreen": DEFAULT_FULLSCREEN,
	"resolution": DEFAULT_RESOLUTION,
	"vsync": DEFAULT_VSYNC,
	"master": DEFAULT_MASTER,
	"music": DEFAULT_MUSIC,
	"sfx": DEFAULT_SFX,
}

const MAX_RESOLUTION_WIDTH: int = 16384
const MAX_RESOLUTION_HEIGHT: int = 16384

var _settings: Dictionary = DEFAULT_SETTINGS.duplicate(true)
var _best_time: float = DEFAULT_BEST_TIME


func _ready() -> void:
	_load_save()


func get_settings() -> Dictionary:
	return _settings.duplicate(true)


func apply_settings(values: Dictionary) -> void:
	var next_settings := _sanitize_settings(values, _settings)
	if next_settings == _settings:
		return

	_settings = next_settings
	_save()
	settings_changed.emit()


func get_best_time() -> float:
	return _best_time


func record_best_time(seconds: Variant) -> void:
	var candidate := _sanitize_best_time(seconds, -1.0)
	if candidate <= 0.0:
		return
	if _best_time > 0.0 and candidate >= _best_time:
		return

	_best_time = candidate
	_save()
	best_time_changed.emit()


func reset_save() -> void:
	_settings = _default_settings()
	_best_time = DEFAULT_BEST_TIME
	_save()
	settings_changed.emit()
	best_time_changed.emit()


func _load_save() -> void:
	_settings = _default_settings()
	_best_time = DEFAULT_BEST_TIME

	if not FileAccess.file_exists(_save_path):
		return

	var file := FileAccess.open(_save_path, FileAccess.READ)
	if file == null:
		return

	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()

	if typeof(parsed) != TYPE_DICTIONARY:
		return

	var payload: Dictionary = parsed
	var raw_settings: Dictionary = {}
	if payload.has("settings") and typeof(payload["settings"]) == TYPE_DICTIONARY:
		raw_settings = payload["settings"]
	else:
		# Accept a flat payload as well, so older or hand-edited saves remain usable.
		raw_settings = payload

	_settings = _sanitize_settings(raw_settings, _default_settings())
	_best_time = _sanitize_best_time(payload.get("best_time", DEFAULT_BEST_TIME), DEFAULT_BEST_TIME)


func _save() -> void:
	# user:// is Godot's per-user writable directory; the fixed filename prevents
	# callers or malformed data from selecting an arbitrary filesystem path.
	var file := FileAccess.open(_save_path, FileAccess.WRITE)
	if file == null:
		return

	file.store_string(JSON.stringify(_build_save_payload()))
	file.close()


func _build_save_payload() -> Dictionary:
	var resolution: Vector2i = _settings["resolution"]
	return {
		"settings": {
			"fullscreen": _settings["fullscreen"],
			"resolution": {
				"x": resolution.x,
				"y": resolution.y,
			},
			"vsync": _settings["vsync"],
			"master": _settings["master"],
			"music": _settings["music"],
			"sfx": _settings["sfx"],
		},
		"best_time": _best_time,
	}


func _default_settings() -> Dictionary:
	return DEFAULT_SETTINGS.duplicate(true)


func _sanitize_settings(raw_settings: Dictionary, fallback: Dictionary) -> Dictionary:
	var fallback_fullscreen := _sanitize_bool(
		fallback.get("fullscreen", DEFAULT_FULLSCREEN),
		DEFAULT_FULLSCREEN
	)
	var fallback_resolution := _sanitize_resolution(
		fallback.get("resolution", DEFAULT_RESOLUTION),
		DEFAULT_RESOLUTION
	)
	var fallback_vsync := _sanitize_bool(
		fallback.get("vsync", DEFAULT_VSYNC),
		DEFAULT_VSYNC
	)
	var fallback_master := _sanitize_unit_float(
		fallback.get("master", DEFAULT_MASTER),
		DEFAULT_MASTER
	)
	var fallback_music := _sanitize_unit_float(
		fallback.get("music", DEFAULT_MUSIC),
		DEFAULT_MUSIC
	)
	var fallback_sfx := _sanitize_unit_float(
		fallback.get("sfx", DEFAULT_SFX),
		DEFAULT_SFX
	)

	return {
		"fullscreen": _sanitize_bool(raw_settings.get("fullscreen", fallback_fullscreen), fallback_fullscreen),
		"resolution": _sanitize_resolution(raw_settings.get("resolution", fallback_resolution), fallback_resolution),
		"vsync": _sanitize_bool(raw_settings.get("vsync", fallback_vsync), fallback_vsync),
		"master": _sanitize_unit_float(raw_settings.get("master", fallback_master), fallback_master),
		"music": _sanitize_unit_float(raw_settings.get("music", fallback_music), fallback_music),
		"sfx": _sanitize_unit_float(raw_settings.get("sfx", fallback_sfx), fallback_sfx),
	}


func _sanitize_bool(value: Variant, fallback: bool) -> bool:
	if typeof(value) == TYPE_BOOL:
		return bool(value)
	return fallback


func _sanitize_unit_float(value: Variant, fallback: float) -> float:
	var value_type := typeof(value)
	if value_type != TYPE_INT and value_type != TYPE_FLOAT:
		return fallback

	var numeric := float(value)
	if is_nan(numeric) or is_inf(numeric):
		return fallback
	return clampf(numeric, 0.0, 1.0)


func _sanitize_best_time(value: Variant, fallback: float) -> float:
	var value_type := typeof(value)
	if value_type != TYPE_INT and value_type != TYPE_FLOAT:
		return fallback

	var numeric := float(value)
	if is_nan(numeric) or is_inf(numeric) or numeric < 0.0:
		return fallback
	return numeric


func _sanitize_resolution(value: Variant, fallback: Vector2i) -> Vector2i:
	if value is Vector2i:
		return _validated_resolution(value.x, value.y, fallback)

	if value is Array and value.size() >= 2:
		return _validated_resolution(value[0], value[1], fallback)

	if value is Dictionary:
		var width_value = value.get("x", value.get("width", null))
		var height_value = value.get("y", value.get("height", null))
		return _validated_resolution(width_value, height_value, fallback)

	return fallback


func _validated_resolution(width_value: Variant, height_value: Variant, fallback: Vector2i) -> Vector2i:
	var width := _sanitize_resolution_component(width_value, MAX_RESOLUTION_WIDTH)
	var height := _sanitize_resolution_component(height_value, MAX_RESOLUTION_HEIGHT)
	if width <= 0 or height <= 0:
		return fallback
	return Vector2i(width, height)


func _sanitize_resolution_component(value: Variant, maximum: int) -> int:
	var value_type := typeof(value)
	if value_type != TYPE_INT and value_type != TYPE_FLOAT:
		return 0

	var numeric := float(value)
	if is_nan(numeric) or is_inf(numeric):
		return 0
	if numeric < 1.0 or numeric > float(maximum) or floor(numeric) != numeric:
		return 0
	return int(numeric)
