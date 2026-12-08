class_name HealthComponent
extends Node

const CombatBalance = preload("res://scripts/combat/combat_balance.gd")

## CS-style: 100 HP + kevlar. Armored damage to HP = raw * armor_pen.
## Lethal hits eliminate immediately (no DBNO).

signal damaged(amount: float, from: Node, headshot: bool)
signal died(killer: Node)
signal downed(killer: Node) ## kept for UI hooks; rarely used when DOWNED_DURATION=0
signal healed(amount: float)
signal armor_broken

@export var max_hp: float = 100.0
@export var max_shield: float = 100.0

var hp: float = 100.0
var shield: float = 0.0
var has_armor: bool = false
var alive: bool = true
var is_downed: bool = false
var downed_t: float = 0.0
var team: int = 0
var owner_body: Node3D
var _last_attacker: Node = null
var last_hit_headshot: bool = false
var last_hit_damage: float = 0.0


func setup(body: Node3D, p_team: int, legend: Dictionary) -> void:
	owner_body = body
	team = p_team
	max_hp = CombatBalance.HP_MAX
	hp = max_hp
	max_shield = CombatBalance.ARMOR_MAX
	if bool(legend.get("has_armor", false)):
		shield = CombatBalance.ARMOR_DEFAULT_ARENA
		has_armor = true
	else:
		shield = 0.0
		has_armor = false
	alive = true
	is_downed = false
	downed_t = 0.0


func reset() -> void:
	hp = max_hp
	if has_armor or shield > 0.0:
		shield = CombatBalance.ARMOR_DEFAULT_ARENA
	alive = true
	is_downed = false
	downed_t = 0.0
	last_hit_headshot = false


func give_armor(amount: float) -> void:
	shield = minf(max_shield, amount)
	has_armor = shield > 0.0


func tick(delta: float) -> void:
	if not is_downed or not alive:
		return
	downed_t -= delta
	if downed_t <= 0.0:
		_eliminate(_last_attacker)


func apply_damage(amount: float, from: Node = null, headshot: bool = false, armor_pen: float = 0.5) -> void:
	if not alive:
		return
	if owner_body and owner_body.get("_spawn_protect_t") != null:
		if float(owner_body.get("_spawn_protect_t")) > 0.0:
			return

	_last_attacker = from
	last_hit_headshot = headshot

	if is_downed:
		_eliminate(from)
		return

	var hit_mult := CombatBalance.HEAD_MULT if headshot else CombatBalance.BODY_MULT
	var raw := amount * hit_mult

	var hp_dmg := raw
	if CombatBalance.USE_CS_ARMOR and shield > 0.0:
		var pen := clampf(armor_pen, 0.05, 1.0)
		# CS: armored HP damage ≈ raw * armor_pen (AK head ~111, M4 head ~92)
		hp_dmg = raw * pen
		var blocked := raw - hp_dmg
		shield = maxf(0.0, shield - blocked)
		if shield <= 0.0:
			armor_broken.emit()
			has_armor = false
	else:
		# Soft shield-first fallback
		if shield > 0.0:
			var absorbed := minf(shield, hp_dmg)
			shield -= absorbed
			hp_dmg -= absorbed
			if shield <= 0.0:
				armor_broken.emit()
				has_armor = false

	last_hit_damage = hp_dmg # actual HP damage after armor (for floating numbers)

	# Explicit one-tap headshots (armor cannot save)
	if headshot and CombatBalance.HEADSHOT_ALWAYS_LETHAL:
		hp_dmg = maxf(hp_dmg, hp + 0.01)
		last_hit_damage = hp_dmg

	if hp_dmg > 0.0:
		hp -= hp_dmg

	damaged.emit(amount, from, headshot)

	if owner_body and owner_body.has_method("on_combat_hit"):
		owner_body.on_combat_hit(from)

	if hp <= 0.0:
		hp = 0.0
		if CombatBalance.DOWNED_DURATION <= 0.01:
			_eliminate(from)
		else:
			_enter_downed(from)


func _enter_downed(killer: Node) -> void:
	if is_downed:
		return
	is_downed = true
	downed_t = CombatBalance.DOWNED_DURATION
	downed.emit(killer)


func _eliminate(killer: Node) -> void:
	alive = false
	is_downed = false
	hp = 0.0
	died.emit(killer)


func heal(amount: float) -> void:
	if not alive or is_downed:
		return
	hp = minf(max_hp, hp + amount)
	healed.emit(amount)
