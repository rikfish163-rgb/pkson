shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 beam_color : source_color = vec4(1.0, 0.78, 0.48, 1.0);
uniform float intensity : hint_range(0.0, 1.5) = 0.22;
uniform float softness : hint_range(0.5, 5.0) = 2.2;
uniform float dust_modulation : hint_range(0.0, 1.0) = 0.0; // 0 = original shimmer; 1 = strong dust breathing
uniform int light_phase : hint_range(0, 4) = 0;
const vec4 phase_beam[5] = vec4[5](vec4(0.482, 0.659, 0.847, 1.0), vec4(1.0, 0.725, 0.471, 1.0), vec4(0.824, 0.847, 0.871, 1.0), vec4(1.0, 0.729, 0.478, 1.0), vec4(1.0, 0.894, 0.722, 1.0)); // M11 3.1, sRGB literals
uniform float phase_beam_mix : hint_range(0.0, 1.0) = 0.5;
uniform float night_cap : hint_range(0.0, 0.65) = 0.28; // alpha ceiling at night: never over-expose

void fragment() {
	// Fade out smoothly at cone edges (Fresnel) and along vertical length (UV.y)
	float ndotv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float edge_fade = pow(clamp(ndotv, 0.0, 1.0), softness);
	float top_fade = smoothstep(0.0, 0.14, UV.y);
	float bottom_fade = smoothstep(1.0, 0.15, UV.y);
	float shimmer = 0.94 + 0.06 * sin(TIME * 1.1 + UV.x * 12.56);
	shimmer *= 1.0 + dust_modulation * 0.35 * sin(TIME * 0.7 + UV.y * 9.0);
	float alpha = edge_fade * top_fade * bottom_fade * intensity * shimmer;
	int ph = clamp(light_phase, 0, 4);
	vec3 col = beam_color.rgb;
	col = mix(col, phase_beam[ph].rgb, phase_beam_mix);
	float cap = ph == 0 ? night_cap : 0.65;
	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, cap);
}
