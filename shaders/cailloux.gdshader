// Petits cailloux posés sur le relief, toujours répartis autour de la caméra.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, shadows_disabled;

uniform sampler2D hauteurs : filter_nearest, repeat_disable;
uniform vec2 demi;
uniform float pas_grille = 8.0;
uniform vec3 centre;
uniform vec3 teinte_1 : source_color;
uniform vec3 teinte_2 : source_color;
uniform vec3 teinte_3 : source_color;
uniform float rayon = 300.0;
uniform float grossir = 1.0;

varying flat vec3 teinte;
uniform vec3 trous[32];    // cratères : x, z, rayon
uniform int nb_trous = 0;

float hors_des_trous(vec2 p) {
	for (int i = 0; i < nb_trous; i++) {
		if (distance(p, trous[i].xy) < trous[i].z * 1.35) { return 0.0; }
	}
	return 1.0;
}

void vertex() {
	vec4 h = INSTANCE_CUSTOM;
	float cote = rayon * 2.0;
	vec2 p = centre.xz + mod(h.xy * cote - centre.xz, cote) - rayon; // se replace devant quand on l'a dépassé
	ivec2 c = ivec2(clamp((p + demi) / pas_grille, vec2(0.0), demi * 2.0 / pas_grille - 1.0));
	float y = floor(texelFetch(hauteurs, ivec2(c.y, c.x), 0).r / 4.0 + 0.5) * 4.0;
	float loin = length(p - centre.xz) / rayon;
	float taille = grossir * mix(0.9, 3.4, h.z * h.z * h.z) * (1.0 - smoothstep(0.72, 1.0, loin)) * hors_des_trous(p);
	float a = h.w * 6.28;
	vec3 v = VERTEX * vec3(1.0, 0.55 + h.w * 0.5, 0.7 + h.z * 0.6) * taille;
	v.xz = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * v.xz;
	NORMAL.xz = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * NORMAL.xz;
	VERTEX = vec3(p.x, y + taille * 0.2, p.y) + v;
	teinte = h.w < 0.45 ? teinte_1 : (h.w < 0.75 ? teinte_2 : teinte_3);
}

void fragment() {
	ALBEDO = teinte;
	ROUGHNESS = 1.0;
}
