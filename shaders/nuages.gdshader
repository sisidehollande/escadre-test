// Nuages et liseré d'air autour d'une planète de l'aventure.
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_back, depth_draw_never;

uniform vec3 teinte : source_color = vec3(0.85, 0.9, 0.95);
uniform vec3 halo : source_color = vec3(0.2, 0.6, 0.9);
uniform vec3 soleil = vec3(-0.6, 0.55, 0.45);
uniform float rayon = 1500.0;
uniform float graine = 0.0;
uniform float couverture = 0.56;   // plus grand = moins de nuages

varying vec3 pos;
varying vec3 n_monde;

float h(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float bruit(vec3 p) {
	vec3 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z);
}
float fbm(vec3 p) { float s = 0.0, a = 0.5; for (int i = 0; i < 4; i++) { s += a * bruit(p); p = p * 2.1 + 4.1; a *= 0.5; } return s; }

void vertex() {
	pos = NORMAL;
	n_monde = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float k = rayon / 11.0;
	vec3 p = (floor(normalize(pos) * k) + 0.5) / k + vec3(graine, TIME * 0.0012, 0.0);
	float n = fbm(vec3(p.x * 4.0, p.y * 9.0, p.z * 4.0) + fbm(p * 7.0));
	float nuage = step(couverture, n) * 0.62 + step(couverture + 0.07, n) * 0.25;
	float jour = smoothstep(-0.2, 0.8, dot(normalize(n_monde), normalize(soleil)));
	float bord = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6);
	ALBEDO = mix(teinte * (0.09 + 0.76 * jour), halo * (0.2 + 0.87 * jour), clamp(bord * 1.3, 0.0, 1.0));
	ALPHA = clamp(max(nuage * (1.0 - bord * 0.6), bord * 0.85), 0.0, 1.0);
}
