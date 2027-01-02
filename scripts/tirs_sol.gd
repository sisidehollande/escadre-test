## Tirs au sol : ils touchent les hostiles (camp 0, le joueur) ou les machines (camp 1), et s'arrêtent sur le relief.
class_name TirsSol
extends Projectiles

var surface: Surface

func _pesanteur() -> float:
	return Physique.pesanteur(surface.trajet)

func _monde() -> DonneesTrajet:
	return surface.trajet

func _crier(ou: Vector3, texte: String) -> void:
	surface.interface.texte_flottant(texte, ou, Jeu.TEXTE_DOUX)

func _fx() -> Effets:
	return surface.effets

func tirer(arme: DonneesArme, pos: Vector3, dir: Vector3, camp: int, bonus: float, cible: Node3D, vit_tireur: Vector3, allonge := 1.0, tireur: Node3D = null) -> void:
	super(arme, pos, dir, camp, bonus, cible, vit_tireur, allonge, tireur)
	Reseau.sol.tir_parti(arme, pos, dir, vit_tireur, camp, cible, _numero if arme.largage or arme.type == DonneesArme.Type.MISSILE else 0)

## Le tir d'un autre joueur, ou d'un ennemi qui vit chez lui (camp 1). Celui d'un ennemi peut nous blesser : s'il nous visait, il vise là où
## nous sommes vraiment, pas là où l'autre joueur nous voyait.
func montrer_sol(arme: DonneesArme, pos: Vector3, dir: Vector3, vit_tireur: Vector3, camp: int, cible: Node3D, peer: int, du_maitre: bool, numero := 0) -> void:
	if camp == 1 and cible is Machine and cible.jumeau == null:
		dir = (Surface.anticiper(pos, centre_de(cible), cible.vitesse_reelle(), arme) - pos).normalized()
	for k in arme.plombs:
		var n := tirs.size()
		_un_tir(arme, pos, dir, camp, 1.0 if camp == 1 and du_maitre else 0.0, cible, vit_tireur)
		if tirs.size() > n:
			tirs[-1].fantome = peer
			tirs[-1].n = numero

## Contre un joueur, c'est l'ordinateur du tireur qui décide. Contre un ennemi du jeu, celui de la cible.
func _leurrable(t: Tir) -> bool:
	return t.fantome == 0 if t.camp == 0 else Reseau.simule_ici(t.cible)

func _prevenir(t: Tir, quoi: int) -> void:
	Reseau.sol.missile_change(t, quoi)

## Un missile ou une bombe à abattre avant qu'il ne tombe chez nous.
func a_intercepter(p: Vector3, portee: float) -> Tir:
	var mieux: Tir = null
	for t in tirs:
		if t.age < 0.12 or not (t.missile() or t.arme.largage):
			continue
		if t.camp == 0 and (t.fantome == 0 or Reseau.allie(t.fantome)):
			continue
		var d := t.pos.distance_to(p)
		if d < portee and _voit(p, t.pos):
			portee = d
			mieux = t
	return mieux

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
	if t.camp == 1 and t.missile() and t.cible is Porteur and t.cible.jumeau:
		l.append(t.cible)
	if surface.visiteurs.is_empty() and surface.batiments_voisins.is_empty():
		return l
	if t.camp == 0: # entre joueurs : nos tirs touchent les machines des adversaires, les leurs s'arrêtent sur les nôtres
		if not t.fantome:
			return surface.adversaires()
		if not Reseau.allie(t.fantome):
			var tous := [] # une liste neuve : celle des ennemis n'accepte qu'eux
			tous.append_array(l)
			tous.append_array(surface.machines.filter(func(m: Machine) -> bool: return m.vivant))
			tous.append_array(surface.batiments.filter(func(b: Batiment) -> bool: return b.en_service()))
			return tous
	return l

## Un tir touche quelque chose. Chacun décide pour ce qui est à lui.
func _porter(t: Tir, c: Node3D, d: float, ou: Vector3, souffle := false) -> int:
	var a_un_autre := est_a_un_autre(c)
	if t.camp == 0 and t.fantome or t.camp == 1 and a_un_autre:
		surface.effets.etincelles(ou, t.arme.couleur, 3, 40.0, 0.3, 1.8)
		return 0
	var q := Balistique.frapper_sol(t.arme, c, ou, Vector3.ZERO if souffle else (t.vit - _vitesse_de(c)) / t.arme.vitesse_projectile)
	toucher(c, d * q[1], t.arme, ou, t.voulu)
	if t.voulu:
		annoncer(q[0], c, ou)
	if q[0] in [Balistique.Impact.RICOCHET, Balistique.Impact.ARRETE]:
		surface.effets.etincelles(ou, Color("ffe795"), 4, 90.0, 0.25, 1.3)
	return q[0]

static func est_a_un_autre(c: Node3D) -> bool:
	return c is Machine and c.jumeau != null or c is Batiment and c.voisin != 0

func _touche(t: Tir, avant: Vector3, _i: int) -> bool:
	var dome := surface.dome_sur(avant, t.pos, t.camp, t.fantome)
	if not dome.is_empty(): # le bouclier l'arrête
		t.pos = dome[1]
		surface.frapper_dome(dome[0], t.degats, t.arme, dome[1], t.camp, t.fantome, t.voulu)
		return true
	for c in _touchables(t):
		if c in t.deja:
			continue
		var p := centre_de(c)
		var q := Geometry3D.get_closest_point_to_segment(p, avant, t.pos)
		if q.distance_to(p) < rayon_de(c) + t.arme.epaisseur * 0.5:
			var impact := _porter(t, c, t.degats, q)
			t.deja.append(c)
			if impact == Balistique.Impact.RICOCHET and _ricocher(t, c):
				continue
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
		if d < t.arme.zone and not c in t.deja and not surface.a_couvert(centre_de(c), t.pos, t.camp, t.fantome):
			_porter(t, c, t.degats * lerpf(0.8, 0.3, clampf(d / t.arme.zone, 0.0, 1.0)), centre_de(c), true)
	if not t.fantome and t.camp == 0 and (t.arme.cratere > 0.0 or t.arme.souffle > 0.0):
		surface.exploser(t.pos, t.arme)

func cibles(camp: int) -> Array:
	if camp == 0:
		return surface.hostiles
	var l := []
	l.append_array(surface.machines.filter(func(m: Machine) -> bool: return m.vivant and not m.volant))
	if surface.colonie:
		l.append_array(surface.batiments.filter(func(b: Batiment) -> bool: return b.en_service()))
	l.append_array(surface.drones_en_vol())
	l.append_array(surface.visiteurs.filter(func(m: Machine) -> bool: return m.vivant and not m.volant))
	l.append_array(surface.batiments_voisins.filter(func(b: Batiment) -> bool: return b.en_service()))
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

## Ce que vaut une arme contre cette machine : son bouclier d'abord, s'il tient.
static func contre(c: Node3D, arme: DonneesArme) -> float:
	return arme.contre_bouclier if c is Mecha and c.bouclier > 0.0 else arme.contre_coque

func toucher(c: Node3D, d: float, arme: DonneesArme, ou: Vector3, voulu := true) -> void:
	if c is Machine and c.jumeau:
		Reseau.sol.frapper(c, d, arme, ou)
	elif c is Batiment and c.voisin:
		Reseau.sol.frapper_batiment(c, d, arme, ou, false, voulu)
	elif c is Hostile:
		c.encaisser(d * (arme.contre_batiment if c.fixe() else 1.0), arme, ou)
	elif c is Batiment:
		c.blesser(d * arme.contre_coque * arme.contre_batiment)
	else:
		c.blesser(d * contre(c, arme), ou)
