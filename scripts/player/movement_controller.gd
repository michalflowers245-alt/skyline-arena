class_name MovementController
extends Node

const CombatBalance = preload("res://scripts/combat/combat_balance.gd")

## High-mobility ground + air state machine (hero tactical shooter).

enum State {
	GROUND, SLIDE, CLIMB,
	TAKEOFF, RISE, GLIDE, FALL, LAND, HIT_STUN
}

signal state_changed(new_state: State)

var walk_speed: float = 5.5
var run_speed: float = 8.5
var air_speed: float = 7.5
var air_control: float = 0.35
var jump_velocity: float = 9.1
var slide_speed: float = 10.0
var slide_friction: float = 6.5
var slide_min_speed: float = 3.0
var climb_speed: float = 5.5
var climb_check_dist: float = 0.7
var gravity: float = 32.0
var accel_ground: float = 28.0
var accel_brake: float = 55.0
var decel_ground: float = 22.0

var state: State = State.GROUND
var wish_dir: Vector3 = Vector3.ZERO
var looking_yaw: float = 0.0
var want_jump: bool = false
var want_jet: bool = false ## hold for rise
var jet_impulse: bool = false ## just-pressed air boost
var want_slide: bool = false
var sprinting: bool = false
var slide_timer: float = 0.0
var climb_normal: Vector3 = Vector3.ZERO
var climb_height_accum: float = 0.0
var land_punch: float = 0.0
var body_lean: float = 0.0
var pitch_lean: float = 0.0
var last_land_impact: float = 0.0
var stun_t: float = 0.0
var land_t: float = 0.0
var climb_cd: float = 0.0
var wall_sep_t: float = 0.0
var _foot_t: float = 0.0


func _bus():
	## Prefer /root path so class_name scripts compile under `godot -s` (no autoload globals).
	return get_node_or_null("/root/AudioBus")


func _sfx(id: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	var b = _bus()
	if b:
		b.play(id, pitch, volume_db)

var jetpack: Jetpack = Jetpack.new()
var body: CharacterBody3D
var collision: CollisionShape3D
var standing_height: float = 1.8
var slide_height: float = 0.95
var eye_height: float = 1.55
var _prev_vel: Vector3 = Vector3.ZERO
var _was_airborne: bool = false
var _climb_start_y: float = 0.0


func setup(p_body: CharacterBody3D, p_collision: CollisionShape3D) -> void:
	body = p_body
	collision = p_collision
	walk_speed = CombatBalance.WALK_SPEED
	run_speed = CombatBalance.SPRINT_SPEED
	jump_velocity = CombatBalance.JUMP_VELOCITY


func set_legend(legend: Dictionary) -> void:
	jetpack.configure_for_legend(legend)


func apply_hit_stun(duration: float = -1.0) -> void:
	stun_t = duration if duration > 0.0 else CombatBalance.HIT_STUN_TIME
	_set_state(State.HIT_STUN)


func _set_state(s: State) -> void:
	if state == s:
		return
	state = s
	state_changed.emit(s)
	_apply_capsule_height(slide_height if s == State.SLIDE else standing_height)


func _apply_capsule_height(h: float) -> void:
	if collision == null or collision.shape == null:
		return
	var cap := collision.shape as CapsuleShape3D
	if cap == null:
		return
	cap.height = maxf(0.4, h - cap.radius * 2.0)
	collision.position.y = h * 0.5


func physics_tick(delta: float) -> void:
	if body == null:
		return
	climb_cd = maxf(0.0, climb_cd - delta)
	wall_sep_t = maxf(0.0, wall_sep_t - delta)

	var on_floor := body.is_on_floor()
	last_land_impact = 0.0
	if on_floor and _was_airborne:
		last_land_impact = absf(minf(_prev_vel.y, 0.0))
		if last_land_impact > 4.0:
			land_punch = minf(0.1, last_land_impact * 0.008)
			_sfx("land", clampf(0.85 + last_land_impact * 0.02, 0.85, 1.2), -3.0)
		if last_land_impact >= CombatBalance.LAND_HARD_SPEED:
			land_t = 0.45
			_set_state(State.LAND)
		elif state != State.HIT_STUN:
			_set_state(State.GROUND)
	_was_airborne = not on_floor

	# Fuel regen: ground after delay; tiny air trickle
	jetpack.tick_regen(delta, on_floor)

	_enforce_bounds(delta)

	if stun_t > 0.0:
		_set_state(State.HIT_STUN)
		_do_hit_stun(delta)
	elif want_slide and on_floor:
		land_t = 0.0
		if state != State.SLIDE:
			_begin_slide()
		_set_state(State.SLIDE)
		_do_slide(delta)
	elif land_t > 0.0 and on_floor:
		_set_state(State.LAND)
		_do_land(delta)
	elif on_floor:
		_set_state(State.GROUND)
		_do_ground(delta)
	else:
		_tick_air(delta)

	_clamp_speeds()
	_update_lean(delta)
	_prev_vel = body.velocity
	body.move_and_slide()
	# Separate from walls to reduce jitter
	if body.is_on_wall() and wall_sep_t <= 0.0:
		var n := body.get_wall_normal()
		body.velocity -= n * minf(body.velocity.dot(-n), 0.0)
		body.global_position += n * 0.02
		wall_sep_t = 0.05
	want_jump = false
	jet_impulse = false
	land_punch = maxf(0.0, land_punch - delta * 1.4)


func _tick_air(delta: float) -> void:
	# Climb attempt
	if climb_cd <= 0.0 and wish_dir.length() > 0.15 and _try_climb():
		if state != State.CLIMB:
			_climb_start_y = body.global_position.y
			climb_height_accum = 0.0
		_set_state(State.CLIMB)
		_do_climb(delta)
		return

	# Air jet impulse (double-jump style)
	if jet_impulse and jetpack.try_impulse(16.0):
		body.velocity.y = maxf(body.velocity.y, 0.0) + CombatBalance.JET_IMPULSE
		if wish_dir.length() > 0.1:
			body.velocity += wish_dir.normalized() * 4.0
		_set_state(State.RISE)
		_sfx("jet", 1.1, -4.0)

	var jet_force := jetpack.update_hold(delta, want_jet, false, wish_dir)
	if jetpack.active:
		_set_state(State.RISE)
		_do_rise(delta, jet_force)
		return

	# Enter glide from high fall
	if body.velocity.y < -CombatBalance.GLIDE_MIN_FALL and state != State.GLIDE:
		if state in [State.FALL, State.TAKEOFF, State.RISE]:
			_set_state(State.GLIDE)

	match state:
		State.TAKEOFF, State.RISE:
			if body.velocity.y <= 0.5:
				_set_state(State.FALL if body.velocity.y > -CombatBalance.GLIDE_MIN_FALL else State.GLIDE)
			_do_fall(delta, false)
		State.GLIDE:
			_do_glide(delta)
		_:
			if body.velocity.y > 0.5:
				_set_state(State.TAKEOFF)
			else:
				_set_state(State.FALL if body.velocity.y > -CombatBalance.GLIDE_MIN_FALL else State.GLIDE)
			if state == State.GLIDE:
				_do_glide(delta)
			else:
				_do_fall(delta, want_slide)


func _do_ground(delta: float) -> void:
	var speed := run_speed if sprinting else walk_speed
	var target := wish_dir * speed
	var flat := Vector3(body.velocity.x, 0.0, body.velocity.z)
	var accel := accel_ground
	if wish_dir.length() < 0.05:
		accel = decel_ground
	elif flat.length() > 0.3 and wish_dir.normalized().dot(flat.normalized()) < -0.1:
		accel = accel_brake
	body.velocity.x = move_toward(body.velocity.x, target.x, accel * delta)
	body.velocity.z = move_toward(body.velocity.z, target.z, accel * delta)
	# Footsteps — surface-aware (concrete / metal / wood / grass / water)
	var spd := Vector3(body.velocity.x, 0, body.velocity.z).length()
	if spd > 0.9:
		_foot_t -= delta * (spd / (1.45 if sprinting else 1.85))
		if _foot_t <= 0.0:
			_foot_t = 1.0
			var surf := _query_surface()
			var vol := -1.5 if sprinting else -3.5
			var b = _bus()
			if b and b.has_method("play_footstep"):
				b.play_footstep(surf, randf_range(0.88, 1.12), vol)
			elif b:
				b.play("footstep", randf_range(0.88, 1.12), vol)
	else:
		_foot_t = 0.25
	if want_jump:
		body.velocity.y = jump_velocity
		_set_state(State.TAKEOFF)
		_sfx("jump", 1.05, -3.0)
	else:
		body.velocity.y = 0.0


func _enforce_bounds(delta: float) -> void:
	var half := CombatBalance.ARENA_HALF
	var p := body.global_position
	# Soft push near walls so the edge feels solid
	var margin := 1.5
	for axis in ["x", "z"]:
		var v: float = p.x if axis == "x" else p.z
		if absf(v) > half - margin:
			var over := absf(v) - (half - margin)
			var push := -signf(v) * over * 18.0 * delta
			if axis == "x":
				body.velocity.x += push
				if absf(v) > half:
					body.global_position.x = clampf(p.x, -half, half)
					body.velocity.x *= 0.2
			else:
				body.velocity.z += push
				if absf(v) > half:
					body.global_position.z = clampf(p.z, -half, half)
					body.velocity.z *= 0.2
	if p.y < -2.0 or absf(p.x) > CombatBalance.WORLD_BOUNDS or absf(p.z) > CombatBalance.WORLD_BOUNDS:
		body.global_position = Vector3(clampf(p.x, -half + 1.0, half - 1.0), maxf(p.y, 2.5), clampf(p.z, -half + 1.0, half - 1.0))
		body.velocity = Vector3.ZERO


func _do_rise(delta: float, jet_force: Vector3) -> void:
	var g := gravity * 0.4
	body.velocity.y -= g * delta
	body.velocity += jet_force * delta
	if body.velocity.y > 12.0:
		body.velocity.y = move_toward(body.velocity.y, 12.0, 40.0 * delta)
	# Soft ceiling instead of hard cut
	if body.global_position.y > CombatBalance.SOFT_CEILING_Y and body.velocity.y > 0.0:
		body.velocity.y = minf(body.velocity.y, 2.0)
		body.velocity.y *= 0.35
	var target := wish_dir * (air_speed + 3.0)
	body.velocity.x = move_toward(body.velocity.x, target.x, 14.0 * air_control * delta)
	body.velocity.z = move_toward(body.velocity.z, target.z, 14.0 * air_control * delta)
	if want_slide:
		_air_brake(delta)
	if Engine.get_physics_frames() % 4 == 0:
		_sfx("jet", randf_range(0.9, 1.15), -9.0)


func _do_glide(delta: float) -> void:
	body.velocity.y -= gravity * CombatBalance.GLIDE_GRAVITY_MULT * delta
	# Terminal glide sink
	if body.velocity.y < -7.0:
		body.velocity.y = move_toward(body.velocity.y, -7.0, 20.0 * delta)
	var target := wish_dir * (air_speed + 2.0)
	body.velocity.x = move_toward(body.velocity.x, target.x, 10.0 * air_control * delta)
	body.velocity.z = move_toward(body.velocity.z, target.z, 10.0 * air_control * delta)
	# Dive cancels glide
	if want_slide:
		_set_state(State.FALL)
		body.velocity.y -= 4.0 * delta * 10.0
	# Optional hold jet to re-enter rise
	if want_jet and jetpack.can_jet():
		_set_state(State.RISE)


func _do_fall(delta: float, brake: bool) -> void:
	body.velocity.y -= gravity * delta
	body.velocity.x = move_toward(body.velocity.x, wish_dir.x * air_speed, accel_ground * air_control * 0.4 * delta)
	body.velocity.z = move_toward(body.velocity.z, wish_dir.z * air_speed, accel_ground * air_control * 0.4 * delta)
	if brake:
		_air_brake(delta)


func _do_land(delta: float) -> void:
	land_t -= delta
	body.velocity.x = move_toward(body.velocity.x, 0.0, decel_ground * 1.5 * delta)
	body.velocity.z = move_toward(body.velocity.z, 0.0, decel_ground * 1.5 * delta)
	body.velocity.y = 0.0
	if land_t <= 0.0:
		_set_state(State.GROUND)


func _do_hit_stun(delta: float) -> void:
	stun_t -= delta
	body.velocity.y -= gravity * delta
	body.velocity.x = move_toward(body.velocity.x, 0.0, 20.0 * delta)
	body.velocity.z = move_toward(body.velocity.z, 0.0, 20.0 * delta)
	if stun_t <= 0.0:
		_set_state(State.FALL if not body.is_on_floor() else State.GROUND)


func _begin_slide() -> void:
	slide_timer = CombatBalance.SLIDE_TIME
	var forward := -Vector3(sin(looking_yaw), 0.0, cos(looking_yaw))
	if wish_dir.length() > 0.1:
		forward = wish_dir.normalized()
	var horiz := Vector3(body.velocity.x, 0, body.velocity.z).length()
	var boost := maxf(slide_speed, horiz * 0.85 + (2.5 if sprinting else 0.0))
	boost = minf(boost, CombatBalance.MAX_SLIDE_SPEED)
	body.velocity.x = forward.x * boost
	body.velocity.z = forward.z * boost
	_sfx("slide", 0.95, -4.0)


func _do_slide(delta: float) -> void:
	slide_timer -= delta
	# Slope influence via floor normal
	var friction := slide_friction
	if body.is_on_floor():
		var n := body.get_floor_normal()
		var slope := 1.0 - n.y # 0 flat, higher = steeper
		var downhill := Vector3(n.x, 0, n.z)
		if downhill.length() > 0.05:
			downhill = downhill.normalized()
			# Moving with slope = accelerate; against = decelerate
			var along := Vector3(body.velocity.x, 0, body.velocity.z).normalized().dot(downhill)
			if along > 0.2:
				friction = maxf(1.5, friction - slope * 8.0)
				body.velocity += downhill * (slope * 14.0 * delta)
			elif along < -0.2:
				friction += slope * 10.0
	body.velocity.y = 0.0
	body.velocity.x = move_toward(body.velocity.x, 0.0, friction * delta)
	body.velocity.z = move_toward(body.velocity.z, 0.0, friction * delta)
	if wish_dir.length() > 0.1:
		var steer := wish_dir.normalized() * 6.0
		body.velocity.x = move_toward(body.velocity.x, body.velocity.x * 0.9 + steer.x, 18.0 * delta)
		body.velocity.z = move_toward(body.velocity.z, body.velocity.z * 0.9 + steer.z, 18.0 * delta)
	if want_jump:
		body.velocity.y = jump_velocity * 1.05
		body.velocity += -Vector3(sin(looking_yaw), 0, cos(looking_yaw)) * 3.5
		want_slide = false
		_set_state(State.TAKEOFF)
		_sfx("jump", 1.15, -1.0)
	elif slide_timer <= 0.0 or Vector3(body.velocity.x, 0, body.velocity.z).length() < slide_min_speed:
		want_slide = false
		_set_state(State.GROUND)
	elif not want_slide:
		# Early cancel: keep momentum into sprint instead of hard brake
		want_slide = false
		sprinting = true
		var horiz := Vector3(body.velocity.x, 0, body.velocity.z)
		var keep := minf(horiz.length(), run_speed * 1.15)
		if horiz.length() > 0.1:
			horiz = horiz.normalized() * keep
			body.velocity.x = horiz.x
			body.velocity.z = horiz.z
		_set_state(State.GROUND)


func _air_brake(delta: float) -> void:
	body.velocity.x = move_toward(body.velocity.x, 0.0, 50.0 * delta)
	body.velocity.z = move_toward(body.velocity.z, 0.0, 50.0 * delta)
	body.velocity.y = move_toward(body.velocity.y, maxf(body.velocity.y, -3.0), 18.0 * delta)


func _try_climb() -> bool:
	var space := body.get_world_3d().direct_space_state
	var dir := wish_dir.normalized()
	if dir.length() < 0.1:
		return false
	var from := body.global_position + Vector3.UP * 0.55
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * climb_check_dist)
	q.collision_mask = 1
	q.exclude = [body.get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return false
	# Must have clear ledge within climb height band
	var top_from: Vector3 = body.global_position + Vector3.UP * CombatBalance.CLIMB_MAX_H
	var q2 := PhysicsRayQueryParameters3D.create(top_from, top_from + dir * climb_check_dist)
	q2.collision_mask = 1
	q2.exclude = [body.get_rid()]
	if not space.intersect_ray(q2).is_empty():
		return false
	# Ledge height probe
	var ledge_from: Vector3 = body.global_position + dir * 0.55 + Vector3.UP * CombatBalance.CLIMB_MAX_H
	var q3 := PhysicsRayQueryParameters3D.create(ledge_from, ledge_from + Vector3.DOWN * (CombatBalance.CLIMB_MAX_H + 0.5))
	q3.collision_mask = 1
	q3.exclude = [body.get_rid()]
	var ledge := space.intersect_ray(q3)
	if ledge.is_empty():
		return false
	var ledge_h: float = ledge.position.y - body.global_position.y
	if ledge_h < CombatBalance.CLIMB_MIN_H * 0.45 or ledge_h > CombatBalance.CLIMB_MAX_H:
		return false
	climb_normal = hit.normal
	return true


func _do_climb(delta: float) -> void:
	climb_height_accum = body.global_position.y - _climb_start_y
	if climb_height_accum > CombatBalance.CLIMB_MAX_H:
		climb_cd = 0.35
		_set_state(State.FALL)
		body.velocity = -climb_normal * 2.0 + Vector3.UP * 2.0
		return
	body.velocity = Vector3.UP * climb_speed - climb_normal * 1.2
	if want_jump:
		body.velocity = (-climb_normal + Vector3.UP).normalized() * jump_velocity
		climb_cd = 0.25
		_set_state(State.TAKEOFF)
	elif wish_dir.length() < 0.05:
		climb_cd = 0.2
		_set_state(State.FALL)


func _clamp_speeds() -> void:
	var flat := Vector3(body.velocity.x, 0, body.velocity.z)
	var max_h: float = CombatBalance.MAX_GROUND_SPEED
	if state == State.SLIDE:
		max_h = CombatBalance.MAX_SLIDE_SPEED
	elif state == State.RISE or state == State.GLIDE or state == State.FALL or state == State.TAKEOFF:
		max_h = CombatBalance.MAX_AIR_SPEED
	if flat.length() > max_h:
		flat = flat.normalized() * max_h
		body.velocity.x = flat.x
		body.velocity.z = flat.z


func _query_surface() -> String:
	## Ray down to read StaticBody meta "surface" (concrete/metal/wood/grass/water).
	if body == null or body.get_world_3d() == null:
		return "concrete"
	var space := body.get_world_3d().direct_space_state
	var from := body.global_position + Vector3(0, 0.4, 0)
	var to := body.global_position + Vector3(0, -1.2, 0)
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = 1
	q.exclude = [body.get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return "concrete"
	var col = hit.get("collider")
	while col:
		if col.has_meta("surface"):
			return str(col.get_meta("surface"))
		col = col.get_parent() if col is Node else null
	return "concrete"


func _update_lean(delta: float) -> void:
	var flat := Vector3(body.velocity.x, 0.0, body.velocity.z)
	var right := Vector3(cos(looking_yaw), 0.0, -sin(looking_yaw))
	var lateral := flat.dot(right)
	var target_lean := clampf(lateral * 0.03, -0.45, 0.45)
	if state == State.RISE or state == State.GLIDE or state == State.FALL:
		target_lean *= 1.2
	body_lean = lerpf(body_lean, target_lean, 1.0 - exp(-delta * 10.0))
	var vy_acc := (body.velocity.y - _prev_vel.y) / maxf(delta, 0.001)
	pitch_lean = lerpf(pitch_lean, clampf(-vy_acc * 0.006 - body.velocity.y * 0.008, -0.3, 0.3), 1.0 - exp(-delta * 8.0))


## Legacy alias used by some scripts checking jetpack.active / State.JET
func is_airborne_combat() -> bool:
	return state in [State.TAKEOFF, State.RISE, State.GLIDE, State.FALL, State.HIT_STUN]
