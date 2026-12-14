class_name ShopKeeper
extends Node3D

const BREATH_SPEED := 1.5
const BREATH_AMPLITUDE := 0.02
const SWAY_AMPLITUDE := 0.03
const SWAY_SPEED := 0.9

var _materials: Dictionary = {}
var _legs: Node3D
var _body: Node3D
var _head: Node3D
var _hat: Node3D
var _time := 0.0
var _body_base_y := 0.0


func _ready() -> void:
	_build_materials()
	_build_legs()
	_build_body()
	_build_head()
	_build_hat()


func _process(delta: float) -> void:
	_time += delta
	if _body == null:
		return
	_body.position.y = _body_base_y + sin(_time * BREATH_SPEED) * BREATH_AMPLITUDE
	rotation.y = sin(_time * SWAY_SPEED) * SWAY_AMPLITUDE


func _build_materials() -> void:
	_materials["skin"] = _material(Color("d9a06b"))
	_materials["shirt"] = _material(Color("c8b48a"))
	_materials["apron"] = _material(Color("6b4a2f"))
	_materials["trousers"] = _material(Color("3d342b"))
	_materials["hat"] = _material(Color("4a3220"))
	_materials["beard"] = _material(Color("b9b3a8"))
	_materials["leather"] = _material(Color("2a2119"))
	_materials["dark"] = _material(Color("1b1410"))


func _material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	mat.metallic = 0.0
	return mat


func _build_legs() -> void:
	_legs = _group("Legs")

	var boot_size := Vector3(0.22, 0.16, 0.34)
	for side in [-1.0, 1.0]:
		_add_mesh(_legs, "Boot", _box(boot_size), _materials["leather"],
			Vector3(0.16 * side, 0.08, -0.04))
		_add_mesh(_legs, "Leg", _cylinder(0.11, 0.7), _materials["trousers"],
			Vector3(0.16 * side, 0.5, 0))


func _build_body() -> void:
	_body = _group("Body")
	_body_base_y = _body.position.y

	_add_mesh(_body, "Torso", _cylinder(0.28, 0.75), _materials["shirt"],
		Vector3(0, 1.18, 0))
	_add_mesh(_body, "Neck", _cylinder(0.085, 0.12), _materials["skin"],
		Vector3(0, 1.57, 0))

	_add_mesh(_body, "Apron", _box(Vector3(0.5, 0.7, 0.08)), _materials["apron"],
		Vector3(0, 1.0, -0.26))
	_add_mesh(_body, "ApronPocket", _box(Vector3(0.2, 0.18, 0.04)), _materials["apron"],
		Vector3(0, 0.85, -0.31))
	_add_mesh(_body, "ApronStrap", _box(Vector3(0.34, 0.05, 0.06)), _materials["apron"],
		Vector3(0, 1.32, -0.26))

	for side in [-1.0, 1.0]:
		_add_mesh(_body, "Arm", _cylinder(0.08, 0.62), _materials["shirt"],
			Vector3(0.34 * side, 1.2, 0), Vector3(0, 0, 0.12 * side))
		_add_mesh(_body, "Hand", _sphere(0.1, 8, 3), _materials["skin"],
			Vector3(0.38 * side, 0.86, 0))


func _build_head() -> void:
	_head = _group("Head", _body)

	_add_mesh(_head, "Skull", _sphere(0.17, 9, 5), _materials["skin"],
		Vector3(0, 1.75, 0))
	_add_mesh(_head, "Nose", _sphere(0.05, 7, 3), _materials["skin"],
		Vector3(0, 1.74, -0.16))
	for side in [-1.0, 1.0]:
		_add_mesh(_head, "Eye", _sphere(0.025, 6, 3), _materials["dark"],
			Vector3(0.06 * side, 1.79, -0.15))
		_add_mesh(_head, "Ear", _sphere(0.045, 6, 3), _materials["skin"],
			Vector3(0.17 * side, 1.75, 0))

	var beard := _add_mesh(_head, "Beard", _sphere(0.14, 8, 4), _materials["beard"],
		Vector3(0, 1.64, -0.1))
	beard.scale = Vector3(1.0, 0.72, 0.78)


func _build_hat() -> void:
	_hat = _group("Hat", _body)

	_add_mesh(_hat, "Brim", _cylinder(0.28, 0.05, 10, 2), _materials["hat"],
		Vector3(0, 1.9, 0))
	_add_mesh(_hat, "Crown", _cylinder(0.17, 0.2, 9, 2), _materials["hat"],
		Vector3(0, 2.0, 0))
	_add_mesh(_hat, "Band", _cylinder(0.175, 0.04, 9, 2), _materials["dark"],
		Vector3(0, 1.95, 0))


func _group(group_name: String, parent: Node3D = null) -> Node3D:
	var node := Node3D.new()
	node.name = group_name
	if parent == null:
		add_child(node)
	else:
		parent.add_child(node)
	return node


func _add_mesh(parent: Node3D, mesh_name: String, mesh: Mesh, material: Material,
		pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = mesh_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	instance.rotation = rot
	parent.add_child(instance)
	return instance


func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


func _cylinder(radius: float, height: float, segments: int = 8, rings: int = 2) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = rings
	return mesh


func _sphere(radius: float, segments: int = 8, rings: int = 4) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = segments
	mesh.rings = rings
	return mesh
