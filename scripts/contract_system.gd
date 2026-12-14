class_name ContractSystem
extends RefCounted

const SAVE_VERSION := 1

# Статистика, для которой контракт смотрит на абсолютный суммарный порог,
# а не на прирост от старта контракта.
const ABSOLUTE_STATS: Array[String] = ["total_drained"]

const CONTRACTS: Array[Dictionary] = [
	{
		"id": "first_measure",
		"title": "Первый обмер",
		"description": "Сделай 10 кликов по озеру и докажи городу, что дело пойдёт.",
		"stat": "taps",
		"target": 10,
		"reward": 80
	},
	{
		"id": "bottom_visible",
		"title": "Дно видно",
		"description": "Вычерпай в сумме 25 000 литров воды.",
		"stat": "total_drained",
		"target": 25000,
		"reward": 150
	},
	{
		"id": "surface_treasure",
		"title": "Клад на поверхности",
		"description": "Достань 2 сокровища со дна озера.",
		"stat": "treasures",
		"target": 2,
		"reward": 200
	},
	{
		"id": "city_waits",
		"title": "Город ждёт",
		"description": "Выполни 5 заказов города.",
		"stat": "city_orders",
		"target": 5,
		"reward": 300
	},
	{
		"id": "mechanization",
		"title": "Механизация",
		"description": "Разгони автоматизацию до 5 уровня.",
		"stat": "automation_level",
		"target": 5,
		"reward": 450
	},
	{
		"id": "big_water",
		"title": "Большая вода",
		"description": "Вычерпай в сумме 250 000 литров воды.",
		"stat": "total_drained",
		"target": 250000,
		"reward": 700
	}
]

# Индекс текущего (первого незавершённого) контракта.
var index: int = 0
# Сколько контрактов закрыто наградой.
var completed: int = 0
# Значения статистики на момент старта контракта для счётчиков-приростов.
var _baseline: Dictionary = {}


func restore(data: Dictionary) -> void:
	reset()
	if data.is_empty():
		return
	var total := CONTRACTS.size()
	index = clampi(int(data.get("index", 0)), 0, total)
	var saved_completed := int(data.get("completed", index))
	completed = clampi(saved_completed, 0, index)
	var saved_baseline: Variant = data.get("baseline", {})
	if typeof(saved_baseline) == TYPE_DICTIONARY:
		var source: Dictionary = saved_baseline
		for key in source.keys():
			var stat_key := str(key)
			if stat_key.is_empty():
				continue
			var value := float(source[key])
			if is_nan(value) or is_inf(value):
				continue
			_baseline[stat_key] = value


func current() -> Dictionary:
	if index < 0 or index >= CONTRACTS.size():
		return {}
	return CONTRACTS[index].duplicate()


func progress(stats: Dictionary) -> Dictionary:
	var contract := current()
	if contract.is_empty():
		return {
			"completed": true,
			"id": "",
			"title": "",
			"description": "",
			"stat": "",
			"current": 0.0,
			"target": 0.0,
			"fraction": 1.0,
			"reward": 0,
			"index": CONTRACTS.size(),
			"total": CONTRACTS.size()
		}
	var stat_key := _stat_of(contract)
	var target := _target_of(contract)
	var current_value := _current_for(stat_key, stats, false)
	var fraction := 0.0
	if target > 0.0:
		fraction = clampf(current_value / target, 0.0, 1.0)
	else:
		fraction = 1.0
	return {
		"completed": false,
		"id": _id_of(contract),
		"title": _title_of(contract),
		"description": _description_of(contract),
		"stat": stat_key,
		"current": current_value,
		"target": target,
		"fraction": fraction,
		"reward": _reward_of(contract),
		"index": index,
		"total": CONTRACTS.size()
	}


func check(stats: Dictionary) -> Array:
	var awards: Array = []
	while index < CONTRACTS.size():
		var contract: Dictionary = CONTRACTS[index]
		var stat_key := _stat_of(contract)
		_ensure_baseline(stat_key, stats)
		var target := _target_of(contract)
		var current_value := _current_for(stat_key, stats, true)
		if current_value + 0.0001 < target:
			break
		awards.append({
			"id": _id_of(contract),
			"title": _title_of(contract),
			"reward": _reward_of(contract)
		})
		index += 1
		completed = mini(completed + 1, index)
		if index < CONTRACTS.size():
			var next_stat := _stat_of(CONTRACTS[index])
			if not _is_absolute(next_stat):
				_baseline[next_stat] = _raw_stat(next_stat, stats)
	return awards


func serialize() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"index": index,
		"completed": completed,
		"baseline": _baseline.duplicate()
	}


func reset() -> void:
	index = 0
	completed = 0
	_baseline = {}


func _ensure_baseline(stat_key: String, stats: Dictionary) -> void:
	if _is_absolute(stat_key):
		return
	if _baseline.has(stat_key):
		return
	_baseline[stat_key] = _raw_stat(stat_key, stats)


func _current_for(stat_key: String, stats: Dictionary, use_stored_baseline: bool) -> float:
	var raw := _raw_stat(stat_key, stats)
	if _is_absolute(stat_key):
		return raw
	var base := raw
	if _baseline.has(stat_key):
		base = float(_baseline[stat_key])
	elif use_stored_baseline:
		base = raw
	return maxf(raw - base, 0.0)


func _raw_stat(stat_key: String, stats: Dictionary) -> float:
	if stat_key.is_empty():
		return 0.0
	var value := float(stats.get(stat_key, 0.0))
	if is_nan(value) or is_inf(value):
		return 0.0
	return maxf(value, 0.0)


func _is_absolute(stat_key: String) -> bool:
	return ABSOLUTE_STATS.has(stat_key)


func _id_of(contract: Dictionary) -> String:
	return str(contract.get("id", ""))


func _title_of(contract: Dictionary) -> String:
	return str(contract.get("title", ""))


func _description_of(contract: Dictionary) -> String:
	return str(contract.get("description", ""))


func _stat_of(contract: Dictionary) -> String:
	return str(contract.get("stat", ""))


func _target_of(contract: Dictionary) -> float:
	return float(contract.get("target", 0.0))


func _reward_of(contract: Dictionary) -> int:
	return int(contract.get("reward", 0))
