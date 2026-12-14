class_name BeachDecor
extends Node3D

const RNG_SEED := 12345
const PEBBLE_COUNT := 90
const REED_CLUSTER_COUNT := 14
const DRIFTWOOD_COUNT := 3
const SHELL_COUNT := 10
const SPAWN_ATTEMPTS := 48
const PIPE_POSITION := Vector3(0.0, 0.0, 22.5)
const SHOP_POSITION := Vector3(13.0, 0.0, 29.0)
const PIPE_CLEARANCE := 2.2
const SHOP_CLEARANCE := 6.0

var _rng := RandomNumberGenerator.new()
var _stone_materials: Array[StandardMaterial3D] = []
var _reed_material: StandardMaterial3D
var _wood_material: StandardMaterial3D


func _ready() -> void:
	_rng.seed = RNG_SEED
	_build_materials()
	_spawn_pebbles()
	_spawn_reeds()
	_spawn_driftwood()
	_spawn_shells()


func _build_materials() -> void:
	_stone_materials.clear()
	_stone_materials.append(_make_material(Color(0.5, 0.5, 0.52), 0.95))
	_stone_materials.append(_make_material(Color(0.9, 0.86, 0.72), 0.9))
	_stone_materials.append(_make_material(Color(0.47, 0.36, 0.26), 1.0))
	_reed_material = _make_material(Color(0.32, 0.44, 0.23), 0.9)
	_wood_material = _make_material(Color(0.24, 0.16, 0.1), 0.95)


func _make_material(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.0
	material.roughness = clampf(roughness, 0.9, 1.0)
	return material


func _spawn_pebbles() -> void:
	for index in range(PEBBLE_COUNT):
		var spot := _find_spot(0.1, 3.0)
		if not spot.is_finite():
			continue
		var radius := _rng.randf_range(0.06, 0.22)
		var mesh := SphereMesh.new()
		mesh.radius = radius
		mesh.height = radius * 2.0 * _rng.randf_range(0.35, 0.6)
		mesh.radial_segments = _rng.randi_range(5, 7)
		mesh.rings = _rng.randi_range(2, 3)
		mesh.material = _stone_materials[index % _stone_materials.size()]
		var pebble := MeshInstance3D.new()
		pebble.name = "Pebble%d" % index
		pebble.mesh = mesh
		pebble.position = Vector3(spot.x, _rng.randf_range(0.05, 0.1), spot.z)
		pebble.rotation = Vector3(
			_rng.randf_range(-0.22, 0.22),
			_rng.randf_range(-PI, PI),
			_rng.randf_range(-0.22, 0.22)
		)
		pebble.scale = Vector3(
			_rng.randf_range(0.85, 1.2),
			_rng.randf_range(0.7, 1.0),
			_rng.randf_range(0.85, 1.2)
		)
		add_child(pebble)


func _spawn_reeds() -> void:
	for cluster_index in range(REED_CLUSTER_COUNT):
		var spot := _find_spot(0.15, 1.1)
		if not spot.is_finite():
			continue
		var cluster := Node3D.new()
		cluster.name = "ReedCluster%d" % cluster_index
		cluster.position = Vector3(spot.x, LakeShape.RIM_Y, spot.z)
		cluster.rotation = Vector3(0.0, _rng.randf_range(-PI, PI), 0.0)
		add_child(cluster)
		var stalk_count := _rng.randi_range(3, 5)
		for stalk_index in range(stalk_count):
			var height := _rng.randf_range(0.7, 1.5)
			var radius := _rng.randf_range(0.02, 0.035)
			var mesh := CylinderMesh.new()
			mesh.top_radius = radius * 0.7
			mesh.bottom_radius = radius
			mesh.height = height
			mesh.radial_segments = 5
			mesh.rings = 1
			mesh.material = _reed_material
			var stalk := MeshInstance3D.new()
			stalk.name = "Stalk%d" % stalk_index
			stalk.mesh = mesh
			stalk.position = Vector3(
				_rng.randf_range(-0.13, 0.13),
				height * 0.5,
				_rng.randf_range(-0.13, 0.13)
			)
			stalk.rotation = Vector3(
				_rng.randf_range(-0.12, 0.12),
				_rng.randf_range(-PI, PI),
				_rng.randf_range(-0.12, 0.12)
			)
			cluster.add_child(stalk)


func _spawn_driftwood() -> void:
	for index in range(DRIFTWOOD_COUNT):
		var spot := _find_spot(0.8, 2.4)
		if not spot.is_finite():
			continue
		var length := _rng.randf_range(0.8, 1.4)
		var radius := _rng.randf_range(0.12, 0.2)
		var mesh := CylinderMesh.new()
		mesh.top_radius = radius * 0.85
		mesh.bottom_radius = radius
		mesh.height = length
		mesh.radial_segments = 6
		mesh.rings = 1
		mesh.material = _wood_material
		var log := MeshInstance3D.new()
		log.name = "Driftwood%d" % index
		log.mesh = mesh
		log.position = Vector3(spot.x, radius * 0.82, spot.z)
		log.rotation = Vector3(
			_rng.randf_range(-0.1, 0.1),
			_rng.randf_range(-PI, PI),
			PI * 0.5 + _rng.randf_range(-0.18, 0.18)
		)
		add_child(log)


func _spawn_shells() -> void:
	for index in range(SHELL_COUNT):
		var spot := _find_spot(0.05, 0.5)
		if not spot.is_finite():
			continue
		var radius := _rng.randf_range(0.05, 0.1)
		var mesh := SphereMesh.new()
		mesh.radius = radius
		mesh.height = radius * 2.0 * _rng.randf_range(0.25, 0.4)
		mesh.radial_segments = 6
		mesh.rings = 2
		mesh.material = _stone_materials[1]
		var shell := MeshInstance3D.new()
		shell.name = "Shell%d" % index
		shell.mesh = mesh
		shell.position = Vector3(spot.x, 0.04, spot.z)
		shell.rotation = Vector3(
			_rng.randf_range(-0.15, 0.15),
			_rng.randf_range(-PI, PI),
			_rng.randf_range(-0.15, 0.15)
		)
		shell.scale = Vector3(_rng.randf_range(0.9, 1.15), 1.0, _rng.randf_range(0.9, 1.15))
		add_child(shell)


func _find_spot(min_offset: float, max_offset: float) -> Vector3:
	for _attempt in range(SPAWN_ATTEMPTS):
		var angle := _rng.randf_range(-PI, PI)
		var distance := LakeShape.rim_radius(angle) + _rng.randf_range(min_offset, max_offset)
		var point := Vector3(cos(angle) * distance, LakeShape.RIM_Y, sin(angle) * distance)
		if _is_clear(point):
			return point
	return Vector3(INF, INF, INF)


func _is_clear(point: Vector3) -> bool:
	if _flat_distance(point, PIPE_POSITION) < PIPE_CLEARANCE:
		return false
	if _flat_distance(point, SHOP_POSITION) < SHOP_CLEARANCE:
		return false
	return true


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
