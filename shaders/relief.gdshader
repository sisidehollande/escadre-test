// Sol des planètes. Les couleurs viennent de la fiche de la planète (donnees/planetes/).
shader_type spatial;
render_mode specular_disabled, diffuse_lambert;

uniform float givre : hint_range(0.0, 1.0) = 0.0; // le blizzard blanchit tout
uniform vec3 couleur_givre : source_color = vec3(0.8, 0.86, 0.91);
uniform float lueur_lac = 0.0;                    // lave ou acide : le lac éclaire
varying vec3 monde;
varying vec3 n_monde;

void vertex() {
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n_monde = NORMAL;
}

float h(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}
float doux(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(vec3(i, 1.0)), h(vec3(i + vec2(1, 0), 1.0)), f.x), mix(h(vec3(i + vec2(0, 1), 1.0)), h(vec3(i + vec2(1, 1), 1.0)), f.x), f.y);
}

void fragment() {
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	vec3 bloc = floor((monde - n_monde * 0.1) / 2.0); // grain de la taille d'un voxel
	float grain = h(bloc);
	if (n_monde.y > 0.5) {
		float onde = doux(vec2(monde.x * 0.012, monde.z * 0.075)) * 0.6 + doux(monde.xz * 0.05) * 0.4; // sillons creusés par le vent
		base *= 0.78 + 0.34 * onde + 0.10 * (grain - 0.5);
		if (UV.x > 0.5) { // glace : veines plus claires
			float veine = abs(doux(monde.xz * 0.03) - 0.5) + abs(doux(monde.xz * 0.09 + 9.0) - 0.5) * 0.4;
			base = mix(base * 1.9, base, smoothstep(0.0, 0.07, veine));
			if (lueur_lac > 0.0) {
				float coule = doux(monde.xz * 0.022 + vec2(TIME * 0.12, TIME * 0.05)) * 0.6 + doux(monde.xz * 0.07 - TIME * 0.1) * 0.4;
				base *= mix(0.25, 1.5, smoothstep(0.35, 0.62, coule));
				EMISSION = base * lueur_lac;
			}
		}
		base = mix(base, couleur_givre * 0.85, givre * 0.35);
	} else {
		float strate = h(vec3(floor(monde.y / 4.0), 3.0, 7.0));
		base *= 0.65 + 0.5 * strate + 0.25 * (grain - 0.5);
	}
	ALBEDO = base;
}
