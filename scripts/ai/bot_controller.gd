extends CharacterBody3D

const CombatBalance = preload("res://scripts/combat/combat_balance.gd")

## Mobile arena bot: patrol, cover, chase, slide/jet, burst fire.

const CharacterMeshBuilderScript = preload("res://scripts/player/character_mesh_builder.gd")
const AssetLibraryScript = preload("res://scripts/render/asset_library.gd")

enum AIState { PATROL, DETECT, COVER, SHOOT, CHASE, SEARCH, RETREAT, DEAD }

@export var bot_name: String = "Bot"
@onready var mesh: MeshInstance3D = $MeshInstance3D
@onready var collision: CollisionShape3D = $CollisionShape3D
@onready var aim_origin: Marker3D = $AimOrigin

var movement: MovementController
var weapons: WeaponController
var hp_comp: HealthComponent

var team: int = GameState.TEAM_ENEMY
var target: Node3D
var think_t: float = 0.0
var revealed_t: float = 0.0
var legend_id: String = "striker"
var yaw: float = 0.0
var pitch: float = 0.0
var fake_camera: Camera3D
var _ready_done: bool = false
var _visual: Node3D

var ai: AIState = AIState.PATROL
var _reaction_left: float = 0.0
var _burst_left: int = 0
var _burst_cd: float = 0.0
var _strafe_sign: float = 1.0
var _strafe_flip_t: float = 0.0
var _cover_t: float = 0.0
var _last_seen: Vector3 = Vector3.ZERO
var _has_last_seen: bool = false
var _aim_yaw: float = 0.0
var _aim_pitch: float = 0.0
var _spawn_protect_t: float = 0.0
var _search_t: float = 0.0
var _patrol_yaw: float = 0.0
var _flinch_t: float = 0.0
var _last_hit_dir: Vector3 = Vector3.FORWARD
var force_easy: bool = false ## training bots: ignore global difficulty
var pressure_phase: int = 0 ## 0 early / 1 mid / 2 late — set by match_manager

const CombatFxScript = preload("res://scripts/fx/combat_fx.gd")
const COVER_SPOTS: Array[Vector3] = [
	Vector3(-6, 1.0, 8), Vector3(6, 1.0, -8), Vector3(-10, 1.0, -4),
	Vector3(10, 1.0, 4), Vector3(0, 1.0, 12), Vector3(0, 1.0, -12),
	Vector3(-16, 1.0, 10), Vector3(16, 1.0, -10),
]


func _ready() -> void:
	add_to_group("combatants")
	add_to_group("bots")

	movement = MovementController.new()
	movement.name = "Movement"
	weapons = WeaponController.new()
	weapons.name = "Weapons"
	hp_comp = HealthComponent.new()
	hp_comp.name = "Health"
	add_child(movement)
	add_child(weapons)
	add_child(hp_comp)

	fake_camera = Camera3D.new()
	fake_camera.name = "BotAimCam"
	aim_origin.add_child(fake_camera)

	var keys: Array = GameState.legends.keys()
	legend_id = keys[randi() % keys.size()]
	var legend: Dictionary = GameState.get_legend(legend_id)

	movement.setup(self, collision)
	movement.set_legend(legend)
	movement.run_speed = CombatBalance.SPRINT_SPEED * 0.95
	movement.walk_speed = CombatBalance.WALK_SPEED
	hp_comp.setup(self, team, legend)
	hp_comp.give_armor(CombatBalance.ARMOR_DEFAULT_ARENA)
	hp_comp.died.connect(_on_died)
	hp_comp.downed.connect(_on_downed)
	weapons.setup(self, fake_camera, team)
	weapons.select(0)

	mesh.visible = false
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	# The public snapshot uses the original procedural character builder.
	if AssetLibraryScript.attach_bot_character(_visual) == null:
		CharacterMeshBuilderScript.build(_visual, legend.get("color", Color(0.8, 0.2, 0.2)))
	var hand: Node3D = AssetLibraryScript.find_bot_weapon_hand(_visual)
	AssetLibraryScript.attach_world_gun(hand, "ar")

	think_t = randf()
	_strafe_sign = 1.0 if randf() > 0.5 else -1.0
	_spawn_protect_t = 1.2
	_patrol_yaw = randf() * TAU
	_ready_done = true


func get_team() -> int:
	return team


func apply_damage(amount: float, from: Node = null, headshot: bool = false, armor_pen: float = 0.5) -> void:
	if hp_comp == null or _spawn_protect_t > 0.0:
		return
	hp_comp.apply_damage(amount, from, headshot, armor_pen)
	if from is Node3D:
		target = from as Node3D
		_reaction_left = maxf(_reaction_left, 0.28) # flinch delay — never snap to laser return fire
		ai = AIState.DETECT
		if _last_hit_dir.length() < 0.05:
			_last_hit_dir = (global_position - (from as Node3D).global_position).normalized()
	_play_hit_flinch(headshot)


func prepare_hit(shot_dir: Vector3, _headshot: bool = false) -> void:
	## Call before apply_damage so death knock uses bullet direction.
	if shot_dir.length() > 0.05:
		_last_hit_dir = shot_dir.normalized()


func on_combat_hit(from: Node = null) -> void:
	if movement and not is_on_floor():
		movement.apply_hit_stun(0.2)
	if from is Node3D:
		_last_hit_dir = (global_position - (from as Node3D).global_position).normalized()
	_play_hit_flinch(false)


func _play_hit_flinch(headshot: bool) -> void:
	_flinch_t = 0.18 if headshot else 0.12
	_set_visual_emission(true, Color(1.0, 0.25, 0.15) if headshot else Color(1.0, 0.45, 0.3))
	# Knockback
	var kb := _last_hit_dir
	kb.y = 0.15
	if kb.length() > 0.1:
		velocity += kb.normalized() * (4.5 if headshot else 2.8)
	if _visual:
		var base_s := _visual.scale
		_visual.scale = base_s * (1.12 if headshot else 1.06)
		var tw := create_tween()
		tw.tween_property(_visual, "scale", base_s, 0.12)


func mark_revealed(duration: float) -> void:
	revealed_t = duration
	_set_visual_emission(true, Color(1, 1, 0.4))


func respawn_at(pos: Vector3) -> void:
	global_position = Vector3(pos.x, maxf(pos.y, 2.5), pos.z)
	velocity = Vector3.ZERO
	if hp_comp:
		hp_comp.has_armor = true
		hp_comp.reset()
		hp_comp.give_armor(CombatBalance.ARMOR_DEFAULT_ARENA)
	if movement:
		movement.jetpack.reset()
	if weapons:
		if weapons.has_method("cancel_reload"):
			weapons.cancel_reload()
		for i in weapons.mag.size():
			weapons.mag[i] = weapons.weapons[i].mag_size
			weapons.reserve[i] = weapons.weapons[i].reserve
		weapons.select(0)
		weapons.ammo_changed.emit(weapons.mag[weapons.active], weapons.reserve[weapons.active], weapons.current().display_name)
	visible = true
	collision.disabled = false
	_spawn_protect_t = 1.5
	_burst_left = 0
	_cover_t = 0.0
	ai = AIState.PATROL
	_set_visual_emission(true, Color(0.35, 0.9, 1.0)) # spawn protect glow
	if _visual:
		_visual.rotation_degrees = Vector3.ZERO
		_visual.position = Vector3.ZERO
		_visual.scale = Vector3.ONE


func _set_visual_emission(on: bool, color: Color) -> void:
	if _visual == null:
		return
	for c in _visual.get_children():
		if c is MeshInstance3D and c.material_override is StandardMaterial3D:
			var m: StandardMaterial3D = c.material_override
			m.emission_enabled = on
			m.emission = color
			m.emission_energy_multiplier = 1.2 if on else 0.0


func _diff_params() -> Dictionary:
	var d := 0 if force_easy else GameState.difficulty
	var p: Dictionary
	match d:
		2:
			p = {"react": 0.28, "acc": 0.22, "burst": 3, "pause": 0.45, "noise": 7.5, "head": 0.06, "fire": 0.55, "mobile": 0.45}
		1:
			p = {"react": 0.42, "acc": 0.14, "burst": 2, "pause": 0.65, "noise": 11.0, "head": 0.03, "fire": 0.42, "mobile": 0.32}
		_:
			p = {"react": 0.65, "acc": 0.08, "burst": 2, "pause": 0.9, "noise": 16.0, "head": 0.015, "fire": 0.32, "mobile": 0.2}
	# Match pressure curve: mid/late bots tighter & more aggressive
	if not force_easy:
		if pressure_phase >= 1:
			p.acc = float(p.acc) * 1.25
			p.fire = float(p.fire) * 1.2
			p.react = maxf(0.18, float(p.react) * 0.85)
			p.mobile = minf(0.7, float(p.mobile) * 1.2)
		if pressure_phase >= 2:
			p.acc = float(p.acc) * 1.2
			p.burst = int(p.burst) + 1
			p.pause = maxf(0.28, float(p.pause) * 0.75)
			p.head = minf(0.12, float(p.head) * 1.5)
	return p


func _physics_process(delta: float) -> void:
	if not _ready_done or hp_comp == null or not is_instance_valid(hp_comp):
		return
	if not GameState.match_active or GameState.is_paused or GameState.match_over:
		return
	hp_comp.tick(delta)
	if not hp_comp.alive:
		ai = AIState.DEAD
		return
	if hp_comp.is_downed:
		movement.wish_dir = Vector3.ZERO
		movement.physics_tick(delta)
		return

	_spawn_protect_t = maxf(0.0, _spawn_protect_t - delta)
	_flinch_t = maxf(0.0, _flinch_t - delta)
	revealed_t = maxf(0.0, revealed_t - delta)
	if _spawn_protect_t > 0.0:
		_set_visual_emission(true, Color(0.35, 0.9, 1.0))
	elif _flinch_t <= 0.0 and revealed_t <= 0.0:
		_set_visual_emission(false, Color.BLACK)

	var p := _diff_params()
	think_t -= delta
	_strafe_flip_t -= delta
	_burst_cd = maxf(0.0, _burst_cd - delta)
	_cover_t = maxf(0.0, _cover_t - delta)
	_search_t = maxf(0.0, _search_t - delta)
	if think_t <= 0.0:
		_acquire_target()
		_pick_weapon_for_range()
		_update_ai_state()
		think_t = randf_range(0.18, 0.35)

	movement.want_jet = false
	movement.jet_impulse = false
	movement.want_slide = false
	movement.want_jump = false
	movement.sprinting = false
	movement.wish_dir = Vector3.ZERO

	weapons.tick(delta)
	if weapons.mag[weapons.active] <= 0 and not weapons.reloading:
		weapons.start_reload()
		_burst_left = 0

	match ai:
		AIState.PATROL:
			_do_patrol(delta)
		AIState.SEARCH:
			_do_search(delta)
		AIState.RETREAT, AIState.COVER:
			_do_cover(delta, p)
		AIState.CHASE, AIState.DETECT, AIState.SHOOT:
			_do_fight(delta, p)
		_:
			_do_patrol(delta)

	movement.physics_tick(delta)


func _nearest_cover() -> Vector3:
	## Prefer cover that breaks LOS to target and isn't too close to them.
	var best := COVER_SPOTS[0]
	var best_score := -9999.0
	for c in COVER_SPOTS:
		if target and is_instance_valid(target) and c.distance_to(target.global_position) < 6.0:
			continue
		var dist_me := global_position.distance_to(c)
		var score := 40.0 - dist_me
		if target and is_instance_valid(target):
			var away := c.distance_to(target.global_position)
			score += clampf(away * 0.35, 0.0, 12.0)
			# Bonus if standing at cover would likely block LOS (behind crate vs target)
			var to_t := (target.global_position - c).normalized()
			var to_me := (global_position - c).normalized()
			if to_t.dot(to_me) < -0.2:
				score += 8.0
		if score > best_score:
			best_score = score
			best = c
	return best


func _update_ai_state() -> void:
	if target == null or not is_instance_valid(target):
		if _has_last_seen and _search_t > 0.0:
			ai = AIState.SEARCH
		else:
			ai = AIState.PATROL
		return
	if hp_comp.hp < 35.0:
		ai = AIState.RETREAT
		_cover_t = maxf(_cover_t, 1.8)
		return
	var los := _has_los(target)
	var dist := global_position.distance_to(target.global_position)
	if los:
		_last_seen = target.global_position + Vector3(0, 1.5, 0)
		_has_last_seen = true
		_search_t = 3.0
		# Mid-fight peek cycle: after a burst, duck to cover briefly
		if _burst_left <= 0 and _burst_cd > 0.35 and dist < 22.0 and randf() < 0.35:
			_cover_t = maxf(_cover_t, randf_range(0.7, 1.4))
		if dist > 24.0:
			ai = AIState.CHASE
		elif _cover_t > 0.0:
			ai = AIState.COVER
		else:
			ai = AIState.SHOOT
	else:
		ai = AIState.SEARCH if _has_last_seen else AIState.CHASE


func _do_cover(delta: float, p: Dictionary) -> void:
	var cover := _nearest_cover()
	var cflat := Vector3(cover.x - global_position.x, 0.0, cover.z - global_position.z)
	if cflat.length() > 1.5:
		movement.wish_dir = cflat.normalized()
		movement.sprinting = true
		if cflat.length() > 12.0 and randf() < 0.08:
			movement.want_slide = true
		# Face toward cover while running
		yaw = atan2(-cflat.x, -cflat.z)
		movement.looking_yaw = yaw
		if _visual:
			_visual.rotation.y = yaw
	else:
		# Peek: briefly lean out and shoot, then hold
		var peek := int(Time.get_ticks_msec() / 700) % 3 == 0
		if target and flat_to(target).length() > 0.1:
			var side := flat_to(target).normalized().cross(Vector3.UP)
			movement.wish_dir = side * _strafe_sign * (0.9 if peek else 0.2)
		weapons.aiming = peek
		if target and peek:
			_do_fight(delta, p)
		elif target:
			# Keep aim tracked while hugging cover
			var eye := aim_origin.global_position
			var to := target.global_position + Vector3(0, 1.5, 0) - eye
			var flat := Vector3(to.x, 0.0, to.z)
			if flat.length() > 0.05:
				_aim_yaw = lerp_angle(_aim_yaw, atan2(-flat.x, -flat.z), 1.0 - exp(-delta * 4.0))
				yaw = _aim_yaw
				movement.looking_yaw = yaw
				if _visual:
					_visual.rotation.y = yaw
				aim_origin.rotation = Vector3(pitch, yaw, 0)


func _do_fight(delta: float, p: Dictionary) -> void:
	if target == null:
		return
	var eye := aim_origin.global_position
	var aim_h := 1.55 if randf() > float(p.head) else 1.72
	var aim_point := target.global_position + Vector3(0, aim_h, 0)
	var to := aim_point - eye
	var dist := to.length()
	var flat := Vector3(to.x, 0.0, to.z)
	var los := _has_los(target)
	if not los and _has_last_seen:
		to = _last_seen - eye
		dist = to.length()
		flat = Vector3(to.x, 0.0, to.z)

	if flat.length() > 0.05:
		var aim_rate := 3.2 + GameState.difficulty * 1.2
		if _flinch_t > 0.0:
			aim_rate = 1.6
		_aim_yaw = lerp_angle(_aim_yaw, atan2(-flat.x, -flat.z), 1.0 - exp(-delta * aim_rate))
	var pitch_rate := 4.0 if _flinch_t <= 0.0 else 2.0
	_aim_pitch = lerpf(_aim_pitch, clampf(-atan2(to.y, maxf(flat.length(), 0.01)), deg_to_rad(-50), deg_to_rad(50)), 1.0 - exp(-delta * pitch_rate))
	yaw = _aim_yaw
	pitch = _aim_pitch
	movement.looking_yaw = yaw
	if _visual:
		_visual.rotation.y = yaw
	aim_origin.rotation = Vector3(pitch, yaw, 0)
	fake_camera.rotation = Vector3.ZERO

	if flat.length() > 0.1:
		var fwd := flat.normalized()
		var side := fwd.cross(Vector3.UP)
		if _strafe_flip_t <= 0.0:
			_strafe_sign *= -1.0
			_strafe_flip_t = randf_range(0.4, 1.0)
		if dist > 22.0:
			movement.wish_dir = (fwd + side * _strafe_sign * 0.3).normalized()
			movement.sprinting = true
			if dist > 30.0 and randf() < float(p.mobile) * 0.15:
				movement.jet_impulse = true
				movement.want_jet = true
		elif dist < 8.0:
			movement.wish_dir = (-fwd + side * _strafe_sign * 0.7).normalized()
			if randf() < 0.05 + float(p.mobile) * 0.05:
				movement.want_slide = true
		else:
			var hold := Engine.get_physics_frames() % 36 < 8
			if hold:
				movement.wish_dir = Vector3.ZERO
			else:
				movement.sprinting = randf() < 0.3
				movement.wish_dir = (side * _strafe_sign + fwd * 0.1).normalized()
				if randf() < float(p.mobile) * 0.04:
					movement.want_slide = true

	if is_on_floor() and randf() < 0.01 + float(p.mobile) * 0.02:
		movement.want_jump = true

	weapons.aiming = dist > 16.0 and los
	_try_burst_fire(delta, p, dist, los)


func flat_to(n: Node3D) -> Vector3:
	var d := n.global_position - global_position
	return Vector3(d.x, 0, d.z)


func _do_patrol(_delta: float) -> void:
	if Engine.get_physics_frames() % 120 == 0:
		_patrol_yaw = randf() * TAU
	yaw = _patrol_yaw
	movement.looking_yaw = yaw
	movement.wish_dir = -Vector3(sin(yaw), 0, cos(yaw))
	movement.sprinting = false
	if _visual:
		_visual.rotation.y = yaw
	aim_origin.rotation = Vector3(0, yaw, 0)
	_aim_yaw = yaw


func _do_search(_delta: float) -> void:
	if not _has_last_seen:
		ai = AIState.PATROL
		return
	var flat := Vector3(_last_seen.x - global_position.x, 0, _last_seen.z - global_position.z)
	if flat.length() > 2.0:
		movement.wish_dir = flat.normalized()
		movement.sprinting = true
		yaw = atan2(-flat.x, -flat.z)
	else:
		_has_last_seen = false
		ai = AIState.PATROL
	movement.looking_yaw = yaw
	if _visual:
		_visual.rotation.y = yaw


func _try_burst_fire(delta: float, p: Dictionary, dist: float, los: bool) -> void:
	if weapons.reloading or weapons.switching or _spawn_protect_t > 0.0:
		return
	if _flinch_t > 0.0:
		return # cannot shoot while flinching
	if not los or dist > 55.0:
		_reaction_left = float(p.react)
		_burst_left = 0
		return
	if _reaction_left > 0.0:
		_reaction_left -= delta
		return
	if _burst_left <= 0:
		if _burst_cd > 0.0:
			return
		_burst_left = int(p.burst)
		_burst_cd = float(p.pause)
	# Distance accuracy falloff — long range almost always miss
	var acc := float(p.acc) * float(p.fire)
	if dist > 28.0:
		acc *= 0.35
	elif dist > 18.0:
		acc *= 0.55
	elif dist < 8.0:
		acc *= 1.15
	# Moving harder to hit
	if target is CharacterBody3D and (target as CharacterBody3D).velocity.length() > 4.0:
		acc *= 0.65
	if randf() > acc:
		# Still dry-fire occasionally for presence (no damage path — just skip)
		return
	var noise: float = float(p.noise)
	# Extra vertical miss bias so they shoot feet/over heads often
	var ox := aim_origin.rotation.x
	var oy := aim_origin.rotation.y
	aim_origin.rotation.x += deg_to_rad(randf_range(-noise, noise * 1.15))
	aim_origin.rotation.y += deg_to_rad(randf_range(-noise * 0.9, noise * 0.9))
	if weapons.try_fire():
		_burst_left -= 1
		if _burst_left <= 0:
			_burst_cd = float(p.pause) * randf_range(0.9, 1.4)
	aim_origin.rotation.x = ox
	aim_origin.rotation.y = oy


func _pick_weapon_for_range() -> void:
	if target == null or weapons.reloading:
		return
	var dist := global_position.distance_to(target.global_position)
	var want := 0
	if dist < 11.0:
		want = 1
	elif dist > 32.0:
		want = 2 # DMR
	if weapons.active != want:
		weapons.select(want)


func _acquire_target() -> void:
	var best: Node3D = null
	var best_d := 9999.0
	for n in get_tree().get_nodes_in_group("combatants"):
		if n == self:
			continue
		if not n.has_method("get_team") or n.get_team() == team:
			continue
		if n.has_node("Health"):
			var h = n.get_node("Health")
			if h.get("alive") == false:
				continue
		if n.has_node("CollisionShape3D") and n.get_node("CollisionShape3D").disabled:
			continue
		var d := global_position.distance_to(n.global_position)
		if _has_los(n):
			d *= 0.7
		if d < best_d:
			best_d = d
			best = n
	if best != target:
		_reaction_left = _diff_params().react
		_burst_left = 0
	target = best


func _has_los(other: Node3D) -> bool:
	var space := get_world_3d().direct_space_state
	var from := aim_origin.global_position
	var to := other.global_position + Vector3.UP * 1.2
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = 1 | 2 | 4
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return true
	var col = hit.collider
	var n: Node = col as Node
	while n:
		if n == other:
			return true
		n = n.get_parent()
	return false


func _on_downed(_killer: Node) -> void:
	_set_visual_emission(true, Color(1.0, 0.3, 0.1))
	if weapons and weapons.has_method("cancel_reload"):
		weapons.cancel_reload()
	if _visual:
		var tw := create_tween()
		tw.tween_property(_visual, "rotation_degrees:x", 78.0, 0.4)
		tw.parallel().tween_property(_visual, "position:y", -0.35, 0.4)


func on_lethal_hit(from: Node, headshot: bool, shot_dir: Vector3) -> void:
	## Called by attacker after lethal — reinforces knock dir before/with death tween.
	if shot_dir.length() > 0.1:
		_last_hit_dir = shot_dir.normalized()
	elif from is Node3D and is_instance_valid(from):
		_last_hit_dir = (global_position - (from as Node3D).global_position).normalized()
	if hp_comp:
		hp_comp.last_hit_headshot = headshot


func _on_died(killer: Node) -> void:
	collision.disabled = true
	ai = AIState.DEAD
	if weapons and weapons.has_method("cancel_reload"):
		weapons.cancel_reload()
	var hs := hp_comp.last_hit_headshot if hp_comp else false
	var knock := _last_hit_dir
	if knock.length() < 0.1:
		knock = -transform.basis.z
	knock.y = 0.0
	knock = knock.normalized()
	var knock_str := CombatBalance.KILL_KNOCK_HS if hs else CombatBalance.KILL_KNOCK_BODY
	var up_str := CombatBalance.KILL_UP_HS if hs else CombatBalance.KILL_UP_BODY
	velocity = knock * knock_str + Vector3.UP * up_str
	var scene := get_tree().current_scene
	CombatFxScript.death_burst(scene, self, hs)
	AudioBus.play("death", 0.7 if hs else 0.85, -1.0)
	if _visual:
		var spin := Vector3(
			randf_range(70, 120) if hs else randf_range(85, 100),
			yaw * 57.3 + randf_range(-80, 80),
			randf_range(-50, 50) if hs else randf_range(-25, 25)
		)
		var fly_to := global_position + knock * (4.5 if hs else 2.8) + Vector3(0, up_str * 0.35, 0)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(self, "global_position", fly_to, 0.55 if hs else 0.45).set_ease(Tween.EASE_OUT)
		tw.tween_property(_visual, "rotation_degrees", spin, 0.55)
		tw.tween_property(_visual, "scale", Vector3(1.08, 0.45, 1.08), 0.5)
		tw.set_parallel(false)
		# Settle on ground
		tw.tween_property(self, "global_position:y", maxf(0.15, global_position.y - 0.8), 0.35)
		tw.parallel().tween_property(_visual, "rotation_degrees:x", 95.0, 0.3)
		tw.tween_interval(0.55)
		tw.tween_callback(func():
			visible = false
			_set_visual_emission(false, Color.BLACK)
		)
	else:
		visible = false
	var killer_name := "世界"
	if killer and is_instance_valid(killer):
		if killer.get("bot_name") != null:
			killer_name = str(killer.bot_name)
		elif killer.is_in_group("player"):
			killer_name = "你"
	GameState.emit_kill_feed(killer_name, bot_name, hs)
	GameState.player_died.emit(self, killer)
	if killer and is_instance_valid(killer) and killer.has_method("get_team"):
		if killer.get_team() == GameState.TEAM_PLAYER:
			GameState.add_score(GameState.TEAM_PLAYER)
