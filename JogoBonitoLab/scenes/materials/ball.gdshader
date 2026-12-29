// Balón PBR clásico blanco/negro (parches pentagonales en los 12 vértices del icosaedro).
// Se calcula en espacio objeto, así el patrón rueda con el balón.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 white_color : source_color = vec3(0.92, 0.92, 0.90);
uniform vec3 black_color : source_color = vec3(0.02, 0.02, 0.025);
uniform float patch_angle_cos = 0.905;
uniform float seam_width = 0.012;
uniform float seam_darken = 0.55;
uniform float roughness_white : hint_range(0.0, 1.0) = 0.38;
uniform float roughness_black : hint_range(0.0, 1.0) = 0.45;

varying vec3 obj_normal;

void vertex() {
	obj_normal = NORMAL;
}

void fragment() {
	const float PHI = 1.61803398875;
	vec3 v[12] = vec3[](
		vec3(0.0, 1.0, PHI), vec3(0.0, -1.0, PHI), vec3(0.0, 1.0, -PHI), vec3(0.0, -1.0, -PHI),
		vec3(1.0, PHI, 0.0), vec3(-1.0, PHI, 0.0), vec3(1.0, -PHI, 0.0), vec3(-1.0, -PHI, 0.0),
		vec3(PHI, 0.0, 1.0), vec3(-PHI, 0.0, 1.0), vec3(PHI, 0.0, -1.0), vec3(-PHI, 0.0, -1.0)
	);
	vec3 n = normalize(obj_normal);
	float d1 = -1.0;
	float d2 = -1.0;
	for (int i = 0; i < 12; i++) {
		float d = dot(n, normalize(v[i]));
		if (d > d1) {
			d2 = d1;
			d1 = d;
		} else if (d > d2) {
			d2 = d;
		}
	}
	float fw = max(fwidth(d1), 0.0005);
	float black = smoothstep(patch_angle_cos - fw, patch_angle_cos + fw, d1);
	float seam = 1.0 - smoothstep(seam_width - fw, seam_width + fw, d1 - d2);
	vec3 col = mix(white_color, black_color, black);
	col *= 1.0 - seam * seam_darken * (1.0 - black);
	ALBEDO = col;
	ROUGHNESS = mix(roughness_white, roughness_black, black);
	SPECULAR = 0.5;
	METALLIC = 0.0;
}
