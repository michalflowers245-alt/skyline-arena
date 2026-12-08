extends StaticBody3D

## Standing practice target — stylized mannequin, flash on hit, never fights back.

const CharacterMeshBuilderScript = preload("res://scripts/player/character_mesh_builder.gd")

signal hit_flash

@export var max_hp: float = 100.0
var hp: float = 100.0
var team: int = 99

@onready var mesh: MeshInstance3D = $MeshInstance3D
@onready var label: Label3D = $Label3D

var _visual: Node3D
var _flash_t: float = 0.0
var _suit: Color = Color(1.0, 0.45, 0.15)


func _ready() -> void:
	add_to_group("targets")
	collision_layer = 4
	collision_mask = 0
	hp = max_hp
	mesh.visible = false
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	CharacterMeshBuilderScript.build(_visual, _suit)
	_apply_base_look()
	_update_label()


func get_team() -> int:
	return team


func apply_damage(amount: float, _from: Node = null, headshot: bool = false, _armor_pen: float = 0.5) -> void:
	# Practice dummies ignore armor; show head bonus as bigger chunk
	var dealt := amount * (4.0 if headshot else 1.0)
	hp = maxf(0.0, hp - dealt)
	_flash_t = 0.15
	_set_emission(true, Color(1, 0.95, 0.5), 2.2)
	_update_label()
	if hp <= 0.0:
		hp = max_hp
		_update_label()
	hit_flash.emit()


func _process(delta: float) -> void:
	if _flash_t > 0.0:
		_flash_t -= delta
		if _flash_t <= 0.0:
			_apply_base_look()


func _apply_base_look() -> void:
	_set_emission(true, Color(0.6, 0.2, 0.05), 0.55)


func _set_emission(on: bool, color: Color, energy: float) -> void:
	if _visual == null:
		return
	for c in _visual.get_children():
		if c is MeshInstance3D and c.material_override is StandardMaterial3D:
			var m: StandardMaterial3D = c.material_override
			m.emission_enabled = on
			m.emission = color
			m.emission_energy_multiplier = energy


func _update_label() -> void:
	if label:
		label.text = "靶  %d" % int(hp)
