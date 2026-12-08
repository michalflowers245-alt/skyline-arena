extends Control

@onready var legend_list: OptionButton = $Center/Panel/VBox/LegendSelect
@onready var diff_list: OptionButton = $Center/Panel/VBox/DiffSelect
@onready var gfx_list: OptionButton = $Center/Panel/VBox/GfxSelect
@onready var sens_slider: HSlider = $Center/Panel/VBox/SensRow/SensSlider
@onready var sens_value: Label = $Center/Panel/VBox/SensRow/SensValue
@onready var aim_sens_slider: HSlider = $Center/Panel/VBox/AimSensRow/AimSensSlider
@onready var aim_sens_value: Label = $Center/Panel/VBox/AimSensRow/AimSensValue
@onready var vol_slider: HSlider = $Center/Panel/VBox/VolRow/VolSlider
@onready var vol_value: Label = $Center/Panel/VBox/VolRow/VolValue
@onready var blurb: Label = $Center/Panel/VBox/Blurb


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Engine.time_scale = 1.0
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if AudioBus and AudioBus.has_method("stop_combat_music"):
		AudioBus.stop_combat_music(0.2)
	legend_list.clear()
	for id in GameState.legends.keys():
		var L: Dictionary = GameState.legends[id]
		legend_list.add_item("%s — %s" % [L.name, L.role])
		legend_list.set_item_metadata(legend_list.item_count - 1, id)
	for i in legend_list.item_count:
		if legend_list.get_item_metadata(i) == GameState.selected_legend_id:
			legend_list.select(i)
			break
	diff_list.clear()
	diff_list.add_item("简单")
	diff_list.add_item("普通")
	diff_list.add_item("困难")
	diff_list.select(clampi(GameState.difficulty, 0, 2))
	gfx_list.clear()
	gfx_list.add_item("低（流畅）")
	gfx_list.add_item("中")
	gfx_list.add_item("高")
	gfx_list.select(clampi(GameState.graphics_quality, 0, 2))
	sens_slider.value = GameState.mouse_sensitivity * 1000.0
	aim_sens_slider.value = GameState.aim_sens_mult
	vol_slider.value = GameState.master_volume
	_update_blurb()
	_update_sens_label()
	_update_aim_sens_label()
	_update_vol_label()


func _update_blurb() -> void:
	var id: String = legend_list.get_item_metadata(legend_list.selected)
	var L: Dictionary = GameState.get_legend(id)
	var ach := ""
	if ProgressTracker:
		var n := 0
		for k in ProgressTracker.unlocked.keys():
			if ProgressTracker.unlocked[k]:
				n += 1
		ach = "\n成就进度 %d/%d · 解锁会改变准星颜色" % [n, ProgressTracker.ACHIEVEMENTS.size()]
	blurb.text = "%s\n被动：%s\n技能：%s\n\n高机动战术射击 · 爆头一枪死 · 先到 16 杀%s" % [L.role, L.passive, L.ability, ach]


func _update_sens_label() -> void:
	sens_value.text = "%.2f" % (sens_slider.value / 1000.0)


func _update_aim_sens_label() -> void:
	aim_sens_value.text = "%.2f" % aim_sens_slider.value


func _update_vol_label() -> void:
	vol_value.text = "%d%%" % int(vol_slider.value * 100.0)


func _on_legend_selected(_i: int) -> void:
	_update_blurb()
	AudioBus.play("ui")


func _on_sens_changed(_v: float) -> void:
	_update_sens_label()


func _on_aim_sens_changed(_v: float) -> void:
	_update_aim_sens_label()


func _on_vol_changed(v: float) -> void:
	_update_vol_label()
	GameState.master_volume = v
	GameState.apply_audio()


func _apply_settings() -> void:
	GameState.selected_legend_id = legend_list.get_item_metadata(legend_list.selected)
	GameState.difficulty = diff_list.selected
	GameState.graphics_quality = gfx_list.selected
	GameState.mouse_sensitivity = sens_slider.value / 1000.0
	GameState.aim_sens_mult = aim_sens_slider.value
	GameState.master_volume = vol_slider.value
	GameState.apply_audio()
	GameState.apply_graphics()
	GameState.save_settings()


func _on_train_pressed() -> void:
	_apply_settings()
	AudioBus.play("ui", 1.2)
	get_tree().change_scene_to_file("res://scenes/maps/training_yard.tscn")


func _on_arena_pressed() -> void:
	_apply_settings()
	AudioBus.play("ui", 1.1)
	get_tree().change_scene_to_file("res://scenes/maps/arena_01.tscn")


func _on_quit_pressed() -> void:
	_apply_settings()
	get_tree().quit()
