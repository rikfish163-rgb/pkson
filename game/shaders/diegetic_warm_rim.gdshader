shader_type canvas_item;
render_mode unshaded, blend_mix;

// Diegetic warm rim for the single focused tactile prop.
// Replaces floating text tooltips. Shader does not read input; scripts drive uniforms.

uniform sampler2D response_mask : filter_linear, repeat_disable;
uniform float response_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 response_tint : source_color = vec4(0.95, 0.71, 0.43, 1.0);
uniform float rim_power : hint_range(0.6, 3.0) = 1.4;
uniform float warm_fill : hint_range(0.0, 0.25) = 0.08;
uniform float breath : hint_range(0.0, 1.0) = 0.0;
uniform bool reduced_motion = false;

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	if (base.a < 0.02) {
		COLOR = vec4(0.0);
	} else {
		float mask = texture(response_mask, UV).r;
		// Idle teach: script tweens breath 0→1→0. Reduced motion keeps a static warm edge.
		float pulse = reduced_motion ? 1.0 : (0.85 + 0.15 * breath);
		float rim = pow(clamp(mask, 0.0, 1.0), rim_power) * response_amount * pulse;

		// Contour add capped at 0.22 so oversat stays inside the luminance gate.
		vec3 col = base.rgb + response_tint.rgb * rim * 0.22;
		col = mix(col, col * vec3(1.04, 1.02, 0.98), warm_fill * response_amount);
		col = clamp(col, vec3(0.0), vec3(1.0));
		COLOR = vec4(col, base.a);
	}
}
