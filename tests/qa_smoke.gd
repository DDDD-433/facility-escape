extends SceneTree

## Small deterministic smoke suite used by the release checklist. It exercises
## the reusable gameplay modules without depending on a window or editor.

const PlayerClass = preload("res://scripts/player/player.gd")
const EnemyClass = preload("res://scripts/enemies/enemy.gd")

var failures: Array[String] = []

func _init() -> void:
	_test_player_movement_dash_and_damage()
	_test_drone_attack_and_damage()
	_test_charger_telegraph_and_recovery()
	if failures.is_empty():
		print("QA_SMOKE_PASS: player, drone, charger")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		print("QA_SMOKE_FAILURES=%d" % failures.size())
		quit(1)

func _test_player_movement_dash_and_damage() -> void:
	var player = PlayerClass.new()
	player.reset(Vector2(100.0, 100.0))
	var resolver := Callable(self, "_resolve")
	player.tick(0.1, Vector2.RIGHT, Vector2(400.0, 100.0), false, false, resolver)
	if player.position.x <= 100.0:
		_fail("player movement did not advance")
	var before_dash: Vector2 = player.position
	var dash_events: Dictionary = player.tick(0.016, Vector2.RIGHT, Vector2(400.0, 100.0), false, true, resolver)
	if not bool(dash_events.get("dash", false)) or player.position.distance_to(before_dash) <= 1.0:
		_fail("player dash did not trigger")
	player.tick(0.25, Vector2.ZERO, Vector2(400.0, 100.0), false, false, resolver)
	var old_health: float = player.health
	if not player.take_damage(12.0, Vector2(0.0, 100.0)) or player.health >= old_health:
		_fail("player damage was not applied")
	player.heal(5.0)
	if player.health <= old_health - 12.0:
		_fail("player heal was not applied")

func _test_drone_attack_and_damage() -> void:
	var drone = EnemyClass.create_drone(Vector2(300.0, 100.0), 1)
	var fired := false
	for index in range(90):
		var events: Dictionary = drone.tick(0.016, Vector2(100.0, 100.0), Vector2.ZERO, Callable(self, "_resolve"))
		if bool(events.get("shoot", false)):
			fired = true
		break
	if not fired:
		_fail("drone did not emit a projectile event")
	if not drone.take_damage(500.0, Vector2.LEFT) or drone.is_alive():
		_fail("drone death state failed")

func _test_charger_telegraph_and_recovery() -> void:
	var charger = EnemyClass.create_charger(Vector2(360.0, 100.0), 2)
	var telegraphed := false
	var recovered := false
	for index in range(180):
		charger.tick(0.016, Vector2(120.0, 100.0), Vector2.ZERO, Callable(self, "_resolve"))
		if charger.state == "TELEGRAPH":
			telegraphed = true
		if telegraphed and charger.state == "RECOVER":
			recovered = true
			break
	if not telegraphed:
		_fail("charger never entered telegraph state")
	if not recovered:
		_fail("charger never reached recover state")

func _resolve(position: Vector2) -> Vector2:
	return position

func _fail(message: String) -> void:
	failures.append(message)
