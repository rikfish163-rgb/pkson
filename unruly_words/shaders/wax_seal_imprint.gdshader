shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

// Wax seal imprint (spec 14 §3.5). Procedural normal from height-map derivatives.
uniform float press_depth : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D seal_height_map : hint_default_white;
uniform vec4 wax_color : source_color = vec4(0.68, 0.19, 0.16, 1.0);
uniform vec4 melt_color : source_color = vec4(0.95, 0.62, 0.30, 1.0);
uniform float melt_glow : hint_range(0.0, 1.0) = 0.0;
uniform float relief_strength : hint_range(0.0, 8.0) = 3.0;
uniform float rim_width : hint_range(0.01, 0.3) = 0.08;

void fragment() {
	vec2 texel = 1.0 / vec2(textureSize(seal_height_map, 0));
	float hl = texture(seal_height_map, UV - vec2(texel.x, 0.0)).r;
	float hr = texture(seal_height_map, UV + vec2(texel.x, 0.0)).r;
	float hd = texture(seal_height_map, UV - vec2(0.0, texel.y)).r;
	float hu = texture(seal_height_map, UV + vec2(0.0, texel.y)).r;
	float h = texture(seal_height_map, UV).r;
	vec2 grad = vec2(hr - hl, hu - hd);
	float k = relief_strength * press_depth * 4.0;
	vec3 n_ts = normalize(vec3(-grad * k, 1.0));
	NORMAL_MAP = n_ts * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.0;

	// Outer rim: raised wax ridge near the UV-space border of the disc.
	float edge = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	float rim = (1.0 - smoothstep(0.0, rim_width, edge)) * press_depth;
	// Recessed inner base: where height map is dark.
	float recess = (1.0 - h) * press_depth;

	float NdotV = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float sss = pow(1.0 - NdotV, 2.5) * 0.18;

	vec3 base = wax_color.rgb;
	base = mix(base, base * 1.18, rim * 0.6);
	base = mix(base, base * 0.82, recess * 0.5);
	vec3 glow = melt_color.rgb * melt_glow;
	base = mix(base, melt_color.rgb, melt_glow * 0.35);

	ALBEDO = base;
	ROUGHNESS = mix(0.6, 0.24, clamp(recess, 0.0, 1.0));
	ROUGHNESS = mix(ROUGHNESS, 0.5, rim * 0.5);
	SPECULAR = 0.5;
	METALLIC = 0.0;
	EMISSION = wax_color.rgb * sss + glow * (0.35 + sss);
}
