shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform float day : hint_range(0.0,1.0) = 0.0;
// day anchors: night=0.0 lamp=0.17 dusk=0.57 morning=1.0 (overcast ~0.45, selected via light_phase=2)
uniform int light_phase : hint_range(0, 4) = 0;
uniform float window_warmth : hint_range(0.0, 1.0) = 0.5; // 0.5 = original look
uniform vec4 overcast_sky : source_color = vec4(0.431, 0.451, 0.471, 1.0);
uniform float overcast_amount : hint_range(0.0, 1.0) = 0.75;

float noise1(vec2 st) {
	return fract(sin(dot(st, vec2(32.54, 78.23))) * 5217.12);
}

void fragment() {
	vec2 p = vec2(UV.x, 1.0 - UV.y);
	float dawn = smoothstep(0.56, 1., day);
	float sunset = smoothstep(0.20, 0.60, day) * (1. - dawn);
	vec3 upper = mix(vec3(.014,.05,.135), vec3(.27,.59,.78), day);
	vec3 lower = mix(vec3(.08,.20,.33), vec3(.91,.80,.60), day);
	lower += vec3(.35,-.12,-.16) * sunset;
	vec3 sky = mix(lower, upper, smoothstep(.05, .85, p.y));
	if (light_phase == 2) {
		sky = mix(sky, overcast_sky.rgb * (0.85 + 0.3 * p.y), overcast_amount);
	}
	vec3 c = sky;
	float oc = light_phase == 2 ? overcast_amount : 0.0;
	for (int i = 0; i < 3; i++) {
		float z = float(i);
		vec2 uv = vec2((p.x + 0.17*z)*(16.-3.*z), p.y);
		float roof = .21 + .36 * noise1(vec2(floor(uv.x),z+4.)) - .09*z;
		vec2 cell = vec2(uv.x * 5., (roof-uv.y) * (21.-z*3.));
		if (p.y < roof) {
			vec3 house = mix(sky, vec3(.008,.022,.056)+dawn*vec3(.19,.29,.34), .46+z*.225);
			float n = noise1(floor(cell)+z);
			vec2 b = abs(fract(cell)-.5);
			float win = (1.-smoothstep(.14,.24,b.x))*(1.-smoothstep(.18,.30,b.y));
			house += vec3(.043,.096,.14) * win * step(.45,n);
			float lit = step(.89 - (window_warmth - .5) * .12, n);
			house += mix(vec3(.68,.32,.106),vec3(.91,.72,.35), n) * (.6 + .8 * window_warmth) * lit * (win + .13*exp(-dot(b,b)*5.)) * (1.-dawn);
			c = house;
		}
	}
	float halo = length((p - vec2(.81,.47))*vec2(3.3,1.0));
	c += vec3(1.,.65,.31)*max(dawn,sunset)*(1.-oc)*.64*exp(-6.*halo);
	ALBEDO = clamp(c * mix(.46,.88,day), 0.0, 1.0);
}
