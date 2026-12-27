// Nappe de gaz sur le plan de jeu : zone de nébuleuse ionique.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;

uniform vec3 couleur : source_color = vec3(0.6, 0.25, 0.7);
varying vec2 p;

float h(vec2 a) { vec3 q = fract(vec3(a.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float b(vec2 a) { vec2 i = floor(a), f = fract(a); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1,0)), f.x), mix(h(i + vec2(0,1)), h(i + vec2(1,1)), f.x), f.y); }
float n(vec2 a) { return b(a) * 0.5 + b(a * 2.1 + 3.0) * 0.25 + b(a * 4.3 + 9.0) * 0.15 + b(a * 8.7) * 0.1; }

void vertex() { p = UV * 2.0 - 1.0; }

void fragment() {
	float d = length(p);
	float t = n(p * 4.0 + n(p * 3.0 + TIME * 0.02) * 1.5 + TIME * 0.015);
	float a = smoothstep(1.0, 0.45, d + (t - 0.5) * 0.9) * smoothstep(0.28, 0.75, t);
	float foudre = step(0.9985, h(floor(p * 190.0) + floor(TIME * 7.0))) * smoothstep(0.9, 0.2, d);
	ALBEDO = couleur * a * 0.17 + vec3(0.7, 0.8, 1.0) * foudre * 0.5 * a;
}
