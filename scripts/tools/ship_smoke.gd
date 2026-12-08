extends SceneTree

## Soft-launch smoke: pause/score/settings guards.
## Run from the repository root: godot --headless --path . -s res://scripts/tools/ship_smoke.gd

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var GS = root.get_node_or_null("GameState")
	if GS == null:
		print("SHIP_SMOKE_FAIL GameState missing")
		quit(1)
		return

	var ok := true
	var reasons: PackedStringArray = []

	Engine.time_scale = 0.5
	GS.reset_match()
	if Engine.time_scale != 1.0:
		ok = false
		reasons.append("reset_match did not clear time_scale")

	GS.start_match()
	if not GS.match_active or GS.match_over:
		ok = false
		reasons.append("start_match state bad")

	GS.add_score(GS.TEAM_PLAYER, 1)
	if GS.player_score != 1:
		ok = false
		reasons.append("add_score failed while active")

	GS.end_match(GS.TEAM_PLAYER)
	if GS.match_active or not GS.match_over:
		ok = false
		reasons.append("end_match flags bad")
	if not GS.is_paused:
		ok = false
		reasons.append("end_match should pause tree")

	var before: int = GS.player_score
	GS.add_score(GS.TEAM_PLAYER, 5)
	if GS.player_score != before:
		ok = false
		reasons.append("add_score not gated after end")

	GS.mouse_sensitivity = 0.0033
	GS.master_volume = 0.5
	GS.save_settings()
	var old_sens: float = GS.mouse_sensitivity
	GS.mouse_sensitivity = 0.0099
	GS.load_settings()
	if absf(GS.mouse_sensitivity - old_sens) > 0.0001:
		ok = false
		reasons.append("settings not persisted")

	GS.reset_match()
	if GS.is_paused or paused:
		ok = false
		reasons.append("reset_match left tree paused")

	if ok:
		print("SHIP_SMOKE_PASS")
		quit(0)
	else:
		print("SHIP_SMOKE_FAIL %s" % ", ".join(reasons))
		quit(1)
