extends SceneTree

## Authored-route regression. Every opening wave and power switch must be
## reachable before its sector gate opens; extraction must be reachable after.

const MainScene = preload("res://main.tscn")
const GRID_ORIGIN := Vector2(30.0, 30.0)
const GRID_STEP := 12.0
const GRID_WIDTH := 96
const GRID_HEIGHT := 56
const PLAYER_RADIUS := 14.0

var failures: Array[String] = []
var main

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	await process_frame
	main = MainScene.instantiate()
	root.add_child(main)
	await process_frame
	for level in range(main.CAMPAIGN_LENGTH):
		main.level_index = level
		main._begin_level()
		var start: Vector2 = main.current_start
		for enemy in main.enemies:
			_expect(_has_route(start, enemy.position), "sector %02d opening enemy %d is behind the sealed gate" % [level + 7, enemy.id])
		_expect(_has_route(start, main.current_power_switch), "sector %02d power switch is unreachable before power" % [level + 7])
		main.power_restored = true
		_expect(_has_route(main.current_power_switch, main.current_extraction), "sector %02d extraction is unreachable after power" % [level + 7])

	if failures.is_empty():
		print("QA_ROUTES_PASS: opening waves, power switches, extraction routes")
		main.queue_free()
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		print("QA_ROUTES_FAILURES=%d" % failures.size())
		main.queue_free()
		quit(1)

func _has_route(start: Vector2, target: Vector2) -> bool:
	if not main._position_is_clear(start, PLAYER_RADIUS) or not main._position_is_clear(target, PLAYER_RADIUS):
		return false
	var start_cell := _cell_from_point(start)
	var target_cell := _cell_from_point(target)
	var queue: Array[Vector2i] = [start_cell]
	var visited: Dictionary = {start_cell: true}
	var head := 0
	while head < queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		if cell.distance_to(target_cell) <= 2.0:
			return true
		for offset in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next_cell: Vector2i = cell + offset
			if next_cell.x < 0 or next_cell.x >= GRID_WIDTH or next_cell.y < 0 or next_cell.y >= GRID_HEIGHT:
				continue
			if visited.has(next_cell):
				continue
			var next_point := _point_from_cell(next_cell)
			if not main._position_is_clear(next_point, PLAYER_RADIUS):
				continue
			visited[next_cell] = true
			queue.append(next_cell)
	return false

func _cell_from_point(point: Vector2) -> Vector2i:
	return Vector2i(roundi((point.x - GRID_ORIGIN.x) / GRID_STEP), roundi((point.y - GRID_ORIGIN.y) / GRID_STEP))

func _point_from_cell(cell: Vector2i) -> Vector2:
	return GRID_ORIGIN + Vector2(cell.x, cell.y) * GRID_STEP

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
