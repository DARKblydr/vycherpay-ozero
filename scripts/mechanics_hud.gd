class_name MechanicsHud
extends Control

var combo_label: Label
var combo_state_label: Label
var daily_label: Label
var milestone_label: Label
var contract_label: Label
var contract_title_label: Label
var contract_progress: ProgressBar
var ability_label: Label
var ability_state_label: Label
var progress: ProgressBar
var ability_bar: ProgressBar

var _combo_panel: PanelContainer
var _ability_panel: PanelContainer
var _combo_idle_style: StyleBoxFlat
var _combo_hot_style: StyleBoxFlat
var _combo_gold_style: StyleBoxFlat
var _ability_idle_fill: StyleBoxFlat
var _ability_live_fill: StyleBoxFlat
var _fonts: Dictionary = {}
var _combo_mode := -1
var _ability_mode := ""
var _ability_ready := false
var _ui_time := 0.0

const COLOR_TEXT := Color(0.91, 0.97, 0.98, 1.0)
const COLOR_MUTED := Color(0.53, 0.7, 0.75, 1.0)
const COLOR_DIM := Color(0.4, 0.54, 0.59, 1.0)
const COLOR_CYAN := Color(0.44, 0.86, 0.94, 1.0)
const COLOR_AMBER := Color(0.89, 0.76, 0.45, 1.0)
const COLOR_GREEN := Color(0.45, 0.87, 0.68, 1.0)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = _make_theme()
	_build()


func _process(delta: float) -> void:
	_ui_time += delta
	if ability_state_label != null and _ability_ready:
		ability_state_label.modulate.a = 0.74 + 0.26 * (0.5 + 0.5 * sin(_ui_time * 3.4))
	elif ability_state_label != null:
		ability_state_label.modulate.a = 1.0


func _build() -> void:
	_build_ability()
	_build_combo()
	_build_contract()


func _build_ability() -> void:
	var panel := PanelContainer.new()
	panel.name = "AbilityCard"
	panel.anchor_left = 0.0
	panel.anchor_right = 0.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 28.0
	panel.offset_right = 276.0
	panel.offset_top = -100.0
	panel.offset_bottom = -28.0
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var style := _card_style(Color(0.022, 0.07, 0.09, 0.72), Color(0.7, 0.88, 0.92, 0.22), 12)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	_ability_panel = panel

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)

	ability_label = _label("ШТОРМОВОЙ СБРОС", 10, COLOR_MUTED, 600)
	ability_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ability_label.clip_text = true
	row.add_child(ability_label)

	ability_state_label = _label("0%", 11, COLOR_TEXT, 600)
	ability_state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(ability_state_label)

	ability_bar = ProgressBar.new()
	ability_bar.custom_minimum_size = Vector2(0.0, 4.0)
	ability_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ability_bar.show_percentage = false
	ability_bar.max_value = 100.0
	ability_bar.value = 0.0
	ability_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.63, 0.85, 0.9, 0.16)
	background.set_corner_radius_all(2)
	_ability_idle_fill = StyleBoxFlat.new()
	_ability_idle_fill.bg_color = Color(0.87, 0.75, 0.44, 1.0)
	_ability_idle_fill.set_corner_radius_all(2)
	_ability_live_fill = StyleBoxFlat.new()
	_ability_live_fill.bg_color = Color(0.44, 0.88, 0.7, 1.0)
	_ability_live_fill.set_corner_radius_all(2)
	ability_bar.add_theme_stylebox_override("background", background)
	ability_bar.add_theme_stylebox_override("fill", _ability_idle_fill)
	box.add_child(ability_bar)


func _build_combo() -> void:
	var panel := PanelContainer.new()
	panel.name = "ComboPill"
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -190.0
	panel.offset_right = 190.0
	panel.offset_top = -96.0
	panel.offset_bottom = -54.0
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_combo_idle_style = _card_style(Color(0.016, 0.055, 0.072, 0.7), Color(0.69, 0.87, 0.91, 0.22), 21)
	_combo_hot_style = _card_style(Color(0.02, 0.08, 0.1, 0.82), Color(0.45, 0.88, 0.95, 0.5), 21)
	_combo_gold_style = _card_style(Color(0.09, 0.075, 0.045, 0.86), Color(0.9, 0.76, 0.45, 0.65), 21)
	for style in [_combo_idle_style, _combo_hot_style, _combo_gold_style]:
		style.content_margin_left = 18.0
		style.content_margin_right = 18.0
		style.content_margin_top = 8.0
		style.content_margin_bottom = 8.0
	panel.add_theme_stylebox_override("panel", _combo_idle_style)
	add_child(panel)
	_combo_panel = panel

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)

	var caption := _label("СЕРИЯ", 9, COLOR_MUTED, 600)
	row.add_child(caption)

	combo_label = _label("×1,00", 16, COLOR_TEXT, 600)
	combo_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(combo_label)

	combo_state_label = _label("ЗОЛОТОЙ КОВШ · 0/10", 10, COLOR_DIM, 500)
	combo_state_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(combo_state_label)


func _build_contract() -> void:
	var panel := PanelContainer.new()
	panel.name = "ContractCard"
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -264.0
	panel.offset_right = -28.0
	panel.offset_top = -128.0
	panel.offset_bottom = -28.0
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var style := _card_style(Color(0.022, 0.07, 0.082, 0.78), Color(0.87, 0.75, 0.44, 0.3), 12)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 11.0
	style.content_margin_bottom = 11.0
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)

	var caption := _label("КОНТРАКТ ГОРОДА", 9, Color(0.67, 0.55, 0.33), 600)
	box.add_child(caption)

	contract_title_label = _label("Клад на поверхности", 12, Color(0.94, 0.88, 0.74), 500)
	contract_title_label.clip_text = true
	contract_title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.add_child(contract_title_label)

	contract_progress = ProgressBar.new()
	contract_progress.custom_minimum_size = Vector2(0.0, 3.0)
	contract_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contract_progress.show_percentage = false
	contract_progress.max_value = 1.0
	contract_progress.value = 0.0
	contract_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.9, 0.78, 0.5, 0.15)
	background.set_corner_radius_all(2)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.86, 0.73, 0.43, 1.0)
	fill.set_corner_radius_all(2)
	contract_progress.add_theme_stylebox_override("background", background)
	contract_progress.add_theme_stylebox_override("fill", fill)
	box.add_child(contract_progress)

	contract_label = _label("0 / 2 · +200 монет", 10, Color(0.6, 0.68, 0.66), 400)
	contract_label.clip_text = true
	box.add_child(contract_label)


func _make_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font = _font(400)
	theme.default_font_size = 13
	return theme


func _font(weight: int) -> Font:
	if _fonts.has(weight):
		return _fonts[weight]
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Segoe UI", "Inter", "Arial"])
	font.font_weight = weight
	_fonts[weight] = font
	return font


func _label(text: String, font_size: int, color: Color, weight: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", _font(weight))
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("outline_size", 0)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _card_style(bg: Color, border: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.shadow_color = Color(0.0, 0.02, 0.03, 0.22)
	style.shadow_size = 14
	style.shadow_offset = Vector2(0.0, 6.0)
	return style


func update_state(combo: Dictionary, milestone: Dictionary, daily: Dictionary, achievement: Dictionary, ability: Dictionary = {}, contract: Dictionary = {}) -> void:
	var streak := maxi(0, int(combo.get("streak", 0)))
	var multiplier := maxf(1.0, float(combo.get("multiplier", 1.0)))
	var cycle := streak % 10
	var golden := bool(combo.get("golden", false)) or (streak > 0 and cycle == 0)
	var hot := streak >= 2

	combo_label.text = "×%s" % String.num(multiplier, 2).replace(".", ",")
	combo_label.add_theme_color_override("font_color", COLOR_AMBER if golden else COLOR_TEXT)
	if golden:
		combo_state_label.text = "ЗОЛОТО"
		combo_state_label.add_theme_color_override("font_color", COLOR_AMBER)
	else:
		combo_state_label.text = "ЗОЛОТОЙ КОВШ · %d/10" % cycle
		combo_state_label.add_theme_color_override("font_color", COLOR_CYAN if hot else COLOR_DIM)
	_set_combo_mode(2 if golden else (1 if hot else 0))

	var active := bool(ability.get("active", false))
	var ready := bool(ability.get("ready", false))
	var charge := clampf(float(ability.get("charge", 0.0)), 0.0, 1.0)
	_ability_ready = ready
	if active:
		ability_state_label.text = "АКТИВЕН · %d с" % int(ceil(float(ability.get("seconds", 0.0))))
		ability_state_label.add_theme_color_override("font_color", COLOR_GREEN)
		ability_bar.value = 100.0
		_set_ability_mode("active")
	elif ready:
		ability_state_label.text = "ГОТОВ · F"
		ability_state_label.add_theme_color_override("font_color", COLOR_GREEN)
		ability_bar.value = 100.0
		_set_ability_mode("ready")
	else:
		ability_state_label.text = "%d%%" % int(round(charge * 100.0))
		ability_state_label.add_theme_color_override("font_color", COLOR_TEXT)
		ability_bar.value = charge * 100.0
		_set_ability_mode("idle")

	if bool(contract.get("completed", false)):
		contract_title_label.text = "Город доволен"
		contract_label.text = "Все контракты выполнены"
		contract_progress.value = 1.0
	else:
		var title := str(contract.get("title", "Контракт города"))
		var current := float(contract.get("current", 0.0))
		var target := maxf(0.0, float(contract.get("target", 0.0)))
		var reward := int(contract.get("reward", 0))
		var fraction := clampf(float(contract.get("fraction", 0.0)), 0.0, 1.0)
		contract_title_label.text = title
		contract_label.text = "%s / %s · +%s монет" % [_short(current), _short(target), _short(float(reward))]
		contract_progress.value = fraction


func _set_combo_mode(mode: int) -> void:
	if _combo_panel == null or mode == _combo_mode:
		return
	_combo_mode = mode
	if mode == 2:
		_combo_panel.add_theme_stylebox_override("panel", _combo_gold_style)
	elif mode == 1:
		_combo_panel.add_theme_stylebox_override("panel", _combo_hot_style)
	else:
		_combo_panel.add_theme_stylebox_override("panel", _combo_idle_style)


func _set_ability_mode(mode: String) -> void:
	if ability_bar == null or mode == _ability_mode:
		return
	_ability_mode = mode
	ability_bar.add_theme_stylebox_override("fill", _ability_live_fill if mode != "idle" else _ability_idle_fill)


func _short(value: float) -> String:
	if value >= 1000000.0:
		return "%.1fM" % (value / 1000000.0)
	if value >= 1000.0:
		return "%.1fK" % (value / 1000.0)
	return str(int(round(value)))
