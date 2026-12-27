## Un drone en vol, dans l'espace ou au-dessus du sol. Son escadrille lui dit où il est et ce qu'il peut faire.
class_name Drone
extends Node3D

enum Etat { A_BORD, EN_VOL, RETOUR, DETRUIT }

const RAYON := 8.0
## Taille à l'écran, comparée au modèle.
const ECHELLE := 0.6

var escadrille: Escadrille
var fiche: DonneesDrone
var etat := Etat.A_BORD
var coque := 30.0
var energie := 1.0            ## batterie, de 0 à 1
var attente := 0.0            ## temps avant la fin de la reconstruction
var vel := Vector3.ZERO
var cible: Node3D             ## ennemi désigné par le joueur
var mine := {}                ## astéroïde ou gisement en cours
var panier := 0.0
var matiere := ""

var vivant: bool:
	get:
		return etat == Etat.EN_VOL or etat == Etat.RETOUR
# lus par les tourelles ennemies, comme pour un vaisseau
var demi_long := 8.0
var demi_large := 8.0
var demi_haut := 4.0
var volant := true

var _arme: DonneesArme
var _tir := 0.0
var _tour := randf() * TAU
var _sens := 1.0
var _eclat := 0.0
var _reflexion := randf() * 0.3
var _proie: Node3D
var _modele: LecteurVox.Modele
var _corps: MeshInstance3D
var _matiere := ShaderMaterial.new()

func installer(e: Escadrille, f: DonneesDrone) -> void:
	escadrille = e
	fiche = f
	coque = f.coque
	_sens = 1.0 if randf() < 0.5 else -1.0
	_modele = LecteurVox.charger(f.modele)
	_matiere.shader = preload("res://shaders/voxel.gdshader")
	_matiere.set_shader_parameter("couleur_reacteur", f.couleur)
	_corps = MeshInstance3D.new()
	_corps.mesh = _modele.maillage
	_corps.material_override = _matiere
	_corps.scale = Vector3.ONE * ECHELLE
	add_child(_corps)
	if f.arme != "":
		_arme = Armurerie.fiche(f.arme)
	visible = false

func vitesse_reelle() -> Vector3:
	return vel

# ------------------------------------------------------------------ sorties et retours
func pret() -> bool:
	return etat == Etat.A_BORD and energie > 0.35

func decoller() -> void:
	if not pret():
		return
	etat = Etat.EN_VOL
	visible = true
	var p := escadrille.porteur
	position = p.position + Vector3(randf_range(-6, 6), -escadrille.rayon(p) * 0.3, randf_range(-6, 6))
	vel = escadrille.vitesse(p) + Vector3(sin(_tour), 0.2, cos(_tour)) * fiche.vitesse * 0.5
	escadrille.effets().etincelles(position, fiche.couleur, 5, 50.0, 0.3, 1.6)

func rentrer() -> void:
	if etat == Etat.EN_VOL:
		etat = Etat.RETOUR
		cible = null
		mine = {}

## Rangé tout de suite, avec son panier.
func ranger() -> void:
	if not vivant:
		return
	_vider_panier()
	etat = Etat.A_BORD
	visible = false
	cible = null
	mine = {}
	_proie = null

func encaisser(d: float, _arme_recue: DonneesArme, ou: Vector3, _dir := Vector3.ZERO, _zone := 0.0) -> void:
	blesser(d, ou)

func blesser(d: float, ou: Vector3) -> void:
	if not vivant:
		return
	coque -= d
	_eclat = 0.8
	escadrille.effets().etincelles(ou, Color("f5ad38"), 3, 50.0)
	if coque <= 0.0:
		etat = Etat.DETRUIT
		visible = false
		attente = fiche.reconstruction
		panier = 0.0
		cible = null
		mine = {}
		escadrille.effets().explosion(position, 11.0, _modele.couleurs, vel * 0.5)
		escadrille.dire("Drone perdu : la baie en reconstruit un (%d s)" % int(fiche.reconstruction), Jeu.ENNEMI)

# ------------------------------------------------------------------ à chaque image
func actualiser(delta: float) -> void:
	match etat:
		Etat.A_BORD:
			position = escadrille.porteur.position
			energie = minf(energie + delta / fiche.recharge, 1.0)
			coque = minf(coque + fiche.coque * delta / fiche.recharge, fiche.coque)
			return
		Etat.DETRUIT:
			position = escadrille.porteur.position
			attente -= delta
			if attente <= 0.0:
				etat = Etat.A_BORD
				coque = fiche.coque
				energie = 1.0
			return
	energie = maxf(energie - delta / fiche.autonomie, 0.0)
	_tir -= delta
	_reflexion -= delta
	_eclat = maxf(_eclat - delta * 4.0, 0.0)
	if energie <= 0.0:
		rentrer()
	if etat == Etat.RETOUR:
		var p := escadrille.porteur
		if _aller(p.position, delta) < escadrille.rayon(p) + 22.0:
			ranger()
			return
	else:
		match fiche.role:
			DonneesDrone.Role.COMBAT: _combattre(delta)
			DonneesDrone.Role.MINAGE: _miner(delta)
			DonneesDrone.Role.SECOURS: _secourir(delta)
	_matiere.set_shader_parameter("eclat", _eclat)
	_matiere.set_shader_parameter("poussee", clampf(vel.length() / fiche.vitesse, 0.3, 1.2))
	_matiere.set_shader_parameter("degats", clampf(1.0 - coque / fiche.coque, 0.0, 1.0) * 0.8)
	if randf() < delta * 16.0:
		escadrille.effets().cube(position - vel.normalized() * 6.0, vel * 0.2, fiche.couleur.darkened(0.2), 0.3, 1.2)

## Vole vers un point et renvoie la distance qui reste. « regard » : ce qu'il regarde, sinon il regarde où il va.
func _aller(but: Vector3, delta: float, regard := Vector3.INF) -> float:
	var d := but - position
	var reste := d.length()
	var entraine := escadrille.vitesse(escadrille.maitre()) # il garde l'allure du vaisseau
	var veut := d.normalized() * minf(fiche.vitesse, reste * 2.4) + entraine * clampf(1.0 - reste / 900.0, 0.3, 1.0)
	for a in escadrille.drones: # ils ne se rentrent pas dedans
		if a != self and a.vivant:
			var e := position - a.position
			if e.length() < 24.0 and e.length() > 0.1:
				veut += e.normalized() * (24.0 - e.length()) * 6.0
	veut += escadrille.ecarter(self) * fiche.vitesse
	vel = vel.move_toward(veut, (fiche.acceleration + entraine.length()) * delta)
	position += vel * delta
	position.y = maxf(position.y, escadrille.altitude_min(position))
	var vers := (regard - position) if regard != Vector3.INF else vel
	if vers.length() > 8.0:
		var base := Basis.looking_at(vers.normalized(), Vector3.UP if absf(vers.normalized().y) < 0.95 else Vector3.FORWARD)
		basis = basis.slerp(base, 1.0 - exp(-9.0 * delta)).orthonormalized()
	return reste

## En attendant du travail, ils volent en formation sur les côtés : jamais entre le vaisseau et la caméra.
func _escorter(delta: float) -> void:
	_tour += delta * 1.3
	var m := escadrille.maitre()
	var k := escadrille.drones.find(self)
	var cote := (1.0 if k % 2 == 0 else -1.0) * (escadrille.rayon(m) + 24.0 + 13.0 * (k / 2))
	var av := Vector3(-sin(m.cap), 0, -cos(m.cap))
	var place := Vector3(-av.z, 0, av.x) * cote + av * (14.0 - 12.0 * (k / 2) + 4.0 * sin(_tour)) + Vector3.UP * (9.0 + 3.0 * sin(_tour * 1.4))
	var p := escadrille.centre(m) + place
	_aller(p, delta, p + av * 400.0 if position.distance_to(p) < 60.0 else Vector3.INF)

# ------------------------------------------------------------------ les trois métiers
func _combattre(delta: float) -> void:
	if cible and (not is_instance_valid(cible) or not cible.vivant):
		cible = null
	if _reflexion <= 0.0:
		_reflexion = 0.4
		_proie = cible if cible else escadrille.ennemi_proche(fiche.rayon_action)
	if _proie == null or not is_instance_valid(_proie) or not _proie.vivant:
		_proie = null
		_escorter(delta)
		return
	var but := escadrille.centre(_proie)
	if but.distance_to(escadrille.maitre().position) > fiche.rayon_action * 1.8: # trop loin : il laisse filer
		cible = null
		_proie = null
		return
	_tour += _sens * delta * 1.5
	var r := fiche.distance + escadrille.rayon(_proie)
	_aller(but + escadrille.vitesse(_proie) * 0.4 + Vector3(sin(_tour) * r, 18.0 + 14.0 * sin(_tour * 0.7), cos(_tour) * r), delta, but)
	if _tir <= 0.0 and position.distance_to(but) < _arme.portee + escadrille.rayon(_proie):
		_tir = _arme.cadence * randf_range(0.9, 1.15)
		escadrille.tirer(self, _proie, _arme)

func _miner(delta: float) -> void:
	if panier >= fiche.panier or panier > 0.0 and mine.is_empty():
		var p := escadrille.porteur
		if _aller(p.position, delta) < escadrille.rayon(p) + 30.0:
			_vider_panier()
		return
	if not mine.is_empty() and not escadrille.mine_valide(mine):
		mine = {}
	if mine.is_empty():
		if _reflexion <= 0.0:
			_reflexion = 1.0
			mine = escadrille.mine_proche(fiche.rayon_action * 0.7)
		_escorter(delta)
		return
	var c := escadrille.point_mine(mine)
	if c.distance_to(escadrille.porteur.position) > fiche.rayon_action * 1.5:
		mine = {}
		return
	_tour += _sens * delta * 0.5
	var r := escadrille.rayon_mine(mine) + 20.0
	var surface := c + (position - c).normalized() * (r - 20.0)
	if _aller(c + Vector3(sin(_tour) * r, 12.0, cos(_tour) * r), delta, c) > 45.0:
		return
	var m := escadrille.matiere(mine)
	if m != matiere and panier > 0.0: # deux minerais ne se mélangent pas
		panier = fiche.panier
		return
	matiere = m
	panier += escadrille.extraire(mine, fiche.valeur * delta)
	escadrille.effets().rayon(position, surface, Color("f5ad38"), 1.0, 0.05)
	if randf() < delta * 10.0:
		escadrille.effets().etincelles(surface, Profil.ressource(m).couleur, 2, 40.0, 0.4, 1.6)

func _vider_panier() -> void:
	var n := int(panier + 0.5)
	panier = 0.0
	if n <= 0 or matiere == "":
		return
	var pris := Profil.ranger(matiere, n)
	if pris > 0:
		escadrille.flotter("+%d %s" % [pris, Profil.ressource(matiere).nom], escadrille.porteur.position, Profil.ressource(matiere).couleur)
	if pris < n:
		escadrille.dire("Soute pleine : les drones mineurs rentrent", Jeu.ACCENT)
		escadrille.rappeler(DonneesDrone.Role.MINAGE)

func _secourir(delta: float) -> void:
	if _reflexion <= 0.0:
		_reflexion = 0.5
		_proie = escadrille.a_soigner(fiche.rayon_action)
	if _proie == null or not is_instance_valid(_proie) or not _proie.vivant:
		_proie = null
		_escorter(delta)
		return
	var c := escadrille.centre(_proie)
	_tour += _sens * delta * 0.8
	var r := escadrille.rayon(_proie) + 26.0
	if _aller(c + Vector3(sin(_tour) * r, 16.0, cos(_tour) * r), delta, c) > 60.0:
		return
	if not escadrille.souder(fiche.valeur * delta):
		_proie = null
		_reflexion = 4.0
		return
	escadrille.soigner(_proie, fiche.valeur * delta)
	if randf() < delta * 18.0:
		escadrille.effets().rayon(position, c + Effets._hasard() * r * 0.35, Jeu.VERT, 0.9, 0.07)
