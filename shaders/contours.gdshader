// Dessine les contours : trait sombre derrière chaque relief, arête claire devant.
// C'est ce qui donne l'aspect « pixel art dessiné à la main » aux modèles 3D.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D ecran : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D profondeur : hint_depth_texture, filter_nearest, repeat_disable;
uniform float seuil = 5.0;
uniform float force_trait : hint_range(0.0, 1.0) = 0.65;
uniform float force_arete : hint_range(0.0, 1.0) = 0.35;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

float distance_a(vec2 uv, mat4 inv) {
	float d = texture(profondeur, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	d = d * 2.0 - 1.0;
#endif
	vec4 v = inv * vec4(uv * 2.0 - 1.0, d, 1.0);
	return min(-v.z / v.w, 4000.0);
}

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	vec3 c = texture(ecran, SCREEN_UV).rgb;
	float ici = distance_a(SCREEN_UV, INV_PROJECTION_MATRIX);
	float haut = distance_a(SCREEN_UV + vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	float bas = distance_a(SCREEN_UV - vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	float gauche = distance_a(SCREEN_UV - vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	float droite = distance_a(SCREEN_UV + vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	float proche = min(min(haut, bas), min(gauche, droite));
	float marge = seuil * max(1.0, ici / 500.0);
	if (ici - proche > marge && ici < 3500.0) {
		c *= 1.0 - force_trait;
	} else if (max(haut, gauche) - ici > marge) {
		c *= 1.0 + force_arete;
	}
	ALBEDO = c;
}
