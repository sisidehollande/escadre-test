## Une machine au sol : roule, suit le relief, consomme de l'énergie, encaisse la météo.
class_name Machine
extends Node3D

signal perdue(m: Machine)

const RAYON_ROUE := 6.3

var chargeurs: Chargeurs    ## munitions ; null = sans limite (missions du menu)
var proie: Variant = null  ## ennemi montré avec la roue d'ordres : ses armes le préfèrent aux autres
var convoi: Convoi
var fiche: DonneesMachine
var vivant := true
var volant := false        ## vrai pour un vaisseau au-dessus du sol

var coque := 100.0
var energie := 100.0
var recharge := 0.0
var exposition := 0.5
var pente := 0.0            ## > 0 : ça monte
var protege := 0.0          ## secondes sans nouveaux dégâts de rocher
var bloquee := 0.0          ## secondes restantes dans une crevasse
var atelier := 0.0          ## secondes d'atelier restantes
var a_portee_radio := true
var arrivee := false

var cap := 0.0
var allure := 0.0
var demi_long := 28.0
var demi_large := 13.0
var route := PackedVector3Array()
var modele: LecteurVox.Modele

# conduite directe par le joueur (touche V)
var conduit := false
var jumeau: JumeauSol        ## elle appartient à un autre joueur : ici, on montre son double (voir sol_partage.gd)
var radar: RadarSol            ## radar du vaisseau, sonar des autres (voir radar_sol.gd)
var manette := Vector2.ZERO  ## x = côté, y = avant
var visee := 0.0             ## direction regardée, dans le monde
var visee_haut := 0.0
var veut_sauter := false
var veut_agir := false       ## clic gauche maintenu
## Ce que fait le clic gauche. La molette passe de l'un à l'autre.
enum Outil { FOREUSE, ARME, CAPACITE, DRONES }
var outil := Outil.CAPACITE
var arme_sol: ArmeSol             ## l'arme choisie
var arsenal: Array[ArmeSol] = []  ## toutes les armes montées

## Drones transportés. Seuls certains vaisseaux en ont (voir porteur.gd).
var escadrille: Escadrille

var _corps: Node3D
var _coque: MeshInstance3D
var _matiere: ShaderMaterial
var _roues: Array[Dictionary] = []
var _phares: Array[SpotLight3D] = []
var _angle_roue := 0.0
var _eclat := 0.0
var _trace := 0.0
var _normale := Vector3.UP
var _gel := false
var _virage := 0.0

func installer(c: Convoi, f: DonneesMachine, pos: Vector3, angle: float) -> void:
	convoi = c
	fiche = f
	coque = f.coque
	energie = f.energie
	cap = angle
	modele = LecteurVox.charger(f.modele)
	demi_long = modele.taille.z * 0.5
	demi_large = modele.taille.x * 0.5
	_matiere = ShaderMaterial.new()
	_matiere.shader = preload("res://shaders/voxel.gdshader")
	_corps = Node3D.new()
	add_child(_corps)
	_coque = MeshInstance3D.new()
	_coque.mesh = modele.maillage
	_coque.material_override = _matiere
	_corps.add_child(_coque)
	# le châssis est relevé pour que le bas des roues touche le sol
	var garde := RAYON_ROUE - (modele.roues[0].y if modele.roues.size() > 0 else -modele.taille.y * 0.42)
	_coque.position.y = garde
	var roue := LecteurVox.charger("res://modeles/roue.vox")
	for r in modele.roues:
		var axe := Node3D.new()
		axe.position = r + Vector3(0, garde, 0)
		_corps.add_child(axe)
		var mi := MeshInstance3D.new()
		mi.mesh = roue.maillage
		mi.material_override = _matiere
		mi.position.y = -roue.taille.y * 0.08
		axe.add_child(mi)
		_roues.append({"n": axe, "y": axe.position.y})
	if modele.phares.size() > 0:
		var l := SpotLight3D.new()
		l.position = Vector3(0, modele.phares[0].y + garde + 4.0, modele.phares[0].z - 2.0)
		l.rotation_degrees.x = -15.0
		l.spot_range = 330.0
		l.spot_angle = 30.0
		l.spot_attenuation = 0.8
		l.light_color = Color("ffe0a0")
		l.light_energy = 40.0
		_corps.add_child(l)
		_phares.append(l)
	position = Vector3(pos.x, c.relief.hauteur(pos.x, pos.z), pos.z)
	rotation.y = cap

## Place de la caméra quand on conduit : recul, hauteur, décalage à droite.
func vue() -> Vector3:
	return Vector3(118.0, 44.0, 0.0)

func vitesse_max() -> float:
	return fiche.vitesse

## Vitesse réelle au sol, pour les effets de défilement.
func vitesse_reelle() -> Vector3:
	return avant() * allure

func avant() -> Vector3:
	return Vector3(-sin(cap), 0, -cos(cap))

# ------------------------------------------------------------------ outils et arme
func outils() -> Array[int]:
	var l: Array[int] = []
	if self is Mecha:
		l.append(Outil.FOREUSE)
	if arme_sol:
		l.append(Outil.ARME)
	if fiche.capacite != DonneesMachine.Capacite.AUCUNE:
		l.append(Outil.CAPACITE)
	return l

func choisir_outil(o: int) -> void:
	if o in outils() and o != outil:
		outil = o as Outil
		Sons.jouer("clic", 0.7)

## Ce que donnent les chiffres, dans l'ordre : les armes, puis la foreuse et la capacité. Chaque poste : [outil, arme].
func postes() -> Array:
	var l := []
	for a in arsenal:
		l.append([Outil.ARME, a])
	for o in outils():
		if o != Outil.ARME:
			l.append([o, null])
	return l

func poste_actuel() -> int:
	var l := postes()
	for i in l.size():
		if l[i][0] == outil and (l[i][1] == null or l[i][1] == arme_sol):
			return i
	return 0

func choisir_poste(i: int) -> void:
	var l := postes()
	if i < 0 or i >= l.size():
		return
	if i != poste_actuel():
		Sons.jouer("clic", 0.7)
	outil = l[i][0]
	if l[i][1]:
		_prendre(l[i][1])

func _prendre(a: ArmeSol) -> void:
	if arme_sol and is_instance_valid(arme_sol):
		arme_sol.visible = _toutes_visibles()
	arme_sol = a
	a.visible = true

## Une moto montre l'arme choisie. Un mécha les porte toutes, sur ses épaules et à son bras.
func _toutes_visibles() -> bool:
	return false

func outil_suivant(sens: int) -> void:
	var n := postes().size()
	if n > 1:
		choisir_poste(posmod(poste_actuel() + sens, n))

## L'arme choisie vise et tire, les autres se rechargent.
func _faire_feu(delta: float) -> void:
	for a in arsenal:
		if a == arme_sol:
			a.actualiser(delta)
		else:
			a.refroidir(delta)
			if a.visible:
				a.suivre_viseur(delta)

## Monte une arme sur la machine. « parent » est la pièce qui la porte, « demi » sa demi-taille.
func armer(a: DonneesArme, parent: Node3D, centre: Vector3, demi: Vector3) -> void:
	arsenal = arsenal.filter(func(x: Variant) -> bool: return is_instance_valid(x) and not x.is_queued_for_deletion())
	var n := ArmeSol.new()
	parent.add_child(n)
	n.position = centre + _montage() * demi
	n.installer(a, self, _matiere)
	n.visible = _toutes_visibles()
	arsenal.append(n)
	if not arme_sol in arsenal:
		arme_sol = null
		_prendre(n)
	outil = Outil.ARME

func _montage() -> Vector3:
	return fiche.montage

## Pièce qui porte l'arme : [nœud, centre, demi-taille]. Redéfini par les méchas.
func point_armement() -> Array:
	return [_corps, Vector3(0, _coque.position.y + modele.taille.y * 0.08, 0), modele.taille * 0.5]

# ------------------------------------------------------------------ ordres
func aller(chemin: PackedVector3Array) -> void:
	route = chemin

func arreter() -> void:
	route.clear()

func destination() -> Vector3:
	return route[-1] if route.size() > 0 else position

func capacite_prete() -> bool:
	return vivant and fiche.capacite != DonneesMachine.Capacite.AUCUNE and recharge <= 0.0 and bloquee <= 0.0

func utiliser_capacite() -> bool:
	if not capacite_prete():
		return false
	match fiche.capacite:
		DonneesMachine.Capacite.SONAR:
			convoi.effets.onde(position + Vector3.UP * 8.0, fiche.rayon_capacite, fiche.couleur)
			var n := 0
			n += convoi.sonder(position, fiche.rayon_capacite)
			for c in convoi.relief.crevasses:
				if c.pos.distance_to(position) < fiche.rayon_capacite and not c.vue:
					convoi.relief.reveler(c)
					n += 1
			convoi.recalculer_routes()
			convoi.parler(self, "sonar_trouve" if n > 0 else "sonar_vide", {"n": n})
			Sons.jouer("sonar")
		DonneesMachine.Capacite.TRANSFERT:
			var fait := false
			for m in convoi.machines:
				if m != self and not m.volant and m.position.distance_to(position) < fiche.rayon_capacite and m.energie < m.fiche.energie * 0.95:
					var q := minf(minf(m.fiche.energie * 0.4, m.fiche.energie - m.energie), energie - 10.0)
					if q > 1.0:
						m.energie += q
						energie -= q
						fait = true
						convoi.effets.rayon(position + Vector3.UP * 20.0, m.position + Vector3.UP * 16.0, Jeu.VERT, 2.0, 0.6)
			if not fait:
				return false
			convoi.parler(self, "transfert")
			Sons.jouer("bouclier")
		DonneesMachine.Capacite.ATELIER:
			atelier = 7.0
			convoi.parler(self, "atelier")
			Sons.jouer("achat")
	recharge = fiche.recharge_capacite
	return true

func blesser(d: float, ou: Vector3) -> void:
	if not vivant or arrivee:
		return
	if jumeau:
		Reseau.sol.blesser_voisin(jumeau.peer, jumeau.n, SolPartage.Quoi.MACHINE, d, ou)
		return
	coque -= d
	_eclat = minf(_eclat + d * 0.03, 0.8)
	convoi.effets.etincelles(ou, Color("f5ad38"), int(clampf(d * 0.4, 1, 14)), 50.0, 0.5, 2.0)
	if coque <= 0.0:
		_mourir()

## Une explosion la pousse. Redéfini par ce qui glisse, vole ou marche.
func bousculer(dv: Vector3) -> void:
	allure += dv.dot(avant()) * 0.5

func _mourir() -> void:
	vivant = false
	route.clear()
	convoi.effets.explosion(position + Vector3.UP * 12.0, demi_long, modele.couleurs)
	_matiere.set_shader_parameter("degats", 1.0)
	_matiere.set_shader_parameter("lueur", 0.0)
	for p in _phares:
		p.visible = false
	perdue.emit(self)

# ------------------------------------------------------------------ à plusieurs
## Ce que les autres joueurs doivent savoir pour montrer cette machine.
func etat_partage() -> Jumeau.Etat:
	var e := Jumeau.Etat.new()
	e.pos = position
	e.vel = vitesse_reelle()
	e.cap = cap
	e.coque = coque / fiche.coque
	e.tir = Vector3(-sin(cap), 0, -cos(cap))
	if conduit:
		e.drapeaux |= Jumeau.Drapeau.CONDUIT
		e.tir = Vector3(-sin(visee) * cos(visee_haut), sin(visee_haut), -cos(visee) * cos(visee_haut))
	elif arme_sol and is_instance_valid(arme_sol) and is_instance_valid(arme_sol.cible):
		e.tir = -arme_sol.global_basis.orthonormalized().z
	return e

## Le double suit ce que son propriétaire envoie. Renvoie l'état à montrer, ou null.
func _lire_jumeau() -> Jumeau.Etat:
	var e := jumeau.maintenant()
	visible = e != null and vivant
	if e == null:
		return null
	position = e.pos
	cap = e.cap
	allure = _plat(e.vel).length()
	coque = maxf(e.coque, 0.004) * fiche.coque
	return e

func _orienter_armes(dir: Vector3, delta: float) -> void:
	if dir.length() < 0.5:
		return
	var b := Basis.looking_at(dir.normalized(), Vector3.UP if absf(dir.normalized().y) < 0.98 else Vector3.RIGHT)
	for a in arsenal:
		a.global_basis = a.global_basis.orthonormalized().slerp(b, 1.0 - exp(-14.0 * delta)).orthonormalized()

func _suivre_de_loin(delta: float) -> void:
	if _lire_jumeau():
		_suivre_sol(delta)

# ------------------------------------------------------------------ à chaque image
func _process(delta: float) -> void:
	if not vivant:
		return
	delta = minf(delta, 0.05)
	if jumeau:
		_suivre_de_loin(delta)
		return
	recharge = maxf(recharge - delta, 0.0)
	protege = maxf(protege - delta, 0.0)
	exposition = lerpf(exposition, convoi.relief.exposition(position), 1.0 - exp(-2.0 * delta))
	_rouler(delta)
	_consommer(delta)
	_suivre_sol(delta)
	_reparer_autour(delta)
	_faire_feu(delta)

## Capacité atelier : soigne tout ce qui est proche, tant que la machine ne bouge pas.
func _reparer_autour(delta: float) -> void:
	if atelier > 0.0:
		atelier -= delta
		if absf(allure) > 3.0:
			atelier = 0.0 # l'atelier ne marche qu'à l'arrêt
		for m in convoi.machines:
			if m.vivant and m.position.distance_to(position) < fiche.rayon_capacite:
				m.coque = minf(m.coque + m.fiche.coque * 0.05 * delta, m.fiche.coque)
				if randf() < delta * 5.0:
					convoi.effets.etincelles(m.position + Vector3(randf_range(-9, 9), randf_range(12, 24), randf_range(-14, 14)), Color("ffe795"), 3, 30.0, 0.3, 1.4)

func _rouler(delta: float) -> void:
	var vmax := vitesse_max()
	vmax *= clampf(1.0 - pente * 1.7, 0.4, 1.25)
	vmax *= 1.0 - 0.35 * convoi.blizzard * exposition
	if energie <= 0.0:
		vmax *= 0.22
	if bloquee > 0.0:
		bloquee -= delta
		vmax = 0.0
		allure = move_toward(allure, 0.0, 80.0 * delta)
		if bloquee <= 0.0:
			convoi.parler(self, "treuil_fini")
	while route.size() > 1 and _plat(route[0] - position).length() < 30.0:
		route.remove_at(0)
	var vise := cap
	var veut := 0.0
	if route.size() > 0:
		var d := _plat(route[0] - position)
		var reste := d.length()
		if route.size() == 1 and reste < 9.0:
			route.clear()
		else:
			vise = atan2(-d.x, -d.z)
			veut = vmax if route.size() > 1 else minf(vmax, reste * 0.8 + 3.0)
	if conduit:
		vise = visee
		veut = vmax * maxf(manette.y, 0.0) if manette.y >= 0.0 else -vmax * 0.45
		if manette.y == 0.0:
			vise = cap
	# on garde ses distances avec la machine de devant
	for m in convoi.machines:
		if m == self or m.volant or conduit:
			continue
		var d := _plat(m.position - position)
		var devant := d.dot(avant())
		if devant > 0.0 and devant < demi_long + m.demi_long + 26.0 and absf(d.cross(avant()).y) < demi_large + m.demi_large:
			veut = minf(veut, maxf((devant - demi_long - m.demi_long - 9.0) * 1.2, 0.0) if m.vivant else veut * 0.6)
			if not m.vivant or (absf(m.allure) < 2.0 and m.route.is_empty()): # à l'arrêt : on le contourne
				vise += (0.75 if d.cross(avant()).y > 0.0 else -0.75)
				veut = maxf(veut, vmax * 0.4) if devant > demi_long + m.demi_long - 6.0 else veut
	var ecart := angle_difference(cap, vise)
	var v := deg_to_rad(fiche.virage) * clampf(absf(allure) / 14.0, 0.25 if veut > 0.0 else 0.0, 1.0)
	_virage = move_toward(_virage, clampf(ecart * 2.2, -v, v), 2.5 * delta)
	cap = wrapf(cap + _virage * delta, -PI, PI)
	veut *= clampf(cos(ecart), 0.25, 1.0)
	if conduit and absf(ecart) > 0.3 and manette.y != 0.0: # au volant, on tourne plus court
		cap = rotate_toward(cap, vise, deg_to_rad(fiche.virage) * 0.5 * delta)
	allure = move_toward(allure, veut, fiche.acceleration * (1.0 if veut > allure else 2.4) * delta)
	var suivant := position + avant() * allure * delta
	# on glisse le long des parois au lieu d'y entrer
	if convoi.relief.hauteur(suivant.x + avant().x * 10.0, suivant.z + avant().z * 10.0) - position.y > 13.0:
		allure = minf(allure, 6.0)
	# au volant : les pentes trop raides et les lacs mortels arrêtent la machine
	if conduit and not _passe(suivant + avant() * signf(allure) * demi_long * 0.6):
		allure = move_toward(allure, 0.0, 200.0 * delta)
		suivant = position
	position.x = suivant.x
	position.z = suivant.z
	for m in convoi.toutes():
		if m != self and not m.volant:
			var d := _plat(position - m.position)
			var mini_d := (demi_large + m.demi_large) * 1.05
			if d.length() < mini_d and d.length() > 0.1:
				position += d.normalized() * (mini_d - d.length()) * minf(4.0 * delta, 1.0)

## La machine peut-elle rouler jusqu'à ce point ?
func _passe(p: Vector3) -> bool:
	return convoi.relief.accessible(position, p)

static func _plat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)

func _consommer(delta: float) -> void:
	if arrivee:
		return
	var froid := fiche.conso_chauffage * (1.0 + 2.6 * convoi.blizzard * exposition)
	var moteur := fiche.conso_moteur * absf(allure) / fiche.vitesse * clampf(1.0 + pente * 5.0, 0.35, 3.0)
	energie = maxf(energie - (froid + moteur) * delta, 0.0)
	if energie <= 0.0:
		blesser(0.55 * delta, position + Vector3.UP * 14.0)
		if not _gel:
			_gel = true
			convoi.parler(self, "energie_vide")
	elif energie > fiche.energie * 0.1:
		_gel = false
	if convoi.blizzard > 0.3 and exposition > 0.55:
		blesser((exposition - 0.55) / 0.45 * convoi.trajet.degats_blizzard * convoi.blizzard * delta, position + Vector3(randf_range(-10, 10), randf_range(8, 22), randf_range(-20, 20)))

func _suivre_sol(delta: float) -> void:
	var rel := convoi.relief
	var av := avant()
	var cote := av.rotated(Vector3.UP, -PI / 2)
	var hav := rel.hauteur(position.x + av.x * demi_long * 0.7, position.z + av.z * demi_long * 0.7)
	var har := rel.hauteur(position.x - av.x * demi_long * 0.7, position.z - av.z * demi_long * 0.7)
	var hd := rel.hauteur(position.x + cote.x * demi_large, position.z + cote.z * demi_large)
	var hg := rel.hauteur(position.x - cote.x * demi_large, position.z - cote.z * demi_large)
	pente = lerpf(pente, (hav - har) / (demi_long * 1.4), 1.0 - exp(-5.0 * delta))
	var y := (hav + har + hd + hg) * 0.25 + 1.6
	position.y = lerpf(position.y, y, 1.0 - exp(-12.0 * delta)) - (0.0 if bloquee <= 0.0 else 9.0 * delta * 6.0)
	var n := (cote * demi_large * 2.0 + Vector3.UP * (hd - hg)).cross(av * demi_long * 1.4 + Vector3.UP * (hav - har)).normalized()
	_normale = _normale.lerp(n, 1.0 - exp(-7.0 * delta)).normalized()
	var z := -(av - _normale * av.dot(_normale)).normalized()
	global_basis = Basis(_normale.cross(z), _normale, z).orthonormalized()
	_angle_roue -= allure * delta / RAYON_ROUE
	var inv := global_transform.affine_inverse()
	for r in _roues: # chaque roue a sa suspension
		var p: Vector3 = _corps.to_global(Vector3(r.n.position.x, r.y, r.n.position.z))
		var sol := inv * Vector3(p.x, rel.hauteur(p.x, p.z) + 1.6, p.z)
		r.n.position.y = lerpf(r.n.position.y, clampf(sol.y + RAYON_ROUE, r.y - 4.0, r.y + 4.0), 1.0 - exp(-14.0 * delta))
		r.n.get_child(0).rotation.x = _angle_roue
	_trace += absf(allure) * delta
	if _trace > 9.0:
		_trace = 0.0
		convoi.traces(position - av * demi_long * 0.8, cap, 12.0)
	if absf(allure) > 8.0 and randf() < delta * 16.0:
		convoi.effets.cube(position - av * demi_long + cote * randf_range(-12, 12) + Vector3.UP * 3.0, Vector3(randf() - 0.5, 0.8, randf() - 0.5) * 12.0 + convoi.vent * 0.25, convoi.trajet.sol_2, 0.7, randf_range(1.2, 2.6))
	_eclat = maxf(_eclat - delta * 3.0, 0.0)
	_matiere.set_shader_parameter("eclat", _eclat)
	_matiere.set_shader_parameter("degats", clampf(1.0 - coque / fiche.coque, 0.0, 1.0) * 0.8)
	_matiere.set_shader_parameter("lueur", 1.5 if energie > 0.0 else 0.35 + 0.3 * sin(convoi.temps * 9.0))
	for p in _phares:
		p.light_energy = 40.0 if energie > 0.0 else 5.0
	if coque < fiche.coque * 0.4 and randf() < delta * 10.0:
		convoi.effets.cube(position + Vector3(randf_range(-8, 8), 20, randf_range(-14, 14)), Vector3(0, 14, 0) + convoi.vent * 0.3, Color("433533"), 1.2, 3.0)
