class_name TerrainBuilder
extends RefCounted

## Процедурный кольцевой рельеф вокруг озера (без внешних текстур и аддонов).
##
## Что строит:
##   • кольцевую поверхность с отверстием по LakeShape.rim_radius(angle) (кромка
##     чуть утоплена под песок/воду), внешний радиус OUTER_RADIUS;
##   • плавный подъём от пляжа -> холмы и мелкие неровности на FastNoiseLite
##     (два источника: пологие холмы + гряды, плюс мелкая деталь);
##   • плоскую «асфальтовую» площадку в южном секторе (+Z), чтобы труба, магазин,
##     точка спавна, дорога и городская площадь остались на отметке y = 0;
##   • StaticBody3D + ConcavePolygonShape3D из тех же треугольников — игрок ходит
##     по рельефу, а не по невидимой плоскости;
##   • StandardMaterial3D (PBR): albedo-деталь + normal + roughness из
##     NoiseTexture2D, трипланарные UV в мировых координатах и вершинные цвета
##     по высоте и склону (мокрый берег -> песок -> трава -> суглинок -> камень).
##
## Публичный API (все методы статические):
##   TerrainBuilder.build(parent: Node3D) -> Node3D
##   TerrainBuilder.ground_height(x: float, z: float) -> float   # высота поверхности
##   TerrainBuilder.height_at(angle: float, radius: float) -> float
##   TerrainBuilder.inner_radius(angle: float) -> float          # радиус отверстия
##   TerrainBuilder.is_on_terrain(x: float, z: float) -> bool
##   TerrainBuilder.build_mesh(segments := SEGMENTS, rings := RINGS) -> ArrayMesh
##   TerrainBuilder.build_collision_shape(segments := SEGMENTS, rings := RINGS) -> ConcavePolygonShape3D
##   TerrainBuilder.create_material() -> StandardMaterial3D
##
## Дерево узлов, создаваемое build(parent):
##   Terrain (Node3D)
##   ├── TerrainSurface (MeshInstance3D, ArrayMesh + material_override)
##   └── TerrainBody (StaticBody3D)
##       └── TerrainShape (CollisionShape3D, ConcavePolygonShape3D)

## Внешний радиус кольца, м.
const OUTER_RADIUS := 80.0
## Смещение внутренней кромки относительно LakeShape.rim_radius (утоплена под песок).
const INNER_LIP := -0.25
## Насколько кромка утоплена ниже отметки пляжа (y ≈ 0.02), м.
const INNER_SINK := 0.12
## Ширина плоской береговой полки за внутренней кромкой (пляж), м.
const BEACH_WIDTH := 3.6
## Высота берегового подъёма за пляжем, м.
const BANK_HEIGHT := 1.8
## Длина подъёма берега, м (от BEACH_WIDTH до BEACH_WIDTH + BANK_RAMP).
const BANK_RAMP := 12.0
## Задержка старта холмов после пляжа и длина набора полной амплитуды, м.
const HILL_FADE_IN := 4.0
const HILL_SPAN := 22.0
## Амплитуда холмов и мелких неровностей, м.
const HILL_AMPLITUDE := 6.0
const DETAIL_AMPLITUDE := 0.45
## Плоская площадка южного сектора (+Z): труба, магазин, спавн, дорога, город.
const APRON_HALF_WIDTH := 26.0
const APRON_FADE_WIDTH := 10.0
const APRON_START_Z := 21.0
const APRON_FULL_Z := 27.0
## Сетка кольца: сегментов по окружности и колец по радиусу.
const SEGMENTS := 160
const RINGS := 42

## Палитра вершинных цветов (sRGB).
const COLOR_WET := Color(0.30, 0.27, 0.20)
const COLOR_SAND := Color(0.56, 0.49, 0.36)
const COLOR_GRASS_DARK := Color(0.15, 0.25, 0.11)
const COLOR_GRASS := Color(0.25, 0.36, 0.15)
const COLOR_DRY_GRASS := Color(0.40, 0.38, 0.21)
const COLOR_LOAM := Color(0.34, 0.27, 0.18)
const COLOR_ROCK := Color(0.44, 0.44, 0.45)

static var _noise_roll: FastNoiseLite
static var _noise_ridge: FastNoiseLite
static var _noise_detail: FastNoiseLite


static func _ensure_noise() -> void:
	if _noise_roll != null:
		return

	_noise_roll = FastNoiseLite.new()
	_noise_roll.seed = 4211
	_noise_roll.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise_roll.frequency = 0.022
	_noise_roll.fractal_type = FastNoiseLite.FRACTAL_FBM
	_noise_roll.fractal_octaves = 4
	_noise_roll.fractal_lacunarity = 2.0
	_noise_roll.fractal_gain = 0.5

	_noise_ridge = FastNoiseLite.new()
	_noise_ridge.seed = 7331
	_noise_ridge.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise_ridge.frequency = 0.03
	_noise_ridge.fractal_type = FastNoiseLite.FRACTAL_FBM
	_noise_ridge.fractal_octaves = 3
	_noise_ridge.fractal_gain = 0.5

	_noise_detail = FastNoiseLite.new()
	_noise_detail.seed = 907
	_noise_detail.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise_detail.frequency = 0.09
	_noise_detail.fractal_type = FastNoiseLite.FRACTAL_FBM
	_noise_detail.fractal_octaves = 3
	_noise_detail.fractal_gain = 0.45


## Радиус внутреннего отверстия рельефа (кромка озера с небольшим заходом под пляж).
static func inner_radius(angle: float) -> float:
	return LakeShape.rim_radius(angle) + INNER_LIP


## Вес плоской площадки в точке (x, z): 0 — обычный рельеф, 1 — строго y = 0.
static func apron_weight(x: float, z: float) -> float:
	var wz := smoothstep(APRON_START_Z, APRON_FULL_Z, z)
	if wz <= 0.0:
		return 0.0
	var wx := 1.0 - smoothstep(APRON_HALF_WIDTH, APRON_HALF_WIDTH + APRON_FADE_WIDTH, absf(x))
	return wx * wz


## Высота рельефа в полярных координатах (angle — как в LakeShape, radius — от центра).
static func height_at(angle: float, radius: float) -> float:
	_ensure_noise()
	var inner := inner_radius(angle)
	var d := maxf(0.0, radius - inner)
	var bank_t := smoothstep(BEACH_WIDTH, BEACH_WIDTH + BANK_RAMP, d)
	var hill_t := smoothstep(BEACH_WIDTH + HILL_FADE_IN, BEACH_WIDTH + HILL_SPAN, d)
	var x := cos(angle) * radius
	var z := sin(angle) * radius
	var roll := _noise_roll.get_noise_2d(x, z)
	var ridge := 1.0 - absf(_noise_ridge.get_noise_2d(x, z))
	var detail := _noise_detail.get_noise_2d(x, z)
	# Пологие холмы + гряды (ridge даёт более резкие склоны, где появляется камень).
	var hills := HILL_AMPLITUDE * (0.62 * roll + 0.38 * (ridge * 1.6 - 0.55))
	var h := -INNER_SINK * (1.0 - smoothstep(0.0, 2.4, d))
	h += BANK_HEIGHT * bank_t
	h += hills * hill_t
	h += DETAIL_AMPLITUDE * detail * hill_t
	var apron := apron_weight(x, z)
	if apron > 0.0:
		h = lerpf(h, 0.0, apron)
	return h


## Высота поверхности рельефа в мировых координатах (x, z).
## Внутри чаши озера (за кромкой рельефа) возвращает высоту дна по батиметрии ——
## удобно для расстановки камыша, камней, причалов и т.п.
static func ground_height(x: float, z: float) -> float:
	var radius := sqrt(x * x + z * z)
	var angle := 0.0 if radius < 0.0001 else atan2(z, x)
	var inner := inner_radius(angle)
	if radius >= inner:
		return height_at(angle, radius)
	var floor_r := LakeShape.floor_radius(angle)
	var rim_r := LakeShape.rim_radius(angle)
	var t := clampf((radius - floor_r) / maxf(0.001, rim_r - floor_r), 0.0, 1.0)
	return LakeShape.lake_floor_height(angle, t)


## Лежит ли точка (x, z) на кольцевом рельефе (вне чаши и в пределах внешнего радиуса).
static func is_on_terrain(x: float, z: float) -> bool:
	var radius := sqrt(x * x + z * z)
	if radius > OUTER_RADIUS:
		return false
	var angle := 0.0 if radius < 0.0001 else atan2(z, x)
	return radius >= inner_radius(angle)


static func _clamped_height(x: float, z: float) -> float:
	var radius := sqrt(x * x + z * z)
	var angle := 0.0 if radius < 0.0001 else atan2(z, x)
	return height_at(angle, radius)


static func _generate(segments: int, rings: int) -> Dictionary:
	_ensure_noise()
	var cols := maxi(3, segments)
	var ring_count := maxi(1, rings)
	var rows := ring_count + 1
	var count := cols * rows

	var verts := PackedVector3Array()
	verts.resize(count)
	var heights := PackedFloat32Array()
	heights.resize(count)

	for i in range(rows):
		var t := float(i) / float(ring_count)
		for j in range(cols):
			var angle := TAU * float(j) / float(cols)
			var radius := lerpf(inner_radius(angle), OUTER_RADIUS, t)
			var x := cos(angle) * radius
			var z := sin(angle) * radius
			var h := height_at(angle, radius)
			var idx := i * cols + j
			heights[idx] = h
			verts[idx] = Vector3(x, h, z)

	# Нормали считаем по соседям сетки — они всегда смотрят вверх и не зависят
	# от порядка обхода треугольников.
	var normals := PackedVector3Array()
	normals.resize(count)
	for i in range(rows):
		var i_prev := maxi(i - 1, 0)
		var i_next := mini(i + 1, rows - 1)
		for j in range(cols):
			var j_prev := (j - 1 + cols) % cols
			var j_next := (j + 1) % cols
			var along_radius := verts[i_next * cols + j] - verts[i_prev * cols + j]
			var along_angle := verts[i * cols + j_next] - verts[i * cols + j_prev]
			var n := along_angle.cross(along_radius)
			if n.y < 0.0:
				n = -n
			if n.length_squared() < 0.000000000001:
				n = Vector3.UP
			normals[i * cols + j] = n.normalized()

	var colors := PackedColorArray()
	colors.resize(count)
	for idx in range(count):
		var p := verts[idx]
		colors[idx] = _surface_color(heights[idx], normals[idx], p.x, p.z)

	# Обход: (inner j, outer j, inner j+1) и (inner j+1, outer j, outer j+1).
	# Оба треугольника ориентированы одинаково; лицевая сторона — вверх.
	var indices := PackedInt32Array()
	indices.resize(ring_count * cols * 6)
	var k := 0
	for i in range(rows - 1):
		for j in range(cols):
			var jn := (j + 1) % cols
			var a := i * cols + j
			var b := i * cols + jn
			var c := (i + 1) * cols + j
			var d := (i + 1) * cols + jn
			indices[k] = a
			indices[k + 1] = c
			indices[k + 2] = b
			indices[k + 3] = b
			indices[k + 4] = c
			indices[k + 5] = d
			k += 6

	return {
		"vertices": verts,
		"normals": normals,
		"colors": colors,
		"indices": indices,
		"columns": cols,
		"rows": rows
	}


static func _faces_from(data: Dictionary) -> PackedVector3Array:
	var verts: PackedVector3Array = data["vertices"]
	var indices: PackedInt32Array = data["indices"]
	var faces := PackedVector3Array()
	faces.resize(indices.size())
	for k in range(indices.size()):
		faces[k] = verts[indices[k]]
	return faces


static func _mesh_from(data: Dictionary) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = data["vertices"]
	arrays[Mesh.ARRAY_NORMAL] = data["normals"]
	arrays[Mesh.ARRAY_COLOR] = data["colors"]
	arrays[Mesh.ARRAY_INDEX] = data["indices"]
	var mesh := ArrayMesh.new()
	mesh.resource_name = "TerrainBuilder/ring_terrain"
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Цвет вершины: мокрый берег -> песок -> трава/суглинок -> камень на склонах.
static func _surface_color(height: float, normal: Vector3, x: float, z: float) -> Color:
	var mottle := _noise_detail.get_noise_2d(x * 0.7 + 31.0, z * 0.7 - 17.0)
	var coarse := _noise_roll.get_noise_2d(x + 140.0, z - 90.0)
	var wet := 1.0 - smoothstep(0.0, 0.35, height)
	var sand := 1.0 - smoothstep(0.30, 1.10, height)

	var grass_mix := clampf(0.5 + 0.5 * mottle, 0.0, 1.0)
	var ground_col := COLOR_GRASS_DARK.lerp(COLOR_GRASS, grass_mix)
	var loam_mix := clampf(0.45 + 0.55 * coarse, 0.0, 1.0) * 0.55
	ground_col = ground_col.lerp(COLOR_LOAM, loam_mix)
	ground_col = ground_col.lerp(COLOR_DRY_GRASS, smoothstep(2.5, 5.5, height) * 0.5)

	# Склон: normal.y = 1 — плоско, меньше — круче. Крутые склоны каменеют.
	var rock_mix := 1.0 - smoothstep(0.80, 0.94, normal.y)
	if rock_mix > 0.0:
		var rock_col := COLOR_ROCK.lerp(Color(0.35, 0.34, 0.32), grass_mix)
		ground_col = ground_col.lerp(rock_col, rock_mix)

	ground_col = ground_col.lerp(COLOR_SAND, sand * 0.85)
	ground_col = ground_col.lerp(COLOR_WET, wet)
	return ground_col


## Собрать только меш кольцевого рельефа (без материала).
static func build_mesh(segments: int = SEGMENTS, rings: int = RINGS) -> ArrayMesh:
	return _mesh_from(_generate(segments, rings))


## Собрать только коллизию (ConcavePolygonShape3D) из тех же треугольников.
static func build_collision_shape(segments: int = SEGMENTS, rings: int = RINGS) -> ConcavePolygonShape3D:
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = false
	shape.set_faces(_faces_from(_generate(segments, rings)))
	return shape


static func _noise_texture(seed_value: int, frequency: float, octaves: int,
		as_normal: bool, bump: float, ramp: Gradient = null) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = octaves
	noise.fractal_gain = 0.5
	var texture := NoiseTexture2D.new()
	texture.width = 256
	texture.height = 256
	texture.seamless = true
	texture.seamless_blend_skirt = 0.1
	texture.generate_mipmaps = true
	texture.noise = noise
	texture.as_normal_map = as_normal
	if as_normal:
		texture.bump_strength = bump
	if ramp != null:
		texture.color_ramp = ramp
	return texture


static func _gray_ramp(low: float, high: float) -> Gradient:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	gradient.colors = PackedColorArray([
		Color(low, low, low),
		Color(lerpf(low, high, 0.6), lerpf(low, high, 0.6), lerpf(low, high, 0.6)),
		Color(high, high, high)
	])
	return gradient


## Процедурный PBR-материал рельефа: без внешних файлов, 3 сэмплера
## (albedo-деталь, normal, roughness), трипланарные UV + вершинные цвета.
static func create_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.resource_name = "TerrainBuilder/procedural_ground"
	material.albedo_color = Color(1.0, 1.0, 1.0)
	material.albedo_texture = _noise_texture(811, 0.045, 4, false, 0.0, _gray_ramp(0.64, 1.0))
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3(0.16, 0.16, 0.16)

	material.normal_enabled = true
	material.normal_texture = _noise_texture(812, 0.07, 4, true, 3.0)
	material.normal_scale = 0.55

	material.roughness = 1.0
	material.roughness_texture = _noise_texture(813, 0.05, 4, false, 0.0, _gray_ramp(0.72, 1.0))
	material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED

	material.metallic = 0.0
	material.metallic_specular = 0.35
	material.cull_mode = BaseMaterial3D.CULL_BACK
	return material


## Построить кольцевой рельеф и добавить его в parent.
## config (необязательно): {"segments": int, "rings": int, "name": String, "collision": bool}.
## Возвращает корневой узел "Terrain".
static func build(parent: Node3D, config: Dictionary = {}) -> Node3D:
	var segments: int = maxi(3, int(config.get("segments", SEGMENTS)))
	var rings: int = maxi(1, int(config.get("rings", RINGS)))
	var data := _generate(segments, rings)

	var root := Node3D.new()
	root.name = str(config.get("name", "Terrain"))

	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "TerrainSurface"
	mesh_instance.mesh = _mesh_from(data)
	mesh_instance.material_override = create_material()
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(mesh_instance)

	if bool(config.get("collision", true)):
		var body := StaticBody3D.new()
		body.name = "TerrainBody"
		var collision := CollisionShape3D.new()
		collision.name = "TerrainShape"
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = false
		shape.set_faces(_faces_from(data))
		collision.shape = shape
		body.add_child(collision)
		root.add_child(body)

	if parent != null:
		parent.add_child(root)
	return root
