extends CanvasLayer

@onready var hp_bar: ProgressBar = $Root/BottomLeft/HpBar
@onready var shield_bar: ProgressBar = $Root/BottomLeft/ShieldBar
@onready var fuel_bar: ProgressBar = $Root/BottomLeft/FuelBar
@onready var ammo_label: Label = $Root/BottomRight/Ammo
@onready var weapon_label: Label = $Root/BottomRight/Weapon
@onready var score_label: Label = $Root/Top/Score
@onready var state_label: Label = $Root/Top/State
@onready var hitmarker: ColorRect = $Root/Hitmarker

var ability_label: Label
var ability_bar: ProgressBar
var hints: Label
var toast_label: Label
var kill_feed_label: Label
var _cross: Array[ColorRect] = []

var player: CharacterBody3D
var _training: bool = false
var _toast_t: float = 0.0
var _kill_lines: PackedStringArray = []
var _reload_lbl: Label
var _cross_kick: float = 0.0
var _fuel_flash_t: float = 0.0
var _vitals_lbl: Label
var _hit_root: Control
var _hit_flash_t: float = 0.0
var _quest_lbl: Label
var _ability_ready_flash: float = 0.0
var _ability_was_ready: bool = true


func _ready() -> void:
	# Never block mouse look / clicks for the 3D game
	_ignore_mouse_recursive(self)
	ability_label = get_node_or_null("Root/BottomLeft/Ability") as Label
	ability_bar = get_node_or_null("Root/BottomLeft/AbilityBar") as ProgressBar
	hints = get_node_or_null("Root/Hints") as Label
	toast_label = get_node_or_null("Root/Toast") as Label
	_style_bar(hp_bar, Color(0.9, 0.22, 0.28))
	_style_bar(shield_bar, Color(0.35, 0.7, 1.0))
	_style_bar(fuel_bar, Color(0.2, 0.95, 0.9))
	if ability_bar:
		_style_bar(ability_bar, Color(0.95, 0.75, 0.2))
	if hints:
		hints.text = "WASD · Shift冲刺 · 空格跳/空中喷气 · C滑铲 · 1/2/3 切枪 · R换弹"
	if toast_label:
		toast_label.visible = false
	_ensure_kill_feed()
	_ensure_crosshair()
	_ensure_hit_marker()
	_ensure_hurt_vignette()


func _ensure_hit_marker() -> void:
	## Big X hitmarker — readable at a glance.
	if hitmarker:
		hitmarker.visible = false
	_hit_root = get_node_or_null("Root/HitMarkX") as Control
	if _hit_root != null:
		return
	_hit_root = Control.new()
	_hit_root.name = "HitMarkX"
	_hit_root.set_anchors_preset(Control.PRESET_CENTER)
	_hit_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hit_root.visible = false
	_hit_root.z_index = 30
	$Root.add_child(_hit_root)
	var lbl := Label.new()
	lbl.name = "Mark"
	lbl.text = "✕"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.set_anchors_preset(Control.PRESET_CENTER)
	lbl.offset_left = -28
	lbl.offset_right = 28
	lbl.offset_top = -28
	lbl.offset_bottom = 28
	lbl.add_theme_font_size_override("font_size", 36)
	lbl.add_theme_color_override("font_color", Color.WHITE)
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	lbl.add_theme_constant_override("outline_size", 5)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hit_root.add_child(lbl)


func _show_hit_marker(headshot: bool, kill: bool = false) -> void:
	_ensure_hit_marker()
	if _hit_root == null:
		return
	_hit_flash_t = 0.28 if kill else (0.18 if headshot else 0.12)
	var lbl := _hit_root.get_node_or_null("Mark") as Label
	if lbl:
		lbl.text = "✕"
		lbl.add_theme_font_size_override("font_size", 48 if kill else (40 if headshot else 34))
		var col := Color(1.0, 0.82, 0.15) if kill else (Color(1.0, 0.22, 0.18) if headshot else Color(1.0, 1.0, 1.0))
		lbl.add_theme_color_override("font_color", col)
	_hit_root.visible = true
	_hit_root.modulate.a = 1.0
	_hit_root.scale = Vector2(1.6, 1.6) if kill else (Vector2(1.35, 1.35) if headshot else Vector2(1.15, 1.15))
	var tw := create_tween()
	tw.tween_property(_hit_root, "scale", Vector2.ONE, 0.08)


func _ensure_hurt_vignette() -> void:
	if get_node_or_null("Root/HurtFlash") == null:
		var h := ColorRect.new()
		h.name = "HurtFlash"
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.color = Color(0.8, 0.1, 0.05, 0.0)
		h.set_anchors_preset(Control.PRESET_FULL_RECT)
		$Root.add_child(h)
		h.z_index = 20
	if get_node_or_null("Root/ProtectFlash") == null:
		var p := ColorRect.new()
		p.name = "ProtectFlash"
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.color = Color(0.25, 0.85, 1.0, 0.0)
		p.set_anchors_preset(Control.PRESET_FULL_RECT)
		$Root.add_child(p)
		p.z_index = 19


func _on_damage_dir(_dir: Vector3) -> void:
	var flash := get_node_or_null("Root/HurtFlash") as ColorRect
	if flash == null:
		return
	flash.color = Color(0.85, 0.12, 0.08, 0.35)
	var tw := create_tween()
	tw.tween_property(flash, "color:a", 0.0, 0.35)


func _update_protect_vignette() -> void:
	var flash := get_node_or_null("Root/ProtectFlash") as ColorRect
	if flash == null:
		return
	var t := 0.0
	if player and is_instance_valid(player) and player.get("_spawn_protect_t") != null:
		t = float(player.get("_spawn_protect_t"))
	if t > 0.0:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012)
		flash.color = Color(0.2, 0.75, 0.95, 0.08 + pulse * 0.1)
	else:
		flash.color.a = move_toward(flash.color.a, 0.0, 0.04)


func _ensure_crosshair() -> void:
	if get_node_or_null("Root/Crosshair") != null:
		_cross.clear()
		for c in $Root/Crosshair.get_children():
			if c is ColorRect:
				_cross.append(c)
		return
	var root := Control.new()
	root.name = "Crosshair"
	root.set_anchors_preset(Control.PRESET_CENTER)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Root.add_child(root)
	_cross.clear()
	# top, bottom, left, right
	for i in 4:
		var r := ColorRect.new()
		r.color = Color(0.92, 0.95, 0.9, 0.9)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(r)
		_cross.append(r)
	_layout_crosshair(6.0)


func _layout_crosshair(gap: float) -> void:
	if _cross.size() < 4:
		return
	var len := 8.0
	var thick := 2.0
	# top
	_cross[0].size = Vector2(thick, len)
	_cross[0].position = Vector2(-thick * 0.5, -gap - len)
	# bottom
	_cross[1].size = Vector2(thick, len)
	_cross[1].position = Vector2(-thick * 0.5, gap)
	# left
	_cross[2].size = Vector2(len, thick)
	_cross[2].position = Vector2(-gap - len, -thick * 0.5)
	# right
	_cross[3].size = Vector2(len, thick)
	_cross[3].position = Vector2(gap, -thick * 0.5)


func _ensure_kill_feed() -> void:
	kill_feed_label = get_node_or_null("Root/KillFeed") as Label
	if kill_feed_label != null:
		return
	var kf := Label.new()
	kf.name = "KillFeed"
	kf.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	kf.offset_left = -360
	kf.offset_top = 56
	kf.offset_right = -16
	kf.offset_bottom = 180
	kf.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	kf.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	kf.add_theme_font_size_override("font_size", 14)
	kf.add_theme_color_override("font_color", Color(0.92, 0.95, 0.9, 0.95))
	$Root.add_child(kf)
	kill_feed_label = kf
	_ignore_mouse_recursive(kf)


func _ignore_mouse_recursive(n: Node) -> void:
	if n is Control:
		var c := n as Control
		# Keep pause/end buttons clickable
		if c is Button:
			c.mouse_filter = Control.MOUSE_FILTER_STOP
		else:
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in n.get_children():
		_ignore_mouse_recursive(child)


func _style_bar(bar: ProgressBar, fill: Color) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.06, 0.08, 0.08, 0.9)
	bg.set_corner_radius_all(4)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill
	fg.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)


func set_mode_training(on: bool) -> void:
	_training = on
	if on and score_label:
		score_label.text = "训练模式 · 打靶 / 穿环 / 练飞"


func setup_player(p: CharacterBody3D) -> void:
	# Ensure HUD bars exist even on older arena scene
	if get_node_or_null("Root/BottomLeft/AbilityBar") == null:
		var bl := $Root/BottomLeft
		var ab := ProgressBar.new()
		ab.name = "AbilityBar"
		ab.custom_minimum_size = Vector2(0, 10)
		ab.show_percentage = false
		ab.value = 100
		bl.add_child(ab)
		bl.move_child(ab, mini(3, bl.get_child_count() - 1))
	if get_node_or_null("Root/Hints") == null:
		var h := Label.new()
		h.name = "Hints"
		h.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		h.offset_top = -36
		h.offset_bottom = -10
		h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		$Root.add_child(h)
	if get_node_or_null("Root/Toast") == null:
		var t := Label.new()
		t.name = "Toast"
		t.visible = false
		t.set_anchors_preset(Control.PRESET_CENTER_TOP)
		t.offset_top = 80
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		$Root.add_child(t)
	ability_label = get_node_or_null("Root/BottomLeft/Ability") as Label
	ability_bar = get_node_or_null("Root/BottomLeft/AbilityBar") as ProgressBar
	hints = get_node_or_null("Root/Hints") as Label
	toast_label = get_node_or_null("Root/Toast") as Label
	if hints:
		hints.text = "WASD · Shift冲刺 · 空格跳/喷气 · C滑铲 · 1破甲 · 2控射 · 3点杀 · R换弹 · Q技能"
	_ensure_kill_feed()
	_ensure_crosshair()
	_ensure_hit_marker()
	_ensure_hurt_vignette()
	_ensure_vitals_label()
	_ensure_quest_board()
	_ignore_mouse_recursive(self)
	player = p
	_apply_crosshair_cosmetics()
	if ProgressTracker and not ProgressTracker.achievement_unlocked.is_connected(_on_achievement):
		ProgressTracker.achievement_unlocked.connect(_on_achievement)
	if player.has_signal("hp_changed"):
		player.hp_changed.connect(_on_hp)
	if player.has_signal("fuel_changed"):
		player.fuel_changed.connect(_on_fuel)
	if player.has_signal("state_label"):
		player.state_label.connect(func(txt): state_label.text = txt)
	if player.has_signal("ability_cooldown"):
		player.ability_cooldown.connect(_on_ability_cd)
	if player.has_signal("toast"):
		player.toast.connect(show_toast)
	if player.has_signal("damage_dir"):
		player.damage_dir.connect(_on_damage_dir)
	if player.weapons:
		player.weapons.ammo_changed.connect(_on_ammo)
		player.weapons.hit_confirmed.connect(_on_hit)
		if player.weapons.has_signal("reload_progress"):
			player.weapons.reload_progress.connect(_on_reload_progress)
		if player.weapons.has_signal("reload_started"):
			player.weapons.reload_started.connect(_on_reload_started)
		if player.weapons.has_signal("kill_confirmed"):
			player.weapons.kill_confirmed.connect(_on_kill_confirmed)
		if player.weapons.has_signal("fired"):
			player.weapons.fired.connect(_on_fired)
	_ensure_reload_label()
	var legend := GameState.get_legend()
	if ability_label:
		ability_label.text = "Q  %s" % String(legend.get("ability", ""))
	if ability_bar:
		_style_bar(ability_bar, Color(0.95, 0.75, 0.2))


func _ensure_quest_board() -> void:
	_quest_lbl = get_node_or_null("Root/QuestBoard") as Label
	if _quest_lbl != null:
		return
	var q := Label.new()
	q.name = "QuestBoard"
	q.set_anchors_preset(Control.PRESET_TOP_LEFT)
	q.offset_left = 16
	q.offset_top = 56
	q.offset_right = 420
	q.offset_bottom = 200
	q.add_theme_font_size_override("font_size", 15)
	q.add_theme_color_override("font_color", Color(0.75, 0.95, 0.88, 0.95))
	q.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	q.add_theme_constant_override("outline_size", 3)
	q.visible = false
	$Root.add_child(q)
	_quest_lbl = q


func set_quest_lines(lines: PackedStringArray) -> void:
	_ensure_quest_board()
	if _quest_lbl == null:
		return
	if lines.is_empty():
		_quest_lbl.visible = false
		return
	_quest_lbl.visible = true
	_quest_lbl.text = "训练任务\n" + "\n".join(lines)


func _apply_crosshair_cosmetics() -> void:
	if ProgressTracker == null:
		return
	var col: Color = ProgressTracker.crosshair_color()
	for r in _cross:
		if r:
			r.color = Color(col.r, col.g, col.b, 0.92)


func _on_achievement(_id: String, title: String) -> void:
	show_toast("成就解锁：%s" % title, 3.0)
	_apply_crosshair_cosmetics()

func _ensure_reload_label() -> void:
	_reload_lbl = get_node_or_null("Root/ReloadHint") as Label
	if _reload_lbl != null:
		return
	var lbl := Label.new()
	lbl.name = "ReloadHint"
	lbl.visible = false
	lbl.set_anchors_preset(Control.PRESET_CENTER)
	lbl.offset_top = 36
	lbl.offset_bottom = 60
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.add_theme_color_override("font_color", Color(0.95, 0.85, 0.45))
	$Root.add_child(lbl)
	_reload_lbl = lbl
	_ignore_mouse_recursive(lbl)


func _ensure_vitals_label() -> void:
	_vitals_lbl = get_node_or_null("Root/BottomLeft/VitalsNum") as Label
	if _vitals_lbl != null:
		return
	var bl := $Root/BottomLeft
	var lbl := Label.new()
	lbl.name = "VitalsNum"
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color(0.85, 0.92, 0.9))
	lbl.text = "生命 100   护甲 100"
	bl.add_child(lbl)
	bl.move_child(lbl, 0)
	_vitals_lbl = lbl
	_ignore_mouse_recursive(lbl)


func show_toast(text: String, dur: float = 2.2) -> void:
	if toast_label == null:
		return
	toast_label.text = text
	toast_label.visible = true
	_toast_t = dur


func push_kill_feed(attacker: String, victim: String, headshot: bool = false) -> void:
	_ensure_kill_feed()
	if kill_feed_label == null:
		return
	var line := "%s  击杀  %s" % [attacker, victim]
	if headshot:
		line += "  ·爆头"
	_kill_lines.append(line)
	while _kill_lines.size() > 5:
		_kill_lines.remove_at(0)
	kill_feed_label.text = "\n".join(_kill_lines)


func _process(delta: float) -> void:
	if _toast_t > 0.0:
		_toast_t -= delta
		if _toast_t <= 0.0 and toast_label:
			toast_label.visible = false
	_cross_kick = move_toward(_cross_kick, 0.0, delta * 55.0)
	_fuel_flash_t = maxf(0.0, _fuel_flash_t - delta)
	_ability_ready_flash = maxf(0.0, _ability_ready_flash - delta)
	if _hit_flash_t > 0.0:
		_hit_flash_t -= delta
		if _hit_flash_t <= 0.0 and _hit_root:
			_hit_root.visible = false
	_update_protect_vignette()
	# Dynamic crosshair from weapon inaccuracy + fire kick
	if player and is_instance_valid(player) and player.get("weapons") != null:
		var sp: float = float(player.weapons.crosshair_spread)
		var gap := 4.0 + sp * 320.0 + _cross_kick
		_layout_crosshair(clampf(gap, 4.0, 48.0))
		# Fuel low pulse
		if fuel_bar and player.get("movement") != null:
			var fr: float = float(player.movement.jetpack.ratio())
			if fr < 0.2:
				fuel_bar.modulate = Color(1.0, 0.45, 0.35) if int(Time.get_ticks_msec() / 200) % 2 == 0 else Color(1, 1, 1)
			else:
				fuel_bar.modulate = Color(1, 1, 1)


func set_score(a: int, b: int, limit: int) -> void:
	if _training:
		score_label.text = "训练模式 · 击倒练习Bot：%d" % a
	else:
		score_label.text = "我方 %d  —  敌方 %d   （先到 %d）" % [a, b, limit]


func _on_hp(hp: float, max_hp: float, shield: float, max_shield: float) -> void:
	hp_bar.max_value = max_hp
	hp_bar.value = hp
	shield_bar.max_value = maxf(1.0, max_shield)
	shield_bar.value = shield
	shield_bar.visible = true
	_ensure_vitals_label()
	if _vitals_lbl:
		_vitals_lbl.text = "生命 %d   护甲 %d" % [int(round(hp)), int(round(shield))]


func _on_fuel(ratio: float) -> void:
	fuel_bar.value = ratio * 100.0


func _on_ability_cd(ratio: float, ready: bool) -> void:
	if ability_bar == null:
		return
	ability_bar.value = ratio * 100.0
	if ready and not _ability_was_ready:
		_ability_ready_flash = 0.8
		if ability_label:
			ability_label.modulate = Color(1.0, 0.95, 0.4)
		show_toast("技能就绪 · Q", 1.2)
	_ability_was_ready = ready
	if _ability_ready_flash > 0.0:
		ability_bar.modulate = Color(1.2, 1.1, 0.6)
	else:
		ability_bar.modulate = Color(1, 1, 1) if ready else Color(0.7, 0.7, 0.7)
		if ability_label and ready:
			ability_label.modulate = Color(1, 1, 1)


func _on_ammo(mag: int, reserve: int, wname: String) -> void:
	ammo_label.text = "%d / %d" % [mag, reserve]
	var tag := ""
	if player and player.weapons and player.weapons.current():
		tag = str(player.weapons.current().tag)
	if tag != "":
		weapon_label.text = "%s · %s" % [wname, tag]
	else:
		weapon_label.text = wname
	if mag <= 5 and mag > 0:
		ammo_label.modulate = Color(1.0, 0.7, 0.3)
	elif mag == 0:
		ammo_label.modulate = Color(1.0, 0.35, 0.3)
	else:
		ammo_label.modulate = Color(1, 1, 1)


func _on_reload_started(_dur: float) -> void:
	if _reload_lbl:
		_reload_lbl.visible = true
		_reload_lbl.text = "换弹中…"


func _on_reload_progress(ratio: float) -> void:
	if _reload_lbl == null:
		return
	if ratio >= 0.999 or (player and player.weapons and not player.weapons.reloading):
		_reload_lbl.visible = false
		return
	_reload_lbl.visible = true
	var bars := int(ratio * 10.0)
	var fill := ""
	for i in 10:
		fill += "█" if i < bars else "░"
	_reload_lbl.text = "换弹 [%s]" % fill


func _on_fired() -> void:
	_cross_kick = 10.0
	if ProgressTracker:
		ProgressTracker.note_shot()


func _on_hit(dmg: float, headshot: bool) -> void:
	_show_hit_marker(headshot, false)
	_cross_kick = maxf(_cross_kick, 18.0 if headshot else 12.0)
	_spawn_dmg_num(dmg, headshot)
	if ProgressTracker:
		ProgressTracker.note_hit()
		ProgressTracker.note_damage(dmg)


func _on_kill_confirmed(headshot: bool) -> void:
	_show_hit_marker(headshot, true)
	_cross_kick = 28.0
	if ProgressTracker and player:
		var air := not player.is_on_floor()
		var slide := false
		if player.movement:
			slide = player.movement.state == MovementController.State.SLIDE
		ProgressTracker.note_player_kill(headshot, air, slide)

func _spawn_dmg_num(dmg: float, headshot: bool) -> void:
	var lbl := Label.new()
	lbl.text = "%.0f" % dmg
	if headshot:
		lbl.text = "爆头 %.0f" % dmg
	lbl.add_theme_font_size_override("font_size", 26 if headshot else 18)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.3, 0.2) if headshot else Color(1, 0.95, 0.75))
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.set_anchors_preset(Control.PRESET_CENTER)
	lbl.position = Vector2(randf_range(-48, 48), randf_range(-100, -50))
	$Root.add_child(lbl)
	var tw := lbl.create_tween()
	tw.tween_property(lbl, "position:y", lbl.position.y - 55.0, 0.5)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.5)
	tw.tween_callback(lbl.queue_free)
