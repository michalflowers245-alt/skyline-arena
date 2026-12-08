class_name DestructibleProp
extends StaticBody3D

## Breakable wood barricade / glass pane — chips into debris on damage.

const PbrMaterialsScript = preload("res://scripts/render/pbr_materials.gd")
const CombatFxScript = preload("res://scripts/fx/combat_fx.gd")

var kind: String = "wood" ## wood | glass
var hp: float = 40.0
var _broken: bool = false


func setup(k: String) -> void:
	kind = k
	collision_layer = 1
	collision_mask = 0
	hp = 55.0 if kind == "wood" else 25.0
	set_meta("surface", "wood" if kind == "wood" else "metal")
	var mesh := MeshInstance3D.new()
	mesh.name = "Mesh"
	var box := BoxMesh.new()
	if kind == "glass":
		box.size = Vector3(1.6, 1.8, 0.08)
		mesh.material_override = PbrMaterialsScript.glass()
	else:
		box.size = Vector3(1.8, 1.4, 0.18)
		mesh.material_override = PbrMaterialsScript.worn_surface(Color(0.45, 0.3, 0.16), 0.05, 0.8, 3)
	mesh.mesh = box
	add_child(mesh)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box.size
	col.shape = shape
	add_child(col)


func apply_damage(amount: float, from: Node = null, _headshot: bool = false, _armor_pen: float = 0.5) -> void:
	if _broken:
		return
	hp -= amount
	# Tiny shake
	position += Vector3(randf_range(-0.02, 0.02), 0, randf_range(-0.02, 0.02))
	if hp <= 0.0:
		_break(from)


func _break(_from: Node) -> void:
	_broken = true
	var scene := get_tree().current_scene if get_tree() else null
	CombatFxScript.break_debris(scene, global_position, kind == "glass")
	if AudioBus:
		AudioBus.play("empty" if kind == "glass" else "land", randf_range(0.9, 1.1), -2.0)
	queue_free()
