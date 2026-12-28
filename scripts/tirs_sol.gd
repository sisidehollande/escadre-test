## Tirs au sol : ils touchent les hostiles (camp 0, le joueur) ou les machines (camp 1), et s'arrêtent sur le relief.
class_name TirsSol
extends Projectiles

var surface: Surface

func _pesanteur() -> float:
	return Physique.pesanteur(surface.trajet)

func _fx() -> Effets:
	return surface.effets

func _chercher(t: Tir) -> Node3D:
	return surface.hostile_proche(t.pos, 300.0) if t.camp == 0 else surface.machine_proche(t.pos, 300.0)

func _vitesse_de(n: Node3D) -> Vector3:
	return n.vitesse_reelle() if n.has_method("vitesse_reelle") else Autodirecteur.vitesse_de(n)

func _place_de(n: Node3D) -> Vector3:
	return centre_de(n)

func _voit(a: Vector3, b: Vector3) -> bool:
	return surface.voit(a, b)

func _dire(p: Vector3, texte: String) -> void:
	surface.interface.texte_flottant(texte, p, Jeu.VERT)

func _illumine(t: Tir) -> bool:
	var m := t.tireur as Machine
	if m == null or not m.vivant:
		return false
	if m.conduit and m.arme_sol:
		return is_same(m.arme_sol.cible, t.cible) and m.outil == Machine.Outil.ARME
	return _voit(centre_de(m), centre_de(t.cible))

func _point_fil(t: Tir) -> Vector3:
	var m := t.tireur as Machine
	if m == null or not m.vivant:
		return Vector3.INF
	if m.conduit:
		return surface.point_vise(t.pos, m, t.arme)
	return centre_de(t.cible) if t.cible else Vector3.INF

## Le vaisseau en vol n'est touché que par les missiles tirés sur lui.
func _touchables(t: Tir) -> Array:
	var l := cibles(t.camp)
	if t.camp == 1 and t.missile() and surface.porteur and surface.porteur.pilote:
		l.append(surface.porteur)
	return l

func _touche(t: Tir, avant: Vector3, _i: int) -> bool:
	for c in _touchables(t):
		if c in t.deja:
			continue
		var p := centre_de(c)
		var q := Geometry3D.get_closest_point_to_segment(p, avant, t.pos)
		if q.distance_to(p) < rayon_de(c) + t.arme.epaisseur * 0.5:
			toucher(c, t.degats, t.arme, q)
			t.deja.append(c)
			if t.perce > 0:
				t.perce -= 1
				continue
			return true
	if t.pos.y < surface.relief.hauteur(t.pos.x, t.pos.z) + 1.0:
		surface.effets.etincelles(t.pos + Vector3.UP * 2.0, surface.trajet.sol_3, 3, 34.0, 0.4, 1.8)
		return true
	return false

func _frole(t: Tir) -> bool:
	return _touchables(t).any(func(c: Node3D) -> bool: return t.pos.distance_to(centre_de(c)) - rayon_de(c) < t.arme.proximite)

func _souffle(t: Tir) -> void:
	_boum(t.pos, t.arme)
	for c in _touchables(t).duplicate():
		var d := t.pos.distance_to(centre_de(c)) - rayon_de(c)
		if d < t.arme.zone and not c in t.deja:
			toucher(c, t.degats * lerpf(0.8, 0.3, clampf(d / t.arme.zone, 0.0, 1.0)), t.arme, centre_de(c))

func cibles(camp: int) -> Array:
	if camp == 0:
		return surface.hostiles
	var l := []
	l.append_array(surface.machines.filter(func(m: Machine) -> bool: return m.vivant and not m.volant))
	if surface.colonie:
		l.append_array(surface.batiments.filter(func(b: Batiment) -> bool: return b.en_service()))
	l.append_array(surface.drones_en_vol())
	return l

static func centre_de(c: Node3D) -> Vector3:
	if c is Drone or c is Porteur:
		return c.position
	return c.position + Vector3.UP * (24.0 if c is Mecha else ((0.0 if c.a_pattes() else 6.0) if c is Hostile else (16.0 if c is Batiment else 9.0)))

static func rayon_de(c: Node3D) -> float:
	if c is Drone:
		return Drone.RAYON
	if c is Batiment:
		return c.rayon * 0.6
	return c.rayon if c is Hostile else (19.0 if c is Mecha else maxf(c.demi_large, 9.0) + 3.0)

func toucher(c: Node3D, d: float, arme: DonneesArme, ou: Vector3) -> void:
	if c is Hostile:
		c.encaisser(d, arme, ou)
	elif c is Batiment:
		c.blesser(d * arme.contre_coque)
	else:
		c.blesser(d * arme.contre_coque, ou)
