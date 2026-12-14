class_name MaterialLibrary
extends RefCounted

## Процедурная библиотека материалов. Все текстуры генерируются в рантайме
## из FastNoiseLite + NoiseTexture2D, внешних файлов нет. Результаты кэшируются.

static var _cache: Dictionary = {}

const _TEX_SIZE := 256

const _UV_FINE := Vector3(4, 4, 1)
const _UV_ROCK := Vector3(2, 2, 1)
const _UV_WOOD := Vector3(1, 3, 1)
const _UV_METAL := Vector3(2, 2, 1)
const _UV_FOLIAGE := Vector3(1, 1, 1)


static func sand() -> StandardMaterial3D:
	if _cache.has("sand"):
		return _cache["sand"]

	var material := StandardMaterial3D.new()
	material.resource_name = "MaterialLibrary/sand"
	material.albedo_color = Color.WHITE
	material.albedo_texture = _noise_texture(
		_noise(101, 0.038, 4, FastNoiseLite.TYPE_SIMPLEX_SMOOTH),
		_gradient([
			[0.0, Color(0.76, 0.68, 0.50)],
			[0.45, Color(0.85, 0.78, 0.61)],
			[0.8, Color(0.91, 0.85, 0.70)],
			[1.0, Color(0.95, 0.91, 0.79)],
		])
	)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.uv1_scale = _UV_FINE

	material.normal_enabled = true
	material.normal_texture = _noise_texture(
		_noise(102, 0.062, 3, FastNoiseLite.TYPE_SIMPLEX_SMOOTH),
		null,
		true,
		3.5
	)
	material.normal_scale = 0.75

	material.roughness = 0.88
	material.roughness_texture = _noise_texture(
		_noise(103, 0.045, 4, FastNoiseLite.TYPE_VALUE_CUBIC),
		null
	)
	material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED

	material.ao_enabled = true
	material.ao_texture = _noise_texture(
		_noise(104, 0.028, 3, FastNoiseLite.TYPE_SIMPLEX_SMOOTH),
		_gradient([
			[0.0, Color(0.62, 0.62, 0.62)],
			[1.0, Color(1.0, 1.0, 1.0)],
		])
	)
	material.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	material.ao_light_affect = 0.22

	material.heightmap_enabled = true
	material.heightmap_texture = _noise_texture(
		_noise(105, 0.05, 3, FastNoiseLite.TYPE_SIMPLEX_SMOOTH),
		null
	)
	material.heightmap_scale = 0.04
	material.heightmap_deep_parallax = false

	_cache["sand"] = material
	return material


static func silt() -> StandardMaterial3D:
	if _cache.has("silt"):
		return _cache["silt"]

	var material := StandardMaterial3D.new()
	material.resource_name = "MaterialLibrary/silt"
	material.albedo_color = Color.WHITE
	material.albedo_texture = _noise_texture(
		_noise(201, 0.072, 5, FastNoiseLite.TYPE_SIMPLEX_SMOOTH),
		_gradient([
			[0.0, Color(0.40, 0.38, 0.32)],
			[0.5, Color(0.54, 0.51, 0.43)],
			[0.85, Color(0.63, 0.60, 0.51)],
			[1.0, Color(0.70, 0.67, 0.58)],
		])
	)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.uv1_scale = _UV_FINE

	material.normal_enabled = true
	material.normal_texture = _noise_texture(
		_noise(202, 0.085, 4, FastNoiseLite.TYPE_SIMPLEX_SMOOTH),
		null,
		true,
		3.0
	)
	material.normal_scale = 0.65

	material.roughness = 0.9
	material.roughness_texture = _noise_texture(
		_noise(203, 0.07, 4, FastNoiseLite.TYPE_VALUE_CUBIC),
		null
	)
	material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED

	material.ao_enabled = true
	material.ao_texture = _noise_texture(
		_noise(204, 0.03, 3, FastNoiseLite.TYPE_SIMPLEX_SMOOTH),
		_gradient([
			[0.0, Color(0.58, 0.58, 0.58)],
			[1.0, Color(1.0, 1.0, 1.0)],
		])
	)
	material.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	material.ao_light_affect = 0.28

	material.heightmap_enabled = true
	material.heightmap_texture = _noise_texture(
		_noise(205, 0.08, 4, FastNoiseLite.TYPE_SIMPLEX_SMOOTH),
		null
	)
	material.heightmap_scale = 0.05
	material.heightmap_deep_parallax = false

	_cache["silt"] = material
	return material


static func rock() -> StandardMaterial3D:
	if _cache.has("rock"):
		return _cache["rock"]

	var material := StandardMaterial3D.new()
	material.resource_name = "MaterialLibrary/rock"
	material.albedo_color = Color.WHITE
	material.albedo_texture = _noise_texture(
		_noise(301, 0.024, 5, FastNoiseLite.TYPE_CELLULAR),
		_gradient([
			[0.0, Color(0.26, 0.27, 0.28)],
			[0.4, Color(0.42, 0.43, 0.44)],
			[0.75, Color(0.55, 0.56, 0.57)],
			[1.0, Color(0.64, 0.65, 0.66)],
		])
	)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.uv1_scale = _UV_ROCK

	material.normal_enabled = true
	material.normal_texture = _noise_texture(
		_noise(302, 0.055, 5, FastNoiseLite.TYPE_CELLULAR),
		null,
		true,
		5.0
	)
	material.normal_scale = 0.95

	material.roughness = 0.82
	material.roughness_texture = _noise_texture(
		_noise(303, 0.06, 4, FastNoiseLite.TYPE_VALUE_CUBIC),
		null
	)
	material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED

	material.ao_enabled = true
	material.ao_texture = _noise_texture(
		_noise(304, 0.035, 4, FastNoiseLite.TYPE_CELLULAR),
		_gradient([
			[0.0, Color(0.55, 0.55, 0.55)],
			[1.0, Color(1.0, 1.0, 1.0)],
		])
	)
	material.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	material.ao_light_affect = 0.32

	material.heightmap_enabled = true
	material.heightmap_texture = _noise_texture(
		_noise(305, 0.045, 4, FastNoiseLite.TYPE_CELLULAR),
		null
	)
	material.heightmap_scale = 0.08
	material.heightmap_deep_parallax = false

	_cache["rock"] = material
	return material


static func wood() -> StandardMaterial3D:
	if _cache.has("wood"):
		return _cache["wood"]

	var material := StandardMaterial3D.new()
	material.resource_name = "MaterialLibrary/wood"
	material.albedo_color = Color.WHITE
	material.albedo_texture = _noise_texture(
		_noise(401, 0.032, 4, FastNoiseLite.TYPE_SIMPLEX_SMOOTH),
		_gradient([
			[0.0, Color(0.22, 0.13, 0.07)],
			[0.3, Color(0.36, 0.23, 0.12)],
			[0.65, Color(0.50, 0.33, 0.18)],
			[1.0, Color(0.62, 0.43, 0.25)],
		])
	)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.uv1_scale = _UV_WOOD

	material.normal_enabled = true
	material.normal_texture = _noise_texture(
		_noise(402, 0.05, 3, FastNoiseLite.TYPE_SIMPLEX_SMOOTH),
		null,
		true,
		4.0
	)
	material.normal_scale = 0.8

	material.roughness = 0.7
	material.roughness_texture = _noise_texture(
		_noise(403, 0.04, 3, FastNoiseLite.TYPE_VALUE_CUBIC),
		null
	)
	material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED

	material.ao_enabled = true
	material.ao_texture = _noise_texture(
		_noise(404, 0.026, 3, FastNoiseLite.TYPE_SIMPLEX_SMOOTH),
		_gradient([
			[0.0, Color(0.6, 0.6, 0.6)],
			[1.0, Color(1.0, 1.0, 1.0)],
		])
	)
	material.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	material.ao_light_affect = 0.2

	material.heightmap_enabled = true
	material.heightmap_texture = _noise_texture(
		_noise(405, 0.03, 3, FastNoiseLite.TYPE_SIMPLEX_SMOOTH),
		null
	)
	material.heightmap_scale = 0.03
	material.heightmap_deep_parallax = false

	_cache["wood"] = material
	return material


static func metal() -> StandardMaterial3D:
	if _cache.has("metal"):
		return _cache["metal"]

	var material := StandardMaterial3D.new()
	material.resource_name = "MaterialLibrary/metal"
	material.albedo_color = Color.WHITE
	material.albedo_texture = _noise_texture(
		_noise(501, 0.026, 3, FastNoiseLite.TYPE_SIMPLEX_SMOOTH),
		_gradient([
			[0.0, Color(0.34, 0.37, 0.41)],
			[0.5, Color(0.54, 0.57, 0.61)],
			[1.0, Color(0.72, 0.75, 0.78)],
		])
	)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.uv1_scale = _UV_METAL

	material.metallic = 0.75
	material.metallic_specular = 0.6
	material.roughness = 0.28

	material.normal_enabled = true
	material.normal_texture = _noise_texture(
		_noise(502, 0.04, 3, FastNoiseLite.TYPE_SIMPLEX_SMOOTH),
		null,
		true,
		2.0
	)
	material.normal_scale = 0.5

	material.ao_enabled = true
	material.ao_texture = _noise_texture(
		_noise(503, 0.03, 3, FastNoiseLite.TYPE_SIMPLEX_SMOOTH),
		_gradient([
			[0.0, Color(0.68, 0.68, 0.68)],
			[1.0, Color(1.0, 1.0, 1.0)],
		])
	)
	material.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	material.ao_light_affect = 0.18

	material.heightmap_enabled = true
	material.heightmap_texture = _noise_texture(
		_noise(504, 0.035, 3, FastNoiseLite.TYPE_SIMPLEX_SMOOTH),
		null
	)
	material.heightmap_scale = 0.02
	material.heightmap_deep_parallax = false

	_cache["metal"] = material
	return material


static func foliage() -> StandardMaterial3D:
	if _cache.has("foliage"):
		return _cache["foliage"]

	var material := StandardMaterial3D.new()
	material.resource_name = "MaterialLibrary/foliage"
	material.albedo_color = Color.WHITE
	material.albedo_texture = _noise_texture(
		_noise(601, 0.055, 5, FastNoiseLite.TYPE_SIMPLEX_SMOOTH),
		_gradient([
			[0.0, Color(0.05, 0.13, 0.06)],
			[0.45, Color(0.11, 0.25, 0.10)],
			[0.8, Color(0.18, 0.34, 0.14)],
			[1.0, Color(0.24, 0.41, 0.18)],
		])
	)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.uv1_scale = _UV_FOLIAGE

	material.metallic = 0.0
	material.roughness = 0.85
	material.roughness_texture = _noise_texture(
		_noise(602, 0.06, 4, FastNoiseLite.TYPE_VALUE_CUBIC),
		null
	)
	material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED

	material.normal_enabled = true
	material.normal_texture = _noise_texture(
		_noise(603, 0.075, 4, FastNoiseLite.TYPE_SIMPLEX_SMOOTH),
		null,
		true,
		3.2
	)
	material.normal_scale = 0.7

	material.ao_enabled = true
	material.ao_texture = _noise_texture(
		_noise(604, 0.04, 3, FastNoiseLite.TYPE_SIMPLEX_SMOOTH),
		_gradient([
			[0.0, Color(0.55, 0.55, 0.55)],
			[1.0, Color(1.0, 1.0, 1.0)],
		])
	)
	material.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	material.ao_light_affect = 0.25

	material.heightmap_enabled = true
	material.heightmap_texture = _noise_texture(
		_noise(605, 0.05, 3, FastNoiseLite.TYPE_SIMPLEX_SMOOTH),
		null
	)
	material.heightmap_scale = 0.05
	material.heightmap_deep_parallax = false

	_cache["foliage"] = material
	return material


static func wet_sand() -> StandardMaterial3D:
	if _cache.has("wet_sand"):
		return _cache["wet_sand"]

	var material := StandardMaterial3D.new()
	material.resource_name = "MaterialLibrary/wet_sand"
	material.albedo_color = Color.WHITE
	material.albedo_texture = _noise_texture(
		_noise(701, 0.042, 4, FastNoiseLite.TYPE_SIMPLEX_SMOOTH),
		_gradient([
			[0.0, Color(0.36, 0.32, 0.25)],
			[0.5, Color(0.50, 0.45, 0.34)],
			[0.85, Color(0.60, 0.54, 0.42)],
			[1.0, Color(0.66, 0.60, 0.47)],
		])
	)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.uv1_scale = _UV_FINE

	material.normal_enabled = true
	material.normal_texture = _noise_texture(
		_noise(702, 0.058, 3, FastNoiseLite.TYPE_SIMPLEX_SMOOTH),
		null,
		true,
		2.6
	)
	material.normal_scale = 0.6

	material.roughness = 0.55
	material.roughness_texture = _noise_texture(
		_noise(703, 0.04, 4, FastNoiseLite.TYPE_VALUE_CUBIC),
		null
	)
	material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED

	material.ao_enabled = true
	material.ao_texture = _noise_texture(
		_noise(704, 0.025, 3, FastNoiseLite.TYPE_SIMPLEX_SMOOTH),
		_gradient([
			[0.0, Color(0.6, 0.6, 0.6)],
			[1.0, Color(1.0, 1.0, 1.0)],
		])
	)
	material.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	material.ao_light_affect = 0.2

	material.heightmap_enabled = true
	material.heightmap_texture = _noise_texture(
		_noise(705, 0.046, 3, FastNoiseLite.TYPE_SIMPLEX_SMOOTH),
		null
	)
	material.heightmap_scale = 0.035
	material.heightmap_deep_parallax = false

	_cache["wet_sand"] = material
	return material


static func clear_cache() -> void:
	_cache.clear()


static func _noise(seed_value: int, frequency: float, octaves: int, noise_type: int) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = noise_type
	noise.frequency = frequency
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = octaves
	noise.fractal_lacunarity = 2.0
	noise.fractal_gain = 0.5
	return noise


static func _noise_texture(
	noise: FastNoiseLite,
	ramp: Gradient = null,
	as_normal: bool = false,
	bump: float = 3.0
) -> NoiseTexture2D:
	var texture := NoiseTexture2D.new()
	texture.width = _TEX_SIZE
	texture.height = _TEX_SIZE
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


static func _gradient(points: Array) -> Gradient:
	var gradient := Gradient.new()
	var colors := PackedColorArray()
	var offsets := PackedFloat32Array()
	for point in points:
		offsets.append(float(point[0]))
		colors.append(point[1])
	gradient.colors = colors
	gradient.offsets = offsets
	return gradient
