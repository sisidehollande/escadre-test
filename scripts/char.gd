## Un char : une caisse lourde sur coussin magnétique, et une tourelle qui tourne sans elle.
## Q et D tournent la caisse, la souris tourne la tourelle.
class_name Char
extends Speeder

const TOURNE := 2.6           ## vitesse de la tourelle, en radians par seconde
const GARDE_CHAR := 3.0

var tourelle: Node3D
var _modele_tourelle: LecteurVox.Modele
var _recul := 0.0             ## secousse du canon, de 0 à 1

func installer(c: Convoi, f: DonneesMachine, pos: Vector3, angle: float) -> void:
	super(c, f, pos, angle)
	garde = GARDE_CHAR
	force_turbo = 1.3
	pas_de_cote = 0.0
	pilotage_souris = false
	visee = angle
	tourelle = Node3D.new()
	_corps.add_child(tourelle)
	var place := Vector3.ZERO
	for t in modele.tourelles:
		place += t / modele.tourelles.size()
	tourelle.position = _coque.position + place
	_modele_tourelle = LecteurVox.charger(f.tourelle, true)
	var n := MeshInstance3D.new()
	n.mesh = _modele_tourelle.maillage
	n.material_override = _matiere
	tourelle.add_child(n)

## Ses armes sont montées sur la tourelle.
func point_armement() -> Array:
	return [tourelle, Vector3(0, _modele_tourelle.taille.y * 0.5, 0), _modele_tourelle.taille * 0.5]

func _toutes_visibles() -> bool:
	return false

func cadrage() -> Dictionary:
	var e := elan()
	return {
		"recul": demi_long * 1.7 + 50.0 + _pousse * 4.0,
		"hauteur": 50.0,
		"garde": 6.0,
		"champ": 60.0 + 16.0 * e,
		"roulis": _roulis * 0.15,
		"tremble": 0.10 * e * e,
	}

## La caisse encaisse le recul du gros canon.
func reculer(force: float) -> void:
	_recul = minf(_recul + force, 1.0)
	if tourelle:
		vit += tourelle.global_basis.orthonormalized().z * Vector3(1, 0, 1) * force * 16.0

func _poser(delta: float, ici: float, v: float, sens: Vector3) -> void:
	_roulis *= exp(-6.0 * delta) # une caisse lourde ne se couche pas dans les virages
	_recul *= exp(-7.0 * delta)
	super(delta, ici, v, sens)
	_corps.rotation.x += _recul * 0.10
	if tourelle == null:
		return
	var veut := cap
	if jumeau:
		var e := jumeau.dernier()
		if e and e.tir.length() > 0.5:
			veut = atan2(-e.tir.x, -e.tir.z)
	elif conduit:
		veut = visee
	elif arme_sol and is_instance_valid(arme_sol) and is_instance_valid(arme_sol.cible):
		var d: Vector3 = arme_sol.cible.position - position
		veut = atan2(-d.x, -d.z)
	tourelle.rotation.y = rotate_toward(tourelle.rotation.y, wrapf(veut - cap, -PI, PI), TOURNE * delta)

## La tourelle est-elle tournée vers cette direction ? Sinon le coup attend.
func aligne(dir: Vector3) -> bool:
	return absf(angle_difference(tourelle.global_rotation.y, atan2(-dir.x, -dir.z))) < 0.22
