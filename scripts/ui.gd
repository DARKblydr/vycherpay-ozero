class_name LakeUI
extends CanvasLayer

signal reset_requested
signal buy_requested(upgrade_id: String)
signal shop_open_requested
signal shop_close_requested
signal next_level_requested
signal pause_requested
signal resume_requested
signal quit_requested
signal start_requested

var liters_label: Label
var level_label: Label
var level_title_label: Label
var status_label: Label
var depth_label: Label
var drained_label: Label
var coins_label: Label
var bucket_label: Label
var bucket_progress: ProgressBar
var city_label: Label
var treasure_label: Label
var treasure_total_label: Label
var event_label: Label
var rates_label: Label
var progress: ProgressBar
var toast: Label
var toast_root: Control
var toast_tween: Tween
var shop: Control
var shop_list: VBoxContainer
var shop_coins_label: Label
var shop_rows: Dictionary = {}
var interact_panel: PanelContainer
var interact_label: Label
var level_complete_panel: Control
var level_complete_card: PanelContainer
var level_complete_title: Label
var level_complete_desc: Label
var level_complete_button: Button
var pause_panel: Control
var pause_main_box: VBoxContainer
var settings_panel: Control
var start_menu: Control
var start_button: Button
var level_complete_tween: Tween

var _display_liters := 0.0
var _display_drained := 0.0
var _display_depth := 0.0
var _display_coins := 0.0
var _display_fill := 1.0
var _target_liters := 0.0
var _target_drained := 0.0
var _target_depth := 0.0
var _target_taps := 0
var _target_coins := 0
var _target_fill := 1.0
var _anim_ready := false
var overlay_root: Control
var beginner_tip: PanelContainer
var beginner_tip_tween: Tween
var pause_resume_button: Button
var settings_back_button: Button
var _tip_pending := false
var _tip_sequence := 0
var _ui_time := 0.0
var _automation_rate := 0.0
var _refill_rate := 0.0
var _event_text := ""
var _event_seconds := 0.0
var _city_progress := 0.0
var _city_target := 0.0
var _city_orders := 0
var _fonts: Dictionary = {}

const HUD_PANEL_WIDTH := 318.0
const HUD_TEXT_WIDTH := HUD_PANEL_WIDTH - 36.0
const TIP_FADE_IN := 0.4
const TIP_HOLD := 9.4
const TIP_FADE_OUT := 0.8
const COLOR_TEXT := Color(0.91, 0.97, 0.98, 1.0)
const COLOR_MUTED := Color(0.52, 0.68, 0.73, 1.0)
const COLOR_DIM := Color(0.42, 0.57, 0.62, 1.0)
const COLOR_CYAN := Color(0.44, 0.86, 0.94, 1.0)
const COLOR_AMBER := Color(0.89, 0.76, 0.45, 1.0)
const COLOR_GREEN := Color(0.45, 0.87, 0.68, 1.0)


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()


func _build() -> void:
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _make_theme()
	add_child(root)
	overlay_root = root

	root.add_child(_build_panel())
	root.add_child(_build_shop_button())
	root.add_child(_build_pause_button())
	root.add_child(_build_hint())
	root.add_child(_build_interact_prompt())
	root.add_child(_build_toast())
	root.add_child(_build_beginner_tip())
	root.add_child(_build_crosshair())
	root.add_child(_build_shop())
	root.add_child(_build_level_complete())
	root.add_child(_build_pause())
	root.add_child(_build_start_menu())


func _process(delta: float) -> void:
	_ui_time += delta
	if status_label != null:
		status_label.modulate.a = 0.78 + 0.22 * (0.5 + 0.5 * sin(_ui_time * 2.1))
	if not _anim_ready:
		return
	var blend := 1.0 - exp(-14.0 * delta)
	_display_liters = lerpf(_display_liters, _target_liters, blend)
	_display_drained = lerpf(_display_drained, _target_drained, blend)
	_display_depth = lerpf(_display_depth, _target_depth, blend)
	_display_coins = lerpf(_display_coins, float(_target_coins), blend)
	_display_fill = lerpf(_display_fill, _target_fill, blend)
	_apply_counter_labels()


func _apply_counter_labels() -> void:
	if liters_label != null:
		liters_label.text = _format_int(_display_liters)
	if drained_label != null:
		drained_label.text = "Вычерпано: %s л" % _format_int(_display_drained)
	if depth_label != null:
		depth_label.text = "%s м" % String.num(maxf(_display_depth, 0.0), 1).replace(".", ",")
	if coins_label != null:
		coins_label.text = _format_int(_display_coins)
	if progress != null:
		progress.value = clampf(_display_fill, 0.0, 1.0)


func _make_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font = _font(400)
	theme.default_font_size = 14

	theme.set_stylebox("normal", "Button", _button_style(Color(0.055, 0.105, 0.135, 0.96), Color(0.58, 0.84, 0.9, 0.26)))
	theme.set_stylebox("hover", "Button", _button_style(Color(0.075, 0.17, 0.205, 0.98), Color(0.55, 0.93, 1.0, 0.78)))
	theme.set_stylebox("pressed", "Button", _button_style(Color(0.035, 0.13, 0.165, 1.0), Color(0.55, 1.0, 1.0, 1.0)))
	theme.set_stylebox("disabled", "Button", _button_style(Color(0.04, 0.065, 0.08, 0.82), Color(0.3, 0.4, 0.44, 0.3)))
	theme.set_stylebox("focus", "Button", _button_style(Color(0, 0, 0, 0), Color(0.55, 0.95, 1.0, 0.9)))
	theme.set_color("font_color", "Button", Color(0.86, 0.95, 0.96))
	theme.set_color("font_hover_color", "Button", Color(1, 1, 1))
	theme.set_color("font_pressed_color", "Button", Color(0.65, 0.95, 1.0))
	theme.set_color("font_disabled_color", "Button", Color(0.4, 0.49, 0.52))
	theme.set_color("font_outline_color", "Button", Color(0, 0, 0, 0.55))
	theme.set_constant("outline_size", "Button", 1)

	theme.set_stylebox("panel", "PanelContainer", _panel_style(Color(0.04, 0.07, 0.09, 0.94), Color(0.5, 0.76, 0.82, 0.25), 16))
	theme.set_stylebox("background", "ProgressBar", _panel_style(Color(0.1, 0.16, 0.18, 0.75), Color(0, 0, 0, 0), 4))
	theme.set_stylebox("fill", "ProgressBar", _panel_style(Color(0.33, 0.82, 0.9, 1.0), Color(0.55, 0.95, 1.0, 0.55), 4))
	return theme


func _font(weight: int) -> Font:
	if _fonts.has(weight):
		return _fonts[weight]
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Segoe UI", "Inter", "Arial"])
	font.font_weight = weight
	_fonts[weight] = font
	return font


func _hud_label(text: String, font_size: int, color: Color, weight: int = 400) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", _font(weight))
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("outline_size", 0)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _vspace(height: float) -> Control:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, height)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return spacer


func _hud_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.027, 0.086, 0.108, 0.87)
	style.border_color = Color(0.66, 0.9, 0.94, 0.33)
	style.set_border_width_all(1)
	style.set_corner_radius_all(16)
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 16.0
	style.content_margin_bottom = 14.0
	style.shadow_color = Color(0.0, 0.02, 0.035, 0.3)
	style.shadow_size = 22
	style.shadow_offset = Vector2(0.0, 8.0)
	return style


func _chip_button_style(bg: Color, border: Color, hover := false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	style.shadow_color = Color(0.0, 0.02, 0.035, 0.22)
	style.shadow_size = 10
	style.shadow_offset = Vector2(0.0, 4.0)
	if hover:
		style.shadow_color = Color(0.0, 0.0, 0.0, 0.16)
	return style


func _button_style(bg: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 16.0
	style.content_margin_right = 16.0
	style.content_margin_top = 9.0
	style.content_margin_bottom = 9.0
	return style


func _panel_style(bg: Color, border: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(14.0)
	return style


func _build_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "StatsPanel"
	panel.position = Vector2(28.0, 28.0)
	panel.custom_minimum_size = Vector2(HUD_PANEL_WIDTH, 0.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _hud_panel_style())

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)

	var eyebrow := HBoxContainer.new()
	eyebrow.add_theme_constant_override("separation", 8)
	eyebrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(eyebrow)

	level_label = _hud_label("ОЗЕРО 01 / 50", 10, COLOR_MUTED, 600)
	level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	level_label.clip_text = true
	eyebrow.add_child(level_label)

	status_label = _hud_label("● АКТИВНО", 10, COLOR_GREEN, 600)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	eyebrow.add_child(status_label)

	box.add_child(_vspace(12.0))

	level_title_label = _hud_label("Отмель", 18, COLOR_TEXT, 600)
	level_title_label.custom_minimum_size = Vector2(0.0, 25.0)
	level_title_label.clip_text = true
	level_title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.add_child(level_title_label)

	box.add_child(_vspace(3.0))

	var liters_row := HBoxContainer.new()
	liters_row.add_theme_constant_override("separation", 6)
	liters_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(liters_row)

	liters_label = _hud_label("0", 43, Color(0.95, 0.99, 0.99), 300)
	liters_label.size_flags_vertical = Control.SIZE_SHRINK_END
	liters_label.custom_minimum_size = Vector2(0.0, 50.0)
	liters_row.add_child(liters_label)

	var unit_label := _hud_label("л", 16, Color(0.68, 0.83, 0.86), 400)
	unit_label.size_flags_vertical = Control.SIZE_SHRINK_END
	unit_label.custom_minimum_size = Vector2(0.0, 24.0)
	liters_row.add_child(unit_label)

	var sub_label := _hud_label("осталось до дна", 11, COLOR_MUTED, 400)
	box.add_child(sub_label)

	box.add_child(_vspace(12.0))

	progress = ProgressBar.new()
	progress.custom_minimum_size = Vector2(0.0, 5.0)
	progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress.show_percentage = false
	progress.max_value = 1.0
	progress.value = 1.0
	progress.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.69, 0.87, 0.91, 0.17)
	background.set_corner_radius_all(3)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.4, 0.86, 0.93, 1.0)
	fill.set_corner_radius_all(3)
	fill.shadow_color = Color(0.3, 0.82, 0.92, 0.28)
	fill.shadow_size = 4
	progress.add_theme_stylebox_override("background", background)
	progress.add_theme_stylebox_override("fill", fill)
	box.add_child(progress)

	_add_divider(box)

	var stats := GridContainer.new()
	stats.columns = 2
	stats.add_theme_constant_override("h_separation", 16)
	stats.add_theme_constant_override("v_separation", 10)
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(stats)

	depth_label = _add_stat_cell(stats, "ГЛУБИНА", "0,0 м")
	coins_label = _add_stat_cell(stats, "МОНЕТЫ", "0")
	bucket_label = _add_stat_cell(stats, "ВЕДРО", "0 / 0")

	var treasure_cell := _add_stat_cell_container(stats, "НАХОДКИ")
	var treasure_row := HBoxContainer.new()
	treasure_row.add_theme_constant_override("separation", 2)
	treasure_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	treasure_cell.add_child(treasure_row)
	treasure_label = _hud_label("0", 15, COLOR_TEXT, 500)
	treasure_row.add_child(treasure_label)
	treasure_total_label = _hud_label("/ 6", 15, COLOR_CYAN, 500)
	treasure_row.add_child(treasure_total_label)

	box.add_child(_vspace(15.0))

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(footer)

	rates_label = _hud_label("Автооткачка —", 10, COLOR_MUTED, 400)
	rates_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rates_label.clip_text = true
	footer.add_child(rates_label)

	event_label = _hud_label("Подлив —", 10, COLOR_CYAN, 500)
	event_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	event_label.clip_text = true
	event_label.custom_minimum_size = Vector2(120.0, 0.0)
	footer.add_child(event_label)

	return panel


func _add_stat_cell(grid: GridContainer, caption_text: String, initial_text: String) -> Label:
	var cell := _add_stat_cell_container(grid, caption_text)
	var value := _hud_label(initial_text, 15, COLOR_TEXT, 500)
	cell.add_child(value)
	return value


func _add_stat_cell_container(grid: GridContainer, caption_text: String) -> VBoxContainer:
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 3)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_child(cell)

	var caption := _hud_label(caption_text, 9, Color(0.44, 0.6, 0.65), 600)
	cell.add_child(caption)
	return cell


func _add_divider(parent: VBoxContainer) -> void:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, 14.0)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(spacer)

	var divider := ColorRect.new()
	divider.color = Color(0.7, 0.88, 0.92, 0.13)
	divider.custom_minimum_size = Vector2(0.0, 1.0)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(divider)

	var spacer_after := Control.new()
	spacer_after.custom_minimum_size = Vector2(0.0, 12.0)
	spacer_after.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(spacer_after)


func _add_section(parent: VBoxContainer, title: String, color: Color) -> Label:
	var label := _make_label(title, 10, color)
	label.add_theme_constant_override("outline_size", 0)
	parent.add_child(label)
	return label


func _fit_hud_label(label: Label) -> void:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(HUD_TEXT_WIDTH, 0.0)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _build_shop_button() -> Button:
	var button := Button.new()
	button.name = "ShopButton"
	button.text = "Магазин · B"
	button.tooltip_text = "Магазин улучшений (B)"
	button.focus_mode = Control.FOCUS_NONE
	button.anchor_left = 1.0
	button.anchor_right = 1.0
	button.anchor_top = 0.0
	button.anchor_bottom = 0.0
	button.offset_left = -154.0
	button.offset_top = 28.0
	button.offset_right = -28.0
	button.offset_bottom = 66.0
	button.add_theme_font_override("font", _font(500))
	button.add_theme_font_size_override("font_size", 12)
	button.add_theme_stylebox_override("normal", _chip_button_style(Color(0.022, 0.072, 0.092, 0.7), Color(0.73, 0.89, 0.92, 0.26)))
	button.add_theme_stylebox_override("hover", _chip_button_style(Color(0.035, 0.105, 0.13, 0.9), Color(0.48, 0.9, 1.0, 0.62), true))
	button.add_theme_stylebox_override("pressed", _chip_button_style(Color(0.02, 0.055, 0.075, 0.95), Color(0.5, 0.95, 1.0, 0.8), true))
	button.add_theme_stylebox_override("focus", _chip_button_style(Color(0, 0, 0, 0), Color(0.53, 0.92, 1.0, 0.65)))
	button.pressed.connect(_on_shop_open_pressed)
	button.mouse_entered.connect(_play_hover)
	return button


func _build_pause_button() -> Button:
	var button := Button.new()
	button.name = "PauseButton"
	button.text = "II"
	button.tooltip_text = "Пауза (Esc)"
	button.focus_mode = Control.FOCUS_NONE
	button.anchor_left = 1.0
	button.anchor_right = 1.0
	button.anchor_top = 0.0
	button.anchor_bottom = 0.0
	button.offset_left = -204.0
	button.offset_top = 28.0
	button.offset_right = -162.0
	button.offset_bottom = 66.0
	button.add_theme_font_override("font", _font(600))
	button.add_theme_font_size_override("font_size", 12)
	button.add_theme_stylebox_override("normal", _chip_button_style(Color(0.022, 0.072, 0.092, 0.7), Color(0.73, 0.89, 0.92, 0.26)))
	button.add_theme_stylebox_override("hover", _chip_button_style(Color(0.035, 0.105, 0.13, 0.9), Color(0.48, 0.9, 1.0, 0.62), true))
	button.add_theme_stylebox_override("pressed", _chip_button_style(Color(0.02, 0.055, 0.075, 0.95), Color(0.5, 0.95, 1.0, 0.8), true))
	button.add_theme_stylebox_override("focus", _chip_button_style(Color(0, 0, 0, 0), Color(0.53, 0.92, 1.0, 0.65)))
	button.pressed.connect(_on_pause_pressed)
	button.mouse_entered.connect(_play_hover)
	return button


func _build_hint() -> Label:
	var hint := Label.new()
	hint.name = "Hint"
	hint.text = "WASD — ходьба  ·  ЛКМ — черпать  ·  E — действие  ·  B — магазин  ·  R — развитие"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.anchor_left = 0.5
	hint.anchor_right = 0.5
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_left = -330.0
	hint.offset_right = 330.0
	hint.offset_top = -136.0
	hint.offset_bottom = -112.0
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_theme_font_override("font", _font(500))
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color(0.93, 0.97, 0.97, 0.78))
	hint.add_theme_constant_override("outline_size", 4)
	hint.add_theme_color_override("font_outline_color", Color(0.0, 0.02, 0.03, 0.55))
	return hint


func _build_reset_button() -> Button:
	var reset := Button.new()
	reset.name = "ResetButton"
	reset.text = "Сбросить прогресс"
	reset.focus_mode = Control.FOCUS_NONE
	reset.custom_minimum_size = Vector2(300.0, 36.0)
	reset.mouse_filter = Control.MOUSE_FILTER_STOP
	reset.add_theme_font_size_override("font_size", 13)
	reset.add_theme_font_override("font", _font(400))
	reset.add_theme_color_override("font_color", Color(0.75, 0.56, 0.5))
	reset.add_theme_color_override("font_hover_color", Color(0.98, 0.75, 0.65))
	reset.add_theme_stylebox_override("normal", _button_style(Color(0.05, 0.065, 0.075, 0.72), Color(0.5, 0.42, 0.38, 0.28)))
	reset.add_theme_stylebox_override("hover", _button_style(Color(0.11, 0.07, 0.07, 0.9), Color(0.85, 0.52, 0.45, 0.55)))
	reset.add_theme_stylebox_override("pressed", _button_style(Color(0.1, 0.045, 0.045, 0.96), Color(0.9, 0.5, 0.42, 0.8)))
	reset.pressed.connect(_on_reset_pressed)
	reset.mouse_entered.connect(_play_hover)
	return reset


func _build_crosshair() -> Control:
	var root := Control.new()
	root.name = "Crosshair"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.anchor_left = 0.5
	root.anchor_right = 0.5
	root.anchor_top = 0.5
	root.anchor_bottom = 0.5
	root.offset_left = -11.0
	root.offset_right = 11.0
	root.offset_top = -11.0
	root.offset_bottom = 11.0

	var ring := Panel.new()
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ring_style := StyleBoxFlat.new()
	ring_style.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	ring_style.border_color = Color(0.9, 0.99, 1.0, 0.72)
	ring_style.set_border_width_all(1)
	ring_style.set_corner_radius_all(11)
	ring_style.shadow_color = Color(0.32, 0.85, 1.0, 0.25)
	ring_style.shadow_size = 5
	ring.add_theme_stylebox_override("panel", ring_style)
	root.add_child(ring)

	var dot := ColorRect.new()
	dot.color = Color(1.0, 1.0, 1.0, 0.88)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.anchor_left = 0.5
	dot.anchor_right = 0.5
	dot.anchor_top = 0.5
	dot.anchor_bottom = 0.5
	dot.offset_left = -1.0
	dot.offset_right = 1.0
	dot.offset_top = -1.0
	dot.offset_bottom = 1.0
	root.add_child(dot)
	return root


func _build_interact_prompt() -> PanelContainer:
	interact_panel = PanelContainer.new()
	interact_panel.name = "InteractPrompt"
	interact_panel.visible = false
	interact_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	interact_panel.anchor_left = 0.5
	interact_panel.anchor_right = 0.5
	interact_panel.anchor_top = 1.0
	interact_panel.anchor_bottom = 1.0
	interact_panel.offset_left = -170.0
	interact_panel.offset_right = 170.0
	interact_panel.offset_top = -196.0
	interact_panel.offset_bottom = -156.0

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.022, 0.07, 0.09, 0.9)
	style.border_color = Color(0.9, 0.76, 0.44, 0.58)
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	style.shadow_color = Color(0.0, 0.02, 0.03, 0.26)
	style.shadow_size = 12
	style.shadow_offset = Vector2(0.0, 5.0)
	interact_panel.add_theme_stylebox_override("panel", style)

	var label := _hud_label("E — открыть магазин", 14, Color(0.98, 0.86, 0.58), 500)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	interact_label = label
	interact_panel.add_child(label)
	return interact_panel


func _build_level_complete() -> Control:
	var overlay := Control.new()
	overlay.name = "LevelComplete"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.visible = false
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.05, 0.88)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(dim)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -290.0
	panel.offset_right = 290.0
	panel.offset_top = -190.0
	panel.offset_bottom = 190.0
	panel.pivot_offset = Vector2(290.0, 190.0)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.08, 0.12, 0.98)
	style.border_color = Color(0.35, 0.9, 1.0, 0.5)
	style.set_border_width_all(1)
	style.set_corner_radius_all(20)
	style.set_content_margin_all(26.0)
	panel.add_theme_stylebox_override("panel", style)
	overlay.add_child(panel)
	level_complete_card = panel

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(box)

	var kicker := _make_label("УРОВЕНЬ ОСУШЕН", 12, Color(0.4, 0.9, 1.0))
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(kicker)

	level_complete_title = _make_label("Озеро", 28, Color(0.9, 0.98, 1.0))
	level_complete_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level_complete_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(level_complete_title)

	level_complete_desc = _make_label("Награда: 0 монет", 16, Color(1.0, 0.86, 0.45))
	level_complete_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(level_complete_desc)

	level_complete_button = Button.new()
	level_complete_button.text = "Следующий уровень"
	level_complete_button.focus_mode = Control.FOCUS_NONE
	level_complete_button.custom_minimum_size = Vector2(260.0, 46.0)
	level_complete_button.add_theme_font_size_override("font_size", 16)
	level_complete_button.pressed.connect(_on_next_level_pressed)
	level_complete_button.mouse_entered.connect(_play_hover)
	box.add_child(level_complete_button)

	level_complete_panel = overlay
	return overlay


func _build_pause() -> Control:
	var overlay := Control.new()
	overlay.name = "Pause"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.visible = false
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS

	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.02, 0.04, 0.84)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(dim)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -270.0
	panel.offset_right = 270.0
	panel.offset_top = -210.0
	panel.offset_bottom = 210.0
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.04, 0.07, 0.11, 0.98), Color(0.35, 0.9, 1.0, 0.4), 22))
	overlay.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(box)

	var kicker := _make_label("ПАУЗА", 12, Color(0.4, 0.9, 1.0))
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(kicker)

	var title := _make_label("Озеро ждёт", 30, Color(0.9, 0.98, 1.0))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	pause_main_box = VBoxContainer.new()
	pause_main_box.add_theme_constant_override("separation", 8)
	box.add_child(pause_main_box)

	var resume := Button.new()
	resume.text = "Продолжить"
	resume.custom_minimum_size = Vector2(300.0, 44.0)
	resume.pressed.connect(_on_resume_pressed)
	resume.mouse_entered.connect(_play_hover)
	pause_main_box.add_child(resume)
	pause_resume_button = resume

	var settings := Button.new()
	settings.text = "Настройки"
	settings.custom_minimum_size = Vector2(300.0, 42.0)
	settings.pressed.connect(_on_settings_pressed)
	settings.mouse_entered.connect(_play_hover)
	pause_main_box.add_child(settings)

	var quit := Button.new()
	quit.text = "Выйти из игры"
	quit.custom_minimum_size = Vector2(300.0, 42.0)
	quit.pressed.connect(_on_quit_pressed)
	quit.mouse_entered.connect(_play_hover)
	pause_main_box.add_child(quit)

	pause_main_box.add_child(_build_reset_button())

	var hint := _make_label("Esc — продолжить · P — пауза", 12, Color(0.55, 0.68, 0.8))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)

	settings_panel = _build_settings_panel()
	overlay.add_child(settings_panel)

	pause_panel = overlay
	return overlay


func _build_start_menu() -> Control:
	var overlay := Control.new()
	overlay.name = "StartMenu"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.visible = false
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS

	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.025, 0.045, 0.9)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(dim)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -400.0
	panel.offset_right = 400.0
	panel.offset_top = -300.0
	panel.offset_bottom = 300.0
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.035, 0.065, 0.1, 0.98), Color(0.35, 0.9, 1.0, 0.4), 24))
	overlay.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(box)

	var kicker := _make_label("СИМУЛЯТОР ОСУШЕНИЯ ОЗЕРА", 11, Color(0.4, 0.9, 1.0))
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(kicker)

	var title := _make_label("ВЫЧЕРПАЙ ОЗЕРО", 40, Color(0.92, 0.99, 1.0))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var subtitle := _make_label("Каждая капля — шаг к сокровищам на дне", 15, Color(0.68, 0.82, 0.92))
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(subtitle)

	var divider := ColorRect.new()
	divider.color = Color(0.35, 0.9, 1.0, 0.28)
	divider.custom_minimum_size = Vector2(0.0, 1.0)
	box.add_child(divider)

	var controls_title := _make_label("КАК ИГРАТЬ", 11, Color(0.42, 0.82, 0.88))
	controls_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(controls_title)

	var controls := VBoxContainer.new()
	controls.add_theme_constant_override("separation", 4)
	controls.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	controls.custom_minimum_size = Vector2(360.0, 0.0)
	box.add_child(controls)
	_add_start_control(controls, "ЛКМ", "Черпать воду из озера")
	_add_start_control(controls, "E", "Слить воду в трубу или открыть магазин")
	_add_start_control(controls, "B", "Магазин улучшений")
	_add_start_control(controls, "R", "Древо развития")
	_add_start_control(controls, "Esc", "Пауза и настройки звука")

	start_button = Button.new()
	start_button.text = "Начать игру"
	start_button.custom_minimum_size = Vector2(360.0, 50.0)
	start_button.add_theme_font_size_override("font_size", 18)
	start_button.pressed.connect(_on_start_pressed)
	start_button.mouse_entered.connect(_play_hover)
	box.add_child(start_button)

	var quit := Button.new()
	quit.text = "Выход"
	quit.custom_minimum_size = Vector2(360.0, 40.0)
	quit.pressed.connect(_on_quit_pressed)
	quit.mouse_entered.connect(_play_hover)
	box.add_child(quit)

	var footer := _make_label("Прогресс сохраняется автоматически", 11, Color(0.5, 0.62, 0.74))
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(footer)

	start_menu = overlay
	return overlay


func _add_start_control(parent: VBoxContainer, key_text: String, description: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var key_label := _make_label(key_text, 12, Color(0.38, 0.9, 1.0))
	key_label.custom_minimum_size = Vector2(92.0, 0.0)
	key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(key_label)
	var text_label := _make_label(description, 13, Color(0.76, 0.88, 0.96))
	row.add_child(text_label)
	parent.add_child(row)


func show_start_menu(has_progress: bool) -> void:
	if start_menu == null:
		return
	_cancel_beginner_tip()
	_tip_pending = not has_progress
	start_menu.visible = true
	if start_button != null:
		start_button.text = "Продолжить" if has_progress else "Начать игру"
		start_button.grab_focus()


func hide_start_menu() -> void:
	if start_menu != null:
		start_menu.visible = false
	if _tip_pending:
		_tip_pending = false
		_play_beginner_tip()


func is_start_open() -> bool:
	return start_menu != null and start_menu.visible


func _on_start_pressed() -> void:
	AudioManager.play_ui("click")
	start_requested.emit()


func _build_settings_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "Settings"
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -270.0
	panel.offset_right = 270.0
	panel.offset_top = -235.0
	panel.offset_bottom = 235.0
	panel.visible = false
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.04, 0.07, 0.11, 0.98), Color(0.35, 0.9, 1.0, 0.4), 22))

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(box)

	var title := _make_label("НАСТРОЙКИ ЗВУКА", 20, Color(0.9, 0.98, 1.0))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	_add_volume_row(box, "Общая громкость", "Master")
	_add_volume_row(box, "Музыка", "Music")
	_add_volume_row(box, "Эффекты", "SFX")

	var back := Button.new()
	back.text = "Назад"
	back.custom_minimum_size = Vector2(300.0, 42.0)
	back.pressed.connect(_on_settings_back)
	back.mouse_entered.connect(_play_hover)
	box.add_child(back)
	settings_back_button = back
	return panel


func _add_volume_row(parent: VBoxContainer, label_text: String, bus_name: String) -> void:
	var label := _make_label(label_text, 13, Color(0.72, 0.86, 0.96))
	parent.add_child(label)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.01
	slider.value = _bus_linear(bus_name)
	slider.custom_minimum_size = Vector2(300.0, 24.0)
	slider.value_changed.connect(_on_volume_changed.bind(bus_name))
	parent.add_child(slider)


func _bus_linear(bus_name: String) -> float:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		return 1.0
	return clampf(db_to_linear(AudioServer.get_bus_volume_db(index)), 0.0, 1.0)


func show_pause() -> void:
	if pause_panel == null:
		return
	pause_panel.visible = true
	if pause_main_box != null:
		pause_main_box.visible = true
	if settings_panel != null:
		settings_panel.visible = false
	if pause_resume_button != null:
		pause_resume_button.grab_focus()


func hide_pause() -> void:
	if pause_panel != null:
		pause_panel.visible = false
	if settings_panel != null:
		settings_panel.visible = false


func is_pause_open() -> bool:
	return pause_panel != null and pause_panel.visible


func _on_pause_pressed() -> void:
	AudioManager.play_ui("click")
	pause_requested.emit()


func _on_resume_pressed() -> void:
	AudioManager.play_ui("click")
	resume_requested.emit()


func _on_quit_pressed() -> void:
	AudioManager.play_ui("click")
	quit_requested.emit()


func _on_settings_pressed() -> void:
	AudioManager.play_ui("click")
	if pause_main_box != null:
		pause_main_box.visible = false
	if settings_panel != null:
		settings_panel.visible = true
	if settings_back_button != null:
		settings_back_button.grab_focus()


func _on_settings_back() -> void:
	AudioManager.play_ui("click")
	if settings_panel != null:
		settings_panel.visible = false
	if pause_main_box != null:
		pause_main_box.visible = true
	if pause_resume_button != null:
		pause_resume_button.grab_focus()


func _on_volume_changed(value: float, bus_name: String) -> void:
	AudioManager.set_bus_linear(bus_name, value)


func _play_hover() -> void:
	AudioManager.play_ui("hover")


func _build_toast() -> Control:
	var holder := CenterContainer.new()
	holder.name = "Toast"
	holder.anchor_left = 0.0
	holder.anchor_right = 1.0
	holder.anchor_top = 0.0
	holder.anchor_bottom = 0.0
	holder.offset_left = 250.0
	holder.offset_right = -250.0
	holder.offset_top = 172.0
	holder.offset_bottom = 220.0
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.modulate = Color(1.0, 1.0, 1.0, 0.0)
	toast_root = holder

	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.022, 0.068, 0.085, 0.9)
	style.border_color = Color(0.9, 0.77, 0.46, 0.42)
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 9.0
	style.content_margin_bottom = 9.0
	style.shadow_color = Color(0.0, 0.02, 0.03, 0.28)
	style.shadow_size = 16
	style.shadow_offset = Vector2(0.0, 6.0)
	panel.add_theme_stylebox_override("panel", style)
	holder.add_child(panel)

	toast = _hud_label("", 14, Color(0.96, 0.91, 0.78), 500)
	toast.name = "ToastLabel"
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(toast)
	return holder


func _build_beginner_tip() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "BeginnerTip"
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.0
	panel.anchor_bottom = 0.0
	panel.offset_left = -198.0
	panel.offset_right = 198.0
	panel.offset_top = 28.0
	panel.offset_bottom = 154.0
	panel.visible = false
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.process_mode = Node.PROCESS_MODE_ALWAYS
	panel.modulate = Color(1.0, 1.0, 1.0, 0.0)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.022, 0.07, 0.09, 0.88)
	style.border_color = Color(0.62, 0.9, 0.95, 0.28)
	style.set_border_width_all(1)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(12.0)
	style.shadow_color = Color(0.0, 0.02, 0.035, 0.24)
	style.shadow_size = 16
	style.shadow_offset = Vector2(0.0, 6.0)
	panel.add_theme_stylebox_override("panel", style)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)

	var title := _hud_label("ПЕРВЫЕ ШАГИ", 10, COLOR_CYAN, 600)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 2)
	rows.custom_minimum_size = Vector2(324.0, 0.0)
	rows.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(rows)
	_add_tip_row(rows, "ЛКМ", "черпать воду из озера")
	_add_tip_row(rows, "E", "у трубы — слить в город")
	_add_tip_row(rows, "B", "магазин улучшений")
	_add_tip_row(rows, "R", "древо развития")

	beginner_tip = panel
	return panel


func _add_tip_row(parent: VBoxContainer, key_text: String, description: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var key_label := _hud_label(key_text, 12, COLOR_CYAN, 600)
	key_label.custom_minimum_size = Vector2(46.0, 0.0)
	key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(key_label)

	var text_label := _hud_label(description, 12, Color(0.8, 0.9, 0.92), 400)
	row.add_child(text_label)

	parent.add_child(row)


func _play_beginner_tip() -> void:
	if beginner_tip == null or not is_instance_valid(beginner_tip):
		return
	_cancel_beginner_tip()
	var sequence := _tip_sequence
	beginner_tip.visible = true
	beginner_tip.modulate = Color(1.0, 1.0, 1.0, 0.0)
	beginner_tip_tween = create_tween()
	beginner_tip_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	beginner_tip_tween.tween_property(beginner_tip, "modulate:a", 1.0, TIP_FADE_IN).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	await get_tree().create_timer(TIP_HOLD, true, false, true).timeout
	if sequence != _tip_sequence or beginner_tip == null or not is_instance_valid(beginner_tip):
		return

	beginner_tip_tween = create_tween()
	beginner_tip_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	beginner_tip_tween.tween_property(beginner_tip, "modulate:a", 0.0, TIP_FADE_OUT).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	beginner_tip_tween.tween_callback(_on_beginner_tip_faded.bind(sequence))


func _on_beginner_tip_faded(sequence: int) -> void:
	if sequence != _tip_sequence:
		return
	if beginner_tip != null and is_instance_valid(beginner_tip):
		beginner_tip.visible = false


func _cancel_beginner_tip() -> void:
	_tip_sequence += 1
	if beginner_tip_tween != null and beginner_tip_tween.is_valid():
		beginner_tip_tween.kill()
	beginner_tip_tween = null
	if beginner_tip != null and is_instance_valid(beginner_tip):
		beginner_tip.visible = false
		beginner_tip.modulate = Color(1.0, 1.0, 1.0, 0.0)


func _build_shop() -> Control:
	var overlay := Control.new()
	overlay.name = "Shop"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.visible = false
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.02, 0.03, 0.05, 0.86)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(dim)

	var panel := PanelContainer.new()
	panel.name = "ShopPanel"
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -350.0
	panel.offset_right = 350.0
	panel.offset_top = -305.0
	panel.offset_bottom = 305.0

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.05, 0.08, 0.12, 0.98)
	panel_style.border_color = Color(0.29, 0.87, 0.96, 0.35)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(20)
	panel_style.set_content_margin_all(22.0)
	panel.add_theme_stylebox_override("panel", panel_style)
	overlay.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	box.add_child(header)

	var title := _make_label("Магазин улучшений", 24, Color(0.9, 0.98, 1.0))
	header.add_child(title)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)

	shop_coins_label = _make_label("Монеты: 0", 16, Color(1.0, 0.86, 0.45))
	header.add_child(shop_coins_label)

	var close := Button.new()
	close.text = "Закрыть"
	close.focus_mode = Control.FOCUS_NONE
	close.add_theme_font_size_override("font_size", 14)
	close.pressed.connect(_on_shop_close_pressed)
	header.add_child(close)

	var subtitle := _make_label("Цена уровня: базовая × 1.15 ^ уровень. Улучшения действуют сразу.", 12, Color(0.6, 0.72, 0.84))
	box.add_child(subtitle)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)

	shop_list = VBoxContainer.new()
	shop_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_list.add_theme_constant_override("separation", 8)
	scroll.add_child(shop_list)

	shop = overlay
	return overlay


func _build_shop_rows(upgrades: Dictionary) -> void:
	var items: Array = upgrades.values()
	items.sort_custom(func(a, b): return int(a.get("branch", 0)) < int(b.get("branch", 0)))
	var last_branch := -1

	for definition in items:
		var upgrade_id := str(definition.get("id", ""))
		if upgrade_id.is_empty():
			continue

		var branch := int(definition.get("branch", 0))
		if branch != last_branch:
			last_branch = branch
			var header := _make_label(_branch_title(branch), 11, Color(0.42, 0.82, 0.88))
			header.add_theme_constant_override("outline_size", 2)
			shop_list.add_child(header)

		var card := PanelContainer.new()
		var card_style := StyleBoxFlat.new()
		card_style.bg_color = Color(0.08, 0.12, 0.18, 0.95)
		card_style.border_color = Color(0.25, 0.55, 0.68, 0.24)
		card_style.set_border_width_all(1)
		card_style.set_corner_radius_all(12)
		card_style.set_content_margin_all(12.0)
		card.add_theme_stylebox_override("panel", card_style)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		card.add_child(row)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 2)
		row.add_child(info)

		var title := _make_label(str(definition.get("title", upgrade_id)), 17, Color(0.88, 0.96, 1.0))
		info.add_child(title)

		var description := _make_label(str(definition.get("description", "")), 12, Color(0.62, 0.74, 0.86))
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_child(description)

		var level_label := _make_label("Уровень 0 / 0", 12, Color(0.55, 0.68, 0.8))
		info.add_child(level_label)

		var buy_box := VBoxContainer.new()
		buy_box.custom_minimum_size = Vector2(140.0, 0.0)
		buy_box.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(buy_box)

		var cost_label := _make_label("0 монет", 14, Color(1.0, 0.86, 0.45))
		cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		buy_box.add_child(cost_label)

		var buy_button := Button.new()
		buy_button.text = "Купить"
		buy_button.focus_mode = Control.FOCUS_NONE
		buy_button.custom_minimum_size = Vector2(140.0, 36.0)
		buy_button.add_theme_font_size_override("font_size", 14)
		buy_button.pressed.connect(_on_buy_pressed.bind(upgrade_id))
		buy_button.mouse_entered.connect(_play_hover)
		buy_box.add_child(buy_button)

		shop_list.add_child(card)
		shop_rows[upgrade_id] = {
			"level": level_label,
			"cost": cost_label,
			"button": buy_button
		}


func refresh_shop(upgrades: Dictionary, levels: Dictionary, coins: int) -> void:
	if shop == null:
		return

	shop_coins_label.text = "Монеты: %s" % _format_int(coins)

	if shop_rows.is_empty():
		_build_shop_rows(upgrades)

	for upgrade_id in shop_rows.keys():
		var definition: Dictionary = upgrades.get(upgrade_id, {})
		var level := int(levels.get(upgrade_id, 0))
		var max_level := int(definition.get("max_level", 0))
		var row: Dictionary = shop_rows[upgrade_id]
		var level_label: Label = row["level"]
		var cost_label: Label = row["cost"]
		var button: Button = row["button"]

		level_label.text = "Уровень %d / %d" % [level, max_level]

		if level >= max_level:
			cost_label.text = "Максимум"
			cost_label.add_theme_color_override("font_color", Color(0.55, 0.7, 0.78))
			button.text = "Куплено"
			button.disabled = true
			button.tooltip_text = "Улучшение прокачано полностью"
		else:
			var cost := int(round(float(definition.get("base_cost", 10)) * pow(float(definition.get("growth", 1.15)), level)))
			cost_label.text = "%s монет" % _format_int(cost)
			var affordable := coins >= cost
			cost_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45) if affordable else Color(1.0, 0.45, 0.42))
			button.text = "Купить"
			button.disabled = not affordable
			button.tooltip_text = "" if affordable else "Не хватает %s монет" % _format_int(cost - coins)


func _branch_title(branch: int) -> String:
	match branch:
		1:
			return "РУЧНОЙ ЗАБОР"
		2:
			return "ВЕДРО И ОБЪЁМ"
		3:
			return "АВТОМАТИЗАЦИЯ"
		4:
			return "ЗАЩИТА ОТ ПОДЛИВА"
		5:
			return "НАХОДКИ"
		_:
			return "УЛУЧШЕНИЯ"


func open_shop() -> void:
	if shop != null:
		shop.visible = true


func close_shop() -> void:
	if shop != null:
		shop.visible = false


func set_interact_prompt(active: bool, text := "E — открыть магазин") -> void:
	if interact_panel == null:
		return
	interact_panel.visible = active
	if active and interact_label != null:
		interact_label.text = text


func set_coins(value: int) -> void:
	_target_coins = maxi(0, value)
	if not _anim_ready:
		_display_coins = float(_target_coins)
		if coins_label != null:
			coins_label.text = _format_int(_target_coins)


func set_bucket(liters: float, capacity: float) -> void:
	if bucket_label != null:
		bucket_label.text = "%s / %s" % [_format_int(liters), _format_int(capacity)]
		var full := liters / maxf(capacity, 0.001) >= 0.999
		bucket_label.add_theme_color_override("font_color", COLOR_AMBER if full else COLOR_TEXT)
	if bucket_progress != null:
		var ratio := clampf(liters / maxf(capacity, 0.001), 0.0, 1.0)
		bucket_progress.value = ratio
		bucket_progress.modulate = Color(1.0, 0.82, 0.42) if ratio >= 0.999 else Color.WHITE


func pulse_bucket() -> void:
	if bucket_label == null:
		return
	bucket_label.modulate = Color(1.0, 0.86, 0.55)
	var tween := create_tween()
	tween.tween_property(bucket_label, "modulate", Color.WHITE, 0.22)


func show_coin_popup(amount: int) -> void:
	if overlay_root == null or amount <= 0:
		return
	var label := _make_label("+%s монет" % _format_int(amount), 22, Color(1.0, 0.88, 0.48))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.anchor_left = 0.5
	label.anchor_right = 0.5
	label.anchor_top = 0.34
	label.anchor_bottom = 0.34
	label.offset_left = -160.0
	label.offset_right = 160.0
	label.offset_top = -16.0
	label.offset_bottom = 32.0
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_root.add_child(label)
	var start_y := label.position.y
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position", Vector2(label.position.x, start_y - 64.0), 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.9)
	tween.chain().tween_callback(label.queue_free)


func set_treasures(collected: int, total: int) -> void:
	if treasure_label == null:
		return
	treasure_label.text = str(maxi(0, collected))
	treasure_label.add_theme_color_override("font_color", COLOR_GREEN if collected >= total else COLOR_TEXT)
	if treasure_total_label != null:
		treasure_total_label.text = "/ %d" % maxi(0, total)
		treasure_total_label.add_theme_color_override("font_color", COLOR_GREEN if collected >= total else COLOR_CYAN)


func set_city(progress: float, target: float, orders: int) -> void:
	_city_progress = maxf(0.0, progress)
	_city_target = maxf(0.0, target)
	_city_orders = maxi(0, orders)
	if city_label != null:
		city_label.text = "%s / %s л · заказов: %d" % [
			_format_int(_city_progress),
			_format_int(_city_target),
			_city_orders
		]


func set_event(title: String, seconds: float) -> void:
	_event_text = title
	_event_seconds = maxf(0.0, seconds)
	_refresh_footer()


func set_level(index: int, total: int, title: String) -> void:
	if level_label != null:
		level_label.text = "ОЗЕРО %02d / %02d" % [maxi(1, index), maxi(1, total)]
	if level_title_label != null:
		level_title_label.text = title if not title.is_empty() else "Озеро"


func show_level_complete(title: String, reward: int, is_last: bool) -> void:
	if level_complete_panel == null:
		return
	level_complete_title.text = "«%s» осушен" % title
	level_complete_desc.text = "Награда: %s монет" % _format_int(reward)
	level_complete_button.text = "Все уровни пройдены" if is_last else "Следующий уровень"
	level_complete_button.disabled = is_last
	level_complete_panel.visible = true
	if level_complete_tween != null and level_complete_tween.is_valid():
		level_complete_tween.kill()
	level_complete_panel.modulate.a = 0.0
	if level_complete_card != null:
		level_complete_card.scale = Vector2(0.94, 0.94)
	level_complete_tween = create_tween()
	level_complete_tween.set_parallel(true)
	level_complete_tween.tween_property(level_complete_panel, "modulate:a", 1.0, 0.22)
	if level_complete_card != null:
		level_complete_tween.tween_property(level_complete_card, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func hide_level_complete() -> void:
	if level_complete_tween != null and level_complete_tween.is_valid():
		level_complete_tween.kill()
	if level_complete_panel != null:
		level_complete_panel.visible = false


func update_stats(liters: float, capacity: float, drained: float, taps: int, depth: float) -> void:
	_target_liters = maxf(0.0, liters)
	_target_drained = maxf(0.0, drained)
	_target_depth = maxf(0.0, depth)
	_target_taps = maxi(0, taps)
	_target_fill = clampf(liters / maxf(capacity, 0.001), 0.0, 1.0)
	if not _anim_ready:
		_anim_ready = true
		_display_liters = _target_liters
		_display_drained = _target_drained
		_display_depth = _target_depth
		_display_coins = float(_target_coins)
		_display_fill = _target_fill
		_apply_counter_labels()


func update_rates(automation_lps: float, refill_lps: float) -> void:
	_automation_rate = maxf(0.0, automation_lps)
	_refill_rate = maxf(0.0, refill_lps)
	_refresh_footer()


func _refresh_footer() -> void:
	if rates_label != null:
		if _automation_rate >= 0.05:
			rates_label.text = "Автооткачка %s л/с" % String.num(_automation_rate, 1).replace(".", ",")
		else:
			rates_label.text = "Автооткачка —"
	if event_label != null:
		if not _event_text.is_empty() and _event_seconds > 0.0:
			event_label.text = "%s · %d с" % [_event_text, int(ceil(_event_seconds))]
			event_label.add_theme_color_override("font_color", COLOR_AMBER)
		elif _refill_rate >= 0.05:
			event_label.text = "Подлив %s л/с" % String.num(_refill_rate, 1).replace(".", ",")
			event_label.add_theme_color_override("font_color", COLOR_CYAN)
		else:
			event_label.text = "Подлив —"
			event_label.add_theme_color_override("font_color", COLOR_MUTED)


func show_toast(text: String) -> void:
	if toast == null or toast_root == null:
		return
	toast.text = text
	toast_root.modulate.a = 1.0
	if toast_tween != null and toast_tween.is_valid():
		toast_tween.kill()
	toast_tween = create_tween()
	toast_tween.tween_interval(1.7)
	toast_tween.tween_property(toast_root, "modulate:a", 0.0, 0.45)


func _on_reset_pressed() -> void:
	AudioManager.play_ui("click")
	reset_requested.emit()


func _on_shop_open_pressed() -> void:
	AudioManager.play_ui("click")
	shop_open_requested.emit()


func _on_shop_close_pressed() -> void:
	AudioManager.play_ui("click")
	shop_close_requested.emit()


func _on_buy_pressed(upgrade_id: String) -> void:
	AudioManager.play_ui("click")
	buy_requested.emit(upgrade_id)


func _on_next_level_pressed() -> void:
	AudioManager.play_ui("click")
	next_level_requested.emit()


func _make_label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("outline_size", 3)
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.5))
	return label


func _format_int(value: float) -> String:
	var number := int(round(value))
	var digits := str(abs(number))
	var result := ""
	var counter := 0
	for index in range(digits.length() - 1, -1, -1):
		result = digits.substr(index, 1) + result
		counter += 1
		if counter % 3 == 0 and index > 0:
			result = " " + result
	if number < 0:
		return "-" + result
	return result
