class_name CityPipeline
extends Node3D

const PIPE_START_Z := 23.5
const PIPE_END_Z := 56.0
const PIPE_Y := 0.9
const FLOW_LENGTH := PIPE_END_Z - PIPE_START_Z

var _flow_time := 0.0
var _flow_phase := 0.0
var _flow_nodes: Array[MeshInstance3D] = []
var _rng := RandomNumberGenerator.new()

var _metal: StandardMaterial3D
var _dark_metal: StandardMaterial3D
var _rust: StandardMaterial3D
var _asphalt: StandardMaterial3D
var _concrete: StandardMaterial3D
var _flow_material: StandardMaterial3D
var _window_material: StandardMaterial3D
var _building_materials: Array[StandardMaterial3D] = []


func _ready() -> void:
	_rng.seed = 4242
	_build_materials()
	_build_road()
	_build_pipeline()
	_build_city()
	_build_flow()
	set_process(true)


func _process(delta: float) -> void:
	if _flow_time <= 0.0:
		return
	_flow_time -= delta
	_flow_phase += delta * 8.0
	for index in range(_flow_nodes.size()):
		var node := _flow_nodes[index]
		var offset := float(index) / float(_flow_nodes.size()) * FLOW_LENGTH
		var z := PIPE_START_Z + fposmod(_flow_phase + offset, FLOW_LENGTH)
		node.position.z = z
		node.visible = true
		node.scale = Vector3.ONE * clampf(_flow_time * 1.4, 0.2, 1.0)
	if _flow_time <= 0.0:
		for node in _flow_nodes:
			node.visible = false


func play_flow() -> void:
	_flow_time = 2.5
	_flow_phase = 0.0
	for node in _flow_nodes:
		node.visible = true


func _build_materials() -> void:
	_metal = _material(Color("46505a"), 0.55, 0.5)
	_dark_metal = _material(Color("2b3238"), 0.5, 0.6)
	_rust = _material(Color("7a452f"), 0.1, 0.9)
	_asphalt = _material(Color("3a3d42"), 0.0, 1.0)
	_concrete = _material(Color("8b8f92"), 0.0, 0.95)
	_flow_material = _material(Color("59d8ff"), 0.0, 0.2, Color("59d8ff"), 3.5)
	_window_material = _material(Color("ffcf7a"), 0.0, 0.5, Color("ffcf7a"), 2.0)
	_building_materials = [
		_material(Color("5b6470"), 0.0, 0.9),
		_material(Color("6d6458"), 0.0, 0.9),
		_material(Color("4d5560"), 0.0, 0.9),
		_material(Color("766b5d"), 0.0, 0.9)
	]


func _material(color: Color, metallic: float, roughness: float,
		emission := Color.BLACK, energy := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = roughness
	if energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = energy
	return mat


func _build_road() -> void:
	_box(Vector3(3.0, 0.08, 34.0), Vector3(0, 0.04, 40.0), _asphalt)
	_box(Vector3(44.0, 0.08, 22.0), Vector3(0, 0.04, 66.0), _asphalt)


func _build_pipeline() -> void:
	var segment_length := 6.0
	var z := PIPE_START_Z + segment_length * 0.5
	while z < PIPE_END_Z:
		var pipe := _cylinder(0.28, segment_length, Vector3(0, PIPE_Y, z), _metal, 10)
		pipe.rotation.x = PI * 0.5
		_torus(0.36, 0.46, Vector3(0, PIPE_Y, z), _dark_metal)
		_box(Vector3(0.4, PIPE_Y, 0.4), Vector3(0, PIPE_Y * 0.5, z), _concrete)
		_box(Vector3(1.0, 0.16, 0.4), Vector3(0, PIPE_Y - 0.2, z), _dark_metal)
		z += segment_length
	_torus(0.36, 0.46, Vector3(0, PIPE_Y, PIPE_END_Z), _dark_metal)


func _build_city() -> void:
	for index in range(13):
		var width := _rng.randf_range(3.0, 6.5)
		var depth := _rng.randf_range(3.0, 6.0)
		var height := _rng.randf_range(4.0, 11.0)
		var x := _rng.randf_range(-18.0, 18.0)
		var z := _rng.randf_range(59.0, 74.0)
		var material := _building_materials[index % _building_materials.size()]
		_box(Vector3(width, height, depth), Vector3(x, height * 0.5, z), material)
		_add_collision_box(Vector3(width, height, depth), Vector3(x, height * 0.5, z))
		_box(Vector3(width + 0.25, 0.25, depth + 0.25), Vector3(x, height + 0.12, z), _dark_metal)

		var front_z := z - depth * 0.5 - 0.03
		var window_count := _rng.randi_range(3, 6)
		for window_index in range(window_count):
			var wx := x + _rng.randf_range(-width * 0.32, width * 0.32)
			var wy := _rng.randf_range(1.2, maxf(1.4, height - 1.0))
			_box(Vector3(0.5, 0.6, 0.06), Vector3(wx, wy, front_z), _window_material)

		var light := OmniLight3D.new()
		light.position = Vector3(x, 2.0, front_z - 1.0)
		light.light_color = Color(1.0, 0.78, 0.5)
		light.light_energy = 0.7
		light.omni_range = 7.0
		add_child(light)

	_build_water_tower()

	var label := Label3D.new()
	label.text = "ГОРОД"
	label.font_size = 72
	label.pixel_size = 0.012
	label.modulate = Color("ffe0a3")
	label.outline_modulate = Color("241708")
	label.outline_size = 10
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position = Vector3(0, 12.5, 57.0)
	label.rotation.y = PI
	add_child(label)


func _build_water_tower() -> void:
	var base := Vector3(6, 0, 58)
	for x in [-0.7, 0.7]:
		for z in [-0.7, 0.7]:
			_cylinder(0.1, 5.0, base + Vector3(x, 2.5, z), _metal, 8)
	_cylinder(1.6, 2.2, base + Vector3(0, 6.0, 0), _metal, 14)
	_cylinder(1.7, 0.18, base + Vector3(0, 7.15, 0), _dark_metal, 14)
	var roof := CylinderMesh.new()
	roof.top_radius = 0.0
	roof.bottom_radius = 1.75
	roof.height = 1.0
	roof.radial_segments = 14
	var roof_instance := MeshInstance3D.new()
	roof_instance.mesh = roof
	roof_instance.material_override = _rust
	roof_instance.position = base + Vector3(0, 7.75, 0)
	add_child(roof_instance)
	_add_collision_box(Vector3(3.4, 7.4, 3.4), base + Vector3(0, 3.7, 0))


func _build_flow() -> void:
	for index in range(14):
		var mesh := SphereMesh.new()
		mesh.radius = 0.17
		mesh.height = 0.34
		mesh.radial_segments = 8
		mesh.rings = 4
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = _flow_material
		node.position = Vector3(0, PIPE_Y + 0.08, PIPE_START_Z)
		node.visible = false
		add_child(node)
		_flow_nodes.append(node)


func _add_collision_box(size: Vector3, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	body.position = pos
	add_child(body)


func _box(size: Vector3, pos: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	add_child(instance)
	return instance


func _cylinder(radius: float, height: float, pos: Vector3, material: Material, segments := 10) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	add_child(instance)
	return instance


func _torus(inner: float, outer: float, pos: Vector3, material: Material) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 20
	mesh.ring_segments = 8
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	add_child(instance)
	return instance
