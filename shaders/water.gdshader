shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, diffuse_burley, specular_schlick_ggx;

// ===========================================================================
// Вода озера (Godot 4.3, Forward+).
// - 6 волн Герстнера в вершинном шейдере с аналитическими касательными,
//   нормалями и нормализованной высотой гребня;
// - процедурные капиллярные волны в пиксельном шейдере (аналитический
//   градиент, без внешних текстур) для микрорельефа и бликов;
// - поглощение по глубине через закон Бугера — Ламберта — Бэра (exp);
// - Fresnel по Шлику (F0 = 0.02) + экранное отражение с параллаксом,
//   размытием по мип-уровню и затуханием у краёв экрана (fallback на sky_color);
// - планарное отражение из SubViewport с зеркальной камерой
//   (planar_reflection_texture / strength / flip_x / flip_y): смешивается с
//   экранным по Fresnel, у краёв Viewport мягко уходит в sky_color;
//   при strength = 0 не влияет на кадр (поведение прежнее);
// - depth-aware преломление с отбраковкой силуэтов и clamp по краю экрана;
// - пена у берега (по глубине сцены) и на гребнях волн (по высоте гребня)
//   с процедурным fBm-шумом;
// - микро-шероховатость для солнечных блikов.
// ===========================================================================

// --- Цвета и прозрачность --------------------------------------------------
uniform vec4 shallow_color : source_color = vec4(0.10, 0.52, 0.60, 1.0);
uniform vec4 deep_color : source_color = vec4(0.01, 0.07, 0.15, 1.0);
uniform vec4 foam_color : source_color = vec4(0.92, 0.98, 1.0, 1.0);
uniform vec4 sky_color : source_color = vec4(0.45, 0.66, 0.86, 1.0);
// Спектр поглощения воды (1/м): красный уходит быстрее всего.
uniform vec4 absorption_color : source_color = vec4(0.62, 0.16, 0.09, 1.0);

uniform float alpha_shallow : hint_range(0.05, 1.0, 0.01) = 0.32;
uniform float alpha_deep : hint_range(0.0, 1.0, 0.01) = 0.88;
uniform float depth_fade : hint_range(0.1, 20.0, 0.1) = 3.2;
uniform float water_roughness : hint_range(0.0, 0.6, 0.01) = 0.07;
uniform float absorption_density : hint_range(0.0, 4.0, 0.01) = 0.45;
uniform float detail_roughness : hint_range(0.0, 1.0, 0.01) = 0.40;
uniform sampler2D normal_texture : hint_normal;
uniform float normal_scale : hint_range(0.01, 1.0, 0.01) = 0.12;
uniform float normal_strength : hint_range(0.0, 2.0, 0.01) = 0.0;

// --- Волны: общий множитель + 6 волн Герстнера ----------------------------
uniform float wave_height : hint_range(0.0, 1.0, 0.01) = 0.12;
uniform float fill : hint_range(0.0, 1.0, 0.01) = 1.0;
uniform float wave_speed_global : hint_range(0.0, 3.0, 0.01) = 1.0;

uniform vec2 wave_dir_1 = vec2(1.0, 0.18);
uniform float wave_length_1 : hint_range(2.0, 40.0, 0.1) = 9.0;
uniform float wave_amp_1 : hint_range(0.0, 2.0, 0.01) = 0.55;
uniform float wave_steep_1 : hint_range(0.0, 0.95, 0.01) = 0.55;
uniform float wave_speed_1 : hint_range(0.0, 3.0, 0.01) = 1.00;

uniform vec2 wave_dir_2 = vec2(-0.62, 0.79);
uniform float wave_length_2 : hint_range(2.0, 40.0, 0.1) = 5.5;
uniform float wave_amp_2 : hint_range(0.0, 2.0, 0.01) = 0.34;
uniform float wave_steep_2 : hint_range(0.0, 0.95, 0.01) = 0.45;
uniform float wave_speed_2 : hint_range(0.0, 3.0, 0.01) = 1.25;

uniform vec2 wave_dir_3 = vec2(0.35, -0.94);
uniform float wave_length_3 : hint_range(2.0, 40.0, 0.1) = 3.4;
uniform float wave_amp_3 : hint_range(0.0, 2.0, 0.01) = 0.20;
uniform float wave_steep_3 : hint_range(0.0, 0.95, 0.01) = 0.35;
uniform float wave_speed_3 : hint_range(0.0, 3.0, 0.01) = 0.90;

uniform vec2 wave_dir_4 = vec2(-0.85, -0.53);
uniform float wave_length_4 : hint_range(2.0, 40.0, 0.1) = 13.0;
uniform float wave_amp_4 : hint_range(0.0, 2.0, 0.01) = 0.42;
uniform float wave_steep_4 : hint_range(0.0, 0.95, 0.01) = 0.50;
uniform float wave_speed_4 : hint_range(0.0, 3.0, 0.01) = 0.70;

// Дополнительные волны: ломают регулярность первых четырёх.
uniform vec2 wave_dir_5 = vec2(0.72, 0.69);
uniform float wave_length_5 : hint_range(2.0, 40.0, 0.1) = 7.0;
uniform float wave_amp_5 : hint_range(0.0, 2.0, 0.01) = 0.22;
uniform float wave_steep_5 : hint_range(0.0, 0.95, 0.01) = 0.40;
uniform float wave_speed_5 : hint_range(0.0, 3.0, 0.01) = 1.10;

uniform vec2 wave_dir_6 = vec2(-0.28, -0.96);
uniform float wave_length_6 : hint_range(2.0, 40.0, 0.1) = 4.2;
uniform float wave_amp_6 : hint_range(0.0, 2.0, 0.01) = 0.14;
uniform float wave_steep_6 : hint_range(0.0, 0.95, 0.01) = 0.30;
uniform float wave_speed_6 : hint_range(0.0, 3.0, 0.01) = 1.45;

// --- Фрагментные (капиллярные) волны --------------------------------------
uniform float capillary_strength : hint_range(0.0, 3.0, 0.01) = 0.60;
uniform float capillary_scale : hint_range(0.5, 40.0, 0.1) = 6.0;
uniform float capillary_speed : hint_range(0.0, 2.0, 0.01) = 0.85;

// --- Пена, преломление, отражение ----------------------------------------
uniform float foam_depth : hint_range(0.0, 2.0, 0.01) = 0.38;
uniform float foam_intensity : hint_range(0.0, 1.0, 0.01) = 0.85;
uniform float foam_scale : hint_range(0.5, 20.0, 0.1) = 5.0;
uniform float foam_power : hint_range(0.1, 3.0, 0.01) = 1.1;
uniform float foam_crest_threshold : hint_range(0.0, 1.0, 0.01) = 0.68;

uniform float refraction_strength : hint_range(0.0, 0.2, 0.001) = 0.035;
// Масштаб отражения (1.0 = физический Fresnel воды, меньше — приглушённый).
uniform float reflection_strength : hint_range(0.0, 1.0, 0.01) = 0.85;
uniform float fresnel_power : hint_range(1.0, 8.0, 0.1) = 3.0;
// F0 воды по Шлику. fresnel_power = 3.0 даёт классический показатель 5.0.
uniform float reflectance_f0 : hint_range(0.0, 0.1, 0.001) = 0.02;
uniform float reflection_parallax : hint_range(0.0, 1.0, 0.01) = 0.55;
uniform float reflection_blur : hint_range(0.0, 5.0, 0.01) = 1.30;
uniform float reflection_distortion : hint_range(0.0, 0.08, 0.001) = 0.020;
uniform float reflection_ray_length : hint_range(1.0, 60.0, 0.5) = 14.0;

uniform sampler2D depth_texture : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;

// --- Планарное отражение из SubViewport -----------------------------------
// Текстура рендерится отдельной зеркальной камерой (SubViewport) в том же
// кадре, поэтому выборка идёт по экранной проекции (SCREEN_UV). strength = 0
// полностью отключает слой: кадр остаётся прежним (только screen-space).
uniform sampler2D planar_reflection_texture : hint_default_black, filter_linear, repeat_disable;
uniform float planar_reflection_strength : hint_range(0.0, 1.0, 0.01) = 0.0;
// Ориентация изображения относительно SCREEN_UV (0,0 = левый верхний угол).
// flip_x меняет местами левый/правый край, flip_y — верх/низ; включаются
// ровно те, которые нужны конфигурации зеркальной камеры.
uniform bool planar_reflection_flip_x = false;
uniform bool planar_reflection_flip_y = false;
// Дополнительный сдвиг выборки по нормали (в долях экрана) и ширина мягкого
// перехода к sky_color у краёв Viewport, чтобы не было резких швов.
uniform float planar_reflection_distortion : hint_range(0.0, 0.05, 0.001) = 0.012;
uniform float planar_reflection_edge_fade : hint_range(0.0, 0.5, 0.01) = 0.10;

varying vec3 world_pos;
varying vec3 world_normal;
varying float shore_falloff;
varying float crest;

// ---------------------------------------------------------------------------
// Процедурный шум (аналог value noise + fBm), без внешних текстур
// ---------------------------------------------------------------------------
float hash_2d(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash_2d(i);
	float b = hash_2d(i + vec2(1.0, 0.0));
	float c = hash_2d(i + vec2(0.0, 1.0));
	float d = hash_2d(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm2(vec2 p) {
	float value = 0.0;
	float amplitude = 0.55;
	for (int octave = 0; octave < 3; octave++) {
		value += amplitude * value_noise(p);
		p = p * 2.03 + vec2(17.1, 9.3);
		amplitude *= 0.5;
	}
	return value;
}

// ---------------------------------------------------------------------------
// Волна Герстнера. Смещение, касательная, бинормаль и высота гребня.
// Касательные/бинормали — точные аналитические производные поверхности.
// ---------------------------------------------------------------------------
void gerstner_wave(
		vec2 p, float t,
		vec2 direction, float wavelength, float amplitude,
		float steepness, float speed,
		inout vec3 displacement, inout vec3 tangent, inout vec3 binormal,
		inout float crest_height, inout float amplitude_sum) {
	vec2 d = normalize(direction + vec2(0.0001, 0.0));
	float k = TAU / max(wavelength, 0.5);
	float c = sqrt(9.81 / k) * speed;
	float phase = k * (dot(d, p) - c * t);
	float s = sin(phase);
	float co = cos(phase);
	float qa = steepness * amplitude;
	float kqa = k * qa;

	displacement.x += d.x * qa * co;
	displacement.z += d.y * qa * co;
	displacement.y += amplitude * s;

	tangent.x += -d.x * d.x * kqa * s;
	tangent.y += d.x * k * amplitude * co;
	tangent.z += -d.x * d.y * kqa * s;

	binormal.x += -d.x * d.y * kqa * s;
	binormal.y += d.y * k * amplitude * co;
	binormal.z += -d.y * d.y * kqa * s;

	crest_height += amplitude * s;
	amplitude_sum += amplitude;
}

void vertex() {
	vec3 base_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * wave_speed_global;
	float amp_scale = wave_height * mix(0.55, 1.0, clamp(fill, 0.0, 1.0));

	vec3 displacement = vec3(0.0);
	vec3 tangent = vec3(1.0, 0.0, 0.0);
	vec3 binormal = vec3(0.0, 0.0, 1.0);
	float crest_height = 0.0;
	float amplitude_sum = 0.0001;

	gerstner_wave(base_world.xz, t, wave_dir_1, wave_length_1, wave_amp_1 * amp_scale,
		wave_steep_1, wave_speed_1, displacement, tangent, binormal, crest_height, amplitude_sum);
	gerstner_wave(base_world.xz, t, wave_dir_2, wave_length_2, wave_amp_2 * amp_scale,
		wave_steep_2, wave_speed_2, displacement, tangent, binormal, crest_height, amplitude_sum);
	gerstner_wave(base_world.xz, t, wave_dir_3, wave_length_3, wave_amp_3 * amp_scale,
		wave_steep_3, wave_speed_3, displacement, tangent, binormal, crest_height, amplitude_sum);
	gerstner_wave(base_world.xz, t, wave_dir_4, wave_length_4, wave_amp_4 * amp_scale,
		wave_steep_4, wave_speed_4, displacement, tangent, binormal, crest_height, amplitude_sum);
	gerstner_wave(base_world.xz, t, wave_dir_5, wave_length_5, wave_amp_5 * amp_scale,
		wave_steep_5, wave_speed_5, displacement, tangent, binormal, crest_height, amplitude_sum);
	gerstner_wave(base_world.xz, t, wave_dir_6, wave_length_6, wave_amp_6 * amp_scale,
		wave_steep_6, wave_speed_6, displacement, tangent, binormal, crest_height, amplitude_sum);

	vec3 model_scale = vec3(
		max(length(MODEL_MATRIX[0].xyz), 0.001),
		max(length(MODEL_MATRIX[1].xyz), 0.001),
		max(length(MODEL_MATRIX[2].xyz), 0.001)
	);
	VERTEX += displacement / model_scale;

	// Нормаль поверхности: cross(бинормаль, касательная) даёт +Y,
	// дополнительная проверка исключает перевёрнутую нормаль при
	// накоплении крутизны волн.
	vec3 surface_normal = cross(binormal, tangent);
	surface_normal = normalize(surface_normal + vec3(0.0, 0.0001, 0.0));
	if (surface_normal.y < 0.0) {
		surface_normal = -surface_normal;
	}

	world_normal = surface_normal;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	shore_falloff = clamp(UV.y, 0.0, 1.0);
	crest = clamp(crest_height / max(amplitude_sum, 0.0001) * 0.5 + 0.5, 0.0, 1.0);

	// Нормаль в пространстве модели (масштаб модели однороден по XZ).
	NORMAL = normalize(surface_normal / model_scale);
}

// ---------------------------------------------------------------------------
// Глубина сцены в метрах по буферу глубины (reversed-Z в Godot 4).
// Матрица передаётся параметром: встроенные переменные в Godot 4
// доступны только внутри main-функций шейдера.
// ---------------------------------------------------------------------------
float scene_view_depth(vec2 uv, mat4 inv_projection) {
	float raw_depth = texture(depth_texture, clamp(uv, vec2(0.0), vec2(1.0))).r;
	if (raw_depth < 0.00001) {
		// Небо / отсутствие геометрии за водой.
		return 2000.0;
	}
	vec4 ndc = vec4(uv * 2.0 - 1.0, raw_depth, 1.0);
	vec4 view_position = inv_projection * ndc;
	if (abs(view_position.w) < 0.000001) {
		return 2000.0;
	}
	return max(-(view_position.z / view_position.w), 0.0);
}

// Аналитический наклон (градиент высоты) капиллярных волн.
vec2 capillary_slope(vec2 p, float t) {
	vec2 slope = vec2(0.0);
	float k = capillary_scale;

	vec2 d1 = normalize(vec2(0.86, 0.51));
	float f1 = k * 1.00 * dot(d1, p) - sqrt(9.81 * k * 1.00) * t * capillary_speed * 0.16;
	slope += d1 * (0.020 * cos(f1) * k * 1.00);

	vec2 d2 = normalize(vec2(-0.42, 0.91));
	float f2 = k * 1.73 * dot(d2, p) - sqrt(9.81 * k * 1.73) * t * capillary_speed * 0.16;
	slope += d2 * (0.013 * cos(f2) * k * 1.73);

	vec2 d3 = normalize(vec2(0.31, -0.95));
	float f3 = k * 2.81 * dot(d3, p) - sqrt(9.81 * k * 2.81) * t * capillary_speed * 0.16;
	slope += d3 * (0.007 * cos(f3) * k * 2.81);

	return slope;
}

// Ориентация выборки планарного отражения: флипы применяются к базовому UV
// до добавления искажения по нормали, чтобы сдвиг всегда шёл по экрану.
vec2 planar_flip_uv(vec2 uv) {
	vec2 result = uv;
	if (planar_reflection_flip_x) {
		result.x = 1.0 - result.x;
	}
	if (planar_reflection_flip_y) {
		result.y = 1.0 - result.y;
	}
	return result;
}

void fragment() {
	// --- Геометрия кадра ---------------------------------------------------
	float surface_depth = max(-VERTEX.z, 0.0);
	float sea_floor_depth = scene_view_depth(SCREEN_UV, INV_PROJECTION_MATRIX);
	float water_depth = clamp(sea_floor_depth - surface_depth, 0.0, 200.0);
	float depth_norm = 1.0 - exp(-water_depth / max(depth_fade, 0.001));

	// --- Нормаль: базовая волна + капиллярный микрорельеф ------------------
	vec3 base_normal = normalize(world_normal);
	vec3 resolved_normal = base_normal;
	if (abs(base_normal.y) < 0.05) {
		resolved_normal = vec3(0.0, 1.0, 0.0);
	}
	vec2 slope = vec2(resolved_normal.x, resolved_normal.z) / max(resolved_normal.y, 0.15);
	slope += capillary_slope(world_pos.xz, TIME) * capillary_strength;
	vec3 detail_normal = texture(
		normal_texture,
		world_pos.xz * normal_scale + vec2(TIME * 0.012, -TIME * 0.009)
	).rgb;
	slope += (detail_normal.xy * 2.0 - 1.0) * normal_strength;
	vec3 normal_world = normalize(vec3(slope.x, 1.0, slope.y));

	// Мировое пространство → пространство вида: столбцы INV_VIEW_MATRIX —
	// это оси камеры в мире (VIEW_MATRIX в Godot 4 — это world → view).
	vec3 normal_view = normalize(vec3(
		dot(normal_world, INV_VIEW_MATRIX[0].xyz),
		dot(normal_world, INV_VIEW_MATRIX[1].xyz),
		dot(normal_world, INV_VIEW_MATRIX[2].xyz)
	));

	vec3 view_dir = normalize(-VERTEX);

	// --- Преломление: сдвиг только внутрь экрана, без силуэтных артефактов -
	vec2 refract_offset = vec2(normal_view.x, -normal_view.y)
		* refraction_strength
		* mix(0.25, 1.0, depth_norm);
	vec2 refract_uv = clamp(SCREEN_UV + refract_offset, vec2(0.002), vec2(0.998));
	float refract_depth = scene_view_depth(refract_uv, INV_PROJECTION_MATRIX);
	if (refract_depth < surface_depth + 0.05) {
		// За сдвигом геометрия ближе воды — берём исходный пиксель.
		refract_uv = SCREEN_UV;
	}
	vec3 refracted = texture(screen_texture, refract_uv).rgb;

	// --- Поглощение по глубине: закон Бугера — Ламберта — Бэра -------------
	vec3 transmittance = exp(-absorption_color.rgb * absorption_density * water_depth);
	vec3 scatter_color = mix(shallow_color.rgb, deep_color.rgb, depth_norm);
	vec3 body_color = refracted * transmittance + scatter_color * (1.0 - transmittance);

	// --- Fresnel (Шлик) ----------------------------------------------------
	float fresnel_exp = clamp(5.0 * (fresnel_power / 3.0), 1.0, 16.0);
	float ndv = clamp(dot(normal_view, view_dir), 0.0, 1.0);
	float fresnel = reflectance_f0 + (1.0 - reflectance_f0) * pow(1.0 - ndv, fresnel_exp);
	float reflect_amount = clamp(fresnel * reflection_strength, 0.0, 1.0);

	// --- Отражение: экранное, с параллаксом по направлению отражения -------
	vec3 reflect_dir = reflect(-view_dir, normal_view);
	vec4 reflected_clip = PROJECTION_MATRIX
		* vec4(VERTEX + reflect_dir * reflection_ray_length, 1.0);
	vec2 reflected_uv = SCREEN_UV;
	float reflected_valid = 0.0;
	if (reflected_clip.w > 0.001) {
		reflected_uv = (reflected_clip.xy / reflected_clip.w) * vec2(0.5, -0.5) + 0.5;
		reflected_valid = 1.0;
	}
	vec2 reflection_offset = vec2(normal_view.x, -normal_view.y) * reflection_distortion;
	vec2 reflection_uv = mix(
		SCREEN_UV,
		reflected_uv,
		clamp(reflection_parallax, 0.0, 1.0) * reflected_valid
	) + reflection_offset;
	vec2 border_fade = smoothstep(vec2(0.0), vec2(0.14), reflection_uv)
		* smoothstep(vec2(0.0), vec2(0.14), 1.0 - reflection_uv);
	float reflection_mask = clamp(border_fade.x * border_fade.y, 0.0, 1.0);
	vec3 reflected = textureLod(
		screen_texture,
		clamp(reflection_uv, vec2(0.001), vec2(0.999)),
		clamp(reflection_blur, 0.0, 5.0)
	).rgb;
	reflected = mix(sky_color.rgb, reflected, reflection_mask);

	// --- Планарное отражение (SubViewport, зеркальная камера) ---------------
	// Выборка идёт по экранной проекции пикселя (SCREEN_UV) с учётом
	// ориентации конкретного Viewport (flip_x/flip_y) и малого искажения по
	// нормали. У краёв Viewport выборка мягко заменяется на sky_color, чтобы
	// не было резких швов; смешение со screen-space — по Fresnel (у горизонта
	// планарное отражение доминирует, при взгляде сверху остаётся экранное).
	vec3 planar_reflected = reflected;
	if (planar_reflection_strength > 0.0001) {
		vec2 planar_uv = planar_flip_uv(SCREEN_UV);
		planar_uv += vec2(normal_view.x, -normal_view.y) * planar_reflection_distortion;
		planar_uv = clamp(planar_uv, vec2(0.0), vec2(1.0));

		float planar_fade = max(planar_reflection_edge_fade, 0.001);
		vec2 planar_border = smoothstep(vec2(0.0), vec2(planar_fade), planar_uv)
			* smoothstep(vec2(0.0), vec2(planar_fade), 1.0 - planar_uv);
		float planar_mask = clamp(planar_border.x * planar_border.y, 0.0, 1.0);

		vec3 planar_sample = textureLod(planar_reflection_texture, planar_uv, 0.0).rgb;
		// Края Viewport: плавный уход в цвет неба (без шва).
		planar_reflected = mix(sky_color.rgb, planar_sample, planar_mask);

		// Fresnel-вес: 1 - ndv = 1 у скользящего взгляда, 0 при взгляде сверху.
		float grazing = smoothstep(0.04, 0.55, 1.0 - ndv);
		float planar_weight = clamp(
			planar_reflection_strength * planar_mask * mix(0.40, 1.0, grazing),
			0.0, 1.0
		);
		planar_reflected = mix(reflected, planar_reflected, planar_weight);
	}
	reflected = planar_reflected;

	// --- Пена: у берега по глубине + на гребнях волн -----------------------
	vec2 foam_coord = world_pos.xz * max(foam_scale, 0.01);
	float foam_noise = fbm2(foam_coord * 0.35 + vec2(TIME * 0.15, -TIME * 0.11));
	float foam_noise_fine = fbm2(foam_coord * 0.95 - vec2(TIME * 0.31, TIME * 0.23));

	float shore_band = 1.0 - smoothstep(0.0, max(foam_depth, 0.001), water_depth);
	float shore_rim = smoothstep(0.88, 1.0, shore_falloff);
	float shore_foam = max(shore_band, shore_rim * 0.6) * (0.30 + 0.90 * foam_noise);

	float crest_mask = smoothstep(foam_crest_threshold, 1.0, crest);
	float crest_foam = crest_mask * pow(clamp(0.35 + 0.85 * foam_noise_fine, 0.0, 1.0), 1.4);

	float foam = max(shore_foam, crest_foam) * foam_intensity;
	foam = smoothstep(0.16, 0.86, foam);
	foam = clamp(pow(foam, max(foam_power, 0.1)), 0.0, 0.94);

	// --- Материал ----------------------------------------------------------
	float base_alpha = mix(alpha_shallow, alpha_deep, depth_norm);
	float surface_alpha = mix(base_alpha, 1.0, clamp(max(foam, reflect_amount), 0.0, 1.0));

	// Микро-шероховатость: блик солнца «дышит» по поверхности.
	float rough = mix(water_roughness, 0.55, foam);
	rough += detail_roughness * 0.18 * (foam_noise_fine - 0.35);
	rough = clamp(rough, 0.02, 0.9);

	NORMAL = normal_view;
	ALBEDO = body_color;
	ALPHA = clamp(surface_alpha, 0.0, 1.0);
	ROUGHNESS = rough;
	METALLIC = 0.0;
	SPECULAR = 0.55;
	EMISSION = reflected * reflect_amount + foam_color.rgb * foam * 0.04;
}
