extends SceneTree

func _init() -> void:
	var rpg := RpgSystem.new()
	if not rpg.load_data():
		push_error("RPG QA: data load failed")
		quit(1)
		return
	rpg.restore({})
	var empty_manual := rpg.bonus("manual")
	rpg.add_xp(1.0e30)
	if rpg.level != RpgSystem.MAX_LEVEL:
		push_error("RPG QA: max level not reached: %d" % rpg.level)
		quit(1)
		return
	if rpg.xp != 0.0:
		push_error("RPG QA: xp not cleared at max")
		quit(1)
		return
	var first_id := ""
	var first_nodes: Array = rpg.branch_nodes("dredge")
	if not first_nodes.is_empty():
		first_id = str(first_nodes[0].get("id", ""))
	print("RPG QA state: level=%d points=%d spent=%d available=%d first=%s" % [rpg.level, rpg.points, rpg.spent_points, rpg.available_points(), first_id])
	if first_id.is_empty() or not rpg.buy(first_id):
		push_error("RPG QA: first node unavailable")
		quit(1)
		return
	if rpg.bonus("manual") <= empty_manual:
		push_error("RPG QA: node did not change bonus")
		quit(1)
		return
	var saved := rpg.serialize()
	var copy := RpgSystem.new()
	if not copy.load_data():
		push_error("RPG QA: copy load failed")
		quit(1)
		return
	copy.restore(saved)
	if copy.level != rpg.level or copy.bonus("manual") <= empty_manual:
		push_error("RPG QA: save/restore mismatch")
		quit(1)
		return
	if not copy.respec() or copy.bonus("manual") != 0.0:
		push_error("RPG QA: respec did not clear bonus")
		quit(1)
		return
	print("RPG QA OK: max_level=%d empty_manual=%.3f" % [rpg.level, empty_manual])
	quit(0)
