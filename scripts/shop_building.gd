class_name ShopBuilding
extends Node3D

signal near_changed(active: bool)

var player_near := false

var _lanterns: Array[OmniLight3D] = []
var _emblem_pivot: Node3D
var _time := 0.0

var _wood: StandardMaterial3D
var _dark_wood: StandardMaterial3D
var _roof: StandardMaterial3D
var _stone: StandardMaterial3D
var _gold: StandardMaterial3D
var _cream: StandardMaterial3D
var _red: StandardMaterial3D
var _metal: StandardMaterial3D
var _warm_glass: StandardMaterial3D


func _ready() -> void:
	if position.length() > 0.1:
		look_at(Vector3.ZERO, Vector3.UP)
	_build_materials()
	_build_shell()
	_build_roof()
	_build_door()
	_build_windows()
	_build_sign()
	_build_awning()
	_build_lanterns()
	_build_decor()
	_build_collision()
	_build_area()
	_spawn_keeper()


func _process(delta: float) -> void:
	_time += delta
	for lantern in _lanterns:
		lantern.light_energy = 1.25 + sin(_time * 3.0 + lantern.position.x) * 0.12
	if _emblem_pivot != null:
		_emblem_pivot.rotation.y += delta * 1.1


func _build_materials() -> void:
	_wood = _material(Color("6b4a2f"))
	_dark_wood = _material(Color("4a3220"))
	_roof = _material(Color("7a2f2a"))
	_stone = _material(Color("5a5f66"))
	_gold = _material(Color("ffd166"), 0.7)
	_cream = _material(Color("e8d5a8"))
	_red = _material(Color("9b3b32"))
	_metal = _material(Color("8a8f99"), 0.5)
	_warm_glass = _material(Color("ffb35c"), 0.0, Color("ffb35c"), 2.2)


func _material(color: Color, metallic := 0.0, emission := Color.BLACK, energy := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.88
	mat.metallic = metallic
	if energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = energy
	return mat


func _box(size: Vector3, pos: Vector3, material: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	instance.rotation = rot
	add_child(instance)
	return instance


func _cylinder(radius: float, height: float, pos: Vector3, material: Material, segments := 10) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = segments
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	add_child(instance)
	return instance


func _build_shell() -> void:
	_box(Vector3(7.6, 0.5, 5.6), Vector3(0, 0.25, 0), _stone)
	_box(Vector3(7.0, 3.2, 5.0), Vector3(0, 2.0, 0), _wood)
	for x in [-3.45, 3.45]:
		for z in [-2.45, 2.45]:
			_box(Vector3(0.2, 3.2, 0.2), Vector3(x, 2.0, z), _dark_wood)
	_box(Vector3(7.1, 0.18, 5.1), Vector3(0, 3.55, 0), _dark_wood)


func _build_roof() -> void:
	var roof_mesh := PrismMesh.new()
	roof_mesh.size = Vector3(7.9, 1.8, 5.9)
	roof_mesh.left_to_right = 0.5
	var roof := MeshInstance3D.new()
	roof.mesh = roof_mesh
	roof.material_override = _roof
	roof.position = Vector3(0, 4.45, 0)
	add_child(roof)

	_box(Vector3(0.18, 0.12, 5.95), Vector3(0, 5.36, 0), _dark_wood)

	var slope_length := sqrt(3.95 * 3.95 + 1.8 * 1.8)
	var slope_angle := atan2(1.8, 3.95)
	_box(Vector3(slope_length, 0.1, 0.12), Vector3(-1.975, 4.45, -2.96), _dark_wood, Vector3(0, 0, slope_angle))
	_box(Vector3(slope_length, 0.1, 0.12), Vector3(1.975, 4.45, -2.96), _dark_wood, Vector3(0, 0, -slope_angle))

	_box(Vector3(0.75, 1.7, 0.75), Vector3(2.1, 5.25, 1.1), _stone)
	_box(Vector3(0.95, 0.16, 0.95), Vector3(2.1, 6.08, 1.1), _dark_wood)


func _build_door() -> void:
	_box(Vector3(1.5, 2.5, 0.14), Vector3(0, 1.65, -2.56), _dark_wood)
	for x in [-0.82, 0.82]:
		_box(Vector3(0.12, 2.7, 0.18), Vector3(x, 1.35, -2.56), _wood)
	_box(Vector3(1.9, 0.16, 0.2), Vector3(0, 2.75, -2.56), _wood)
	_box(Vector3(1.32, 0.09, 0.16), Vector3(0, 1.0, -2.54), _wood)
	_box(Vector3(1.32, 0.09, 0.16), Vector3(0, 2.1, -2.54), _wood)

	var handle := SphereMesh.new()
	handle.radius = 0.065
	handle.height = 0.13
	handle.radial_segments = 10
	handle.rings = 5
	var handle_instance := MeshInstance3D.new()
	handle_instance.mesh = handle
	handle_instance.material_override = _gold
	handle_instance.position = Vector3(0.45, 1.45, -2.68)
	add_child(handle_instance)

	_box(Vector3(3.0, 0.18, 1.0), Vector3(0, 0.09, -3.0), _stone)


func _build_windows() -> void:
	for x in [-2.2, 2.2]:
		_box(Vector3(1.12, 1.12, 0.06), Vector3(x, 2.15, -2.59), _warm_glass)
		_box(Vector3(1.3, 0.09, 0.1), Vector3(x, 2.74, -2.62), _dark_wood)
		_box(Vector3(1.3, 0.09, 0.1), Vector3(x, 1.56, -2.62), _dark_wood)
		_box(Vector3(0.09, 1.3, 0.1), Vector3(x - 0.6, 2.15, -2.62), _dark_wood)
		_box(Vector3(0.09, 1.3, 0.1), Vector3(x + 0.6, 2.15, -2.62), _dark_wood)
		_box(Vector3(0.06, 1.12, 0.08), Vector3(x, 2.15, -2.64), _dark_wood)
		_box(Vector3(1.12, 0.06, 0.08), Vector3(x, 2.15, -2.64), _dark_wood)


func _build_sign() -> void:
	_box(Vector3(3.6, 0.9, 0.12), Vector3(0, 3.72, -3.06), _dark_wood)
	_box(Vector3(3.7, 0.1, 0.16), Vector3(0, 4.2, -3.06), _gold)
	_box(Vector3(3.7, 0.1, 0.16), Vector3(0, 3.24, -3.06), _gold)

	var label := Label3D.new()
	label.text = "МАГАЗИН"
	label.font_size = 64
	label.pixel_size = 0.0055
	label.modulate = Color("ffd166")
	label.outline_modulate = Color("2a1b0e")
	label.outline_size = 12
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.position = Vector3(0, 3.72, -3.12)
	label.rotation.y = PI
	add_child(label)

	_emblem_pivot = Node3D.new()
	_emblem_pivot.position = Vector3(0, 4.55, -3.08)
	add_child(_emblem_pivot)

	var coin_mesh := CylinderMesh.new()
	coin_mesh.top_radius = 0.28
	coin_mesh.bottom_radius = 0.28
	coin_mesh.height = 0.06
	coin_mesh.radial_segments = 18
	var coin := MeshInstance3D.new()
	coin.mesh = coin_mesh
	coin.material_override = _gold
	coin.rotation.x = PI * 0.5
	_emblem_pivot.add_child(coin)


func _build_awning() -> void:
	var strip_width := 1.0
	for index in range(5):
		var material := _red if index % 2 == 0 else _cream
		var x := -2.0 + strip_width * float(index)
		_box(Vector3(0.98, 0.1, 1.7), Vector3(x, 3.12, -3.05), material, Vector3(-0.3, 0, 0))
	_box(Vector3(5.2, 0.12, 0.12), Vector3(0, 3.3, -2.58), _dark_wood)


func _build_lanterns() -> void:
	for x in [-2.9, 2.9]:
		_cylinder(0.06, 2.4, Vector3(x, 1.2, -3.0), _dark_wood, 8)
		_cylinder(0.12, 0.14, Vector3(x, 2.39, -3.0), _dark_wood, 8)

		var lamp_mesh := SphereMesh.new()
		lamp_mesh.radius = 0.16
		lamp_mesh.height = 0.32
		lamp_mesh.radial_segments = 10
		lamp_mesh.rings = 5
		var lamp := MeshInstance3D.new()
		lamp.mesh = lamp_mesh
		lamp.material_override = _warm_glass
		lamp.position = Vector3(x, 2.52, -3.0)
		add_child(lamp)

		var light := OmniLight3D.new()
		light.position = Vector3(x, 2.52, -3.0)
		light.light_color = Color(1.0, 0.72, 0.4)
		light.light_energy = 1.25
		light.omni_range = 7.0
		add_child(light)
		_lanterns.append(light)


func _build_decor() -> void:
	for barrel_data in [
		{"pos": Vector3(3.3, 0.375, -2.1), "radius": 0.32, "height": 0.75},
		{"pos": Vector3(4.0, 0.32, -1.2), "radius": 0.28, "height": 0.64}
	]:
		var pos: Vector3 = barrel_data["pos"]
		var radius: float = barrel_data["radius"]
		var height: float = barrel_data["height"]
		_cylinder(radius, height, pos, _wood, 12)
		_cylinder(radius + 0.02, 0.06, pos + Vector3(0, -height * 0.25, 0), _metal, 12)
		_cylinder(radius + 0.02, 0.06, pos + Vector3(0, height * 0.25, 0), _metal, 12)

	_box(Vector3(0.72, 0.7, 0.72), Vector3(-3.2, 0.35, -2.35), _wood, Vector3(0, 0.2, 0))
	_box(Vector3(0.62, 0.6, 0.62), Vector3(-3.9, 0.3, -1.55), _wood, Vector3(0, -0.35, 0))
	_box(Vector3(0.74, 0.08, 0.74), Vector3(-3.2, 0.72, -2.35), _dark_wood, Vector3(0, 0.2, 0))


func _build_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "ShopCollision"
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(7.4, 4.2, 5.4)
	collision.shape = shape
	collision.position.y = 2.1
	body.add_child(collision)
	add_child(body)


func _build_area() -> void:
	var area := Area3D.new()
	area.name = "ShopInteraction"
	area.monitoring = true
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(4.0, 3.0, 2.6)
	collision.shape = shape
	collision.position = Vector3(0, 1.5, -4.0)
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


func _spawn_keeper() -> void:
	if not ResourceLoader.exists("res://scripts/shop_keeper.gd"):
		return
	var keeper_script: Script = load("res://scripts/shop_keeper.gd")
	if keeper_script == null:
		return
	var keeper: Node3D = keeper_script.new()
	keeper.position = Vector3(3.0, 0.0, -3.6)
	add_child(keeper)
