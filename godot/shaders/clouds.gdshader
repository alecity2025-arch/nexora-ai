shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform vec3 sun_dir = vec3(1.0, 0.3, 0.5);
uniform float coverage = 0.45;
uniform float opacity = 0.85;
uniform float speed = 0.008;
uniform vec3 tint : source_color = vec3(1.0, 1.0, 1.0);

varying vec3 v_dir;

float hash13(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(hash13(i), hash13(i + vec3(1.0, 0.0, 0.0)), f.x);
	float b = mix(hash13(i + vec3(0.0, 1.0, 0.0)), hash13(i + vec3(1.0, 1.0, 0.0)), f.x);
	float c = mix(hash13(i + vec3(0.0, 0.0, 1.0)), hash13(i + vec3(1.0, 0.0, 1.0)), f.x);
	float d = mix(hash13(i + vec3(0.0, 1.0, 1.0)), hash13(i + vec3(1.0, 1.0, 1.0)), f.x);
	return mix(mix(a, b, f.y), mix(c, d, f.y), f.z);
}

float fbm4(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.11 + vec3(1.7, 9.2, 3.3);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	v_dir = normalize(VERTEX);
}

void fragment() {
	vec3 n = normalize(v_dir);
	vec3 q = n * 5.0;
	q.y *= 2.6;
	q += vec3(TIME * speed, TIME * speed * 0.35, TIME * speed * 0.7);

	float f = fbm4(q);
	float bands = 0.55 + 0.45 * sin(n.y * 9.0 + f * 3.0);
	float threshold = 1.0 - clamp(coverage, 0.0, 0.98);
	float mask = smoothstep(threshold, threshold + 0.34, f * (0.75 + bands * 0.5));
	mask *= smoothstep(0.0, 0.25, coverage);

	vec3 n_world = normalize((INV_VIEW_MATRIX * vec4(normalize(NORMAL), 0.0)).xyz);
	float lit = clamp(dot(n_world, sun_dir) * 0.5 + 0.5, 0.0, 1.0);
	vec3 day = vec3(0.97, 0.98, 1.0);
	vec3 dusk = vec3(1.0, 0.80, 0.62);
	vec3 night = vec3(0.14, 0.17, 0.26);
	vec3 col = mix(night, mix(dusk, day, smoothstep(0.42, 0.92, lit)), smoothstep(0.26, 0.52, lit));

	ALBEDO = col * tint;
	ALPHA = clamp(mask, 0.0, 1.0) * opacity;
}
