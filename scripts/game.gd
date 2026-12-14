extends Node3D

const BALANCE_PATH := "res://data/balance.json"
const SAVE_DEBOUNCE := 1.0
const SCOOP_REACH := 30.0
const LITERS_PER_COIN := 100.0
const EMPTY_BONUS_COINS := 50
const TREASURE_COUNT := 6
const AUTOMATION_STEPS := [
	{"level": 1, "id": "bucket"},
	{"level": 2, "id": "chute"},
	{"level": 3, "id": "water_wheel"},
	{"level": 5, "id": "pump"},
	{"level": 8, "id": "pump_complex"}
]
const AUTOMATION_BONUS_FROM := 8
const AUTOMATION_BONUS_RATE := 0.08

var balance: Dictionary = {}
var zone: Dictionary = {
	"id": "shallows",
	"title": "Отмель",
	"capacity_liters": 12000.0,
	"surface_y": 0.0,
	"floor_y": -6.0
}
var capacity := 12000.0
var liters_remaining := 12000.0
var total_drained := 0.0
var taps := 0
var scoop_cooldown := 0.18
var cooldown_left := 0.0
var save_delay := 0.0
var drained_announced := false
var zone_liters: Dictionary = {}
var levels: Array = []
var level_index := 0
var level_config: Dictionary = {}
var level_completed := false
var coins := 0
var coin_carry := 0.0
var upgrade_levels: Dictionary = {}
var shop_open := false
var pause_open := false
var started := false
var shop_near := false
var pipe_near := false
var bucket_liters := 0.0
var city_order_target := 600.0
var city_order_progress := 0.0
var city_orders_done := 0
var ui_tick := 0.0
var treasure_nodes: Array = []
var collected_treasures: Dictionary = {}
var treasure_total := TREASURE_COUNT
var level_complete_bonus := 0
var automation_display: AutomationDisplay
var _automation_steps_cache: Array = []
var combo_system: ComboSystem
var milestone_system: MilestoneSystem
var achievement_system: AchievementSystem
var daily_challenge: DailyChallenge
var ability_system: AbilitySystem
var contract_system: ContractSystem
var rpg_system: RpgSystem
var rpg_panel: RpgPanel
var rpg_open := false
var mechanics_hud: MechanicsHud
var scoop_fx: ScoopFx
var crit_chance := 0.05
var crit_mult := 3.0
var scoop_count := 0
var crit_count := 0
var _buffered_scoop := false
var _buffer_left := 0.0
var _buffered_point := Vector3.ZERO
var pending_offline_coins := 0
var pending_offline_seconds := 0.0
var _daily_refresh_timer := 0.0
var _achievements_checked := false

@onready var lake: Lake = $Lake
@onready var player: Player = $Player
@onready var shop_building: ShopBuilding = $ShopBuilding
@onready var water_pipe: WaterPipe = $WaterPipe
@onready var city_pipeline: CityPipeline = $CityPipeline
@onready var events: LakeEventSystem = $EventSystem
@onready var sun: DirectionalLight3D = $Sun

var ui: LakeUI


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_balance()
	_load_levels()
	_configure_world()
	_build_ground()
	_build_trees()
	combo_system = ComboSystem.new()
	milestone_system = MilestoneSystem.new()
	achievement_system = AchievementSystem.new()
	daily_challenge = DailyChallenge.new()
	ability_system = AbilitySystem.new()
	contract_system = ContractSystem.new()
	rpg_system = RpgSystem.new()
	rpg_system.load_data()
	ui = LakeUI.new()
	add_child(ui)
	mechanics_hud = MechanicsHud.new()
	add_child(mechanics_hud)
	rpg_panel = RpgPanel.new()
	var rpg_layer := CanvasLayer.new()
	rpg_layer.name = "RpgLayer"
	rpg_layer.layer = 50
	add_child(rpg_layer)
	rpg_layer.add_child(rpg_panel)
	rpg_panel.buy_requested.connect(_on_rpg_buy)
	rpg_panel.respec_requested.connect(_on_rpg_respec)
	rpg_panel.close_requested.connect(_close_rpg)
	ui.reset_requested.connect(_reset_progress)
	ui.buy_requested.connect(_buy_upgrade)
	ui.shop_open_requested.connect(_open_shop)
	ui.shop_close_requested.connect(_close_shop)
	ui.next_level_requested.connect(_next_level)
	ui.pause_requested.connect(_pause_game)
	ui.resume_requested.connect(_resume_game)
	ui.quit_requested.connect(_quit_game)
	ui.start_requested.connect(_start_game)
	shop_building.near_changed.connect(_on_shop_near)
	water_pipe.near_changed.connect(_on_pipe_near)
	events.event_started.connect(_on_event_started)
	_load_progress()
	automation_display = AutomationDisplay.new()
	add_child(automation_display)
	scoop_fx = ScoopFx.new()
	add_child(scoop_fx)
	_build_treasures()
	_refresh()
	_show_start_menu()


func _show_start_menu() -> void:
	started = false
	ui.show_start_menu(level_index > 0 or total_drained > 0.0)
	player.set_physics_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true


func _start_game() -> void:
	if started:
		return
	started = true
	cooldown_left = maxf(cooldown_left, 0.25)
	get_tree().paused = false
	ui.hide_start_menu()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.set_physics_process(true)
	if pending_offline_coins > 0:
		ui.show_toast("Дежурная смена: +%d монет за %s" % [pending_offline_coins, OfflineReward.format_duration(pending_offline_seconds)])
		pending_offline_coins = 0
	if level_completed:
		_restore_level_complete_screen()
		return
	if total_drained <= 0.0 and taps == 0:
		ui.show_toast("ЛКМ — черпать воду. E у трубы — слить воду в город.")


func _restore_level_complete_screen() -> void:
	var title := str(level_config.get("title", "Озеро"))
	ui.show_level_complete(title, level_complete_bonus, level_index >= levels.size() - 1)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.set_physics_process(false)


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	cooldown_left = maxf(0.0, cooldown_left - delta)
	if _buffer_left > 0.0:
		_buffer_left = maxf(0.0, _buffer_left - delta)
		if _buffer_left <= 0.0:
			_buffered_scoop = false
	if _buffered_scoop and cooldown_left <= 0.0 and not shop_open:
		_buffered_scoop = false
		_scoop(_buffered_point)
	combo_system.tick(delta)
	ability_system.tick(delta)
	_daily_refresh_timer += delta
	if _daily_refresh_timer >= 30.0:
		_daily_refresh_timer = 0.0
		daily_challenge.refresh_for_today(level_index)
	_update_mechanics_hud()
	if not shop_open:
		_tick_water(delta)
	if save_delay > 0.0:
		save_delay -= delta
		if save_delay <= 0.0:
			_save_progress()


func _unhandled_input(event: InputEvent) -> void:
	if not started:
		if event is InputEventKey and event.pressed and (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_SPACE):
			_start_game()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_R:
		if rpg_open:
			_close_rpg()
		elif not shop_open and not pause_open and not level_completed:
			_open_rpg()
		get_viewport().set_input_as_handled()
		return
	if rpg_open:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			_close_rpg()
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if shop_open:
			_close_shop()
		elif pause_open:
			_resume_game()
		elif not level_completed:
			_pause_game()
		get_viewport().set_input_as_handled()
		return

	if event is InputEventKey and event.pressed and event.keycode == KEY_P:
		if not shop_open and not level_completed:
			if pause_open:
				_resume_game()
			else:
				_pause_game()
		get_viewport().set_input_as_handled()
		return

	if pause_open:
		return

	if event is InputEventKey and event.pressed and event.keycode == KEY_E and not shop_open:
		if shop_near:
			_open_shop()
			get_viewport().set_input_as_handled()
			return
		if pipe_near:
			_pour_into_pipe()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and event.keycode == KEY_F and not shop_open:
		_activate_ability()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_B:
		_toggle_shop()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if shop_open:
			return
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		var center := get_viewport().get_visible_rect().size * 0.5
		_handle_tap(center)


func _handle_tap(screen_pos: Vector2) -> void:
	if _try_collect_treasure(screen_pos):
		return
	var point: Variant = _water_point(screen_pos)
	if typeof(point) != TYPE_VECTOR3:
		return
	var target: Vector3 = point
	if cooldown_left > 0.0:
		if liters_remaining > 0.0 and bucket_liters < _scoop_liters() - 0.001:
			_buffered_scoop = true
			_buffered_point = target
			_buffer_left = 0.22
		return
	_scoop(target)


func _build_treasures() -> void:
	for record in treasure_nodes:
		var old_node: Variant = record.get("node")
		if old_node is Node and is_instance_valid(old_node):
			old_node.queue_free()
	treasure_nodes.clear()
	treasure_total = TREASURE_COUNT
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 * (level_index + 1) + 13
	var thresholds := [0.80, 0.65, 0.50, 0.34, 0.18, 0.04]
	for index in range(TREASURE_COUNT):
		var treasure_id := "%d_%d" % [level_index, index]
		if collected_treasures.has(treasure_id):
			continue
		var angle := TAU * (float(index) + 0.5) / float(TREASURE_COUNT) + rng.randf_range(-0.28, 0.28)
		var radius := LakeShape.rim_radius(angle) * rng.randf_range(0.28, 0.62)
		var world_position := Vector3(cos(angle) * radius, LakeShape.FLOOR_Y + 0.38, sin(angle) * radius)
		var tier_data := _treasure_tier(index)
		var root := Node3D.new()
		root.name = "Treasure_%s" % treasure_id
		root.position = world_position
		root.rotation.y = rng.randf_range(-0.6, 0.6)
		root.visible = false
		_build_treasure_mesh(root, str(tier_data["tier"]))
		add_child(root)
		treasure_nodes.append({
			"id": treasure_id,
			"node": root,
			"center": world_position + Vector3(0.0, 0.8, 0.0),
			"threshold": float(thresholds[index]),
			"reward": int(tier_data["reward"]),
			"tier_title": str(tier_data["title"])
		})
	if ui != null:
		ui.set_treasures(_collected_for_level(), treasure_total)


func _treasure_tier(index: int) -> Dictionary:
	var multiplier := maxf(1.0, float(zone.get("treasure_coin_mult", 1.0))) * (1.0 + rpg_system.bonus("treasure"))
	if index >= TREASURE_COUNT - 1:
		return {"tier": "legendary", "title": "Легендарная находка", "reward": int(round(90.0 * multiplier))}
	if index >= 3:
		return {"tier": "rare", "title": "Редкая находка", "reward": int(round(35.0 * multiplier))}
	return {"tier": "common", "title": "Обычная находка", "reward": int(round(10.0 * multiplier))}


func _build_treasure_mesh(root: Node3D, tier: String) -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.26, 0.16, 0.09)
	wood.roughness = 0.82
	var metal := StandardMaterial3D.new()
	if tier == "legendary":
		metal.albedo_color = Color(1.0, 0.72, 0.22)
		metal.metallic = 0.85
		metal.roughness = 0.18
	elif tier == "rare":
		metal.albedo_color = Color(0.55, 0.82, 0.95)
		metal.metallic = 0.75
		metal.roughness = 0.25
	else:
		metal.albedo_color = Color(0.72, 0.62, 0.42)
		metal.metallic = 0.55
		metal.roughness = 0.35

	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(1.1, 0.55, 0.72)
	var body := MeshInstance3D.new()
	body.mesh = body_mesh
	body.material_override = wood
	body.position = Vector3(0.0, 0.32, 0.0)
	root.add_child(body)

	var lid_mesh := BoxMesh.new()
	lid_mesh.size = Vector3(1.18, 0.22, 0.78)
	var lid := MeshInstance3D.new()
	lid.mesh = lid_mesh
	lid.material_override = metal
	lid.position = Vector3(0.0, 0.71, 0.0)
	lid.rotation.x = deg_to_rad(-8.0)
	root.add_child(lid)

	var lock_mesh := BoxMesh.new()
	lock_mesh.size = Vector3(0.22, 0.28, 0.08)
	var lock := MeshInstance3D.new()
	lock.mesh = lock_mesh
	lock.material_override = metal
	lock.position = Vector3(0.0, 0.46, 0.38)
	root.add_child(lock)


func _update_treasure_visibility(fill: float) -> void:
	for record in treasure_nodes:
		var node := record.get("node") as Node3D
		if node != null and is_instance_valid(node):
			node.visible = fill <= float(record.get("threshold", 0.0))


func _collected_for_level() -> int:
	var prefix := "%d_" % level_index
	var count := 0
	for key in collected_treasures.keys():
		if str(key).begins_with(prefix):
			count += 1
	return count


func _try_collect_treasure(screen_pos: Vector2) -> bool:
	var cam := player.camera
	if cam == null:
		return false
	var origin := cam.project_ray_origin(screen_pos)
	var direction := cam.project_ray_normal(screen_pos)
	var best: Dictionary = {}
	var best_along := INF
	for record in treasure_nodes:
		var node := record.get("node") as Node3D
		if node == null or not is_instance_valid(node) or not node.visible:
			continue
		var center: Vector3 = record.get("center", node.global_position)
		var to_center := center - origin
		var along := to_center.dot(direction)
		if along <= 0.0 or along > 45.0:
			continue
		var closest := origin + direction * along
		if closest.distance_to(center) > 1.5:
			continue
		if along < best_along:
			best_along = along
			best = record
	if best.is_empty():
		return false
	_collect_treasure(best)
	return true


func _collect_treasure(record: Dictionary, announce := true) -> void:
	var treasure_id := str(record.get("id", ""))
	if treasure_id.is_empty() or collected_treasures.has(treasure_id):
		return
	collected_treasures[treasure_id] = true
	var reward := int(record.get("reward", 0))
	coins += reward
	var node: Variant = record.get("node")
	if node is Node and is_instance_valid(node):
		node.queue_free()
	treasure_nodes.erase(record)
	AudioManager.play_sfx("coin", 1.05, -4.0)
	if ui != null:
		if announce:
			ui.show_coin_popup(reward)
			ui.show_toast("Находка: %s · +%d монет" % [str(record.get("tier_title", "Сокровище")), reward])
		ui.set_treasures(_collected_for_level(), treasure_total)
	_save_progress()


func _water_point(screen_pos: Vector2) -> Variant:
	var cam := player.camera
	var origin := cam.project_ray_origin(screen_pos)
	var direction := cam.project_ray_normal(screen_pos)
	var plane := Plane(Vector3.UP, lake.water_level)
	var hit: Variant = plane.intersects_ray(origin, direction)
	if hit == null:
		return null
	var point: Vector3 = hit
	if origin.distance_to(point) > SCOOP_REACH:
		return null
	if not lake.contains_water_point(point):
		return null
	return point


func _scoop(point: Vector3) -> void:
	if liters_remaining <= 0.0:
		cooldown_left = scoop_cooldown
		ui.show_toast("Озеро уже осушено")
		return

	if bucket_liters >= _scoop_liters() - 0.001:
		cooldown_left = scoop_cooldown
		ui.show_toast("Ведро полно — отнесите воду к трубе")
		return

	var combo := combo_system.register_scoop(Time.get_ticks_msec() / 1000.0)
	var combo_mult := float(combo.get("multiplier", 1.0))
	var golden := bool(combo.get("golden", false))
	var critical := randf() < crit_chance
	ability_system.add_scoop_charge(golden)
	var amount_factor := combo_mult * ability_system.manual_multiplier()
	if critical:
		amount_factor *= crit_mult
	bucket_liters = _scoop_liters() * amount_factor
	scoop_count += 1
	if critical:
		crit_count += 1
	taps += 1
	cooldown_left = scoop_cooldown
	if golden:
		ui.show_toast("Золотой ковш! Серия %d, множитель ×%.2f" % [int(combo.get("streak", 0)), combo_mult])
		AudioManager.play_sfx("coin", 1.15, -4.0)
	_check_achievements()
	_check_contracts()

	if scoop_fx != null:
		scoop_fx.play(point, bucket_liters, critical, golden)
	lake.scoop_at(point)
	AudioManager.play_sfx("scoop", 1.28 if critical else 1.0, -3.0)
	player.add_shake(0.09 if critical else 0.05, 0.24 if critical else 0.12)
	_refresh()
	ui.pulse_bucket()


func _pour_into_pipe() -> void:
	if bucket_liters <= 0.0:
		ui.show_toast("Ведро пустое — наберите воду")
		return
	var amount := bucket_liters
	bucket_liters = 0.0
	_add_drained(amount, true)
	water_pipe.play_intake()
	city_pipeline.play_flow()
	AudioManager.play_sfx("pour", 1.0, -2.0)
	AudioManager.play_sfx("valve", 0.9, -8.0)
	AudioManager.play_sfx("coin", 1.05, -7.0)
	player.add_shake(0.09, 0.2)
	_refresh()
	save_delay = SAVE_DEBOUNCE
	ui.show_toast("В город отправлено %s л" % int(round(amount)))


func _refresh() -> void:
	var fill := clampf(liters_remaining / maxf(capacity, 0.001), 0.0, 1.0)
	lake.set_fill(fill)
	_update_treasure_visibility(fill)
	if automation_display != null:
		automation_display.set_level(_level("automation"))
	if ui != null:
		var surface := float(zone.get("surface_y", 0.0))
		ui.update_stats(liters_remaining, capacity, total_drained, taps, surface - lake.water_level)
		ui.set_coins(coins)
		ui.set_bucket(bucket_liters, _scoop_liters())
		ui.set_city(city_order_progress, city_order_target, city_orders_done)
		ui.set_event(events.event_title(), events.seconds_left())
		ui.update_rates(_automation_lps(), _refill_lps())


func _load_balance() -> void:
	var file := FileAccess.open(BALANCE_PATH, FileAccess.READ)
	if file == null:
		push_error("Не удалось открыть файл баланса: %s" % BALANCE_PATH)
		return

	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("balance.json должен содержать JSON-объект")
		return

	balance = parsed
	var lake_cfg: Dictionary = balance.get("lake", {})
	var zones: Array = lake_cfg.get("zones", [])
	var wanted_id := str(lake_cfg.get("starting_zone", "shallows"))

	for item in zones:
		if typeof(item) == TYPE_DICTIONARY and str(item.get("id", "")) == wanted_id:
			zone = item
			break

	if zones.size() > 0 and str(zone.get("id", "")) != wanted_id:
		zone = zones[0]

	capacity = maxf(1.0, float(zone.get("capacity_liters", 12000.0)))
	liters_remaining = capacity

	var manual: Dictionary = balance.get("manual", {})
	scoop_cooldown = maxf(0.05, float(manual.get("cooldown_sec", 0.18)))
	crit_chance = clampf(float(manual.get("crit_chance", 0.05)), 0.0, 1.0)
	crit_mult = maxf(1.0, float(manual.get("crit_mult", 3.0)))


func _load_levels() -> void:
	var file := FileAccess.open("res://data/levels.json", FileAccess.READ)
	if file == null:
		push_error("Не найден файл уровней: res://data/levels.json")
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("levels.json должен содержать объект")
		return
	var list: Variant = parsed.get("levels", [])
	if typeof(list) == TYPE_ARRAY:
		levels = list
	if levels.is_empty():
		push_error("levels.json не содержит уровней")


func _apply_level_fields(index: int) -> void:
	level_index = clampi(index, 0, maxi(0, levels.size() - 1))
	level_completed = false
	level_complete_bonus = 0
	drained_announced = false
	if levels.is_empty():
		level_config = {}
		return
	level_config = levels[level_index]
	capacity = maxf(1000.0, float(level_config.get("capacity_liters", capacity)))
	city_order_target = maxf(100.0, float(level_config.get("order_target", 600.0)))
	liters_remaining = capacity
	if ui != null:
		ui.set_level(level_index + 1, levels.size(), str(level_config.get("title", "")))


func _load_progress() -> void:
	var saved := SaveManager.load_progress()
	var stored: Dictionary = saved.get("zones", {})
	zone_liters = stored.duplicate()

	level_index = clampi(int(saved.get("level_index", 0)), 0, maxi(0, levels.size() - 1))
	_apply_level_fields(level_index)

	var zone_id := str(zone.get("id", "shallows"))
	if stored.has(zone_id):
		liters_remaining = clampf(float(stored[zone_id]), 0.0, capacity)
	else:
		liters_remaining = capacity

	total_drained = maxf(0.0, float(saved.get("total_drained", 0.0)))
	taps = maxi(0, int(saved.get("taps", 0)))
	coins = maxi(0, int(saved.get("coins", 0)))
	coin_carry = clampf(float(saved.get("coin_carry", 0.0)), 0.0, 1.0)
	city_order_progress = maxf(0.0, float(saved.get("city_progress", 0.0)))
	city_orders_done = maxi(0, int(saved.get("city_orders", 0)))
	var level_order_target := maxf(100.0, float(level_config.get("order_target", saved.get("city_target", 600.0))))
	city_order_target = maxf(level_order_target, float(saved.get("city_target", level_order_target)))

	level_completed = bool(saved.get("level_completed", false))
	level_complete_bonus = 0
	if level_completed:
		liters_remaining = 0.0
		level_complete_bonus = maxi(0, int(saved.get("level_bonus", 0)))
		drained_announced = true

	upgrade_levels.clear()
	var saved_upgrades: Dictionary = saved.get("upgrades", {})
	var definitions := _upgrade_definitions()
	for upgrade_id in saved_upgrades.keys():
		if definitions.has(upgrade_id):
			var max_level := int(definitions[upgrade_id].get("max_level", 0))
			upgrade_levels[str(upgrade_id)] = clampi(int(saved_upgrades[upgrade_id]), 0, max_level)

	collected_treasures.clear()
	var saved_treasures: Dictionary = saved.get("treasures", {})
	for treasure_id in saved_treasures.keys():
		collected_treasures[str(treasure_id)] = bool(saved_treasures[treasure_id])

	var saved_balance_version := int(saved.get("balance_version", 0))
	var current_balance_version := int(balance.get("meta", {}).get("balance_version", 1))
	if saved_balance_version != 0 and saved_balance_version != current_balance_version:
		print("Баланс изменился: прогресс хранится в литрах и ограничен новой ёмкостью зоны.")

	var mechanics: Dictionary = saved.get("mechanics", {})
	combo_system.restore(mechanics.get("combo", {}))
	var milestone_state: Variant = mechanics.get("milestones", {})
	if milestone_state is Dictionary and not milestone_state.is_empty():
		milestone_system.restore_state(milestone_state)
	else:
		milestone_system.restore(total_drained)
	achievement_system.restore(mechanics.get("achievements", {}))
	daily_challenge.restore(mechanics.get("daily", {}), level_index)
	daily_challenge.refresh_for_today(level_index)
	ability_system.restore(mechanics.get("ability", {}))
	contract_system.restore(mechanics.get("contracts", {}))
	rpg_system.restore(mechanics.get("rpg", {}))
	var scoop_stats: Variant = mechanics.get("scoop_stats", {})
	if scoop_stats is Dictionary:
		scoop_count = maxi(0, int(scoop_stats.get("scoops", 0)))
		crit_count = maxi(0, int(scoop_stats.get("crits", 0)))
	var last_seen := float(mechanics.get("last_seen_unix", 0.0))
	if last_seen > 0.0:
		var offline := OfflineReward.calculate(OfflineReward.now_unix() - last_seen, _automation_lps())
		pending_offline_coins = int(offline.get("coins", 0))
		pending_offline_seconds = float(offline.get("seconds", 0.0))
		coins += pending_offline_coins


func _save_progress() -> void:
	if not is_node_ready():
		return
	var zone_id := str(zone.get("id", "shallows"))
	zone_liters[zone_id] = liters_remaining
	SaveManager.save_progress({
		"current_zone": zone_id,
		"balance_version": int(balance.get("meta", {}).get("balance_version", 1)),
		"zones": zone_liters,
		"total_drained": total_drained,
		"taps": taps,
		"coins": coins,
		"coin_carry": coin_carry,
		"city_progress": city_order_progress,
		"city_orders": city_orders_done,
		"city_target": city_order_target,
		"level_index": level_index,
		"level_completed": level_completed,
		"level_bonus": level_complete_bonus,
		"upgrades": upgrade_levels,
		"treasures": collected_treasures,
		"mechanics": {
			"combo": combo_system.serialize(),
			"milestones": milestone_system.serialize(),
			"achievements": achievement_system.serialize(),
			"daily": daily_challenge.serialize(),
			"ability": ability_system.serialize(),
			"contracts": contract_system.serialize(),
			"rpg": rpg_system.serialize(),
			"scoop_stats": {"scoops": scoop_count, "crits": crit_count},
			"last_seen_unix": OfflineReward.now_unix()
		}
	})


func _reset_progress() -> void:
	level_index = 0
	_apply_level_fields(0)
	liters_remaining = capacity
	total_drained = 0.0
	taps = 0
	scoop_count = 0
	crit_count = 0
	_buffered_scoop = false
	_buffer_left = 0.0
	drained_announced = false
	level_completed = false
	level_complete_bonus = 0
	cooldown_left = 0.0
	coins = 0
	coin_carry = 0.0
	bucket_liters = 0.0
	city_order_progress = 0.0
	city_orders_done = 0
	city_order_target = float(level_config.get("order_target", 600.0))
	upgrade_levels.clear()
	zone_liters.clear()
	collected_treasures.clear()
	combo_system.reset()
	ability_system.reset()
	contract_system.reset()
	rpg_system.reset()
	if rpg_panel != null:
		rpg_panel.close()
	rpg_open = false
	milestone_system.restore(0.0)
	achievement_system.restore({})
	daily_challenge.restore({}, 0)
	daily_challenge.refresh_for_today(0)
	pending_offline_coins = 0
	_build_treasures()
	if shop_open:
		_close_shop()
	ui.hide_level_complete()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.set_physics_process(true)
	save_delay = 0.0
	_refresh()
	SaveManager.clear_progress()
	_save_progress()
	ui.show_toast("Прогресс сброшен")


func _tick_water(delta: float) -> void:
	if level_completed:
		return
	var automation := _automation_lps()
	if automation > 0.0 and liters_remaining > 0.0:
		_add_drained(automation * delta)
	var refill := _refill_lps()
	if refill > 0.0:
		liters_remaining = minf(capacity, liters_remaining + refill * delta)
	if liters_remaining > capacity * 0.03:
		drained_announced = false
	ui_tick += delta
	if ui_tick >= 0.1:
		ui_tick = 0.0
		_refresh()


func _add_drained(amount: float, feedback := false) -> void:
	if amount <= 0.0:
		return
	liters_remaining = maxf(0.0, liters_remaining - amount)
	total_drained += amount
	_add_coins(amount, feedback)
	_city_deliver(amount)
	for award in milestone_system.check(total_drained):
		var milestone_coins := int(award.get("coins", 0))
		coins += milestone_coins
		ui.show_toast("Веха «%s»: +%d монет" % [str(award.get("title", "")), milestone_coins])
		AudioManager.play_sfx("coin", 1.2, -5.0)
	var daily := daily_challenge.add_drained(amount)
	if bool(daily.get("completed", false)):
		var daily_coins := int(daily.get("reward", 0))
		coins += daily_coins
		ui.show_toast("Задание дня выполнено: +%d монет" % daily_coins)
		AudioManager.play_sfx("level", 1.05, -7.0)
	_check_achievements()
	_check_contracts()
	var rpg_xp := amount * float(rpg_system.config.get("xp_per_liter", 1.0)) * (1.0 + rpg_system.bonus("xp"))
	var rpg_levels := rpg_system.add_xp(rpg_xp)
	if int(rpg_levels.get("levels", 0)) > 0:
		ui.show_toast("Уровень %d! +%d очков развития" % [int(rpg_levels.get("level", 1)), int(rpg_levels.get("points", 0))])
		if rpg_panel != null and rpg_panel.is_open():
			rpg_panel.refresh()
	if liters_remaining <= 0.0:
		_on_empty()


func _city_deliver(amount: float) -> void:
	city_order_progress += amount
	while city_order_progress >= city_order_target:
		city_order_progress -= city_order_target
		city_orders_done += 1
		var reward := int(round((15.0 + 10.0 * float(city_orders_done)) * events.city_multiplier()))
		coins += reward
		AudioManager.play_sfx("coin", 1.1, -5.0)
		ui.show_coin_popup(reward)
		city_order_target = round(city_order_target * 1.30)
		ui.show_toast("Город принял воду! +%d монет" % reward)
		_save_progress()


func _on_empty() -> void:
	if level_completed:
		return
	level_completed = true
	drained_announced = true
	for record in treasure_nodes.duplicate():
		if not is_instance_valid(record.get("node")) or not record["node"].visible:
			continue
		_collect_treasure(record, false)
	var base_reward := float(level_config.get("reward", 0.0))
	var bonus := int(round((EMPTY_BONUS_COINS + base_reward) * _coin_multiplier()))
	coins += bonus
	level_complete_bonus = bonus
	var title := str(level_config.get("title", "Озеро"))
	ui.show_level_complete(title, bonus, level_index >= levels.size() - 1)
	ui.show_toast("Уровень осушен! +%s монет" % bonus)
	AudioManager.play_sfx("level", 0.95, -2.0)
	player.add_shake(0.16, 0.4)
	_hit_stop()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.set_physics_process(false)
	_save_progress()
	save_delay = 0.0


func _add_coins(liters: float, feedback := false) -> int:
	coin_carry += liters / LITERS_PER_COIN * _coin_multiplier()
	var whole := int(floor(coin_carry))
	if whole > 0:
		coins += whole
		coin_carry -= float(whole)
		if feedback and ui != null:
			ui.show_coin_popup(whole)
	return whole


func _check_achievements() -> void:
	if achievement_system == null:
		return
	var upgrades_total := 0
	for value in upgrade_levels.values():
		upgrades_total += int(value)
	var stats := {
		"taps": taps,
		"treasures": collected_treasures.size(),
		"city_orders": city_orders_done,
		"upgrades_total": upgrades_total,
		"automation_level": _level("automation"),
		"best_combo": combo_system.best_streak,
		"total_drained": total_drained,
		"levels_completed": level_index + (1 if level_completed else 0)
	}
	for award in achievement_system.check(stats):
		var reward := int(award.get("reward", 0))
		coins += reward
		ui.show_toast("Достижение «%s»: +%d монет" % [str(award.get("title", "")), reward])
		ui.show_coin_popup(reward)
		AudioManager.play_sfx("coin", 1.2, -5.0)


func _activate_ability() -> void:
	if ability_system.activate():
		ui.show_toast("Штормовой сброс: 20 с автоматизация ×2.0, ковш ×1.25")
		AudioManager.play_sfx("event", 1.05, -3.0)
		_refresh()


func _contract_stats() -> Dictionary:
	var upgrades_total := 0
	for value in upgrade_levels.values():
		upgrades_total += int(value)
	return {
		"taps": taps,
		"treasures": collected_treasures.size(),
		"city_orders": city_orders_done,
		"upgrades_total": upgrades_total,
		"automation_level": _level("automation"),
		"total_drained": total_drained
	}


func _check_contracts() -> void:
	for award in contract_system.check(_contract_stats()):
		var reward := int(award.get("reward", 0))
		coins += reward
		ui.show_toast("Контракт «%s» выполнен: +%d монет" % [str(award.get("title", "")), reward])
		ui.show_coin_popup(reward)
		AudioManager.play_sfx("coin", 1.15, -4.0)


func _update_mechanics_hud() -> void:
	if mechanics_hud == null or combo_system == null:
		return
	var next := milestone_system.next_milestone()
	var milestone_info := {
		"title": str(next.get("title", "")),
		"liters": float(next.get("liters", 0.0)),
		"coins": int(next.get("coins", 0)),
		"progress_value": total_drained
	}
	var daily := daily_challenge.status(level_index)
	var contract := contract_system.progress(_contract_stats())
	var ability_info := {
		"active": ability_system.is_active(),
		"ready": ability_system.can_activate(),
		"charge": ability_system.charge_fraction(),
		"seconds": ability_system.seconds_left()
	}
	mechanics_hud.update_state(
		{
			"streak": combo_system.streak,
			"multiplier": combo_system.multiplier(),
			"progress": combo_system.progress(),
			"golden": false
		},
		milestone_info,
		daily,
		achievement_system.progress(),
		ability_info,
		contract
	)


func _scoop_liters() -> float:
	var base := float(balance.get("manual", {}).get("scoop_base_liters", 40.0))
	return base * (1.0 + 0.12 * _level("scoop_power") + 0.10 * _level("bucket_volume")) * (1.0 + rpg_system.bonus("manual"))


func _automation_steps() -> Array:
	if not _automation_steps_cache.is_empty():
		return _automation_steps_cache
	var known_lps: Dictionary = {}
	var automation_cfg: Variant = balance.get("automation", {})
	var raw_mechanisms: Variant = []
	if typeof(automation_cfg) == TYPE_DICTIONARY:
		raw_mechanisms = automation_cfg.get("mechanisms", [])
	if typeof(raw_mechanisms) == TYPE_ARRAY:
		for item in raw_mechanisms:
			if typeof(item) == TYPE_DICTIONARY:
				known_lps[str(item.get("id", ""))] = maxf(0.0, float(item.get("lps_base", 0.0)))
	for step in AUTOMATION_STEPS:
		var step_level := int(step.get("level", 1))
		var step_id := str(step.get("id", ""))
		_automation_steps_cache.append([step_level, float(known_lps.get(step_id, 0.0))])
	return _automation_steps_cache


func _automation_lps() -> float:
	var upgrade_level := _level("automation")
	if upgrade_level <= 0:
		return 0.0
	var base_lps := 0.0
	for step in _automation_steps():
		if upgrade_level >= int(step[0]):
			base_lps += float(step[1])
	if base_lps <= 0.0:
		base_lps = 1.0 * float(upgrade_level)
	var extra_levels := maxi(0, upgrade_level - AUTOMATION_BONUS_FROM)
	var growth := pow(1.0 + AUTOMATION_BONUS_RATE, float(extra_levels))
	var event_multiplier := 1.0
	if events != null:
		event_multiplier = maxf(0.0, events.auto_multiplier())
	return base_lps * growth * event_multiplier * ability_system.auto_multiplier() * (1.0 + 0.02 * float(_level("bucket_volume"))) * (1.0 + rpg_system.bonus("automation"))


func _refill_lps() -> float:
	var base := float(level_config.get("refill_lps", zone.get("refill_lps", 0.0)))
	return base * maxf(0.0, 1.0 - 0.08 * _level("refill_defense")) * events.refill_multiplier() * maxf(0.0, 1.0 - rpg_system.bonus("refill"))


func _next_level() -> void:
	if not level_completed:
		return
	if level_index + 1 >= levels.size():
		ui.hide_level_complete()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		player.set_physics_process(true)
		ui.show_toast("Все 50 уровней пройдены!")
		return
	level_index += 1
	_apply_level_fields(level_index)
	_build_treasures()
	city_order_progress = 0.0
	city_orders_done = 0
	bucket_liters = 0.0
	ui.hide_level_complete()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.set_physics_process(true)
	_refresh()
	_save_progress()
	ui.show_toast("Уровень %d: %s" % [level_index + 1, str(level_config.get("title", ""))])


func _coin_multiplier() -> float:
	return (1.0 + 0.015 * _level("loot_bonus")) * events.coin_multiplier() * (1.0 + rpg_system.bonus("coins"))


func _level(upgrade_id: String) -> int:
	return int(upgrade_levels.get(upgrade_id, 0))


func _upgrade_definitions() -> Dictionary:
	return balance.get("upgrades", {})


func _buy_upgrade(upgrade_id: String) -> void:
	var definitions := _upgrade_definitions()
	if not definitions.has(upgrade_id):
		return
	var definition: Dictionary = definitions[upgrade_id]
	var level := _level(upgrade_id)
	var max_level := int(definition.get("max_level", 0))
	if level >= max_level:
		return
	var cost := int(round(float(definition.get("base_cost", 10)) * pow(float(definition.get("growth", 1.15)), level)))
	if coins < cost:
		AudioManager.play_sfx("error", 1.0, -6.0)
		ui.show_toast("Недостаточно монет")
		return
	coins -= cost
	AudioManager.play_sfx("buy", 1.0, -4.0)
	upgrade_levels[upgrade_id] = level + 1
	_refresh()
	ui.refresh_shop(definitions, upgrade_levels, coins)
	_save_progress()
	ui.show_toast("Улучшение куплено")


func _open_rpg() -> void:
	if rpg_open:
		return
	rpg_open = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.set_physics_process(false)
	rpg_panel.open(rpg_system)


func _close_rpg() -> void:
	if not rpg_open:
		return
	rpg_open = false
	rpg_panel.close()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.set_physics_process(true)
	_save_progress()


func _on_rpg_buy(node_id: String) -> void:
	if rpg_system.buy(node_id):
		rpg_panel.refresh()
		_refresh()
		_save_progress()
	else:
		ui.show_toast("Недостаточно очков или не выполнены условия узла")


func _on_rpg_respec() -> void:
	if rpg_system.respec():
		rpg_panel.refresh()
		_refresh()
		_save_progress()
		ui.show_toast("Ранги сброшены, очки возвращены")


func _pause_game() -> void:
	if not started or pause_open or shop_open or level_completed:
		return
	pause_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ui.show_pause()
	get_tree().paused = true


func _resume_game() -> void:
	if not pause_open:
		return
	get_tree().paused = false
	pause_open = false
	cooldown_left = maxf(cooldown_left, 0.2)
	ui.hide_pause()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _quit_game() -> void:
	get_tree().quit()


func _open_shop() -> void:
	if not started or shop_open or pause_open:
		return
	shop_open = true
	player.set_physics_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ui.set_interact_prompt(false)
	ui.open_shop()
	ui.refresh_shop(_upgrade_definitions(), upgrade_levels, coins)


func _close_shop() -> void:
	if not shop_open:
		return
	shop_open = false
	player.set_physics_process(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	ui.close_shop()
	_update_interact_prompt()


func _on_shop_near(active: bool) -> void:
	shop_near = active
	_update_interact_prompt()


func _on_pipe_near(active: bool) -> void:
	pipe_near = active
	_update_interact_prompt()


func _on_event_started(event: Dictionary) -> void:
	AudioManager.play_sfx("event", 1.0, -6.0)
	ui.show_toast("Событие: %s" % str(event.get("title", "")))


func _hit_stop(duration := 0.08, scale := 0.12) -> void:
	Engine.time_scale = scale
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0


func _update_interact_prompt() -> void:
	if ui == null or shop_open:
		return
	if shop_near:
		ui.set_interact_prompt(true, "E — открыть магазин")
	elif pipe_near:
		ui.set_interact_prompt(true, "E — отправить воду в город")
	else:
		ui.set_interact_prompt(false)


func _toggle_shop() -> void:
	if shop_open:
		_close_shop()
	else:
		_open_shop()


func _configure_world() -> void:
	var world_environment := WorldEnvironment.new()
	world_environment.environment = WorldLighting.create_environment()
	add_child(world_environment)
	WorldLighting.apply_sun(sun)


func _build_ground() -> void:
	var terrain := TerrainBuilder.build(self)
	terrain.name = "Terrain"

	# Невидимый барьер не даёт игроку уйти с берега в чашу, пока уровень воды
	# не опустится до нужной отметки. Сам рельеф уже имеет физическую коллизию.
	var wall := StaticBody3D.new()
	wall.name = "LakeWall"
	for index in range(36):
		var angle := TAU * float(index) / 36.0
		var radius := LakeShape.rim_radius(angle) + 0.5
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.2, 4.0, 4.2)
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.position = Vector3(cos(angle) * radius, 2.0, sin(angle) * radius)
		collision.rotation.y = -angle
		wall.add_child(collision)
	add_child(wall)


func _build_ring_mesh(inner: float, outer: float, segments: int) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(segments):
		var angle_a := TAU * float(index) / float(segments)
		var angle_b := TAU * float(index + 1) / float(segments)
		var inner_a := Vector3(cos(angle_a) * inner, 0.0, sin(angle_a) * inner)
		var inner_b := Vector3(cos(angle_b) * inner, 0.0, sin(angle_b) * inner)
		var outer_a := Vector3(cos(angle_a) * outer, 0.0, sin(angle_a) * outer)
		var outer_b := Vector3(cos(angle_b) * outer, 0.0, sin(angle_b) * outer)
		_add_ground_triangle(surface, inner_a, outer_a, outer_b)
		_add_ground_triangle(surface, inner_a, outer_b, inner_b)
	return surface.commit()


func _add_ground_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	surface.set_normal(Vector3.UP)
	surface.add_vertex(a)
	surface.set_normal(Vector3.UP)
	surface.add_vertex(b)
	surface.set_normal(Vector3.UP)
	surface.add_vertex(c)


func _build_trees() -> void:
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.22
	trunk_mesh.bottom_radius = 0.34
	trunk_mesh.height = 2.4
	trunk_mesh.radial_segments = 6
	var bark := MaterialLibrary.wood()
	trunk_mesh.material = bark

	var crown_mesh := CylinderMesh.new()
	crown_mesh.top_radius = 0.0
	crown_mesh.bottom_radius = 1.7
	crown_mesh.height = 4.2
	crown_mesh.radial_segments = 7
	var needles := MaterialLibrary.foliage()
	crown_mesh.material = needles

	for index in range(22):
		var angle := TAU * float(index) / 22.0 + randf_range(-0.12, 0.12)
		var distance := randf_range(27.0, 58.0)
		var base := Vector3(cos(angle) * distance, 0.0, sin(angle) * distance)
		base.y = TerrainBuilder.ground_height(base.x, base.z)
		if base.distance_to(Vector3(0.0, 0.0, 26.0)) < 5.0:
			continue
		if base.distance_to(shop_building.global_position) < 9.0:
			continue
		if absf(base.x) < 3.0 and base.z > 22.0 and base.z < 58.0:
			continue
		if base.distance_to(Vector3(0.0, 0.0, 65.0)) < 24.0:
			continue
		var trunk := MeshInstance3D.new()
		trunk.mesh = trunk_mesh
		trunk.position = base + Vector3(0.0, 1.2, 0.0)
		add_child(trunk)
		var crown := MeshInstance3D.new()
		crown.mesh = crown_mesh
		crown.position = base + Vector3(0.0, 3.8, 0.0)
		add_child(crown)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_save_progress()
	elif what == MainLoop.NOTIFICATION_APPLICATION_PAUSED:
		_save_progress()
