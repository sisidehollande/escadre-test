// Matière des vaisseaux, tourelles et astéroïdes.
shader_type spatial;
render_mode specular_disabled, diffuse_lambert, cull_disabled;

uniform float lueur = 1.5;                       // force des lumières de la coque
uniform float eclat : hint_range(0.0, 1.0) = 0.0;  // éclair blanc quand la coque est touchée
uniform float degats : hint_range(0.0, 1.0) = 0.0; // coque noircie et braises
uniform float arrivee = 1.0;                     // 0 à 1 : le vaisseau sort de l'hyperespace
uniform float demi_longueur = 50.0;

uniform vec3 couleur_reacteur : source_color = vec3(0.27, 0.78, 0.93);
uniform vec3 teinte : source_color = vec3(1.0);  // colore tout le modèle (morceaux de minerai)
uniform float poussee = 1.0;                     // réacteurs éteints (0) ou à fond (1)

uniform float furtif : hint_range(0.0, 1.0) = 0.0; // camouflage : 1 = presque transparent

// organes abîmés : centre et rayon de la plaie, et gravité (1 = détruit, la tôle est trouée)
const int PLAIES = 24;
uniform vec4 plaies[PLAIES];
uniform float force_plaies[PLAIES];
uniform int nb_plaies = 0;

varying vec3 local;

void vertex() {
	local = VERTEX;
}

float hasard(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	vec3 base = pow(COLOR.rgb, vec3(2.2)) * teinte;
	if (UV.y > 0.5) base = couleur_reacteur * (0.25 + 0.75 * poussee);
	vec3 lumiere = base * UV.x * lueur;
	if (arrivee < 1.0) {
		float limite = mix(-demi_longueur, demi_longueur, arrivee);
		if (local.z > limite) discard;
		lumiere += vec3(0.15, 0.7, 1.0) * smoothstep(9.0, 0.0, limite - local.z) * 2.0;
	}
	if (furtif > 0.0) { // trame de pixels qui s'éclaircit, et reflets bleutés sur les bords
		vec2 px = mod(floor(FRAGCOORD.xy), 4.0);
		float trame = fract((px.x * 2.0 + px.y * 3.0) * 0.25 + px.y * 0.0625 + px.x * 0.125);
		if (trame < furtif * 0.72) discard;
		float bande = step(0.90, fract(local.z * 0.022 - TIME * 0.7));
		base = mix(base, vec3(0.03, 0.10, 0.16), furtif * 0.8);
		lumiere = lumiere * (1.0 - 0.7 * furtif) + vec3(0.06, 0.45, 0.62) * furtif * (pow(1.0 - abs(dot(NORMAL, VIEW)), 1.5) + bande);
	}
	float brule = 0.0;
	for (int i = 0; i < nb_plaies; i++) {
		float q = distance(local, plaies[i].xyz) / plaies[i].w;
		brule = max(brule, force_plaies[i] * (1.0 - smoothstep(0.55, 1.15, q)));
	}
	if (brule > 0.0) {
		float h = hasard(floor(local / 2.0) + 5.0);
		if (h < (brule - 0.72) * 1.7) discard; // la tôle est partie : on voit l'intérieur
		if (h < brule * 1.15 + 0.1) {
			base *= mix(0.45, 0.14, brule);
			lumiere *= 0.0;
		}
		if (h > 0.9 && brule > 0.6) lumiere = vec3(1.0, 0.30, 0.05) * (0.5 + 0.5 * sin(TIME * 4.0 + h * 700.0));
	}
	if (!FRONT_FACING) { // l'intérieur de la coque, vu par un trou
		base = vec3(0.012, 0.012, 0.02);
		lumiere = vec3(0.35, 0.09, 0.02) * step(0.8, hasard(floor(local / 2.0) + 31.0)) * brule;
	}
	if (degats > 0.0) {
		vec3 bloc = floor(local / 3.0);
		float h = hasard(bloc + 17.0);
		if (h < degats * 0.55) {
			base *= 0.22;
			lumiere *= 0.0;
			if (h < degats * 0.09) lumiere = vec3(1.0, 0.28, 0.05) * (0.6 + 0.6 * sin(TIME * 5.0 + h * 900.0));
		}
	}
	ALBEDO = base;
	EMISSION = lumiere + vec3(1.0, 0.95, 0.85) * eclat * 0.45;
}
