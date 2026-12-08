class_name CharacterMeshBuilder
extends RefCounted

## Original procedural bot character with simple arm and gear details.

const PbrMaterialsScript = preload("res://scripts/render/pbr_materials.gd")


static func _mat(color: Color, rough: float = 0.55, metal: float = 0.08, emit: Color = Color(0, 0, 0), emit_e: float = 0.0) -> StandardMaterial3D:
	if emit_e > 0.0:
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = rough
		m.metallic = metal
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = emit_e
		return m
	if metal > 0.35:
		return PbrMaterialsScript.metal_paint(color, color.lightened(0.15), 3)
	if rough > 0.78:
		return PbrMaterialsScript.cloth(color, 5)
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


static func _sphere(parent: Node3D, r: float, pos: Vector3, mat: Material, segs: int = 16) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = r
	mesh.height = r * 2.0
	mesh.radial_segments = segs
	mesh.rings = maxi(8, segs / 2)
	return _mi(parent, mesh, mat, pos)


static func _cyl(parent: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r_top
	mesh.bottom_radius = r_bot
	mesh.height = h
	mesh.radial_segments = 14
	return _mi(parent, mesh, mat, pos, rot)


static func _capsule(parent: Node3D, r: float, h: float, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := CapsuleMesh.new()
	mesh.radius = r
	mesh.height = h
	mesh.radial_segments = 14
	mesh.rings = 6
	return _mi(parent, mesh, mat, pos, rot)


static func _palette(accent: Color) -> Dictionary:
	var olive := Color(0.22, 0.24, 0.2)
	var charcoal := Color(0.14, 0.15, 0.145)
	var pouch := Color(0.18, 0.19, 0.17)
	return {
		"shirt": _mat(olive, 0.82, 0.02),
		"pants": _mat(Color(0.16, 0.17, 0.15), 0.8, 0.02),
		"carrier": _mat(charcoal, 0.7, 0.08),
		"pouch": _mat(pouch, 0.75, 0.05),
		"helmet": _mat(Color(0.12, 0.13, 0.12), 0.55, 0.15),
		"plastic": _mat(Color(0.12, 0.12, 0.12), 0.45, 0.2),
		"steel": _mat(Color(0.28, 0.29, 0.3), 0.35, 0.7),
		"skin": _mat(Color(0.78, 0.58, 0.46), 0.72, 0.0),
		"hair": _mat(Color(0.05, 0.04, 0.04), 0.9, 0.0),
		"boot": _mat(Color(0.08, 0.08, 0.075), 0.78, 0.05),
		"glove": _mat(Color(0.07, 0.07, 0.07), 0.85, 0.05),
		"accent": _mat(accent.darkened(0.25), 0.5, 0.2, accent, 0.2),
		"thrust": _mat(Color(0.3, 0.75, 0.9), 0.3, 0.1, Color(0.25, 0.8, 1.0), 0.9),
	}


static func _make_arm(parent: Node3D, name: String, side: float, p: Dictionary) -> Node3D:
	## Hierarchy: ArmX (shoulder) -> Upper -> Forearm -> Hand
	var arm := Node3D.new()
	arm.name = name
	arm.position = Vector3(0.22 * side, 1.42, 0.0)
	parent.add_child(arm)

	var upper := Node3D.new()
	upper.name = "Upper"
	arm.add_child(upper)
	_capsule(upper, 0.055, 0.28, Vector3(0.02 * side, -0.14, 0), p.shirt)
	_box(upper, Vector3(0.08, 0.07, 0.08), Vector3(0.02 * side, -0.26, 0.02), p.plastic) # elbow pad

	var forearm := Node3D.new()
	forearm.name = "Forearm"
	forearm.position = Vector3(0.03 * side, -0.3, 0.02)
	upper.add_child(forearm)
	_capsule(forearm, 0.048, 0.26, Vector3(0, -0.12, 0), p.shirt)

	var hand := Node3D.new()
	hand.name = "Hand"
	hand.position = Vector3(0, -0.26, 0.02)
	forearm.add_child(hand)
	_sphere(hand, 0.05, Vector3(0, 0, 0), p.glove)
	_box(hand, Vector3(0.035, 0.025, 0.055), Vector3(0.01 * side, -0.02, 0.04), p.glove)
	# Default A-pose so bots look natural without animator
	arm.rotation_degrees = Vector3(-20, 0, 35 * side)
	upper.rotation_degrees = Vector3(-15, 0, 0)
	forearm.rotation_degrees = Vector3(-25, 0, 0)
	return arm


static func build(parent: Node3D, suit: Color) -> void:
	var kids: Array = parent.get_children()
	for c in kids:
		parent.remove_child(c)
		c.free()

	var p := _palette(suit)

	# Legs
	_capsule(parent, 0.085, 0.42, Vector3(-0.12, 0.52, 0), p.pants)
	_capsule(parent, 0.085, 0.42, Vector3(0.12, 0.52, 0), p.pants)
	_capsule(parent, 0.075, 0.34, Vector3(-0.12, 0.18, 0.02), p.pants)
	_capsule(parent, 0.075, 0.34, Vector3(0.12, 0.18, 0.02), p.pants)
	_box(parent, Vector3(0.14, 0.12, 0.1), Vector3(-0.12, 0.38, 0.08), p.plastic)
	_box(parent, Vector3(0.14, 0.12, 0.1), Vector3(0.12, 0.38, 0.08), p.plastic)
	_box(parent, Vector3(0.13, 0.1, 0.26), Vector3(-0.12, 0.05, 0.05), p.boot)
	_box(parent, Vector3(0.13, 0.1, 0.26), Vector3(0.12, 0.05, 0.05), p.boot)
	_box(parent, Vector3(0.12, 0.12, 0.12), Vector3(-0.12, 0.12, 0), p.boot)
	_box(parent, Vector3(0.12, 0.12, 0.12), Vector3(0.12, 0.12, 0), p.boot)

	# Hips / belt
	_box(parent, Vector3(0.42, 0.14, 0.24), Vector3(0, 0.78, 0), p.pants)
	_box(parent, Vector3(0.46, 0.06, 0.26), Vector3(0, 0.86, 0), p.carrier)
	_box(parent, Vector3(0.14, 0.1, 0.08), Vector3(0, 0.86, 0.14), p.pouch)
	_box(parent, Vector3(0.08, 0.1, 0.1), Vector3(-0.24, 0.86, 0.02), p.pouch)
	_box(parent, Vector3(0.08, 0.1, 0.1), Vector3(0.24, 0.86, 0.02), p.pouch)
	# Drop-leg holster
	_box(parent, Vector3(0.02, 0.22, 0.02), Vector3(0.2, 0.62, 0.06), p.plastic)
	_box(parent, Vector3(0.1, 0.16, 0.08), Vector3(0.22, 0.52, 0.08), p.pouch)
	_box(parent, Vector3(0.06, 0.12, 0.04), Vector3(0.22, 0.52, 0.1), p.plastic)

	# Torso + plate carrier
	_capsule(parent, 0.19, 0.5, Vector3(0, 1.18, 0), p.shirt)
	_box(parent, Vector3(0.4, 0.38, 0.12), Vector3(0, 1.22, -0.12), p.carrier)
	_box(parent, Vector3(0.38, 0.12, 0.1), Vector3(0, 1.4, -0.13), p.carrier)
	for i in 3:
		var x := -0.12 + i * 0.12
		_box(parent, Vector3(0.09, 0.16, 0.08), Vector3(x, 1.18, -0.2), p.pouch)
		_box(parent, Vector3(0.08, 0.02, 0.07), Vector3(x, 1.26, -0.21), p.plastic)
	_box(parent, Vector3(0.08, 0.14, 0.08), Vector3(0.22, 1.28, -0.02), p.pouch)
	_cyl(parent, 0.008, 0.008, 0.32, Vector3(0.24, 1.48, 0.0), p.steel, Vector3(8, 0, 12))
	_box(parent, Vector3(0.16, 0.08, 0.06), Vector3(0, 1.36, -0.2), p.pouch)
	_box(parent, Vector3(0.06, 0.04, 0.01), Vector3(-0.14, 1.42, -0.185), p.accent)
	_box(parent, Vector3(0.1, 0.06, 0.22), Vector3(-0.14, 1.48, 0), p.carrier, Vector3(0, 0, 12))
	_box(parent, Vector3(0.1, 0.06, 0.22), Vector3(0.14, 1.48, 0), p.carrier, Vector3(0, 0, -12))

	# Back pack + thrusters
	_box(parent, Vector3(0.28, 0.32, 0.14), Vector3(0, 1.28, 0.2), p.carrier)
	_box(parent, Vector3(0.22, 0.1, 0.1), Vector3(0, 1.42, 0.22), p.pouch)
	_cyl(parent, 0.028, 0.03, 0.04, Vector3(-0.07, 1.02, 0.26), p.thrust)
	_cyl(parent, 0.028, 0.03, 0.04, Vector3(0.07, 1.02, 0.26), p.thrust)

	# Head + helmet
	_cyl(parent, 0.065, 0.07, 0.1, Vector3(0, 1.55, 0), p.skin)
	_sphere(parent, 0.145, Vector3(0, 1.72, 0), p.skin)
	_sphere(parent, 0.035, Vector3(-0.13, 1.72, 0), p.skin)
	_sphere(parent, 0.035, Vector3(0.13, 1.72, 0), p.skin)
	_box(parent, Vector3(0.22, 0.05, 0.16), Vector3(0, 1.82, 0.02), p.hair)
	_sphere(parent, 0.165, Vector3(0, 1.8, 0.02), p.helmet)
	_box(parent, Vector3(0.3, 0.08, 0.26), Vector3(0, 1.74, 0.02), p.helmet)
	_box(parent, Vector3(0.08, 0.1, 0.1), Vector3(-0.16, 1.74, 0.02), p.plastic)
	_box(parent, Vector3(0.08, 0.1, 0.1), Vector3(0.16, 1.74, 0.02), p.plastic)
	_box(parent, Vector3(0.04, 0.03, 0.08), Vector3(-0.18, 1.7, -0.06), p.plastic)
	_box(parent, Vector3(0.08, 0.05, 0.06), Vector3(0, 1.86, -0.1), p.plastic)
	_box(parent, Vector3(0.02, 0.04, 0.12), Vector3(-0.15, 1.82, 0.02), p.steel)
	_box(parent, Vector3(0.02, 0.04, 0.12), Vector3(0.15, 1.82, 0.02), p.steel)

	# Animatable arms (must stay after clear)
	_make_arm(parent, "ArmL", -1.0, p)
	_make_arm(parent, "ArmR", 1.0, p)

	# Fidelity extras: face hint, stitches, radio, extra pouches
	_box(parent, Vector3(0.06, 0.02, 0.03), Vector3(0, 1.68, 0.12), p.skin) # nose
	_box(parent, Vector3(0.03, 0.012, 0.01), Vector3(-0.05, 1.72, 0.13), p.hair) # brow L
	_box(parent, Vector3(0.03, 0.012, 0.01), Vector3(0.05, 1.72, 0.13), p.hair)
	_box(parent, Vector3(0.08, 0.015, 0.01), Vector3(0, 1.64, 0.13), p.skin) # mouth line
	# Vest stitch / webbing lines
	for i in 4:
		_box(parent, Vector3(0.34, 0.008, 0.01), Vector3(0, 1.08 + i * 0.08, -0.185), p.plastic)
	# Radio + cable
	_box(parent, Vector3(0.07, 0.12, 0.05), Vector3(-0.22, 1.35, 0.08), p.plastic)
	_cyl(parent, 0.006, 0.006, 0.18, Vector3(-0.2, 1.5, 0.05), p.steel, Vector3(20, 0, -10))
	# Side dump pouch layered
	_box(parent, Vector3(0.1, 0.14, 0.1), Vector3(-0.26, 1.1, -0.05), p.pouch)
	_box(parent, Vector3(0.09, 0.04, 0.09), Vector3(-0.26, 1.18, -0.05), p.plastic)
	# Fabric fold nubs on sleeves (static)
	_box(parent, Vector3(0.04, 0.08, 0.03), Vector3(-0.28, 1.35, 0.02), p.shirt, Vector3(10, 0, 20))
	_box(parent, Vector3(0.04, 0.08, 0.03), Vector3(0.28, 1.35, 0.02), p.shirt, Vector3(10, 0, -20))
