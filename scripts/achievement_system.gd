class_name AchievementSystem
extends RefCounted

const ACHIEVEMENTS: Array[Dictionary] = [
	{
		"id": "first_scoop",
		"title": "Первый глоток",
		"description": "Сделай свой первый клик по озеру.",
		"reward": 50,
		"stat": "taps",
		"target": 1
	},
	{
		"id": "hundred_taps",
		"title": "Сто гребков",
		"description": "Сделай 100 кликов по озеру.",
		"reward": 150,
		"stat": "taps",
		"target": 100
	},
	{
		"id": "first_treasure",
		"title": "Первая находка",
		"description": "Достань первое сокровище со дна озера.",
		"reward": 100,
		"stat": "treasures",
		"target": 1
	},
	{
		"id": "treasure_hunter",
		"title": "Кладоискатель",
		"description": "Достань 5 сокровищ со дна озера.",
		"reward": 300,
		"stat": "treasures",
		"target": 5
	},
	{
		"id": "first_order",
		"title": "Первый заказ",
		"description": "Выполни первый заказ города.",
		"reward": 100,
		"stat": "city_orders",
		"target": 1
	},
	{
		"id": "city_supplier",
		"title": "Поставщик города",
		"description": "Выполни 10 заказов города.",
		"reward": 250,
		"stat": "city_orders",
		"target": 10
	},
	{
		"id": "upgrade_1",
		"title": "Первое улучшение",
		"description": "Купи первое улучшение.",
		"reward": 50,
		"stat": "upgrades_total",
		"target": 1
	},
	{
		"id": "upgrade_8",
		"title": "Мастер оснастки",
		"description": "Купи 8 улучшений.",
		"reward": 200,
		"stat": "upgrades_total",
		"target": 8
	},
	{
		"id": "automation_5",
		"title": "Насосы гудят",
		"description": "Доведи автоматизацию до 5 уровня.",
		"reward": 300,
		"stat": "automation_level",
		"target": 5
	},
	{
		"id": "combo_10",
		"title": "Серия из десяти",
		"description": "Достигни лучшей серии из 10 кликов подряд.",
		"reward": 200,
		"stat": "best_combo",
		"target": 10
	},
	{
		"id": "deep_100k",
		"title": "Сто тысяч литров",
		"description": "Вычерпай в сумме 100 000 литров воды.",
		"reward": 400,
		"stat": "total_drained",
		"target": 100000
	},
	{
		"id": "level_10",
		"title": "Десять озёр позади",
		"description": "Заверши 10 уровней.",
		"reward": 500,
		"stat": "levels_completed",
		"target": 10
	}
]

var unlocked: Dictionary = {}
var reward_total: int = 0


func restore(data: Dictionary) -> void:
	unlocked.clear()
	reward_total = 0
	if data.is_empty():
		return
	var saved_unlocked: Variant = data.get("unlocked", {})
	var expected_total := 0
	if typeof(saved_unlocked) == TYPE_DICTIONARY:
		var saved_dict: Dictionary = saved_unlocked
		for key in saved_dict.keys():
			var id := str(key)
			if _find(id).is_empty():
				continue
			if bool(saved_dict[key]):
				unlocked[id] = true
				expected_total += int(_find(id)["reward"])
	elif typeof(saved_unlocked) == TYPE_ARRAY:
		var saved_list: Array = saved_unlocked
		for item in saved_list:
			var id := str(item)
			if unlocked.has(id):
				continue
			var achievement := _find(id)
			if achievement.is_empty():
				continue
			unlocked[id] = true
			expected_total += int(achievement["reward"])
	if data.has("reward_total"):
		reward_total = maxi(0, int(data.get("reward_total", 0)))
	else:
		reward_total = expected_total


func check(stats: Dictionary) -> Array:
	var newly_unlocked: Array = []
	for achievement in ACHIEVEMENTS:
		var id := str(achievement["id"])
		if unlocked.has(id):
			continue
		var stat_key := str(achievement["stat"])
		var current := int(stats.get(stat_key, 0))
		var target := int(achievement["target"])
		if current < target:
			continue
		unlocked[id] = true
		reward_total += int(achievement["reward"])
		newly_unlocked.append(_reward_payload(achievement))
	return newly_unlocked


func serialize() -> Dictionary:
	return {
		"unlocked": unlocked.duplicate(),
		"reward_total": reward_total
	}


func progress() -> Dictionary:
	return {
		"unlocked": unlocked.size(),
		"total": ACHIEVEMENTS.size()
	}


func list_all() -> Array:
	var result: Array = []
	for achievement in ACHIEVEMENTS:
		var entry := achievement.duplicate()
		entry["unlocked"] = unlocked.has(str(achievement["id"]))
		result.append(entry)
	return result


func _find(id: String) -> Dictionary:
	for achievement in ACHIEVEMENTS:
		if str(achievement["id"]) == id:
			return achievement
	return {}


func _reward_payload(achievement: Dictionary) -> Dictionary:
	return {
		"id": str(achievement["id"]),
		"title": str(achievement["title"]),
		"description": str(achievement["description"]),
		"reward": int(achievement["reward"])
	}
