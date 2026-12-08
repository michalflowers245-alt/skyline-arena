extends SceneTree

## Headless sanity check. Run from the repository root with:
## godot --headless --path . -s res://scripts/tools/smoke_check.gd

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var errors: PackedStringArray = []
	for path in [
		"res://scenes/ui/main_menu.tscn",
		"res://scenes/maps/arena_01.tscn",
		"res://scenes/player/player.tscn",
		"res://scenes/player/bot.tscn",
		"res://scripts/player/movement_controller.gd",
		"res://scripts/player/jetpack.gd",
		"res://scripts/combat/weapon_controller.gd",
		"res://scripts/legends/legend_ability.gd",
	]:
		if not ResourceLoader.exists(path):
			errors.append("Missing: %s" % path)
	var game_state := root.get_node_or_null("GameState")
	if game_state == null:
		errors.append("GameState autoload missing")
	elif not game_state.legends.has("striker"):
		errors.append("GameState legends incomplete")
	var weapon_data: Script = load("res://scripts/combat/weapon_data.gd")
	if weapon_data == null:
		errors.append("WeaponData script missing")
	elif weapon_data.make_loadout().size() != 3:
		errors.append("Expected 3 weapons")
	if errors.is_empty():
		print("SMOKE_OK skyline-arena")
		quit(0)
	else:
		for e in errors:
			push_error(e)
		print("SMOKE_FAIL")
		quit(1)
