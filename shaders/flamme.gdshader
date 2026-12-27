// Flamme des réacteurs.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;

uniform vec3 couleur : source_color = vec3(0.27, 0.78, 0.93);
uniform float force = 1.0;
varying float t;

void vertex() { t = UV.y; }

void fragment() {
	float pas = floor(t * 7.0 - TIME * 14.0);
	float v = 0.75 + 0.25 * step(0.5, fract(sin(pas * 12.9) * 43758.5));
	float a = pow(t, 1.6);
	ALBEDO = (couleur * a * 1.3 + vec3(1.0) * pow(t, 6.0) * 0.8) * v * force;
}
