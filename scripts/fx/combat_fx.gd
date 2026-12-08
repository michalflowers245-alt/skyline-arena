class_name CombatFx
extends RefCounted

## Combat VFX with stronger hit / death feedback (still lightweight).

const FxPool = preload("res://scripts/fx/fx_pool.gd")

static var _flash_light_cd: float = 0.0
static var _impact_cd: float = 0.0
static var _flesh_cd: float = 0.0


static func is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


static func _mat(color: Color, emit_e: float = 0.0, rough: float = 0.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = 0.1
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emit_e
	if color.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


static func muzzle_flash(parent: Node3D, muzzle: Node3D, accent: Color) -> void:
	if is_headless() or parent == null or muzzle == null:
		return
	var root := Node3D.new()
	parent.add_child(root)
	root.global_transform = muzzle.global_transform

	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.05
	sm.height = 0.1
	sm.radial_segments = 6
	sm.rings = 3
	core.mesh = sm
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	core.material_override = _mat(Color(1.0, 0.85, 0.4), 4.0, 0.2)
	root.add_child(core)

	if _flash_light_cd <= 0.0:
		_flash_light_cd = 0.07
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.7, 0.3)
		light.light_energy = 2.2
		light.omni_range = 3.0
		light.shadow_enabled = false
		root.add_child(light)

	var tw := root.create_tween()
	tw.tween_property(core, "scale", Vector3.ONE * 1.8, 0.035)
	tw.tween_callback(root.queue_free)


static func spawn_casing(scene: Node, origin: Vector3, right: Vector3) -> void:
	if is_headless() or scene == null:
		return
	if Engine.get_physics_frames() % 3 != 0:
		return
	var mesh := FxPool.acquire(scene)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.006
	cyl.bottom_radius = 0.006
	cyl.height = 0.03
	cyl.radial_segments = 6
	mesh.mesh = cyl
	mesh.material_override = _mat(Color(0.72, 0.55, 0.2), 0.0, 0.35)
	mesh.global_position = origin
	var end := origin + right * randf_range(0.4, 0.7) + Vector3.UP * randf_range(0.2, 0.45)
	var tw := mesh.create_tween()
	tw.tween_property(mesh, "global_position", end, 0.25)
	tw.parallel().tween_property(mesh, "rotation_degrees", Vector3(400, 200, 100), 0.25)
	tw.tween_callback(func(): FxPool.release(mesh))


static func impact(scene: Node, pos: Vector3, normal: Vector3, hit_flesh: bool = false) -> void:
	if is_headless() or scene == null:
		return
	if hit_flesh:
		flesh_hit(scene, pos, normal, false, false)
		return
	if _impact_cd > 0.0:
		return
	_impact_cd = 0.035

	var puff := FxPool.acquire(scene)
	var sm := SphereMesh.new()
	sm.radius = 0.05
	sm.height = 0.1
	sm.radial_segments = 6
	sm.rings = 3
	puff.mesh = sm
	puff.material_override = _mat(Color(0.55, 0.5, 0.42, 0.7), 0.15, 0.9)
	puff.global_position = pos + normal * 0.03
	var tw := puff.create_tween()
	tw.tween_property(puff, "scale", Vector3.ONE * 2.2, 0.14)
	tw.parallel().tween_property(puff, "material_override:albedo_color:a", 0.0, 0.14)
	tw.tween_callback(func(): FxPool.release(puff))

	for i in 3:
		var spark := FxPool.acquire(scene)
		var box := BoxMesh.new()
		box.size = Vector3(0.02, 0.02, 0.06)
		spark.mesh = box
		spark.material_override = _mat(Color(1.0, 0.85, 0.4, 0.9), 2.0, 0.3)
		spark.global_position = pos + normal * 0.02
		var dir := (normal + Vector3(randf_range(-0.6, 0.6), randf_range(0.1, 0.8), randf_range(-0.6, 0.6))).normalized()
		var tws := spark.create_tween()
		tws.tween_property(spark, "global_position", spark.global_position + dir * randf_range(0.25, 0.55), 0.12)
		tws.parallel().tween_property(spark, "material_override:albedo_color:a", 0.0, 0.12)
		tws.tween_callback(func(): FxPool.release(spark))

	var decal := FxPool.acquire(scene)
	var dbox := BoxMesh.new()
	dbox.size = Vector3(0.14, 0.01, 0.14)
	decal.mesh = dbox
	decal.material_override = _mat(Color(0.06, 0.06, 0.06), 0.0, 0.95)
	decal.global_position = pos + normal * 0.01
	if normal.length() > 0.1:
		decal.look_at(pos + normal, Vector3.UP if absf(normal.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT)
		decal.rotate_object_local(Vector3.RIGHT, deg_to_rad(90))
	FxPool.release_after(decal, scene, 18.0) # lasting bullet scar



static func flesh_hit(scene: Node, pos: Vector3, normal: Vector3, headshot: bool = false, lethal: bool = false) -> void:
	if is_headless() or scene == null:
		return
	# Flesh hits: lighter throttle so feedback stays readable
	if not lethal and not headshot and _flesh_cd > 0.0:
		return
	_flesh_cd = 0.018

	var blood_col := Color(0.75, 0.08, 0.06, 0.85) if not headshot else Color(0.9, 0.12, 0.1, 0.95)
	var burst_n := 5 if headshot else 3
	if lethal:
		burst_n = 10 if headshot else 7

	var core := FxPool.acquire(scene)
	var sm := SphereMesh.new()
	sm.radius = 0.07 if headshot else 0.05
	sm.height = sm.radius * 2.0
	sm.radial_segments = 6
	sm.rings = 3
	core.mesh = sm
	core.material_override = _mat(blood_col, 0.6 if headshot else 0.25, 0.85)
	core.global_position = pos + normal * 0.04
	var tw := core.create_tween()
	tw.tween_property(core, "scale", Vector3.ONE * (3.2 if lethal else 2.2), 0.16)
	tw.parallel().tween_property(core, "material_override:albedo_color:a", 0.0, 0.16)
	tw.tween_callback(func(): FxPool.release(core))

	for i in burst_n:
		var drop := FxPool.acquire(scene)
		var dsm := SphereMesh.new()
		dsm.radius = randf_range(0.015, 0.035)
		dsm.height = dsm.radius * 2.0
		dsm.radial_segments = 5
		dsm.rings = 2
		drop.mesh = dsm
		drop.material_override = _mat(Color(0.55, 0.05, 0.05, 0.9), 0.1, 0.9)
		drop.global_position = pos
		var dir := (normal * 0.4 + Vector3(randf_range(-1, 1), randf_range(0.2, 1.2), randf_range(-1, 1))).normalized()
		var end := pos + dir * randf_range(0.35, 0.9) * (1.4 if lethal else 1.0)
		var twd := drop.create_tween()
		twd.tween_property(drop, "global_position", end, randf_range(0.18, 0.32))
		twd.parallel().tween_property(drop, "scale", Vector3.ONE * 0.2, 0.3)
		twd.parallel().tween_property(drop, "material_override:albedo_color:a", 0.0, 0.3)
		twd.tween_callback(func(): FxPool.release(drop))

	if headshot:
		var flash := FxPool.acquire(scene)
		var fsm := SphereMesh.new()
		fsm.radius = 0.12
		fsm.height = 0.24
		fsm.radial_segments = 6
		fsm.rings = 3
		flash.mesh = fsm
		flash.material_override = _mat(Color(1.0, 0.95, 0.9, 0.7), 3.5, 0.2)
		flash.global_position = pos
		var twf := flash.create_tween()
		twf.tween_property(flash, "scale", Vector3.ONE * 2.5, 0.06)
		twf.parallel().tween_property(flash, "material_override:albedo_color:a", 0.0, 0.06)
		twf.tween_callback(func(): FxPool.release(flash))


static func death_burst(scene: Node, body: Node3D, headshot: bool = false) -> void:
	if is_headless() or scene == null or body == null:
		return
	var pos := body.global_position + Vector3(0, 1.0, 0)
	flesh_hit(scene, pos, Vector3.UP, headshot, true)
	var ring := FxPool.acquire(scene)
	var tor := TorusMesh.new()
	tor.inner_radius = 0.15
	tor.outer_radius = 0.22
	ring.mesh = tor
	ring.material_override = _mat(Color(1.0, 0.35, 0.2, 0.8), 1.5, 0.4)
	ring.global_position = pos
	ring.rotation_degrees = Vector3(90, 0, 0)
	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector3.ONE * 4.5, 0.28)
	tw.parallel().tween_property(ring, "material_override:albedo_color:a", 0.0, 0.28)
	tw.tween_callback(func(): FxPool.release(ring))
	for i in 4:
		var chunk := FxPool.acquire(scene)
		var box := BoxMesh.new()
		box.size = Vector3(randf_range(0.08, 0.16), randf_range(0.08, 0.2), randf_range(0.06, 0.12))
		chunk.mesh = box
		chunk.material_override = _mat(Color(0.25, 0.08, 0.06, 0.85), 0.2, 0.8)
		chunk.global_position = pos + Vector3(randf_range(-0.3, 0.3), randf_range(0.0, 0.6), randf_range(-0.3, 0.3))
		var end := chunk.global_position + Vector3(randf_range(-1.2, 1.2), randf_range(-0.8, 0.2), randf_range(-1.2, 1.2))
		var twc := chunk.create_tween()
		twc.tween_property(chunk, "global_position", end, 0.45)
		twc.parallel().tween_property(chunk, "rotation_degrees", Vector3(randf_range(-200, 200), randf_range(-200, 200), 0), 0.45)
		twc.parallel().tween_property(chunk, "material_override:albedo_color:a", 0.0, 0.45)
		twc.tween_callback(func(): FxPool.release(chunk))


static func armor_spark(scene: Node, pos: Vector3, normal: Vector3) -> void:
	if is_headless() or scene == null:
		return
	for i in 4:
		var spark := FxPool.acquire(scene)
		var box := BoxMesh.new()
		box.size = Vector3(0.015, 0.015, 0.05)
		spark.mesh = box
		spark.material_override = _mat(Color(0.6, 0.85, 1.0, 0.95), 3.0, 0.2)
		spark.global_position = pos
		var dir := (normal + Vector3(randf_range(-1, 1), randf_range(0, 1), randf_range(-1, 1))).normalized()
		var tw := spark.create_tween()
		tw.tween_property(spark, "global_position", pos + dir * randf_range(0.3, 0.7), 0.12)
		tw.parallel().tween_property(spark, "material_override:albedo_color:a", 0.0, 0.12)
		tw.tween_callback(func(): FxPool.release(spark))


static func clear_hitstop() -> void:
	Engine.time_scale = 1.0


static func hitstop(scene: Node, strength: float = 0.12, duration: float = 0.045) -> void:
	if is_headless() or scene == null:
		return
	if Engine.time_scale < 0.95:
		return # already in hitstop
	Engine.time_scale = maxf(0.12, 1.0 - strength)
	var helper := Node.new()
	helper.process_mode = Node.PROCESS_MODE_ALWAYS
	scene.add_child(helper)
	var tw := helper.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_interval(duration)
	tw.tween_callback(func():
		Engine.time_scale = 1.0
		if is_instance_valid(helper):
			helper.queue_free()
	)


static func jet_trail(scene: Node, pos: Vector3) -> void:
	if is_headless() or scene == null:
		return
	var trail := FxPool.acquire(scene)
	var sm := SphereMesh.new()
	sm.radius = 0.1
	sm.height = 0.2
	sm.radial_segments = 6
	sm.rings = 3
	trail.mesh = sm
	trail.material_override = _mat(Color(0.35, 0.85, 1.0, 0.45), 0.8, 0.4)
	trail.global_position = pos
	var tw := trail.create_tween()
	tw.tween_property(trail, "scale", Vector3.ONE * 0.15, 0.22)
	tw.parallel().tween_property(trail, "material_override:albedo_color:a", 0.0, 0.22)
	tw.tween_callback(func(): FxPool.release(trail))


static func tick_cooldowns(delta: float) -> void:
	_flash_light_cd = maxf(0.0, _flash_light_cd - delta)
	_impact_cd = maxf(0.0, _impact_cd - delta)
	_flesh_cd = maxf(0.0, _flesh_cd - delta)


static func break_debris(scene: Node, pos: Vector3, is_glass: bool = false) -> void:
	## Wood/glass shatter chunks for destructible props.
	if is_headless() or scene == null:
		return
	var n := 10 if is_glass else 7
	for i in n:
		var chunk := FxPool.acquire(scene)
		var box := BoxMesh.new()
		box.size = Vector3(randf_range(0.04, 0.12), randf_range(0.03, 0.1), randf_range(0.02, 0.08))
		chunk.mesh = box
		if is_glass:
			chunk.material_override = _mat(Color(0.7, 0.85, 0.95, 0.7), 0.8, 0.15)
		else:
			chunk.material_override = _mat(Color(0.45, 0.28, 0.14, 0.95), 0.05, 0.8)
		chunk.global_position = pos + Vector3(randf_range(-0.3, 0.3), randf_range(0.1, 0.8), randf_range(-0.3, 0.3))
		var end := chunk.global_position + Vector3(randf_range(-1.5, 1.5), randf_range(-0.6, 0.4), randf_range(-1.5, 1.5))
		var tw := chunk.create_tween()
		tw.tween_property(chunk, "global_position", end, randf_range(0.28, 0.5))
		tw.parallel().tween_property(chunk, "rotation_degrees", Vector3(randf_range(-300, 300), randf_range(-300, 300), 0), 0.45)
		tw.parallel().tween_property(chunk, "material_override:albedo_color:a", 0.0, 0.5)
		tw.tween_callback(func(): FxPool.release(chunk))
