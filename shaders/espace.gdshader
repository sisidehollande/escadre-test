// Fond spatial : nébuleuse et trois couches d'étoiles qui défilent à des vitesses différentes.
shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;

uniform vec2 decalage = vec2(0.0); // position de la caméra, envoyée par camera_tactique.gd
uniform float rotation = 0.0;
uniform vec3 couleur_1 : source_color = vec3(0.22, 0.19, 0.48);
uniform vec3 couleur_2 : source_color = vec3(0.07, 0.33, 0.38);

void vertex() {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	POSITION = vec4(VERTEX.xy * 2.0, -0.999999, 1.0); // tout au fond
#else
	POSITION = vec4(VERTEX.xy * 2.0, 0.000001, 1.0);
#endif
}

float hasard(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float bruit(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hasard(i), hasard(i + vec2(1, 0)), f.x), mix(hasard(i + vec2(0, 1)), hasard(i + vec2(1, 1)), f.x), f.y);
}
float nuage(vec2 p) {
	float s = 0.0, a = 0.5;
	for (int i = 0; i < 5; i++) {
		s += a * bruit(p);
		p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p + 7.3;
		a *= 0.5;
	}
	return s;
}
vec3 etoiles(vec2 p, float maille, float densite, float force) {
	vec2 c = floor(p / maille);
	float h = hasard(c + maille);
	if (h > densite) return vec3(0.0);
	vec2 centre = (c + 0.15 + 0.7 * vec2(hasard(c + 3.1), hasard(c + 8.7))) * maille;
	vec2 d = abs(p - centre);
	float e = hasard(c + 21.0);
	float grande = step(0.9, e) * step(15.0, maille);
	float pt = step(max(d.x, d.y), 0.51);
	pt += grande * 0.45 * step(d.x + d.y, 1.9) * step(min(d.x, d.y), 0.51);
	float vie = 0.75 + 0.25 * sin(TIME * (1.0 + 2.0 * e) + h * 700.0);
	return mix(vec3(0.6, 0.8, 1.0), vec3(1.0, 0.75, 0.5), step(0.72, hasard(c + 5.0))) * pt * force * vie * (0.45 + e * 0.6);
}

void fragment() {
	vec2 px = floor(FRAGCOORD.xy) - floor(VIEWPORT_SIZE * 0.5);
	px.y = -px.y;
	float cs = cos(rotation), sn = sin(rotation);
	vec2 p = vec2(cs * px.x + sn * px.y, -sn * px.x + cs * px.y);
	vec2 q = p * 0.0042 + decalage * 0.00042;
	vec2 pli = vec2(nuage(q + 3.0), nuage(q * 1.1 + 11.0));
	float n1 = smoothstep(0.34, 0.85, nuage(q * 1.3 + pli * 1.5));
	float n2 = smoothstep(0.38, 0.85, nuage(q * 1.7 - pli * 1.2 + 31.0));
	float vide = smoothstep(0.3, 0.75, nuage(q * 0.6 + 50.0));
	vec3 c = vec3(0.0018, 0.0028, 0.010);
	c += couleur_1 * n1 * (0.2 + 0.8 * vide);
	c += couleur_2 * n2 * (0.15 + 0.7 * (1.0 - vide));
	c += etoiles(p + floor(decalage * 0.05), 9.0, 0.10, 0.16);
	c += etoiles(p + floor(decalage * 0.10), 17.0, 0.16, 0.5);
	c += etoiles(p + floor(decalage * 0.18), 41.0, 0.22, 1.1);
	ALBEDO = c;
}
