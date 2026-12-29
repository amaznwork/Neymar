// Césped oscuro de laboratorio con franjas de corte + cuadrícula métrica.
// Compatible con gl_compatibility (GLES3 / WebGL2).
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 grass_dark : source_color = vec3(0.035, 0.085, 0.040);
uniform vec3 grass_light : source_color = vec3(0.055, 0.125, 0.058);
uniform float stripe_width = 2.5;
uniform vec3 line_color : source_color = vec3(0.42, 0.48, 0.42);
uniform float minor_cell = 1.0;
uniform float major_cell = 5.0;
uniform float minor_width = 0.012;
uniform float major_width = 0.03;
uniform float minor_strength = 0.12;
uniform float major_strength = 0.3;
uniform float pitch_line_width = 0.04;
uniform float center_circle_radius = 3.0;
uniform float grass_noise = 0.18;

varying vec3 world_pos;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float grid_line(vec2 p, float cell, float w) {
	vec2 g = abs(fract(p / cell + 0.5) - 0.5) * cell;
	vec2 fw = max(fwidth(p), vec2(0.0001));
	vec2 l = 1.0 - smoothstep(vec2(w) - fw, vec2(w) + fw, g);
	return max(l.x, l.y);
}

float band(float d, float w) {
	float fw = max(fwidth(d), 0.0001);
	return 1.0 - smoothstep(w - fw, w + fw, abs(d));
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float stripe = mod(floor(p.x / stripe_width), 2.0);
	vec3 base = mix(grass_dark, grass_light, stripe);
	float n = value_noise(p * 6.0) * 0.6 + value_noise(p * 23.0) * 0.4;
	base *= 1.0 + (n - 0.5) * grass_noise;

	float minor = grid_line(p, minor_cell, minor_width) * minor_strength;
	float major = grid_line(p, major_cell, major_width) * major_strength;
	float pitch = max(band(p.x, pitch_line_width), band(length(p) - center_circle_radius, pitch_line_width));
	float lines = max(max(minor, major), pitch * 0.6);

	ALBEDO = mix(base, line_color, lines);
	ROUGHNESS = mix(0.93, 0.8, lines);
	SPECULAR = 0.25;
}
