shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform float force = 1.0;
uniform float part = 1.0;
uniform vec4 coups[6];

varying vec3 dir;

void vertex() {
	dir = normalize(VERTEX);
}

float hexa(vec2 p) { // distance au bord de l'hexagone
	p = abs(mod(p, vec2(1.0, 1.732)) - vec2(0.5, 0.866));
	vec2 q = abs(mod(p + vec2(0.5, 0.866), vec2(1.0, 1.732)) - vec2(0.5, 0.866));
	vec2 r = dot(p, p) < dot(q, q) ? p : q;
	return 0.5 - max(r.x, dot(r, vec2(0.5, 0.866)));
}

void fragment() {
	vec3 d = normalize(dir);
	vec2 uv = vec2(atan(d.x, d.z) * 9.549, asin(clamp(d.y, -1.0, 1.0)) * 11.0);
	float bord = 1.0 - smoothstep(0.02, 0.075, hexa(uv));
	float face = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float rime = floor(pow(face, 3.0) * 6.0) / 6.0; // par paliers, comme le reste du jeu
	float bas = smoothstep(0.16, 0.0, d.y);
	float a = 0.035 + 0.11 * bord * (0.45 + 0.55 * face) + 0.30 * rime + 0.10 * bas;
	float eclat = 0.0;
	for (int i = 0; i < 6; i++) {
		float age = coups[i].w;
		if (age < 1.0) {
			float ecart = acos(clamp(dot(d, coups[i].xyz), -1.0, 1.0));
			float onde = 1.0 - smoothstep(0.0, 0.055, abs(ecart - age * 0.55));
			float coeur = 1.0 - smoothstep(0.0, 0.30, ecart);
			eclat += (onde * 0.8 + coeur * (0.35 + bord) * 1.3) * (1.0 - age);
		}
	}
	vec3 teinte = mix(vec3(0.95, 0.34, 0.30), vec3(0.27, 0.78, 0.93), smoothstep(0.1, 0.6, part));
	ALBEDO = (teinte * a + mix(teinte, vec3(0.75, 0.97, 1.0), 0.6) * eclat) * force;
}
