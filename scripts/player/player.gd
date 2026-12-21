class_name FacilityPlayer
extends RefCounted

## Logical player state for Facility Escape.
##
## This class deliberately has no scene-node or physics dependencies. The
## owning game loop supplies a collision resolver to `tick()`. That resolver
## receives the proposed position and should return the safe/resolved position.

# Movement is expressed in the logical world, before any isometric rendering
# or camera transform is applied.
const DEFAULT_MAX_HEALTH: float = 100.0
const MOVE_SPEED: float = 230.0
const MOVE_ACCELERATION: float = 1800.0
const MOVE_DECELERATION: float = 2400.0

# Dash tuning is intentionally short and responsive for room-to-room combat.
const DASH_SPEED: float = 760.0
const DASH_DURATION: float = 0.13
const DASH_COOLDOWN_DURATION: float = 0.70
const DASH_INVULNERABILITY_DURATION: float = 0.18

const DAMAGE_INVULNERABILITY_DURATION: float = 0.16
const HIT_KNOCKBACK_SPEED: float = 110.0

const FIRE_INTERVAL: float = 0.16
const MUZZLE_OFFSET: float = 18.0
const MUZZLE_FLASH_DURATION: float = 0.06
const RECOIL_DURATION: float = 0.08

const DIRECTION_EPSILON_SQUARED: float = 0.0001


# Public state consumed by the future main loop and presentation systems.
var position: Vector2 = Vector2.ZERO
var velocity: Vector2 = Vector2.ZERO
var health: float = DEFAULT_MAX_HEALTH
var max_health: float = DEFAULT_MAX_HEALTH
var fire_cooldown: float = 0.0
var dash_cooldown: float = 0.0
var invulnerable_time: float = 0.0
var facing: Vector2 = Vector2.RIGHT
var muzzle_flash_time: float = 0.0
var recoil_time: float = 0.0


# Internal dash state is kept separate from public velocity so normal movement
# can resume smoothly as soon as the dash finishes.
var _dash_time: float = 0.0
var _dash_direction: Vector2 = Vector2.RIGHT


## Restore the player to a clean starting state.
func reset(start_pos: Vector2) -> void:
	position = start_pos
	velocity = Vector2.ZERO
	health = max_health
	fire_cooldown = 0.0
	dash_cooldown = 0.0
	invulnerable_time = 0.0
	facing = Vector2.RIGHT
	muzzle_flash_time = 0.0
	recoil_time = 0.0
	_dash_time = 0.0
	_dash_direction = Vector2.RIGHT


## Advance movement, combat timers, and input-driven actions by `delta` seconds.
##
## `collision_fn` may be an empty Callable when no collision handling is
## needed. When valid, it is called as:
##
##     collision_fn.call(proposed_position: Vector2) -> Vector2
##
## The returned position is used as the player's resolved position. A callback
## can therefore clamp against walls, slide along obstacles, or simply return
## the proposed position when no collision occurs.
##
## The returned event dictionary always contains:
##   - `fire`: whether a shot was emitted this tick.
##   - `fire_origin`: the logical muzzle position, or `Vector2.ZERO` otherwise.
##   - `fire_direction`: the normalized aim direction.
##   - `dash`: whether a dash started this tick.
func tick(
	delta: float,
	move_input: Vector2,
	aim_world: Vector2,
	fire_held: bool,
	dash_pressed: bool,
	collision_fn: Callable
) -> Dictionary:
	var step: float = maxf(delta, 0.0)
	_update_timers(step)
	_update_facing(aim_world)

	var events: Dictionary = {
		"fire": false,
		"fire_origin": Vector2.ZERO,
		"fire_direction": facing,
		"dash": false,
	}

	# A dead player cannot move or start new actions. Keep the state inert so a
	# caller can continue ticking the object while a death/game-over flow runs.
	if is_dead():
		velocity = Vector2.ZERO
		_dash_time = 0.0
		return events

	var limited_input: Vector2 = _limit_move_input(move_input)

	if dash_pressed and _dash_time <= 0.0 and dash_cooldown <= 0.0:
		var dash_direction: Vector2 = limited_input
		if dash_direction.length_squared() <= DIRECTION_EPSILON_SQUARED:
			dash_direction = facing
		_begin_dash(_normalized_or_right(dash_direction))
		events["dash"] = true

	# A large frame step can span the end of a dash. Consume only the active
	# dash portion first, then let normal movement use any time left over.
	var remaining_step: float = step
	if _dash_time > 0.0 and remaining_step > 0.0:
		var dash_step: float = minf(remaining_step, _dash_time)
		velocity = _dash_direction * DASH_SPEED
		_apply_motion(velocity * dash_step, collision_fn)
		_dash_time = maxf(_dash_time - dash_step, 0.0)
		remaining_step -= dash_step

	if remaining_step > 0.0 and _dash_time <= 0.0:
		_apply_normal_movement(limited_input, remaining_step, collision_fn)

	if fire_held and fire_cooldown <= 0.0:
		events["fire"] = true
		events["fire_origin"] = position + facing * MUZZLE_OFFSET
		events["fire_direction"] = facing
		fire_cooldown = FIRE_INTERVAL
		muzzle_flash_time = MUZZLE_FLASH_DURATION
		recoil_time = RECOIL_DURATION

	return events


## Apply damage unless the player is dead or currently invulnerable.
##
## A successful hit starts a short hit-protection window and adds a small
## source-relative impulse. Dash invulnerability uses the same public timer.
func take_damage(amount: float, source_position: Vector2) -> bool:
	if amount <= 0.0 or is_dead() or invulnerable_time > 0.0:
		return false

	health = maxf(health - amount, 0.0)
	invulnerable_time = maxf(invulnerable_time, DAMAGE_INVULNERABILITY_DURATION)

	var away_from_source: Vector2 = position - source_position
	if away_from_source.length_squared() > DIRECTION_EPSILON_SQUARED:
		var knockback_direction: Vector2 = away_from_source.normalized()
		facing = knockback_direction
		velocity += knockback_direction * HIT_KNOCKBACK_SPEED

	if is_dead():
		velocity = Vector2.ZERO
		_dash_time = 0.0

	return true


## Restore health without exceeding max_health. Healing never resurrects a
## dead player; call reset() to begin a new run.
func heal(amount: float) -> void:
	if amount <= 0.0 or is_dead():
		return
	health = minf(health + amount, max_health)


func is_dead() -> bool:
	return health <= 0.0


func get_health_ratio() -> float:
	if max_health <= 0.0:
		return 0.0
	return clampf(health / max_health, 0.0, 1.0)


func _update_timers(delta: float) -> void:
	fire_cooldown = maxf(fire_cooldown - delta, 0.0)
	dash_cooldown = maxf(dash_cooldown - delta, 0.0)
	invulnerable_time = maxf(invulnerable_time - delta, 0.0)
	muzzle_flash_time = maxf(muzzle_flash_time - delta, 0.0)
	recoil_time = maxf(recoil_time - delta, 0.0)


func _update_facing(aim_world: Vector2) -> void:
	var aim_direction: Vector2 = aim_world - position
	if aim_direction.length_squared() > DIRECTION_EPSILON_SQUARED:
		facing = aim_direction.normalized()


func _limit_move_input(move_input: Vector2) -> Vector2:
	# Preserve analog magnitude while preventing diagonal input from exceeding
	# the intended maximum speed.
	if move_input.length_squared() > 1.0:
		return move_input.normalized()
	return move_input


func _begin_dash(direction: Vector2) -> void:
	_dash_direction = _normalized_or_right(direction)
	_dash_time = DASH_DURATION
	dash_cooldown = DASH_COOLDOWN_DURATION
	invulnerable_time = maxf(invulnerable_time, DASH_INVULNERABILITY_DURATION)


func _apply_normal_movement(move_input: Vector2, delta: float, collision_fn: Callable) -> void:
	var target_velocity: Vector2 = move_input * MOVE_SPEED
	var response: float = MOVE_ACCELERATION
	if target_velocity.length_squared() <= DIRECTION_EPSILON_SQUARED:
		response = MOVE_DECELERATION
	velocity = velocity.move_toward(target_velocity, response * delta)
	_apply_motion(velocity * delta, collision_fn)


func _apply_motion(motion: Vector2, collision_fn: Callable) -> void:
	if motion.length_squared() <= DIRECTION_EPSILON_SQUARED:
		return

	var proposed_position: Vector2 = position + motion
	if not collision_fn.is_valid():
		position = proposed_position
		return

	var resolved_position: Variant = collision_fn.call(proposed_position)
	if resolved_position is Vector2:
		position = resolved_position
	else:
		# A resolver that does not return a Vector2 cannot safely replace the
		# logical position, so preserve the normal movement as a fallback.
		position = proposed_position


func _normalized_or_right(direction: Vector2) -> Vector2:
	if direction.length_squared() <= DIRECTION_EPSILON_SQUARED:
		return Vector2.RIGHT
	return direction.normalized()
