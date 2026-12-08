class_name WeaponData
extends Resource

## CS-inspired loadout: AK / M4 / AWP-lite.

@export var id: String = "ar"
@export var display_name: String = "突击步枪"
@export var damage: float = 36.0
@export var fire_rate: float = 10.0
@export var mag_size: int = 30
@export var reserve: int = 90
@export var reload_time: float = 2.2
@export var deploy_time: float = 0.55
@export var spread: float = 0.008
@export var aim_spread: float = 0.003
@export var range_m: float = 120.0
@export var recoil_pitch: float = 0.012
@export var recoil_yaw: float = 0.004
@export var headshot_mult: float = 1.0 ## Health uses CombatBalance.HEAD_MULT
@export var armor_pen: float = 0.775 ## CS armor penetration (0-1)
@export var automatic: bool = true
@export var falloff_start: float = 25.0
@export var falloff_end: float = 70.0
@export var falloff_min: float = 0.85
@export var move_spread_mult: float = 1.6
@export var air_spread_mult: float = 2.2
## Per-shot recoil pattern (pitch, yaw) scaled by recoil_* — cycles while spraying
@export var spray_pattern: PackedVector2Array = PackedVector2Array()
@export var tag: String = "" ## short HUD identity e.g. 破甲


static func make_loadout() -> Array[WeaponData]:
	# AK — high body + pen; head always lethal
	var ar := WeaponData.new()
	ar.id = "ar"
	ar.display_name = "AK 突击步枪"
	ar.tag = "破甲"
	ar.damage = 38.0
	ar.fire_rate = 10.0
	ar.mag_size = 30
	ar.reserve = 90
	ar.reload_time = 2.4
	ar.deploy_time = 0.6
	ar.spread = 0.0045
	ar.aim_spread = 0.0014
	ar.recoil_pitch = 0.015
	ar.recoil_yaw = 0.006
	ar.armor_pen = 0.80
	ar.automatic = true
	ar.range_m = 140.0
	ar.falloff_start = 35.0
	ar.falloff_end = 90.0
	ar.falloff_min = 0.82
	ar.move_spread_mult = 1.35
	ar.air_spread_mult = 1.7
	ar.spray_pattern = PackedVector2Array([
		Vector2(1.0, 0.1), Vector2(1.15, -0.35), Vector2(1.2, 0.45), Vector2(1.05, -0.55),
		Vector2(0.95, 0.7), Vector2(0.9, -0.4), Vector2(0.85, 0.25), Vector2(0.8, -0.15),
		Vector2(0.75, 0.5), Vector2(0.7, -0.6), Vector2(0.65, 0.35), Vector2(0.6, 0.1),
	])

	# M4 — lower body / pen, easier spray control
	var m4 := WeaponData.new()
	m4.id = "smg"
	m4.display_name = "M4 卡宾枪"
	m4.tag = "控射"
	m4.damage = 30.0
	m4.fire_rate = 11.0
	m4.mag_size = 30
	m4.reserve = 90
	m4.reload_time = 2.2
	m4.deploy_time = 0.5
	m4.spread = 0.0035
	m4.aim_spread = 0.0010
	m4.recoil_pitch = 0.010
	m4.recoil_yaw = 0.004
	m4.armor_pen = 0.62
	m4.automatic = true
	m4.range_m = 130.0
	m4.falloff_start = 32.0
	m4.falloff_end = 85.0
	m4.falloff_min = 0.8
	m4.move_spread_mult = 1.2
	m4.air_spread_mult = 1.55
	m4.spray_pattern = PackedVector2Array([
		Vector2(1.0, 0.05), Vector2(1.05, 0.2), Vector2(1.0, -0.25), Vector2(0.95, 0.3),
		Vector2(0.9, -0.15), Vector2(0.85, 0.1), Vector2(0.8, -0.2), Vector2(0.75, 0.15),
	])

	# DMR — heavy body, harsh move spread
	var dmr := WeaponData.new()
	dmr.id = "dmr"
	dmr.display_name = "精确射手步枪"
	dmr.tag = "点杀"
	dmr.damage = 78.0
	dmr.fire_rate = 1.15
	dmr.mag_size = 10
	dmr.reserve = 30
	dmr.reload_time = 3.0
	dmr.deploy_time = 0.85
	dmr.spread = 0.0022
	dmr.aim_spread = 0.0004
	dmr.recoil_pitch = 0.048
	dmr.recoil_yaw = 0.008
	dmr.armor_pen = 0.95
	dmr.automatic = false
	dmr.range_m = 200.0
	dmr.falloff_start = 60.0
	dmr.falloff_end = 140.0
	dmr.falloff_min = 0.92
	dmr.move_spread_mult = 2.4
	dmr.air_spread_mult = 2.8
	dmr.spray_pattern = PackedVector2Array([Vector2(1.0, 0.0), Vector2(0.85, 0.15), Vector2(0.7, -0.1)])

	return [ar, m4, dmr]
