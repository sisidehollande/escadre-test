## Bras articulé en deux segments, avec une pince à trois doigts. Sert aux vaisseaux.
class_name Bras
extends Node3D

const LONG_SEGMENT := 20.0 ## longueur du modèle bras_segment.vox

var _segments: Array[MeshInstance3D] = []
var _pince := Node3D.new()
var _doigts: Array[Node3D] = []
var _grosseur := 1.0

func installer(grosseur: float) -> void:
	_grosseur = grosseur
	for i in 2:
		_segments.append(piece("bras_segment"))
		add_child(_segments[i])
	add_child(_pince)
	for i in 3:
		var axe := Node3D.new()
		axe.rotation.z = i * TAU / 3.0
		_pince.add_child(axe)
		var doigt := Node3D.new()
		doigt.position.y = 1.6
		axe.add_child(doigt)
		var m := piece("bras_doigt")
		m.position.z = -4.0
		doigt.add_child(m)
		_doigts.append(doigt)
	_pince.scale = Vector3.ONE * grosseur
	visible = false

static var _matiere: ShaderMaterial
static func piece(nom: String) -> MeshInstance3D:
	if _matiere == null:
		_matiere = ShaderMaterial.new()
		_matiere.shader = preload("res://shaders/voxel.gdshader")
	var m := MeshInstance3D.new()
	m.mesh = LecteurVox.charger("res://modeles/%s.vox" % nom).maillage
	m.material_override = _matiere
	return m

## Tend le bras de a (sur la coque) jusqu'à b. Les segments coulissent, le coude se plie vers « haut ». ouverture : 0 = pince fermée.
func tendre(a: Vector3, b: Vector3, haut: Vector3, ouverture: float) -> void:
	visible = true
	var d := b - a
	var l := maxf(d.length(), 0.5)
	d /= l
	var cote := (haut - d * haut.dot(d))
	cote = cote.normalized() if cote.length() > 0.05 else d.cross(Vector3.RIGHT).normalized()
	var seg := maxf(l * 0.58, 6.0)
	var coude := a + d * l * 0.5 + cote * sqrt(maxf(seg * seg - l * l * 0.25, 0.0))
	for s in [[_segments[0], a, coude], [_segments[1], coude, b]]:
		var v: Vector3 = s[2] - s[1]
		var n: float = maxf(v.length(), 0.1)
		s[0].global_transform = Transform3D(_regarder(v / n).scaled_local(Vector3(_grosseur, _grosseur, n / LONG_SEGMENT)), (s[1] + s[2]) * 0.5)
	_pince.global_transform = Transform3D(_regarder((b - coude).normalized()).scaled_local(Vector3.ONE * _grosseur), b - (b - coude).normalized() * 3.0 * _grosseur)
	for f in _doigts:
		f.rotation.x = 0.15 + 0.75 * ouverture

static func _regarder(d: Vector3) -> Basis:
	return Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.98 else Vector3.RIGHT)
