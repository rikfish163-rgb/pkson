shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

uniform float rain_amount : hint_range(0.0, 1.0) = 0.85;
uniform float fog_amount : hint_range(0.0, 1.0) = 0.25;
uniform vec4 tint_color : source_color = vec4(0.62, 0.74, 0.88, 0.14);
uniform float time_scale : hint_range(0.0, 3.0) = 0.55;
// 0 night, 1 lamp, 2 overcast, 3 dusk, 4 morning (M11 3.1 sun colours; night keeps tint_color unchanged)
uniform int light_phase : hint_range(0, 4) = 0;
const vec4 phase_sun[5] = vec4[5](vec4(0.482, 0.659, 0.847, 1.0), vec4(0.612, 0.690, 0.788, 1.0), vec4(0.824, 0.847, 0.871, 1.0), vec4(1.0, 0.729, 0.478, 1.0), vec4(1.0, 0.894, 0.722, 1.0)); // M11 3.1, sRGB literals
uniform float phase_mix : hint_range(0.0, 1.0) = 0.4;
uniform float wind_tilt : hint_range(-1.0, 1.0) = 0.0;
uniform bool use_refraction = false; // reserved: no screen texture is sampled (GL Compatibility safe); only adds a faint refraction-like highlight

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float rain_layer(vec2 uv, float t, vec2 grid) {
	vec2 st = uv * grid;
	vec2 id = floor(st);
	float col_shift = hash21(vec2(id.x, 1.7));
	st.y += t * (0.35 + 0.28 * col_shift) + col_shift * 6.2831;
	id = floor(st);
	vec2 gv = fract(st) - 0.5;
	float n = hash21(id);
	float x = (n - 0.5) * 0.62;
	float y = -sin(t * 1.2 + n * 6.2831) * 0.22;
	vec2 drop_pos = gv - vec2(x, y);
	drop_pos.x *= 1.6;
	drop_pos.y *= 0.85;
	float d = length(drop_pos);
	float drop = smoothstep(0.11, 0.025, d);
	float trail_x = smoothstep(0.026, 0.006, abs(gv.x - x));
	float trail_y = smoothstep(0.0, 0.44, gv.y - y) * smoothstep(0.50, 0.04, gv.y - y);
	float trail = trail_x * trail_y * 0.30;
	return max(drop, trail) * step(0.48, n);
}

void fragment() {
	float t = TIME * time_scale;
	vec2 ruv = UV;
	ruv.x += (ruv.y - 0.5) * wind_tilt * 0.35;
	float r1 = rain_layer(ruv, t, vec2(22.0, 8.5));
	float r2 = rain_layer(ruv + vec2(0.37, 0.19), t * 1.22, vec2(34.0, 13.0)) * 0.65;
	float drops = clamp((r1 + r2) * rain_amount, 0.0, 1.0);

	vec2 edge = abs(UV - 0.5) * 2.0;
	float vignette = smoothstep(0.58, 1.0, max(edge.x, edge.y));
	float mist = clamp(fog_amount * (0.35 + 0.65 * vignette) - drops * 0.3, 0.0, 0.65);

	int ph = clamp(light_phase, 0, 4);
	vec3 base_tint = tint_color.rgb;
	if (ph > 0) {
		base_tint = mix(base_tint, phase_sun[ph].rgb, phase_mix);
	}
	vec3 hi = mix(vec3(0.86, 0.92, 0.99), phase_sun[ph].rgb, ph > 0 ? 0.25 : 0.0);
	vec3 col = mix(base_tint, hi, drops * 0.55 + mist * 0.45);
	if (use_refraction) {
		col += hi * drops * (1.0 - abs(NORMAL.z)) * 0.08;
	}
	ALBEDO = col;
	ROUGHNESS = clamp(0.06 + mist * 0.65 - drops * 0.04, 0.03, 0.82);
	METALLIC = 0.04;
	SPECULAR = 0.65;
	ALPHA = clamp(tint_color.a + mist * 0.26 + drops * 0.38, 0.03, 0.68);
}
