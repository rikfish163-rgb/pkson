shader_type spatial;
render_mode blend_mix, depth_draw_never, unshaded;

// Reverse of ink_strike: edge fringe dissolves first, spine last, then only a faint pressed-paper ghost.
uniform float retract_ratio : hint_range(0.0, 1.0) = 0.0;
uniform float ghost_opacity : hint_range(0.0, 0.45) = 0.18;
uniform float fiber_roughness : hint_range(0.0, 1.0) = 0.65;
uniform vec4 ink_color : source_color = vec4(0.70, 0.21, 0.15, 1.0);

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void fragment() {
	vec2 uv = UV;
	float wobble = (vnoise(vec2(uv.x * 5.0, 3.7)) - 0.5) * 0.06;
	float d_line = abs(uv.y - 0.5 - wobble);
	float fibre = (vnoise(uv * 48.0) * 0.65 + vnoise(uv * 131.0 + vec2(7.3, 1.9)) * 0.35) - 0.5;

	float half_w = 0.11;
	float edge = d_line + fibre * 0.07 * fiber_roughness;
	float body = 1.0 - smoothstep(half_w - 0.02, half_w + 0.012, edge);

	// 0 at spine, 1 at outer fringe.
	float radial = clamp(edge / half_w, 0.0, 1.0);
	// Outer fringe dissolves at low retract, the spine survives until the end.
	float threshold = 1.0 - retract_ratio;
	float keep = smoothstep(radial - 0.12, radial + 0.04, threshold * 1.12 - 0.06 + fibre * 0.1 * fiber_roughness);
	float ink_a = body * keep;

	// Retracting also pulls the stroke back toward the start.
	ink_a *= 1.0 - smoothstep(1.0 - retract_ratio - 0.04, 1.0 - retract_ratio + 0.04, uv.x) * step(0.0005, retract_ratio);

	// Faint pressed-paper dent: neutral desaturated shade of the ink, shown once ink is gone.
	float lum = dot(ink_color.rgb, vec3(0.299, 0.587, 0.114));
	vec3 dent_col = vec3(lum) * 0.55;
	float dent = body * ghost_opacity * smoothstep(0.0, 0.6, retract_ratio) * (1.0 - ink_a);

	vec3 col = mix(dent_col, ink_color.rgb, ink_a);
	ALBEDO = col;
	ALPHA = clamp(ink_a + dent, 0.0, 1.0) * ink_color.a;
}
