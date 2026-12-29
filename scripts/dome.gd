## La bulle d'un dôme : une grille d'hexagones à peine visible, qui s'allume là où un tir la touche (shaders/dome.gdshader).
class_name Dome
extends MeshInstance3D

const IMPACTS := 6

var rayon := 230.0
var _mat := ShaderMaterial.new()
var _coups := PackedVector4Array()   ## direction de l'impact, et son âge
var _suivant := 0
var _force := 0.0

func _ready() -> void:
	var s := SphereMesh.new()
	s.radius = rayon
	s.height = rayon * 2.0
	s.radial_segments = 48
	s.rings = 24
	mesh = s
	_mat.shader = preload("res://shaders/dome.gdshader")
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in IMPACTS:
		_coups.append(Vector4(0, 1, 0, 9.0))
	visible = false

## Un tir vient de s'écraser dessus.
func frapper(ou: Vector3) -> void:
	var d := global_basis.orthonormalized().inverse() * (ou - global_position).normalized()
	_coups[_suivant] = Vector4(d.x, d.y, d.z, 0.0)
	_suivant = (_suivant + 1) % IMPACTS

func montrer(leve: bool, part: float, delta: float) -> void:
	_force = move_toward(_force, float(leve), delta * (1.4 if leve else 4.0))
	visible = _force > 0.01
	if not visible:
		return
	for i in IMPACTS:
		_coups[i].w += delta
	_mat.set_shader_parameter("coups", _coups)
	_mat.set_shader_parameter("force", _force)
	_mat.set_shader_parameter("part", part)
