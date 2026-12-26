shader_type canvas_item;
render_mode unshaded, blend_mix;

// Local warm steam above porridge, tea, noodles, rice balls, thermos bags.
// Rise is UV scroll + a soft envelope. No NORMAL / VIEW / vertex sway.
// Canvas UV.y = 0 is the sprite top; steam is sourced at the sprite bottom.

uniform float steam_amount : hint_range(0.0, 1.0) = 0.45;
uniform float rise_speed : hint_range(0.05, 1.2) = 0.32;
uniform float curl_amp : hint_range(0.0, 0.25) = 0.10;
uniform vec4 steam_tint : source_color = vec4(0.96, 0.91, 0.84, 1.0);
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform int octaves : hint_range(2, 3) = 3;
uniform float soft_edge : hint_range(0.05, 0.4) = 0.22;
uniform bool reduced_motion = false;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	float t = reduced_motion ? 0.0 : TIME;
	float amount = reduced_motion ? steam_amount * 0.65 : steam_amount;

	// uy = 0 at the bowl / cup rim, 1 at the top of the wisp.
	float uy = 1.0 - UV.y;
	float curl = sin(uy * 6.0 + t * 0.8) * curl_amp;
	vec2 uv1 = vec2(UV.x, uy) * vec2(1.6, 2.4) + vec2(curl, -t * rise_speed);
	vec2 uv2 = vec2(UV.x, uy) * vec2(2.3, 3.1) + vec2(-curl * 0.6, -t * rise_speed * 0.62);

	float n_tex = texture(noise_tex, uv1).r * 0.65 + texture(noise_tex, uv2).r * 0.35;
	if (octaves >= 3) {
		n_tex = mix(n_tex, texture(noise_tex, uv1 * 2.03).r, 0.25);
	}

	// Procedural fallback so steam still curls when noise_tex is the default white.
	float n_proc = value_noise(uv1) * 0.65 + value_noise(uv2) * 0.35;
	if (octaves >= 3) {
		n_proc = mix(n_proc, value_noise(uv1 * 2.03), 0.25);
	}
	float n = mix(n_proc, n_tex, 0.55);
	n = smoothstep(0.28, 0.72, n);

	float env_x = smoothstep(0.0, soft_edge, UV.x) * (1.0 - smoothstep(1.0 - soft_edge, 1.0, UV.x));
	float env_y = smoothstep(0.0, 0.12, uy) * (1.0 - smoothstep(0.55, 1.0, uy));
	float a = clamp(n * env_x * env_y * amount, 0.0, 0.55);
	COLOR = vec4(steam_tint.rgb, a);
}
