## Arme montée sur un mécha ou un speeder. Elle suit le viseur quand on conduit, et se défend seule sinon.
class_name ArmeSol
extends Node3D

var arme: DonneesArme
var machine: Machine
var cible: Node3D            ## un ennemi, la machine d'un joueur adverse, ou un bâtiment pour une bombe

var _recharge := 0.0
var _coups := 0
var _entre := 0.0
var _recherche := 0.0
var _recul := 0.0
var _mesh: MeshInstance3D
var verrou := 0.0             ## missile : cible accrochée à 1
var _suivi: Node3D
var _voit := true
var _t_vue := 0.0
var part_charge := 0.0        ## faisceau : charge, de 0 à 1
var tient := 0.0              ## faisceau : secondes de rayon restantes
var _a_bruler := 0.0

## Une arme de mécha est trop grosse pour une moto.
const TAILLE_SPEEDER := 0.66
var taille := 1.0
var chaleur := 0.0            ## tir rapide : à 1, l'arme surchauffe
var bloquee := false
var _depuis_tir := 9.0
var par_coup := 1 ## canons qui tirent ensemble : autant de munitions à chaque coup

func installer(a: DonneesArme, m: Machine, matiere: Material) -> void:
	arme = a
	machine = m
	if Jeu.aventure and not m.volant: # les munitions d'un vaisseau viennent de son dessin
		if m.chargeurs == null:
			m.chargeurs = Chargeurs.new()
		m.chargeurs.ajouter(a)
	_mesh = MeshInstance3D.new()
	_mesh.mesh = LecteurVox.charger(a.modele, true).maillage
	_mesh.material_override = matiere
	taille = (1.0 if m is Char else (0.74 if m is Giravion else TAILLE_SPEEDER)) if m is Speeder else (clampf(m.modele.taille.x / 20.0, 1.35, 1.9) if m is Mecha else 1.0)
	_mesh.scale = Vector3.ONE * taille
	add_child(_mesh)
	if m is Mecha: # le support qui la tient au mécha
		var s := MeshInstance3D.new()
		s.mesh = BoxMesh.new()
		s.mesh.size = Vector3(3.0, 3.0, 4.0) * taille
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("5c6b83")
		s.material_override = mat
		s.position = Vector3(0, -3.0 * taille, 1.0)
		add_child(s)

## De 0 (vient de tirer) à 1 (prête).
func charge() -> float:
	return 1.0 - clampf(_recharge / arme.cadence, 0.0, 1.0)

## Rangée : elle se recharge quand même.
## Munitions restantes. -1 : elle ne s'épuise pas.
func compte() -> int:
	return machine.chargeurs.compte(arme.nom) if machine.chargeurs else -1

func _tiedir(delta: float) -> void:
	_depuis_tir += delta
	if _depuis_tir > Balistique.reglages().delai:
		chaleur = maxf(chaleur - Balistique.reglages().froid * delta, 0.0)
	if bloquee and chaleur <= Balistique.reglages().reprise:
		bloquee = false

func refroidir(delta: float) -> void:
	_tiedir(delta)
	_recharge = maxf(_recharge - delta, 0.0)
	_coups = 0
	verrou = 0.0
	_couper(delta)

## Pas choisie, mais montée : elle regarde quand même là où l'on vise.
func suivre_viseur(delta: float) -> void:
	var d := machine.avant()
	if machine.conduit:
		d = Vector3(-sin(machine.visee) * cos(machine.visee_haut), sin(machine.visee_haut), -cos(machine.visee) * cos(machine.visee_haut))
	global_basis = global_basis.orthonormalized().slerp(Basis.looking_at(d), 1.0 - exp(-7.0 * delta)).orthonormalized()

func actualiser(delta: float) -> void:
	var s := machine.convoi as Surface
	if s == null or s.en_transit:
		return
	_recharge = maxf(_recharge - delta, 0.0)
	_tiedir(delta)
	_recul = lerpf(_recul, 0.0, 1.0 - exp(-12.0 * delta))
	_mesh.position.z = _recul
	var ici := global_position
	var point: Vector3
	var gachette := false
	if arme.largage and arme.type != DonneesArme.Type.MISSILE:
		_bombarder(delta, s)
		return
	if machine.conduit:
		point = s.point_vise(ici, machine, arme)
		gachette = machine.veut_agir and machine.outil == Machine.Outil.ARME
	elif machine.volant: # le vaisseau se défend déjà tout seul (voir surface.gd)
		return
	else:
		_recherche -= delta
		if _recherche <= 0.0:
			_recherche = 0.3
			cible = s.cible_auto(ici, arme.portee * 0.95, machine.fiche.antiaerien)
			var proie: Variant = machine.proie # la roue d'ordres lui a montré quelqu'un
			if is_instance_valid(proie) and proie.vivant and proie.position.distance_to(ici) < arme.portee * 0.95:
				cible = proie
		if cible == null or not is_instance_valid(cible) or not cible.vivant:
			cible = null
			_coups = 0
			_couper(delta)
			global_basis = global_basis.slerp(Basis.looking_at(machine.avant()), 1.0 - exp(-4.0 * delta)).orthonormalized()
			return
		point = Surface.anticiper(ici, TirsSol.centre_de(cible), cible.vitesse_reelle(), arme, machine.vitesse_reelle())
		gachette = true
	if arme.verrouillage > 0.0:
		_accrocher(delta, ici)
		if gachette and verrou < 1.0:
			gachette = false
	var d := (point - ici).normalized()
	global_basis = global_basis.slerp(Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.98 else Vector3.RIGHT), 1.0 - exp(-(22.0 if machine.conduit else 9.0) * (0.3 if tient > 0.0 else 1.0) * delta)).orthonormalized()
	if arme.type == DonneesArme.Type.FAISCEAU:
		_faisceau(delta, s, gachette)
		return
	if _coups > 0:
		_entre -= delta
		if _entre <= 0.0:
			_tirer(s, point)
	elif gachette and _recharge <= 0.0 and compte() == 0:
		_recharge = 0.8
		if machine.conduit:
			Sons.jouer("refus", 0.5)
	elif gachette and _recharge <= 0.0 and not bloquee and -global_basis.z.dot(d) > 0.94 and (not machine is Char or machine.aligne(d)):
		_recharge = arme.cadence
		_coups = arme.rafale
		_tirer(s, point)

## Gros laser : il se charge tant qu'on tient la gâchette, puis tient son rayon.
func _faisceau(delta: float, s: Surface, veut: bool) -> void:
	if not veut:
		_couper(delta)
		return
	var dir := -global_basis.z.normalized()
	var bouche := global_position + dir * bouche_a()
	if tient > 0.0:
		_a_bruler += delta
		var coup := _a_bruler >= 0.1
		var fin := s.bruler_au_rayon(bouche, dir, arme, _a_bruler * par_coup if coup else 0.0, machine.conduit)
		if coup:
			_a_bruler = 0.0
		var force := minf(minf((arme.duree - tient) / 0.12 + 0.25, (tient + 0.05) / 0.25), 1.0)
		s.effets.tenir_rayon(str(get_instance_id()), bouche, fin, arme.couleur, arme.epaisseur, force)
		Reseau.sol.faisceau_parti(2, bouche, fin, arme.couleur, arme.epaisseur, force, str(get_instance_id()))
		if machine.conduit:
			s.camera.secouer(arme.epaisseur * 0.05, machine.position)
		tient = maxf(tient - delta, 0.0)
		if tient <= 0.0:
			_recharge = arme.cadence
	elif _recharge <= 0.0:
		part_charge = minf(part_charge + delta / maxf(arme.charge, 0.05), 1.0)
		s.effets.charger_rayon(bouche, arme.couleur, arme.epaisseur, part_charge)
		Reseau.sol.faisceau_parti(3, bouche, bouche + dir, arme.couleur, arme.epaisseur, part_charge, str(get_instance_id()))
		if part_charge >= 1.0:
			part_charge = 0.0
			tient = arme.duree
			_a_bruler = 0.0
			Sons.jouer_ici(arme.son, bouche, 0.6)
			s.effets.eclair(bouche, arme.couleur, 3.0, 50.0 + arme.epaisseur * 10.0, 0.3)

## Distance du pivot au bout du canon.
func bouche_a() -> float:
	if machine.volant:
		return machine.demi_long * 0.6
	return LecteurVox.charger(arme.modele, true).taille.z * 0.9 if machine is Char else maxf(9.0, 8.0 * taille)

func _couper(delta: float) -> void:
	part_charge = maxf(part_charge - delta * 1.5 / maxf(arme.charge, 0.05), 0.0)
	if tient > 0.0:
		_recharge = arme.cadence * maxf(1.0 - tient / arme.duree, 0.3)
		tient = 0.0

## Bombes : elles tombent du ventre, sans viser. Le repère au sol montre où (voir interface_surface.gd).
func _bombarder(delta: float, s: Surface) -> void:
	cible = null
	if _coups > 0:
		_entre -= delta
		if _entre <= 0.0:
			_larguer(s)
	elif machine.veut_agir and machine.outil == Machine.Outil.ARME and _recharge <= 0.0:
		if compte() == 0:
			_recharge = 0.8
			Sons.jouer("refus", 0.5)
			return
		_recharge = arme.cadence
		_coups = arme.rafale
		_larguer(s)

func _larguer(s: Surface) -> void:
	var soutes := mini(par_coup, machine.soutes_en_etat(arme.nom)) if machine is Porteur else par_coup
	if soutes <= 0:
		s.message.emit("%s : soute hors service" % arme.nom, Jeu.ENNEMI)
		Sons.jouer("refus", 0.5)
		_recharge = 1.5
	if soutes <= 0 or machine.chargeurs and not machine.chargeurs.prendre(arme.nom, soutes):
		_coups = 0
		return
	if compte() == 0:
		s.message.emit("%s : plus de munitions" % arme.nom, Jeu.ENNEMI)
	_coups -= 1
	_entre = 0.15
	if arme.type == DonneesArme.Type.MISSILE:
		verrou = 0.0
	var travers := Vector3(cos(machine.cap), 0, -sin(machine.cap))
	for k in soutes:
		var p := machine.position + Vector3.DOWN * (machine.modele.taille.y * 0.5 + 4.0) + travers * (k - (soutes - 1) * 0.5) * 13.0
		s.tirs.tirer(arme, p, Vector3.DOWN, 0, 1.0, cible, machine.vitesse_reelle(), 1.0, machine)
	Sons.jouer_ici(arme.son, machine.position, 0.5)

func _accrocher(delta: float, ici: Vector3) -> void:
	if not is_same(cible, _suivi):
		_suivi = cible
		verrou = 0.0
		_t_vue = 0.0
	if not is_instance_valid(cible) or not cible.vivant:
		verrou = 0.0
		return
	_t_vue -= delta
	if _t_vue <= 0.0:
		_t_vue = 0.2
		_voit = machine.convoi.voit(ici, TirsSol.centre_de(cible))
	var avant := verrou
	verrou = clampf(verrou + (delta / arme.verrouillage * (Radar.reglages().aide_missile if machine.radar and machine.conduit and machine.radar.tenue() == cible and arme.guidage in [DonneesArme.Guidage.RADAR, DonneesArme.Guidage.LOURD] else 1.0) if _voit else -delta * 1.6), 0.0, 1.0)
	if machine.conduit and verrou >= 1.0 and avant < 1.0:
		Sons.jouer("verrou", 0.8)

func _tirer(s: Surface, point: Vector3) -> void:
	if arme.largage:
		_larguer(s)
		return
	if machine.chargeurs:
		if not machine.chargeurs.prendre(arme.nom, par_coup):
			_coups = 0
			return
		if compte() == 0:
			s.message.emit("%s : plus de munitions" % arme.nom, Jeu.ENNEMI)
	_coups -= 1
	_entre = 0.12
	if arme.echauffe > 0.0:
		_depuis_tir = 0.0
		chaleur = minf(chaleur + arme.echauffe, 1.0)
		if chaleur >= 1.0 and not bloquee:
			bloquee = true
			if machine.conduit:
				Sons.jouer("refus", 0.5)
	_recul = clampf(arme.degats * arme.plombs * 0.12, 0.6, 4.0)
	var dir := (point - global_position).normalized()
	var bouche := global_position + dir * bouche_a()
	var fx := s.effets
	match arme.type:
		DonneesArme.Type.RAYON:
			s.tirer_rayon(bouche, dir, arme, machine.conduit)
		DonneesArme.Type.ARC:
			s.tirer_arc(bouche, dir, arme, machine.conduit)
		_:
			s.tirs.tirer(arme, bouche, dir, 0, 1.0, cible, machine.vitesse_reelle(), 1.0, machine)
	fx.etincelles(bouche, arme.couleur, 2, 26.0, 0.12, 1.8)
	if machine is Char and arme.degats >= 40.0:
		machine.reculer(1.0)
	if arme.degats * arme.plombs >= 25.0:
		fx.eclair(bouche, arme.couleur, 2.5, 90.0, 0.1)
		if machine.conduit:
			machine.convoi.camera.secouer(1.6, machine.position)
	Sons.jouer_ici(arme.son, bouche, 0.55)
