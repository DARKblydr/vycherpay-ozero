class_name Lake
extends Node3D

const WATER_GAP := 0.12
const MAX_WATER_RADIUS := LakeShape.RIM_RADIUS

# ===========================================================================
# Батиметрия и кривая «объём — уровень».
#
# Геометрия чаши целиком принадлежит LakeShape (build_basin_mesh,
# lake_floor_height, depth_at): там задана гипсометрия — мелководная полка у
# кромки, свал и котловина, плюс северо-южный уклон NORTH_DEEP_BIAS. Здесь
# этот рельеф не дублируется, а используется как источник истины.
#
# Из рельефа выводятся две таблицы (Level-Area-Volume, как в GLOBathy,
# Sci Data 9:36, 2022; профильный подход — Sci Rep 16:15096, 2026):
#   площадь A(L) = ∮ 0.5 * r_shore(θ, L)² dθ  — по углам,
#   объём    V(L) = ∫ A(L) dL                — трапециями,
#   кромка   scale(L) = max_θ r_shore(θ, L) / rim_radius(θ).
# Уровень воды — горизонтальная плоскость, поэтому масштаб воды один на всё
# озеро: берётся самый широкий берег, и вода гарантированно доходит до суши
# на глубокой (северной) стороне, а на мелкой (южной) излишек уходит под
# рельеф и не виден. Так сохраняются единые water_level / water_scale и
# прежний контракт set_fill / contains_water_point / water_edge_radius.
# ===========================================================================
## Полный уровень воды: на 6 см ниже кромки чаши (как и раньше).
const SURFACE_Y_FULL := LakeShape.RIM_Y - 0.06
## Полная глубина чаши: от дна котловины до полного уровня.
const WATER_DEPTH_RANGE := SURFACE_Y_FULL - LakeShape.FLOOR_Y
## Дискретизация таблиц L-A-V (уровень) и интеграла по углам.
const LUT_STEPS := 96
const ANGLE_SAMPLES := 72
## Итерации бисекции при поиске кромки на заданном уровне.
const SHORE_SEARCH_STEPS := 18
## Запас на дискретизацию по углам: вода чуть шире самой широкой кромки.
const SHORE_MARGIN := 1.004
## Глубина, до которой вдоль кромки строится подводная отмель (полка).
const SHELF_DEPTH := 1.1
## Подъём меша полки над дном чаши, чтобы не было z-fighting.
const SHELF_LIFT := 0.012
const APRON_STEPS := 9

var water: MeshInstance3D
var water_material: ShaderMaterial
var water_normal_texture: NoiseTexture2D
var caustics: MeshInstance3D
var caustics_material: ShaderMaterial
var planar_reflection: PlanarReflection
var bucket: MeshInstance3D
var bucket_tween: Tween
var droplet_mesh: SphereMesh
var droplet_material: StandardMaterial3D
var droplets: Array = []

var water_level := LakeShape.RIM_Y
var water_scale := 1.0

var _level_lut := PackedFloat32Array()
var _volume_lut := PackedFloat32Array()
var _scale_lut := PackedFloat32Array()


func _ready() -> void:
	_build_bathymetry_lut()
	_build_basin()
	_build_sand()
	_build_shore_apron()
	_build_water()
	_build_caustics()
	_build_planar_reflection()
	_build_bucket()
	_build_droplets()
	_build_rocks()
	set_fill(1.0)
	set_process(true)


func _process(delta: float) -> void:
	for index in range(droplets.size() - 1, -1, -1):
		var droplet: Dictionary = droplets[index]
		var node := droplet["node"] as MeshInstance3D
		var velocity: Vector3 = droplet["vel"]
		velocity.y -= 9.8 * delta
		node.position += velocity * delta
		droplet["vel"] = velocity
		droplet["life"] = float(droplet["life"]) - delta
		var life := float(droplet["life"])
		node.scale = Vector3.ONE * clampf(life / 0.75, 0.05, 1.0)
		if life <= 0.0 or node.position.y <= water_level - 0.4:
			node.queue_free()
			droplets.remove_at(index)


func set_fill(fill: float) -> void:
	fill = clampf(fill, 0.0, 1.0)
	var level_t := _level_t_for_fill(fill)
	water_level = LakeShape.FLOOR_Y + WATER_DEPTH_RANGE * level_t
	water_scale = _shore_fraction(level_t)

	if water == null:
		return

	water.visible = fill > 0.002
	water.position.y = water_level
	water.scale = Vector3(water_scale, 1.0, water_scale)
	water_material.set_shader_parameter("fill", fill)
	water_material.set_shader_parameter("wave_height", lerpf(0.05, 0.15, fill))
	_sync_shader_to_fill(fill)
	if caustics != null:
		# Каустика живёт на плоском дне и сжимается вместе с водным пятном,
		# чтобы не «светиться» на обсыхающем дне за кромкой воды.
		caustics.visible = fill > 0.02
		caustics.scale = Vector3(water_scale, 1.0, water_scale)
	if caustics_material != null:
		caustics_material.set_shader_parameter("opacity", lerpf(0.12, 0.52, fill))
	if planar_reflection != null:
		planar_reflection.set_plane(water_level, fill > 0.01)


## Связывает производные параметры шейдера воды (оптика, волны, пена)
## с уровнем заполнения. Значения при fill = 1.0 совпадают с дефолтами
## res://shaders/water.gdshader, поэтому полное озеро выглядит эталонно,
## а по мере осушения вода мутнее, спокойнее и «жестче» по пене.
func _sync_shader_to_fill(fill: float) -> void:
	if water_material == null:
		return
	var wet := clampf(fill, 0.0, 1.0)
	water_material.set_shader_parameter("alpha_shallow", lerpf(0.42, 0.32, wet))
	water_material.set_shader_parameter("absorption_density", lerpf(0.75, 0.45, wet))
	water_material.set_shader_parameter("capillary_strength", lerpf(0.35, 0.60, wet))
	water_material.set_shader_parameter("reflection_strength", lerpf(0.92, 0.85, wet))
	water_material.set_shader_parameter("foam_crest_threshold", lerpf(0.76, 0.68, wet))


func contains_water_point(point: Vector3) -> bool:
	var angle := atan2(point.z, point.x)
	var radius := Vector2(point.x, point.z).length()
	if radius > water_edge_radius(angle) - 0.05:
		return false
	# За кромкой вода может уходить под обсыхающий берег: точка должна быть
	# над затопленным дном, а не над полкой, поднявшейся выше уровня воды.
	return floor_height_at_radius(angle, radius) < water_level - 0.02


func water_edge_radius(angle: float) -> float:
	return LakeShape.rim_radius(angle) * water_scale


## Высота дна чаши в точке (angle, radius) — тонкая обёртка над LakeShape,
## чтобы геймплею было чем проверять «вода или уже берег».
func floor_height_at_radius(angle: float, radius: float) -> float:
	var inner := LakeShape.floor_radius(angle)
	var outer := LakeShape.rim_radius(angle)
	if outer - inner < 0.0001:
		return LakeShape.FLOOR_Y
	var t := clampf((radius - inner) / (outer - inner), 0.0, 1.0)
	return LakeShape.lake_floor_height(angle, t)


## Обратная задача: доля объёма fill -> нормированный уровень z ∈ [0, 1].
## Бисекция по монотонной таблице V(z) плюс линейная интерполяция.
func _level_t_for_fill(fill: float) -> float:
	fill = clampf(fill, 0.0, 1.0)
	if fill <= 0.0:
		return 0.0
	if fill >= 1.0:
		return 1.0
	if _volume_lut.is_empty():
		_build_bathymetry_lut()
	var low := 0
	var high := _volume_lut.size() - 1
	for _step in range(24):
		if high - low <= 1:
			break
		var middle := (low + high) / 2
		if _volume_lut[middle] < fill:
			low = middle
		else:
			high = middle
	var v0 := _volume_lut[low]
	var v1 := _volume_lut[high]
	var z0 := float(low) / float(LUT_STEPS)
	var z1 := float(high) / float(LUT_STEPS)
	if v1 - v0 < 0.000001:
		return z1
	return lerpf(z0, z1, clampf((fill - v0) / (v1 - v0), 0.0, 1.0))


## Нормированный объём воды при уровне level_t (V(1) — полная чаша).
func _volume_fraction(level_t: float) -> float:
	return _lut_value(_volume_lut, level_t)


## Масштаб воды (доля rim_radius) при уровне level_t.
func _shore_fraction(level_t: float) -> float:
	return _lut_value(_scale_lut, level_t)


func _lut_value(lut: PackedFloat32Array, level_t: float) -> float:
	if lut.is_empty():
		_build_bathymetry_lut()
	var scaled := clampf(level_t, 0.0, 1.0) * float(lut.size() - 1)
	var low := int(floor(scaled))
	var high := mini(low + 1, lut.size() - 1)
	return lerpf(lut[low], lut[high], scaled - float(low))


## Кромка чаши на заданном уровне: t, где lake_floor_height(angle, t) = level.
## Высота дна растёт с t, поэтому условия бисекции прямые.
func _shore_t_at_level(angle: float, level: float) -> float:
	var low := 0.0
	var high := 1.0
	for _step in range(SHORE_SEARCH_STEPS):
		var middle := (low + high) * 0.5
		if LakeShape.lake_floor_height(angle, middle) < level:
			low = middle
		else:
			high = middle
	return (low + high) * 0.5


## Строит таблицы L-A-V из текущего рельефа LakeShape. Вызывается один раз
## в _ready; при изменении батиметрии в LakeShape таблицы пересчитываются
## автоматически (нет второй копии профиля в этом скрипте).
func _build_bathymetry_lut() -> void:
	_level_lut.resize(LUT_STEPS + 1)
	_volume_lut.resize(LUT_STEPS + 1)
	_scale_lut.resize(LUT_STEPS + 1)
	var areas := PackedFloat32Array()
	areas.resize(LUT_STEPS + 1)

	var d_angle := TAU / float(ANGLE_SAMPLES)
	for step in range(LUT_STEPS + 1):
		var z := float(step) / float(LUT_STEPS)
		var level := LakeShape.FLOOR_Y + WATER_DEPTH_RANGE * z
		var area := 0.0
		var widest := 0.0
		for index in range(ANGLE_SAMPLES):
			var angle := TAU * (float(index) + 0.5) / float(ANGLE_SAMPLES)
			var t := _shore_t_at_level(angle, level)
			var radius := LakeShape.radius_at(angle, t)
			area += 0.5 * radius * radius * d_angle
			var rim := LakeShape.rim_radius(angle)
			if rim > 0.0001:
				widest = maxf(widest, radius / rim)
		_level_lut[step] = level
		areas[step] = area
		_scale_lut[step] = clampf(widest * SHORE_MARGIN, 0.0, 1.0)

	var volume := 0.0
	_volume_lut[0] = 0.0
	for step in range(1, LUT_STEPS + 1):
		volume += 0.5 * (areas[step - 1] + areas[step]) * (WATER_DEPTH_RANGE / float(LUT_STEPS))
		_volume_lut[step] = volume
	if volume > 0.0001:
		for step in range(1, LUT_STEPS + 1):
			_volume_lut[step] = _volume_lut[step] / volume


func scoop_at(point: Vector3) -> void:
	var surface := Vector3(point.x, water_level, point.z)

	if bucket_tween != null and bucket_tween.is_valid():
		bucket_tween.kill()

	bucket.visible = true
	bucket.position = surface + Vector3(0.0, 3.0, 0.0)
	bucket.rotation = Vector3.ZERO

	bucket_tween = create_tween()
	var dive := bucket_tween.tween_property(bucket, "position", surface + Vector3(0.0, 0.05, 0.0), 0.16)
	dive.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	bucket_tween.tween_callback(_splash.bind(surface))
	var lift := bucket_tween.tween_property(bucket, "position", surface + Vector3(0.0, 2.4, 0.0), 0.24)
	lift.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	bucket_tween.tween_callback(_hide_bucket)


func _hide_bucket() -> void:
	bucket.visible = false


func _splash(position: Vector3) -> void:
	for index in range(12):
		var droplet := MeshInstance3D.new()
		droplet.mesh = droplet_mesh
		droplet.material_override = droplet_material
		droplet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		droplet.position = to_local(position) + Vector3(
			randf_range(-0.25, 0.25),
			0.08,
			randf_range(-0.25, 0.25)
		)
		add_child(droplet)
		droplets.append({
			"node": droplet,
			"vel": Vector3(randf_range(-1.8, 1.8), randf_range(2.2, 4.4), randf_range(-1.8, 1.8)),
			"life": randf_range(0.55, 0.8)
		})


func _build_water() -> void:
	var shader: Shader = load("res://shaders/water.gdshader")
	if shader == null:
		push_error("Не найден шейдер воды: res://shaders/water.gdshader")

	water_material = ShaderMaterial.new()
	if shader != null:
		water_material.shader = shader
	water_normal_texture = _make_water_normal_texture()
	water_material.set_shader_parameter("normal_texture", water_normal_texture)
	water_material.set_shader_parameter("normal_scale", 0.12)
	water_material.set_shader_parameter("normal_strength", 0.55)

	water = MeshInstance3D.new()
	water.name = "WaterSurface"
	water.mesh = LakeShape.build_water_mesh()
	water.material_override = water_material
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.layers = 2
	water.position.y = LakeShape.RIM_Y
	add_child(water)


func _make_water_normal_texture() -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.seed = 817
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.035
	noise.fractal_octaves = 4
	noise.fractal_gain = 0.5
	var texture := NoiseTexture2D.new()
	texture.width = 256
	texture.height = 256
	texture.seamless = true
	texture.as_normal_map = true
	texture.generate_mipmaps = true
	texture.noise = noise
	return texture


func _build_caustics() -> void:
	var shader: Shader = load("res://shaders/caustics.gdshader")
	if shader == null:
		push_error("Не найден шейдер каустики: res://shaders/caustics.gdshader")
		return
	caustics_material = ShaderMaterial.new()
	caustics_material.shader = shader
	var mesh := CylinderMesh.new()
	mesh.top_radius = LakeShape.FLOOR_RADIUS * 1.02
	mesh.bottom_radius = LakeShape.FLOOR_RADIUS * 1.02
	mesh.height = 0.02
	mesh.radial_segments = 64
	mesh.rings = 1
	caustics = MeshInstance3D.new()
	caustics.name = "Caustics"
	caustics.mesh = mesh
	caustics.material_override = caustics_material
	caustics.position.y = LakeShape.FLOOR_Y + 0.035
	caustics.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	caustics.layers = 2
	add_child(caustics)


func _build_planar_reflection() -> void:
	planar_reflection = PlanarReflection.new()
	planar_reflection.name = "PlanarReflection"
	add_child(planar_reflection)
	planar_reflection.setup(water_material)


func _build_basin() -> void:
	var basin_mesh := LakeShape.build_basin_mesh()
	var earth := MaterialLibrary.silt()
	earth.cull_mode = BaseMaterial3D.CULL_DISABLED
	basin_mesh.surface_set_material(0, earth)

	var basin := MeshInstance3D.new()
	basin.name = "Basin"
	basin.mesh = basin_mesh
	basin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	basin.layers = 2
	add_child(basin)


## Береговая полоса: подводная отмель (полка) вдоль полной кромки, которая
## обсыхает первой и остаётся тёмным мокрым песком. Меш повторяет рельеф
## LakeShape (+SHELF_LIFT), поэтому перехода «плоское дно -> стена» нет ни на
## полном озере, ни на сухом; внешние кольца выходят на уровень пляжа и
## перекрывают плоскую wet-полосу. Слой 2: как чаша и песок, в планарное
## отражение (cull_mask = 1) не попадает.
func _build_shore_apron() -> void:
	var segments := LakeShape.SEGMENTS
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

	var rings: Array = []
	var shelf_level := SURFACE_Y_FULL - SHELF_DEPTH
	for step in range(APRON_STEPS + 1):
		var fraction := float(step) / float(APRON_STEPS)
		var points := PackedVector3Array()
		var coords := PackedVector2Array()
		for index in range(segments + 1):
			var angle := TAU * float(index) / float(segments)
			var t_inner := _shore_t_at_level(angle, shelf_level)
			var t_edge := _shore_t_at_level(angle, SURFACE_Y_FULL)
			var t := lerpf(t_inner, t_edge, fraction)
			var radius := LakeShape.radius_at(angle, t)
			points.append(Vector3(
				cos(angle) * radius,
				LakeShape.lake_floor_height(angle, t) + SHELF_LIFT,
				sin(angle) * radius
			))
			coords.append(Vector2(angle / TAU, radius / LakeShape.RIM_RADIUS))
		rings.append({"points": points, "uvs": coords})

	var offsets := [0.12, 0.55, 1.05]
	var heights := [0.026, 0.040, 0.046]
	for index in range(offsets.size()):
		var offset := float(offsets[index])
		var lift := float(heights[index])
		var points := PackedVector3Array()
		var coords := PackedVector2Array()
		for seg in range(segments + 1):
			var angle := TAU * float(seg) / float(segments)
			var radius := LakeShape.rim_radius(angle) + offset
			points.append(Vector3(cos(angle) * radius, lift, sin(angle) * radius))
			coords.append(Vector2(angle / TAU, radius / LakeShape.RIM_RADIUS))
		rings.append({"points": points, "uvs": coords})

	for ring in range(rings.size() - 1):
		var low: Dictionary = rings[ring]
		var high: Dictionary = rings[ring + 1]
		var low_points: PackedVector3Array = low["points"]
		var low_uvs: PackedVector2Array = low["uvs"]
		var high_points: PackedVector3Array = high["points"]
		var high_uvs: PackedVector2Array = high["uvs"]
		for index in range(segments):
			_add_terrain_triangle(surface, low_points[index], low_uvs[index],
				high_points[index], high_uvs[index], high_points[index + 1], high_uvs[index + 1])
			_add_terrain_triangle(surface, low_points[index], low_uvs[index],
				high_points[index + 1], high_uvs[index + 1], low_points[index + 1], low_uvs[index + 1])

	surface.generate_normals()
	var apron_mesh := surface.commit()
	var wet := MaterialLibrary.wet_sand()
	wet.cull_mode = BaseMaterial3D.CULL_DISABLED
	apron_mesh.surface_set_material(0, wet)

	var apron := MeshInstance3D.new()
	apron.name = "ShoreWetApron"
	apron.mesh = apron_mesh
	apron.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	apron.layers = 2
	add_child(apron)


func _add_terrain_triangle(surface: SurfaceTool, a: Vector3, uv_a: Vector2,
		b: Vector3, uv_b: Vector2, c: Vector3, uv_c: Vector2) -> void:
	surface.set_uv(uv_a)
	surface.add_vertex(a)
	surface.set_uv(uv_b)
	surface.add_vertex(b)
	surface.set_uv(uv_c)
	surface.add_vertex(c)


func _build_sand() -> void:
	var sand_mesh := LakeShape.build_sand_ring_mesh(-0.3, 3.4)
	var sand := MaterialLibrary.sand()
	sand.cull_mode = BaseMaterial3D.CULL_DISABLED
	sand_mesh.surface_set_material(0, sand)

	var beach := MeshInstance3D.new()
	beach.name = "SandBeach"
	beach.mesh = sand_mesh
	beach.layers = 2
	add_child(beach)

	var wet_mesh := LakeShape.build_sand_ring_mesh(-0.3, 0.9)
	var wet_sand := MaterialLibrary.wet_sand()
	wet_sand.cull_mode = BaseMaterial3D.CULL_DISABLED
	wet_mesh.surface_set_material(0, wet_sand)

	var wet_band := MeshInstance3D.new()
	wet_band.name = "WetSand"
	wet_band.mesh = wet_mesh
	wet_band.position.y = 0.03
	wet_band.layers = 2
	add_child(wet_band)


func _build_bucket() -> void:
	var bucket_mesh := CylinderMesh.new()
	bucket_mesh.top_radius = 0.55
	bucket_mesh.bottom_radius = 0.42
	bucket_mesh.height = 0.6
	bucket_mesh.radial_segments = 14
	bucket_mesh.cap_top = false
	bucket_mesh.cap_bottom = true

	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.36, 0.4, 0.45)
	metal.metallic = 0.6
	metal.roughness = 0.35
	metal.cull_mode = BaseMaterial3D.CULL_DISABLED
	bucket_mesh.material = metal

	bucket = MeshInstance3D.new()
	bucket.name = "ScoopBucket"
	bucket.mesh = bucket_mesh
	bucket.visible = false
	bucket.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bucket)


func _build_droplets() -> void:
	droplet_mesh = SphereMesh.new()
	droplet_mesh.radius = 0.06
	droplet_mesh.height = 0.12
	droplet_mesh.radial_segments = 6
	droplet_mesh.rings = 3

	droplet_material = StandardMaterial3D.new()
	droplet_material.albedo_color = Color(0.75, 0.95, 1.0, 0.9)
	droplet_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	droplet_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func _build_rocks() -> void:
	var rock_material := MaterialLibrary.rock()

	var rock_mesh := SphereMesh.new()
	rock_mesh.radius = 1.0
	rock_mesh.height = 1.5
	rock_mesh.radial_segments = 6
	rock_mesh.rings = 3
	rock_mesh.material = rock_material

	var rng := RandomNumberGenerator.new()
	rng.seed = 911
	for index in range(18):
		var angle := TAU * float(index) / 18.0 + rng.randf_range(-0.14, 0.14)
		if absf(angle - PI * 0.5) < 0.3:
			continue
		var distance := LakeShape.rim_radius(angle) + rng.randf_range(0.5, 2.2)
		var rock := MeshInstance3D.new()
		rock.mesh = rock_mesh
		rock.position = Vector3(cos(angle) * distance, rng.randf_range(-0.12, 0.22), sin(angle) * distance)
		rock.rotation = Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(0.0, TAU), rng.randf_range(-0.2, 0.2))
		var scale_factor := rng.randf_range(0.35, 0.85)
		rock.scale = Vector3(scale_factor, scale_factor * rng.randf_range(0.7, 1.1), scale_factor)
		add_child(rock)
