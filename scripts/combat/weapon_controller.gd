class_name WeaponController
extends Node

const CombatBalance = preload("res://scripts/combat/combat_balance.gd")

signal ammo_changed(mag: int, reserve: int, weapon_name: String)
signal fired
signal hit_confirmed(damage: float, headshot: bool)
signal kill_confirmed(headshot: bool)
signal reload_started(duration: float)
signal reload_progress(ratio: float) ## 0..1 while reloading
signal reload_stage_changed(stage: int) ## ReloadStage
signal weapon_switched(weapon_id: String)

const CombatFxScript = preload("res://scripts/fx/combat_fx.gd")

enum ReloadStage { IDLE, MAG_OUT, MAG_IN, BOLT, DONE }

var weapons: Array[WeaponData] = []
var mag: Array[int] = []
var reserve: Array[int] = []
var active: int = 0
var fire_cd: float = 0.0
var reload_t: float = 0.0
var reloading: bool = false
var aiming: bool = false
var switch_t: float = 0.0
var switching: bool = false

var body: CharacterBody3D
var camera: Camera3D
var muzzle: Marker3D
var team: int = 0
var accent: Color = Color(0.3, 0.85, 1.0)

## Short view punch only (does NOT bake into look angles)
var recoil_pitch: float = 0.0
var recoil_yaw: float = 0.0
var shake: float = 0.0
var climb: float = 0.0
var last_kick_pitch: float = 0.0
var last_kick_yaw: float = 0.0
var _since_shot: float = 99.0
var spray_index: int = 0
var inaccuracy: float = 0.0
var land_penalty: float = 0.0
var crosshair_spread: float = 0.01
var _reload_was_empty: bool = false ## empty-chamber vs tactical reload
var bolt_rack_pose: float = 0.0 ## 0..1 exposed for viewmodel empty-reload rack
var reload_stage: int = ReloadStage.IDLE
var _reload_stage_latched: int = ReloadStage.IDLE

const PolishConfigScript = preload("res://scripts/render/polish_config.gd")


func setup(p_body: CharacterBody3D, p_cam: Camera3D, p_team: int = 0, p_muzzle: Marker3D = null) -> void:
	body = p_body
	camera = p_cam
	muzzle = p_muzzle
	team = p_team
	weapons = WeaponData.make_loadout()
	mag.clear()
	reserve.clear()
	for w in weapons:
		mag.append(w.mag_size)
		reserve.append(w.reserve)
	_emit_ammo()


func current() -> WeaponData:
	return weapons[active]


func select(idx: int) -> void:
	if idx < 0 or idx >= weapons.size() or idx == active:
		return
	if reloading:
		cancel_reload()
	active = idx
	switching = true
	switch_t = current().deploy_time
	spray_index = 0
	climb = 0.0
	_emit_ammo()
	weapon_switched.emit(current().id)
	AudioBus.play("switch", 1.05, -5.0)


func _emit_ammo() -> void:
	ammo_changed.emit(mag[active], reserve[active], current().display_name)


func notify_landed(impact_speed: float) -> void:
	land_penalty = minf(0.1, 0.03 + absf(impact_speed) * 0.003)


func tick(delta: float) -> void:
	CombatFxScript.tick_cooldowns(delta)
	fire_cd = maxf(0.0, fire_cd - delta)
	_since_shot += delta
	if switching:
		switch_t -= delta
		if switch_t <= 0.0:
			switching = false
	if reloading:
		reload_t -= delta
		var total := current().reload_time * (1.18 if _reload_was_empty else 0.88)
		var prog := 1.0 - clampf(reload_t / maxf(0.01, total), 0.0, 1.0)
		reload_progress.emit(prog)
		_tick_reload_stages(prog)
		# Empty reload: bolt rack rises in final 25%
		if _reload_was_empty and prog > 0.75:
			bolt_rack_pose = (prog - 0.75) / 0.25
		if reload_t <= 0.0:
			_finish_reload()
	else:
		bolt_rack_pose = move_toward(bolt_rack_pose, 0.0, delta * 4.0)
	if _since_shot > 0.32:
		spray_index = 0
	# Recoil recover scaled by weapon weight
	var feel: Dictionary = PolishConfigScript.feel_for(current().id)
	var rec_mul: float = float(feel.get("recover", 1.0))
	var rec_p := (4.5 if _since_shot < 0.12 else (14.0 if _since_shot > 0.28 else 8.0)) * rec_mul
	var rec_y := (5.5 if _since_shot < 0.12 else (16.0 if _since_shot > 0.28 else 9.0)) * rec_mul
	recoil_pitch = move_toward(recoil_pitch, 0.0, delta * rec_p)
	recoil_yaw = move_toward(recoil_yaw, 0.0, delta * rec_y)
	climb = move_toward(climb, 0.0, delta * (0.55 if _since_shot < 0.12 else 2.8) * rec_mul)
	land_penalty = move_toward(land_penalty, 0.0, delta * 2.0)
	shake = move_toward(shake, 0.0, delta * 7.0)
	_update_inaccuracy(delta)
	crosshair_spread = inaccuracy + climb * 0.008


func _update_inaccuracy(delta: float) -> void:
	var w := current()
	var target := w.aim_spread if aiming else w.spread
	var horiz := Vector3(body.velocity.x, 0.0, body.velocity.z).length()
	var airborne := not body.is_on_floor()
	if body.has_node("Movement"):
		var mov = body.get_node("Movement")
		if mov.has_method("is_airborne_combat") and mov.is_airborne_combat():
			airborne = true
	if airborne:
		target *= w.air_spread_mult
	elif land_penalty > 0.01:
		target += land_penalty * 0.65
	elif horiz > 1.5:
		target *= lerpf(1.0, w.move_spread_mult, clampf((horiz - 1.5) / 6.0, 0.0, 1.0))
	target += float(spray_index) * 0.00035
	# First 2 shots while planted stay very tight
	if spray_index <= 2 and horiz < 2.0 and not airborne:
		target *= 0.4
	var recover := 18.0 if horiz < 1.2 and not airborne else 13.0
	inaccuracy = move_toward(inaccuracy, target, delta * recover)


func start_reload() -> void:
	if reloading or switching:
		return
	var w := current()
	if mag[active] >= w.mag_size or reserve[active] <= 0:
		return
	reloading = true
	_reload_was_empty = mag[active] <= 0
	# Empty reload is longer (mag + bolt rack); tactical is shorter
	var dur := w.reload_time * (1.18 if _reload_was_empty else 0.88)
	reload_t = dur
	spray_index = 0
	bolt_rack_pose = 0.0
	_reload_stage_latched = ReloadStage.IDLE
	_set_reload_stage(ReloadStage.MAG_OUT)
	reload_started.emit(dur)
	reload_progress.emit(0.0)
	AudioBus.play("reload_mag_out", 0.95 if _reload_was_empty else 1.08, -1.5)


func cancel_reload() -> void:
	reloading = false
	reload_t = 0.0
	bolt_rack_pose = 0.0
	_set_reload_stage(ReloadStage.IDLE)
	reload_progress.emit(0.0)


func _tick_reload_stages(prog: float) -> void:
	## Mag out → mag in → (empty only) bolt rack
	var want := ReloadStage.MAG_OUT
	if prog >= 0.72 and _reload_was_empty:
		want = ReloadStage.BOLT
	elif prog >= 0.38:
		want = ReloadStage.MAG_IN
	if want == _reload_stage_latched:
		return
	_set_reload_stage(want)
	match want:
		ReloadStage.MAG_IN:
			AudioBus.play("reload_mag_in", 1.0, -1.0)
		ReloadStage.BOLT:
			AudioBus.play("reload_bolt", 0.92, -0.5)


func _set_reload_stage(stage: int) -> void:
	if reload_stage == stage and _reload_stage_latched == stage:
		return
	reload_stage = stage
	_reload_stage_latched = stage
	reload_stage_changed.emit(stage)


func _finish_reload() -> void:
	reloading = false
	reload_t = 0.0
	var w := current()
	var need := w.mag_size - mag[active]
	var take := mini(need, reserve[active])
	mag[active] += take
	reserve[active] -= take
	_emit_ammo()
	reload_progress.emit(1.0)
	_set_reload_stage(ReloadStage.DONE)
	if _reload_was_empty:
		bolt_rack_pose = 1.0
		AudioBus.play("reload_end", 0.95, -2.0)
	else:
		AudioBus.play("reload_end", 1.2, -4.0)
	_reload_was_empty = false
	_set_reload_stage(ReloadStage.IDLE)

func try_fire() -> bool:
	if reloading or switching or fire_cd > 0.0 or camera == null:
		return false
	if not GameState.match_active or GameState.is_paused or GameState.match_over:
		return false
	# Dead / downed cannot shoot
	if body.has_node("Health"):
		var hc = body.get_node("Health")
		if hc.get("alive") == false or hc.get("is_downed") == true:
			return false
	if not CombatBalance.ALLOW_AIR_FIRE and not body.is_on_floor():
		return false
	if mag[active] <= 0:
		fire_cd = maxf(fire_cd, 0.2) # stop empty spam while holding fire
		if not reloading:
			AudioBus.play("empty", 1.2, -6.0)
			start_reload()
		return false
	var w := current()
	mag[active] -= 1
	fire_cd = 1.0 / w.fire_rate
	_since_shot = 0.0
	spray_index += 1
	_emit_ammo()
	fired.emit()
	var origin := camera.global_position if camera else body.global_position
	AudioBus.play_shoot_at(w.id, origin)

	# Weapon-weight feel + spray pattern table
	var feel: Dictionary = PolishConfigScript.feel_for(w.id)
	var kick_mul: float = float(feel.get("kick", 1.0))
	var pat := Vector2(1.0, randf_range(-1.0, 1.0))
	if w.spray_pattern.size() > 0:
		pat = w.spray_pattern[(spray_index - 1) % w.spray_pattern.size()]
	var kick_p := w.recoil_pitch * pat.x * randf_range(0.95, 1.08) * kick_mul + climb * 0.22
	var kick_y := w.recoil_yaw * pat.y * randf_range(0.9, 1.1) * kick_mul * (1.0 + climb * 1.5)
	climb = minf(climb + kick_p * 0.55, 0.14 * kick_mul)
	last_kick_pitch = kick_p
	last_kick_yaw = kick_y
	recoil_pitch = minf(recoil_pitch + kick_p * 1.35, 0.11 * kick_mul)
	recoil_yaw = clampf(recoil_yaw + kick_y * 1.2, -0.06 * kick_mul, 0.06 * kick_mul)
	shake = minf(shake + 0.014 * kick_mul, 0.07)
	crosshair_spread = minf(crosshair_spread + 0.005 + climb * 0.006, 0.055)

	var scene := body.get_tree().current_scene
	if muzzle:
		CombatFxScript.muzzle_flash(scene, muzzle, accent)
		var right := camera.global_transform.basis.x
		CombatFxScript.spawn_casing(scene, muzzle.global_position - right * 0.05, right)

	_raycast_shot(w)
	return true


func _raycast_shot(w: WeaponData) -> void:
	var cam_origin := camera.global_position
	var dir: Vector3
	if body.get("autopilot_use_aim") == true:
		var aim_at: Vector3 = body.get("autopilot_aim_at")
		var eye := body.global_position + Vector3(0, 1.4, 0)
		dir = (aim_at - eye).normalized()
		cam_origin = eye
	else:
		dir = -camera.global_transform.basis.z
		# Fire uses a tighter cone than HUD bloom so crosshair feels honest
		var spread := crosshair_spread * 0.72
		if spray_index <= 2:
			spread *= 0.55
		dir = (dir
			+ camera.global_transform.basis.x * randf_range(-spread, spread)
			+ camera.global_transform.basis.y * randf_range(-spread, spread)).normalized()
		cam_origin = camera.global_position
	_cast_bullet(w, cam_origin, dir)


func _cast_bullet(w: WeaponData, origin: Vector3, dir: Vector3) -> void:
	var space := body.get_world_3d().direct_space_state
	var to := origin + dir * w.range_m
	var q := PhysicsRayQueryParameters3D.create(origin, to)
	q.collision_mask = 1 | 2 | 4
	q.exclude = [body.get_rid()]
	var primary := space.intersect_ray(q)
	var hit := primary
	# Soft assist: near-miss snaps onto closest combatant within a small radius
	if primary.is_empty() or not _hit_is_damageable(primary):
		var assisted := _assist_ray(origin, dir, w.range_m, space)
		if not assisted.is_empty() and _hit_is_damageable(assisted):
			hit = assisted
	var scene := body.get_tree().current_scene
	if hit.is_empty():
		return
	var collider = hit.collider
	if collider:
		var dmg_target: Node = collider as Node
		while dmg_target and not dmg_target.has_method("apply_damage"):
			dmg_target = dmg_target.get_parent()
		if dmg_target and dmg_target.has_method("apply_damage"):
			var col3d := dmg_target as Node3D
			var headshot := false
			if col3d:
				headshot = hit.position.y > col3d.global_position.y + 1.38
			var dist := origin.distance_to(hit.position)
			var falloff := 1.0
			if dist > w.falloff_start:
				var t := clampf((dist - w.falloff_start) / maxf(0.01, w.falloff_end - w.falloff_start), 0.0, 1.0)
				falloff = lerpf(1.0, w.falloff_min, t)
			var dmg := w.damage * falloff

			var hc = dmg_target.get_node_or_null("Health")
			var armor_before := 0.0
			var alive_before := true
			var hp_before := 100.0
			if hc:
				armor_before = float(hc.get("shield"))
				alive_before = bool(hc.get("alive"))
				hp_before = float(hc.get("hp"))

			if dmg_target.has_method("prepare_hit"):
				dmg_target.prepare_hit(dir, headshot)
			dmg_target.apply_damage(dmg, body, headshot, w.armor_pen)

			var killed := false
			var downed_now := false
			var armor_hit := false
			if hc:
				killed = alive_before and bool(hc.get("alive")) == false
				downed_now = bool(hc.get("is_downed")) == true and float(hc.get("hp")) <= 0.01
				armor_hit = armor_before > 0.5 and float(hc.get("shield")) < armor_before

			var nrm: Vector3 = hit.get("normal", Vector3.UP)
			if armor_hit and not killed:
				CombatFxScript.armor_spark(scene, hit.position, nrm)
				AudioBus.play("armor", randf_range(0.95, 1.1), -2.0)
			CombatFxScript.flesh_hit(scene, hit.position, nrm, headshot, killed or downed_now)
			if killed:
				CombatFxScript.death_burst(scene, col3d if col3d else body, headshot)
				AudioBus.play("death", randf_range(0.85, 1.05), 1.0)
				AudioBus.play("kill", 1.15 if headshot else 1.0, 0.0)
				CombatFxScript.hitstop(scene, 0.7 if headshot else 0.5, 0.08 if headshot else 0.055)
			elif headshot:
				AudioBus.play("hit_hs", randf_range(0.95, 1.08), 1.5)
				CombatFxScript.hitstop(scene, 0.32, 0.035)
			else:
				AudioBus.play("hit", randf_range(0.9, 1.15), 0.5)
				CombatFxScript.hitstop(scene, 0.12, 0.02)

			# Floating number = HP actually removed (capped at remaining HP for kills)
			var dealt := dmg
			if hc:
				if killed:
					dealt = maxf(1.0, hp_before)
				else:
					dealt = maxf(1.0, hp_before - float(hc.get("hp")))
			hit_confirmed.emit(dealt if dealt > 0.0 else dmg, headshot)
			if killed or downed_now:
				kill_confirmed.emit(headshot)
			if body.has_method("on_shot_confirmed"):
				body.on_shot_confirmed(headshot, killed or downed_now)
			return
	CombatFxScript.impact(scene, hit.position, hit.get("normal", Vector3.UP), false)


func _hit_is_damageable(hit: Dictionary) -> bool:
	var col = hit.get("collider")
	if col == null:
		return false
	var n: Node = col as Node
	while n:
		if n.has_method("apply_damage"):
			return true
		n = n.get_parent()
	return false


func _assist_ray(origin: Vector3, dir: Vector3, range_m: float, space: PhysicsDirectSpaceState3D) -> Dictionary:
	## Single-player forgiveness: if aim is within ~0.55m of an enemy center mass, snap slightly.
	if body == null or body.get("autopilot") == true:
		return {}
	var best: Node3D = null
	var best_off := 0.55
	for n in body.get_tree().get_nodes_in_group("combatants"):
		if n == body or not (n is Node3D):
			continue
		if n.has_method("get_team") and n.get_team() == team:
			continue
		if n.has_node("Health") and n.get_node("Health").get("alive") == false:
			continue
		var center: Vector3 = (n as Node3D).global_position + Vector3(0, 1.15, 0)
		var to_c := center - origin
		var dist := to_c.length()
		if dist < 1.5 or dist > minf(45.0, range_m):
			continue
		var along := dir.dot(to_c.normalized())
		if along < 0.92:
			continue
		var closest := origin + dir * clampf(dir.dot(to_c), 0.0, range_m)
		var off := closest.distance_to(center)
		if off < best_off:
			best_off = off
			best = n as Node3D
	if best == null:
		return {}
	var target := best.global_position + Vector3(0, 1.15, 0)
	var assist_dir := (target - origin).normalized()
	var q2 := PhysicsRayQueryParameters3D.create(origin, origin + assist_dir * range_m)
	q2.collision_mask = 1 | 2 | 4
	q2.exclude = [body.get_rid()]
	return space.intersect_ray(q2)