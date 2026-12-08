extends Node3D

## Fidelity arena — layered env, detailed cover, surface metas, SSAO/fog.

const MapPropBuilderScript = preload("res://scripts/maps/map_prop_builder.gd")
const PbrMaterialsScript = preload("res://scripts/render/pbr_materials.gd")
const PolishConfigScript = preload("res://scripts/render/polish_config.gd")
const DestructibleScript = preload("res://scripts/maps/destructible_prop.gd")


func _ready() -> void:
	_build()


func _build() -> void:
	PbrMaterialsScript.warm_cache()
	var root := Node3D.new()
	root.name = "Geo"
	add_child(root)

	var concrete := PbrMaterialsScript.worn_surface(Color(0.28, 0.3, 0.28), 0.06, 0.82, 1)
	var plaza := PbrMaterialsScript.worn_surface(Color(0.36, 0.38, 0.35), 0.08, 0.7, 3)
	var bridge := PbrMaterialsScript.metal_paint(Color(0.42, 0.4, 0.34), Color(0, 0, 0, 0), 7)
	var tower := PbrMaterialsScript.worn_surface(Color(0.3, 0.38, 0.42), 0.1, 0.75, 11)
	var wall := PbrMaterialsScript.worn_surface(Color(0.2, 0.14, 0.12), 0.05, 0.88, 17)
	var trim := PbrMaterialsScript.metal_paint(Color(0.9, 0.45, 0.12), Color(0.95, 0.5, 0.15), 7)
	var grass := PbrMaterialsScript.cloth(Color(0.2, 0.32, 0.16), 21)
	var metal := PbrMaterialsScript.brushed_steel()

	# --- Near ground layers ---
	MapPropBuilderScript.make_box(root, Vector3(80, 2, 80), Vector3(0, -1, 0), null, 0.0, "asphalt")
	# Patchy grass strips
	for i in 8:
		var gx := randf_range(-30, 30)
		var gz := randf_range(-30, 30)
		MapPropBuilderScript.make_box(root, Vector3(randf_range(4, 9), 0.08, randf_range(3, 7)), Vector3(gx, 0.04, gz), null, randf() * 0.5, "grass")

	# Plaza mid
	MapPropBuilderScript.make_box(root, Vector3(16, 1, 16), Vector3(0, 0.5, 0), null, 0.0, "concrete")
	MapPropBuilderScript.railing(root, Vector3(-7.5, 1.0, -7.5), Vector3(7.5, 1.0, -7.5), 0.9)
	MapPropBuilderScript.railing(root, Vector3(-7.5, 1.0, 7.5), Vector3(7.5, 1.0, 7.5), 0.9)

	# High mid bridge + supports
	MapPropBuilderScript.make_box(root, Vector3(28, 1.2, 4.5), Vector3(0, 6, 0), bridge, 0.0, "metal")
	MapPropBuilderScript.make_box(root, Vector3(3.2, 6, 3.2), Vector3(-12, 3, 0), bridge, 0.0, "metal")
	MapPropBuilderScript.make_box(root, Vector3(3.2, 6, 3.2), Vector3(12, 3, 0), bridge, 0.0, "metal")
	MapPropBuilderScript.railing(root, Vector3(-13, 6.6, -1.8), Vector3(13, 6.6, -1.8), 0.85)
	MapPropBuilderScript.railing(root, Vector3(-13, 6.6, 1.8), Vector3(13, 6.6, 1.8), 0.85)
	MapPropBuilderScript.pipe_run(root, Vector3(0, 5.2, -2.4), 10.0, 0.0)

	# Side towers + mezzanine ledges
	for x in [-28.0, 28.0]:
		MapPropBuilderScript.make_box(root, Vector3(8, 1, 8), Vector3(x, 4, -18), tower, 0.0, "concrete")
		MapPropBuilderScript.make_box(root, Vector3(2.2, 8, 2.2), Vector3(x - 3, 2, -18), tower, 0.0, "concrete")
		MapPropBuilderScript.make_box(root, Vector3(2.2, 8, 2.2), Vector3(x + 3, 2, -18), tower, 0.0, "concrete")
		MapPropBuilderScript.make_box(root, Vector3(8, 1, 8), Vector3(x, 4, 18), PbrMaterialsScript.worn_surface(Color(0.42, 0.32, 0.26), 0.08, 0.78, 5), 0.0, "concrete")
		MapPropBuilderScript.make_box(root, Vector3(2.2, 8, 2.2), Vector3(x - 3, 2, 18), wall, 0.0, "concrete")
		MapPropBuilderScript.make_box(root, Vector3(2.2, 8, 2.2), Vector3(x + 3, 2, 18), wall, 0.0, "concrete")
		# Clutter on tower roofs
		MapPropBuilderScript.ground_clutter(root, Vector3(x, 4.6, -18), 3.5, 8)
		MapPropBuilderScript.wall_plaque(root, Vector3(x, 3.2, -13.8))

	# Climbable stepped walls
	for i in 5:
		MapPropBuilderScript.make_box(root, Vector3(6, 1, 2.2), Vector3(-20, 0.5 + i * 1.1, -6 + i * 0.2), plaza, 0.0, "concrete")
		MapPropBuilderScript.make_box(root, Vector3(6, 1, 2.2), Vector3(20, 0.5 + i * 1.1, 6 - i * 0.2), plaza, 0.0, "concrete")

	# Mid-height catwalk / vent tunnel (verticality)
	MapPropBuilderScript.make_box(root, Vector3(18, 0.5, 3), Vector3(-8, 3.2, 14), metal, 0.2, "metal")
	MapPropBuilderScript.make_box(root, Vector3(18, 0.5, 3), Vector3(8, 3.2, -14), metal, -0.2, "metal")
	MapPropBuilderScript.make_cyl(root, 1.2, 8.0, Vector3(0, 2.5, 22), metal, "metal").rotation = Vector3(deg_to_rad(90), 0, 0) # vent pipe

	# Cover crates (detailed)
	var covers := [
		Vector3(-6, 0.75, 8), Vector3(6, 0.75, -8), Vector3(-10, 0.75, -4),
		Vector3(10, 0.75, 4), Vector3(0, 0.75, 12), Vector3(0, 0.75, -12),
		Vector3(-16, 0.75, 10), Vector3(16, 0.75, -10),
		Vector3(-4, 0.75, -16), Vector3(5, 0.75, 16),
	]
	for p in covers:
		MapPropBuilderScript.detailed_crate(root, p, Vector3(2.2, 1.5, 2.2), randf_range(-0.3, 0.3))

	# Destructible wood barricades + glass panes
	_spawn_destructibles(root)

	# Flight lane platforms
	for z in [-24.0, 24.0]:
		MapPropBuilderScript.make_box(root, Vector3(20, 0.6, 4), Vector3(0, 9, z), tower, 0.0, "metal")
		MapPropBuilderScript.railing(root, Vector3(-9, 9.3, z - 1.6), Vector3(9, 9.3, z - 1.6), 0.7)

	# Perimeter walls
	var half := 34.0
	var wh := 18.0
	MapPropBuilderScript.make_box(root, Vector3(half * 2.0 + 2.0, wh, 2.2), Vector3(0, wh * 0.5, -half), null, 0.0, "brick")
	MapPropBuilderScript.make_box(root, Vector3(half * 2.0 + 2.0, wh, 2.2), Vector3(0, wh * 0.5, half), null, 0.0, "brick")
	MapPropBuilderScript.make_box(root, Vector3(2.2, wh, half * 2.0 + 2.0), Vector3(-half, wh * 0.5, 0), null, 0.0, "brick")
	MapPropBuilderScript.make_box(root, Vector3(2.2, wh, half * 2.0 + 2.0), Vector3(half, wh * 0.5, 0), null, 0.0, "brick")
	for z in [-half + 0.6, half - 0.6]:
		MapPropBuilderScript.make_box(root, Vector3(half * 2.0 - 2.0, 0.3, 0.7), Vector3(0, 0.18, z), trim, 0.0, "metal")
	for x in [-half + 0.6, half - 0.6]:
		MapPropBuilderScript.make_box(root, Vector3(0.7, 0.3, half * 2.0 - 2.0), Vector3(x, 0.18, 0), trim, 0.0, "metal")

	# Near-field clutter around plaza
	MapPropBuilderScript.ground_clutter(root, Vector3(0, 0, 0), 14.0, 28)
	MapPropBuilderScript.ground_clutter(root, Vector3(-12, 0, 10), 6.0, 10)
	MapPropBuilderScript.ground_clutter(root, Vector3(14, 0, -8), 6.0, 10)

	# Shallow water puddle (surface meta for footsteps)
	var water_mat := PbrMaterialsScript.glass(Color(0.25, 0.4, 0.5, 0.55))
	MapPropBuilderScript.make_box(root, Vector3(5, 0.05, 3.5), Vector3(8, 0.03, 6), water_mat, 0.2, "water")

	# Lighting / sky / fog / SSAO
	MapPropBuilderScript.setup_environment(self, true)
	var fill := OmniLight3D.new()
	fill.light_energy = 0.85
	fill.omni_range = 38
	fill.position = Vector3(0, 14, 0)
	fill.light_color = Color(0.9, 0.95, 1.0)
	add_child(fill)
	# Window-ish warm fill near east towers
	var warm := SpotLight3D.new()
	warm.light_energy = 2.2
	warm.spot_range = 28
	warm.spot_angle = 35
	warm.position = Vector3(22, 8, 0)
	warm.rotation_degrees = Vector3(-25, -90, 0)
	warm.light_color = Color(1.0, 0.85, 0.65)
	warm.shadow_enabled = true
	add_child(warm)


func _spawn_destructibles(root: Node3D) -> void:
	var spots := [
		{"pos": Vector3(-8, 1.2, 2), "kind": "wood"},
		{"pos": Vector3(9, 1.2, -3), "kind": "wood"},
		{"pos": Vector3(3, 1.4, 9), "kind": "glass"},
		{"pos": Vector3(-12, 1.4, -8), "kind": "glass"},
		{"pos": Vector3(14, 1.2, 8), "kind": "wood"},
	]
	for s in spots:
		var d := DestructibleScript.new()
		d.setup(s.kind)
		root.add_child(d)
		d.position = s.pos
