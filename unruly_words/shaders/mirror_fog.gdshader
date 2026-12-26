shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform sampler2D wipe_mask : source_color, filter_linear;
uniform sampler2D reflection_tex : source_color, filter_linear;
uniform float fog_density : hint_range(0.0, 1.0) = 0.88;
uniform vec4 fog_color : source_color = vec4(0.52, 0.50, 0.48, 1.0);
uniform vec4 note_tint : source_color = vec4(0.95, 0.87, 0.64, 1.0); // kept for compatibility; used to warm the decal edge
uniform sampler2D decal_overlay : source_color, hint_default_transparent, filter_linear;
uniform float fog_breath_phase : hint_range(0.0, 1.0) = 0.0; // 0..1 cycle, 0 = no change
uniform float breath_amount : hint_range(0.0, 0.2) = 0.06;
uniform int light_phase : hint_range(0, 4) = 0;
const vec4 phase_fog[5] = vec4[5](vec4(1.0, 1.0, 1.0, 1.0), vec4(1.0, 0.95, 0.88, 1.0), vec4(0.92, 0.94, 0.96, 1.0), vec4(1.0, 0.90, 0.82, 1.0), vec4(1.0, 0.96, 0.88, 1.0)); // M11 3.1, sRGB literals

void fragment() {
	// Clip cleanly to an arched ornate mirror silhouette so zero square corners protrude
	vec2 centered = (UV - vec2(0.5, 0.5)) * vec2(2.0, 2.0);
	if (UV.y < 0.36) {
		vec2 arch_p = vec2((UV.x - 0.5) / 0.48, (UV.y - 0.36) / 0.34);
		if (dot(arch_p, arch_p) > 1.0) {
			discard;
		}
	}
	if (abs(centered.x) > 0.96 || UV.y > 0.97) {
		discard;
	}

	float mask = texture(wipe_mask, UV).r * fog_density;
	mask = clamp(mask * (1.0 + breath_amount * sin(fog_breath_phase * 6.28318)), 0.0, 1.0);

	// Sample painted portrait reflection (slightly mirrored horizontally like a real mirror)
	vec2 ref_uv = vec2(1.0 - UV.x, UV.y);
	vec3 portrait = texture(reflection_tex, ref_uv).rgb;

	// Subtle glass reflection sheen & gentle warm mirror vignette
	float vig = smoothstep(1.05, 0.25, length(centered * vec2(0.85, 0.72)));
	vec3 reflected = portrait * (0.68 + 0.32 * vig);
	reflected += vec3(0.08, 0.06, 0.04) * (1.0 - UV.y);

	vec4 decal = texture(decal_overlay, UV);
	float decal_a = decal.a * (1.0 - mask * 0.5);
	reflected = mix(reflected, decal.rgb, decal_a * 0.90);

	ALBEDO = mix(reflected, fog_color.rgb * phase_fog[clamp(light_phase, 0, 4)].rgb, mask);
	ROUGHNESS = mix(0.14, 0.90, mask);
	METALLIC = mix(0.22, 0.0, mask);
	SPECULAR = mix(0.75, 0.10, mask);
	// Soft self-illumination on revealed glass reflection so it reads clearly in dim lamp light
	EMISSION = reflected * (1.0 - mask) * 0.28 + decal.rgb * decal_a * (1.0 - mask) * 0.12;
}
