## Voile de nuages en pixels, qui cache le passage entre l'orbite et la planète
## (accessible partout sous le nom « Voile »).
extends CanvasLayer

var _rect := ColorRect.new()
var _mat := ShaderMaterial.new()
var _texte := Label.new()
var _force := 0.0

func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	var s := Shader.new()
	s.code = """shader_type canvas_item;
uniform float force = 0.0;
uniform vec3 c1 : source_color = vec3(0.365, 0.42, 0.514);
uniform vec3 c2 : source_color = vec3(0.682, 0.741, 0.788);
uniform vec3 c3 : source_color = vec3(0.847, 0.894, 0.902);
const int BAYER[16] = { 0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5 };
float h(vec2 a) { vec3 q = fract(vec3(a.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float b(vec2 a) { vec2 i = floor(a), f = fract(a); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1,0)), f.x), mix(h(i + vec2(0,1)), h(i + vec2(1,1)), f.x), f.y); }
void fragment() {
	vec2 p = FRAGCOORD.xy;
	vec2 q = p * 0.012 + vec2(TIME * 0.2, TIME * 2.6); // les nuages défilent vers le haut
	float n = b(q) * 0.55 + b(q * 2.3 + 4.0) * 0.3 + b(q * 5.1) * 0.15;
	ivec2 i = ivec2(p) % 4;
	float seuil = (float(BAYER[i.x + i.y * 4]) + 0.5) / 16.0;
	float a = force * 1.9 - 0.45 + (n - 0.5) * 1.1;
	vec3 c = mix(c1, c2, step(seuil, clamp((n - 0.3) * 2.2, 0.0, 1.0)));
	c = mix(c, c3, step(seuil, clamp((n - 0.6) * 3.0, 0.0, 1.0)));
	COLOR = vec4(c, step(seuil, a) * step(0.001, force));
}"""
	_mat.shader = s
	_rect.material = _mat
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.visible = false
	add_child(_rect)
	_texte.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_texte.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_texte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_texte.add_theme_font_override("font", load("res://polices/titre.ttf"))
	_texte.add_theme_font_size_override("font_size", 18)
	_texte.add_theme_color_override("font_color", Color.WHITE)
	_texte.add_theme_color_override("font_shadow_color", Color("05060f"))
	add_child(_texte)

func _regler(f: float) -> void:
	_force = f
	_mat.set_shader_parameter("force", f)
	_rect.visible = f > 0.001

## Couleur des nuages, propre à chaque planète.
func colorer(c: Array[Color]) -> void:
	for i in mini(c.size(), 3):
		_mat.set_shader_parameter("c%d" % (i + 1), c[i])

var _anim: Tween

func _animer() -> Tween:
	if _anim:
		_anim.kill()
	_anim = create_tween()
	return _anim

## Enlève tout, tout de suite : on change d'écran.
func lever() -> void:
	if _anim:
		_anim.kill()
	_texte.text = ""
	_regler(0.0)

func couvrir(duree: float) -> void:
	var t := _animer()
	t.tween_method(_regler, _force, 1.0, duree)

func dissiper(duree: float) -> void:
	_texte.text = ""
	var t := _animer()
	t.tween_method(_regler, maxf(_force, 1.0), 0.0, duree)

func annoncer(texte: String) -> void:
	_texte.text = texte
