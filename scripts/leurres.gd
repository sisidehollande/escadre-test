## Leurres en vol : fusées thermiques et nuages de paillettes. Ils attirent les missiles qui passent près d'eux.
class_name Leurres
extends Node3D

enum Genre { FUSEES, PAILLETTES }

class Leurre:
	var pos: Vector3
	var vel: Vector3
	var genre: int
	var vie: float
	var porteur: Node3D    ## celui qu'il protège
	var salve := 0

## Les salves d'un vaisseau. Celles du joueur viennent de ses munitions (chargeurs.gd) ; celles des autres se refont avec le temps.
class Reserve:
	var stock := [0, 0]
	var plein := [0, 0]
	var chargeurs: Chargeurs
	var _repos := [0.0, 0.0]
	var _refait := [0.0, 0.0]

	func _init(fusees: int, paillettes: int) -> void:
		plein = [fusees, paillettes]
		stock = plein.duplicate()

	func avancer(delta: float) -> void:
		for g in 2:
			_repos[g] = maxf(_repos[g] - delta, 0.0)
			if chargeurs:
				stock[g] = chargeurs.compte(["leurres", "paillettes"][g])
				plein[g] = chargeurs.plein[["leurres", "paillettes"][g]]
				continue
			if stock[g] >= plein[g]:
				_refait[g] = 0.0
				continue
			_refait[g] += delta / Leurres.reglages().recharge
			if _refait[g] >= 1.0:
				_refait[g] = 0.0
				stock[g] += 1

	func prendre(g: int) -> bool:
		if stock[g] <= 0 or _repos[g] > 0.0:
			return false
		stock[g] -= 1
		if chargeurs:
			chargeurs.prendre(["leurres", "paillettes"][g])
		_repos[g] = Leurres.reglages().entre_salves
		return true

static var _reglages: DonneesMissiles
static func reglages() -> DonneesMissiles:
	if _reglages == null:
		_reglages = load("res://donnees/missiles.tres")
	return _reglages

var actifs: Array[Leurre] = []
var _salve := 0

func _fx() -> Effets:
	return (get_parent() as Projectiles)._fx()

## Une salve part de « porteur ». « large » : demi-largeur du vaisseau.
func lacher(porteur: Node3D, genre: int, pos: Vector3, vel: Vector3, arriere: Vector3, large: float) -> void:
	var r := reglages()
	_salve += 1
	var cote := arriere.cross(Vector3.UP).normalized()
	if cote == Vector3.ZERO:
		cote = Vector3.RIGHT
	for k in (r.fusees_par_salve if genre == Genre.FUSEES else 1):
		var l := Leurre.new()
		l.porteur = porteur
		l.genre = genre
		l.salve = _salve
		if genre == Genre.FUSEES: # elles partent en éventail, des deux côtés
			var s := 1.0 if k % 2 == 0 else -1.0
			var rang := k / 2
			l.pos = pos + cote * s * large * 0.6
			l.vel = vel * 0.45 + cote * s * (70.0 + 34.0 * rang) + arriere * (40.0 + 26.0 * rang) + Vector3.DOWN * (18.0 + 14.0 * rang)
			l.vie = r.duree_fusee * randf_range(0.85, 1.1)
		else:
			l.pos = pos + arriere * large
			l.vel = vel * 0.2 + arriere * 40.0
			l.vie = r.duree_paillettes
		actifs.append(l)
	var fx := _fx()
	if genre == Genre.FUSEES:
		fx.eclair(pos, Color("ffe0a0"), 3.0, 160.0, 0.35)
	else:
		for k in 46: # des lamelles d'aluminium qui scintillent
			fx.cube(pos + arriere * large + Effets._hasard() * 5.0, vel * 0.2 + arriere * 30.0 + Effets._hasard() * randf_range(16, 62), [Color("ffffff"), Color("d8e4e6"), Color("8393a8")][randi() % 3], randf_range(1.6, r.duree_paillettes), randf_range(0.9, 1.9))
	Sons.jouer_ici("leurre", pos, 0.8)

func _process(delta: float) -> void:
	if actifs.is_empty():
		return
	var fx := _fx()
	for i in range(actifs.size() - 1, -1, -1):
		var l := actifs[i]
		l.vie -= delta
		l.vel *= exp(-(0.7 if l.genre == Genre.FUSEES else 2.2) * delta)
		if l.genre == Genre.FUSEES:
			l.vel.y -= 16.0 * delta
			fx.cube(l.pos, l.vel * 0.2, Color("fff6d8") if randf() < 0.6 else Color("ffe795"), 0.16, randf_range(3.2, 4.8))
			if randf() < delta * 26.0:
				fx.cube(l.pos, Effets._hasard() * 6.0, Color("8393a8") if randf() < 0.7 else Color("f5ad38"), 0.9, randf_range(1.4, 2.6))
		l.pos += l.vel * delta
		if l.vie <= 0.0:
			actifs.remove_at(i)

## Un leurre attire-t-il ce missile ? Une seule chance par salve. Renvoie le leurre, ou null.
func attirer(t: Projectiles.Tir) -> Leurre:
	var r := reglages()
	var guidage := t.arme.guidage
	var nez := t.vit.normalized()
	for l in actifs:
		if t.essais.has(l.salve) or l.porteur != t.cible:
			continue
		var base: float = (r.chance_fusee if l.genre == Genre.FUSEES else r.chance_paillettes)[guidage]
		if base <= 0.0:
			continue
		var d := l.pos - t.pos
		if d.length() > r.portee_leurre or d.normalized().dot(nez) < 0.4:
			continue
		t.essais[l.salve] = true
		if randf() < clampf(base * _facteur(t, l, nez), 0.0, 0.95):
			return l
	return null

## Contre la chaleur, couper les gaz aide. Contre un radar, il faut lui présenter le flanc.
func _facteur(t: Projectiles.Tir, l: Leurre, nez: Vector3) -> float:
	if l.genre == Genre.FUSEES:
		return lerpf(1.4, 0.8, clampf(Autodirecteur.chaleur(t.cible), 0.0, 1.0))
	var v := Autodirecteur.vitesse_de(t.cible)
	return lerpf(0.85, 1.4, 1.0 - absf(v.normalized().dot(nez))) if v.length() > 12.0 else 1.0
