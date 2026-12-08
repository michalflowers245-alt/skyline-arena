extends Node3D

const CombatFxScript = preload("res://scripts/fx/combat_fx.gd")

## Training: linear quests (move → jet → headshot target → bot) + weak bots.

@onready var player_spawn: Marker3D = $Spawns/PlayerSpawn
@onready var target_spawns: Node3D = $Spawns/Targets
@onready var bot_spawns: Node3D = $Spawns/Bots
@onready var hud: CanvasLayer = $HUD
@onready var pause_panel: Control = $HUD/PausePanel
@onready var end_panel: Control = $HUD/EndPanel

var player_scene: PackedScene = preload("res://scenes/player/player.tscn")
var bot_scene: PackedScene = preload("res://scenes/player/bot.tscn")
var target_scene: PackedScene = preload("res://scenes/weapons/target_dummy.tscn")
var player: CharacterBody3D

var _q_moved: bool = false
var _q_jet: bool = false
var _q_hs: bool = false
var _q_bot: bool = false
var _start_pos: Vector3 = Vector3.ZERO
var _max_y: float = 0.0
var _done_toast: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_panel.add_to_group("pause_menu")
	pause_panel.visible = false
	end_panel.visible = false
	GameState.score_limit = 999
	GameState.start_match()
	GameState.score_changed.connect(_update_score)
	_spawn()
	_update_score()
	hud.setup_player(player)
	hud.set_mode_training(true)
	_start_pos = player.global_position
	_max_y = _start_pos.y
	_refresh_quests()
	if hud.has_method("show_toast"):
		hud.show_toast("按左上角任务练完再进对战 · 爆头一枪死", 2.8)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		GameState.toggle_pause_menu(pause_panel)
		get_viewport().set_input_as_handled()


func _spawn() -> void:
	player = player_scene.instantiate()
	add_child(player)
	player.global_position = player_spawn.global_position

	for m in target_spawns.get_children():
		var t = target_scene.instantiate()
		add_child(t)
		t.global_position = m.global_position

	var bot_count := 1 if GameState.difficulty <= 0 else 2
	var markers := bot_spawns.get_children()
	var nicknames := ["练习·锐刺", "练习·哨兵"]
	for i in bot_count:
		if markers.is_empty():
			break
		var bot: CharacterBody3D = bot_scene.instantiate()
		bot.bot_name = nicknames[i % nicknames.size()]
		bot.force_easy = true
		add_child(bot)
		var m: Marker3D = markers[i % markers.size()]
		bot.global_position = m.global_position

	if player.weapons and player.weapons.has_signal("hit_confirmed"):
		player.weapons.hit_confirmed.connect(_on_player_hit)
	if player.weapons and player.weapons.has_signal("kill_confirmed"):
		player.weapons.kill_confirmed.connect(_on_player_kill)


func _on_player_hit(_dmg: float, headshot: bool) -> void:
	if headshot:
		_q_hs = true
		_refresh_quests()


func _on_player_kill(_headshot: bool) -> void:
	_q_bot = true
	_refresh_quests()


func _process(delta: float) -> void:
	if GameState.is_paused or player == null:
		return
	if player.global_position.distance_to(_start_pos) > 4.0:
		_q_moved = true
	_max_y = maxf(_max_y, player.global_position.y)
	if player.movement:
		var st = player.movement.state
		if st == MovementController.State.RISE or st == MovementController.State.GLIDE:
			_q_jet = true
		if _max_y > _start_pos.y + 2.5:
			_q_jet = true
	_refresh_quests()
	if _all_done() and not _done_toast:
		_done_toast = true
		if hud.has_method("show_toast"):
			hud.show_toast("训练完成 · Esc → 去对战模式", 3.5)


func _all_done() -> bool:
	return _q_moved and _q_jet and _q_hs and _q_bot


func _refresh_quests() -> void:
	if hud == null or not hud.has_method("set_quest_lines"):
		return
	var lines := PackedStringArray()
	lines.append(("%s 绕场移动（冲刺试试）" % ("✓" if _q_moved else "○")))
	lines.append(("%s 空中喷气 / 穿绿环" % ("✓" if _q_jet else "○")))
	lines.append(("%s 爆头命中靶子" % ("✓" if _q_hs else "○")))
	lines.append(("%s 击倒练习 Bot" % ("✓" if _q_bot else "○")))
	hud.set_quest_lines(lines)


func _update_score() -> void:
	hud.set_score(GameState.player_score, GameState.enemy_score, GameState.score_limit)


func _on_resume_pressed() -> void:
	GameState.resume_from_pause(pause_panel)


func _on_menu_pressed() -> void:
	CombatFxScript.clear_hitstop()
	GameState.reset_match()
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")


func _on_arena_pressed() -> void:
	CombatFxScript.clear_hitstop()
	GameState.reset_match()
	get_tree().change_scene_to_file("res://scenes/maps/arena_01.tscn")
