shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// M14 §3.3 warm steam: crossed-quad / cylinder friendly, UV.y = 0 bottom .. 1 top.
uniform float steam_density : hint_range(0.0, 1.0) = 0.45;
uniform float rise_speed : hint_range(0.1, 2.0) = 0.38;
uniform float curl_amp : hint_range(0.0, 0.3) = 0.11;
uniform vec4 steam_tint : source_color = vec4(0.96, 0.91, 0.84, 1.0);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(17.3, 9.1);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	// Controlled sine sway, zero at the base, growing toward the tip.
	float h = clamp(UV.y, 0.0, 1.0);
	float sway = sin(h * 6.2831853 * 1.3 - TIME * rise_speed * 2.4) * curl_amp * h;
	VERTEX.x += sway;
	VERTEX.z += cos(h * 6.2831853 * 0.9 - TIME * rise_speed * 1.9) * curl_amp * 0.5 * h;
}

void fragment() {
	float t = TIME * rise_speed;
	vec2 uv1 = vec2(UV.x * 2.2, UV.y * 2.6 - t);
	vec2 uv2 = vec2(UV.x * 3.4 + 7.7, UV.y * 4.1 - t * 1.65);
	uv1.x += sin(UV.y * 5.0 - t * 3.0) * curl_amp * 2.0;
	float n = fbm(uv1) * fbm(uv2);
	n = smoothstep(0.08, 0.42, n * 2.2);

	float ends = sin(clamp(UV.y, 0.0, 1.0) * PI);
	ends = ends * ends;
	float side = 1.0 - abs(UV.x * 2.0 - 1.0);
	side = smoothstep(0.0, 0.6, side);
	float fres = pow(clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 1.4);

	float a = n * ends * side * fres * steam_density;
	ALBEDO = steam_tint.rgb;
	ALPHA = clamp(a * steam_tint.a, 0.0, 1.0);
}
