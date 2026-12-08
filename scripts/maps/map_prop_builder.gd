class_name MapPropBuilder
extends RefCounted

## Shared detailed props for arena / training maps (crates, rails, clutter, surfaces).

const PbrMaterialsScript = preload("res://scripts/render/pbr_materials.gd")
const PolishConfigScript = preload("res://scripts/render/polish_config.gd")


static func set_surface(body: CollisionObject3D, surface: String) -> void:
	body.set_meta(PolishConfigScript.META_SURFACE, surface)


static func make_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, yaw: float = 0.0, surface: String = "concrete") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	set_surface(body, surface)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	# Prefer textured surface material over flat color mats
	if mat == null or not (mat is StandardMaterial3D and (mat as StandardMaterial3D).albedo_texture != null):
		mesh.material_override = PbrMaterialsScript.for_surface(surface, size)
	else:
		mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(mesh)
	body.add_child(col)
	parent.add_child(body)
	body.position = pos
	body.rotation.y = yaw
	return body


static func make_cyl(parent: Node3D, r: float, h: float, pos: Vector3, mat: Material, surface: String = "metal") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	set_surface(body, surface)
	var mesh := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = r
	cyl.bottom_radius = r
	cyl.height = h
	cyl.radial_segments = 16
	mesh.mesh = cyl
	mesh.material_override = mat
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = r
	shape.height = h
	col.shape = shape
	body.add_child(mesh)
	body.add_child(col)
	parent.add_child(body)
	body.position = pos
	return body


static func detailed_crate(parent: Node3D, pos: Vector3, size: Vector3 = Vector3(2.2, 1.5, 2.2), yaw: float = 0.0) -> StaticBody3D:
	## Wooden crate with edge banding, corner plates, latch, wear.
	var wood := PbrMaterialsScript.worn_surface(Color(0.48, 0.32, 0.18), 0.05, 0.78, 3)
	var metal := PbrMaterialsScript.metal_paint(Color(0.25, 0.26, 0.28), Color(0, 0, 0, 0), 7)
	var rust := PbrMaterialsScript.rust(Color(0.4, 0.2, 0.1), 41)
	var body := make_box(parent, size, pos, wood, yaw, "wood")
	# Edge bands
	var band_h := 0.06
	_deco_box(body, Vector3(size.x + 0.04, band_h, size.z + 0.04), Vector3(0, size.y * 0.5 - 0.08, 0), metal)
	_deco_box(body, Vector3(size.x + 0.04, band_h, size.z + 0.04), Vector3(0, -size.y * 0.5 + 0.08, 0), rust)
	# Corner plates
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_deco_box(body, Vector3(0.18, size.y * 0.7, 0.18), Vector3(sx * size.x * 0.42, 0, sz * size.z * 0.42), metal)
	# Latch / plaque
	_deco_box(body, Vector3(0.35, 0.12, 0.04), Vector3(0, 0.15, size.z * 0.5 + 0.02), metal)
	_deco_box(body, Vector3(0.08, 0.08, 0.06), Vector3(0.12, 0.15, size.z * 0.5 + 0.04), rust)
	return body


static func railing(parent: Node3D, from: Vector3, to: Vector3, height: float = 1.1) -> void:
	var metal := PbrMaterialsScript.brushed_steel(Color(0.3, 0.32, 0.34), 11)
	var mid := (from + to) * 0.5
	var dir := to - from
	var len := dir.length()
	if len < 0.1:
		return
	var yaw := atan2(dir.x, dir.z)
	make_box(parent, Vector3(0.08, height, len), mid + Vector3(0, height * 0.5, 0), metal, yaw, "metal")
	# Top rail
	make_box(parent, Vector3(0.1, 0.06, len + 0.05), mid + Vector3(0, height, 0), metal, yaw, "metal")
	# Posts
	var posts := maxi(2, int(len / 2.5) + 1)
	for i in posts:
		var t := float(i) / float(posts - 1)
		var p := from.lerp(to, t)
		make_cyl(parent, 0.04, height, p + Vector3(0, height * 0.5, 0), metal, "metal")


static func ground_clutter(parent: Node3D, center: Vector3, radius: float = 8.0, count: int = 18) -> void:
	## Near-field debris: rocks, scrap, weeds (visual only / tiny colliders).
	var rock := PbrMaterialsScript.worn_surface(Color(0.35, 0.34, 0.3), 0.08, 0.9, 1)
	var scrap := PbrMaterialsScript.rust()
	var weed := PbrMaterialsScript.cloth(Color(0.22, 0.38, 0.18), 21)
	for i in count:
		var a := randf() * TAU
		var d := randf() * radius
		var p := center + Vector3(cos(a) * d, 0.0, sin(a) * d)
		match i % 5:
			0, 1:
				_deco_box(parent, Vector3(randf_range(0.15, 0.45), randf_range(0.06, 0.18), randf_range(0.12, 0.35)), p + Vector3(0, 0.06, 0), rock, randf() * 60.0)
			2:
				_deco_box(parent, Vector3(0.35, 0.05, 0.2), p + Vector3(0, 0.03, 0), scrap, randf() * 90.0)
			3:
				_deco_box(parent, Vector3(0.04, randf_range(0.2, 0.45), 0.04), p + Vector3(0, 0.15, 0), weed)
			_:
				_deco_box(parent, Vector3(0.12, 0.04, 0.08), p + Vector3(0, 0.02, 0), scrap, randf() * 40.0)


static func pipe_run(parent: Node3D, pos: Vector3, length: float = 6.0, yaw: float = 0.0) -> void:
	var metal := PbrMaterialsScript.metal_paint(Color(0.4, 0.38, 0.3), Color(0, 0, 0, 0), 11)
	var rust := PbrMaterialsScript.rust()
	var body := make_cyl(parent, 0.18, length, pos, metal, "metal")
	body.rotation = Vector3(0.0, yaw, deg_to_rad(90.0))
	_deco_box(parent, Vector3(0.45, 0.12, 0.45), pos + Vector3(0, -0.35, 0), rust)



static func wall_plaque(parent: Node3D, pos: Vector3, yaw: float = 0.0) -> void:
	var metal := PbrMaterialsScript.brushed_steel()
	var accent := PbrMaterialsScript.metal_paint(Color(0.7, 0.35, 0.1), Color(0.9, 0.4, 0.1), 7)
	_deco_box(parent, Vector3(0.8, 0.45, 0.05), pos, metal, yaw)
	_deco_box(parent, Vector3(0.55, 0.08, 0.06), pos + Vector3(0, 0.05, 0.02), accent, yaw)


static func _deco_box(parent: Node, size: Vector3, pos: Vector3, mat: Material, yaw_deg: float = 0.0) -> void:
	## Visual-only decoration (no collider) for micro-detail budget.
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = mat
	mesh.position = pos
	mesh.rotation_degrees.y = yaw_deg
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)


static func setup_environment(host: Node3D, outdoor: bool = true) -> void:
	## Shared sky / SSAO / fog / sun — prefer HDRI when present.
	PolishConfigScript.apply_quality()
	PbrMaterialsScript.warm_cache()
	var AssetLibraryScript = load("res://scripts/render/asset_library.gd")
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_energy = 1.35 if outdoor else 0.55
	sun.light_color = Color(1.0, 0.95, 0.88) if outdoor else Color(0.85, 0.9, 1.0)
	sun.shadow_enabled = true
	if PolishConfigScript.SHADOW_SPLITS <= 2:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	else:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.shadow_blur = PolishConfigScript.SHADOW_BLUR
	sun.rotation_degrees = Vector3(-48, 38, 0) if outdoor else Vector3(-25, 20, 0)
	host.add_child(sun)

	var env_node := WorldEnvironment.new()
	var e := Environment.new()
	var sky_tex: Texture = null
	if outdoor and ResourceLoader.exists(AssetLibraryScript.SKY_HDR):
		sky_tex = load(AssetLibraryScript.SKY_HDR)
	elif outdoor and FileAccess.file_exists(AssetLibraryScript.SKY_HDR):
		# HDR may need editor import; try Image load as fallback fails for HDR — use ProceduralSky
		pass
	if sky_tex is Texture2D:
		e.background_mode = Environment.BG_SKY
		var sky := Sky.new()
		var mat := PanoramaSkyMaterial.new()
		mat.panorama = sky_tex
		sky.sky_material = mat
		e.sky = sky
		e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		e.ambient_light_energy = 0.55
	else:
		e.background_mode = Environment.BG_COLOR
		e.background_color = Color(0.42, 0.58, 0.72) if outdoor else Color(0.12, 0.14, 0.16)
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(0.55, 0.62, 0.7) if outdoor else Color(0.35, 0.38, 0.42)
		e.ambient_light_energy = 0.42 if outdoor else 0.28
		# Procedural sky backup
		if outdoor:
			e.background_mode = Environment.BG_SKY
			var psky := Sky.new()
			var pmat := ProceduralSkyMaterial.new()
			pmat.sky_top_color = Color(0.35, 0.55, 0.85)
			pmat.sky_horizon_color = Color(0.7, 0.75, 0.8)
			pmat.ground_bottom_color = Color(0.2, 0.22, 0.2)
			pmat.ground_horizon_color = Color(0.45, 0.48, 0.42)
			psky.sky_material = pmat
			e.sky = psky
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 1.05
	if PolishConfigScript.ENABLE_GLOW:
		e.glow_enabled = true
		e.glow_intensity = 0.22
		e.glow_bloom = 0.04
	if PolishConfigScript.ENABLE_SSAO:
		e.ssao_enabled = true
		e.ssao_radius = 1.4
		e.ssao_intensity = 1.8
		e.ssao_power = 1.5
	if PolishConfigScript.ENABLE_FOG:
		e.fog_enabled = true
		e.fog_light_color = Color(0.65, 0.72, 0.8) if outdoor else Color(0.25, 0.28, 0.3)
		e.fog_density = 0.0018 if outdoor else 0.004
		e.fog_aerial_perspective = 0.35 if outdoor else 0.1
		e.fog_sky_affect = 0.5
	if PolishConfigScript.ENABLE_VOLUMETRIC_FOG:
		e.volumetric_fog_enabled = true
		e.volumetric_fog_density = 0.012
	env_node.environment = e
	host.add_child(env_node)

	if outdoor:
		_add_skyline(host)


static func _add_skyline(host: Node3D) -> void:
	var AssetLibraryScript = load("res://scripts/render/asset_library.gd")
	var root := Node3D.new()
	root.name = "FarSkyline"
	host.add_child(root)
	# Real Kenney buildings when available
	var paths: Array = AssetLibraryScript.PROP_BUILDINGS
	var placed := 0
	for i in 10:
		var path: String = paths[i % paths.size()]
		var b: Node3D = AssetLibraryScript.instantiate(path)
		if b == null:
			continue
		root.add_child(b)
		var x := -50.0 + i * 10.0 + randf_range(-2, 2)
		b.position = Vector3(x, 0.0, -58.0 + randf_range(-4, 4))
		b.scale = Vector3(3.5, 3.5, 3.5) * randf_range(0.9, 1.3)
		b.rotation.y = randf() * TAU
		placed += 1
	for i in 8:
		var tp: String = AssetLibraryScript.PROP_TREES[i % AssetLibraryScript.PROP_TREES.size()]
		var t: Node3D = AssetLibraryScript.instantiate(tp)
		if t == null:
			continue
		root.add_child(t)
		t.position = Vector3(-45.0 + i * 12.0, 0.0, 58.0)
		t.scale = Vector3(4, 4, 4)
	if placed == 0:
		# Fallback flat silhouettes
		var sil := PbrMaterialsScript.worn_surface(Color(0.28, 0.34, 0.4), 0.0, 0.95, 1)
		for i in 14:
			var x := -55.0 + i * 8.5
			_deco_box(root, Vector3(randf_range(3, 7), randf_range(6, 20), 2.0), Vector3(x, 8.0, -62.0), sil)
