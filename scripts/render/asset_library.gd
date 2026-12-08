class_name AssetLibrary
extends RefCounted

## Loads licensed Kenney glTF assets. Bots use the original procedural fallback.

const FP_GUNS := {
	"ar": "res://assets/models/guns/fp_ar.glb",
	"smg": "res://assets/models/guns/fp_m4.glb",
	"m4": "res://assets/models/guns/fp_m4.glb",
	"dmr": "res://assets/models/guns/fp_dmr.glb",
}
const WORLD_GUNS := {
	"ar": "res://assets/models/guns/world_ar.glb",
	"smg": "res://assets/models/guns/world_m4.glb",
	"m4": "res://assets/models/guns/world_m4.glb",
	"dmr": "res://assets/models/guns/world_dmr.glb",
}
const BOT_HAND_BONE := "Skeleton_arm_joint_R__3_"
const SKY_HDR := "res://assets/env/sky_1k.hdr"
const PROP_BUILDINGS := [
	"res://assets/models/props/building-type-a.glb",
	"res://assets/models/props/building-type-d.glb",
	"res://assets/models/props/building-type-h.glb",
]
const PROP_TREES := [
	"res://assets/models/props/tree-large.glb",
	"res://assets/models/props/tree-small.glb",
]
const GUN_COLORMAP := "res://assets/models/guns/Textures/colormap.png"
const GUN_COLORMAP_ALT := "res://assets/models/guns/tex/colormap.png"


static func has(path: String) -> bool:
	return ResourceLoader.exists(path) or FileAccess.file_exists(path)


static func instantiate(path: String) -> Node3D:
	if not has(path):
		return null
	var res: Resource = load(path)
	if res == null:
		return null
	var node: Node = null
	if res is PackedScene:
		node = (res as PackedScene).instantiate()
	elif res is Mesh:
		var mi := MeshInstance3D.new()
		mi.mesh = res
		node = mi
	else:
		return null
	if node is Node3D:
		return node as Node3D
	var wrap := Node3D.new()
	wrap.add_child(node)
	return wrap


static func fp_gun_path(weapon_id: String) -> String:
	return str(FP_GUNS.get(weapon_id, FP_GUNS["ar"]))


static func world_gun_path(weapon_id: String) -> String:
	return str(WORLD_GUNS.get(weapon_id, WORLD_GUNS["ar"]))


static func attach_fp_gun(root: Node3D, weapon_id: String, muzzle: Marker3D) -> bool:
	## Returns true if a real mesh was attached.
	var gun := instantiate(fp_gun_path(weapon_id))
	if gun == null:
		return false
	gun.name = "MeshGun"
	root.add_child(gun)
	# Kenney blaster-r already aims along -Z (camera forward). Do NOT yaw 180.
	# Keep compact so it does not eat the crosshair FOV.
	gun.rotation_degrees = Vector3(2, 4, -2)
	gun.scale = Vector3(0.62, 0.62, 0.62)
	gun.position = Vector3(0.04, -0.06, 0.06)
	_paint_gun(gun, weapon_id)
	if muzzle:
		var tip := _estimate_muzzle_local(gun)
		# Muzzle marker lives on Viewmodel (parent of FPRoot), not on root itself
		var vm := root.get_parent() as Node3D
		if vm:
			muzzle.position = vm.to_local(gun.to_global(tip))
		else:
			muzzle.position = root.to_local(gun.to_global(tip))
	_disable_shadows(gun)
	return true


static func attach_world_gun(hand: Node3D, weapon_id: String) -> Node3D:
	var gun := instantiate(world_gun_path(weapon_id))
	if gun == null:
		return null
	gun.name = "WorldGun"
	hand.add_child(gun)
	# Grip offset relative to right-hand bone / Hand node
	gun.rotation_degrees = Vector3(-8, 90, -90)
	gun.scale = Vector3(0.95, 0.95, 0.95)
	gun.position = Vector3(0.02, 0.04, 0.08)
	_paint_gun(gun, weapon_id)
	return gun


static func _gun_tint(weapon_id: String) -> Dictionary:
	## albedo multiply + metal/rough — keep Kenney UVs but force readable weapon colors
	match weapon_id:
		"smg", "m4":
			return {
				"albedo": Color(0.55, 0.62, 0.58), ## cool polymer / OD
				"metal": 0.55,
				"rough": 0.42,
				"emission": Color(0.15, 0.35, 0.28),
				"emission_energy": 0.15,
			}
		"dmr":
			return {
				"albedo": Color(0.42, 0.38, 0.36), ## dark marksman
				"metal": 0.7,
				"rough": 0.35,
				"emission": Color(0.55, 0.25, 0.1),
				"emission_energy": 0.2,
			}
		_:
			return {
				"albedo": Color(0.72, 0.55, 0.32), ## AK wood + steel warm
				"metal": 0.45,
				"rough": 0.5,
				"emission": Color(0.4, 0.18, 0.05),
				"emission_energy": 0.12,
			}


static func _load_gun_albedo() -> Texture2D:
	if ResourceLoader.exists(GUN_COLORMAP):
		var t: Resource = load(GUN_COLORMAP)
		if t is Texture2D:
			return t as Texture2D
	if ResourceLoader.exists(GUN_COLORMAP_ALT):
		var t2: Resource = load(GUN_COLORMAP_ALT)
		if t2 is Texture2D:
			return t2 as Texture2D
	return null


static func _paint_gun(gun: Node3D, weapon_id: String) -> void:
	var tint: Dictionary = _gun_tint(weapon_id)
	var tex := _load_gun_albedo()
	for n in gun.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var mat := StandardMaterial3D.new()
		mat.albedo_color = tint.albedo
		if tex:
			mat.albedo_texture = tex
		mat.metallic = float(tint.metal)
		mat.roughness = float(tint.rough)
		mat.metallic_specular = 0.55
		mat.emission_enabled = true
		mat.emission = tint.emission
		mat.emission_energy_multiplier = float(tint.emission_energy)
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST ## Kenney palette atlas
		mi.material_override = mat
		# Also patch embedded surface mats so LOD / shadows stay tinted
		for s in mi.mesh.get_surface_count():
			var sm := mi.mesh.surface_get_material(s)
			if sm is StandardMaterial3D:
				var dup: StandardMaterial3D = (sm as StandardMaterial3D).duplicate()
				dup.albedo_color = tint.albedo
				if tex:
					dup.albedo_texture = tex
				dup.metallic = float(tint.metal)
				dup.roughness = float(tint.rough)
				dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				mi.set_surface_override_material(s, dup)

static func attach_bot_character(_parent: Node3D) -> Node3D:
	## The public snapshot excludes the third-party CesiumMan sample.
	## bot_controller.gd creates the original procedural character when this returns null.
	return null


static func find_bot_weapon_hand(visual_root: Node3D) -> Node3D:
	## Prefer right-hand bone; fall back to named Hand; else visual root.
	if visual_root == null:
		return null
	var named := visual_root.find_child("Hand", true, false) as Node3D
	if named:
		return named
	var sk := visual_root.find_child("Skeleton3D", true, false) as Skeleton3D
	if sk and sk.find_bone(BOT_HAND_BONE) >= 0:
		var existing := sk.find_child("WeaponHand", false, false) as BoneAttachment3D
		if existing:
			return existing
		var att := BoneAttachment3D.new()
		att.name = "WeaponHand"
		att.bone_name = BOT_HAND_BONE
		sk.add_child(att)
		return att
	return visual_root


static func _estimate_muzzle_local(gun: Node3D) -> Vector3:
	var aabb := AABB()
	var first := true
	for n in gun.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var local_aabb: AABB = mi.transform * mi.get_aabb()
		if first:
			aabb = local_aabb
			first = false
		else:
			aabb = aabb.merge(local_aabb)
	if first:
		return Vector3(0, 0.05, -0.45)
	# Kenney barrel tip = most negative local Z
	return Vector3(aabb.get_center().x, aabb.get_center().y, aabb.position.z)


static func _disable_shadows(n: Node) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_disable_shadows(c)
