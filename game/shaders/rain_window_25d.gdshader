shader_type canvas_item;
render_mode unshaded, blend_mix;

// 2.5D rain on aluminum / bus glass. Local rect only. Zero screen reads.
// Dual backend: Vulkan Mobile + gl_compatibility.

uniform float rain_amount : hint_range(0.0, 1.0) = 0.72;
uniform float fog_amount : hint_range(0.0, 1.0) = 0.18;
uniform float time_scale : hint_range(0.0, 2.0) = 0.55;
uniform float wind_tilt : hint_range(-0.4, 0.4) = 0.08;
uniform float drop_scale : hint_range(0.6, 1.6) = 1.0;
uniform float highlight_gain : hint_range(0.0, 1.0) = 0.35;
uniform vec4 tint_color : source_color = vec4(0.62, 0.74, 0.88, 0.16);
uniform sampler2D glass_mask : filter_linear, repeat_disable;
uniform bool reduced_motion = false;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// One rain cell: a soft bead plus a short trickle. Two hashes, legal smoothstep edges.
float rain_layer(vec2 uv, float t, vec2 grid) {
	vec2 st = uv * (grid / max(drop_scale, 0.001));
	vec2 id = floor(st);
	float col_shift = hash21(vec2(id.x, 1.7));
	st.y += t * (0.28 + 0.22 * col_shift) + col_shift * 6.2831853;
	id = floor(st);
	vec2 gv = fract(st) - 0.5;
	float n = hash21(id);
	float x = (n - 0.5) * 0.58;
	float y = -sin(t * 0.9 + n * 6.2831853) * 0.16;
	vec2 drop_pos = gv - vec2(x, y);
	drop_pos.x *= 1.55;
	drop_pos.y *= 0.82;
	float d = length(drop_pos);
	float drop = 1.0 - smoothstep(0.028, 0.118, d);
	float trail_x = 1.0 - smoothstep(0.007, 0.030, abs(gv.x - x));
	float along = gv.y - y;
	float trail_y = smoothstep(0.0, 0.10, along) * (1.0 - smoothstep(0.26, 0.48, along));
	float trail = trail_x * trail_y * 0.28;
	float live = smoothstep(0.40, 0.58, n);
	return max(drop, trail) * live;
}

void fragment() {
	float t = reduced_motion ? 0.0 : TIME * time_scale;
	vec2 uv = UV + vec2(wind_tilt * UV.y, 0.0);

	float layer_a = rain_layer(uv, t, vec2(7.0, 11.0));
	float layer_b = rain_layer(uv + vec2(0.37, 0.19), t * 1.18, vec2(13.0, 18.0)) * 0.62;
	float drops = clamp(max(layer_a, layer_b) * rain_amount, 0.0, 1.0);

	// Inner mist is static; wipe belongs to condensation_wipe.
	float fog = fog_amount * 0.35;
	float mask = texture(glass_mask, UV).r * texture(TEXTURE, UV).a;

	vec3 col = mix(tint_color.rgb, vec3(0.90, 0.93, 0.96), drops * highlight_gain);
	col = mix(col, vec3(0.84, 0.86, 0.88), fog * 0.55);
	float alpha = clamp((tint_color.a + drops * 0.42 + fog) * mask, 0.0, 0.55);
	COLOR = vec4(col, alpha);
}
