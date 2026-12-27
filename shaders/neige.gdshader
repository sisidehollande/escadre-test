// Flocons autour de la caméra. « derive » avance avec le vent.
shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

uniform vec3 centre;
uniform vec3 derive;
uniform float intensite : hint_range(0.0, 1.0) = 0.2;
uniform vec3 couleur : source_color = vec3(0.7, 0.77, 0.83);
uniform float boite = 900.0;

void vertex() {
	vec3 p = MODEL_MATRIX[3].xyz + derive;
	vec3 q = mod(p - centre, boite) - boite * 0.5 + centre;
	float rang = float(INSTANCE_ID % 100) / 100.0;
	float taille = step(rang, 0.12 + intensite * 0.88);
	vec3 v = VERTEX * taille;
	v.x *= 1.0 + intensite * 9.0; // les flocons deviennent des traits dans la tempête
	if (-(VIEW_MATRIX * vec4(q, 1.0)).z < 210.0) v = vec3(0.0); // pas de gros pavés devant la caméra
	VERTEX = (VIEW_MATRIX * vec4(v + q, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	ALBEDO = couleur;
}
