extends Node3D

const CombatBalance = preload("res://scripts/combat/combat_balance.gd")
const CombatFxScript = preload("res://scripts/fx/combat_fx.gd")

## Arena deathmatch: fair spawns, kevlar, kill feed, first to 16.

@onready var player_spawn: Marker3D = $Spawns/PlayerSpawn
@onready var enemy_spawns: Node3D = $Spawns/EnemySpawns
@onready var hud: CanvasLayer = $HUD
@onready var end_panel: Control = $HUD/EndPanel
@onready var pause_panel: Control = $HUD/PausePanel

var player_scene: PackedScene = preload("res://scenes/player/player.tscn")
var bot_scene: PackedScene = preload("res://scenes/player/bot.tscn")
var player: CharacterBody3D
var bots: Array[CharacterBody3D] = []
var respawn_queue: Array = [] ## {node, t}
var _match_t: float = 0.0
const BOT_NICKS := ["锐刺", "碉堡", "掠影", "雷鸣", "夜枭", "铁篱"]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	end_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_panel.add_to_group("pause_menu")
	pause_panel.visible = false
	end_panel.visible = false
	GameState.score_limit = 16
	GameState.start_match()
	GameState.match_ended.connect(_on_match_ended)
	GameState.score_changed.connect(_update_score)
	GameState.player_died.connect(_on_combatant_died)
	GameState.kill_feed.connect(_on_kill_feed)
	_spawn_all()
	_update_score()
	hud.setup_player(player)
	if hud.has_method("set_quest_lines"):
		hud.set_quest_lines(PackedStringArray())
	if hud.has_method("show_toast"):
		hud.show_toast("死斗 · 先到 %d 杀 · 爆头一枪死 · Esc 暂停" % GameState.score_limit)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not GameState.match_over:
		GameState.toggle_pause_menu(pause_panel)
		get_viewport().set_input_as_handled()


func _spawn_all() -> void:
	player = player_scene.instantiate()
	add_child(player)
	player.global_position = player_spawn.global_position
	_apply_arena_loadout(player)

	var count := 3 + GameState.difficulty # 3 / 4 / 5
	var markers := enemy_spawns.get_children()
	for i in count:
		var bot: CharacterBody3D = bot_scene.instantiate()
		bot.bot_name = BOT_NICKS[i % BOT_NICKS.size()]
		add_child(bot)
		var m: Marker3D = markers[i % markers.size()]
		bot.global_position = m.global_position + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
		_apply_arena_loadout(bot)
		bots.append(bot)


func _apply_arena_loadout(body: Node) -> void:
	if body.has_node("Health"):
		var hc = body.get_node("Health")
		hc.has_armor = true
		if hc.has_method("give_armor"):
			hc.give_armor(CombatBalance.ARMOR_DEFAULT_ARENA)
	if body.get("movement") != null:
		body.movement.run_speed = CombatBalance.SPRINT_SPEED
		body.movement.walk_speed = CombatBalance.WALK_SPEED


func _process(delta: float) -> void:
	if GameState.is_paused or not GameState.match_active:
		return
	_match_t += delta
	# Pressure curve: feed match age to bots
	var phase := 0
	if _match_t > 45.0:
		phase = 2
	elif _match_t > 18.0:
		phase = 1
	for b in bots:
		if is_instance_valid(b):
			b.set("pressure_phase", phase)
	for i in range(respawn_queue.size() - 1, -1, -1):
		respawn_queue[i].t -= delta
		if respawn_queue[i].t <= 0.0:
			_respawn(respawn_queue[i].node)
			respawn_queue.remove_at(i)


func _on_match_ended(winner: int) -> void:
	pause_panel.visible = false
	end_panel.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var label: Label = end_panel.get_node("Panel/VBox/Title")
	label.text = "胜利" if winner == GameState.TEAM_PLAYER else "失败"
	var sub: Label = end_panel.get_node("Panel/VBox/Sub")
	var summary := ProgressTracker.match_summary_text() if ProgressTracker else ""
	sub.text = "比分 %d — %d\n%s" % [GameState.player_score, GameState.enemy_score, summary]
	if winner == GameState.TEAM_PLAYER and hud.has_method("show_toast"):
		hud.show_toast("本局完成 · 查看结算战绩", 2.0)


func _on_combatant_died(who: Node, _killer: Node) -> void:
	if not GameState.match_active:
		return
	# Late-game: slightly longer enemy respawn to keep pressure readable
	var delay := 2.0
	if who != player and _match_t > 45.0:
		delay = 2.8
	respawn_queue.append({"node": who, "t": delay})


func _respawn(node: Node) -> void:
	if not is_instance_valid(node) or not GameState.match_active:
		return
	var pos := _pick_safe_spawn(node == player)
	node.respawn_at(pos)
	_apply_arena_loadout(node)


func _pick_safe_spawn(for_player: bool) -> Vector3:
	var candidates: Array[Vector3] = []
	if for_player:
		candidates.append(player_spawn.global_position)
		for m in enemy_spawns.get_children():
			candidates.append((m as Marker3D).global_position)
	else:
		for m in enemy_spawns.get_children():
			candidates.append((m as Marker3D).global_position)
		candidates.append(player_spawn.global_position)

	var enemies: Array[Node3D] = []
	if for_player:
		for b in bots:
			if is_instance_valid(b) and b.visible:
				enemies.append(b)
	elif is_instance_valid(player) and player.visible:
		enemies.append(player)

	var best := candidates[0]
	var best_score := -99999.0
	for c in candidates:
		var min_d := 9999.0
		for e in enemies:
			min_d = minf(min_d, c.distance_to(e.global_position))
		var score := min_d + randf_range(0.0, 2.0)
		if score > best_score:
			best_score = score
			best = c
	return best + Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5))


func _on_kill_feed(attacker: String, victim: String, headshot: bool) -> void:
	if hud and hud.has_method("push_kill_feed"):
		hud.push_kill_feed(attacker, victim, headshot)


func _update_score() -> void:
	hud.set_score(GameState.player_score, GameState.enemy_score, GameState.score_limit)


func _on_resume_pressed() -> void:
	GameState.resume_from_pause(pause_panel)


func _on_menu_pressed() -> void:
	CombatFxScript.clear_hitstop()
	GameState.reset_match()
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")


func _on_rematch_pressed() -> void:
	CombatFxScript.clear_hitstop()
	GameState.reset_match()
	get_tree().reload_current_scene()
