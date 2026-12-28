## Le double, chez nous, d'un vaisseau simulé sur l'ordinateur d'un autre joueur.
## Il garde les dernières positions reçues et les rejoue avec un petit retard, pour un mouvement fluide.
class_name Jumeau
extends RefCounted

## Ce qui voyage à chaque battement, pour un vaisseau. Même ordre à l'écriture et à la lecture.
class Etat:
	var t := 0.0
	var pos := Vector3.ZERO
	var vel := Vector3.ZERO       ## avec la vitesse verticale
	var cap := 0.0
	var tangage := 0.0
	var roulis := 0.0
	var poussee := 0.0
	var coque := 1.0
	var bouclier := 0.0
	var drapeaux := 0
	var tir := Vector3.ZERO       ## où regardent ses canons
	var fore := Vector3.ZERO      ## bout du rayon de sa foreuse
	var drones: Array = []        ## [numéro de fiche, position]

enum Drapeau { FURTIF = 1, TURBO = 2, FORE = 4, PACIFIQUE = 8, INTOUCHABLE = 16, IONISE = 32, RADAR = 64, CONDUIT = 128 }

const GARDES := 14

var radar := false
var peer := 0
var n := 0
var desc := {}
var pnj := false              ## bandit simulé par un autre joueur
var fiche: DonneesVaisseau
var noeud: Vaisseau
var organes := {}
var feux := []
var etats: Array[Etat] = []
var drones: Array[DroneDistant] = []
var annonce := false          ## vrai dès que ses pannes en cours sont connues

func recevoir(e: Etat) -> void:
	if not etats.is_empty() and e.t <= etats[-1].t:
		return
	if not etats.is_empty() and e.pos.distance_to(etats[-1].pos) > 900.0: # saut : on ne traverse pas la carte en glissant
		etats.clear()
	etats.append(e)
	if etats.size() > GARDES:
		etats.pop_front()

func dernier() -> Etat:
	return etats[-1] if not etats.is_empty() else null

## L'état à l'instant t, entre deux nouvelles reçues, ou prolongé un moment s'il n'y en a plus.
func lire(t: float) -> Etat:
	if etats.is_empty():
		return null
	var b := etats[-1]
	if t >= b.t:
		var r := _copie(b)
		r.pos += b.vel * minf(t - b.t, Reseau.reglages().prolonger)
		return r
	for i in range(etats.size() - 1, 0, -1):
		var a := etats[i - 1]
		if t >= a.t:
			b = etats[i]
			var k := (t - a.t) / maxf(b.t - a.t, 0.001)
			var r := _copie(b)
			var d := b.t - a.t
			r.pos = _courbe(a.pos, a.vel * d, b.pos, b.vel * d, k)
			r.vel = a.vel.lerp(b.vel, k)
			r.cap = lerp_angle(a.cap, b.cap, k)
			r.tangage = lerpf(a.tangage, b.tangage, k)
			r.roulis = lerpf(a.roulis, b.roulis, k)
			r.poussee = lerpf(a.poussee, b.poussee, k)
			r.tir = a.tir.lerp(b.tir, k)
			r.fore = a.fore.lerp(b.fore, k)
			if a.drones.size() == b.drones.size():
				r.drones = []
				for j in b.drones.size():
					r.drones.append([b.drones[j][0], (a.drones[j][1] as Vector3).lerp(b.drones[j][1], k)])
			return r
	return etats[0]

static func _courbe(a: Vector3, va: Vector3, b: Vector3, vb: Vector3, k: float) -> Vector3:
	var k2 := k * k
	var k3 := k2 * k
	return a * (2.0 * k3 - 3.0 * k2 + 1.0) + va * (k3 - 2.0 * k2 + k) + b * (3.0 * k2 - 2.0 * k3) + vb * (k3 - k2)

static func _copie(e: Etat) -> Etat:
	var r := Etat.new()
	for c in ["t", "pos", "vel", "cap", "tangage", "roulis", "poussee", "coque", "bouclier", "drapeaux", "tir", "fore", "drones"]:
		r.set(c, e.get(c))
	return r

# ------------------------------------------------------------------ octets
static func ecrire(f: StreamPeerBuffer, n_: int, e: Etat) -> void:
	f.put_u16(n_)
	f.put_u8(e.drapeaux)
	for v in [e.pos, e.vel, e.tir]:
		f.put_float(v.x)
		f.put_float(v.y)
		f.put_float(v.z)
	f.put_half(wrapf(e.cap, -PI, PI))
	f.put_half(e.tangage)
	f.put_half(e.roulis)
	f.put_half(e.poussee)
	f.put_u8(ceili(clampf(e.coque, 0.0, 1.0) * 255.0))
	f.put_u8(roundi(clampf(e.bouclier, 0.0, 1.0) * 255.0))
	if e.drapeaux & Drapeau.FORE:
		f.put_float(e.fore.x)
		f.put_float(e.fore.y)
		f.put_float(e.fore.z)
	f.put_u8(e.drones.size())
	for d in e.drones:
		f.put_u8(d[0])
		f.put_float(d[1].x)
		f.put_float(d[1].y)
		f.put_float(d[1].z)

## Renvoie [numéro, état], ou une liste vide si le paquet est abîmé.
static func dechiffrer(f: StreamPeerBuffer, t: float) -> Array:
	if f.get_available_bytes() < 50:
		return []
	var e := Etat.new()
	e.t = t
	var n_ := f.get_u16()
	e.drapeaux = f.get_u8()
	e.pos = _vecteur(f)
	e.vel = _vecteur(f)
	e.tir = _vecteur(f)
	e.cap = f.get_half()
	e.tangage = f.get_half()
	e.roulis = f.get_half()
	e.poussee = f.get_half()
	e.coque = f.get_u8() / 255.0
	e.bouclier = f.get_u8() / 255.0
	if e.drapeaux & Drapeau.FORE:
		if f.get_available_bytes() < 13:
			return []
		e.fore = _vecteur(f)
	var nb := f.get_u8()
	if nb > 24 or f.get_available_bytes() < nb * 13:
		return []
	for i in nb:
		e.drones.append([f.get_u8(), _vecteur(f)])
	if not (e.pos.is_finite() and e.vel.is_finite() and e.tir.is_finite() and is_finite(e.cap + e.tangage + e.roulis + e.poussee)):
		return []
	return [n_, e]

static func _vecteur(f: StreamPeerBuffer) -> Vector3:
	return Vector3(f.get_float(), f.get_float(), f.get_float())
