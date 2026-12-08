extends Node

## Optional headless sanity checks when run with:
## godot --headless --path . -s scripts/tools/smoke_check.gd

func _ready() -> void:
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
	if not GameState.legends.has("striker"):
		errors.append("GameState legends incomplete")
	var loadout := WeaponData.make_loadout()
	if loadout.size() != 3:
		errors.append("Expected 3 weapons")
	if errors.is_empty():
		print("SMOKE_OK skyline-arena")
		quit_code(0)
	else:
		for e in errors:
			push_error(e)
		print("SMOKE_FAIL")
		quit_code(1)


func quit_code(code: int) -> void:
	await get_tree().process_frame
	get_tree().quit(code)
