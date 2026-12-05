shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_front, shadows_disabled;

uniform vec3 sun_dir = vec3(1.0, 0.3, 0.5);
uniform vec3 atm_color : source_color = vec3(0.30, 0.56, 1.0);
uniform vec3 sunset_color : source_color = vec3(1.0, 0.45, 0.22);
uniform float density = 1.0;
uniform float power = 3.2;

void fragment() {
	vec3 n_view = normalize(NORMAL);
	vec3 n_world = normalize((INV_VIEW_MATRIX * vec4(n_view, 0.0)).xyz);

	float rim = 1.0 - abs(dot(n_view, VIEW));
	float halo = pow(clamp(rim, 0.0, 1.0), power);

	float sun = clamp(dot(n_world, sun_dir), -1.0, 1.0);
	float lit = smoothstep(-0.35, 0.55, sun);
	float sunset = pow(clamp(1.0 - abs(sun), 0.0, 1.0), 6.0) * smoothstep(-0.25, 0.25, sun);

	vec3 col = mix(atm_color * 0.18, atm_color * 1.35, lit);
	col = mix(col, sunset_color, sunset * 0.55);

	ALBEDO = col;
	ALPHA = clamp(halo * density, 0.0, 1.0) * 0.85;
}
