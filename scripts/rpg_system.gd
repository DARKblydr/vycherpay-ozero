class_name RpgSystem
extends RefCounted

## Состояние и логика RPG-прогрессии «Вычерпай озеро».
## Данные (дерево узлов и конфиг) читаются из JSON, состояние живёт здесь.
## Бонусы никогда не сохраняются — они всегда пересчитываются из рангов узлов.

const MAX_LEVEL: int = 99999
const SAVE_VERSION: int = 1
const INT_CAP: int = 2147483647
const FLOAT_CAP: float = 1.0e300
const MAX_RANK_CAP: int = 999

const DEFAULT_CONFIG: Dictionary = {
	"points_per_level": 1,
	"points_every": 10,
	"points_per_milestone": 1,
	"max_rank": MAX_RANK_CAP
}

var level: int = 1
var xp: float = 0.0
var points: int = 0
var spent_points: int = 0
var ranks: Dictionary = {}
var respec_count: int = 0
var data: Dictionary = {}
var config: Dictionary = {}

var _nodes: Dictionary = {}
var _order: Array = []
var _branches: Dictionary = {}
var _branch_order: Array = []
var _branch_map: Dictionary = {}


func _init() -> void:
	data = _empty_data()
	config = DEFAULT_CONFIG.duplicate(true)


# --- Загрузка данных ------------------------------------------------------

# Читает дерево и конфиг. Возвращает false, если дерево не прочитано,
# но объект остаётся рабочим (пустое дерево + конфиг по умолчанию).
func load_data(tree_path: String = "res://data/rpg_tree.json", config_path: String = "res://data/rpg_config.json") -> bool:
	_nodes.clear()
	_order.clear()
	_branches.clear()
	_branch_order.clear()
	_branch_map.clear()
	data = _empty_data()
	config = DEFAULT_CONFIG.duplicate(true)

	var tree_ok := _read_tree(tree_path)
	_read_config(config_path)
	_prune_ranks()
	_build_data()
	return tree_ok


# --- Кривая опыта ---------------------------------------------------------

# Сколько опыта нужно, чтобы уйти с уровня L на L+1.
# Считается во float64: XP(99999) ~5e19, что не влезает в int64.
static func xp_for_level(for_level: int) -> float:
	if for_level < 1:
		return 0.0
	if for_level >= MAX_LEVEL:
		return 0.0
	var lf := float(for_level)
	var base := 100.0 * pow(lf, 2.5)
	var scale := 1.0 + lf / 250.0
	var value := base * scale * scale
	if not is_finite(value):
		return 0.0
	return roundf(value)


func xp_to_next() -> float:
	if level >= MAX_LEVEL:
		return 0.0
	return maxf(xp_for_level(level), 0.0)


func xp_progress() -> float:
	var need := xp_to_next()
	if need <= 0.0:
		return 1.0
	return clampf(xp / need, 0.0, 1.0)


# --- Начисление опыта -----------------------------------------------------

func add_xp(amount: float) -> Dictionary:
	_clamp_level()
	var result := {"levels": 0, "points": 0, "level": level}
	if level >= MAX_LEVEL:
		xp = 0.0
		return result
	if not is_finite(amount) or amount <= 0.0:
		xp = clampf(xp, 0.0, FLOAT_CAP)
		return result

	xp += amount
	if not is_finite(xp):
		xp = FLOAT_CAP

	var gained_levels := 0
	var gained_points := 0
	while level < MAX_LEVEL:
		var need := xp_for_level(level)
		if need <= 0.0 or xp < need:
			break
		xp -= need
		level += 1
		gained_levels += 1
		gained_points += _points_for_level(level)
		if xp < 0.0:
			xp = 0.0

	if level >= MAX_LEVEL:
		level = MAX_LEVEL
		xp = 0.0
	else:
		xp = clampf(xp, 0.0, FLOAT_CAP)

	if gained_points > 0:
		points = clampi(points + gained_points, 0, INT_CAP)

	result["levels"] = gained_levels
	result["points"] = gained_points
	result["level"] = level
	return result


# --- Очки и покупки -------------------------------------------------------

func available_points() -> int:
	return clampi(points - spent_points, 0, INT_CAP)


func can_buy(node_id: String) -> bool:
	var id := str(node_id)
	if not _nodes.has(id):
		return false
	var node: Dictionary = _nodes[id]
	var rank := _rank_of(id)
	if rank >= _max_rank_of(node):
		return false
	if level < _as_int(node.get("required_level", 1), 1):
		return false

	var prereqs: Variant = node.get("prerequisites", [])
	if typeof(prereqs) == TYPE_ARRAY:
		var list: Array = prereqs
		for item in list:
			if _rank_of(str(item)) <= 0:
				return false
	elif typeof(prereqs) == TYPE_DICTIONARY:
		var dict: Dictionary = prereqs
		for key in dict.keys():
			var needed := maxi(_as_int(dict[key], 1), 1)
			if _rank_of(str(key)) < needed:
				return false

	var cost := _cost_of(node, rank)
	return available_points() >= cost


func buy(node_id: String) -> bool:
	if not can_buy(node_id):
		return false
	var id := str(node_id)
	var node: Dictionary = _nodes[id]
	var rank := _rank_of(id)
	var cost := _cost_of(node, rank)
	var next_rank := rank + 1
	if next_rank > _max_rank_of(node):
		return false
	ranks[id] = next_rank
	spent_points = clampi(spent_points + cost, 0, INT_CAP)
	return true


# Сбрасывает все ранги, возвращая очки. Уровень, опыт и валюта не трогаются.
func respec() -> bool:
	if spent_points <= 0:
		var has_rank := false
		for key in ranks.keys():
			if _as_int(ranks[key], 0) > 0:
				has_rank = true
				break
		if not has_rank:
			return false
	ranks.clear()
	spent_points = 0
	respec_count = clampi(respec_count + 1, 0, INT_CAP)
	return true


# --- Бонусы ---------------------------------------------------------------

# Сумма bonuses[key] * rank по всем купленным узлам.
func bonus(key: String) -> float:
	if key.is_empty():
		return 0.0
	var total := 0.0
	for node_id in ranks.keys():
		var rank := _as_int(ranks[node_id], 0)
		if rank <= 0:
			continue
		var node: Dictionary = _nodes.get(str(node_id), {})
		if node.is_empty():
			continue
		var bonuses: Variant = node.get("bonuses", {})
		if typeof(bonuses) != TYPE_DICTIONARY:
			continue
		var table: Dictionary = bonuses
		if not table.has(key):
			continue
		total += _as_float(table[key]) * float(rank)
	if not is_finite(total):
		return 0.0
	return total


# --- Данные для UI --------------------------------------------------------

func branch_nodes(branch_id: String) -> Array:
	var result: Array = []
	if not _branches.has(branch_id) and not _branch_exists(branch_id):
		return result
	var ids: Array = _nodes_of_branch(branch_id)
	for node_id in ids:
		var state := node_state(str(node_id))
		if not state.is_empty():
			result.append(state)
	return result


func node_state(node_id: String) -> Dictionary:
	var id := str(node_id)
	if not _nodes.has(id):
		return {}
	var node: Dictionary = _nodes[id]
	var rank := _rank_of(id)
	var max_rank := _max_rank_of(node)
	var cost := 0
	if rank < max_rank:
		cost = _cost_of(node, rank)
	var requires: Array = []
	var requires_met := true
	var prereqs: Variant = node.get("prerequisites", [])
	if typeof(prereqs) == TYPE_ARRAY:
		var list: Array = prereqs
		for item in list:
			var prereq_id := str(item)
			requires.append(prereq_id)
			if _rank_of(prereq_id) <= 0:
				requires_met = false
	elif typeof(prereqs) == TYPE_DICTIONARY:
		var dict: Dictionary = prereqs
		for key in dict.keys():
			var prereq_id := str(key)
			requires.append(prereq_id)
			if _rank_of(prereq_id) < maxi(_as_int(dict[key], 1), 1):
				requires_met = false
	var bonuses_copy: Dictionary = {}
	var raw_bonuses: Variant = node.get("bonuses", {})
	if typeof(raw_bonuses) == TYPE_DICTIONARY:
		var bonuses_table: Dictionary = raw_bonuses
		bonuses_copy = bonuses_table.duplicate(true)
	return {
		"id": id,
		"title": str(node.get("title", id)),
		"desc": str(node.get("desc", "")),
		"branch": str(node.get("branch", "")),
		"required_level": _as_int(node.get("required_level", 1), 1),
		"rank": rank,
		"max_rank": max_rank,
		"cost": cost,
		"can_buy": can_buy(id),
		"requires": requires,
		"requires_met": requires_met,
		"bonuses": bonuses_copy
	}


# --- Сохранение -----------------------------------------------------------

func serialize() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"level": clampi(level, 1, MAX_LEVEL),
		"xp": _sanitize_xp(xp),
		"points": clampi(points, 0, INT_CAP),
		"spent_points": clampi(spent_points, 0, INT_CAP),
		"ranks": ranks.duplicate(true),
		"respec_count": clampi(respec_count, 0, INT_CAP)
	}


func restore(save: Dictionary) -> void:
	reset()
	if save.is_empty():
		return

	level = clampi(_as_int(save.get("level", 1), 1), 1, MAX_LEVEL)
	points = clampi(_as_int(save.get("points", 0), 0), 0, INT_CAP)
	respec_count = clampi(_as_int(save.get("respec_count", 0), 0), 0, INT_CAP)

	var raw_ranks: Variant = save.get("ranks", {})
	if typeof(raw_ranks) == TYPE_DICTIONARY:
		var table: Dictionary = raw_ranks
		for key in table.keys():
			var id := str(key)
			if not _nodes.has(id):
				continue
			var node: Dictionary = _nodes[id]
			var rank := clampi(_as_int(table[key], 0), 0, _max_rank_of(node))
			if rank > 0:
				ranks[id] = rank

	spent_points = clampi(_as_int(save.get("spent_points", 0), 0), 0, INT_CAP)
	if spent_points > points:
		spent_points = points

	if level >= MAX_LEVEL:
		level = MAX_LEVEL
		xp = 0.0
	else:
		xp = _sanitize_xp(_as_float(save.get("xp", 0.0)))
		var need := xp_for_level(level)
		if need > 0.0:
			xp = clampf(xp, 0.0, maxf(need - 0.000001, 0.0))
		else:
			xp = 0.0


func reset() -> void:
	level = 1
	xp = 0.0
	points = 0
	spent_points = 0
	ranks.clear()
	respec_count = 0


# --- Внутреннее: конфиг и загрузка ---------------------------------------

func _read_config(path: String) -> void:
	if path.is_empty():
		return
	var parsed: Variant = _read_json(path)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var root: Dictionary = parsed
	var source: Variant = root.get("rpg", root.get("config", root))
	if typeof(source) != TYPE_DICTIONARY:
		return
	var table: Dictionary = source
	for key in table.keys():
		config[str(key)] = table[key]
	if _as_int(config.get("points_per_level", 1), 1) < 0:
		config["points_per_level"] = 0
	if _as_int(config.get("points_every", 0), 0) < 0:
		config["points_every"] = 0


func _read_tree(path: String) -> bool:
	var parsed: Variant = _read_json(path)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var root: Dictionary = parsed

	var raw_branches: Variant = root.get("branches", [])
	var branch_defs: Array = []
	if typeof(raw_branches) == TYPE_ARRAY:
		var list: Array = raw_branches
		for item in list:
			if typeof(item) == TYPE_DICTIONARY:
				branch_defs.append(item)
	elif typeof(raw_branches) == TYPE_DICTIONARY:
		var table: Dictionary = raw_branches
		for key in table.keys():
			var item: Variant = table[key]
			if typeof(item) != TYPE_DICTIONARY:
				continue
			var branch: Dictionary = (item as Dictionary).duplicate(true)
			if not branch.has("id"):
				branch["id"] = str(key)
			branch_defs.append(branch)

	for raw_branch in branch_defs:
		var branch_raw: Dictionary = raw_branch
		var branch_id := str(branch_raw.get("id", branch_raw.get("branch_id", ""))).strip_edges()
		if branch_id.is_empty():
			continue
		if _branches.has(branch_id):
			continue
		var branch: Dictionary = branch_raw.duplicate(true)
		branch["id"] = branch_id
		branch["title"] = str(branch_raw.get("title", branch_raw.get("name", branch_id)))
		branch["desc"] = str(branch_raw.get("desc", branch_raw.get("description", "")))
		var node_ids: Array = []
		var inner: Variant = branch_raw.get("nodes", [])
		if typeof(inner) == TYPE_ARRAY:
			var inner_list: Array = inner
			for raw_node in inner_list:
				var node: Dictionary = _make_node(raw_node, branch_id)
				if node.is_empty():
					continue
				var node_id := str(node["id"])
				if _nodes.has(node_id):
					continue
				_nodes[node_id] = node
				_order.append(node_id)
				node_ids.append(node_id)
				_attach_branch(node_id, branch_id)
		elif typeof(inner) == TYPE_DICTIONARY:
			var inner_table: Dictionary = inner
			for key in inner_table.keys():
				var raw_node: Variant = inner_table[key]
				if typeof(raw_node) != TYPE_DICTIONARY:
					continue
				var node_dict: Dictionary = (raw_node as Dictionary).duplicate(true)
				if not node_dict.has("id"):
					node_dict["id"] = str(key)
				var node: Dictionary = _make_node(node_dict, branch_id)
				if node.is_empty():
					continue
				var node_id := str(node["id"])
				if _nodes.has(node_id):
					continue
				_nodes[node_id] = node
				_order.append(node_id)
				node_ids.append(node_id)
				_attach_branch(node_id, branch_id)
		branch["node_ids"] = node_ids
		_branches[branch_id] = branch
		_branch_order.append(branch_id)

	var raw_nodes: Variant = root.get("nodes", [])
	if typeof(raw_nodes) == TYPE_ARRAY:
		var list: Array = raw_nodes
		for raw_node in list:
			var node: Dictionary = _make_node(raw_node, "")
			if node.is_empty():
				continue
			var node_id := str(node["id"])
			if _nodes.has(node_id):
				continue
			_nodes[node_id] = node
			_order.append(node_id)
			_attach_branch(node_id, str(node.get("branch", "")))
	elif typeof(raw_nodes) == TYPE_DICTIONARY:
		var table: Dictionary = raw_nodes
		for key in table.keys():
			var raw_node: Variant = table[key]
			if typeof(raw_node) != TYPE_DICTIONARY:
				continue
			var node_dict: Dictionary = (raw_node as Dictionary).duplicate(true)
			if not node_dict.has("id"):
				node_dict["id"] = str(key)
			var node: Dictionary = _make_node(node_dict, "")
			if node.is_empty():
				continue
			var node_id := str(node["id"])
			if _nodes.has(node_id):
				continue
			_nodes[node_id] = node
			_order.append(node_id)
			_attach_branch(node_id, str(node.get("branch", "")))

	return not _nodes.is_empty()


func _make_node(raw: Variant, branch_id: String) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var source: Dictionary = raw
	var id := str(source.get("id", source.get("node_id", ""))).strip_edges()
	if id.is_empty():
		return {}
	var node: Dictionary = source.duplicate(true)
	var branch := branch_id
	if branch.is_empty():
		branch = str(source.get("branch", source.get("branch_id", "")))
	node["id"] = id
	node["branch"] = branch
	node["title"] = str(source.get("title", source.get("name", id)))
	node["desc"] = str(source.get("desc", source.get("description", "")))
	node["required_level"] = clampi(_as_int(source.get("required_level", source.get("level", 1)), 1), 1, MAX_LEVEL)
	var max_rank := _as_int(source.get("max_rank", source.get("max_level", 1)), 1)
	if max_rank < 1:
		max_rank = 1
	if max_rank > MAX_RANK_CAP:
		max_rank = MAX_RANK_CAP
	node["max_rank"] = max_rank
	node["prerequisites"] = _normalize_ids(source.get("prerequisites", source.get("prereqs", source.get("requires", []))))
	node["bonuses"] = _normalize_bonuses(source.get("bonuses", source.get("bonus", {})))
	if not node.has("cost"):
		node["cost"] = 1
	return node


func _build_data() -> void:
	var branch_list: Array = []
	for branch_id in _branch_order:
		var branch: Dictionary = _branches[branch_id]
		var copy := branch.duplicate(true)
		copy["node_ids"] = _nodes_of_branch(str(branch_id)).duplicate()
		branch_list.append(copy)
	data = {
		"branches": branch_list,
		"nodes": _nodes.duplicate(true),
		"order": _order.duplicate(true),
		"branch_count": branch_list.size(),
		"node_count": _order.size()
	}


func _empty_data() -> Dictionary:
	return {
		"branches": [],
		"nodes": {},
		"order": [],
		"branch_count": 0,
		"node_count": 0
	}


func _read_json(path: String) -> Variant:
	if path.is_empty():
		return null
	if not FileAccess.file_exists(path):
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var text := file.get_as_text()
	file.close()
	if text.strip_edges().is_empty():
		return null
	return JSON.parse_string(text)


func _prune_ranks() -> void:
	var valid: Dictionary = {}
	for key in ranks.keys():
		var id := str(key)
		if not _nodes.has(id):
			continue
		var node: Dictionary = _nodes[id]
		var rank := clampi(_as_int(ranks[key], 0), 0, _max_rank_of(node))
		if rank > 0:
			valid[id] = rank
	ranks = valid
	spent_points = clampi(spent_points, 0, INT_CAP)
	points = clampi(points, 0, INT_CAP)
	if spent_points > points:
		spent_points = points


# --- Внутреннее: ветки ----------------------------------------------------

func _attach_branch(node_id: String, branch_id: String) -> void:
	if branch_id.is_empty():
		return
	if not _branch_map.has(branch_id):
		_branch_map[branch_id] = []
	var list: Array = _branch_map[branch_id]
	if not list.has(node_id):
		list.append(node_id)


func _nodes_of_branch(branch_id: String) -> Array:
	if branch_id.is_empty():
		return []
	if _branch_map.has(branch_id):
		return _branch_map[branch_id]
	var result: Array = []
	for node_id in _order:
		var node: Dictionary = _nodes.get(str(node_id), {})
		if str(node.get("branch", "")) == branch_id:
			result.append(str(node_id))
	_branch_map[branch_id] = result
	return result


func _branch_exists(branch_id: String) -> bool:
	if _branches.has(branch_id):
		return true
	return not _nodes_of_branch(branch_id).is_empty()


# --- Внутреннее: утилиты --------------------------------------------------

func _clamp_level() -> void:
	if level < 1:
		level = 1
	elif level > MAX_LEVEL:
		level = MAX_LEVEL


func _sanitize_xp(value: float) -> float:
	if not is_finite(value) or value <= 0.0:
		return 0.0
	return clampf(value, 0.0, FLOAT_CAP)


func _points_for_level(for_level: int) -> int:
	var per := maxi(_as_int(config.get("points_per_level", 1), 1), 0)
	var every := maxi(_as_int(config.get("points_every", 0), 0), 0)
	if every > 0 and for_level > 1 and (for_level - 1) % every == 0:
		per += maxi(_as_int(config.get("points_per_milestone", 1), 1), 0)
	return clampi(per, 0, INT_CAP)


func _rank_of(node_id: String) -> int:
	if node_id.is_empty() or not ranks.has(node_id):
		return 0
	return clampi(_as_int(ranks[node_id], 0), 0, INT_CAP)


func _max_rank_of(node: Dictionary) -> int:
	var value := _as_int(node.get("max_rank", 1), 1)
	if value < 1:
		value = 1
	if value > MAX_RANK_CAP:
		value = MAX_RANK_CAP
	return value


func _cost_of(node: Dictionary, rank: int) -> int:
	var raw: Variant = node.get("cost", 1)
	var safe_rank := maxi(rank, 0)
	var total := 0
	if typeof(raw) == TYPE_ARRAY:
		var list: Array = raw
		if list.is_empty():
			total = 0
		else:
			var index := clampi(safe_rank, 0, list.size() - 1)
			total = maxi(_as_int(list[index], 0), 0)
	elif typeof(raw) == TYPE_DICTIONARY:
		var table: Dictionary = raw
		var base := maxi(_as_int(table.get("base", table.get("cost", 1)), 1), 0)
		var step := maxi(_as_int(table.get("step", table.get("per_rank", 0)), 0), 0)
		var mult := _as_float(table.get("multiplier", table.get("mult", 1.0)))
		if mult <= 0.0:
			mult = 1.0
		var value := float(base) * pow(mult, float(safe_rank)) + float(step) * float(safe_rank)
		total = int(clampf(roundf(value), 0.0, float(INT_CAP)))
	else:
		total = maxi(_as_int(raw, 1), 0)
		var extra := maxi(_as_int(node.get("cost_step", node.get("cost_per_rank", 0)), 0), 0)
		total += extra * safe_rank
	return clampi(total, 0, INT_CAP)


func _normalize_ids(raw: Variant) -> Array:
	var result: Array = []
	if typeof(raw) == TYPE_ARRAY:
		var list: Array = raw
		for item in list:
			if typeof(item) == TYPE_DICTIONARY:
				var entry: Dictionary = item
				var nested := str(entry.get("id", "")).strip_edges()
				if not nested.is_empty():
					result.append(nested)
				continue
			var value := str(item).strip_edges()
			if not value.is_empty() and not result.has(value):
				result.append(value)
	elif typeof(raw) == TYPE_DICTIONARY:
		var table: Dictionary = raw
		for key in table.keys():
			var value := str(key).strip_edges()
			if not value.is_empty() and not result.has(value):
				result.append(value)
	elif typeof(raw) == TYPE_STRING:
		var text := str(raw)
		for part in text.split(","):
			var value := part.strip_edges()
			if not value.is_empty() and not result.has(value):
				result.append(value)
	return result


func _normalize_bonuses(raw: Variant) -> Dictionary:
	var result: Dictionary = {}
	if typeof(raw) != TYPE_DICTIONARY:
		return result
	var table: Dictionary = raw
	for key in table.keys():
		var value := _as_float(table[key])
		if is_zero_approx(value):
			continue
		result[str(key)] = value
	return result


func _as_int(value: Variant, fallback: int) -> int:
	var kind := typeof(value)
	if kind == TYPE_INT:
		return int(value)
	if kind == TYPE_FLOAT:
		var number := float(value)
		if not is_finite(number):
			return fallback
		return int(roundf(clampf(number, -float(INT_CAP), float(INT_CAP))))
	if kind == TYPE_BOOL:
		return 1 if bool(value) else 0
	if kind == TYPE_STRING:
		var text := str(value).strip_edges()
		if text.is_empty():
			return fallback
		var parsed := text.to_float()
		if not is_finite(parsed):
			return fallback
		return int(roundf(clampf(parsed, -float(INT_CAP), float(INT_CAP))))
	return fallback


func _as_float(value: Variant) -> float:
	var kind := typeof(value)
	if kind == TYPE_FLOAT:
		var number := float(value)
		if not is_finite(number):
			return 0.0
		return number
	if kind == TYPE_INT:
		return float(value)
	if kind == TYPE_BOOL:
		return 1.0 if bool(value) else 0.0
	if kind == TYPE_STRING:
		var text := str(value).strip_edges()
		if text.is_empty():
			return 0.0
		var parsed := text.to_float()
		if not is_finite(parsed):
			return 0.0
		return parsed
	return 0.0
