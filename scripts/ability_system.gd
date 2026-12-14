class_name AbilitySystem
extends RefCounted

const MAX_CHARGE := 100.0
const CHARGE_PER_SCOOP := 8.0
const CHARGE_GOLDEN := 25.0
const DURATION := 20.0
const AUTO_BOOST := 2.0
const MANUAL_BOOST := 1.25

var charge := 0.0
var active_left := 0.0
var activations := 0


func add_scoop_charge(golden: bool) -> void:
	if is_active():
		return
	var gain := CHARGE_GOLDEN if golden else CHARGE_PER_SCOOP
	charge = clampf(charge + gain, 0.0, MAX_CHARGE)


func can_activate() -> bool:
	return not is_active() and charge >= MAX_CHARGE


func activate() -> bool:
	if not can_activate():
		return false
	charge = 0.0
	active_left = DURATION
	activations += 1
	return true


func tick(delta: float) -> void:
	if active_left <= 0.0:
		return
	active_left = maxf(0.0, active_left - maxf(0.0, delta))
	if active_left <= 0.0:
		charge = 0.0


func is_active() -> bool:
	return active_left > 0.0


func auto_multiplier() -> float:
	return AUTO_BOOST if is_active() else 1.0


func manual_multiplier() -> float:
	return MANUAL_BOOST if is_active() else 1.0


func charge_fraction() -> float:
	return clampf(charge / MAX_CHARGE, 0.0, 1.0)


func seconds_left() -> float:
	return maxf(0.0, active_left)


func serialize() -> Dictionary:
	return {
		"charge": charge,
		"activations": activations
	}


func restore(data: Dictionary) -> void:
	charge = clampf(float(data.get("charge", 0.0)), 0.0, MAX_CHARGE)
	activations = maxi(0, int(data.get("activations", 0)))
	active_left = 0.0


func reset() -> void:
	charge = 0.0
	active_left = 0.0
	activations = 0
