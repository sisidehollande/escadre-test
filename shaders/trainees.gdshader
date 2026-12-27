// Poussières de l'air étirées par la vitesse.
shader_type spatial;
render_mode unshaded, shadows_disabled, blend_add, cull_disabled, depth_draw_never;

uniform vec3 centre;
uniform vec3 sens = vec3(0.0, 0.0, -1.0);
uniform float force = 0.0;
uniform float echelle = 1.0; // plus grand autour d'un vaisseau
uniform vec3 teinte : source_color;
const vec3 BOITE = vec3(260.0, 90.0, 260.0);

varying flat float clarte;

void vertex() {
	vec3 h = INSTANCE_CUSTOM.xyz;
	vec3 boite = BOITE * echelle;
	vec3 p = centre + mod(h * boite - centre, boite) - boite * 0.5;
	vec3 x = normalize(cross(sens, vec3(0.0, 1.0, 0.0)));
	vec3 y = cross(x, sens);
	float e = (0.28 + 0.42 * INSTANCE_CUSTOM.w) * echelle;
	float l = mix(6.0, 64.0, force) * (0.5 + INSTANCE_CUSTOM.w);
	VERTEX = p + x * VERTEX.x * e + y * VERTEX.y * e + sens * VERTEX.z * l;
	float d = length((p - centre).xz) / echelle;
	clarte = force * smoothstep(130.0, 90.0, d) * smoothstep(14.0, 30.0, d) * (0.4 + 0.6 * INSTANCE_CUSTOM.w);
}

void fragment() {
	ALBEDO = teinte;
	ALPHA = clamp(clarte * 1.3, 0.0, 1.0);
}
