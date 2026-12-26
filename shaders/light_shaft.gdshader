shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 beam_color : source_color = vec4(1.0, 0.78, 0.48, 1.0);
uniform float intensity : hint_range(0.0, 1.5) = 0.22;
uniform float softness : hint_range(0.5, 5.0) = 2.2;

void fragment() {
	// Fade out smoothly at cone edges (Fresnel) and along vertical length (UV.y)
	float ndotv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float edge_fade = pow(clamp(ndotv, 0.0, 1.0), softness);
	float top_fade = smoothstep(0.0, 0.14, UV.y);
	float bottom_fade = smoothstep(1.0, 0.15, UV.y);
	float shimmer = 0.94 + 0.06 * sin(TIME * 1.1 + UV.x * 12.56);
	float alpha = edge_fade * top_fade * bottom_fade * intensity * shimmer;
	ALBEDO = beam_color.rgb;
	ALPHA = clamp(alpha, 0.0, 0.65);
}
