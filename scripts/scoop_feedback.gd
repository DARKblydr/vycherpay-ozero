class_name ScoopFeedback
extends Node3D

## Визуальный отклик ручного вычерпывания в точке попадания.
## Самодостаточный узел: создаёт временные MeshInstance3D/Label3D, анимирует их
## Tween'ом и освобождает по завершении. Внешние текстуры и ассеты не нужны —
## только StandardMaterial3D и примитивы. Узел кладётся в сцену один раз
## (например, дочерним к корню уровня); точка point передаётся в глобальных
## координатах и переводится в локальные через to_local().
##
## Пауза: process_mode узла не переопределяется (наследуется от родителя),
## а Tween привязан к узлу эффекта, поэтому при паузе дерева эффекты
## замирают и продолжаются после снятия паузы.

const MAX_ACTIVE := 24
const LABEL_LIFETIME := 0.78

const COLOR_NORMAL := Color(0.38, 0.80, 1.0, 0.95)
const COLOR_GOLDEN := Color(1.0, 0.80, 0.26, 0.98)
const COLOR_CRITICAL := Color(0.88, 0.97, 1.0, 1.0)
const COLOR_CRITICAL_GOLDEN := Color(1.0, 0.92, 0.62, 1.0)

const RING_INNER_RADIUS := 0.42
const RING_OUTER_RADIUS := 0.50
const DROP_GRAVITY := 8.5

var _active: Array[Node3D] = []


## Проигрывает эффект в точке point (глобальные координаты).
## amount — объём в литрах для подписи «+N л»; critical — усиленный
## бело-голубой вариант с «КРИТ!»; golden — золотая палитра.
func play(point: Vector3, amount: float, critical: bool, golden: bool = false) -> void:
	if not is_inside_tree():
		return

	_prune()
	while _active.size() >= MAX_ACTIVE:
		var oldest: Node3D = _active.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()

	var color: Color = COLOR_GOLDEN if golden else COLOR_NORMAL
	if critical:
		color = COLOR_CRITICAL_GOLDEN if golden else COLOR_CRITICAL

	var power := 1.0
	if golden:
		power *= 1.12
	if critical:
		power *= 1.32

	var fx := Node3D.new()
	fx.name = "ScoopFeedbackFx"
	add_child(fx)
	fx.position = to_local(point)
	_active.append(fx)

	var tween := fx.create_tween()
	tween.set_parallel(true)
	_add_rings(fx, tween, color, power)
	_add_drops(fx, tween, color, critical)
	_add_label(fx, tween, color, amount, critical)
	tween.chain().tween_callback(_finish.bind(fx))


## Число эффектов, находящихся в дереве прямо сейчас.
func get_active_count() -> int:
	_prune()
	return _active.size()


func _prune() -> void:
	for i in range(_active.size() - 1, -1, -1):
		var fx: Node3D = _active[i]
		if not is_instance_valid(fx) or fx.is_queued_for_deletion():
			_active.remove_at(i)


func _finish(fx: Node3D) -> void:
	_active.erase(fx)
	if is_instance_valid(fx):
		fx.queue_free()


func _add_rings(fx: Node3D, tween: Tween, color: Color, power: float) -> void:
	for i in range(2):
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = RING_INNER_RADIUS
		torus.outer_radius = RING_OUTER_RADIUS
		torus.rings = 32
		torus.ring_segments = 6
		ring.mesh = torus

		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = Color(color.r, color.g, color.b, 0.92 if i == 0 else 0.58)
		ring.material_override = mat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.position = Vector3(0.0, 0.04 + 0.012 * float(i), 0.0)
		ring.scale = Vector3(0.30, 0.70, 0.30)
		fx.add_child(ring)

		var end_scale: float = 1.9 * power * (0.82 if i == 1 else 1.0)
		var duration: float = 0.58 if i == 0 else 0.66
		var delay: float = 0.0 if i == 0 else 0.10
		tween.tween_property(ring, "scale", Vector3(end_scale, 0.22, end_scale), duration) \
			.set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_property(mat, "albedo_color:a", 0.0, duration) \
			.set_delay(delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _add_drops(fx: Node3D, tween: Tween, color: Color, critical: bool) -> void:
	var count: int = 5 if critical else randi_range(3, 4)
	for i in range(count):
		var drop := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.05 * (1.15 if critical else 1.0)
		sphere.height = sphere.radius * 2.0
		sphere.radial_segments = 12
		sphere.rings = 6
		drop.mesh = sphere

		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = color
		drop.material_override = mat
		drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fx.add_child(drop)

		var angle: float = TAU * float(i) / float(count) + randf_range(-0.35, 0.35)
		var dir := Vector3(cos(angle), 0.0, sin(angle))
		var outward: float = randf_range(0.70, 1.35) * (1.25 if critical else 1.0)
		var start := Vector3(dir.x * 0.16, 0.08, dir.z * 0.16)
		var up_speed: float = randf_range(2.2, 2.9) * (1.12 if critical else 1.0)
		var velocity := Vector3(dir.x * outward, up_speed, dir.z * outward)
		drop.position = start

		var flight: float = 0.44 if critical else 0.40
		tween.tween_method(_step_drop.bind(drop, start, velocity, flight), 0.0, 1.0, flight)
		tween.tween_property(mat, "albedo_color:a", 0.0, 0.16).set_delay(flight - 0.14)
		tween.tween_property(drop, "scale", Vector3.ONE * 0.35, 0.16).set_delay(flight - 0.14)


func _step_drop(t: float, drop: MeshInstance3D, start: Vector3, velocity: Vector3, flight: float) -> void:
	if not is_instance_valid(drop):
		return
	var elapsed: float = t * flight
	drop.position = start + velocity * elapsed + Vector3(0.0, -DROP_GRAVITY, 0.0) * (0.5 * elapsed * elapsed)


func _add_label(fx: Node3D, tween: Tween, color: Color, amount: float, critical: bool) -> void:
	var label := Label3D.new()
	label.text = _format_text(amount, critical)
	label.font_size = 76 if critical else 56
	label.pixel_size = 0.0065
	label.modulate = Color(color.r, color.g, color.b, 1.0)
	label.outline_modulate = Color(0.02, 0.06, 0.10, 0.95)
	label.outline_size = 10 if critical else 8
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.shaded = false
	label.double_sided = true
	label.render_priority = 10
	label.position = Vector3(0.0, 0.60, 0.0)
	label.scale = Vector3.ONE * 0.45
	fx.add_child(label)

	var target_scale: float = 1.14 if critical else 1.0
	var rise: float = 1.25 if critical else 0.95
	tween.tween_property(label, "scale", Vector3.ONE * target_scale, 0.20) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "position", label.position + Vector3(0.0, rise, 0.0), LABEL_LIFETIME) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.26) \
		.set_delay(LABEL_LIFETIME - 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(label, "outline_modulate:a", 0.0, 0.26) \
		.set_delay(LABEL_LIFETIME - 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _format_text(amount: float, critical: bool) -> String:
	var liters: int = int(round(maxf(amount, 0.0)))
	if liters == 0 and amount > 0.0:
		liters = 1
	return ("КРИТ! " if critical else "") + "+%d л" % liters
