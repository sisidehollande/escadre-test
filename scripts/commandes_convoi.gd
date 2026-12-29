## Souris et clavier pour la mission au sol.
class_name CommandesConvoi
extends Node

signal selection_changee

var convoi: Convoi
var selection: Array[Machine] = []
var survol: Machine
var cadre := false
var cadre_debut := Vector2.ZERO
var cadre_fin := Vector2.ZERO
var _gauche := false
## Machine conduite par le joueur, ou null.
var conduite: Machine
var _souris := Vector2.ZERO

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func installer(c: Convoi) -> void:
	convoi = c

func souris() -> Vector2:
	return convoi.get_viewport().get_mouse_position()

# ------------------------------------------------------------------ conduite directe
## Prendre soi-même les commandes d'une machine, ou les rendre (touche V ou bouton « Conduire »).
func conduire(m: Machine) -> void:
	reprendre_le_temps()
	rendre_commandes()
	conduite = m
	m.arreter()
	m.visee = m.cap
	m.conduit = true
	convoi.camera.pilote = m
	convoi.camera.tangage = -0.2 if not m is Porteur else -0.05
	convoi.camera.regard = Vector2.ZERO
	convoi.camera.plongee = 0.0
	selectionner([m])
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Sons.jouer("achat")

## La pause tactique ne vaut que dans la vue d'ensemble : aux commandes, rien ne permettrait d'en sortir.
func reprendre_le_temps() -> void:
	if get_tree().paused and not is_instance_valid(convoi.interface._menu):
		get_tree().paused = false

func rendre_commandes() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if conduite and is_instance_valid(conduite):
		conduite.conduit = false
		conduite.manette = Vector2.ZERO
		conduite.veut_sauter = false
		conduite.veut_agir = false
		conduite.visee_haut = 0.0
		conduite.arreter()
		convoi.camera.aller_a(conduite.position)
		convoi.camera.zoomer(430.0)
	convoi.camera.pilote = null
	conduite = null

## Lit la souris et le clavier. Tout se fait à la souris : viser, clic droit pour avancer, clic gauche pour agir.
static func lire_manette() -> Vector2:
	return Vector2(float(Touches.tenue("droite")) - float(Touches.tenue("gauche")), float(Touches.tenue("avancer")) - float(Touches.tenue("reculer")) * float(not Touches.tenue("avancer")))

static func lire_montee() -> float:
	return float(Touches.tenue("monter")) - float(Touches.tenue("plonger"))

func _piloter() -> void:
	var m := conduite
	if not is_instance_valid(m) or not m.vivant:
		rendre_commandes()
		return
	m.manette = lire_manette()
	m.veut_sauter = Touches.tenue("sauter")
	m.veut_agir = Touches.tenue("tirer")
	if m is Porteur or m is Giravion:
		m.montee = lire_montee()
		m.veut_turbo = Touches.tenue("turbo")
		var haut := deg_to_rad(CameraTactique.pilotage().angle_max)
		convoi.camera.tourner(_souris, -haut, haut)
	else:
		convoi.camera.tourner(_souris, -0.95, 0.55)
	m.visee_haut = convoi.camera.tangage
	_souris = Vector2.ZERO

## Un vaisseau et un giravion se pilotent avec les touches de vol.
static func groupe_de(m: Machine) -> int:
	return Touches.VAISSEAU_AU_SOL if m is Porteur or m is Giravion else Touches.MACHINE

func _entree_conduite(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_souris += e.relative
		return
	if conduite is Porteur and e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		conduite.changer_altitude(18.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -18.0)
		return
	if Touches.chiffre(e) > 0:
		conduite.choisir_poste(Touches.chiffre(e) - 1)
		return
	if Touches.veut_piler(e, groupe_de(conduite)):
		if conduite.has_method("freiner_d_urgence") and not conduite.freiner_d_urgence():
			Sons.jouer("refus", 0.4)
		return
	match Touches.action(e, groupe_de(conduite)):
		"tirer":
			if conduite.outil == Machine.Outil.DRONES:
				(convoi as Surface).commander_drones()
			elif conduite.outil == Machine.Outil.CAPACITE and not conduite.volant and not conduite.utiliser_capacite(): # foreuse et arme se tiennent, elles
				Sons.jouer("refus", 0.5)
		"precedente", "suivante":
			conduite.outil_suivant(-1 if Touches.action(e, groupe_de(conduite)) == "precedente" else 1)
		"cibler", "radar", "impulsion":
			if convoi is Surface:
				(convoi as Surface).commander_radar(Touches.action(e, groupe_de(conduite)))
		"vue":
			rendre_commandes()
		"turbo":
			if not conduite is Porteur and not conduite is Giravion and not conduite.utiliser_capacite():
				Sons.jouer("refus", 0.6)

func _process(_d: float) -> void:
	if convoi == null:
		return
	if conduite:
		if get_tree().paused:
			reprendre_le_temps()
		else:
			_piloter()
		return
	var n := selection.size()
	selection = selection.filter(func(m: Machine) -> bool: return m.vivant)
	if n != selection.size():
		selection_changee.emit()
	survol = machine_sous(souris())

func machine_sous(pixel: Vector2) -> Machine:
	var mieux: Machine = null
	var dmin := INF
	for m in convoi.vivantes():
		var p := m.position + Vector3.UP * 12.0
		var d := convoi.camera.unproject_position(p).distance_to(pixel)
		var r := convoi.camera.unproject_position(p + convoi.camera.global_basis.x * m.demi_long).distance_to(convoi.camera.unproject_position(p))
		if d < maxf(r, 9.0) and d < dmin:
			dmin = d
			mieux = m
	return mieux

func selectionner(liste: Array, ajouter := false) -> void:
	if not ajouter:
		selection.clear()
	for m: Machine in liste:
		if m.vivant and not m in selection:
			selection.append(m)
	if not selection.is_empty():
		Sons.jouer("clic", 0.5)
	selection_changee.emit()

## Le convoi roule en colonne : la machine la plus proche du but passe devant, les autres s'arrêtent derrière elle.
func ordre_aller(point: Vector3) -> void:
	var joignables: Array[Machine] = selection.filter(func(m: Machine) -> bool: return m.a_portee_radio)
	if joignables.size() < selection.size():
		convoi.message.emit("Orage magnétique : une machine trop loin n'entend plus tes ordres", Jeu.ENNEMI)
	if joignables.is_empty():
		Sons.jouer("refus")
		return
	var routes := {}
	for m in joignables:
		routes[m] = convoi.relief.chemin(m.position, point)
	joignables.sort_custom(func(a: Machine, b: Machine) -> bool: return routes[a].size() < routes[b].size())
	if routes[joignables[0]].is_empty():
		convoi.message.emit("Aucun passage jusque-là", Jeu.ENNEMI)
		Sons.jouer("refus")
		return
	var recul := 0.0
	for m in joignables:
		var r: PackedVector3Array = routes[m]
		var enlever := int(recul / (Relief.CASE * 3.0))
		if r.size() - enlever < 2:
			r = r.slice(0, 1) if m.position.distance_to(point) > 60.0 + recul else PackedVector3Array()
		else:
			r = r.slice(1, r.size() - enlever)
		m.aller(r)
		recul += m.demi_long * 2.0 + 26.0
	convoi.interface.marque(point, Jeu.JOUEUR)
	convoi.parler(joignables[0], "ordre", {}, 14.0)
	Sons.jouer("ordre", 0.6)

func utiliser_capacites() -> void:
	var fait := false
	for m in selection:
		if m.a_portee_radio and m.utiliser_capacite():
			fait = true
	if not fait:
		Sons.jouer("refus", 0.6)

func _unhandled_input(e: InputEvent) -> void:
	if convoi == null or convoi.fini:
		return
	if conduite:
		_entree_conduite(e)
		return
	if e is InputEventMouseButton and e.button_index <= MOUSE_BUTTON_WHEEL_RIGHT:
		if e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
			ordre_aller(convoi.camera.sol_sous(e.position))
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_gauche = true
				cadre = false
				cadre_debut = e.position
				cadre_fin = e.position
			elif _gauche:
				_gauche = false
				if cadre:
					cadre = false
					var r := Rect2(cadre_debut, Vector2.ZERO).expand(e.position).grow(4)
					selectionner(convoi.vivantes().filter(func(m: Machine) -> bool: return r.has_point(convoi.camera.unproject_position(m.position + Vector3.UP * 10.0))), e.shift_pressed)
				else:
					var m := machine_sous(e.position)
					if m:
						selectionner([m], e.shift_pressed)
					elif not e.shift_pressed:
						selectionner([])
	elif e is InputEventMouseMotion and _gauche:
		cadre_fin = e.position
		cadre = cadre or cadre_debut.distance_to(e.position) > 4.0
	elif Touches.code(e) != 0:
		match Touches.action(e, Touches.ENSEMBLE):
			"pause":
				Jeu.suspendre(not get_tree().paused)
				Sons.jouer("clic")
			"turbo":
				utiliser_capacites()
			"vue":
				if selection.is_empty():
					Sons.jouer("refus")
				else:
					conduire(selection[0])
			"stop":
				for m in selection:
					m.arreter()
			"suivre":
				var c := convoi.camera
				c.suivi = null if c.suivi or selection.is_empty() else selection[0]
			"tout":
				selectionner(convoi.machines)
			_:
				var n := Touches.chiffre(e) - 1
				if n >= 0 and n < convoi.machines.size():
					if convoi.machines[n] in selection and selection.size() == 1:
						convoi.camera.aller_a(convoi.machines[n].position)
					selectionner([convoi.machines[n]])
