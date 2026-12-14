class_name WorldLighting
extends RefCounted

## Освещение и атмосфера мира «Вычерпай озеро» (Godot 4.3).
##
## Профиль — PC (Forward+). Все числа вынесены в константы ниже,
## чтобы менять картинку в одном месте. Дешёвые значения для слабых
## машин включаются флагом MOBILE_PROFILE.
##
## Использование:
##     WorldLighting.apply_to($WorldEnvironment, $Sun)
##
## Ключевые идеи:
##  * небо — ProceduralSkyMaterial с солнечным диском (диск рисуется по
##    DirectionalLight3D, поэтому солнце и свет всегда согласованы);
##  * ambient и отражения берутся из неба, а не из константного цвета;
##  * ACES-тонмаппинг + умеренная экспозиция — без пересвета;
##  * SSR включён, чтобы на глянцевых непрозрачных поверхностях у воды
##    (мокрый песок, камни, металл) появлялись отражения берега;
##  * мягкие тени и светящийся диск дают блики на воде;
##  * два слоя тумана: экспоненциальный (даль) и высотный (над озером),
##    плюс лёгкий объёмный туман на ПК.

# --- Профиль ----------------------------------------------------------

## true — облегчённый профиль (без SSR/SSAO/объёмного тумана), false — PC.
const MOBILE_PROFILE: bool = false

# --- Небо (ProceduralSkyMaterial) ------------------------------------
# Дневное небо: насыщенный зенит -> светлый тёплый горизонт -> тёмная земля.

const SKY_TOP_COLOR: Color = Color("#1d4a7c")
const SKY_HORIZON_COLOR: Color = Color("#cfd9dd")
const SKY_CURVE: float = 0.14
const SKY_ENERGY: float = 1.15
const GROUND_BOTTOM_COLOR: Color = Color("#12161a")
const GROUND_HORIZON_COLOR: Color = Color("#6f7472")
const GROUND_CURVE: float = 0.06
const GROUND_ENERGY: float = 0.8
## Угол расширения засветки вокруг солнца (градусы).
const SUN_ANGLE_MAX: float = 22.0
const SUN_CURVE: float = 0.08
## Дебендинг убирает полосы на градиенте неба.
const SKY_USE_DEBANDING: bool = true
## Карта освещённости неба: 1024 достаточно для отражений воды и дешевле 2048.
const SKY_RADIANCE_SIZE: int = Sky.RADIANCE_SIZE_1024
## Инкрементальное обновление radiance-карты: качество без пересчёта каждый кадр.
const SKY_PROCESS_MODE: Sky.ProcessMode = Sky.PROCESS_MODE_INCREMENTAL

# --- Environment: окружение и тональная компрессия -------------------

const AMBIENT_SOURCE: Environment.AmbientSource = Environment.AMBIENT_SOURCE_SKY
const AMBIENT_SKY_CONTRIBUTION: float = 1.0
const AMBIENT_LIGHT_ENERGY: float = 0.75
const REFLECTION_SOURCE: Environment.ReflectionSource = Environment.REFLECTION_SOURCE_SKY
const BACKGROUND_ENERGY: float = 1.0

## ACES — кинематографичный контраст, хорошо держит блики на воде.
const TONEMAP_MODE: Environment.ToneMapper = Environment.TONE_MAPPER_ACES
const TONEMAP_EXPOSURE: float = 1.0
const TONEMAP_WHITE: float = 6.5

# --- Цветокоррекция ---------------------------------------------------

const ADJUSTMENT_ENABLED: bool = true
const ADJUSTMENT_CONTRAST: float = 1.04
const ADJUSTMENT_SATURATION: float = 1.03

# --- Glow (свечение) --------------------------------------------------
# SCREEN вместо ADDITIVE: подсветка есть, но сцена не «засвечивается».

const GLOW_INTENSITY_PC: float = 0.32
const GLOW_INTENSITY_MOBILE: float = 0.22
const GLOW_STRENGTH: float = 1.0
const GLOW_BLOOM: float = 0.05
const GLOW_HDR_THRESHOLD: float = 1.1
const GLOW_HDR_SCALE: float = 2.0
const GLOW_HDR_LUMINANCE_CAP: float = 12.0
const GLOW_BLEND_MODE: Environment.GlowBlendMode = Environment.GLOW_BLEND_MODE_SCREEN

# --- Классический туман (fog) ----------------------------------------
# Aerial perspective даёт дымку у горизонта, height fog — испарение над водой.

const FOG_MODE: Environment.FogMode = Environment.FOG_MODE_EXPONENTIAL
const FOG_LIGHT_COLOR: Color = Color("#c2ccd2")
const FOG_LIGHT_ENERGY: float = 0.55
const FOG_SUN_SCATTER: float = 0.3
const FOG_DENSITY: float = 0.0055
const FOG_AERIAL_PERSPECTIVE: float = 0.6
const FOG_SKY_AFFECT: float = 0.12
const FOG_HEIGHT: float = 2.5
const FOG_HEIGHT_DENSITY: float = 0.25

# --- Объёмный туман (volumetric fog; на мобильных отключён) ----------

const VOLUMETRIC_FOG_ENABLED: bool = true
const VOLUMETRIC_FOG_DENSITY: float = 0.008
const VOLUMETRIC_FOG_ALBEDO: Color = Color("#ccd7de")
const VOLUMETRIC_FOG_EMISSION: Color = Color("#000000")
const VOLUMETRIC_FOG_EMISSION_ENERGY: float = 0.0
const VOLUMETRIC_FOG_ANISOTROPY: float = 0.45
const VOLUMETRIC_FOG_LENGTH: float = 48.0
const VOLUMETRIC_FOG_DETAIL_SPREAD: float = 1.5
const VOLUMETRIC_FOG_GI_INJECT: float = 0.0
const VOLUMETRIC_FOG_AMBIENT_INJECT: float = 0.3
const VOLUMETRIC_FOG_SKY_AFFECT: float = 0.08
const VOLUMETRIC_FOG_TEMPORAL_REPROJECTION: bool = true
const VOLUMETRIC_FOG_TEMPORAL_AMOUNT: float = 0.5

# --- SSAO (на мобильных отключено) -----------------------------------

const SSAO_ENABLED: bool = true
const SSAO_RADIUS: float = 1.1
const SSAO_INTENSITY: float = 1.5
const SSAO_POWER: float = 1.6
const SSAO_DETAIL: float = 0.6
const SSAO_HORIZON: float = 0.06
const SSAO_SHARPNESS: float = 0.98
const SSAO_LIGHT_AFFECT: float = 0.0

# --- SSR (screen-space reflections) ----------------------------------
# В Godot 4.3 это Environment.ssr_enabled / ssr_max_steps / ssr_fade_in /
# ssr_fade_out / ssr_depth_tolerance. Отдельного «water SSSR» нет.
# SSR работает по непрозрачным поверхностям: сама вода (прозрачный
# материал, depth_draw_never) получает отражения из sky/radiance и
# спекуляра, а SSR добавляет отражения берега на мокрых камнях,
# песке и металле — это и читается как «вода с отражениями».

const SSR_ENABLED: bool = true
const SSR_MAX_STEPS: int = 64
const SSR_FADE_IN: float = 0.12
const SSR_FADE_OUT: float = 1.5
const SSR_DEPTH_TOLERANCE: float = 0.15

# --- Солнце (DirectionalLight3D) -------------------------------------
# Высота ~34° над горизонтом: тёплый свет, длинные тени и узкая
# дорожка бликов на воде (при высоком солнце блик «размазан»).

const SUN_ROTATION: Vector3 = Vector3(-34.0, -48.0, 0.0)
const SUN_COLOR: Color = Color("#ffe2b8")
const SUN_ENERGY: float = 1.5
## Угловой размер диска, градусы: виден в небе и даёт мягкую полутень.
const SUN_ANGULAR_DISTANCE: float = 1.0
const SUN_SHADOW_MAX_DISTANCE: float = 90.0
const SUN_SHADOW_SPLIT_1: float = 0.08
const SUN_SHADOW_SPLIT_2: float = 0.22
const SUN_SHADOW_SPLIT_3: float = 0.5
const SUN_SHADOW_BIAS: float = 0.02
const SUN_SHADOW_NORMAL_BIAS: float = 1.0
const SUN_SHADOW_BLUR: float = 1.15


## Создаёт готовое окружение: процедурное небо с солнечным диском,
## ambient/отражения от неба, ACES-тонмаппинг, glow, два слоя тумана,
## SSAO и SSR.
static func create_environment() -> Environment:
	var env := Environment.new()

	env.background_mode = Environment.BG_SKY
	env.sky = _create_sky()
	env.background_energy_multiplier = BACKGROUND_ENERGY

	env.ambient_light_source = AMBIENT_SOURCE
	env.ambient_light_sky_contribution = AMBIENT_SKY_CONTRIBUTION
	env.ambient_light_energy = AMBIENT_LIGHT_ENERGY
	env.reflected_light_source = REFLECTION_SOURCE

	env.tonemap_mode = TONEMAP_MODE
	env.tonemap_exposure = TONEMAP_EXPOSURE
	env.tonemap_white = TONEMAP_WHITE

	_apply_adjustment(env)
	_apply_glow(env)
	_apply_fog(env)
	_apply_volumetric_fog(env)
	_apply_ssao(env)
	_apply_ssr(env)

	return env


## Настраивает направленный свет (солнце): поворот, цвет, энергия, тени.
## Тени включены всегда: PARALLEL_4_SPLITS с каскадами до 90 м.
static func apply_sun(sun: DirectionalLight3D) -> void:
	if sun == null:
		return

	sun.rotation_degrees = SUN_ROTATION

	sun.light_color = SUN_COLOR
	sun.light_energy = SUN_ENERGY

	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = SUN_SHADOW_MAX_DISTANCE
	sun.directional_shadow_split_1 = SUN_SHADOW_SPLIT_1
	sun.directional_shadow_split_2 = SUN_SHADOW_SPLIT_2
	sun.directional_shadow_split_3 = SUN_SHADOW_SPLIT_3

	sun.shadow_bias = SUN_SHADOW_BIAS
	sun.shadow_normal_bias = SUN_SHADOW_NORMAL_BIAS
	sun.shadow_blur = SUN_SHADOW_BLUR

	sun.light_angular_distance = SUN_ANGULAR_DISTANCE


## Применяет освещение к узлам сцены одной командой.
static func apply_to(world_environment: WorldEnvironment, sun: DirectionalLight3D) -> void:
	if world_environment != null:
		world_environment.environment = create_environment()
	apply_sun(sun)


# --- Внутренние помощники --------------------------------------------

static func _create_sky() -> Sky:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = SKY_TOP_COLOR
	sky_material.sky_horizon_color = SKY_HORIZON_COLOR
	sky_material.sky_curve = SKY_CURVE
	sky_material.sky_energy_multiplier = SKY_ENERGY
	sky_material.ground_bottom_color = GROUND_BOTTOM_COLOR
	sky_material.ground_horizon_color = GROUND_HORIZON_COLOR
	sky_material.ground_curve = GROUND_CURVE
	sky_material.ground_energy_multiplier = GROUND_ENERGY
	sky_material.sun_angle_max = SUN_ANGLE_MAX
	sky_material.sun_curve = SUN_CURVE
	sky_material.use_debanding = SKY_USE_DEBANDING

	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = SKY_RADIANCE_SIZE
	sky.process_mode = SKY_PROCESS_MODE
	return sky


static func _apply_adjustment(env: Environment) -> void:
	env.adjustment_enabled = ADJUSTMENT_ENABLED
	if not ADJUSTMENT_ENABLED:
		return

	env.adjustment_brightness = 1.0
	env.adjustment_contrast = ADJUSTMENT_CONTRAST
	env.adjustment_saturation = ADJUSTMENT_SATURATION


static func _apply_glow(env: Environment) -> void:
	env.glow_enabled = true
	env.glow_intensity = GLOW_INTENSITY_MOBILE if MOBILE_PROFILE else GLOW_INTENSITY_PC
	env.glow_strength = GLOW_STRENGTH
	env.glow_bloom = GLOW_BLOOM
	env.glow_hdr_threshold = GLOW_HDR_THRESHOLD
	env.glow_hdr_scale = GLOW_HDR_SCALE
	env.glow_hdr_luminance_cap = GLOW_HDR_LUMINANCE_CAP
	env.glow_blend_mode = GLOW_BLEND_MODE


static func _apply_fog(env: Environment) -> void:
	env.fog_enabled = true
	env.fog_mode = FOG_MODE
	env.fog_light_color = FOG_LIGHT_COLOR
	env.fog_light_energy = FOG_LIGHT_ENERGY
	env.fog_sun_scatter = FOG_SUN_SCATTER
	env.fog_density = FOG_DENSITY
	env.fog_aerial_perspective = FOG_AERIAL_PERSPECTIVE
	env.fog_sky_affect = FOG_SKY_AFFECT
	env.fog_height = FOG_HEIGHT
	env.fog_height_density = FOG_HEIGHT_DENSITY


static func _apply_volumetric_fog(env: Environment) -> void:
	# На мобильных объёмный туман выключен (мобильный профиль — дешевле).
	var enabled: bool = VOLUMETRIC_FOG_ENABLED and not MOBILE_PROFILE
	env.volumetric_fog_enabled = enabled
	if not enabled:
		return

	env.volumetric_fog_density = VOLUMETRIC_FOG_DENSITY
	env.volumetric_fog_albedo = VOLUMETRIC_FOG_ALBEDO
	env.volumetric_fog_emission = VOLUMETRIC_FOG_EMISSION
	env.volumetric_fog_emission_energy = VOLUMETRIC_FOG_EMISSION_ENERGY
	env.volumetric_fog_anisotropy = VOLUMETRIC_FOG_ANISOTROPY
	env.volumetric_fog_length = VOLUMETRIC_FOG_LENGTH
	env.volumetric_fog_detail_spread = VOLUMETRIC_FOG_DETAIL_SPREAD
	env.volumetric_fog_gi_inject = VOLUMETRIC_FOG_GI_INJECT
	env.volumetric_fog_ambient_inject = VOLUMETRIC_FOG_AMBIENT_INJECT
	env.volumetric_fog_sky_affect = VOLUMETRIC_FOG_SKY_AFFECT
	env.volumetric_fog_temporal_reprojection_enabled = VOLUMETRIC_FOG_TEMPORAL_REPROJECTION
	env.volumetric_fog_temporal_reprojection_amount = VOLUMETRIC_FOG_TEMPORAL_AMOUNT


static func _apply_ssao(env: Environment) -> void:
	# На мобильных SSAO отключено.
	var enabled: bool = SSAO_ENABLED and not MOBILE_PROFILE
	env.ssao_enabled = enabled
	if not enabled:
		return

	env.ssao_radius = SSAO_RADIUS
	env.ssao_intensity = SSAO_INTENSITY
	env.ssao_power = SSAO_POWER
	env.ssao_detail = SSAO_DETAIL
	env.ssao_horizon = SSAO_HORIZON
	env.ssao_sharpness = SSAO_SHARPNESS
	env.ssao_light_affect = SSAO_LIGHT_AFFECT


static func _apply_ssr(env: Environment) -> void:
	# На мобильных SSR не поддерживается — выключаем.
	var enabled: bool = SSR_ENABLED and not MOBILE_PROFILE
	env.ssr_enabled = enabled
	if not enabled:
		return

	env.ssr_max_steps = SSR_MAX_STEPS
	env.ssr_fade_in = SSR_FADE_IN
	env.ssr_fade_out = SSR_FADE_OUT
	env.ssr_depth_tolerance = SSR_DEPTH_TOLERANCE
