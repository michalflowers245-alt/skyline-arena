class_name LegendAbility
extends Node

## Per-legend active ability + helpers.

signal ability_used
signal scan_pulse(origin: Vector3, radius: float)

var legend_id: String = "striker"
var cooldown: float = 0.0
var max_cooldown: float = 8.0
var seismic_armed: bool = false

var movement: MovementController
var body: CharacterBody3D
var health: HealthComponent


func setup(p_body: CharacterBody3D, p_move: MovementController, p_health: HealthComponent, legend: Dictionary) -> void:
	body = p_body
	movement = p_move
	health = p_health
	legend_id = String(legend.get("ability_id", "dash_burst"))
	match legend_id:
		"dash_burst":
			max_cooldown = 6.0
		"pulse_scan":
			max_cooldown = 9.0
		"seismic_drop":
			max_cooldown = 8.0
		_:
			max_cooldown = 8.0


func tick(delta: float) -> void:
	cooldown = maxf(0.0, cooldown - delta)
	if seismic_armed and body.is_on_floor() and body.velocity.y <= 0.1:
		_do_seismic()
		seismic_armed = false


func try_activate() -> bool:
	if cooldown > 0.0:
		return false
	match legend_id:
		"dash_burst":
			_dash_burst()
		"pulse_scan":
			_pulse_scan()
		"seismic_drop":
			seismic_armed = true
			# Pop up slightly then slam on land
			if movement.jetpack.spend(20.0):
				body.velocity.y = maxf(body.velocity.y, 10.0)
			AudioBus.play("ability", 0.85)
		_:
			return false
	cooldown = max_cooldown
	ability_used.emit()
	return true


func _dash_burst() -> void:
	if not movement.jetpack.spend(25.0):
		# Still allow dash with less fuel cost fail → weaker
		pass
	var yaw := movement.looking_yaw
	var forward := -Vector3(sin(yaw), 0.0, cos(yaw))
	body.velocity += forward * 18.0
	body.velocity.y = maxf(body.velocity.y, 5.0)
	AudioBus.play("ability", 1.1)
	AudioBus.play("jet", 1.3, -4.0)


func _pulse_scan() -> void:
	AudioBus.play("ability", 1.4)
	scan_pulse.emit(body.global_position, 30.0)
	# Mark enemies in radius
	for n in body.get_tree().get_nodes_in_group("combatants"):
		if n == body:
			continue
		if not n.has_method("get_team"):
			continue
		if n.get_team() == health.team:
			continue
		if n.global_position.distance_to(body.global_position) <= 30.0:
			if n.has_method("mark_revealed"):
				n.mark_revealed(4.0)


func _do_seismic() -> void:
	AudioBus.play("ability", 0.7, -1.0)
	var origin: Vector3 = body.global_position
	for n in body.get_tree().get_nodes_in_group("combatants"):
		if n == body:
			continue
		if not n.has_method("apply_damage"):
			continue
		var other := n as Node3D
		if other == null:
			continue
		var d: float = other.global_position.distance_to(origin)
		if d <= 9.0:
			var dmg: float = lerpf(48.0, 16.0, d / 9.0)
			n.apply_damage(dmg, body, false)
			if n is CharacterBody3D:
				var push: Vector3 = (other.global_position - origin).normalized() * 11.0
				push.y = 4.5
				(n as CharacterBody3D).velocity += push
