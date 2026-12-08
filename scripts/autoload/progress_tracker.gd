extends Node

## Local progress: match stats, achievements, cosmetic unlocks (no pay-to-win).

signal achievement_unlocked(id: String, title: String)
signal quest_changed(lines: PackedStringArray)

const SAVE_PATH := "user://progress.cfg"

var lifetime_kills: int = 0
var lifetime_headshots: int = 0
var lifetime_wins: int = 0
var lifetime_slide_kills: int = 0
var lifetime_air_kills: int = 0
var unlocked: Dictionary = {} ## id -> true

## Per-match counters (reset on start_match)
var match_kills: int = 0
var match_deaths: int = 0
var match_headshots: int = 0
var match_damage: float = 0.0
var match_shots: int = 0
var match_hits: int = 0
var match_best_streak: int = 0
var _streak: int = 0
var match_started_msec: int = 0

const ACHIEVEMENTS := {
	"first_blood": {"title": "初血", "desc": "取得第一滴击杀"},
	"headhunter": {"title": "爆头猎手", "desc": "累计爆头 20 次"},
	"sky_assassin": {"title": "空中绞肉", "desc": "空中击杀 5 次"},
	"slope_striker": {"title": "坡道刺客", "desc": "滑铲中击杀 5 次"},
	"arena_champ": {"title": "竞技场冠军", "desc": "赢得一局死斗"},
	"sharpshooter": {"title": "精准射手", "desc": "单局爆头率 ≥ 40%（≥5杀）"},
}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_progress()
	if not GameState.match_started.is_connected(_on_match_started):
		GameState.match_started.connect(_on_match_started)
	if not GameState.match_ended.is_connected(_on_match_ended):
		GameState.match_ended.connect(_on_match_ended)
	if not GameState.kill_feed.is_connected(_on_kill_feed):
		GameState.kill_feed.connect(_on_kill_feed)


func load_progress() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) != OK:
		return
	lifetime_kills = int(cf.get_value("stats", "kills", 0))
	lifetime_headshots = int(cf.get_value("stats", "headshots", 0))
	lifetime_wins = int(cf.get_value("stats", "wins", 0))
	lifetime_slide_kills = int(cf.get_value("stats", "slide_kills", 0))
	lifetime_air_kills = int(cf.get_value("stats", "air_kills", 0))
	for id in ACHIEVEMENTS.keys():
		if bool(cf.get_value("achievements", id, false)):
			unlocked[id] = true


func save_progress() -> void:
	var cf := ConfigFile.new()
	cf.set_value("stats", "kills", lifetime_kills)
	cf.set_value("stats", "headshots", lifetime_headshots)
	cf.set_value("stats", "wins", lifetime_wins)
	cf.set_value("stats", "slide_kills", lifetime_slide_kills)
	cf.set_value("stats", "air_kills", lifetime_air_kills)
	for id in ACHIEVEMENTS.keys():
		cf.set_value("achievements", id, unlocked.get(id, false))
	cf.save(SAVE_PATH)


func _on_match_started() -> void:
	match_kills = 0
	match_deaths = 0
	match_headshots = 0
	match_damage = 0.0
	match_shots = 0
	match_hits = 0
	match_best_streak = 0
	_streak = 0
	match_started_msec = Time.get_ticks_msec()


func _on_match_ended(winner: int) -> void:
	if winner == GameState.TEAM_PLAYER:
		lifetime_wins += 1
		_try_unlock("arena_champ")
		if match_kills >= 5 and float(match_headshots) / float(match_kills) >= 0.4:
			_try_unlock("sharpshooter")
	save_progress()


func _on_kill_feed(attacker: String, victim: String, headshot: bool) -> void:
	## Player kills are counted in HUD (has air/slide context). Only track deaths here.
	if victim == "你":
		note_player_death()
	elif attacker != "你" and headshot:
		pass # rival HS — no player progress


func note_player_kill(headshot: bool, airborne: bool = false, sliding: bool = false) -> void:
	match_kills += 1
	lifetime_kills += 1
	_streak += 1
	match_best_streak = maxi(match_best_streak, _streak)
	if headshot:
		match_headshots += 1
		lifetime_headshots += 1
	if airborne:
		lifetime_air_kills += 1
		if lifetime_air_kills >= 5:
			_try_unlock("sky_assassin")
	if sliding:
		lifetime_slide_kills += 1
		if lifetime_slide_kills >= 5:
			_try_unlock("slope_striker")
	if lifetime_kills >= 1:
		_try_unlock("first_blood")
	if lifetime_headshots >= 20:
		_try_unlock("headhunter")
	save_progress()


func note_player_death() -> void:
	match_deaths += 1
	_streak = 0


func note_damage(dealt: float) -> void:
	match_damage += maxf(0.0, dealt)


func note_shot() -> void:
	match_shots += 1


func note_hit() -> void:
	match_hits += 1


func _try_unlock(id: String) -> void:
	if unlocked.get(id, false):
		return
	if not ACHIEVEMENTS.has(id):
		return
	unlocked[id] = true
	var a: Dictionary = ACHIEVEMENTS[id]
	achievement_unlocked.emit(id, str(a.title))
	save_progress()


func is_unlocked(id: String) -> bool:
	return bool(unlocked.get(id, false))


func match_summary_text() -> String:
	var elapsed := maxi(1, int((Time.get_ticks_msec() - match_started_msec) / 1000.0))
	var acc := 0.0
	if match_shots > 0:
		acc = 100.0 * float(match_hits) / float(match_shots)
	var hs_rate := 0.0
	if match_kills > 0:
		hs_rate = 100.0 * float(match_headshots) / float(match_kills)
	return "击杀 %d · 死亡 %d · 爆头 %d（%.0f%%）\n伤害 %d · 命中率 %.0f%% · 最高连杀 %d · 用时 %ds" % [
		match_kills, match_deaths, match_headshots, hs_rate,
		int(round(match_damage)), acc, match_best_streak, elapsed,
	]


func crosshair_color() -> Color:
	## Cosmetic: unlocked achievements tint the crosshair.
	if is_unlocked("sharpshooter"):
		return Color(1.0, 0.85, 0.25)
	if is_unlocked("headhunter"):
		return Color(1.0, 0.35, 0.3)
	if is_unlocked("arena_champ"):
		return Color(0.45, 1.0, 0.75)
	return Color(1, 1, 1, 0.9)


func achievement_list_text() -> String:
	var lines: PackedStringArray = []
	for id in ACHIEVEMENTS.keys():
		var a: Dictionary = ACHIEVEMENTS[id]
		var mark := "✓" if is_unlocked(id) else "·"
		lines.append("%s %s — %s" % [mark, a.title, a.desc])
	return "\n".join(lines)
