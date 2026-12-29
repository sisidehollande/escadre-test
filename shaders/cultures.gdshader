// Plantes des champs et des prairies. Chacune garde sa place au sol : la grille suit la caméra, pas les plantes.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, shadows_disabled, cull_disabled;

uniform sampler2D hauteurs : filter_nearest, repeat_disable;
uniform sampler2D champs : filter_nearest, repeat_disable;
uniform vec2 demi;
uniform float pas_grille = 8.0;
uniform float marche = 4.0;
uniform vec3 centre;
uniform vec3 passant;      // la machine conduite : les plantes se couchent autour d'elle
uniform float souffle = 0.0; // force du vent, de 0 à 1
uniform vec2 sens_vent = vec2(1.0, 0.0);
uniform vec3 couleurs[5] : source_color; // quatre cultures, puis l'herbe des prairies
uniform float tailles[5];
uniform float ecart = 7.0;
uniform int cote = 90;     // plantes par côté de la grille

varying flat vec3 teinte;
varying float haut;
uniform vec3 trous[32];    // cratères : x, z, rayon
uniform int nb_trous = 0;

float hors_des_trous(vec2 p) {
	for (int i = 0; i < nb_trous; i++) {
		if (distance(p, trous[i].xy) < trous[i].z * 1.35) { return 0.0; }
	}
	return 1.0;
}

float h2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void vertex() {
	vec2 rang = vec2(float(INSTANCE_ID % cote), float(INSTANCE_ID / cote)) - float(cote) * 0.5;
	vec2 place = floor(centre.xz / ecart) + rang; // numéro de la plante dans le monde
	float a = h2(place), b = h2(place + 71.3), d = h2(place + 13.7);
	vec2 p = (place + 0.5) * ecart;
	ivec2 c = ivec2(clamp((p + demi) / pas_grille, vec2(0.0), demi * 2.0 / pas_grille - 1.0));
	int code = int(texelFetch(champs, ivec2(c.y, c.x), 0).r * 255.0 + 0.5);
	int genre = code == 0 ? -1 : (code - 1) % 7;
	float taille = 0.0;
	teinte = vec3(0.0);
	if (genre >= 0 && genre != 4 && genre != 5) {
		int g = genre == 6 ? 4 : genre;
		taille = tailles[g] * (0.75 + 0.5 * a);
		if (genre == 6) { // la prairie pousse en touffes, pas en rangs
			p += (vec2(b, d) - 0.5) * ecart;
			taille *= b < 0.55 ? 1.0 : 0.45;
		} else { // les cultures suivent leurs sillons
			float angle = float((code - 1) / 7) * 0.19634954;
			vec2 n = vec2(cos(angle), sin(angle));
			float s = dot(p, n);
			p += n * ((floor(s / 8.0) + 0.72) * 8.0 - s);
			p += vec2(-n.y, n.x) * (b - 0.5) * 3.0;
		}
		teinte = couleurs[g] * (0.72 + 0.5 * d);
	}
	float loin = length(p - centre.xz) / (ecart * float(cote) * 0.5);
	taille *= 1.0 - smoothstep(0.72, 0.98, loin);
	if (taille > 0.0) { taille *= hors_des_trous(p); }
	float y = floor(texelFetch(hauteurs, ivec2(c.y, c.x), 0).r / marche + 0.5) * marche;
	float t = a * 6.28;
	vec3 v = VERTEX;
	haut = v.y;
	v.xz = mat2(vec2(cos(t), sin(t)), vec2(-sin(t), cos(t))) * v.xz;
	v *= taille;
	vec2 fuite = p - passant.xz;
	float pres = 1.0 - smoothstep(10.0, 46.0, length(vec3(fuite.x, (y - passant.y) * 0.7, fuite.y)));
	vec2 penche = normalize(fuite + 0.001) * pres * 1.1;
	penche += sens_vent * souffle * (0.35 + 0.3 * sin(TIME * (2.0 + souffle * 3.0) + p.x * 0.03 + p.y * 0.05 + a * 2.0));
	v.xz += penche * taille * haut;
	v.y *= 1.0 - 0.55 * pres;
	VERTEX = vec3(p.x, y, p.y) + v;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	ALBEDO = teinte * (0.45 + 0.75 * haut);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
