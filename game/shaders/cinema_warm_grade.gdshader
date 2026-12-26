shader_type canvas_item;
render_mode unshaded, blend_mix;

// Full-frame cinema overlay: warm lift, delicate vignette, ultra-fine grain.
// Semi-transparent veil — never multiplies the plate to black. Zero texture samples.

uniform float vignette_strength : hint_range(0.0, 0.16) = 0.08;
uniform float grain_amount : hint_range(0.0, 0.012) = 0.008;
uniform float warm_lift : hint_range(0.0, 0.08) = 0.03;
uniform vec4 warm_tint : source_color = vec4(0.42, 0.34, 0.28, 1.0);
uniform float center_safe_radius : hint_range(0.3, 0.9) = 0.55;
uniform float exposure : hint_range(0.92, 1.08) = 1.0;
uniform bool reduced_motion = false;
uniform bool grade_enabled = true;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float hash_u(vec2 p, float t) {
	return hash21(p + vec2(t * 17.0, t * 9.0));
}

void fragment() {
	if (!grade_enabled) {
		COLOR = vec4(0.0);
	} else {
		vec2 p = (UV - 0.5) * 2.0;
		float r = length(p) / 1.41421356;

		// Vignette lives only in the outer 25% of the frame. Default 0.08, never a dark void.
		float v = smoothstep(0.75, 1.0, r);
		v *= v * (3.0 - 2.0 * v);
		float vig_a = v * vignette_strength;

		// 24 fps stepped grain. Center subtitle safe-radius keeps 0.25x amplitude.
		float step_t = reduced_motion ? 0.0 : floor(TIME * 24.0);
		float g = hash_u(floor(FRAGCOORD.xy), step_t) - 0.5;
		float w = mix(0.25, 1.0, smoothstep(center_safe_radius, center_safe_radius + 0.3, length(p)));
		float grain = g * grain_amount * w;
		float ga = abs(grain);
		vec3 gcol = grain >= 0.0 ? vec3(0.98, 0.95, 0.90) : warm_tint.rgb;

		// Warm lift is a light veil (rain-slate / amber-lamp / honey-dusk / golden-morning
		// is driven by SceneLook writing warm_tint + warm_lift + exposure).
		float lift_a = warm_lift * 0.15;
		float a = clamp(vig_a + ga + lift_a, 0.0, 0.22);
		vec3 col = (warm_tint.rgb * vig_a + gcol * ga + vec3(warm_lift) * 0.35) / max(a, 0.0001);
		col *= exposure;
		COLOR = vec4(col, a);
	}
}
