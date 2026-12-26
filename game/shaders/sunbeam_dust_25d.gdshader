shader_type canvas_item;
render_mode unshaded, blend_add;

// 2.5D sunbeam + backlit dust. Shape comes from an author mask, not volumetric lighting.
// Dual backend: Vulkan Mobile + gl_compatibility. No screen/depth reads.

uniform sampler2D beam_mask : filter_linear, repeat_disable;
uniform vec4 beam_tint : source_color = vec4(1.0, 0.89, 0.72, 1.0);
uniform float beam_strength : hint_range(0.0, 0.35) = 0.16;
uniform float dust_amount : hint_range(0.0, 1.0) = 0.35;
uniform float dust_speed : hint_range(0.0, 0.4) = 0.08;
uniform float modulate_amp : hint_range(0.0, 0.05) = 0.04;
uniform float night_cap : hint_range(0.0, 0.28) = 0.18;
uniform int light_phase : hint_range(0, 4) = 4;
uniform bool reduced_motion = false;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	float t = reduced_motion ? 0.0 : TIME;
	float shape = texture(beam_mask, UV).r;

	// Soft longitudinal envelope. UV.y = 0 at the source (window / lamp).
	float fade = smoothstep(0.0, 0.12, UV.y) * (1.0 - smoothstep(0.82, 1.0, UV.y));

	// Slow 3–5% breath; frozen when reduced_motion is on.
	float breath = 1.0 + modulate_amp * sin(t * 0.7);

	// Sparse backlit motes drifting with the shaft. Hash only, no extra texture.
	vec2 dust_uv = (UV + vec2(t * dust_speed * 0.18, -t * dust_speed)) * 80.0;
	float dust_cell = hash21(floor(dust_uv) + floor(vec2(t * 8.0, t * 5.0)));
	float dust = smoothstep(0.955, 0.992, dust_cell);
	float dust_spark = dust * (0.55 + 0.45 * hash21(floor(dust_uv) + vec2(19.7, 7.3)));

	float strength = beam_strength;
	if (light_phase == 0) {
		strength *= 0.45;
	}

	float a = shape * fade * strength * breath;
	a += dust_spark * dust_amount * shape * fade * 0.12;

	float cap = (light_phase == 0) ? night_cap : 0.35;
	COLOR = vec4(beam_tint.rgb, clamp(a, 0.0, cap));
}
