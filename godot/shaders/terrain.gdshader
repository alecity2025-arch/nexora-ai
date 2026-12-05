shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back, depth_draw_opaque;

uniform vec3 sun_dir = vec3(1.0, 0.3, 0.5);
uniform float life = 0.0;
uniform float ice = 0.0;
uniform float heat = 0.0;
uniform vec3 rock_color : source_color = vec3(0.27, 0.25, 0.23);

varying vec3 v_wpos;
varying vec3 v_col;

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

float fbm3(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p *= 2.07;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_col = COLOR.rgb;
}

void fragment() {
	float macro = fbm3(v_wpos * 0.08);
	float mid = vnoise(v_wpos * 0.9);
	float fine = vnoise(v_wpos * 9.0);

	vec3 base = v_col * (0.80 + 0.34 * macro) * (0.92 + 0.14 * mid);

	vec3 n_world = normalize((INV_VIEW_MATRIX * vec4(normalize(NORMAL), 0.0)).xyz);
	float slope = 1.0 - clamp(dot(n_world, vec3(0.0, 1.0, 0.0)), 0.0, 1.0);
	base = mix(base, rock_color, smoothstep(0.30, 0.72, slope) * 0.85);

	float snow = smoothstep(0.55, 0.85, slope * 0.4 + macro * 0.8) * clamp(ice, 0.0, 1.0);
	base = mix(base, vec3(0.93, 0.96, 1.0), snow);

	ALBEDO = base;
	ROUGHNESS = clamp(0.94 - fine * 0.1, 0.4, 1.0);
	SPECULAR = 0.25;

	// lava em superfícies muito quentes
	float lava = clamp(heat, 0.0, 1.0) * smoothstep(0.45, 0.8, fbm3(v_wpos * 0.35));
	EMISSION = vec3(1.0, 0.30, 0.06) * lava * 3.0;
}
