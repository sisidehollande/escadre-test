## Souris et clavier : sélection des vaisseaux et ordres.
class_name Commandes
extends Node

signal selection_changee

const SEUIL_GLISSE := 4.0

var partie: Partie
var selection: Array[Vaisseau] = []
var survol: Vaisseau

# cadre de sélection (clic gauche maintenu)
var cadre := false
var cadre_debut := Vector2.ZERO
var cadre_fin := Vector2.ZERO
# ordre avec orientation (clic droit maintenu)
var visee := false
var visee_debut := Vector2.ZERO
var visee_sol := Vector3.ZERO
var visee_angle := INF
var places: Array[Vector3] = []

var _gauche := false
## Vaisseau conduit par le joueur, ou null.
var conduite: Vaisseau
var _souris := Vector2.ZERO

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func installer(p: Partie) -> void:
	partie = p

func souris() -> Vector2:
	return partie.get_viewport().get_mouse_position()

## Prendre soi-même les commandes d'un vaisseau (touche V ou bouton « Conduire »).
func conduire(v: Vaisseau) -> void:
	reprendre_le_temps()
	rendre_commandes()
	conduite = v
	v.arreter()
	v.visee = v.cap
	v.conduit = true
	partie.camera.pilote = v
	partie.camera.tangage = 0.0
	partie.camera.regard = Vector2.ZERO
	selectionner([v])
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Sons.jouer("achat")

## La pause tactique ne vaut que dans la vue d'ensemble : aux commandes, rien ne permettrait d'en sortir.
func reprendre_le_temps() -> void:
	if get_tree().paused and not is_instance_valid(partie.interface._menu):
		get_tree().paused = false

func rendre_commandes() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if conduite and is_instance_valid(conduite):
		conduite.conduit = false
		conduite.manette = Vector2.ZERO
		conduite.montee = 0.0
		conduite.gachette = false
		conduite.tir_manuel = false
		conduite.arreter()
		partie.camera.aller_a(conduite.position)
		partie.camera.zoomer(560.0)
	partie.camera.pilote = null
	conduite = null

## Là où tombe le viseur : [point, ennemi pris pour cible ou null]. L'ennemi compte s'il est sous le viseur ou juste à côté.
func visee_de_tir() -> Array:
	var v := conduite
	var oeil := partie.camera.oeil_visee()
	var dir := partie.camera.direction_visee()
	var devant := maxf((v.position - oeil).dot(dir), 0.0) # la caméra est derrière : ce qui est entre elle et le vaisseau ne compte pas
	var cible: Vaisseau = null
	var mieux := INF
	var tenue := v.cible_radar() # verrouillée : la viser, ou viser son point d'avance, suffit
	if tenue:
		var aide := deg_to_rad(Radar.reglages().aide_canon)
		var p := point_d_avance(v, tenue)
		if dir.angle_to(tenue.position - oeil) < aide or p != Vector3.INF and dir.angle_to(p - oeil) < aide:
			return [tenue.position, tenue]
	var canon := canon_d_avance(v)
	for e: Vaisseau in partie.flottes[1]:
		var d := e.position - oeil
		var t := d.dot(dir)
		if not e.repere or t < devant or t > devant + 1500.0:
			continue
		var ecart := (d - dir * t).length()
		if canon: # viser son repère d'avance, c'est encore le viser
			var r := Balistique.solution(canon.arme, v.position, e.position, e.vitesse(), v.vitesse()) - oeil
			ecart = minf(ecart, (r - dir * r.dot(dir)).length())
		var marge := (e.demi_long + e.demi_large) * 0.5 + t * tan(deg_to_rad(CameraTactique.pilotage().aide_visee))
		if ecart < marge and ecart / marge < mieux:
			mieux = ecart / marge
			cible = e
	if cible and not (v.armature.hors_service("2_optique") or v.armature.hors_service("1_poste")):
		return [cible.position, cible]
	var r := partie.terrain.viser_rocher(oeil + dir * devant, dir, 1500.0)
	return [r.point if not r.is_empty() else oeil + dir * (devant + 1200.0), null]

## Là où l'arme en main doit tirer pour toucher « e » dans sa course. INF : cette arme n'a pas besoin d'avance.
static func point_d_avance(v: Vaisseau, e: Vaisseau) -> Vector3:
	var t := canon_d_avance(v)
	return Balistique.solution(t.arme, v.position, e.position, e.vitesse(), v.vitesse()) if t else Vector3.INF

## Le canon que guide le rond d'avance, ou null : les rayons, eux, n'attendent pas.
static func canon_d_avance(v: Vaisseau) -> Tourelle:
	for t in v.tourelles:
		if (v.armes_en_main == "" or v.armes_en_main == t.arme.nom) and t.arme.type == DonneesArme.Type.PROJECTILE and not (t.organe and t.organe.pv <= 0.0):
			return t
	return null

## Jusqu'où porte vraiment ce canon vers « p » : l'élan du tireur allonge ou raccourcit le tir.
static func portee_reelle(v: Vaisseau, t: Tourelle, p: Vector3) -> float:
	var elan := Physique.vitesse_utile(t.arme, (p - v.position).normalized(), v.vitesse()) / maxf(t.arme.vitesse_projectile, 1.0) if t.arme.type == DonneesArme.Type.PROJECTILE else 1.0
	return t.portee_manuelle() * 1.2 * elan

func point_vise() -> Vector3:
	return visee_de_tir()[0]

func _piloter() -> void:
	var v := conduite
	if not is_instance_valid(v) or not v.vivant:
		rendre_commandes()
		return
	v.manette = CommandesConvoi.lire_manette()
	v.montee = CommandesConvoi.lire_montee()
	var haut := deg_to_rad(CameraTactique.pilotage().angle_max)
	partie.camera.tourner(_souris, -haut, haut)
	v.visee_haut = partie.camera.tangage
	_souris = Vector2.ZERO
	if not partie is Aventure: # dans l'aventure, cela dépend du poste choisi
		v.tir_manuel = true
	v.gachette = Touches.tenue("tirer")
	var t := visee_de_tir()
	v.point_tir = t[0]
	v.cible_tir = t[1]
	v.ecart_tir = _ecart_du_repere(v, t[1])

## De combien l'obus doit passer à côté du repère d'avance, parce que le viseur n'est pas dessus. Zéro tout près, ou en visée assistée.
func _ecart_du_repere(v: Vaisseau, e: Vaisseau) -> Vector3:
	if e == null or Balistique.assistee():
		return Vector3.ZERO
	var p := point_d_avance(v, e)
	if p == Vector3.INF:
		return Vector3.ZERO
	var oeil := partie.camera.oeil_visee()
	var dir := partie.camera.direction_visee()
	var loin := oeil.distance_to(p)
	if dir.angle_to(p - oeil) < deg_to_rad(Balistique.reglages().aide_repere) + minf(e.demi_large, 30.0) * 0.35 / maxf(loin, 1.0):
		return Vector3.ZERO
	return oeil + dir * loin - p

func piler() -> void:
	if is_instance_valid(conduite) and not conduite.freiner_d_urgence():
		Sons.jouer("refus", 0.4)

func _entree_conduite(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_souris += e.relative
		return
	if Touches.veut_piler(e, Touches.ESPACE):
		piler()
		return
	match Touches.action(e, Touches.ESPACE):
		"turbo":
			if not conduite.utiliser_capacite(point_vise()):
				Sons.jouer("refus", 0.5)
		"vue":
			rendre_commandes()
		"atterrir":
			partie.descendre()
		"leurres":
			leurrer(Leurres.Genre.FUSEES)
		"paillettes":
			leurrer(Leurres.Genre.PAILLETTES)
		"reparer":
			conduite.repare = not conduite.repare
			if not conduite.repare:
				conduite.armature.arreter_reparation()

## Lâche une salve depuis le vaisseau conduit.
func leurrer(genre: int) -> void:
	if conduite and not conduite.lacher_leurres(genre):
		Sons.jouer("refus", 0.4)

## Altitude moyenne de la sélection : les clics se font sur ce plan.
func altitude() -> float:
	var s := 0.0
	for v in selection:
		s += v.altitude
	return s / maxf(selection.size(), 1)

func sol_souris() -> Vector3:
	return partie.camera.sol_sous(souris(), altitude())

func changer_altitude(de: float) -> void:
	for v in selection:
		v.changer_altitude(de)
	if not selection.is_empty():
		Sons.jouer("ordre", 0.5)

func _process(_d: float) -> void:
	if partie == null:
		return
	var avant := selection.size()
	selection = selection.filter(func(v: Variant) -> bool: return is_instance_valid(v) and v.vivant)
	if selection.size() != avant:
		selection_changee.emit()
	if conduite:
		if Reseau.actif() and is_instance_valid(partie.interface._menu): # menu ouvert à plusieurs : le vaisseau continue, sans personne aux commandes
			conduite.manette = Vector2.ZERO
			conduite.montee = 0.0
			conduite.gachette = false
			_souris = Vector2.ZERO
		elif get_tree().paused:
			reprendre_le_temps()
		else:
			_piloter()
		return
	partie.camera.hauteur = altitude()
	survol = vaisseau_sous(souris())
	partie.interface.curseur_attaque(survol != null and survol.camp == Vaisseau.ENNEMI and not selection.is_empty())

## Vaisseau visible sous un pixel de l'écran (avec une petite marge pour les chasseurs).
func vaisseau_sous(pixel: Vector2) -> Vaisseau:
	var cam := partie.camera
	var mieux: Vaisseau = null
	var dmin := INF
	for flotte in partie.flottes:
		for v: Vaisseau in flotte:
			if not v.visible:
				continue
			var sol := cam.sol_sous(pixel, v.position.y)
			var d := cam.unproject_position(v.position).distance_to(pixel)
			if (v.contient(sol, sol) or d < 9.0) and d < dmin:
				dmin = d
				mieux = v
	return mieux

func selectionner(liste: Array, ajouter := false) -> void:
	if not ajouter:
		selection.clear()
	for v: Vaisseau in liste:
		if not v in selection:
			selection.append(v)
	if not selection.is_empty():
		Sons.jouer("clic", 0.5)
	selection_changee.emit()

func ordre_aller(point: Vector3, angle := INF) -> void:
	if selection.is_empty():
		return
	var a := angle
	if a == INF:
		var c := Vector3.ZERO
		for v in selection:
			c += v.position
		var d := point - c / selection.size()
		a = atan2(-d.x, -d.z) if d.length() > 5.0 else selection[0].cap
	var m := partie.secteur.taille * 0.5 - 20.0
	point = Vector3(clampf(point.x, -m, m), 0, clampf(point.z, -m, m))
	var p := partie.formation(selection, point, a)
	# en groupe, tout le monde avance à la vitesse du plus lent
	var allure := INF
	for v in selection:
		allure = minf(allure, v.vitesse_max())
	for i in selection.size():
		selection[i].aller(p[i], a)
		if selection.size() > 1:
			selection[i].allure_max = allure
	partie.interface.marque(Vector3(point.x, altitude(), point.z), Jeu.JOUEUR)
	Sons.jouer("ordre", 0.6)

func ordre_attaquer(cible: Vaisseau) -> void:
	for v in selection:
		v.attaquer(cible)
	partie.interface.marque(cible.position, Jeu.ENNEMI)
	Sons.jouer("ordre", 0.6)

func utiliser_capacites() -> void:
	var point := survol.position if survol and survol.camp == Vaisseau.ENNEMI else sol_souris()
	var fait := false
	for v in selection:
		if v.utiliser_capacite(point):
			fait = true
	if not fait:
		Sons.jouer("refus", 0.6)

func _unhandled_input(e: InputEvent) -> void:
	if partie == null or partie.fini or Reseau.actif() and is_instance_valid(partie.interface._menu):
		return
	if conduite:
		_entree_conduite(e)
		return
	if e is InputEventMouseButton and e.button_index <= MOUSE_BUTTON_WHEEL_RIGHT: # les boutons du côté sont des touches comme les autres
		if e.button_index == MOUSE_BUTTON_LEFT:
			_clic_gauche(e)
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			_clic_droit(e)
	elif e is InputEventMouseMotion:
		if _gauche:
			cadre_fin = e.position
			cadre = cadre or cadre_debut.distance_to(e.position) > SEUIL_GLISSE
		if visee:
			var sol := partie.camera.sol_sous(e.position, altitude())
			if visee_debut.distance_to(e.position) > SEUIL_GLISSE * 2.0:
				visee_angle = atan2(-(sol.x - visee_sol.x), -(sol.z - visee_sol.z))
				places = partie.formation(selection, visee_sol, visee_angle)
	elif Touches.code(e) != 0:
		_touche(e)

func _clic_gauche(e: InputEventMouseButton) -> void:
	if e.pressed:
		_gauche = true
		cadre = false
		cadre_debut = e.position
		cadre_fin = e.position
		if e.double_click:
			var v := vaisseau_sous(e.position)
			if v and v.camp == Vaisseau.JOUEUR: # double-clic : tous les vaisseaux du même type
				selectionner(partie.les_notres().filter(func(a: Vaisseau) -> bool: return a.fiche == v.fiche))
				_gauche = false
		return
	if not _gauche:
		return
	_gauche = false
	if cadre:
		cadre = false
		var r := Rect2(cadre_debut, Vector2.ZERO).expand(e.position)
		var dedans := []
		for v: Vaisseau in partie.les_notres():
			if r.grow(4).has_point(partie.camera.unproject_position(v.position)):
				dedans.append(v)
		if not dedans.is_empty() or not e.shift_pressed:
			selectionner(dedans, e.shift_pressed)
	else:
		var v := vaisseau_sous(e.position)
		if v and v.camp == Vaisseau.JOUEUR:
			selectionner([v], e.shift_pressed)
		elif not e.shift_pressed and not partie.solo:
			selectionner([])

func _clic_droit(e: InputEventMouseButton) -> void:
	if e.pressed:
		if selection.is_empty():
			return
		var v := vaisseau_sous(e.position)
		if v and v.camp == Vaisseau.ENNEMI:
			ordre_attaquer(v)
			return
		visee = true
		visee_debut = e.position
		visee_sol = partie.camera.sol_sous(e.position, altitude())
		visee_angle = INF
		places.clear()
	elif visee:
		visee = false
		ordre_aller(visee_sol, visee_angle)

func _touche(e: InputEvent) -> void:
	match Touches.action(e, Touches.ENSEMBLE):
		"pause":
			Jeu.suspendre(not get_tree().paused)
			Sons.jouer("clic")
		"turbo":
			utiliser_capacites()
		"atterrir":
			partie.descendre()
		"vue":
			if selection.is_empty():
				Sons.jouer("refus")
			else:
				conduire(selection[0])
		"haut":
			changer_altitude(100.0)
		"bas":
			changer_altitude(-100.0)
		"stop":
			for v in selection:
				v.arreter()
		"suivre":
			var c := partie.camera
			c.suivi = null if c.suivi or selection.is_empty() else selection[0]
		"tout":
			selectionner(partie.les_notres())
		_:
			if Touches.chiffre(e) > 0:
				_groupe(Touches.chiffre(e), e.ctrl_pressed)

var _dernier_groupe := 0
var _heure_groupe := 0

func _groupe(n: int, creer: bool) -> void:
	if creer:
		for v: Vaisseau in partie.les_notres():
			if v in selection:
				v.groupe = n
			elif v.groupe == n:
				v.groupe = 0
		Sons.jouer("clic")
		return
	var liste: Array = partie.les_notres().filter(func(v: Vaisseau) -> bool: return v.groupe == n)
	if liste.is_empty():
		return
	selectionner(liste)
	var t := Time.get_ticks_msec()
	if _dernier_groupe == n and t - _heure_groupe < 400: # deux fois la même touche : on y va
		partie.camera.aller_a(liste[0].position)
	_dernier_groupe = n
	_heure_groupe = t
