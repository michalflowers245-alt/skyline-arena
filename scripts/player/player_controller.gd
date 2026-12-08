extends CharacterBody3D

const CombatBalance = preload("res://scripts/combat/combat_balance.gd")

## First-person high-mobility hero tactical shooter.

const ViewmodelBuilderScript = preload("res://scripts/player/viewmodel_builder.gd")
const CombatFxScript = preload("res://scripts/fx/combat_fx.gd")

signal hp_changed(hp: float, max_hp: float, shield: float, max_shield: float)
signal fuel_changed(ratio: float)
signal state_label(text: String)
signal ability_cooldown(ratio: float, ready: bool)
signal toast(text: String)
signal damage_dir(dir: Vector3)

@onready var camera: Camera3D = $Head/Camera3D
@onready var head: Node3D = $Head
@onready var collision: CollisionShape3D = $CollisionShape3D
@onready var viewmodel: Node3D = $Head/Camera3D/Viewmodel
@onready var muzzle: Marker3D = $Head/Camera3D/Viewmodel/Muzzle
@onready var jet_vfx: MeshInstance3D = $JetVfx
@onready var visual: Node3D = $Visual

var movement: MovementController
var weapons: WeaponController
var hp_comp: HealthComponent
var ability: LegendAbility

var yaw: float = 0.0
var pitch: float = 0.0
var team: int = GameState.TEAM_PLAYER
var revealed_t: float = 0.0
var _ready_done: bool = false
var autopilot: bool = false
var autopilot_fire: bool = false
var autopilot_aim_at: Vector3 = Vector3.ZERO
var autopilot_use_aim: bool = false
var _jump_held: bool = false
var _was_on_floor: bool = true
var bob_t: float = 0.0
var _accent: Color = Color(0.9, 0.5, 0.2)
var _last_weapon_id: String = ""
var _switch_punch: float = 0.0
var _cam_shake: Vector3 = Vector3.ZERO
var _kick_z: float = 0.0
var _kick_pitch: float = 0.0
var _trail_cd: float = 0.0
var _spawn_protect_t: float = 0.0
var _dmg_punch: float = 0.0
var _kill_punch: float = 0.0
var _reload_pose: float = 0.0 ## 0..1 viewmodel reload blend
var _death_anim_t: float = 0.0
var _dying: bool = false
var _fuel_warn_cd: float = 0.0
var _death_killer: Node3D = null
var _protect_was: bool = false
var _wall_scrape: float = 0.0 ## 0..1 muzzle near geometry


func _ready() -> void:
	add_to_group("combatants")
	add_to_group("player")

	movement = MovementController.new()
	movement.name = "Movement"
	weapons = WeaponController.new()
	weapons.name = "Weapons"
	hp_comp = HealthComponent.new()
	hp_comp.name = "Health"
	ability = LegendAbility.new()
	ability.name = "Ability"
	add_child(movement)
	add_child(weapons)
	add_child(hp_comp)
	add_child(ability)

	var legend := GameState.get_legend()
	movement.setup(self, collision)
	movement.set_legend(legend)
	movement.jetpack.fuel_changed.connect(func(r): fuel_changed.emit(r))
	movement.state_changed.connect(_on_move_state)

	hp_comp.setup(self, team, legend)
	hp_comp.give_armor(CombatBalance.ARMOR_DEFAULT_ARENA)
	hp_comp.damaged.connect(_on_damaged)
	hp_comp.died.connect(_on_died)
	hp_comp.downed.connect(_on_downed)
	hp_comp.armor_broken.connect(func(): toast.emit("护甲已破裂"))

	_accent = legend.get("color", Color(0.9, 0.5, 0.2))
	visual.visible = false
	weapons.accent = _accent
	weapons.setup(self, camera, team, muzzle)
	ability.setup(self, movement, hp_comp, legend)

	_rebuild_viewmodel()
	_style_jet_vfx()
	camera.current = true
	AudioBus.set_listener(camera)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hp_changed.emit(hp_comp.hp, hp_comp.max_hp, hp_comp.shield, hp_comp.max_shield)
	fuel_changed.emit(movement.jetpack.ratio())
	ability_cooldown.emit(1.0, true)
	weapons.weapon_switched.connect(_on_weapon_switched)
	_ready_done = true
	toast.emit("高机动战术射击 · 爆头一枪死 · 1破甲/2控射/3点杀 · Esc暂停")


func get_team() -> int:
	return team


func _rebuild_viewmodel() -> void:
	if weapons == null or viewmodel == null or muzzle == null:
		return
	_last_weapon_id = weapons.current().id
	ViewmodelBuilderScript.build_for_weapon(viewmodel, _last_weapon_id, _accent, muzzle)


func _on_weapon_switched(_id: String) -> void:
	_switch_punch = 1.0
	_rebuild_viewmodel()


func apply_damage(amount: float, from: Node = null, headshot: bool = false, armor_pen: float = 0.5) -> void:
	if hp_comp == null or _spawn_protect_t > 0.0:
		return
	hp_comp.apply_damage(amount, from, headshot, armor_pen)
	hp_changed.emit(hp_comp.hp, hp_comp.max_hp, hp_comp.shield, hp_comp.max_shield)


func on_combat_hit(from: Node = null) -> void:
	if movement and not is_on_floor():
		movement.apply_hit_stun(0.2)
	_dmg_punch = 0.08
	AudioBus.play("hurt", randf_range(0.9, 1.1), -2.0)
	if from is Node3D and is_instance_valid(from):
		var d: Vector3 = (from as Node3D).global_position - global_position
		d.y = 0.0
		if d.length() > 0.1:
			damage_dir.emit(d.normalized())


func on_shot_confirmed(headshot: bool, lethal: bool) -> void:
	# Shooter-side feedback: camera punch on every confirmed hit
	_kick_z = 0.06 if lethal else (0.038 if headshot else 0.022)
	_kick_pitch = (8.0 if lethal else (4.2 if headshot else 2.0))
	_dmg_punch = maxf(_dmg_punch, 0.035 if lethal else (0.022 if headshot else 0.012))
	if lethal:
		_kill_punch = 0.2
	elif headshot:
		_kill_punch = 0.08
	else:
		_kill_punch = maxf(_kill_punch, 0.03)


func mark_revealed(duration: float) -> void:
	revealed_t = duration


func respawn_at(pos: Vector3) -> void:
	_dying = false
	_death_anim_t = 0.0
	global_position = Vector3(pos.x, maxf(pos.y, 2.5), pos.z)
	velocity = Vector3.ZERO
	pitch = 0.0
	camera.fov = 75.0
	camera.rotation_degrees.z = 0.0
	viewmodel.visible = true
	if hp_comp:
		hp_comp.has_armor = true
		hp_comp.reset()
		hp_comp.give_armor(CombatBalance.ARMOR_DEFAULT_ARENA)
	if movement:
		movement.jetpack.reset()
		movement.stun_t = 0.0
		movement.land_t = 0.0
	if weapons:
		weapons.cancel_reload()
		for i in weapons.mag.size():
			weapons.mag[i] = weapons.weapons[i].mag_size
			weapons.reserve[i] = weapons.weapons[i].reserve
		weapons.select(0)
		weapons.ammo_changed.emit(weapons.mag[weapons.active], weapons.reserve[weapons.active], weapons.current().display_name)
	visible = true
	collision.disabled = false
	_spawn_protect_t = 1.5
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if hp_comp:
		hp_changed.emit(hp_comp.hp, hp_comp.max_hp, hp_comp.shield, hp_comp.max_shield)
	fuel_changed.emit(1.0)
	# Spawn protect shown on HUD vignette — no toast spam


func _style_jet_vfx() -> void:
	var jmat := StandardMaterial3D.new()
	jmat.albedo_color = Color(0.3, 0.85, 1.0, 0.7)
	jmat.emission_enabled = true
	jmat.emission = Color(0.2, 0.85, 1.0)
	jmat.emission_energy_multiplier = 2.0
	jmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	jet_vfx.material_override = jmat
	jet_vfx.visible = false


func _can_act() -> bool:
	return hp_comp != null and hp_comp.alive and not hp_comp.is_downed


func _input(event: InputEvent) -> void:
	if autopilot:
		return
	if not _ready_done:
		return

	# Pause handled by match/training manager (PROCESS_MODE_ALWAYS).
	# Still allow click-to-recapture when alive and not paused.
	if GameState.is_paused or GameState.match_over:
		return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var pause_ui := get_tree().get_first_node_in_group("pause_menu")
		if pause_ui == null or not pause_ui.visible:
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				toast.emit("鼠标已锁定")

	if not _can_act():
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens: float = maxf(GameState.mouse_sensitivity, 0.0015)
		if weapons and weapons.aiming:
			sens *= GameState.aim_sens_mult
		yaw -= event.relative.x * sens
		pitch -= event.relative.y * sens
		pitch = clampf(pitch, deg_to_rad(-85.0), deg_to_rad(85.0))
		get_viewport().set_input_as_handled()

	if event.is_action_pressed("weapon_1"):
		weapons.select(0)
	elif event.is_action_pressed("weapon_2"):
		weapons.select(1)
	elif event.is_action_pressed("weapon_3"):
		weapons.select(2)
	elif event.is_action_pressed("reload"):
		weapons.start_reload()
	elif event.is_action_pressed("ability"):
		if ability.try_activate():
			toast.emit("技能已释放！")
			AudioBus.play("ability", 1.0)


func _physics_process(delta: float) -> void:
	if not _ready_done or hp_comp == null or not is_instance_valid(hp_comp):
		return
	hp_comp.tick(delta)
	if _dying:
		_tick_death_cam(delta)
		return
	if not hp_comp.alive:
		jet_vfx.visible = false
		return
	if hp_comp.is_downed:
		jet_vfx.visible = false
		movement.wish_dir = Vector3.ZERO
		movement.want_jump = false
		movement.want_jet = false
		movement.want_slide = false
		movement.physics_tick(delta)
		_tick_downed_cam(delta)
		return

	_spawn_protect_t = maxf(0.0, _spawn_protect_t - delta)
	if _protect_was and _spawn_protect_t <= 0.0:
		AudioBus.play("ui", 1.4, -8.0)
	_protect_was = _spawn_protect_t > 0.0
	_fuel_warn_cd = maxf(0.0, _fuel_warn_cd - delta)

	if autopilot and autopilot_use_aim:
		var eye := global_position + Vector3(0, 1.55, 0)
		var aim: Vector3 = autopilot_aim_at - eye
		var dist_h: float = Vector2(aim.x, aim.z).length()
		yaw = atan2(-aim.x, -aim.z)
		pitch = clampf(atan2(-aim.y, maxf(dist_h, 0.05)), deg_to_rad(-85.0), deg_to_rad(85.0))

	# Short recoil punch only — never permanent look bake
	_dmg_punch = move_toward(_dmg_punch, 0.0, delta * 4.0)
	_kill_punch = move_toward(_kill_punch, 0.0, delta * 5.0)
	head.rotation.y = yaw + weapons.recoil_yaw * 0.35
	camera.rotation.x = pitch + weapons.recoil_pitch * 0.5 - movement.land_punch - _dmg_punch + _kill_punch * 0.3
	head.force_update_transform()
	camera.force_update_transform()
	movement.looking_yaw = yaw

	var on_floor := is_on_floor()
	if not autopilot:
		var input := Vector2(
			Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
			Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
		)
		var basis_yaw := Basis(Vector3.UP, yaw)
		movement.wish_dir = (basis_yaw * Vector3(input.x, 0.0, input.y)).normalized() if input.length() > 0.01 else Vector3.ZERO
		_jump_held = Input.is_action_pressed("jump")
		movement.want_jump = Input.is_action_just_pressed("jump") and on_floor
		# Air: tap = impulse, hold = rise thrust
		movement.jet_impulse = (not on_floor) and Input.is_action_just_pressed("jump")
		movement.want_jet = (not on_floor) and _jump_held
		movement.want_slide = Input.is_action_pressed("slide")
		movement.sprinting = Input.is_action_pressed("jet") and on_floor
		# Empty jet feedback
		if (movement.jet_impulse or movement.want_jet) and not movement.jetpack.can_jet() and _fuel_warn_cd <= 0.0:
			toast.emit("喷气耗尽 — 落地回能")
			_fuel_warn_cd = 1.2
			AudioBus.play("empty", 0.7, -4.0)
	elif autopilot:
		pass

	movement.physics_tick(delta)
	ability.tick(delta)
	weapons.tick(delta)
	if not autopilot:
		weapons.aiming = Input.is_action_pressed("aim")

	var cd_ratio := 1.0
	if ability.max_cooldown > 0.0:
		cd_ratio = 1.0 - (ability.cooldown / ability.max_cooldown)
	ability_cooldown.emit(clampf(cd_ratio, 0.0, 1.0), ability.cooldown <= 0.0)

	var do_fire := false
	if autopilot:
		do_fire = autopilot_fire
	elif Input.is_action_pressed("fire"):
		do_fire = weapons.current().automatic or Input.is_action_just_pressed("fire")
	if do_fire:
		if weapons.try_fire():
			_kick_z = 0.038
			_kick_pitch = 2.4 + weapons.climb * 16.0

	if movement.last_land_impact > 4.0:
		weapons.notify_landed(movement.last_land_impact)

	jet_vfx.visible = movement.jetpack.active or movement.state == MovementController.State.RISE
	if jet_vfx.visible:
		jet_vfx.scale = Vector3.ONE * randf_range(0.9, 1.5)
		_trail_cd -= delta
		if _trail_cd <= 0.0:
			_trail_cd = 0.2
			CombatFxScript.jet_trail(get_tree().current_scene, global_position + Vector3(0, 0.3, 0.2))

	_update_viewmodel_feel(delta, on_floor)
	_was_on_floor = on_floor
	revealed_t = maxf(0.0, revealed_t - delta)


func _update_viewmodel_feel(delta: float, on_floor: bool) -> void:
	var spd := Vector3(velocity.x, 0, velocity.z).length()
	var jetting := movement.jetpack.active or movement.state == MovementController.State.RISE
	var slide := movement.state == MovementController.State.SLIDE
	var glide := movement.state == MovementController.State.GLIDE
	var crouch_like := slide # C-slide doubles as low stance feedback
	var feel: Dictionary = _feel_for(weapons.current().id) if weapons else {"kick": 1.0, "sway": 1.0, "bob": 1.0}
	if on_floor and spd > 1.0:
		bob_t += delta * spd * (1.25 if movement.sprinting else 0.95) * float(feel.get("bob", 1.0))
	else:
		bob_t += delta * (2.0 if jetting else 1.0)

	# Layered recoil return — kick settles slightly slower than weapon punch
	_kick_z = lerpf(_kick_z, 0.0, 1.0 - exp(-delta * 14.0))
	_kick_pitch = lerpf(_kick_pitch, 0.0, 1.0 - exp(-delta * 11.0))
	_switch_punch = move_toward(_switch_punch, 0.0, delta * 3.5)

	# Reload pose: staged mag-out / mag-in / bolt rack
	var reload_target := 0.0
	var rack := 0.0
	if weapons.reloading:
		var total := weapons.current().reload_time * (1.18 if weapons.get("_reload_was_empty") else 0.88)
		var prog := 1.0 - clampf(weapons.reload_t / maxf(0.01, total), 0.0, 1.0)
		match int(weapons.get("reload_stage")):
			1: # MAG_OUT — dip and twist
				reload_target = clampf(prog / 0.35, 0.0, 1.0)
			2: # MAG_IN — hold low, slight recover
				reload_target = 0.85
			3: # BOLT — rack pitch
				reload_target = 0.55
			_:
				if prog < 0.35:
					reload_target = prog / 0.35
				elif prog < 0.75:
					reload_target = 1.0
				else:
					reload_target = 1.0 - (prog - 0.75) / 0.25
		rack = float(weapons.get("bolt_rack_pose"))
	_reload_pose = lerpf(_reload_pose, reload_target, 1.0 - exp(-delta * 10.0))

	# Wall scrape: muzzle proximity pulls gun aside
	_wall_scrape = move_toward(_wall_scrape, _probe_muzzle_clearance(), delta * 14.0)

	var bob_scale := 0.45 if not movement.sprinting else 1.05
	if crouch_like:
		bob_scale *= 0.35
	if weapons.aiming:
		bob_scale *= 0.18
	bob_scale *= float(feel.get("sway", 1.0))
	var breath := sin(Time.get_ticks_msec() * 0.0018) * 0.0045
	var ads_sway_x := 0.0
	var ads_sway_y := 0.0
	if weapons.aiming:
		var tms := Time.get_ticks_msec() * 0.001
		var sway_amp := 0.0015 if weapons.current().id == "dmr" else 0.003
		sway_amp *= float(feel.get("sway", 1.0))
		if spd > 1.5:
			sway_amp *= 1.55
		ads_sway_x = sin(tms * 1.3) * sway_amp
		ads_sway_y = cos(tms * 1.7) * sway_amp * 0.85
	var bob_x := cos(bob_t * 0.5) * (0.014 if slide else 0.008) * bob_scale + ads_sway_x
	var bob_y := sin(bob_t) * (0.018 if slide else 0.011) * bob_scale + breath + ads_sway_y
	# Body lean + pitch lean from movement
	var lean := movement.body_lean * 0.04 if on_floor else 0.0
	var pitch_extra := movement.pitch_lean * 0.35
	var aim_pull := -0.045 if weapons.aiming else 0.0
	var switch_drop := 0.08 if _switch_punch > 0.2 else 0.0
	var reload_drop := _reload_pose * 0.14
	var reload_yaw := _reload_pose * 38.0
	var reload_roll := _reload_pose * -22.0
	var rack_pitch := rack * 12.0
	var scrape_pull := _wall_scrape * 0.11
	var scrape_yaw := _wall_scrape * -28.0
	var scrape_pitch := _wall_scrape * 8.0

	viewmodel.position = Vector3(
		bob_x + lean + _cam_shake.x + _reload_pose * 0.04 + scrape_pull * 0.35,
		-0.02 + bob_y - (0.02 if jetting else 0.0) - switch_drop - reload_drop + _cam_shake.y + scrape_pull * 0.15,
		aim_pull + _kick_z + _reload_pose * 0.06 + scrape_pull
	)
	var kick_vis := float(feel.get("kick", 1.0))
	viewmodel.rotation_degrees = Vector3(
		sin(bob_t * 0.5) * 0.8 * bob_scale + _kick_pitch + weapons.recoil_pitch * 34.0 * kick_vis
			+ (8.0 if weapons.switching else 0.0) + _reload_pose * 25.0 + rack_pitch + pitch_extra + scrape_pitch,
		bob_x * 30.0 + weapons.recoil_yaw * 24.0 * kick_vis + reload_yaw + scrape_yaw,
		lean * 70.0 + weapons.recoil_yaw * 12.0 * kick_vis + reload_roll + _wall_scrape * 10.0
	)

	var shake_amt := weapons.shake + _switch_punch * 0.03
	_cam_shake = Vector3(
		sin(Time.get_ticks_msec() * 0.09) * shake_amt,
		cos(Time.get_ticks_msec() * 0.11) * shake_amt * 0.7,
		0
	)

	var target_fov := 75.0
	if jetting or glide:
		target_fov = 86.0
	elif slide:
		target_fov = 82.0
	elif movement.sprinting and on_floor:
		target_fov = 80.0
	elif weapons.aiming:
		target_fov = 52.0 if weapons.current().id == "dmr" else 64.0
	elif weapons.reloading:
		target_fov = 72.0
	camera.fov = lerpf(camera.fov, target_fov, 1.0 - exp(-delta * 8.0))
	# Camera roll from body lean + hit punch
	var roll := -movement.body_lean * 3.5 + _dmg_punch * 25.0 * sin(Time.get_ticks_msec() * 0.08)
	camera.rotation_degrees.z = lerpf(camera.rotation_degrees.z, roll, 1.0 - exp(-delta * 10.0))


func _probe_muzzle_clearance() -> float:
	## 0 = clear, 1 = muzzle almost touching wall (pulls viewmodel back)
	if camera == null or get_world_3d() == null:
		return 0.0
	var space := get_world_3d().direct_space_state
	var from := camera.global_position
	var forward := -camera.global_transform.basis.z
	var reach := 0.95
	var q := PhysicsRayQueryParameters3D.create(from, from + forward * reach)
	q.collision_mask = 1
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return 0.0
	# Ignore floors / shallow slopes — only scrape on walls
	var nrm: Vector3 = hit.get("normal", Vector3.UP)
	if nrm.dot(Vector3.UP) > 0.55:
		return 0.0
	var d: float = from.distance_to(hit.position)
	return clampf(1.0 - d / reach, 0.0, 1.0)


func _feel_for(weapon_id: String) -> Dictionary:
	const PolishConfigScript = preload("res://scripts/render/polish_config.gd")
	return PolishConfigScript.feel_for(weapon_id)


func _on_move_state(s: MovementController.State) -> void:
	var names := {
		MovementController.State.GROUND: "地面",
		MovementController.State.SLIDE: "滑铲",
		MovementController.State.CLIMB: "攀爬",
		MovementController.State.TAKEOFF: "起飞",
		MovementController.State.RISE: "喷气上升",
		MovementController.State.GLIDE: "滑翔",
		MovementController.State.FALL: "下落",
		MovementController.State.LAND: "着陆",
		MovementController.State.HIT_STUN: "受击",
	}
	state_label.emit(names.get(s, "?"))


func _on_damaged(amount: float, from: Node, hs: bool) -> void:
	hp_changed.emit(hp_comp.hp, hp_comp.max_hp, hp_comp.shield, hp_comp.max_shield)
	_dmg_punch = minf(0.14, 0.04 + amount * 0.0015)
	if hs:
		_dmg_punch += 0.03
	# Direction / hurt SFX handled in on_combat_hit (called by Health)


func _on_downed(killer: Node) -> void:
	# DOWNED_DURATION=0 → rarely used; keep quiet if ever triggered
	weapons.cancel_reload()
	_dmg_punch = 0.18
	pitch = deg_to_rad(-25.0)
	AudioBus.play("death", 0.8, -2.0)
	var scene := get_tree().current_scene
	CombatFxScript.death_burst(scene, self, false)
	if killer and is_instance_valid(killer):
		on_combat_hit(killer)


func _tick_downed_cam(delta: float) -> void:
	pitch = lerpf(pitch, deg_to_rad(-38.0), 1.0 - exp(-delta * 3.0))
	camera.fov = lerpf(camera.fov, 58.0, 1.0 - exp(-delta * 4.0))
	camera.rotation.x = pitch
	camera.rotation_degrees.z = lerpf(camera.rotation_degrees.z, 12.0, 1.0 - exp(-delta * 2.0))
	viewmodel.visible = false


func _on_died(killer: Node) -> void:
	_dying = true
	_death_anim_t = 1.45
	_death_killer = killer as Node3D if killer is Node3D else null
	weapons.cancel_reload()
	collision.disabled = true
	jet_vfx.visible = false
	viewmodel.visible = false
	var scene := get_tree().current_scene
	var hs := hp_comp.last_hit_headshot if hp_comp else false
	CombatFxScript.death_burst(scene, self, hs)
	AudioBus.play("death", 0.75, 0.0)
	var killer_name := "世界"
	if killer and is_instance_valid(killer):
		if killer.get("bot_name") != null:
			killer_name = str(killer.bot_name)
		elif killer.is_in_group("player"):
			killer_name = "友军"
	GameState.emit_kill_feed(killer_name, "你", hs)
	GameState.player_died.emit(self, killer)
	if killer and is_instance_valid(killer) and killer.has_method("get_team"):
		if killer.get_team() != team:
			GameState.add_score(GameState.TEAM_ENEMY)


func _tick_death_cam(delta: float) -> void:
	_death_anim_t -= delta
	var look_phase := _death_anim_t > 0.55
	if look_phase and _death_killer and is_instance_valid(_death_killer):
		var to := _death_killer.global_position + Vector3(0, 1.4, 0) - (global_position + Vector3(0, 1.4, 0))
		var want_yaw := atan2(-to.x, -to.z)
		var want_pitch := clampf(-atan2(to.y, maxf(Vector2(to.x, to.z).length(), 0.05)), deg_to_rad(-70), deg_to_rad(20))
		yaw = lerp_angle(yaw, want_yaw, 1.0 - exp(-delta * 4.5))
		pitch = lerpf(pitch, want_pitch, 1.0 - exp(-delta * 4.0))
		camera.rotation_degrees.z = lerpf(camera.rotation_degrees.z, 6.0, 1.0 - exp(-delta * 3.0))
	else:
		pitch = lerpf(pitch, deg_to_rad(-55.0), 1.0 - exp(-delta * 2.0))
		yaw += delta * 0.35
		camera.rotation_degrees.z = lerpf(camera.rotation_degrees.z, 22.0, 1.0 - exp(-delta * 2.0))
	camera.rotation.x = pitch
	head.rotation.y = yaw
	camera.fov = lerpf(camera.fov, 48.0 if look_phase else 40.0, 1.0 - exp(-delta * 3.0))
	if _death_anim_t <= 0.0:
		visible = false
		_dying = false
		_death_killer = null
