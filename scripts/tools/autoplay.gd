extends SceneTree

## Training-yard autoplay: move, controlled jet, land-slide, hit targets.

var _time: float = 0.0
var _duration: float = 18.0
var _player: CharacterBody3D
var _start_pos: Vector3 = Vector3.ZERO
var _max_y: float = -999.0
var _hooked: bool = false
var _shot_count: int = 0
var _hit_count: int = 0
var _checks := {
	"spawned": false,
	"moved": false,
	"jetted": false,
	"jet_height": false,
	"slid": false,
	"fired": false,
	"hit_target": false,
	"scripts_ok": true,
	"on_valid_height": false,
}
var _errors: PackedStringArray = []
var _booted: bool = false
var _landed_after_jet: bool = false
var _did_jet_impulse: bool = false


func _initialize() -> void:
	if OS.has_environment("AUTOPLAY_SECONDS"):
		_duration = float(OS.get_environment("AUTOPLAY_SECONDS"))
	call_deferred("_boot_scene")


func _boot_scene() -> void:
	var gs := root.get_node_or_null("GameState")
	if gs:
		gs.set("selected_legend_id", "striker")
		gs.set("difficulty", 0)
	var err := change_scene_to_file("res://scenes/maps/training_yard.tscn")
	if err != OK:
		print("AUTOPLAY_FAIL change_scene %s" % err)
		quit(1)


func _process(delta: float) -> bool:
	_time += delta
	if not _booted:
		if _time < 0.2:
			return false
		_booted = true
	if not _hooked:
		_try_hook()
		return false
	if _player == null or not is_instance_valid(_player):
		_errors.append("player invalid")
		_finish()
		return true
	_drive()
	_sample()
	if _time >= _duration:
		_finish()
		return true
	return false


func _try_hook() -> void:
	var players := get_nodes_in_group("player")
	if players.is_empty():
		if _time > 6.0:
			print("AUTOPLAY_FAIL no player")
			quit(1)
		return
	_player = players[0] as CharacterBody3D
	if _player == null or _player.get("_ready_done") != true:
		if _time > 6.0:
			print("AUTOPLAY_FAIL player not ready")
			quit(1)
		return
	_player.set("autopilot", true)
	_start_pos = _player.global_position
	_max_y = _start_pos.y
	_checks.spawned = true
	_checks.on_valid_height = _start_pos.y > 0.5 and _start_pos.y < 25.0
	var weapons = _player.get("weapons")
	var mov = _player.get("movement")
	if mov == null or weapons == null or _player.get("hp_comp") == null:
		_checks.scripts_ok = false
		_errors.append("component null")
	if weapons and not weapons.hit_confirmed.is_connected(_on_hit):
		weapons.hit_confirmed.connect(_on_hit)
	_hooked = true
	print("AUTOPLAY_START training pos=%s targets=%d" % [_start_pos, get_nodes_in_group("targets").size()])


func _on_hit(_d: float, _h: bool) -> void:
	_hit_count += 1


func _drive() -> void:
	var mov = _player.get("movement")
	if mov == null:
		return
	var t := _time
	_player.set("autopilot_fire", false)
	mov.want_jump = false
	mov.want_jet = false
	mov.want_slide = false
	mov.jet_impulse = false
	mov.sprinting = false

	if t < 1.5:
		_player.set("yaw", 0.0)
		mov.wish_dir = Vector3(0, 0, -1)
		mov.sprinting = true
	elif t < 3.2:
		_player.set("yaw", 0.0)
		mov.wish_dir = Vector3(0, 0, -1)
		if _player.is_on_floor() and t < 2.0:
			mov.want_jump = true
		elif not _player.is_on_floor() and t < 2.8:
			mov.want_jet = true
			if not _did_jet_impulse:
				mov.jet_impulse = true
				_did_jet_impulse = true
	elif t < 5.5:
		# Fall / settle
		_player.set("yaw", 0.0)
		mov.wish_dir = Vector3(0, 0, -1)
		if _player.is_on_floor():
			_landed_after_jet = true
	elif t < 7.5:
		_player.set("yaw", 0.0)
		mov.wish_dir = Vector3(0, 0, -1)
		mov.sprinting = true
		if _player.is_on_floor():
			_landed_after_jet = true
			mov.land_t = 0.0
			mov.want_slide = true
	else:
		# Return near spawn (z=10) and shoot the close target at z=6
		mov.want_slide = false
		_player.set("autopilot_use_aim", false)
		var home := Vector3(0, 0, 10)
		var flat_home := home - Vector3(_player.global_position.x, 0.0, _player.global_position.z)
		if flat_home.length() > 2.0 and t < 11.0:
			_player.set("yaw", atan2(-flat_home.x, -flat_home.z))
			_player.set("pitch", 0.0)
			mov.wish_dir = flat_home.normalized()
			mov.sprinting = true
		else:
			mov.wish_dir = Vector3.ZERO
			var tgt := _nearest_target()
			if tgt:
				_player.set("autopilot_aim_at", tgt.global_position + Vector3(0, 1.05, 0))
				_player.set("autopilot_use_aim", true)
			_player.set("autopilot_fire", true)


func _nearest_target() -> Node3D:
	var best: Node3D = null
	var best_d := 99999.0
	for n in get_nodes_in_group("targets"):
		if not is_instance_valid(n):
			continue
		var d: float = _player.global_position.distance_to(n.global_position)
		if d < best_d:
			best_d = d
			best = n
	return best


func _sample() -> void:
	_max_y = maxf(_max_y, _player.global_position.y)
	if _player.global_position.distance_to(_start_pos) > 2.0:
		_checks.moved = true
	if _player.global_position.y < -4.0:
		_errors.append("fell through map")
		_finish()
		return
	var mov = _player.get("movement")
	if mov:
		# RISE=4, SLIDE=2 in new enum
		if int(mov.state) == int(MovementController.State.RISE) or int(mov.state) == int(MovementController.State.GLIDE) or (mov.jetpack and mov.jetpack.active):
			_checks.jetted = true
		if int(mov.state) == int(MovementController.State.SLIDE):
			_checks.slid = true
	if _max_y > _start_pos.y + 2.0:
		_checks.jet_height = true
	var weapons = _player.get("weapons")
	if weapons and weapons.mag[0] < weapons.weapons[0].mag_size:
		_checks.fired = true
		_shot_count = maxi(_shot_count, 28 - int(weapons.mag[0]))
	if _hit_count > 0:
		_checks.hit_target = true


func _finish() -> void:
	var failed: PackedStringArray = []
	for k in _checks.keys():
		if _checks[k] != true:
			failed.append(str(k))
	for e in _errors:
		failed.append(e)
	print("AUTOPLAY_RESULT %s shots~%d hits=%d max_y=%.1f landed=%s final=%s" % [
		_checks, _shot_count, _hit_count, _max_y, _landed_after_jet,
		_player.global_position if _player else "?"
	])
	if failed.is_empty():
		print("AUTOPLAY_PASS")
		quit(0)
	else:
		print("AUTOPLAY_FAIL: %s" % ", ".join(failed))
		quit(1)
