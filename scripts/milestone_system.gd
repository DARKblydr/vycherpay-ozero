class_name MilestoneSystem
extends RefCounted

const SAVE_VERSION := 1

const MILESTONES: Array[Dictionary] = [
	{"liters": 5000.0, "coins": 100, "title": "Первый рубеж"},
	{"liters": 25000.0, "coins": 250, "title": "Опытный добытчик"},
	{"liters": 100000.0, "coins": 500, "title": "Глубокий разрез"},
	{"liters": 500000.0, "coins": 1000, "title": "Хозяин котлована"},
	{"liters": 2000000.0, "coins": 2500, "title": "Легенда озера"},
	{"liters": 5000000.0, "coins": 5000, "title": "Абсолютный рекорд"}
]

# Сколько вех уже получено (индекс следующей неполученной вехи).
var tier: int = 0


func count() -> int:
	return MILESTONES.size()


func is_maxed() -> bool:
	return tier >= MILESTONES.size()


# Восстанавливает tier по уже пройденным вехам. Награды не выдаёт.
func restore(total_drained: float) -> void:
	tier = _tier_for(total_drained)


# Возвращает массив новых наград и сдвигает tier. Повторно те же вехи не выдаёт.
func check(total_drained: float) -> Array:
	var awards: Array = []
	var total := _sanitize(total_drained)
	while tier < MILESTONES.size():
		var milestone: Dictionary = MILESTONES[tier]
		if total + 0.0001 < _liters_of(milestone):
			break
		awards.append({
			"title": _title_of(milestone),
			"coins": _coins_of(milestone),
			"liters": _liters_of(milestone)
		})
		tier += 1
	return awards


# Ближайшая неполученная веха или {} если все получены.
func next_milestone() -> Dictionary:
	if tier >= MILESTONES.size():
		return {}
	var milestone: Dictionary = MILESTONES[tier]
	return {
		"title": _title_of(milestone),
		"coins": _coins_of(milestone),
		"liters": _liters_of(milestone)
	}


# Доля пути от предыдущей вехи до следующей, 0..1.
func progress(total_drained: float) -> float:
	if tier >= MILESTONES.size():
		return 1.0
	var total := _sanitize(total_drained)
	var target := _liters_of(MILESTONES[tier])
	var previous := 0.0
	if tier > 0:
		previous = _liters_of(MILESTONES[tier - 1])
	var span := target - previous
	if span <= 0.0:
		return 1.0
	return clampf((total - previous) / span, 0.0, 1.0)


func serialize() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"tier": tier
	}


# Понимает старые сейвы: без поля tier награды задним числом не выдаются,
# tier только выставляется по total_drained, если тот сохранён.
func restore_state(data: Dictionary) -> void:
	if data.has("tier"):
		tier = clampi(int(data.get("tier", 0)), 0, MILESTONES.size())
		return
	if data.has("total_drained"):
		restore(float(data.get("total_drained", 0.0)))
		return
	tier = 0


func _tier_for(total_drained: float) -> int:
	var total := _sanitize(total_drained)
	var result := 0
	for milestone in MILESTONES:
		if total + 0.0001 < _liters_of(milestone):
			break
		result += 1
	return result


func _sanitize(value: float) -> float:
	if is_nan(value):
		return 0.0
	return maxf(value, 0.0)


func _liters_of(milestone: Dictionary) -> float:
	return float(milestone.get("liters", 0.0))


func _coins_of(milestone: Dictionary) -> int:
	return int(milestone.get("coins", 0))


func _title_of(milestone: Dictionary) -> String:
	return String(milestone.get("title", ""))
