class_name FacilityEnemy
extends RefCounted

## Lightweight enemy simulation for Facility Escape.
##
## This class deliberately has no Node, scene, or asset dependencies. A caller
## owns the visual representation and consumes the events returned by tick().
## If supplied, collision_fn is called as collision_fn.call(desired_position)
## and may return a resolved Vector2. Returning nil leaves the desired position
## unchanged, which also makes a side-effect-only callback safe to use.

const TYPE_DRONE := "drone"
const TYPE_CHARGER := "charger"

const STATE_IDLE := "IDLE"
const STATE_APPROACH := "APPROACH"
const STATE_STRAFE := "STRAFE"
const STATE_TELEGRAPH := "TELEGRAPH"
const STATE_CHARGE := "CHARGE"
const STATE_RECOVER := "RECOVER"
const STATE_DEAD := "DEAD"

const DRONE_DETECT_RANGE := 560.0
const DRONE_PREFERRED_DISTANCE := 260.0
const DRONE_DISTANCE_TOLERANCE := 34.0
const DRONE_SPEED := 150.0
const DRONE_SHOT_INTERVAL := 1.05
const DRONE_PROJECTILE_LEAD := 0.18

const CHARGER_DETECT_RANGE := 520.0
const CHARGER_TELEGRAPH_DISTANCE := 255.0
const CHARGER_TELEGRAPH_DURATION := 0.75
const CHARGER_CHARGE_SPEED := 660.0
const CHARGER_CHARGE_DURATION := 0.46
const CHARGER_CHARGE_DISTANCE := 340.0
const CHARGER_RECOVER_DURATION := 0.70
const CHARGER_HIT_DISTANCE := 24.0

const DRONE_MAX_HEALTH := 36.0
const CHARGER_MAX_HEALTH := 76.0
const DRONE_RADIUS := 14.0
const CHARGER_RADIUS := 18.0
const HURT_FLASH_DURATION := 0.12
const DEATH_DURATION := 0.35

# Public simulation properties.
var enemy_type: String = TYPE_DRONE
var position: Vector2 = Vector2.ZERO
var velocity: Vector2 = Vector2.ZERO
var health: float = DRONE_MAX_HEALTH
var max_health: float = DRONE_MAX_HEALTH
var radius: float = DRONE_RADIUS
var state: String = STATE_IDLE
var state_time: float = 0.0
var attack_cooldown: float = 0.0
var telegraph_time: float = CHARGER_TELEGRAPH_DURATION
var hurt_flash: float = 0.0
var death_time: float = 0.0
var dead: bool = false
var id: int = -1

var _strafe_sign: float = 1.0
var _charge_direction: Vector2 = Vector2.RIGHT
var _charge_distance: float = 0.0
var _charge_hit_reported: bool = false
var _death_event_pending: bool = false


static func create_drone(pos: Vector2, id: int) -> FacilityEnemy:
	var enemy := FacilityEnemy.new()
	enemy.reset(pos, TYPE_DRONE, id)
	return enemy


static func create_charger(pos: Vector2, id: int) -> FacilityEnemy:
	var enemy := FacilityEnemy.new()
	enemy.reset(pos, TYPE_CHARGER, id)
	return enemy


## Reinitializes this object so instances can be pooled and reused.
func reset(pos: Vector2, type: String, id: int) -> void:
	var normalized_type := type.to_lower()
	enemy_type = TYPE_CHARGER if normalized_type == TYPE_CHARGER else TYPE_DRONE
	self.id = id
	position = pos
	velocity = Vector2.ZERO
	state = STATE_IDLE
	state_time = 0.0
	attack_cooldown = 0.0
	telegraph_time = CHARGER_TELEGRAPH_DURATION
	hurt_flash = 0.0
	death_time = 0.0
	dead = false
	_death_event_pending = false
	_charge_direction = Vector2.RIGHT
	_charge_distance = 0.0
	_charge_hit_reported = false
	_strafe_sign = -1.0 if abs(id) % 2 == 0 else 1.0

	if enemy_type == TYPE_CHARGER:
		max_health = CHARGER_MAX_HEALTH
		health = CHARGER_MAX_HEALTH
		radius = CHARGER_RADIUS
	else:
		max_health = DRONE_MAX_HEALTH
		health = DRONE_MAX_HEALTH
		radius = DRONE_RADIUS


## Advances the enemy and returns gameplay events for this frame.
##
## The returned dictionary always contains the same keys:
## shoot, projectile_origin, projectile_direction, impact, charge_started,
## and died. Projectile direction is normalized when shoot is true.
func tick(delta: float, player_pos: Vector2, player_velocity: Vector2, collision_fn: Callable) -> Dictionary:
	var events := _empty_events()
	var step := maxf(delta, 0.0)

	hurt_flash = maxf(hurt_flash - step, 0.0)
	attack_cooldown = maxf(attack_cooldown - step, 0.0)

	if dead:
		state_time += step
		death_time = maxf(death_time - step, 0.0)
		events["died"] = _death_event_pending
		_death_event_pending = false
		return events

	state_time += step
	if enemy_type == TYPE_CHARGER:
		_tick_charger(step, player_pos, player_velocity, collision_fn, events)
	else:
		_tick_drone(step, player_pos, player_velocity, collision_fn, events)

	return events


## Applies damage and a small physical shove. Returns false for invalid or
## already-dead hits; all living states, including charger RECOVER, are hurt.
func take_damage(amount: float, hit_direction: Vector2) -> bool:
	if dead or amount <= 0.0:
		return false

	health = maxf(health - amount, 0.0)
	hurt_flash = HURT_FLASH_DURATION
	if hit_direction.length_squared() > 0.0001:
		velocity += hit_direction.normalized() * (115.0 if enemy_type == TYPE_DRONE else 85.0)

	if health <= 0.0:
		dead = true
		state = STATE_DEAD
		state_time = 0.0
		death_time = DEATH_DURATION
		velocity = Vector2.ZERO
		_death_event_pending = true

	return true


func is_alive() -> bool:
	return not dead and health > 0.0


func get_health_ratio() -> float:
	if max_health <= 0.0:
		return 0.0
	return clampf(health / max_health, 0.0, 1.0)


func preferred_draw_color() -> Color:
	if dead:
		return Color(0.22, 0.24, 0.29, 1.0)
	if hurt_flash > 0.0:
		return Color(1.0, 0.95, 0.78, 1.0)
	if enemy_type == TYPE_CHARGER:
		return Color(1.0, 0.34, 0.14, 1.0)
	return Color(0.25, 0.82, 1.0, 1.0)


func get_state_label() -> String:
	return state


func _tick_drone(step: float, player_pos: Vector2, player_velocity: Vector2, collision_fn: Callable, events: Dictionary) -> void:
	var to_player := player_pos - position
	var distance := to_player.length()
	if distance > DRONE_DETECT_RANGE:
		_set_state(STATE_IDLE)
		_apply_motion(Vector2.ZERO, step, collision_fn)
		return

	var direction_to_player := Vector2.ZERO
	if distance > 0.001:
		direction_to_player = to_player / distance

	var radial_amount := clampf((distance - DRONE_PREFERRED_DISTANCE) / 100.0, -1.0, 1.0)
	var tangent := Vector2(-direction_to_player.y, direction_to_player.x) * _strafe_sign
	var desired_direction := direction_to_player * radial_amount + tangent * 0.92
	if desired_direction.length_squared() > 0.0001:
		desired_direction = desired_direction.normalized()

	if distance > DRONE_PREFERRED_DISTANCE + DRONE_DISTANCE_TOLERANCE:
		_set_state(STATE_APPROACH)
	elif distance < DRONE_PREFERRED_DISTANCE - DRONE_DISTANCE_TOLERANCE:
		_set_state(STATE_APPROACH)
	else:
		_set_state(STATE_STRAFE)
	_apply_motion(desired_direction * DRONE_SPEED, step, collision_fn)

	if attack_cooldown <= 0.0:
		var aim_point := player_pos + player_velocity * DRONE_PROJECTILE_LEAD
		var projectile_direction := aim_point - position
		if projectile_direction.length_squared() <= 0.0001:
			projectile_direction = Vector2.RIGHT
		else:
			projectile_direction = projectile_direction.normalized()
		events["shoot"] = true
		events["projectile_origin"] = position + projectile_direction * (radius + 5.0)
		events["projectile_direction"] = projectile_direction
		attack_cooldown = DRONE_SHOT_INTERVAL


func _tick_charger(step: float, player_pos: Vector2, player_velocity: Vector2, collision_fn: Callable, events: Dictionary) -> void:
	var to_player := player_pos - position
	var distance := to_player.length()

	if state != STATE_CHARGE and state != STATE_TELEGRAPH and state != STATE_RECOVER and distance > CHARGER_DETECT_RANGE:
		_set_state(STATE_IDLE)
		_apply_motion(Vector2.ZERO, step, collision_fn)
		return

	match state:
		STATE_IDLE:
			_apply_motion(Vector2.ZERO, step, collision_fn)
			if distance <= CHARGER_DETECT_RANGE:
				_set_state(STATE_APPROACH)

		STATE_APPROACH:
			if distance <= CHARGER_TELEGRAPH_DISTANCE:
				_set_state(STATE_TELEGRAPH)
				_charge_direction = _direction_to_player(player_pos, player_velocity)
				_apply_motion(Vector2.ZERO, step, collision_fn)
			else:
				_apply_motion(_direction_to_player(player_pos, Vector2.ZERO) * CHARGER_CHARGE_SPEED * 0.58, step, collision_fn)

		STATE_TELEGRAPH:
			# Keep facing the player during the warning, then lock this direction
			# when the charge begins so the attack can be dodged.
			_charge_direction = _direction_to_player(player_pos, player_velocity)
			_apply_motion(Vector2.ZERO, step, collision_fn)
			if state_time >= maxf(telegraph_time, 0.01):
				_set_state(STATE_CHARGE)
				_charge_direction = _direction_to_player(player_pos, player_velocity)
				_charge_distance = 0.0
				_charge_hit_reported = false
				events["charge_started"] = true

		STATE_CHARGE:
			var previous_position := position
			_apply_motion(_charge_direction * CHARGER_CHARGE_SPEED, step, collision_fn)
			_charge_distance += previous_position.distance_to(position)
			var crossed_player := _segment_distance_to_point(previous_position, position, player_pos) <= CHARGER_HIT_DISTANCE
			if crossed_player and not _charge_hit_reported:
				events["impact"] = true
				_charge_hit_reported = true
				_set_state(STATE_RECOVER)
				_apply_motion(Vector2.ZERO, 0.0, collision_fn)
			elif state_time >= CHARGER_CHARGE_DURATION or _charge_distance >= CHARGER_CHARGE_DISTANCE:
				_set_state(STATE_RECOVER)
				_apply_motion(Vector2.ZERO, step, collision_fn)

		STATE_RECOVER:
			_apply_motion(Vector2.ZERO, step, collision_fn)
			if state_time >= CHARGER_RECOVER_DURATION:
				if distance <= CHARGER_DETECT_RANGE:
					_set_state(STATE_APPROACH)
				else:
					_set_state(STATE_IDLE)

		STATE_DEAD:
			# Defensive branch for callers that change state directly.
			dead = true

		_:
			_set_state(STATE_IDLE)
			_apply_motion(Vector2.ZERO, step, collision_fn)


func _direction_to_player(player_pos: Vector2, player_velocity: Vector2) -> Vector2:
	var target := player_pos + player_velocity * 0.16
	var direction := target - position
	if direction.length_squared() <= 0.0001:
		if _charge_direction.length_squared() > 0.0001:
			return _charge_direction.normalized()
		return Vector2.RIGHT
	return direction.normalized()


func _apply_motion(desired_velocity: Vector2, step: float, collision_fn: Callable) -> void:
	velocity = desired_velocity
	if step <= 0.0:
		return

	var old_position := position
	var desired_position := position + velocity * step
	position = _resolve_collision(desired_position, collision_fn)
	if step > 0.0:
		var actual_velocity := (position - old_position) / step
		# A resolver that blocks movement should also stop the reported velocity;
		# otherwise the next consumer could mistake it for continued motion.
		if actual_velocity.length_squared() <= 0.0001 and velocity.length_squared() > 0.0001:
			velocity = Vector2.ZERO


func _resolve_collision(desired_position: Vector2, collision_fn: Callable) -> Vector2:
	if not collision_fn.is_valid():
		return desired_position

	var result: Variant = collision_fn.call(desired_position)
	if result is Vector2:
		return result
	if result is Dictionary:
		var resolved_position: Variant = result.get("position", null)
		if resolved_position is Vector2:
			return resolved_position
	# A callback may be used only for side effects or inspection. In that case,
	# preserving the requested position is the least surprising fallback.
	return desired_position


func _segment_distance_to_point(segment_start: Vector2, segment_end: Vector2, point: Vector2) -> float:
	var segment := segment_end - segment_start
	var segment_length_squared := segment.length_squared()
	if segment_length_squared <= 0.0001:
		return segment_start.distance_to(point)
	var projection := clampf((point - segment_start).dot(segment) / segment_length_squared, 0.0, 1.0)
	return segment_start.lerp(segment_end, projection).distance_to(point)


func _set_state(next_state: String) -> void:
	if state == next_state:
		return
	state = next_state
	state_time = 0.0


func _empty_events() -> Dictionary:
	return {
		"shoot": false,
		"projectile_origin": position,
		"projectile_direction": Vector2.ZERO,
		"impact": false,
		"charge_started": false,
		"died": false,
	}
