shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;

// Hand-brushed ink strike-through on paper. UV.x runs along the stroke.
uniform float strike_progress : hint_range(0.0, 1.0) = 0.0;
uniform float ink_wetness : hint_range(0.0, 1.0) = 0.0;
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
	// Slight hand wobble of the centre line.
	float wobble = (vnoise(vec2(uv.x * 5.0, 3.7)) - 0.5) * 0.06;
	float d_line = abs(uv.y - 0.5 - wobble);

	// Paper fibre: two noise octaves (coarse + fine).
	float n_lo = vnoise(uv * 48.0);
	float n_hi = vnoise(uv * 131.0 + vec2(7.3, 1.9));
	float fibre = (n_lo * 0.65 + n_hi * 0.35) - 0.5;

	// Stroke half-width, tapered to a sharp tip at the advancing front.
	float tip = strike_progress;
	float behind = tip - uv.x;
	float taper = smoothstep(0.0, 0.14, behind);
	float start_in = smoothstep(0.0, 0.03, uv.x);
	float half_w = 0.11 * taper * start_in * (1.0 + ink_wetness * 0.12);

	float edge = d_line + fibre * 0.07 * fiber_roughness;
	float body = 1.0 - smoothstep(half_w - 0.02, half_w + 0.012, edge);
	body *= step(uv.x, tip) * step(0.0005, tip);

	// Interior keeps 0.12 paper grain so it never reads as a dead flat block.
	float grain = 1.0 - 0.12 * smoothstep(0.35, 0.8, n_hi);
	// Dry-brush streaks along the stroke direction.
	float streak = vnoise(vec2(uv.x * 9.0, uv.y * 90.0));
	grain *= 1.0 - 0.10 * fiber_roughness * smoothstep(0.55, 0.9, streak);

	// Wet ink: soft bleed halo and a gentle sheen that fades with dryness.
	float bleed = (1.0 - smoothstep(half_w, half_w + 0.03, edge)) * ink_wetness * 0.25;
	float sheen = ink_wetness * smoothstep(0.55, 0.0, abs(uv.y - 0.5 - wobble - 0.02) / max(half_w, 0.001));
	vec3 col = mix(ink_color.rgb, mix(ink_color.rgb, vec3(1.0), 0.35), sheen * 0.45 * body);

	ALBEDO = col;
	ALPHA = clamp(max(body * grain, bleed * taper), 0.0, 1.0) * ink_color.a;
}
