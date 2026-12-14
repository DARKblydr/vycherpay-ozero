class_name DailyChallenge
extends RefCounted

const BASE_TARGET := 6000.0
const BASE_REWARD := 200
const REWARD_STEP := 50
const REWARD_LEVEL_STEP := 10

var date_key: String = ""
var progress_liters: float = 0.0
var claimed: bool = false
var target_liters: float = BASE_TARGET
var reward_coins: int = BASE_REWARD


func _init() -> void:
	date_key = today_key()


static func today_key() -> String:
	return Time.get_date_string_from_system()


static func reward_for_level(level: int) -> int:
	return BASE_REWARD + REWARD_STEP * int(floor(maxi(0, level) / float(REWARD_LEVEL_STEP)))


func restore(data: Dictionary, level: int) -> void:
	date_key = str(data.get("date", ""))
	progress_liters = maxf(0.0, float(data.get("progress", 0.0)))
	target_liters = maxf(1.0, float(data.get("target", BASE_TARGET)))
	claimed = bool(data.get("claimed", false))
	reward_coins = reward_for_level(level)
	if progress_liters < target_liters:
		claimed = false


func refresh_for_today(level: int) -> bool:
	reward_coins = reward_for_level(level)
	var today := today_key()
	if date_key == today:
		return false
	date_key = today
	progress_liters = 0.0
	claimed = false
	return true


func add_drained(amount: float) -> Dictionary:
	if amount > 0.0:
		progress_liters += amount
	if claimed or progress_liters < target_liters:
		return {"completed": false, "reward": 0}
	claimed = true
	return {"completed": true, "reward": reward_coins}


func status(level: int) -> Dictionary:
	reward_coins = reward_for_level(level)
	var fraction := 0.0
	if target_liters > 0.0:
		fraction = clampf(progress_liters / target_liters, 0.0, 1.0)
	return {
		"date": date_key,
		"progress": progress_liters,
		"target": target_liters,
		"reward": reward_coins,
		"claimed": claimed,
		"fraction": fraction
	}


func serialize() -> Dictionary:
	return {
		"date": date_key,
		"progress": progress_liters,
		"target": target_liters,
		"reward": reward_coins,
		"claimed": claimed
	}
