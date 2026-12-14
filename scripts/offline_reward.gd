class_name OfflineReward
extends RefCounted

const MAX_SECONDS := 7200.0
const MIN_SECONDS := 120.0
const EFFICIENCY := 0.05
const MAX_COINS := 250
const LITERS_PER_COIN := 100.0


static func now_unix() -> float:
	return float(Time.get_unix_time_from_system())


static func calculate(seconds: float, automation_lps: float) -> Dictionary:
	var counted := clampf(seconds, 0.0, MAX_SECONDS)
	var rate := maxf(0.0, automation_lps)
	var coins := 0
	if counted >= MIN_SECONDS and rate > 0.0:
		coins = int(floor(rate * counted * EFFICIENCY / LITERS_PER_COIN))
		coins = clampi(coins, 0, MAX_COINS)
	return {
		"coins": coins,
		"seconds": counted,
		"efficiency": EFFICIENCY
	}


static func format_duration(seconds: float) -> String:
	var total := int(floor(maxf(0.0, seconds)))
	var hours := floori(total / 3600.0)
	var minutes := floori(float(total % 3600) / 60.0)
	if hours > 0:
		if minutes > 0:
			return "%d ч %d мин" % [hours, minutes]
		return "%d ч" % hours
	if minutes > 0:
		return "%d мин" % minutes
	return "%d с" % total
