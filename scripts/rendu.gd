## Tout l'aspect visuel : fond spatial, soleil, contours et palette 8 bits.
## Clique sur le nœud « Rendu » dans scenes/partie.tscn pour régler ces valeurs dans l'inspecteur.
class_name Rendu
extends Node3D

@export_group("Style 8 bits")
## 1 = couleurs limitées à la palette, 0 = couleurs normales.
@export_range(0.0, 1.0) var force_palette := 1.0
## Force du tramage (les petits points qui mélangent deux couleurs).
@export_range(0.0, 0.3) var tramage := 0.075
@export_range(0.0, 1.0) var contours := 0.65
@export var palette: Texture2D = preload("res://donnees/palette.png")

## À cocher pour les missions au sol : ciel bouché, brume et lumière rasante.
@export var au_sol := false

@export_group("Lumière")
@export var angle_soleil := Vector3(-52.0, -48.0, 0.0)
@export var couleur_soleil := Color(1.0, 0.93, 0.82)
@export_range(0.0, 4.0) var force_soleil := 2.3
@export var couleur_ombre := Color(0.30, 0.38, 0.72)
@export_range(0.0, 2.0) var force_ombre := 0.85
@export var ombres_portees := true

var fond: ShaderMaterial
var _soleil: DirectionalLight3D
var _env: Environment
var _ciel: ShaderMaterial
var _contours: ShaderMaterial
var _traits: MeshInstance3D
var _palette: ShaderMaterial

func _ready() -> void:
	var soleil := DirectionalLight3D.new()
	soleil.rotation_degrees = angle_soleil
	soleil.light_color = couleur_soleil
	soleil.light_energy = force_soleil
	soleil.shadow_enabled = ombres_portees
	soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	soleil.directional_shadow_max_distance = 1500.0
	soleil.shadow_bias = 0.6
	soleil.shadow_normal_bias = 1.5
	add_child(soleil)
	_soleil = soleil
	Video.change.connect(_regler)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = couleur_ombre
	env.ambient_light_energy = force_ombre
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_strength = 0.9
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 0.95
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	_env = env
	if au_sol:
		env.background_color = Color("151a3c")
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	fond = ShaderMaterial.new()
	fond.shader = preload("res://shaders/espace.gdshader")
	fond.render_priority = -100
	if au_sol:
		_ciel = ShaderMaterial.new()
		_ciel.shader = preload("res://shaders/ciel.gdshader")
		_ciel.render_priority = -100
		_plein_ecran(_ciel)
	else:
		_plein_ecran(fond)
	_contours = ShaderMaterial.new()
	_contours.shader = preload("res://shaders/contours.gdshader")
	_contours.render_priority = -50
	_contours.set_shader_parameter("force_trait", contours)
	_traits = _plein_ecran(_contours)

	var calque := CanvasLayer.new()
	calque.layer = 0
	add_child(calque)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_palette = ShaderMaterial.new()
	_palette.shader = preload("res://shaders/palette.gdshader")
	_palette.set_shader_parameter("palette", palette)
	_palette.set_shader_parameter("nb_couleurs", mini(palette.get_width(), 64))
	_palette.set_shader_parameter("tramage", tramage)
	_palette.set_shader_parameter("melange", force_palette)
	rect.material = _palette
	calque.add_child(rect)
	_regler()

## Allège l'image selon les réglages vidéo.
func _regler() -> void:
	var n: Dictionary = Video.niveau()
	_soleil.shadow_enabled = ombres_portees and n.ombres > 0
	_env.glow_enabled = n.halo
	_traits.visible = n.contours

func _plein_ecran(mat: ShaderMaterial) -> MeshInstance3D:
	var q := QuadMesh.new()
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = mat
	mi.extra_cull_margin = 16384.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.ignore_occlusion_culling = true
	add_child(mi)
	return mi

## Appelé par la caméra : fait défiler les étoiles.
func suivre(pos: Vector3, lacet: float) -> void:
	if au_sol:
		return
	fond.set_shader_parameter("decalage", Vector2(pos.x, pos.z))
	fond.set_shader_parameter("rotation", lacet)

## Lumière et brume de la planète. blizzard et magnetique vont de 0 à 1.
func ambiance_sol(t: DonneesTrajet, blizzard: float, magnetique: float, temps: float, recul: float) -> void:
	var brume := t.brume.lerp(t.brume_tempete, blizzard * 0.85).lerp(Color("3a2a70"), magnetique * 0.6)
	_env.background_color = brume
	_env.fog_light_color = brume
	_env.fog_density = lerpf(0.00020, 0.00115, blizzard) * minf(1.0, 430.0 / recul)
	_soleil.light_energy = t.force_soleil * (1.0 - 0.6 * blizzard) * (1.0 - 0.55 * magnetique)
	_soleil.light_color = t.soleil.lerp(Color("9d78f2"), magnetique * (0.6 + 0.4 * sin(temps * 5.0)))
	_env.ambient_light_color = t.ombre.lerp(Color("68c258"), magnetique * (0.25 + 0.2 * sin(temps * 2.3)))
	_palette.set_shader_parameter("parasites", magnetique)
	_ciel.set_shader_parameter("brume", brume)
	_ciel.set_shader_parameter("tempete", blizzard)
	_ciel.set_shader_parameter("aurore", magnetique)

## Événements dans l'espace. Les deux valeurs vont de 0 à 1.
func ambiance_espace(eruption: float, ionique: float, temps: float) -> void:
	_soleil.light_energy = force_soleil * (1.0 + eruption * 1.8) * (1.0 - ionique * 0.45)
	_soleil.light_color = couleur_soleil.lerp(Color("ffa060"), eruption).lerp(Color("9d78f2"), ionique * (0.6 + 0.4 * sin(temps * 9.0)))
	_env.ambient_light_color = couleur_ombre.lerp(Color("c04838"), eruption * 0.7).lerp(Color("5c36c4"), ionique * 0.6)
	_palette.set_shader_parameter("parasites", maxf(ionique * 0.8, eruption * 0.25))

## Direction d'où vient la lumière.
func vers_soleil() -> Vector3:
	return _soleil.global_basis.z.normalized()
