extends Node

## Global match / settings — Chinese legend copy.

signal match_started
signal match_ended(winner_team: int)
signal player_died(who: Node, killer: Node)
signal score_changed
signal kill_feed(attacker: String, victim: String, headshot: bool)
signal pause_changed(paused: bool)

const TEAM_PLAYER := 0
const TEAM_ENEMY := 1
const SETTINGS_PATH := "user://settings.cfg"

var selected_legend_id: String = "striker"
var mouse_sensitivity: float = 0.0045
var aim_sens_mult: float = 0.75
var master_volume: float = 0.85 ## 0..1 linear
var difficulty: int = 1 # default Normal for playable PK
var graphics_quality: int = 2 # 0 low / 1 med / 2 high → PolishConfig

var player_score: int = 0
var enemy_score: int = 0
var score_limit: int = 16
var match_active: bool = false
var match_over: bool = false
var is_paused: bool = false

var legends := {
	"striker": {
		"name": "突击者",
		"role": "突击",
		"color": Color(0.95, 0.45, 0.2),
		"passive": "喷气耗油更慢",
		"ability": "冲刺爆发 — 向前猛冲",
		"hp": 100,
		"jet_drain_mult": 0.75,
		"ability_id": "dash_burst",
	},
	"scout": {
		"name": "侦察者",
		"role": "侦察",
		"color": Color(0.35, 0.75, 0.95),
		"passive": "喷气时重力更低，更好滑翔",
		"ability": "脉冲扫描 — 标记附近敌人",
		"hp": 100,
		"jet_drain_mult": 1.0,
		"ability_id": "pulse_scan",
	},
	"bulwark": {
		"name": "壁垒",
		"role": "坦克",
		"color": Color(0.55, 0.85, 0.4),
		"passive": "出生带护甲",
		"ability": "震地砸落 — 落地冲击波",
		"hp": 100,
		"jet_drain_mult": 1.1,
		"ability_id": "seismic_drop",
		"has_armor": true,
	},
}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	apply_audio()
	apply_graphics()


func get_legend(id: String = "") -> Dictionary:
	var key := id if id != "" else selected_legend_id
	return legends.get(key, legends["striker"])


func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) != OK:
		return
	selected_legend_id = str(cf.get_value("player", "legend", selected_legend_id))
	difficulty = int(cf.get_value("player", "difficulty", difficulty))
	mouse_sensitivity = float(cf.get_value("input", "mouse_sensitivity", mouse_sensitivity))
	aim_sens_mult = float(cf.get_value("input", "aim_sens_mult", aim_sens_mult))
	master_volume = clampf(float(cf.get_value("audio", "master_volume", master_volume)), 0.0, 1.0)
	graphics_quality = clampi(int(cf.get_value("graphics", "quality", graphics_quality)), 0, 2)


func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("player", "legend", selected_legend_id)
	cf.set_value("player", "difficulty", difficulty)
	cf.set_value("input", "mouse_sensitivity", mouse_sensitivity)
	cf.set_value("input", "aim_sens_mult", aim_sens_mult)
	cf.set_value("audio", "master_volume", master_volume)
	cf.set_value("graphics", "quality", graphics_quality)
	cf.save(SETTINGS_PATH)


func apply_audio() -> void:
	if AudioBus and AudioBus.has_method("set_master_linear"):
		AudioBus.set_master_linear(master_volume)


func apply_graphics() -> void:
	var PolishConfigScript = load("res://scripts/render/polish_config.gd")
	if PolishConfigScript:
		PolishConfigScript.apply_quality(graphics_quality)


func set_paused(paused: bool) -> void:
	is_paused = paused
	Engine.time_scale = 1.0
	var tree := get_tree()
	if tree:
		tree.paused = paused
	pause_changed.emit(paused)


func toggle_pause_menu(pause_ui: Control) -> void:
	if pause_ui == null:
		return
	if end_match_blocking():
		return
	if pause_ui.visible:
		pause_ui.visible = false
		set_paused(false)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		pause_ui.visible = true
		set_paused(true)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func resume_from_pause(pause_ui: Control) -> void:
	if pause_ui:
		pause_ui.visible = false
	set_paused(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func end_match_blocking() -> bool:
	return match_over


func reset_match() -> void:
	player_score = 0
	enemy_score = 0
	match_active = false
	match_over = false
	Engine.time_scale = 1.0
	set_paused(false)
	if AudioBus and AudioBus.has_method("stop_combat_music"):
		AudioBus.stop_combat_music(0.4)
	score_changed.emit()


func add_score(team: int, amount: int = 1) -> void:
	if not match_active:
		return
	if team == TEAM_PLAYER:
		player_score += amount
	else:
		enemy_score += amount
	score_changed.emit()
	if player_score >= score_limit:
		end_match(TEAM_PLAYER)
	elif enemy_score >= score_limit:
		end_match(TEAM_ENEMY)


func emit_kill_feed(attacker: String, victim: String, headshot: bool = false) -> void:
	kill_feed.emit(attacker, victim, headshot)


func start_match() -> void:
	player_score = 0
	enemy_score = 0
	match_active = true
	match_over = false
	Engine.time_scale = 1.0
	set_paused(false)
	score_changed.emit()
	match_started.emit()


func end_match(winner: int) -> void:
	if not match_active:
		return
	match_active = false
	match_over = true
	Engine.time_scale = 1.0
	set_paused(true) # freeze combat; EndPanel is PROCESS_MODE_ALWAYS
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	match_ended.emit(winner)
