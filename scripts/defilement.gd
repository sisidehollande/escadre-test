## Ce qui donne la vitesse à l'œil quand on conduit au sol : cailloux qui défilent et traînées d'air.
## Tout se passe dans la carte graphique : les objets se replacent seuls autour de la caméra.
class_name Defilement
extends Node3D

const CAILLOUX := 2600
const TRAINEES := 130

var _sol := ShaderMaterial.new()
var _air := ShaderMaterial.new()
var _trainees: MultiMeshInstance3D
var _cailloux: MultiMeshInstance3D
var _vit := Vector3.ZERO

func installer(r: Relief) -> void:
	var img := Image.create_empty(r.nz, r.nx, false, Image.FORMAT_RH)
	for x in r.nx:
		for z in r.nz:
			img.set_pixel(z, x, Color(snappedf(r._h[x * r.nz + z], Relief.PAS), 0, 0))
	_sol.shader = preload("res://shaders/cailloux.gdshader")
	_sol.set_shader_parameter("hauteurs", ImageTexture.create_from_image(img))
	_sol.set_shader_parameter("demi", r.demi)
	_sol.set_shader_parameter("pas_grille", Relief.CASE)
	_sol.set_shader_parameter("teinte_1", r.trajet.roche_1)
	_sol.set_shader_parameter("teinte_2", r.trajet.sol_3.lightened(0.25))
	_sol.set_shader_parameter("teinte_3", r.trajet.roche_3)
	_cailloux = _semer(CAILLOUX, _sol)
	_air.shader = preload("res://shaders/trainees.gdshader")
	_air.set_shader_parameter("teinte", r.trajet.flocons)
	_trainees = _semer(TRAINEES, _air)

func _semer(n: int, mat: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var b := BoxMesh.new()
	b.size = Vector3.ONE
	mm.mesh = b
	mm.instance_count = n
	for i in n:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(randf(), randf(), randf(), randf()))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3.ONE * -20000, Vector3.ONE * 40000)
	mi.visible = false
	add_child(mi)
	return mi

## À appeler à chaque image. « vit » est la vitesse de la machine conduite.
func suivre(oeil: Vector3, vit: Vector3, actif: bool, delta: float, haut := 0.0) -> void:
	_vit = _vit.lerp(vit, 1.0 - exp(-7.0 * delta))
	var v := _vit.length()
	_cailloux.visible = actif
	_trainees.visible = actif and v > 70.0
	_sol.set_shader_parameter("centre", oeil)
	_sol.set_shader_parameter("rayon", 300.0 + haut * 2.4) # vu de plus haut, il en faut plus loin, et de plus gros
	_sol.set_shader_parameter("grossir", 1.0 + haut / 70.0)
	_air.set_shader_parameter("echelle", 1.0 + clampf(haut / 90.0, 0.0, 1.3))
	_air.set_shader_parameter("centre", oeil + _vit * 0.12)
	_air.set_shader_parameter("sens", _vit / maxf(v, 0.1))
	_air.set_shader_parameter("force", clampf((v - 70.0) / 330.0, 0.0, 1.0))
