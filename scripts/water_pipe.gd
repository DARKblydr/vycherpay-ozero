class_name WaterPipe
extends Node3D

signal near_changed(active: bool)

var player_near := false

var _valve_pivot: Node3D
var _intake_disc: MeshInstance3D
var _valve_tween: Tween
var _disc_tween: Tween

var _metal: StandardMaterial3D
var _dark: StandardMaterial3D
var _rust: StandardMaterial3D
var _yellow: StandardMaterial3D
var _concrete: StandardMaterial3D
var _sign: StandardMaterial3D


func _ready() -> void:
	_build_materials()
	_build_base()
	_build_pump()
	_build_intake()
	_build_valve()
	_build_outlet()
	_build_sign()
	_build_collision()
	_build_area()


func _build_materials() -> void:
	_metal = _material(Color("4b5158"), 0.55, 0.55)
	_dark = _material(Color("262b31"), 0.5, 0.7)
	_rust = _material(Color("8a4b2f"), 0.1, 0.9)
	_yellow = _material(Color("e0b93c"), 0.2, 0.6)
	_concrete = _material(Color("8b8f92"), 0.0, 0.95)
	_sign = _material(Color("1f2429"), 0.3, 0.7)


func _material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = roughness
	return mat


func _build_base() -> void:
	_box(Vector3(3.2, 0.3, 3.2), Vector3(0, 0.15, 0), _concrete)
	_box(Vector3(3.3, 0.08, 3.3), Vector3(0, 0.32, 0), _dark)

	for index in range(4):
		var material := _yellow if index % 2 == 0 else _dark
		_box(Vector3(0.55, 0.03, 0.2), Vector3(-0.9 + 0.6 * float(index), 0.37, -1.45), material)


func _build_pump() -> void:
	_cylinder(0.55, 1.8, Vector3(0, 1.25, 0), _metal, 14)
	_cylinder(0.62, 0.12, Vector3(0, 0.5, 0), _dark, 14)
	_torus(0.52, 0.62, Vector3(0, 0.85, 0), _dark)
	_torus(0.52, 0.62, Vector3(0, 1.55, 0), _dark)
	_box(Vector3(0.9, 0.18, 0.9), Vector3(0, 2.2, 0), _dark)

	for index in range(8):
		var angle := TAU * float(index) / 8.0
		var bolt := SphereMesh.new()
		bolt.radius = 0.05
		bolt.height = 0.1
		bolt.radial_segments = 6
		bolt.rings = 3
		var instance := MeshInstance3D.new()
		instance.mesh = bolt
		instance.material_override = _rust
		instance.position = Vector3(cos(angle) * 0.52, 2.25, sin(angle) * 0.52)
		add_child(instance)


func _build_intake() -> void:
	var pipe := _cylinder(0.22, 1.8, Vector3(0, 0.75, -1.0), _metal, 12)
	pipe.rotation.x = PI * 0.5
	_cylinder(0.3, 0.18, Vector3(0, 0.75, -0.18), _rust, 12)

	var funnel_mesh := CylinderMesh.new()
	funnel_mesh.top_radius = 0.78
	funnel_mesh.bottom_radius = 0.28
	funnel_mesh.height = 0.65
	funnel_mesh.radial_segments = 16
	funnel_mesh.rings = 2
	var funnel := MeshInstance3D.new()
	funnel.mesh = funnel_mesh
	funnel.material_override = _rust
	funnel.position = Vector3(0, 0.75, -2.0)
	funnel.rotation.x = -PI * 0.5
	add_child(funnel)

	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = 0.66
	disc_mesh.bottom_radius = 0.66
	disc_mesh.height = 0.05
	disc_mesh.radial_segments = 16
	_intake_disc = MeshInstance3D.new()
	_intake_disc.mesh = disc_mesh
	_intake_disc.material_override = _dark
	_intake_disc.position = Vector3(0, 0.75, -2.26)
	_intake_disc.rotation.x = PI * 0.5
	add_child(_intake_disc)


func _build_valve() -> void:
	_cylinder(0.16, 1.1, Vector3(0, 1.75, 0.35), _dark, 10)
	_valve_pivot = Node3D.new()
	_valve_pivot.position = Vector3(0, 2.05, 0.35)
	add_child(_valve_pivot)

	_torus(0.38, 0.46, Vector3.ZERO, _yellow, _valve_pivot, true)
	for index in range(4):
		var spoke := _box(Vector3(0.78, 0.05, 0.05), Vector3.ZERO, _yellow, _valve_pivot)
		spoke.rotation.z = PI * 0.25 * float(index)
	_box(Vector3(0.16, 0.16, 0.12), Vector3(0, 0, 0), _rust, _valve_pivot)


func _build_outlet() -> void:
	_cylinder(0.18, 1.0, Vector3(0.62, 1.65, 0.45), _metal, 10)
	var elbow := _cylinder(0.18, 0.7, Vector3(0.62, 2.12, 0.15), _metal, 10)
	elbow.rotation.x = PI * 0.5
	_torus(0.18, 0.23, Vector3(0.62, 1.15, 0.45), _rust)


func _build_sign() -> void:
	_box(Vector3(0.9, 0.4, 0.06), Vector3(0, 1.55, -0.62), _sign)
	var label := Label3D.new()
	label.text = "НАСОС"
	label.font_size = 36
	label.pixel_size = 0.004
	label.modulate = Color("ffd166")
	label.outline_modulate = Color("1a0f08")
	label.outline_size = 8
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.position = Vector3(0, 1.55, -0.66)
	label.rotation.y = PI
	add_child(label)


func _build_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "PipeCollision"
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.5, 2.2, 1.5)
	collision.shape = shape
	collision.position = Vector3(0, 1.1, 0)
	body.add_child(collision)
	add_child(body)


func _build_area() -> void:
	var area := Area3D.new()
	area.name = "PipeInteraction"
	area.monitoring = true
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.6, 2.5, 3.2)
	collision.shape = shape
	collision.position = Vector3(0, 1.2, 1.3)
	area.add_child(collision)
	area.body_entered.connect(_on_body_entered)
	area.body_exited.connect(_on_body_exited)
	add_child(area)


func _on_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D:
		_set_near(true)


func _on_body_exited(body: Node3D) -> void:
	if body is CharacterBody3D:
		_set_near(false)


func _set_near(active: bool) -> void:
	if player_near == active:
		return
	player_near = active
	near_changed.emit(player_near)


func play_intake() -> void:
	if _valve_tween != null and _valve_tween.is_valid():
		_valve_tween.kill()
	_valve_tween = create_tween()
	_valve_pivot.rotation.z = 0.0
	var spin := _valve_tween.tween_property(_valve_pivot, "rotation:z", TAU, 0.55)
	spin.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	if _disc_tween != null and _disc_tween.is_valid():
		_disc_tween.kill()
	_intake_disc.scale = Vector3.ONE
	_disc_tween = create_tween()
	_disc_tween.tween_property(_intake_disc, "scale", Vector3.ONE * 1.3, 0.18)
	_disc_tween.tween_property(_intake_disc, "scale", Vector3.ONE, 0.3)


func _box(size: Vector3, pos: Vector3, material: Material, parent: Node3D = null) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	if parent == null:
		add_child(instance)
	else:
		parent.add_child(instance)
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


func _torus(inner: float, outer: float, pos: Vector3, material: Material,
		parent: Node3D = null, vertical := false) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 24
	mesh.ring_segments = 8
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	if vertical:
		instance.rotation.x = PI * 0.5
	if parent == null:
		add_child(instance)
	else:
		parent.add_child(instance)
	return instance
