shader_type canvas_item;
render_mode unshaded, blend_mix;

// Wipeable warm fogged glass. One BackBufferCopy + one screen sample.
// wipe_mask is R8: 1 = fog, 0 = wiped clear. Dual backend: Mobile + Compatibility.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D wipe_mask : filter_linear, repeat_disable;
uniform sampler2D glass_mask : filter_linear, repeat_disable;
uniform float fog_amount : hint_range(0.0, 1.0) = 0.48;
uniform vec4 fog_color : source_color = vec4(0.86, 0.84, 0.80, 1.0);
uniform float clear_lod : hint_range(0.0, 2.0) = 1.0;
uniform float refraction_px : hint_range(0.0, 4.0) = 2.0;
uniform float rain_amount : hint_range(0.0, 1.0) = 0.0;
uniform float edge_gain : hint_range(0.0, 1.0) = 0.16;
uniform float breath : hint_range(0.0, 0.08) = 0.03;
uniform bool reduced_motion = false;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float rain_layer(vec2 uv, float t, vec2 grid) {
	vec2 st = uv * grid;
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
	float live = smoothstep(0.40, 0.58, n);
	return max(drop, trail_x * trail_y * 0.28) * live;
}

void fragment() {
	float mask = texture(glass_mask, UV).r;
	float wipe = texture(wipe_mask, UV).r;
	float t = reduced_motion ? 0.0 : TIME;
	// Period 10 s divides the 3600 s TIME rollover.
	float fog = clamp(wipe * fog_amount * (1.0 + breath * sin(t * 0.62831853)), 0.0, 1.0);

	float vp_h = 1.0 / max(SCREEN_PIXEL_SIZE.y, 0.000001);
	float refr = min(refraction_px * (vp_h / 720.0), 6.0);
	// Analytic offset strictly attenuated by the soft elliptical mask so zero box edge seam ever appears.
	vec2 dir = vec2(sin(UV.y * 12.0 + UV.x * 2.4), 0.42 + 0.18 * cos(UV.x * 9.0));
	vec2 offset = dir * fog * mask * refr * SCREEN_PIXEL_SIZE;
	float lod = mix(0.0, clear_lod, fog * mask);
	vec3 bg = textureLod(screen_tex, SCREEN_UV + offset, lod).rgb;

	// Soft frosted feather: peak at the wipe boundary (fog ≈ 0.5), feathered by glass mask.
	float edge = fog * (1.0 - fog) * 4.0 * edge_gain * mask;
	vec3 col = mix(bg, fog_color.rgb, fog * mask * 0.56);
	col += vec3(edge * 0.85, edge * 0.82, edge * 0.76);

	if (rain_amount > 0.0) {
		float rain_t = reduced_motion ? 0.0 : TIME * 0.55;
		float drops = max(
			rain_layer(UV, rain_t, vec2(7.0, 11.0)),
			rain_layer(UV + vec2(0.37, 0.19), rain_t * 1.18, vec2(13.0, 18.0)) * 0.62
		) * rain_amount * mask;
		col = mix(col, vec3(0.90, 0.93, 0.96), drops * 0.28);
	}

	COLOR = vec4(col, mask);
}
