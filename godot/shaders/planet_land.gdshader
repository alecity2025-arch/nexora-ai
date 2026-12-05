shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back, depth_draw_opaque;

// Superfície do planeta: continentes e oceanos no MESMO mesh (sem camada
// transparente por cima). A água é sombreada aqui a partir da altitude.
uniform vec3 sun_dir = vec3(1.0, 0.3, 0.5);
uniform float sea_level = -0.1;
uniform float life = 0.0;
uniform float ice = 0.0;
uniform float heat = 0.0;
uniform float city = 0.0;
uniform float wetness = 0.0;

varying vec3 v_dir;
varying vec3 v_col;
varying float v_emi;
varying float v_height;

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
	v_dir = normalize(VERTEX);
	v_col = COLOR.rgb;
	v_emi = COLOR.a;
	v_height = UV2.x;
}

void fragment() {
	vec3 n = normalize(v_dir);
	float detail = fbm3(n * 16.0);
	float micro2 = vnoise(n * 34.0 + 3.1);
	float water = smoothstep(sea_level + 0.005, sea_level - 0.005, v_height);

	vec3 base = v_col;
	base *= 0.84 + 0.30 * detail;
	base *= 0.94 + 0.12 * micro2;

	// rocha em encostas (só em terra)
	float slope = clamp(abs(fbm3(n * 7.0) - detail) * 2.0, 0.0, 1.0);
	base = mix(base, vec3(0.30, 0.28, 0.26), slope * 0.30 * (1.0 - water));

	// gelo polar
	float lat = abs(n.y);
	float ice_mask = smoothstep(0.62, 0.96, lat + (detail - 0.5) * 0.26) * clamp(ice, 0.0, 1.0);
	base = mix(base, vec3(0.90, 0.94, 0.99), ice_mask);

	// costa úmida
	float coast = 1.0 - smoothstep(sea_level, sea_level + 0.03, v_height);
	base *= 1.0 - coast * 0.20 * wetness * (1.0 - water);

	// normais: micro-relevo em terra, ondas animadas na água
	vec3 up = abs(n.y) < 0.97 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
	vec3 t = normalize(cross(n, up));
	vec3 b = cross(n, t);
	float nx = vnoise((n + t * 0.0015) * 55.0) - vnoise((n - t * 0.0015) * 55.0);
	float ny = vnoise((n + b * 0.0015) * 55.0) - vnoise((n - b * 0.0015) * 55.0);
	vec3 land_normal = (t * nx + b * ny) * 0.22;

	vec3 drift = vec3(TIME * 0.02, 0.0, TIME * 0.013);
	float wx = vnoise((n + t * 0.004) * 48.0 + drift) - vnoise((n - t * 0.004) * 48.0 + drift);
	float wy = vnoise((n + b * 0.004) * 48.0 + drift) - vnoise((n - b * 0.004) * 48.0 + drift);
	vec3 water_normal = (t * wx + b * wy) * 0.55;

	vec3 local_normal = normalize(n + land_normal * (1.0 - water) + water_normal * water);
	vec3 world_normal = normalize((MODEL_MATRIX * vec4(local_normal, 0.0)).xyz);
	vec3 view_normal = normalize((VIEW_MATRIX * vec4(world_normal, 0.0)).xyz);
	NORMAL = view_normal;

	// brilho especular do oceano (fresnel)
	float fres = pow(1.0 - clamp(dot(view_normal, VIEW), 0.0, 1.0), 4.0);
	base = mix(base, vec3(0.32, 0.55, 0.78), fres * water * 0.55);

	ALBEDO = base;
	ROUGHNESS = mix(clamp(0.94 - 0.18 * wetness - 0.08 * detail, 0.20, 1.0), 0.06, water);
	SPECULAR = mix(0.30, 0.90, water);

	float night = clamp(-dot(world_normal, sun_dir), 0.0, 1.0);
	float lava = v_emi * smoothstep(0.42, 0.78, fbm3(n * 26.0));
	vec3 emit = vec3(1.0, 0.32, 0.06) * lava * 3.0;
	float city_mask = smoothstep(0.66, 0.86, vnoise(n * 160.0));
	emit += vec3(1.0, 0.72, 0.36) * city * night * city_mask * (1.0 - water) * 2.4;
	EMISSION = emit;
}
