## Le drone d'un autre joueur : on le voit voler et on peut l'abattre.
class_name DroneDistant
extends Node3D

var jumeau: Jumeau
var k := 0
var vel := Vector3.ZERO
var _avant := Vector3.ZERO

func installer(j: Jumeau, numero: int, f: DonneesDrone) -> void:
	jumeau = j
	k = numero
	var m := MeshInstance3D.new()
	m.mesh = LecteurVox.charger(f.modele).maillage
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/voxel.gdshader")
	mat.set_shader_parameter("couleur_reacteur", f.couleur)
	m.material_override = mat
	m.scale = Vector3.ONE * Drone.ECHELLE
	add_child(m)

func placer(p: Vector3, delta: float) -> void:
	vel = vel.lerp((p - _avant) / maxf(delta, 0.001), 0.2) if _avant != Vector3.ZERO else Vector3.ZERO
	_avant = p
	position = p
	if vel.length() > 12.0:
		var d := vel.normalized()
		basis = basis.slerp(Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.95 else Vector3.FORWARD), 1.0 - exp(-8.0 * delta)).orthonormalized()
