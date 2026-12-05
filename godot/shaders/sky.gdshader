shader_type sky;

uniform vec3 sun_dir = vec3(1.0, 0.3, 0.5);
uniform vec3 sun_color : source_color = vec3(1.0, 0.93, 0.82);
uniform float star_brightness = 1.0;
uniform float nebula_strength = 0.55;
uniform vec3 nebula_color : source_color = vec3(0.20, 0.12, 0.36);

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

float fbm5(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec3(2.1, 5.7, 1.3);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 d = normalize(EYEDIR);

	// estrelas em grade celular
	vec3 p = d * 260.0;
	vec3 cell = floor(p);
	float star = 0.0;
	float h = hash13(cell);
	if (h > 0.9975) {
		vec3 c = cell + vec3(hash13(cell + 11.0), hash13(cell + 23.0), hash13(cell + 37.0));
		float dist = length(p - c);
		float size = 0.35 + hash13(cell + 5.0) * 0.9;
		star = smoothstep(size, 0.0, dist);
		float twinkle = 0.75 + 0.25 * sin(TIME * (1.0 + h * 3.0) + h * 40.0);
		star *= (0.35 + 0.65 * hash13(cell + 61.0)) * twinkle;
	}

	// banda galáctica e nebulosa
	float band = exp(-pow(dot(d, normalize(vec3(0.25, 0.92, 0.30))) * 2.6, 2.0));
	float n1 = fbm5(d * 3.0);
	float n2 = fbm5(d * 8.0 + vec3(4.0));
	vec3 nebula = nebula_color * pow(n1, 2.2) * band * 2.2;
	nebula += vec3(0.06, 0.10, 0.22) * pow(n2, 3.0) * 0.9;
	nebula *= nebula_strength;

	vec3 col = vec3(0.0035, 0.0055, 0.0115);
	col += nebula;
	col += vec3(1.0, 0.98, 0.94) * star * 1.8 * star_brightness;

	// disco solar
	float sd = dot(d, sun_dir);
	col += sun_color * smoothstep(0.99955, 0.99990, sd) * 8.0;
	col += sun_color * pow(clamp(sd, 0.0, 1.0), 700.0) * 1.4;
	col += sun_color * pow(clamp(sd, 0.0, 1.0), 24.0) * 0.06;

	COLOR = col;
}
