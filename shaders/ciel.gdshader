// Ciel vu du sol : dégradé de brume, étoiles et la géante Brumaire à l'horizon.
shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;

uniform vec3 brume : source_color = vec3(0.13, 0.19, 0.3);
uniform float tempete : hint_range(0.0, 1.0) = 0.0;
uniform float aurore : hint_range(0.0, 1.0) = 0.0;
uniform vec3 geante = vec3(0.45, 0.30, -0.84); // direction de la géante dans le ciel

void vertex() {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	POSITION = vec4(VERTEX.xy * 2.0, -0.999999, 1.0);
#else
	POSITION = vec4(VERTEX.xy * 2.0, 0.000001, 1.0);
#endif
}

float h(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }

void fragment() {
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, 1.0, 1.0);
	vec3 d = normalize((INV_VIEW_MATRIX * vec4(normalize(v.xyz / v.w), 0.0)).xyz);
	float haut = clamp(d.y * 2.2, 0.0, 1.0);
	vec3 c = mix(brume, brume * 0.16, pow(haut, 0.7));
	float clair = 1.0 - tempete;
	// étoiles, une par petite case de la sphère
	vec3 q = d * 90.0;
	vec3 k = floor(q);
	float e = h(k);
	if (e > 0.955) {
		vec3 m = k + 0.3 + 0.4 * vec3(h(k + 1.0), h(k + 2.0), h(k + 3.0));
		c += vec3(0.75, 0.85, 1.0) * step(length(q - m), 0.17) * (0.25 + e * 0.6) * haut * clair;
	}
	// géante gazeuse à bandes, à moitié dans l'ombre
	vec3 g = normalize(geante);
	float r = 0.27;
	vec3 dr = normalize(cross(vec3(0.0, 1.0, 0.0), g)), mo = cross(g, dr);
	vec2 u = vec2(dot(d, dr), dot(d, mo)) / r;
	float l = length(u);
	if (l < 1.0 && dot(d, g) > 0.0) {
		vec3 n = vec3(u, sqrt(1.0 - l * l));
		float b = sin((u.y * 0.94 + u.x * 0.3) * 17.0 + sin(u.x * 5.0) * 0.5);
		vec3 t = mix(vec3(0.10, 0.05, 0.20), mix(vec3(0.24, 0.10, 0.27), vec3(0.62, 0.42, 0.34), smoothstep(0.2, 0.9, b)), smoothstep(-0.7, 0.4, b));
		c = mix(c, t * (0.10 + 0.95 * smoothstep(-0.2, 0.8, dot(n, normalize(vec3(-0.7, 0.4, 0.5))))) + brume * 0.35, clair * 0.95);
	} else {
		// anneau
		vec2 a = vec2(u.x * 0.95 + u.y * 0.31, (u.y * 0.95 - u.x * 0.31) * 5.5);
		float ra = length(a);
		c += vec3(0.55, 0.42, 0.45) * step(1.35, ra) * step(ra, 2.0) * step(0.25, abs(fract(ra * 3.6) - 0.5)) * 0.45 * clair * step(0.0, dot(d, g));
	}
	c += vec3(0.15, 0.9, 0.45) * aurore * haut * (0.25 + 0.25 * sin(d.x * 9.0 + TIME) * sin(d.z * 7.0 - TIME * 0.7));
	ALBEDO = c;
}
