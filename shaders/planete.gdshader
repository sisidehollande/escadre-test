// Planète lointaine sous le plan de jeu.
shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform vec3 sombre : source_color = vec3(0.09, 0.07, 0.2);
uniform vec3 moyen : source_color = vec3(0.25, 0.2, 0.45);
uniform vec3 clair : source_color = vec3(0.75, 0.5, 0.45);
uniform vec3 halo : source_color = vec3(0.2, 0.6, 0.9);
uniform float luminosite = 0.34;
uniform float bandes = 5.0;      // 0 = planète rocheuse
uniform float pixels = 0.0;     // taille des gros pixels du sol. 0 = lisse (planète lointaine)
uniform vec3 soleil = vec3(-0.6, 0.55, 0.45);

varying vec3 n_monde;
varying vec3 pos;

float h(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float bruit(vec3 p) {
	vec3 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z);
}
float fbm(vec3 p) { float s = 0.0, a = 0.5; for (int i = 0; i < 5; i++) { s += a * bruit(p); p = p * 2.03 + 4.1; a *= 0.5; } return s; }

void vertex() {
	n_monde = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	pos = NORMAL;
}

void fragment() {
	vec3 q = pixels > 0.0 ? (floor(normalize(pos) * pixels) + 0.5) / pixels : pos;
	vec3 p = q + vec3(pixels > 0.0 ? 0.0 : TIME * 0.002, 0.0, 0.0);
	float t = fbm(p * 3.5 + fbm(p * 5.0) * 1.2);
	if (pixels > 0.0) t += (fbm(p * 34.0) - 0.48) * 0.42; // montagnes et plaines, vues de près
	if (bandes > 0.0) t = 0.5 + 0.5 * sin((pos.y + (t - 0.5) * 0.35) * bandes * 5.0) * 0.8 + (t - 0.5) * 0.4;
	else t = smoothstep(0.32, 0.72, t);
	vec3 c = mix(mix(sombre, moyen, smoothstep(0.0, 0.55, t)), clair, smoothstep(0.5, 1.0, t));
	float jour = dot(normalize(n_monde), normalize(soleil));
	float bord = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = c * ((pixels > 0.0 ? 0.13 : 0.015) + luminosite * smoothstep(-0.15, 0.9, jour)) + halo * bord * smoothstep(-0.35, 0.7, jour) * 0.4;
}
