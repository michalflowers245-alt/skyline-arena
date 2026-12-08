class_name Jetpack
extends RefCounted

const CombatBalance = preload("res://scripts/combat/combat_balance.gd")

## Short air boost + glide fuel. Regen on ground.

signal fuel_changed(ratio: float)

var max_fuel: float = 100.0
var fuel: float = 100.0
var drain_rate: float = 28.0
var regen_rate: float = 42.0
var drain_mult: float = 1.0
var active: bool = false
var boost_ratio: float = 0.0
var _ground_regen_cd: float = 0.0
var _was_empty: bool = false


func configure_for_legend(legend: Dictionary) -> void:
	drain_mult = float(legend.get("jet_drain_mult", 1.0))


func reset() -> void:
	fuel = max_fuel
	active = false
	boost_ratio = 0.0
	_ground_regen_cd = 0.0
	_was_empty = false
	fuel_changed.emit(ratio())


func ratio() -> float:
	return fuel / max_fuel


func can_jet() -> bool:
	return fuel > 4.0


func try_impulse(cost: float = 16.0) -> bool:
	if fuel < cost * 0.85:
		return false
	fuel = maxf(0.0, fuel - cost)
	_ground_regen_cd = CombatBalance.JET_REGEN_DELAY
	fuel_changed.emit(ratio())
	_check_empty()
	return true


func tick_regen(delta: float, on_ground: bool) -> void:
	## Call every physics frame from movement (ground + air).
	if on_ground:
		_ground_regen_cd = maxf(0.0, _ground_regen_cd - delta)
		if _ground_regen_cd > 0.0 or active:
			return
		var before := fuel
		fuel = minf(max_fuel, fuel + regen_rate * delta)
		if not is_equal_approx(before, fuel):
			fuel_changed.emit(ratio())
			if _was_empty and fuel > 8.0:
				_was_empty = false
	else:
		# Tiny air trickle so empty jet isn't a softlock mid-map
		if not active and fuel < max_fuel * 0.35:
			var before2 := fuel
			fuel = minf(max_fuel * 0.35, fuel + CombatBalance.JET_AIR_REGEN * delta)
			if not is_equal_approx(before2, fuel):
				fuel_changed.emit(ratio())


func update_hold(delta: float, holding: bool, on_ground: bool, wish_dir: Vector3) -> Vector3:
	active = false
	boost_ratio = 0.0
	var force := Vector3.ZERO
	if holding and can_jet() and not on_ground:
		active = true
		_ground_regen_cd = CombatBalance.JET_REGEN_DELAY
		var drain := drain_rate * drain_mult
		force.y = CombatBalance.JET_HOLD_THRUST
		if wish_dir.length() > 0.05:
			force += wish_dir.normalized() * CombatBalance.JET_HORIZ
			boost_ratio = 1.0
			drain *= 1.25
		else:
			boost_ratio = 0.4
		fuel = maxf(0.0, fuel - drain * delta)
		fuel_changed.emit(ratio())
		_check_empty()
	return force


func spend(amount: float) -> bool:
	if fuel < amount:
		return false
	fuel -= amount
	_ground_regen_cd = CombatBalance.JET_REGEN_DELAY
	fuel_changed.emit(ratio())
	_check_empty()
	return true


func _check_empty() -> void:
	if fuel <= 4.0:
		_was_empty = true
