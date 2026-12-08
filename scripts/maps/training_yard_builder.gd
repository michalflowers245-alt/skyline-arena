extends Node3D

## Bright readable training yard: pads, jet rings, targets, weak bots.

const PbrMaterialsScript = preload("res://scripts/render/pbr_materials.gd")
const MapPropBuilderScript = preload("res://scripts/maps/map_prop_builder.gd")

func _ready() -> void:
	_build()


func _mat(color: Color, emission: float = 0.0, metal: float = 0.05) -> StandardMaterial3D:
	if emission > 0.0:
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.35
		m.metallic = metal
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
		return m
	return PbrMaterialsScript.worn_surface(color, metal, 0.72, int(color.r * 100 + color.g * 10))


func _box(parent: Node, size: Vector3, pos: Vector3, color: Color, emission: float = 0.0, surface: String = "concrete") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("surface", surface)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	if emission > 0.0:
		mesh.material_override = _mat(color, emission)
	else:
		var tm := PbrMaterialsScript.for_surface(surface, size)
		tm = tm.duplicate()
		tm.albedo_color = color
		mesh.material_override = tm
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(mesh)
	body.add_child(col)
	parent.add_child(body)
	body.position = pos
	return body


func _ring(parent: Node, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 1.2
	tor.outer_radius = 1.55
	mi.mesh = tor
	mi.material_override = _mat(Color(0.2, 0.95, 0.85), 1.8)
	mi.rotation_degrees = Vector3(90, 0, 0)
	parent.add_child(mi)
	mi.position = pos
	var lbl := Label3D.new()
	lbl.text = "喷气穿环"
	lbl.font_size = 40
	lbl.pixel_size = 0.01
	lbl.position = pos + Vector3(0, 1.2, 0)
	parent.add_child(lbl)


func _build() -> void:
	PbrMaterialsScript.warm_cache()
	var root := Node3D.new()
	root.name = "Geo"
	add_child(root)

	# Floor layers
	_box(root, Vector3(70, 2, 70), Vector3(0, -1, 0), Color(0.18, 0.32, 0.28), 0.0, "concrete")
	_box(root, Vector3(14, 0.4, 14), Vector3(0, 0.2, 0), Color(0.25, 0.45, 0.4), 0.2, "concrete")
	# Grass / metal / wood sample strips for footstep testing
	_box(root, Vector3(6, 0.08, 4), Vector3(-8, 0.05, 4), Color(0.2, 0.38, 0.16), 0.0, "grass")
	_box(root, Vector3(6, 0.08, 4), Vector3(8, 0.05, 4), Color(0.45, 0.46, 0.48), 0.0, "metal")
	_box(root, Vector3(4, 0.08, 4), Vector3(0, 0.05, 8), Color(0.5, 0.32, 0.18), 0.0, "wood")
	_box(root, Vector3(4, 0.05, 3), Vector3(5, 0.04, -3), Color(0.3, 0.45, 0.55), 0.15, "water")
	MapPropBuilderScript.ground_clutter(root, Vector3(0, 0, 0), 12.0, 22)
	MapPropBuilderScript.detailed_crate(root, Vector3(-5, 0.75, -4))
	MapPropBuilderScript.detailed_crate(root, Vector3(6, 0.75, -6), Vector3(2.0, 1.4, 2.0), 0.4)

	# Three platforms at different heights
	_box(root, Vector3(8, 1, 8), Vector3(-14, 2.5, -10), Color(0.35, 0.4, 0.55))
	_box(root, Vector3(8, 1, 8), Vector3(14, 5.0, -8), Color(0.55, 0.4, 0.3))
	_box(root, Vector3(10, 1, 6), Vector3(0, 8.0, -18), Color(0.3, 0.55, 0.5), 0.35)

	# Stairs to first pad
	for i in 5:
		_box(root, Vector3(3, 0.5, 2), Vector3(-14, 0.25 + i * 0.5, -2 - i * 1.2), Color(0.45, 0.48, 0.4))

	# Jet rings along a climb path
	_ring(root, Vector3(0, 3.5, -6))
	_ring(root, Vector3(4, 6.0, -12))
	_ring(root, Vector3(0, 9.5, -16))

	# Soft walls (tall, marked) — aligned with CombatBalance.ARENA_HALF
	var half := 34.0
	var wh := 22.0
	_box(root, Vector3(half * 2.0 + 2.0, wh, 2.2), Vector3(0, wh * 0.5, -half), Color(0.18, 0.12, 0.1))
	_box(root, Vector3(half * 2.0 + 2.0, wh, 2.2), Vector3(0, wh * 0.5, half), Color(0.18, 0.12, 0.1))
	_box(root, Vector3(2.2, wh, half * 2.0 + 2.0), Vector3(-half, wh * 0.5, 0), Color(0.18, 0.12, 0.1))
	_box(root, Vector3(2.2, wh, half * 2.0 + 2.0), Vector3(half, wh * 0.5, 0), Color(0.18, 0.12, 0.1))
	# Warning stripe + labels
	for z in [-half + 0.6, half - 0.6]:
		_box(root, Vector3(half * 2.0 - 2.0, 0.35, 0.8), Vector3(0, 0.2, z), Color(0.95, 0.55, 0.15), 0.8)
	for x in [-half + 0.6, half - 0.6]:
		_box(root, Vector3(0.8, 0.35, half * 2.0 - 2.0), Vector3(x, 0.2, 0), Color(0.95, 0.55, 0.15), 0.8)
	for pos in [Vector3(0, 3, -half + 1.2), Vector3(0, 3, half - 1.2), Vector3(-half + 1.2, 3, 0), Vector3(half - 1.2, 3, 0)]:
		var bl := Label3D.new()
		bl.text = "出界"
		bl.font_size = 42
		bl.pixel_size = 0.015
		bl.position = pos
		bl.modulate = Color(1.0, 0.55, 0.2)
		root.add_child(bl)

	# Cover crates
	for p in [Vector3(-5, 0.7, 6), Vector3(5, 0.7, 8), Vector3(-8, 0.7, -4)]:
		_box(root, Vector3(2, 1.4, 2), p, Color(0.6, 0.45, 0.25))

	# --- Mobility lab add-ons ---
	# Slide ramp (downhill)
	_box(root, Vector3(6, 0.5, 14), Vector3(18, 1.5, 8), Color(0.4, 0.55, 0.45))
	var ramp := _box(root, Vector3(6, 0.4, 12), Vector3(18, 0.8, 18), Color(0.45, 0.5, 0.35))
	ramp.rotation_degrees = Vector3(-18, 0, 0)
	# Climb wall (ledge ~2.8m)
	_box(root, Vector3(6, 2.8, 1.2), Vector3(-18, 1.4, 8), Color(0.5, 0.48, 0.4))
	_box(root, Vector3(6, 0.4, 3), Vector3(-18, 2.95, 6.2), Color(0.45, 0.55, 0.5))
	# Launch pad
	_box(root, Vector3(4, 0.5, 4), Vector3(0, 0.35, 16), Color(0.2, 0.9, 0.7), 1.2)
	var pad_area := Area3D.new()
	pad_area.position = Vector3(0, 1.0, 16)
	var pad_col := CollisionShape3D.new()
	var pad_shape := BoxShape3D.new()
	pad_shape.size = Vector3(3.5, 1.2, 3.5)
	pad_col.shape = pad_shape
	pad_area.add_child(pad_col)
	pad_area.body_entered.connect(func(b: Node3D):
		if b is CharacterBody3D:
			(b as CharacterBody3D).velocity.y = maxf((b as CharacterBody3D).velocity.y, 14.0)
			(b as CharacterBody3D).velocity.z -= 6.0
	)
	root.add_child(pad_area)
	var pad_lbl := Label3D.new()
	pad_lbl.text = "跳台"
	pad_lbl.font_size = 48
	pad_lbl.pixel_size = 0.012
	pad_lbl.position = Vector3(0, 1.5, 16)
	root.add_child(pad_lbl)
	# Glide test high ledge
	_box(root, Vector3(8, 1, 4), Vector3(-10, 12, 20), Color(0.35, 0.5, 0.6), 0.4)
	_box(root, Vector3(3, 12, 3), Vector3(-10, 6, 20), Color(0.3, 0.35, 0.4))
	# Mid street corridor
	_box(root, Vector3(2, 3, 16), Vector3(8, 1.5, -2), Color(0.32, 0.34, 0.36))
	_box(root, Vector3(2, 3, 16), Vector3(12, 1.5, -2), Color(0.32, 0.34, 0.36))
	# Far highground
	_box(root, Vector3(10, 1, 6), Vector3(22, 7, -20), Color(0.4, 0.35, 0.3))
	_box(root, Vector3(2, 7, 2), Vector3(22, 3.5, -20), Color(0.3, 0.28, 0.25))

	# Shared fidelity lighting (SSAO + fog + skyline)
	MapPropBuilderScript.setup_environment(self, true)

	var fill := OmniLight3D.new()
	fill.light_energy = 0.9
	fill.omni_range = 45
	fill.position = Vector3(0, 16, 0)
	add_child(fill)

	var title := Label3D.new()
	title.text = "机动训练场 · 冲刺滑铲攀爬喷气"
	title.font_size = 64
	title.pixel_size = 0.02
	title.position = Vector3(0, 4, 10)
	title.modulate = Color(0.7, 1.0, 0.9)
	root.add_child(title)

	# Clear training route markers
	_guide_label(root, Vector3(0, 2.2, 2), "① 起步区\nWASD 移动 · Shift 冲刺", Color(0.85, 1.0, 0.9))
	_guide_label(root, Vector3(0, 2.8, -4), "② 喷气穿环\n空中再按空格", Color(0.4, 1.0, 0.95))
	_guide_label(root, Vector3(-14, 4.2, -8), "③ 高台\n楼梯 / 攀爬上墙", Color(0.95, 0.9, 0.5))
	_guide_label(root, Vector3(18, 3.0, 10), "④ 滑铲坡\nShift 冲刺 + C", Color(0.95, 0.7, 0.4))
	_guide_label(root, Vector3(0, 2.2, 14), "⑤ 跳台\n踩上弹射", Color(0.3, 1.0, 0.75))
	_guide_label(root, Vector3(8, 2.5, 6), "⑥ 靶子射击区\n1=AK · 2=M4 · 3=DMR · R换弹", Color(1.0, 0.55, 0.45))
	_guide_label(root, Vector3(-8, 1.4, 4), "脚步：草地", Color(0.45, 0.85, 0.4))
	_guide_label(root, Vector3(8, 1.4, 4), "脚步：金属", Color(0.75, 0.8, 0.85))
	_guide_label(root, Vector3(0, 1.4, 8), "脚步：木板", Color(0.85, 0.65, 0.4))


func _guide_label(parent: Node, pos: Vector3, text: String, color: Color) -> void:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.font_size = 36
	lbl.pixel_size = 0.012
	lbl.position = pos
	lbl.modulate = color
	lbl.outline_modulate = Color(0, 0, 0, 0.85)
	lbl.outline_size = 8
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(lbl)
