// Bulle de bouclier, visible quand elle encaisse un tir.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_back;

uniform vec3 couleur : source_color = vec3(0.27, 0.78, 0.93);
uniform float force = 0.0;
uniform vec3 impact = vec3(0.0, 0.0, -1.0); // direction du dernier tir reçu
varying vec3 dir;

void vertex() { dir = normalize(VERTEX); }

void fragment() {
	float bord = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float touche = smoothstep(0.35, 1.0, dot(dir, normalize(impact)));
	vec2 g = vec2(atan(dir.x, dir.z) * 9.0, dir.y * 9.0);
	float maille = step(0.82, max(abs(fract(g.x + 0.5 * floor(g.y)) * 2.0 - 1.0), abs(fract(g.y) * 2.0 - 1.0)));
	ALBEDO = couleur * force * (bord * 0.55 + touche * (0.35 + 0.8 * maille) + maille * 0.12);
}
