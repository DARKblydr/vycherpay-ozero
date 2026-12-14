class_name ComboSystem
extends RefCounted

const COMBO_WINDOW := 1.15
const MAX_MULTIPLIER := 2.0
const GOLDEN_EVERY := 10

var streak := 0
var best_streak := 0
var timer := 0.0
var golden_hits := 0
var _last_now := -1000.0


func register_scoop(now: float) -> Dictionary:
	if timer <= 0.0 or now - _last_now > COMBO_WINDOW:
		streak = 0
	streak += 1
	best_streak = maxi(best_streak, streak)
	_last_now = now
	timer = COMBO_WINDOW
	var golden := streak % GOLDEN_EVERY == 0
	var mult := clampf(1.0 + 0.05 * float(streak - 1), 1.0, MAX_MULTIPLIER)
	if golden:
		mult *= 1.5
		golden_hits += 1
	return {
		"streak": streak,
		"multiplier": mult,
		"golden": golden,
		"bonus_liters_factor": mult
	}


func tick(delta: float) -> void:
	if timer > 0.0:
		timer = maxf(0.0, timer - maxf(0.0, delta))
		if timer <= 0.0:
			streak = 0


func is_active() -> bool:
	return timer > 0.0 and streak > 1


func multiplier() -> float:
	return clampf(1.0 + 0.05 * float(maxi(0, streak - 1)), 1.0, MAX_MULTIPLIER)


func progress() -> float:
	return clampf(timer / COMBO_WINDOW, 0.0, 1.0)


func reset() -> void:
	streak = 0
	timer = 0.0
	_last_now = -1000.0


func serialize() -> Dictionary:
	return {"best_streak": best_streak, "golden_hits": golden_hits}


func restore(data: Dictionary) -> void:
	best_streak = maxi(0, int(data.get("best_streak", 0)))
	golden_hits = maxi(0, int(data.get("golden_hits", 0)))
	reset()
