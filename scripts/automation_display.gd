class_name AutomationDisplay
extends Node3D

## Визуализация автоматизации: цепочка «ведро → желоб → колесо → насос → комплекс»
## выставлена по дуге левого берега (песчаная полоса за кромкой воды), каждое
## звено развёрнуто лицом к озеру. Центр обзора от спавна (6, 0.1, 26) — на север,
## механизмы уходят влево и вглубь берега, кадр не перекрывают.

const SPAWN_HINT := Vector3(6.0, 0.1, 26.0)

const POS_BUCKET := Vector3(13.2, 0.0, 21.6)
const POS_CHUTE := Vector3(16.4, 0.0, 21.6)
const POS_WHEEL := Vector3(19.4, 0.0, 21.6)
const POS_PUMP := Vector3(22.2, 0.0, 21.6)
const POS_COMPLEX := Vector3(25.0, 0.0, 21.6)

const YAW_BUCKET := 0.0
const YAW_CHUTE := 0.0
const YAW_WHEEL := 0.0
const YAW_PUMP := 0.0
const YAW_COMPLEX := 0.0

var level := 0
var _time := 0.0

var _bucket_root: Node3D
var _chute_root: Node3D
var _wheel_root: Node3D
var _pump_root: Node3D
var _complex_root: Node3D

var _bucket: Node3D
var _wheel: Node3D
var _pump_arm: Node3D
var _pump_jet: Node3D
var _chute_water: MeshInstance3D
var _wheel_water: MeshInstance3D
var _complex_water: Array[MeshInstance3D] = []
var _chute_streaks: Array[MeshInstance3D] = []
var _flow_root: Node3D
var _flow_drops: Array[MeshInstance3D] = []

var _wood: StandardMaterial3D
var _wood_dark: StandardMaterial3D
var _metal: StandardMaterial3D
var _rust: StandardMaterial3D
var _water: StandardMaterial3D
var _water_deep: StandardMaterial3D
var _gold: StandardMaterial3D
var _rope: StandardMaterial3D


func _ready() -> void:
	_make_materials()
	_build_bucket()
	_build_chute()
	_build_wheel()
	_build_pump()
	_build_complex()
	_build_flow()
	set_level(0)


func _process(delta: float) -> void:
	_time += delta

	if _wheel_root != null and _wheel_root.visible and _wheel != null:
		_wheel.rotation.z -= delta * 1.6
		if _wheel_water != null:
			_wheel_water.position.y = 0.26 + sin(_time * 3.1) * 0.015

	if _bucket_root != null and _bucket_root.visible and _bucket != null:
		_bucket.position.y = 1.32 + sin(_time * 1.7) * 0.22
		_bucket.rotation.z = sin(_time * 1.7 + 0.6) * 0.08

	if _chute_water != null and _chute_root != null and _chute_root.visible:
		_chute_water.position.y = 0.9 + sin(_time * 2.3) * 0.012
	if _chute_root != null and _chute_root.visible:
		for index in range(_chute_streaks.size()):
			var streak := _chute_streaks[index]
			if streak != null:
				streak.position.x = -1.3 + fmod(_time * 0.9 + float(index) * 0.8, 2.6)

	if _flow_root != null and _flow_root.visible:
		for index in range(_flow_drops.size()):
			var drop := _flow_drops[index]
			if drop != null:
				drop.position.x = 12.4 + fmod(_time * 1.35 + float(index) * 0.74, 14.0)

	if _pump_root != null and _pump_root.visible and _pump_arm != null:
		_pump_arm.rotation.z = sin(_time * 2.4) * 0.38
		if _pump_jet != null:
			var pulse := 0.75 + absf(sin(_time * 2.4)) * 0.35
			_pump_jet.scale = Vector3(0.9, pulse, 0.9)

	if _complex_root != null and _complex_root.visible:
		for index in range(_complex_water.size()):
			var disc := _complex_water[index]
			if disc != null:
				disc.position.y = _complex_water_level(index) + sin(_time * 1.9 + float(index) * 1.3) * 0.02


func _complex_water_level(index: int) -> float:
	return 0.86 + 0.22 * float(index)


func set_level(value: int) -> void:
	level = maxi(0, value)
	if _bucket_root != null:
		_bucket_root.visible = level >= 1
	if _chute_root != null:
		_chute_root.visible = level >= 2
	if _wheel_root != null:
		_wheel_root.visible = level >= 3
	if _pump_root != null:
		_pump_root.visible = level >= 5
	if _complex_root != null:
		_complex_root.visible = level >= 8
	if _flow_root != null:
		_flow_root.visible = level >= 2


func _make_materials() -> void:
	_wood = _material(Color(0.38, 0.25, 0.14), 0.0, 0.85)
	_wood_dark = _material(Color(0.24, 0.15, 0.08), 0.0, 0.9)
	_metal = _material(Color(0.44, 0.49, 0.53), 0.7, 0.34)
	_rust = _material(Color(0.47, 0.24, 0.13), 0.15, 0.86)
	_gold = _material(Color(0.88, 0.68, 0.24), 0.8, 0.24)
	_rope = _material(Color(0.56, 0.46, 0.3), 0.0, 0.95)
	_water = _material(Color(0.2, 0.62, 0.8), 0.12, 0.12)
	_water.emission_enabled = true
	_water.emission = Color(0.12, 0.5, 0.68)
	_water.emission_energy_multiplier = 0.45
	_water_deep = _material(Color(0.11, 0.4, 0.58), 0.1, 0.1)
	_water_deep.emission_enabled = true
	_water_deep.emission = Color(0.07, 0.32, 0.48)
	_water_deep.emission_energy_multiplier = 0.4


func _material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material


func _box(parent: Node3D, size: Vector3, position: Vector3, material: Material, rotation := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	instance.rotation = rotation
	parent.add_child(instance)
	return instance


func _cylinder(parent: Node3D, radius: float, height: float, position: Vector3, material: Material, rotation := Vector3.ZERO) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	instance.rotation = rotation
	parent.add_child(instance)
	return instance


func _ring(parent: Node3D, inner: float, outer: float, position: Vector3, material: Material, rotation := Vector3.ZERO) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 16
	mesh.ring_segments = 6
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	instance.rotation = rotation
	parent.add_child(instance)
	return instance


func _make_root(node_name: String, position: Vector3, yaw_degrees: float) -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	root.position = position
	root.rotation.y = deg_to_rad(yaw_degrees)
	add_child(root)
	return root


func _build_bucket() -> void:
	_bucket_root = _make_root("AutomationBucket", POS_BUCKET, YAW_BUCKET)

	# Основание и стойка журавля.
	_box(_bucket_root, Vector3(1.9, 0.14, 1.1), Vector3(0.0, 0.07, 0.0), _wood_dark)
	_box(_bucket_root, Vector3(0.26, 2.0, 0.26), Vector3(-0.62, 1.0, 0.0), _wood)
	_box(_bucket_root, Vector3(0.5, 0.12, 0.12), Vector3(-0.62, 2.0, 0.0), _wood_dark)

	# Стрела с противовесом.
	_box(_bucket_root, Vector3(2.5, 0.13, 0.13), Vector3(0.34, 2.05, 0.0), _wood, Vector3(0.0, 0.0, deg_to_rad(-6.0)))
	_box(_bucket_root, Vector3(0.42, 0.42, 0.42), Vector3(-0.92, 1.92, 0.0), _rust)

	# Ведро на верёвке над песчаной полосой.
	_bucket = Node3D.new()
	_bucket.name = "Bucket"
	_bucket.position = Vector3(1.3, 1.32, 0.0)
	_bucket_root.add_child(_bucket)
	_cylinder(_bucket, 0.36, 0.52, Vector3(0.0, 0.0, 0.0), _rust)
	_cylinder(_bucket, 0.4, 0.07, Vector3(0.0, 0.27, 0.0), _metal)
	_cylinder(_bucket, 0.31, 0.05, Vector3(0.0, 0.29, 0.0), _water)
	_cylinder(_bucket, 0.025, 0.62, Vector3(0.0, 0.6, 0.0), _rope)
	_ring(_bucket, 0.34, 0.37, Vector3(0.0, 0.12, 0.0), _metal)

	# Канавка под ведром с водой.
	_box(_bucket_root, Vector3(1.5, 0.1, 0.9), Vector3(1.25, 0.05, 0.0), _wood_dark)
	_box(_bucket_root, Vector3(1.3, 0.06, 0.7), Vector3(1.25, 0.11, 0.0), _water_deep)
	_cylinder(_bucket, 0.08, 0.95, Vector3(0.0, -0.73, 0.0), _water)


func _build_chute() -> void:
	_chute_root = _make_root("AutomationChute", POS_CHUTE, YAW_CHUTE)

	var tilt := deg_to_rad(-7.0)

	# Три опоры разной высоты — лоток наклонён в сторону колеса.
	for entry in [[-1.9, 0.62], [0.0, 0.78], [1.9, 0.94]]:
		var x: float = entry[0]
		var top: float = entry[1]
		_box(_chute_root, Vector3(0.18, top, 0.2), Vector3(x, top * 0.5, 0.0), _wood_dark)
		_box(_chute_root, Vector3(0.42, 0.09, 0.72), Vector3(x, 0.045, 0.0), _wood_dark)

	# Корыто.
	_box(_chute_root, Vector3(4.4, 0.14, 0.86), Vector3(0.0, 0.78, 0.0), _wood, Vector3(0.0, 0.0, tilt))
	_box(_chute_root, Vector3(4.4, 0.3, 0.1), Vector3(0.0, 0.96, 0.43), _wood, Vector3(0.0, 0.0, tilt))
	_box(_chute_root, Vector3(4.4, 0.3, 0.1), Vector3(0.0, 0.96, -0.43), _wood, Vector3(0.0, 0.0, tilt))

	# Вода в лотке — читаемая голубая полоса.
	_chute_water = _box(_chute_root, Vector3(4.15, 0.08, 0.68), Vector3(0.0, 0.9, 0.0), _water, Vector3(0.0, 0.0, tilt))
	for index in range(3):
		var streak := _box(_chute_root, Vector3(0.5, 0.03, 0.5), Vector3(-1.3 + float(index) * 1.3, 0.95, 0.0), _water_deep, Vector3(0.0, 0.0, tilt))
		streak.name = "ChuteStreak%d" % index
		_chute_streaks.append(streak)


func _build_wheel() -> void:
	_wheel_root = _make_root("AutomationWheel", POS_WHEEL, YAW_WHEEL)

	# Рама.
	_box(_wheel_root, Vector3(2.5, 0.14, 1.3), Vector3(0.0, 0.07, 0.0), _wood_dark)
	for x in [-1.02, 1.02]:
		_box(_wheel_root, Vector3(0.2, 2.3, 0.2), Vector3(float(x), 1.15, 0.0), _wood)
		_box(_wheel_root, Vector3(0.6, 0.1, 0.6), Vector3(float(x), 0.05, 0.0), _wood_dark)
	_box(_wheel_root, Vector3(2.3, 0.14, 0.14), Vector3(0.0, 2.24, 0.0), _wood)

	# Колесо: обод, спицы, лопасти.
	_wheel = Node3D.new()
	_wheel.name = "Wheel"
	_wheel.position = Vector3(0.0, 1.5, 0.0)
	_wheel_root.add_child(_wheel)
	_cylinder(_wheel, 0.2, 0.44, Vector3.ZERO, _metal, Vector3(PI * 0.5, 0.0, 0.0))
	_ring(_wheel, 0.96, 1.06, Vector3.ZERO, _wood, Vector3(PI * 0.5, 0.0, 0.0))
	_ring(_wheel, 0.55, 0.61, Vector3.ZERO, _metal, Vector3(PI * 0.5, 0.0, 0.0))
	for index in range(8):
		var angle := TAU * float(index) / 8.0
		var spoke := _box(
			_wheel,
			Vector3(0.09, 0.92, 0.09),
			Vector3(cos(angle) * 0.52, sin(angle) * 0.52, 0.0),
			_wood_dark
		)
		spoke.rotation.z = angle - PI * 0.5
	for index in range(8):
		var angle := TAU * float(index) / 8.0
		var paddle := _box(
			_wheel,
			Vector3(0.14, 0.5, 0.46),
			Vector3(cos(angle) * 0.98, sin(angle) * 0.98, 0.0),
			_rust
		)
		paddle.rotation.z = angle

	# Подводящий лоток с водой к левой кромке колеса.
	_box(_wheel_root, Vector3(1.5, 0.1, 0.66), Vector3(-1.05, 1.0, 0.0), _wood, Vector3(0.0, 0.0, deg_to_rad(6.0)))
	_box(_wheel_root, Vector3(1.45, 0.07, 0.5), Vector3(-1.05, 1.08, 0.0), _water, Vector3(0.0, 0.0, deg_to_rad(6.0)))

	# Корыто под колесом: вода, в которую заходят лопасти.
	_box(_wheel_root, Vector3(1.9, 0.34, 1.0), Vector3(0.0, 0.17, 0.0), _wood_dark)
	_wheel_water = _box(_wheel_root, Vector3(1.7, 0.08, 0.82), Vector3(0.0, 0.26, 0.0), _water)

	# Струя воды, стекающая с лопастей вниз.
	_box(_wheel_root, Vector3(0.14, 0.62, 0.34), Vector3(-0.72, 0.62, 0.0), _water, Vector3(0.0, 0.0, deg_to_rad(8.0)))


func _build_pump() -> void:
	_pump_root = _make_root("AutomationPump", POS_PUMP, YAW_PUMP)

	_box(_pump_root, Vector3(1.8, 0.14, 1.4), Vector3(0.0, 0.07, 0.0), _wood_dark)
	_cylinder(_pump_root, 0.46, 1.4, Vector3(0.0, 0.84, 0.0), _metal)
	_cylinder(_pump_root, 0.53, 0.1, Vector3(0.0, 1.56, 0.0), _rust)
	_ring(_pump_root, 0.44, 0.5, Vector3(0.0, 0.5, 0.0), _rust)
	_box(_pump_root, Vector3(0.32, 0.3, 0.32), Vector3(0.0, 1.72, 0.0), _metal)

	_pump_arm = Node3D.new()
	_pump_arm.name = "PumpArm"
	_pump_arm.position = Vector3(0.0, 1.5, 0.0)
	_pump_root.add_child(_pump_arm)
	_box(_pump_arm, Vector3(1.9, 0.13, 0.13), Vector3(0.85, 0.0, 0.0), _gold)
	_box(_pump_arm, Vector3(0.14, 0.26, 0.14), Vector3(1.72, -0.12, 0.0), _rust)

	# Выходная труба и струя воды в приёмный лоток.
	_cylinder(_pump_root, 0.13, 1.4, Vector3(1.55, 0.7, 0.0), _rust, Vector3(0.0, 0.0, PI * 0.5))
	_pump_jet = Node3D.new()
	_pump_jet.name = "PumpJet"
	_pump_jet.position = Vector3(1.95, 0.55, 0.0)
	_pump_root.add_child(_pump_jet)
	_box(_pump_jet, Vector3(0.12, 0.5, 0.12), Vector3(0.0, -0.25, 0.0), _water)
	_box(_pump_root, Vector3(1.0, 0.1, 0.8), Vector3(1.85, 0.05, 0.0), _wood_dark)
	_box(_pump_root, Vector3(0.85, 0.07, 0.62), Vector3(1.85, 0.11, 0.0), _water)
	_box(_pump_root, Vector3(1.35, 0.2, 0.5), Vector3(-1.35, 0.24, 0.0), _water_deep)
	_ring(_pump_root, 0.12, 0.17, Vector3(2.26, 0.7, 0.0), _rust, Vector3(0.0, 0.0, PI * 0.5))


func _build_flow() -> void:
	_flow_root = Node3D.new()
	_flow_root.name = "AutomationFlow"
	add_child(_flow_root)

	var start_x := 12.4
	var end_x := 26.4
	var flow_z := 21.6
	var length := end_x - start_x
	var center_x := (start_x + end_x) * 0.5
	_box(_flow_root, Vector3(length, 0.06, 0.44), Vector3(center_x, 0.93, flow_z), _water_deep)
	for index in range(14):
		var drop := _sphere(
			_flow_root,
			0.055,
			Vector3(start_x + length * float(index) / 13.0, 0.99, flow_z),
			_water
		)
		_flow_drops.append(drop)
	_flow_root.visible = false


func _sphere(parent: Node3D, radius: float, position: Vector3, material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 6
	mesh.rings = 3
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	parent.add_child(instance)
	return instance


func _build_complex() -> void:
	_complex_root = _make_root("AutomationComplex", POS_COMPLEX, YAW_COMPLEX)

	_box(_complex_root, Vector3(3.2, 0.16, 1.7), Vector3(0.0, 0.08, 0.0), _wood_dark)
	for index in range(3):
		var x := -1.0 + float(index) * 1.0
		var height := 1.1 + 0.24 * float(index)
		_cylinder(_complex_root, 0.38, height, Vector3(x, 0.16 + height * 0.5, 0.0), _metal)
		_cylinder(_complex_root, 0.43, 0.08, Vector3(x, 0.16 + height, 0.0), _gold)

		var disc := _cylinder(
			_complex_root,
			0.31,
			0.05,
			Vector3(x, _complex_water_level(index), 0.0),
			_water
		)
		disc.name = "ComplexWater%d" % index
		_complex_water.append(disc)

	# Соединительная труба и коллектор.
	_box(_complex_root, Vector3(2.6, 0.16, 0.16), Vector3(0.0, 0.5, 0.52), _rust)
	_cylinder(_complex_root, 0.16, 1.15, Vector3(0.0, 0.6, 0.52), _rust)
	_cylinder(_complex_root, 0.13, 0.5, Vector3(0.0, 1.1, 0.52), _gold)
	_box(_complex_root, Vector3(0.7, 0.1, 0.5), Vector3(0.0, 0.05, 0.95), _wood_dark)
	_box(_complex_root, Vector3(0.6, 0.06, 0.42), Vector3(0.0, 0.1, 0.95), _water_deep)

