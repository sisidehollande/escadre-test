## Arme montée sur un mécha ou un speeder. Elle suit le viseur quand on conduit, et se défend seule sinon.
class_name ArmeSol
extends Node3D

var arme: DonneesArme
var machine: Machine
var cible: Hostile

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
	taille = TAILLE_SPEEDER if m is Speeder else (clampf(m.modele.taille.x / 20.0, 1.35, 1.9) if m is Mecha else 1.0)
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

func refroidir(delta: float) -> void:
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
	_recul = lerpf(_recul, 0.0, 1.0 - exp(-12.0 * delta))
	_mesh.position.z = _recul
	var ici := global_position
	var point: Vector3
	var gachette := false
	if machine.conduit:
		point = s.point_vise(ici, machine, arme)
		gachette = machine.veut_agir and machine.outil == Machine.Outil.ARME
	elif machine.volant: # le vaisseau se défend déjà tout seul (voir surface.gd)
		return
	else:
		_recherche -= delta
		if _recherche <= 0.0:
			_recherche = 0.3
			cible = s.hostile_proche(ici, arme.portee * 0.95)
			var proie: Variant = machine.proie # la roue d'ordres lui a montré quelqu'un
			if is_instance_valid(proie) and proie.vivant and proie.position.distance_to(ici) < arme.portee * 0.95:
				cible = proie
		if cible == null or not is_instance_valid(cible) or not cible.vivant:
			cible = null
			_coups = 0
			_couper(delta)
			global_basis = global_basis.slerp(Basis.looking_at(machine.avant()), 1.0 - exp(-4.0 * delta)).orthonormalized()
			return
		point = Surface.anticiper(ici, TirsSol.centre_de(cible), cible.vit, arme, machine.vitesse_reelle())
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
	elif gachette and _recharge <= 0.0 and -global_basis.z.dot(d) > 0.94:
		_recharge = arme.cadence
		_coups = arme.rafale
		_tirer(s, point)

## Gros laser : il se charge tant qu'on tient la gâchette, puis tient son rayon.
func _faisceau(delta: float, s: Surface, veut: bool) -> void:
	if not veut:
		_couper(delta)
		return
	var dir := -global_basis.z.normalized()
	var bouche := global_position + dir * (maxf(9.0, 8.0 * taille) if not machine.volant else machine.demi_long * 0.6)
	if tient > 0.0:
		_a_bruler += delta
		var coup := _a_bruler >= 0.1
		var fin := s.bruler_au_rayon(bouche, dir, arme, _a_bruler * par_coup if coup else 0.0)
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

func _couper(delta: float) -> void:
	part_charge = maxf(part_charge - delta * 1.5 / maxf(arme.charge, 0.05), 0.0)
	if tient > 0.0:
		_recharge = arme.cadence * maxf(1.0 - tient / arme.duree, 0.3)
		tient = 0.0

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
	if machine.chargeurs:
		if not machine.chargeurs.prendre(arme.nom, par_coup):
			_coups = 0
			return
		if compte() == 0:
			s.message.emit("%s : plus de munitions" % arme.nom, Jeu.ENNEMI)
	_coups -= 1
	_entre = 0.12
	_recul = clampf(arme.degats * arme.plombs * 0.12, 0.6, 4.0)
	var dir := (point - global_position).normalized()
	var bouche := global_position + dir * (maxf(9.0, 8.0 * taille) if not machine.volant else machine.demi_long * 0.6)
	var fx := s.effets
	match arme.type:
		DonneesArme.Type.RAYON:
			s.tirer_rayon(bouche, dir, arme)
		DonneesArme.Type.ARC:
			s.tirer_arc(bouche, dir, arme)
		_:
			s.tirs.tirer(arme, bouche, dir, 0, 1.0, cible, machine.vitesse_reelle(), 1.0, machine)
	fx.etincelles(bouche, arme.couleur, 2, 26.0, 0.12, 1.8)
	if arme.degats * arme.plombs >= 25.0:
		fx.eclair(bouche, arme.couleur, 2.5, 90.0, 0.1)
		if machine.conduit:
			machine.convoi.camera.secouer(1.6, machine.position)
	Sons.jouer_ici(arme.son, bouche, 0.55)
