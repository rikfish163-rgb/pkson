shader_type canvas_item;
render_mode unshaded;

// Pixel-safe vignette + film grain (spec 14 §3.6). No neighbour sampling, no screen texture.
uniform float vignette_strength : hint_range(0.0, 0.6) = 0.22;
uniform float grain_amount : hint_range(0.0, 0.06) = 0.018;
uniform float center_safe_radius : hint_range(0.3, 0.9) = 0.52;
uniform bool reduced_motion = false;
uniform vec4 vignette_tint : source_color = vec4(0.07, 0.04, 0.03, 1.0);

float hash_u(uvec2 p, uint t) {
	uint h = p.x * 1597334677u ^ p.y * 3812015801u ^ t * 2654435761u;
	h = (h ^ (h >> 16u)) * 2246822519u;
	h = (h ^ (h >> 13u)) * 3266489917u;
	h = h ^ (h >> 16u);
	return float(h & 0xFFFFu) / 65535.0;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p) / 1.41421356;
	// Vignette confined to the outer 25% of the frame.
	float v = smoothstep(0.75, 1.0, r);
	v *= v * (3.0 - 2.0 * v);
	float vig_a = v * vignette_strength;

	// Grain: integer pixel hash, 24fps stepped time, 0.25x inside the safe radius.
	uint step_t = reduced_motion ? 0u : uint(floor(TIME * 24.0));
	float g = hash_u(uvec2(floor(FRAGCOORD.xy)), step_t) - 0.5;
	float w = mix(0.25, 1.0, smoothstep(center_safe_radius, center_safe_radius + 0.3, length(p)));
	float grain = g * grain_amount * w;

	// Dark grain darkens with tint, light grain brightens softly; alpha stays small.
	float ga = abs(grain);
	vec3 gcol = grain >= 0.0 ? vec3(1.0, 0.96, 0.9) : vignette_tint.rgb;
	float a = clamp(vig_a + ga, 0.0, 1.0);
	vec3 col = (vignette_tint.rgb * vig_a + gcol * ga) / max(a, 0.0001);
	COLOR = vec4(col, a);
}
