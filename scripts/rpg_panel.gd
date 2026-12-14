class_name RpgPanel
extends Control

signal buy_requested(node_id: String)
signal respec_requested
signal close_requested

var rpg: RpgSystem
var _built := false
var _level_label: Label
var _xp_label: Label
var _points_label: Label
var _xp_bar: ProgressBar
var _respec_button: Button
var _buttons: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func open(game_rpg: RpgSystem) -> void:
	rpg = game_rpg
	if not _built:
		_build()
	visible = true
	refresh()


func close() -> void:
	visible = false


func is_open() -> bool:
	return visible


func _build() -> void:
	_built = true
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.02, 0.04, 0.9)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(980.0, 690.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.07, 0.1, 0.98)
	style.border_color = Color(0.32, 0.76, 0.9, 0.55)
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	panel.add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	var header := HBoxContainer.new()
	root.add_child(header)
	var title := Label.new()
	title.text = "ДРЕВО РАЗВИТИЯ"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(0.6, 0.95, 1.0))
	header.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var close_button := Button.new()
	close_button.text = "Закрыть  [R]"
	close_button.pressed.connect(func() -> void: close_requested.emit())
	header.add_child(close_button)

	_level_label = Label.new()
	_level_label.add_theme_font_size_override("font_size", 17)
	root.add_child(_level_label)
	_xp_bar = ProgressBar.new()
	_xp_bar.show_percentage = false
	_xp_bar.custom_minimum_size = Vector2(0.0, 12.0)
	root.add_child(_xp_bar)
	var stats := HBoxContainer.new()
	root.add_child(stats)
	_xp_label = Label.new()
	_xp_label.add_theme_color_override("font_color", Color(0.7, 0.84, 0.9))
	stats.add_child(_xp_label)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats.add_child(gap)
	_points_label = Label.new()
	_points_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.48))
	stats.add_child(_points_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var tree := VBoxContainer.new()
	tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tree.add_theme_constant_override("separation", 8)
	scroll.add_child(tree)

	for branch in rpg.data.get("branches", []):
		var branch_title := Label.new()
		branch_title.text = str(branch.get("title", branch.get("id", "")))
		branch_title.add_theme_font_size_override("font_size", 18)
		branch_title.add_theme_color_override("font_color", Color.from_string(str(branch.get("color", "#ffffff")), Color.WHITE))
		tree.add_child(branch_title)
		var branch_hint := Label.new()
		branch_hint.text = str(branch.get("description", ""))
		branch_hint.add_theme_font_size_override("font_size", 12)
		branch_hint.add_theme_color_override("font_color", Color(0.62, 0.74, 0.8))
		tree.add_child(branch_hint)
		for node in rpg.branch_nodes(str(branch.get("id", ""))):
			var button := Button.new()
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.custom_minimum_size = Vector2(0.0, 34.0)
			button.pressed.connect(_on_node_pressed.bind(str(node.get("id", ""))))
			tree.add_child(button)
			_buttons[str(node.get("id", ""))] = button

	var footer := HBoxContainer.new()
	root.add_child(footer)
	_respec_button = Button.new()
	_respec_button.text = "Сбросить ранги"
	_respec_button.pressed.connect(func() -> void: respec_requested.emit())
	footer.add_child(_respec_button)
	var footer_gap := Control.new()
	footer_gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(footer_gap)
	var hint := Label.new()
	hint.text = "XP начисляется за вычерпанную воду, находки и заказы"
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.55, 0.68, 0.75))
	footer.add_child(hint)


func refresh() -> void:
	if not visible or rpg == null:
		return
	_level_label.text = "Уровень %d · %d очков · респектов: %d" % [rpg.level, rpg.available_points(), rpg.respec_count]
	var need := rpg.xp_to_next()
	_xp_bar.max_value = 100.0
	_xp_bar.value = rpg.xp_progress() * 100.0
	if need <= 0.0:
		_xp_label.text = "Достигнут максимум уровня %d" % RpgSystem.MAX_LEVEL
	else:
		_xp_label.text = "XP: %s / %s" % [_fmt(rpg.xp), _fmt(need)]
	_points_label.text = "Свободно: %d" % rpg.available_points()
	_respec_button.disabled = rpg.spent_points <= 0
	for node_id in _buttons.keys():
		var state := rpg.node_state(str(node_id))
		var button: Button = _buttons[node_id]
		var rank := int(state.get("rank", 0))
		var max_rank := int(state.get("max_rank", 1))
		var req := int(state.get("required_level", 1))
		var cost := int(state.get("cost", 1))
		var text := "%s  [%d/%d]  · %d очк." % [str(state.get("title", node_id)), rank, max_rank, cost]
		if rpg.level < req:
			text += "  · нужен ур. %d" % req
		elif rank >= max_rank:
			text += "  · максимум"
		button.text = text
		button.tooltip_text = str(state.get("description", ""))
		button.disabled = not bool(state.get("can_buy", false))


func _on_node_pressed(node_id: String) -> void:
	buy_requested.emit(node_id)


func _fmt(value: float) -> String:
	if value >= 1000000000.0:
		return "%.2fB" % (value / 1000000000.0)
	if value >= 1000000.0:
		return "%.2fM" % (value / 1000000.0)
	if value >= 1000.0:
		return "%.1fK" % (value / 1000.0)
	return str(int(round(value)))
