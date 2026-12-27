// Ramène toute l'image aux couleurs de donnees/palette.png, avec un tramage 8 bits.
// Remplace palette.png (une ligne de pixels, 64 au plus) pour changer toute l'ambiance du jeu.
shader_type canvas_item;

uniform sampler2D ecran : hint_screen_texture, filter_nearest;
uniform sampler2D palette : filter_nearest;
uniform int nb_couleurs = 47;
uniform float tramage : hint_range(0.0, 0.3) = 0.075;
uniform float parasites : hint_range(0.0, 1.0) = 0.0; // orage magnétique : lignes décalées
uniform float melange : hint_range(0.0, 1.0) = 1.0; // 0 = couleurs normales

const int BAYER[16] = { 0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5 };

void fragment() {
	vec2 uv = SCREEN_UV;
	if (parasites > 0.0) {
		float ligne = floor(FRAGCOORD.y / 3.0);
		float t = floor(TIME * 14.0);
		float r = fract(sin(ligne * 12.9898 + t * 78.233) * 43758.5453);
		uv.x += step(1.0 - parasites * 0.10, r) * (fract(r * 91.7) - 0.5) * 0.05;
	}
	vec3 c = texture(ecran, uv).rgb;
	ivec2 p = ivec2(FRAGCOORD.xy) % 4;
	float b = (float(BAYER[p.x + p.y * 4]) + 0.5) / 16.0 - 0.5;
	vec3 vise = c + b * tramage * (0.45 + 0.75 * max(c.r, max(c.g, c.b)));
	vec3 mieux = vec3(0.0);
	float ecart = 100.0;
	for (int i = 0; i < nb_couleurs; i++) {
		vec3 q = texelFetch(palette, ivec2(i, 0), 0).rgb;
		vec3 d = q - vise;
		float rm = (q.r + vise.r) * 0.5;
		float e = (2.0 + rm) * d.r * d.r + 4.0 * d.g * d.g + (3.0 - rm) * d.b * d.b;
		if (e < ecart) {
			ecart = e;
			mieux = q;
		}
	}
	COLOR = vec4(mix(c, mieux, melange), 1.0);
}
