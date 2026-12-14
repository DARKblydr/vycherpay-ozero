shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;

uniform vec4 caustic_color : source_color = vec4(0.35, 0.85, 1.0, 1.0);
uniform float intensity : hint_range(0.0, 3.0, 0.01) = 0.9;
uniform float opacity : hint_range(0.0, 1.0, 0.01) = 0.55;
uniform float scale : hint_range(0.1, 8.0, 0.01) = 1.8;
uniform float speed : hint_range(0.0, 2.0, 0.01) = 0.35;

float caustic_pattern(vec2 p, float t) {
	vec2 q = p + vec2(sin(p.y * 1.7 + t), cos(p.x * 1.3 - t)) * 0.35;
	float a = sin(q.x * 3.1 + t * 1.2)
		+ sin(q.y * 4.3 - t * 0.9)
		+ sin((q.x + q.y) * 2.4 + t * 0.6);
	float b = sin(q.x * 5.7 - t * 1.5) * sin(q.y * 4.9 + t * 0.7);
	float value = clamp((a + 3.0) / 6.0, 0.0, 1.0);
	return pow(clamp(value * (0.7 + 0.3 * b), 0.0, 1.0), 2.2);
}

void fragment() {
	vec2 uv = UV * scale;
	float t = TIME * speed;
	float c = caustic_pattern(uv, t);
	c += caustic_pattern(uv * 1.9 + vec2(3.7, 1.3), t * 1.35) * 0.45;
	float alpha = clamp(c * opacity, 0.0, 0.9);
	ALBEDO = caustic_color.rgb;
	EMISSION = caustic_color.rgb * c * intensity;
	ALPHA = alpha;
}
