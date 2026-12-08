class_name ViewmodelBuilder
extends RefCounted

## FP weapons: prefer Kenney glTF meshes; fall back to procedural detail.

const PbrMaterialsScript = preload("res://scripts/render/pbr_materials.gd")
const AssetLibraryScript = preload("res://scripts/render/asset_library.gd")


static func clear_except_muzzle(viewmodel: Node3D) -> void:
	var to_free: Array = []
	for c in viewmodel.get_children():
		if c.name != "Muzzle":
			to_free.append(c)
	for c in to_free:
		viewmodel.remove_child(c)
		c.free()


static func _mat(color: Color, rough: float = 0.45, metal: float = 0.15, emit: Color = Color(0, 0, 0, 0), emit_e: float = 0.0) -> StandardMaterial3D:
	## Route through layered PBR when possible; keep emission path local.
	if emit_e > 0.0:
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = rough
		m.metallic = metal
		m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = emit_e
		return m
	if metal > 0.55:
		return PbrMaterialsScript.brushed_steel(color, 11)
	if rough > 0.8 and metal < 0.1:
		return PbrMaterialsScript.rubber(color, 17) if color.v < 0.2 else PbrMaterialsScript.cloth(color, 21)
	if metal < 0.15 and rough > 0.65:
		return PbrMaterialsScript.plastic(color, 29)
	return PbrMaterialsScript.worn_surface(color, metal, rough, 7)


static func _mi(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.position = pos
	n.rotation_degrees = rot
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)
	return n


static func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _mi(parent, mesh, mat, pos, rot)


static func _cyl(parent: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, segs: int = 16) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r_top
	mesh.bottom_radius = r_bot
	mesh.height = h
	mesh.radial_segments = segs
	return _mi(parent, mesh, mat, pos, rot)


static func _sphere(parent: Node3D, r: float, pos: Vector3, mat: Material, segs: int = 12) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = r
	mesh.height = r * 2.0
	mesh.radial_segments = segs
	mesh.rings = maxi(6, segs / 2)
	return _mi(parent, mesh, mat, pos)


static func _capsule(parent: Node3D, r: float, h: float, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := CapsuleMesh.new()
	mesh.radius = r
	mesh.height = h
	mesh.radial_segments = 12
	return _mi(parent, mesh, mat, pos, rot)


static func _palette(accent: Color) -> Dictionary:
	return {
		"steel": _mat(Color(0.22, 0.23, 0.25), 0.28, 0.82),
		"steel_dark": _mat(Color(0.1, 0.11, 0.12), 0.4, 0.7),
		"polymer": _mat(Color(0.12, 0.125, 0.13), 0.72, 0.08),
		"polymer_soft": _mat(Color(0.16, 0.17, 0.18), 0.85, 0.05),
		"rail": _mat(Color(0.18, 0.19, 0.2), 0.35, 0.75),
		"brass": _mat(Color(0.55, 0.42, 0.22), 0.35, 0.65),
		"skin": _mat(Color(0.78, 0.58, 0.45), 0.78, 0.0),
		"glove": _mat(Color(0.09, 0.1, 0.11), 0.88, 0.05),
		"sleeve": _mat(Color(0.13, 0.16, 0.18), 0.7, 0.12),
		"accent": _mat(accent, 0.35, 0.45, accent, 0.65),
		"accent_dim": _mat(accent.darkened(0.25), 0.4, 0.35, accent, 0.25),
		"glass": _mat(Color(0.25, 0.75, 0.95, 0.85), 0.12, 0.15, accent.lightened(0.2), 1.1),
		"sight_red": _mat(Color(1.0, 0.25, 0.15), 0.3, 0.2, Color(1.0, 0.3, 0.1), 2.2),
	}


static func _finish_palette(p: Dictionary) -> void:
	var g: StandardMaterial3D = p.glass
	g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA


static func _add_hand(parent: Node3D, origin: Vector3, scale_x: float, p: Dictionary) -> void:
	# Forearm
	_capsule(parent, 0.038 * absf(scale_x), 0.22, origin + Vector3(0.02 * scale_x, -0.02, 0.14), p.sleeve, Vector3(12, 0, 8 * scale_x))
	# Wrist cuff accent
	_cyl(parent, 0.042 * absf(scale_x), 0.042 * absf(scale_x), 0.028, origin + Vector3(0.015 * scale_x, -0.01, 0.04), p.accent, Vector3(90, 0, 0), 12)
	# Palm
	_box(parent, Vector3(0.07, 0.045, 0.09), origin + Vector3(0.0, -0.005, -0.02), p.glove, Vector3(8, 5 * scale_x, 0))
	# Fingers (3)
	for i in 3:
		var fx := (-0.02 + i * 0.02) * scale_x
		_capsule(parent, 0.011, 0.055, origin + Vector3(fx, 0.0, -0.075), p.glove, Vector3(25, 0, 0))
	# Thumb
	_capsule(parent, 0.012, 0.05, origin + Vector3(-0.035 * scale_x, 0.01, -0.03), p.skin, Vector3(10, 35 * scale_x, -40 * scale_x))


static func _add_arms(root: Node3D, p: Dictionary) -> void:
	# Right grip hand (near camera)
	_add_hand(root, Vector3(0.06, -0.08, 0.1), 1.0, p)
	# Left support hand on handguard
	_add_hand(root, Vector3(-0.1, -0.02, -0.42), -1.0, p)
	# Upper arm hints from camera edge
	_capsule(root, 0.045, 0.28, Vector3(0.14, -0.12, 0.32), p.sleeve, Vector3(35, -15, 20))
	_capsule(root, 0.042, 0.24, Vector3(-0.18, -0.06, -0.05), p.sleeve, Vector3(20, 25, -15))


static func _add_screws(parent: Node3D, origin: Vector3, count: int, mat: Material) -> void:
	## Micro fasteners along receiver rails.
	for i in count:
		_cyl(parent, 0.004, 0.004, 0.006, origin + Vector3(0.038, 0.02, -0.05 - i * 0.055), mat, Vector3(0, 0, 90), 8)


static func _add_wear_scratches(parent: Node3D, center: Vector3, mat: Material) -> void:
	## Thin dark streaks — reads as edge wear / machining marks.
	for i in 5:
		var o := Vector3(randf_range(-0.03, 0.03), randf_range(-0.02, 0.04), randf_range(-0.12, 0.08))
		_box(parent, Vector3(0.002, 0.0015, randf_range(0.04, 0.1)), center + o, mat, Vector3(0, randf_range(-8, 8), randf_range(-4, 4)))


static func _add_optic(root: Node3D, pos: Vector3, p: Dictionary) -> void:
	_box(root, Vector3(0.04, 0.035, 0.12), pos, p.polymer)
	_box(root, Vector3(0.048, 0.02, 0.04), pos + Vector3(0, -0.02, 0.02), p.rail) # mount
	_cyl(root, 0.018, 0.018, 0.07, pos + Vector3(0, 0.025, 0), p.steel_dark, Vector3(90, 0, 0), 14)
	_cyl(root, 0.014, 0.014, 0.02, pos + Vector3(0, 0.025, -0.04), p.glass, Vector3(90, 0, 0), 14)
	_cyl(root, 0.014, 0.014, 0.02, pos + Vector3(0, 0.025, 0.04), p.glass, Vector3(90, 0, 0), 14)
	_sphere(root, 0.004, pos + Vector3(0, 0.025, 0.01), p.sight_red, 8)
	_add_screws(root, pos + Vector3(0, -0.01, 0), 2, p.steel)


static func _add_view_light(_root: Node3D, _accent: Color) -> void:
	# Disabled for performance (OmniLight per gun was costly)
	pass


static func build_rifle(viewmodel: Node3D, accent: Color, muzzle: Marker3D) -> void:
	## FP AK-47 — denser silhouette, wood/steel split, screws & wear.
	clear_except_muzzle(viewmodel)
	var root := Node3D.new()
	root.name = "AK47"
	viewmodel.add_child(root)
	root.position = Vector3(0.15, -0.14, -0.28)
	root.rotation_degrees = Vector3(2.0, 3.0, -1.0)
	root.scale = Vector3(1.15, 1.15, 1.15)

	var p := _palette(accent)
	_finish_palette(p)
	var wood: Material = PbrMaterialsScript.worn_surface(Color(0.32, 0.18, 0.09), 0.04, 0.8, 3)
	_add_arms(root, p)

	_box(root, Vector3(0.085, 0.11, 0.42), Vector3(0, 0.02, -0.12), p.steel)
	_box(root, Vector3(0.075, 0.045, 0.3), Vector3(0, 0.09, -0.16), p.steel)
	_box(root, Vector3(0.012, 0.04, 0.12), Vector3(0.045, 0.03, -0.06), p.steel_dark)
	_box(root, Vector3(0.06, 0.09, 0.22), Vector3(0, 0.0, 0.2), wood)
	_box(root, Vector3(0.08, 0.14, 0.045), Vector3(0, 0.0, 0.34), wood)
	_box(root, Vector3(0.055, 0.2, 0.085), Vector3(0, -0.14, -0.08), p.polymer, Vector3(12, 0, 0))
	_box(root, Vector3(0.05, 0.13, 0.07), Vector3(0, -0.12, 0.06), wood, Vector3(16, 0, 0))
	_box(root, Vector3(0.012, 0.04, 0.02), Vector3(0, -0.07, 0.05), p.steel)
	_box(root, Vector3(0.07, 0.08, 0.28), Vector3(0, 0.01, -0.44), wood)
	_box(root, Vector3(0.05, 0.025, 0.24), Vector3(0, 0.06, -0.44), p.steel)
	_cyl(root, 0.015, 0.016, 0.34, Vector3(0, 0.02, -0.75), p.steel, Vector3(90, 0, 0), 14)
	_cyl(root, 0.022, 0.024, 0.055, Vector3(0, 0.02, -0.58), p.steel_dark, Vector3(90, 0, 0), 12)
	_box(root, Vector3(0.02, 0.07, 0.02), Vector3(0, 0.07, -0.58), p.steel)
	_box(root, Vector3(0.045, 0.055, 0.07), Vector3(0, 0.12, -0.08), p.polymer)
	_cyl(root, 0.02, 0.022, 0.05, Vector3(0, 0.02, -0.94), p.steel, Vector3(90, 0, 0), 12)
	_box(root, Vector3(0.05, 0.018, 0.035), Vector3(0, 0.02, -0.94), p.steel)
	_box(root, Vector3(0.088, 0.014, 0.14), Vector3(0, 0.06, -0.12), p.accent)
	# Fidelity extras
	_add_screws(root, Vector3(0, 0.05, -0.1), 5, p.steel_dark)
	_add_wear_scratches(root, Vector3(0.04, 0.04, -0.15), p.steel_dark)
	_box(root, Vector3(0.025, 0.02, 0.04), Vector3(-0.04, -0.02, 0.02), p.brass) # selector
	_cyl(root, 0.008, 0.008, 0.03, Vector3(0.05, 0.0, 0.08), p.steel, Vector3(0, 0, 90), 8) # pin

	muzzle.position = Vector3(0.15, -0.12, -1.35)


static func build_m4(viewmodel: Node3D, accent: Color, muzzle: Marker3D) -> void:
	## FP M4-style carbine — flat receiver, rails, optic, polymer detail.
	clear_except_muzzle(viewmodel)
	var root := Node3D.new()
	root.name = "M4"
	viewmodel.add_child(root)
	root.position = Vector3(0.16, -0.135, -0.26)
	root.rotation_degrees = Vector3(1.5, 4.0, -1.5)
	root.scale = Vector3(1.14, 1.14, 1.14)

	var p := _palette(accent)
	_finish_palette(p)
	_add_arms(root, p)

	_box(root, Vector3(0.078, 0.09, 0.36), Vector3(0, 0.03, -0.1), p.steel)
	_box(root, Vector3(0.072, 0.055, 0.28), Vector3(0, -0.02, -0.06), p.polymer)
	_box(root, Vector3(0.05, 0.07, 0.1), Vector3(0, 0.12, 0.02), p.polymer)
	_box(root, Vector3(0.035, 0.04, 0.03), Vector3(0, 0.155, 0.05), p.steel_dark)
	_box(root, Vector3(0.07, 0.075, 0.26), Vector3(0, 0.02, -0.4), p.polymer_soft)
	for i in 6:
		_box(root, Vector3(0.062, 0.008, 0.012), Vector3(0, 0.065, -0.3 - i * 0.035), p.rail)
	_cyl(root, 0.012, 0.013, 0.32, Vector3(0, 0.025, -0.72), p.steel, Vector3(90, 0, 0), 14)
	_cyl(root, 0.018, 0.02, 0.045, Vector3(0, 0.025, -0.9), p.steel_dark, Vector3(90, 0, 0), 12)
	_box(root, Vector3(0.048, 0.2, 0.07), Vector3(0, -0.14, -0.06), p.polymer, Vector3(8, 0, 0))
	_box(root, Vector3(0.048, 0.12, 0.06), Vector3(0, -0.11, 0.1), p.polymer_soft, Vector3(14, 0, 0))
	_box(root, Vector3(0.055, 0.07, 0.2), Vector3(0, 0.02, 0.28), p.polymer)
	_box(root, Vector3(0.075, 0.11, 0.04), Vector3(0, 0.0, 0.4), p.polymer)
	_box(root, Vector3(0.08, 0.012, 0.12), Vector3(0, 0.055, -0.08), p.accent)
	_add_optic(root, Vector3(0, 0.14, -0.18), p)
	_add_screws(root, Vector3(0, 0.04, -0.05), 4, p.steel_dark)
	_add_wear_scratches(root, Vector3(0.035, 0.03, -0.2), p.steel_dark)
	_box(root, Vector3(0.03, 0.025, 0.05), Vector3(0.04, -0.01, 0.05), p.brass)

	muzzle.position = Vector3(0.16, -0.11, -1.2)

static func build_smg(viewmodel: Node3D, accent: Color, muzzle: Marker3D) -> void:
	## Legacy alias — M4 occupies slot 2
	build_m4(viewmodel, accent, muzzle)


static func build_pistol(viewmodel: Node3D, accent: Color, muzzle: Marker3D) -> void:
	clear_except_muzzle(viewmodel)
	var root := Node3D.new()
	root.name = "FPGun"
	viewmodel.add_child(root)
	root.position = Vector3(0.18, -0.16, -0.28)
	root.rotation_degrees = Vector3(2, 6, 0)
	var p := _palette(accent)
	_finish_palette(p)
	_add_arms(root, p)
	_box(root, Vector3(0.045, 0.07, 0.16), Vector3(0, 0.02, -0.04), p.steel)
	_box(root, Vector3(0.04, 0.1, 0.045), Vector3(0, -0.06, 0.02), p.polymer_soft, Vector3(8, 0, 0))
	_box(root, Vector3(0.038, 0.045, 0.1), Vector3(0, 0.01, -0.18), p.steel_dark)
	_cyl(root, 0.01, 0.01, 0.08, Vector3(0, 0.02, -0.28), p.steel, Vector3(90, 0, 0), 10)
	_box(root, Vector3(0.03, 0.035, 0.04), Vector3(0, 0.06, -0.02), p.polymer)
	if muzzle:
		muzzle.position = Vector3(0.18, -0.12, -0.62)


static func build_for_weapon(viewmodel: Node3D, weapon_id: String, accent: Color, muzzle: Marker3D) -> void:
	clear_except_muzzle(viewmodel)
	var root := Node3D.new()
	root.name = "FPRoot"
	viewmodel.add_child(root)
	root.position = Vector3(0.22, -0.18, -0.32)
	root.rotation_degrees = Vector3(2.0, 6.0, -2.0)
	var p := _palette(accent)
	_finish_palette(p)
	_add_arms(root, p)
	# Real mesh gun when available
	if AssetLibraryScript.attach_fp_gun(root, weapon_id, muzzle):
		if muzzle and muzzle.position.length() < 0.05:
			muzzle.position = Vector3(0.16, -0.12, -1.15)
		return
	# Procedural fallback
	if weapon_id == "smg" or weapon_id == "m4":
		_build_m4_parts(root, p, muzzle)
	elif weapon_id == "dmr":
		_build_rifle_parts(root, p, muzzle, true)
	elif weapon_id == "pistol":
		build_pistol(viewmodel, accent, muzzle)
	else:
		_build_rifle_parts(root, p, muzzle, false)


static func _build_rifle_parts(root: Node3D, p: Dictionary, muzzle: Marker3D, is_dmr: bool) -> void:
	var wood: Material = PbrMaterialsScript.worn_surface(Color(0.32, 0.18, 0.09), 0.04, 0.8, 3)
	_box(root, Vector3(0.085, 0.11, 0.42), Vector3(0, 0.02, -0.12), p.steel)
	_box(root, Vector3(0.075, 0.045, 0.3), Vector3(0, 0.09, -0.16), p.steel)
	_box(root, Vector3(0.055, 0.2, 0.085), Vector3(0, -0.14, -0.08), p.polymer, Vector3(12, 0, 0))
	_cyl(root, 0.015, 0.016, 0.34 if not is_dmr else 0.42, Vector3(0, 0.02, -0.75), p.steel, Vector3(90, 0, 0), 14)
	if is_dmr:
		_add_optic(root, Vector3(0, 0.16, -0.12), p)
	if muzzle:
		muzzle.position = Vector3(0.15, -0.12, -1.35 if not is_dmr else -1.5)


static func _build_m4_parts(root: Node3D, p: Dictionary, muzzle: Marker3D) -> void:
	_box(root, Vector3(0.078, 0.09, 0.36), Vector3(0, 0.03, -0.1), p.steel)
	_box(root, Vector3(0.07, 0.075, 0.26), Vector3(0, 0.02, -0.4), p.polymer_soft)
	_cyl(root, 0.012, 0.013, 0.32, Vector3(0, 0.025, -0.72), p.steel, Vector3(90, 0, 0), 14)
	_add_optic(root, Vector3(0, 0.14, -0.18), p)
	if muzzle:
		muzzle.position = Vector3(0.16, -0.11, -1.2)


static func build_dmr(viewmodel: Node3D, accent: Color, muzzle: Marker3D) -> void:
	## Longer marksman rifle + scope rail.
	build_rifle(viewmodel, accent, muzzle)
	var gun := viewmodel.get_node_or_null("AK47")
	if gun:
		gun.name = "DMR"
		gun.scale = Vector3(1.12, 1.12, 1.22)
		var p := _palette(accent)
		_finish_palette(p)
		_add_optic(gun, Vector3(0, 0.16, -0.12), p)
		_cyl(gun, 0.028, 0.03, 0.12, Vector3(0, 0.02, -1.05), p.steel_dark, Vector3(90, 0, 0), 12) # suppressor hint
	if muzzle:
		muzzle.position.z -= 0.18


static func build_world_weapon(parent: Node3D, weapon_id: String, accent: Color, muzzle: Marker3D) -> void:
	## Detailed CS-style AK-47 / MP9 world models.
	clear_except_muzzle(parent)
	var root := Node3D.new()
	root.name = "WorldGun"
	parent.add_child(root)
	root.scale = Vector3(1.05, 1.05, 1.05)
	var p := _palette(accent)
	_finish_palette(p)
	var wood: Material = _mat(Color(0.28, 0.16, 0.08), 0.75, 0.05)
	var black: Material = p.polymer
	var steel: Material = p.steel
	if weapon_id == "smg" or weapon_id == "m4":
		# M4 carbine world
		_box(root, Vector3(0.065, 0.085, 0.3), Vector3(0, 0.025, -0.08), steel)
		_box(root, Vector3(0.06, 0.05, 0.24), Vector3(0, -0.02, -0.05), black)
		_box(root, Vector3(0.045, 0.06, 0.08), Vector3(0, 0.1, 0.02), black)
		_box(root, Vector3(0.058, 0.065, 0.2), Vector3(0, 0.02, -0.32), p.polymer_soft)
		_cyl(root, 0.011, 0.012, 0.26, Vector3(0, 0.025, -0.58), steel, Vector3(90, 0, 0), 10)
		_box(root, Vector3(0.042, 0.16, 0.06), Vector3(0, -0.11, -0.05), black, Vector3(6, 0, 0))
		_box(root, Vector3(0.045, 0.1, 0.05), Vector3(0, -0.09, 0.08), p.polymer_soft, Vector3(12, 0, 0))
		_box(root, Vector3(0.05, 0.06, 0.16), Vector3(0, 0.02, 0.22), black)
		for i in 5:
			_box(root, Vector3(0.055, 0.008, 0.01), Vector3(0, 0.06, -0.22 - i * 0.03), p.rail)
		if muzzle:
			muzzle.position = Vector3(0, 0.025, -0.72)
	else:
		# AK-47 inspired
		_box(root, Vector3(0.075, 0.1, 0.4), Vector3(0, 0.02, -0.12), steel) # receiver
		_box(root, Vector3(0.07, 0.04, 0.28), Vector3(0, 0.09, -0.18), steel) # dust cover
		_box(root, Vector3(0.02, 0.035, 0.1), Vector3(0.04, 0.04, -0.05), p.steel_dark) # bolt
		_box(root, Vector3(0.055, 0.08, 0.2), Vector3(0, 0.0, 0.18), wood) # stock
		_box(root, Vector3(0.07, 0.12, 0.04), Vector3(0, 0.0, 0.3), wood)
		_box(root, Vector3(0.05, 0.18, 0.08), Vector3(0, -0.12, -0.08), black, Vector3(10, 0, 0)) # mag curve
		_box(root, Vector3(0.045, 0.12, 0.065), Vector3(0, -0.1, 0.05), wood, Vector3(14, 0, 0)) # grip
		_box(root, Vector3(0.01, 0.04, 0.02), Vector3(0, -0.06, 0.04), steel) # trigger
		_box(root, Vector3(0.065, 0.07, 0.26), Vector3(0, 0.01, -0.42), wood) # handguard
		_box(root, Vector3(0.05, 0.02, 0.22), Vector3(0, 0.055, -0.42), steel) # gas tube
		_cyl(root, 0.014, 0.015, 0.28, Vector3(0, 0.02, -0.7), steel, Vector3(90, 0, 0), 12)
		_cyl(root, 0.02, 0.022, 0.05, Vector3(0, 0.02, -0.55), steel, Vector3(90, 0, 0), 10) # gas block
		_box(root, Vector3(0.02, 0.06, 0.02), Vector3(0, 0.06, -0.55), steel) # front sight
		_box(root, Vector3(0.04, 0.05, 0.06), Vector3(0, 0.1, -0.05), black) # rear sight block
		_cyl(root, 0.018, 0.02, 0.04, Vector3(0, 0.02, -0.86), steel, Vector3(90, 0, 0), 10) # muzzle brake
		_box(root, Vector3(0.045, 0.015, 0.03), Vector3(0, 0.02, -0.86), steel)
		# Side rails / detail
		_box(root, Vector3(0.01, 0.04, 0.18), Vector3(0.04, 0.03, -0.15), p.rail)
		_box(root, Vector3(0.078, 0.012, 0.1), Vector3(0, 0.06, -0.1), p.accent)
		if muzzle:
			muzzle.position = Vector3(0, 0.02, -0.92)
