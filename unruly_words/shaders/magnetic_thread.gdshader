shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// M14 §3.4 magnetic thread: mesh runs along UV.x (0..1), UV.y across thickness.
uniform float tension : hint_range(0.0, 1.5) = 0.4;
uniform float snap_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 thread_color : source_color = vec4(0.84, 0.30, 0.22, 1.0);
// 1.0 = normal; 0.0 = reduced-motion: snap flash brightness jump capped at 15%, no tremor.
uniform float reduced_motion_scale : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	float u = clamp(UV.x, 0.0, 1.0);
	float sag = (1.0 - clamp(tension, 0.0, 1.0)) * 0.06;
	VERTEX.y -= sag * 4.0 * u * (1.0 - u);
	if (tension > 1.0) {
		float k = clamp((tension - 1.0) / 0.5, 0.0, 1.0);
		VERTEX.y += sin(TIME * 18.0 * TAU + u * 9.0) * 0.004 * k * reduced_motion_scale * sin(u * PI);
	}
}

void fragment() {
	float across = abs(UV.y * 2.0 - 1.0);
	float body = 1.0 - smoothstep(0.55, 1.0, across);

	// Diagonal twisted-rope strands.
	float twist = fract((UV.x * 28.0 + UV.y * 3.0) * 1.0);
	float strand = smoothstep(0.0, 0.18, twist) * (1.0 - smoothstep(0.55, 0.8, twist));
	float rope = mix(0.72, 1.0, strand);

	// Tension pulse running along the thread.
	float pulse = fract(UV.x * 6.0 - TIME * (1.2 + tension * 2.5));
	pulse = smoothstep(0.7, 1.0, pulse) * (1.0 - smoothstep(0.97, 1.0, pulse));
	float pulse_gain = clamp(tension, 0.0, 1.5) * 0.35;

	vec3 col = thread_color.rgb * rope;
	col += thread_color.rgb * pulse * pulse_gain;

	// Snap flash: bounded brightness lift; reduced-motion keeps it <= 15%.
	float flash_gain = mix(0.15, 0.6, reduced_motion_scale);
	col *= 1.0 + snap_flash * flash_gain;

	float end_fade = smoothstep(0.0, 0.04, UV.x) * (1.0 - smoothstep(0.96, 1.0, UV.x));
	ALBEDO = col;
	ALPHA = clamp(body * end_fade * thread_color.a, 0.0, 1.0);
}
