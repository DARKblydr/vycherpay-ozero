extends Node

const SAVE_PATH := "user://lake_save.cfg"
const SECTION_META := "progress"
const SECTION_ZONES := "zones"
const SECTION_UPGRADES := "upgrades"
const SECTION_TREASURES := "treasures"
const SECTION_MECHANICS := "mechanics"
const SAVE_VERSION := 1


func load_progress() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return {
			"version": SAVE_VERSION,
			"balance_version": 0,
			"current_zone": "",
			"total_drained": 0.0,
			"taps": 0,
			"coins": 0,
			"coin_carry": 0.0,
			"city_progress": 0.0,
			"city_orders": 0,
			"city_target": 600.0,
			"level_index": 0,
			"level_completed": false,
			"level_bonus": 0,
			"zones": {},
			"upgrades": {},
			"treasures": {},
			"mechanics": {}
		}

	var zones: Dictionary = {}
	if cfg.has_section(SECTION_ZONES):
		for zone_id in cfg.get_section_keys(SECTION_ZONES):
			zones[zone_id] = float(cfg.get_value(SECTION_ZONES, zone_id, 0.0))

	var upgrades: Dictionary = {}
	if cfg.has_section(SECTION_UPGRADES):
		for upgrade_id in cfg.get_section_keys(SECTION_UPGRADES):
			upgrades[upgrade_id] = int(cfg.get_value(SECTION_UPGRADES, upgrade_id, 0))

	var treasures: Dictionary = {}
	if cfg.has_section(SECTION_TREASURES):
		for treasure_id in cfg.get_section_keys(SECTION_TREASURES):
			treasures[treasure_id] = bool(cfg.get_value(SECTION_TREASURES, treasure_id, false))

	var mechanics: Dictionary = {}
	if cfg.has_section(SECTION_MECHANICS):
		for key in cfg.get_section_keys(SECTION_MECHANICS):
			mechanics[key] = cfg.get_value(SECTION_MECHANICS, key, null)

	return {
		"version": int(cfg.get_value(SECTION_META, "version", SAVE_VERSION)),
		"balance_version": int(cfg.get_value(SECTION_META, "balance_version", 0)),
		"current_zone": str(cfg.get_value(SECTION_META, "current_zone", "")),
		"total_drained": float(cfg.get_value(SECTION_META, "total_drained", 0.0)),
		"taps": int(cfg.get_value(SECTION_META, "taps", 0)),
		"coins": int(cfg.get_value(SECTION_META, "coins", 0)),
		"coin_carry": float(cfg.get_value(SECTION_META, "coin_carry", 0.0)),
		"city_progress": float(cfg.get_value(SECTION_META, "city_progress", 0.0)),
		"city_orders": int(cfg.get_value(SECTION_META, "city_orders", 0)),
		"city_target": float(cfg.get_value(SECTION_META, "city_target", 600.0)),
		"level_index": int(cfg.get_value(SECTION_META, "level_index", 0)),
		"level_completed": bool(cfg.get_value(SECTION_META, "level_completed", false)),
		"level_bonus": maxi(0, int(cfg.get_value(SECTION_META, "level_bonus", 0))),
		"zones": zones,
		"upgrades": upgrades,
		"treasures": treasures,
		"mechanics": mechanics
	}


func save_progress(data: Dictionary) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)

	cfg.set_value(SECTION_META, "version", SAVE_VERSION)
	cfg.set_value(SECTION_META, "balance_version", int(data.get("balance_version", 0)))
	cfg.set_value(SECTION_META, "current_zone", str(data.get("current_zone", "")))
	cfg.set_value(SECTION_META, "total_drained", float(data.get("total_drained", 0.0)))
	cfg.set_value(SECTION_META, "taps", int(data.get("taps", 0)))
	cfg.set_value(SECTION_META, "coins", int(data.get("coins", 0)))
	cfg.set_value(SECTION_META, "coin_carry", float(data.get("coin_carry", 0.0)))
	cfg.set_value(SECTION_META, "city_progress", float(data.get("city_progress", 0.0)))
	cfg.set_value(SECTION_META, "city_orders", int(data.get("city_orders", 0)))
	cfg.set_value(SECTION_META, "city_target", float(data.get("city_target", 600.0)))
	cfg.set_value(SECTION_META, "level_index", int(data.get("level_index", 0)))
	cfg.set_value(SECTION_META, "level_completed", bool(data.get("level_completed", false)))
	cfg.set_value(SECTION_META, "level_bonus", maxi(0, int(data.get("level_bonus", 0))))

	var zones: Dictionary = data.get("zones", {})
	for zone_id in zones.keys():
		cfg.set_value(SECTION_ZONES, str(zone_id), float(zones[zone_id]))

	var upgrades: Dictionary = data.get("upgrades", {})
	for upgrade_id in upgrades.keys():
		cfg.set_value(SECTION_UPGRADES, str(upgrade_id), int(upgrades[upgrade_id]))

	var treasures: Dictionary = data.get("treasures", {})
	for treasure_id in treasures.keys():
		cfg.set_value(SECTION_TREASURES, str(treasure_id), bool(treasures[treasure_id]))

	var mechanics: Dictionary = data.get("mechanics", {})
	for key in mechanics.keys():
		cfg.set_value(SECTION_MECHANICS, str(key), mechanics[key])

	var error := cfg.save(SAVE_PATH)
	if error != OK:
		push_error("Не удалось сохранить прогресс: %s" % error_string(error))


func clear_progress() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var dir := DirAccess.open(SAVE_PATH.get_base_dir())
	var error := ERR_CANT_OPEN
	if dir != null:
		error = dir.remove(SAVE_PATH.get_file())
	else:
		error = DirAccess.remove_absolute(SAVE_PATH)
	if error != OK and FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	if FileAccess.file_exists(SAVE_PATH):
		push_error("Не удалось удалить сохранение: %s" % SAVE_PATH)
