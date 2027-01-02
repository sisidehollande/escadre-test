## Une tourelle : cherche une cible, pivote et tire toute seule.
class_name Tourelle
extends MeshInstance3D

var arme: DonneesArme
var porteur: Vaisseau
var cible: Node3D ## vaisseau, ou drone du joueur
var angle := 0.0
var organe: Armature.Organe ## son mécanisme : abîmé, elle recharge lentement ; détruit, elle ne tire plus

var _recharge := 0.0
var _coups := 0
var _entre_coups := 0.0
var _recherche := 0.0
var _verrou := 0.0            ## missile : accrochage en cours, de 0 à 1
var _voit := true
var part_charge := 0.0        ## faisceau : charge, de 0 à 1
var tient := 0.0              ## faisceau : secondes de rayon restantes
var _a_bruler := 0.0          ## faisceau : temps pas encore compté en dégâts
var chaleur := 0.0            ## canon à tir rapide : à 1, il surchauffe
var bloquee := false          ## surchauffé, il attend de refroidir
var _depuis_tir := 9.0
var coupee := 0.0             ## secondes restantes : une charge ionique ou magnétique l'a fait taire
var _repit := 0.0             ## elle ne peut pas être coupée de nouveau tout de suite
var _suivi: Node3D            ## cible que l'on est en train d'accrocher

func installer(a: DonneesArme, v: Vaisseau, matiere: Material) -> void:
	arme = a
	porteur = v
	mesh = LecteurVox.charger(a.modele, true).maillage
	material_override = matiere
	scale = Vector3.ONE * a.taille
	_recharge = 0.0 if Jeu.aventure and v.camp == Vaisseau.JOUEUR else randf() * a.cadence # nos armes sont prêtes au départ
	_recherche = randf() * 0.4
	if position.z > v.demi_long * 0.3: # les tourelles arrière regardent vers l'arrière
		angle = PI
		rotation.y = PI

func portee() -> float:
	return arme.portee * porteur.bonus_portee()

## Portée quand le joueur tire lui-même.
func portee_manuelle() -> float:
	return portee() * CameraTactique.pilotage().portee_manuelle

func actualiser(delta: float) -> void:
	var avant := part_charge + tient
	_agir(delta)
	if arme.type == DonneesArme.Type.FAISCEAU and avant > 0.0 and part_charge + tient == avant: # plus personne ne s'en occupe : il s'éteint
		_couper(delta)

func couper_arme(duree: float) -> bool:
	if _repit > 0.0 and coupee <= 0.0:
		return false
	coupee = maxf(coupee, duree)
	_repit = coupee + 3.0
	return true

## Le canon refroidit dès qu'il se tait un instant.
func _refroidir(delta: float) -> void:
	_depuis_tir += delta
	if _depuis_tir > Balistique.reglages().delai:
		chaleur = maxf(chaleur - Balistique.reglages().froid * delta, 0.0)
	if bloquee and chaleur <= Balistique.reglages().reprise:
		bloquee = false

func _chauffer() -> void:
	if arme.echauffe <= 0.0:
		return
	_depuis_tir = 0.0
	chaleur = minf(chaleur + arme.echauffe, 1.0)
	if chaleur >= 1.0 and not bloquee:
		bloquee = true
		if porteur.conduit and porteur._dit_verrou <= 0.0:
			porteur._dit_verrou = 1.2
			Sons.jouer("refus", 0.5)

func _agir(delta: float) -> void:
	_repit = maxf(_repit - delta, 0.0)
	if arme.echauffe > 0.0:
		_refroidir(delta)
	if coupee > 0.0:
		coupee -= delta
		cible = null
		_coups = 0
		rotation.x = move_toward(rotation.x, -0.3, delta * 1.5)
		if randf() < delta * 7.0:
			porteur.partie.effets.etincelles(global_position + Vector3.UP * 2.0, Color("9d78f2") if arme.a_energie() else Color("ffe795"), 1, 26.0, 0.25, 1.4)
		if porteur.tir_manuel and porteur.gachette and porteur.armes_en_main == arme.nom and porteur._dit_verrou <= 0.0:
			porteur._dit_verrou = 1.2
			Sons.jouer("refus", 0.5)
		return
	if porteur.ionise > 0.0:
		delta *= 0.4 # sonnée par une arme ionique
	if organe and organe.pv <= 0.0: # canon baissé, tourelle morte
		rotation.x = move_toward(rotation.x, -0.45, delta)
		cible = null
		_coups = 0
		return
	delta *= porteur.armature.courant() * (organe.rendement() if organe else 1.0)
	_recharge -= delta
	_recherche -= delta
	var ici := global_position
	if porteur.pacifique:
		return
	if porteur.furtif and not (porteur.tir_manuel and porteur.gachette): # camouflé : on ne tire pas tout seul
		cible = null
		_coups = 0
		return
	if arme.antimissile and not (porteur.tir_manuel and porteur.gachette and porteur.armes_en_main in ["", arme.nom]) and _intercepter(delta, ici):
		return
	if porteur.tir_manuel and (porteur.armes_en_main == "" or porteur.armes_en_main == arme.nom):
		_a_la_main(delta, ici)
		return
	if porteur.conduit and porteur.tir_manuel and arme.agilite > 0.0: # au volant, un missile ne part que si on le décide
		cible = null
		_coups = 0
		return
	if _recherche <= 0.0:
		_recherche = 0.35
		_choisir(ici)
	if cible == null or not is_instance_valid(cible) or not cible.vivant or cible is Vaisseau and cible.invisible_pour(ici):
		cible = null
		_coups = 0
		return
	var dist := ici.distance_to(cible.position)
	var vise: Vector3 = cible.position
	if arme.type == DonneesArme.Type.PROJECTILE:
		vise = Balistique.solution(arme, ici, vise, _course(delta), porteur.vitesse())
	var voulu := _pointer(vise - ici, deg_to_rad(arme.vitesse_rotation) * delta * (0.6 if tient > 0.0 else 1.0))
	if arme.type == DonneesArme.Type.FAISCEAU:
		_faisceau(delta, ici, tient > 0.0 or dist - cible.demi_long * 0.6 < portee() and absf(angle_difference(angle, voulu)) < 0.3, portee(), porteur.bonus_degats * porteur.bonus_hauteur(cible))
		return
	if dist - cible.demi_long * 0.6 > portee():
		return
	if arme.verrouillage > 0.0 and not _verrouiller(delta, ici):
		return
	if _coups > 0:
		_entre_coups -= delta
		if _entre_coups <= 0.0:
			_tirer(ici, vise)
	elif _recharge <= 0.0 and not bloquee and porteur.a_munitions(arme) and absf(angle_difference(angle, voulu)) < 0.14:
		_recharge = arme.cadence * randf_range(0.92, 1.08)
		_coups = arme.rafale
		_tirer(ici, vise)

## La course de la cible, telle que le canonnier la voit : il met un moment à suivre un virage. Zigzaguer, ça sert.
var _vu: Node3D
var _vit_vue := Vector3.ZERO
func _course(delta: float) -> Vector3:
	var v: Vector3 = cible.vitesse() if cible is Vaisseau else cible.vel
	_vit_vue = v if not is_same(_vu, cible) else _vit_vue.lerp(v, 1.0 - exp(-delta / Balistique.reglages().retard))
	_vu = cible
	return _vit_vue

## Tir automatique d'un missile : il lui faut le temps d'accrocher sa cible, et de la voir.
func _verrouiller(delta: float, ici: Vector3) -> bool:
	if not is_same(cible, _suivi):
		_suivi = cible
		_verrou = 0.0
		_voit = false
	if _recherche > 0.3: # vient de se renouveler : on regarde s'il y a un rocher entre eux
		_voit = porteur.partie.voit(ici, cible.position)
	var k := Autodirecteur.accroche(arme, ici, cible) if _voit else 0.0
	_verrou = clampf(_verrou + (delta / arme.verrouillage * k if k > 0.0 else -delta), 0.0, 1.0)
	if cible is Vaisseau and k > 0.0 and arme.guidage in [DonneesArme.Guidage.RADAR, DonneesArme.Guidage.LOURD]:
		cible.eclairer()
	return _verrou >= 1.0

## Laser de défense : il vise d'abord les missiles qui arrivent.
func _intercepter(delta: float, ici: Vector3) -> bool:
	var tirs := porteur.partie.projectiles
	if tirs.tirs.is_empty():
		return false
	var t := tirs.missile_a_abattre(ici, porteur.camp, portee() * 1.2)
	if t == null:
		return false
	_pointer(t.pos - ici, deg_to_rad(arme.vitesse_rotation) * 2.0 * delta)
	if _recharge <= 0.0:
		_recharge = arme.cadence
		porteur.partie.effets.rayon(ici + direction() * arme.bouche, t.pos, arme.couleur, arme.epaisseur, 0.12)
		Reseau.faisceau_parti(0, ici, t.pos, arme.couleur, arme.epaisseur, 0.12, arme.son)
		Sons.jouer_ici(arme.son, ici, 0.4)
		if randf() < Leurres.reglages().precision_laser:
			tirs.blesser_missile(t, arme.degats)
	return true

func _choisir(ici: Vector3) -> void:
	var limite := portee()
	# la cible désignée par le joueur passe en premier
	var ordre := porteur.cible
	if porteur.ordre == Vaisseau.Ordre.ATTAQUER and is_instance_valid(ordre) and ordre.vivant and not ordre.invisible_pour(ici):
		if ici.distance_to(ordre.position) - ordre.demi_long * 0.6 < limite:
			cible = ordre
			return
	cible = porteur.partie.plus_proche(ici, 1 - porteur.camp, limite, porteur)
	if porteur.camp == Vaisseau.ENNEMI and not porteur.epargne and (cible == null or randf() < 0.3): # les drones attirent une partie des tirs
		for d in porteur.partie.drones_en_vol():
			if d.position.distance_to(ici) < limite * 0.75:
				cible = d
				break

func _tirer(ici: Vector3, vise: Vector3) -> void:
	if not porteur.prendre_munition(arme):
		_coups = 0
		return
	_coups -= 1
	_entre_coups = 0.1
	_chauffer()
	var puissance := porteur.bonus_degats * porteur.bonus_hauteur(cible)
	var partie := porteur.partie
	var dir := (vise - ici).normalized()
	var bouche := _bouche(ici, dir) + Vector3.UP * 2.0
	vise = ici + _trembler(dir) * ici.distance_to(vise)
	match arme.type:
		DonneesArme.Type.ARC:
			_eclair(bouche, cible, puissance)
		DonneesArme.Type.RAYON:
			var touche: Vector3 = cible.position + Vector3(randf() - 0.5, 0, randf() - 0.5) * cible.demi_large + Vector3.UP * cible.demi_haut * 0.4
			partie.effets.rayon(bouche, touche, arme.couleur, arme.epaisseur, 0.14)
			Reseau.faisceau_parti(0, bouche, touche, arme.couleur, arme.epaisseur, 0.14, arme.son)
			cible.encaisser(arme.degats * puissance, arme, touche, dir)
		_:
			partie.projectiles.tirer(arme, bouche, (vise + Vector3.UP * 2.0 - bouche).normalized(), porteur.camp, puissance, cible, porteur.vitesse(), 1.0, porteur)
			porteur.reculer_du_tir(arme, dir)
	partie.effets.etincelles(bouche, arme.couleur, 2, 26.0, 0.14, arme.epaisseur * 1.3)
	if arme.degats >= 25.0:
		partie.effets.eclair(bouche, arme.couleur, 2.2, 70.0, 0.1)
	Sons.jouer_ici(arme.son, ici, 0.5)

## Sans optique ni pilote, les tirs se dispersent.
func _trembler(dir: Vector3) -> Vector3:
	var flou := 1.0 - minf(porteur.armature.rendement("2_optique"), porteur.armature.rendement("1_poste"))
	return (dir + Effets._hasard() * 0.05 * flou).normalized() if flou > 0.0 else dir

## Tourne vers d (repère du monde), dans le repère de la coque : elle peut être cabrée ou penchée. Renvoie l'angle voulu.
func _pointer(d: Vector3, pas: float) -> float:
	var l: Vector3 = (get_parent() as Node3D).global_basis.orthonormalized().inverse() * d
	var voulu := atan2(-l.x, -l.z)
	angle = rotate_toward(angle, voulu, pas)
	rotation.y = angle
	rotation.x = rotate_toward(rotation.x, clampf(atan2(l.y, Vector2(l.x, l.z).length()), -1.2, 1.4), maxf(pas, 0.02))
	return voulu

## Direction du canon en ce moment.
func direction() -> Vector3:
	return -global_basis.z.normalized()

## Bout du canon qui tire : ceux d'une tourelle triple tirent l'un après l'autre.
func _bouche(ici: Vector3, dir: Vector3) -> Vector3:
	var cote := (_coups - (arme.rafale - 1) * 0.5) * arme.ecart_canons
	return ici + dir * arme.bouche + Vector3(-dir.z, 0, dir.x).normalized() * cote

## Tir commandé par le joueur : la tourelle suit le viseur et tire tant que la gâchette est enfoncée.
func _a_la_main(delta: float, ici: Vector3) -> void:
	var p := CameraTactique.pilotage()
	var vise := porteur.point_tir
	if is_instance_valid(porteur.cible_tir) and porteur.cible_tir.vivant: # il faut tirer devant une cible qui bouge
		vise = porteur.cible_tir.position
		if arme.vitesse_projectile > 0.0 and not arme.type in [DonneesArme.Type.RAYON, DonneesArme.Type.ARC]:
			vise = Balistique.solution(arme, ici, vise, porteur.cible_tir.vitesse(), porteur.vitesse())
			if arme.type == DonneesArme.Type.PROJECTILE: # le viseur est à côté du repère : l'obus passera à côté d'autant
				vise += porteur.ecart_tir
	var d := vise - ici
	var voulu := _pointer(d, deg_to_rad(maxf(arme.vitesse_rotation, 25.0)) * p.vitesse_tourelles * delta * (0.5 if tient > 0.0 else 1.0))
	if arme.type == DonneesArme.Type.FAISCEAU:
		_faisceau(delta, ici, porteur.gachette and (part_charge + tient > 0.0 or absf(angle_difference(angle, voulu)) < deg_to_rad(p.tolerance_tir)), portee_manuelle(), porteur.bonus_degats * 1.25 * (Vaisseau.BONUS_SURPRISE if porteur.surprise > 0.0 else 1.0))
		return
	if _coups > 0:
		_entre_coups -= delta
		if _entre_coups <= 0.0:
			_tirer_libre(ici, d.normalized())
	elif porteur.gachette and not porteur.a_munitions(arme):
		if porteur.armes_en_main == arme.nom and porteur._dit_verrou <= 0.0:
			porteur._dit_verrou = 1.2
			Sons.jouer("refus", 0.5)
	elif porteur.gachette and arme.verrouillage > 0.0 and porteur.cible_verrouillee(arme) == null:
		if porteur.armes_en_main == arme.nom and porteur._dit_verrou <= 0.0: # pas de cible accrochée : le missile reste au rail
			porteur._dit_verrou = 1.2
			Sons.jouer("refus", 0.5)
	elif porteur.gachette and _recharge <= 0.0 and not bloquee and absf(angle_difference(angle, voulu)) < deg_to_rad(p.tolerance_tir):
		_recharge = arme.cadence
		_coups = arme.rafale
		_tirer_libre(ici, d.normalized())

func _tirer_libre(ici: Vector3, dir: Vector3) -> void:
	if not porteur.prendre_munition(arme):
		_coups = 0
		return
	dir = _trembler(dir)
	porteur.se_devoiler()
	_coups -= 1
	_entre_coups = 0.1
	_chauffer()
	var partie := porteur.partie
	var bouche := _bouche(ici, dir) + Vector3.UP
	var puissance := porteur.bonus_degats * 1.25 * (Vaisseau.BONUS_SURPRISE if porteur.surprise > 0.0 else 1.0) # viser soi-même fait un peu plus mal
	if arme.type == DonneesArme.Type.RAYON:
		_rayon_libre(bouche, dir, puissance)
	elif arme.type == DonneesArme.Type.ARC:
		var v := partie.plus_proche(bouche + dir * portee_manuelle() * 0.55, 1 - porteur.camp, portee_manuelle() * 0.6, porteur)
		if v:
			_eclair(bouche, v, puissance)
		else:
			partie.effets.arc(bouche, bouche + dir * portee_manuelle() * 0.6, arme.couleur, arme.epaisseur)
			Reseau.faisceau_parti(1, bouche, bouche + dir * portee_manuelle() * 0.6, arme.couleur, arme.epaisseur, 0.1, arme.son)
	else:
		partie.projectiles.tirer(arme, bouche, dir, porteur.camp, puissance, _cible_a_la_main(), porteur.vitesse(), CameraTactique.pilotage().portee_manuelle, porteur)
	partie.effets.etincelles(bouche, arme.couleur, 2, 26.0, 0.14, arme.epaisseur * 1.3)
	Sons.jouer_ici(arme.son, ici, 0.5)

## Gros laser : tant que « veut », il se charge, puis tient son rayon. Il balaie là où regarde le canon.
func _faisceau(delta: float, ici: Vector3, veut: bool, jusque: float, puissance: float) -> void:
	if not veut:
		_couper(delta)
		return
	var bouche := ici + direction() * arme.bouche * arme.taille
	if tient > 0.0:
		_bruler(delta, bouche, jusque, puissance)
		tient -= delta
		if tient <= 0.0:
			tient = 0.0
			_recharge = arme.cadence
	elif _recharge <= 0.0:
		part_charge = minf(part_charge + delta / maxf(arme.charge, 0.05), 1.0)
		porteur.partie.effets.charger_rayon(bouche, arme.couleur, arme.epaisseur, part_charge)
		Reseau.rayon_tenu(3, _cle(), bouche, bouche + direction(), arme.couleur, arme.epaisseur, part_charge)
		if not porteur.tir_manuel and is_instance_valid(cible) and cible is Vaisseau:
			cible.rayon_sur_nous = 0.3 # on voit l'arme s'allumer : on a le temps de s'écarter
		if part_charge >= 1.0:
			part_charge = 0.0
			tient = arme.duree
			_a_bruler = 0.0
			if porteur.tir_manuel:
				porteur.se_devoiler()
			Sons.jouer_ici(arme.son, ici, 0.7)
			porteur.partie.effets.eclair(bouche, arme.couleur, 4.0, 60.0 + arme.epaisseur * 12.0, 0.3)

## Gâchette lâchée : la charge retombe, et un rayon déjà parti refroidit selon ce qu'il a brûlé.
func _couper(delta: float) -> void:
	part_charge = maxf(part_charge - delta * 1.5 / maxf(arme.charge, 0.05), 0.0)
	if tient > 0.0:
		_recharge = arme.cadence * maxf(1.0 - tient / arme.duree, 0.3)
		tient = 0.0

func _cle() -> String:
	return str(get_instance_id())

## De 0 (vient de tirer) à 1 (prête à charger).
func refroidie() -> float:
	return 1.0 - clampf(_recharge / maxf(arme.cadence, 0.01), 0.0, 1.0)

func _bruler(delta: float, bouche: Vector3, jusque: float, puissance: float) -> void:
	var partie := porteur.partie
	var dir := _trembler(direction())
	var rocher := partie.terrain.viser_rocher(bouche, dir, jusque)
	if not rocher.is_empty(): # un astéroïde l'arrête
		jusque = bouche.distance_to(rocher.point)
	_a_bruler += delta
	var coup := _a_bruler >= 0.1
	var d := arme.degats * puissance * _a_bruler
	if coup:
		_a_bruler = 0.0
	var reste := arme.perce
	for x in partie.sur_le_rayon(bouche, dir, jusque, 1 - porteur.camp, arme.epaisseur):
		var v: Vaisseau = x[1]
		var ou: Vector3 = bouche + dir * x[0]
		var protege := v.bouclier > 0.0
		if coup:
			v.encaisser(d, arme, ou, dir)
		if protege or reste <= 0: # un bouclier levé l'arrête net
			jusque = x[0]
			break
		reste -= 1
	if coup and is_instance_valid(cible) and cible is Drone: # un drone n'est dans aucune flotte
		var t := (cible.position - bouche).dot(dir)
		if t > 0.0 and t < jusque and (bouche + dir * t).distance_to(cible.position) < 6.0 + arme.epaisseur:
			cible.encaisser(d, arme, cible.position, dir)
	var force := minf(minf((arme.duree - tient) / 0.12 + 0.25, (tient + 0.05) / 0.25), 1.0)
	var fin := bouche + dir * jusque
	partie.effets.tenir_rayon(_cle(), bouche, fin, arme.couleur, arme.epaisseur, force)
	Reseau.rayon_tenu(2, _cle(), bouche, fin, arme.couleur, arme.epaisseur, force)
	if porteur.conduit and partie.camera:
		partie.camera.secouer(arme.epaisseur * 0.06, porteur.position)

func _cible_a_la_main() -> Node3D:
	if arme.verrouillage > 0.0:
		return porteur.cible_verrouillee(arme)
	return porteur.cible_tir if is_instance_valid(porteur.cible_tir) else null

## Rayon tiré à la main. Avec de la perforation, il traverse plusieurs vaisseaux.
func _rayon_libre(bouche: Vector3, dir: Vector3, puissance: float) -> void:
	var partie := porteur.partie
	var depart := bouche
	var reste := portee_manuelle()
	var fin := bouche + dir * reste
	for k in arme.perce + 1:
		var v := partie.premier_sur_ligne(depart, dir, reste, 1 - porteur.camp)
		if v == null:
			break
		var d := (v.position - bouche).dot(dir)
		if k == arme.perce:
			fin = v.position
		partie.projectiles.annoncer(v.encaisser(arme.degats * puissance, arme, bouche + dir * d, dir), v, v.position)
		if arme.zone > 0.0:
			partie.projectiles._boum(v.position, arme)
		depart = bouche + dir * (d + 1.0)
		reste = portee_manuelle() - d - 1.0
	partie.effets.rayon(bouche, fin, arme.couleur, arme.epaisseur, 0.14 if arme.perce == 0 else 0.35)
	Reseau.faisceau_parti(0, bouche, fin, arme.couleur, arme.epaisseur, 0.14 if arme.perce == 0 else 0.35, arme.son)

## Éclair en chaîne : il saute sur les vaisseaux proches de la première cible.
func _eclair(bouche: Vector3, v: Node3D, puissance: float) -> void:
	var partie := porteur.partie
	var touches: Array[Node3D] = []
	var p := bouche
	for k in arme.perce + 1:
		partie.effets.arc(p, v.position, arme.couleur, arme.epaisseur)
		Reseau.faisceau_parti(1, p, v.position, arme.couleur, arme.epaisseur, 0.1, arme.son if k == 0 else "")
		var ici_eclair := p
		p = v.position
		touches.append(v)
		v.encaisser(arme.degats * puissance * pow(0.75, k), arme, v.position + Effets._hasard() * v.demi_large * 0.6, (v.position - ici_eclair).normalized())
		var suivant: Vaisseau = null
		var dmin := 170.0
		for a: Vaisseau in partie.flottes[1 - porteur.camp]:
			if not a in touches and a.position.distance_to(p) < dmin:
				dmin = a.position.distance_to(p)
				suivant = a
		if suivant == null:
			break
		v = suivant
