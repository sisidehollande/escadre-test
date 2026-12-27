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
	rendre_commandes()
	conduite = m
	m.arreter()
	m.visee = m.cap
	m.conduit = true
	convoi.camera.pilote = m
	convoi.camera.tangage = -0.2 if not m is Porteur else -0.05
	convoi.camera.regard = Vector2.ZERO
	selectionner([m])
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Sons.jouer("achat")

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
	var x := float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
	var y := float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)) - float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		y = 1.0
	return Vector2(x, y)

## Espace monte, Ctrl descend.
static func lire_montee() -> float:
	return float(Input.is_physical_key_pressed(KEY_SPACE)) - float(Input.is_physical_key_pressed(KEY_CTRL))

func _piloter() -> void:
	var m := conduite
	if not is_instance_valid(m) or not m.vivant:
		rendre_commandes()
		return
	m.manette = lire_manette()
	m.veut_sauter = Input.is_physical_key_pressed(KEY_SPACE) or Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE)
	m.veut_agir = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if m is Porteur:
		m.montee = lire_montee()
		m.veut_turbo = Input.is_physical_key_pressed(KEY_E)
		var haut := deg_to_rad(CameraTactique.pilotage().angle_max)
		convoi.camera.tourner(_souris, -haut, haut)
	else:
		convoi.camera.tourner(_souris, -0.95, 0.55)
	m.visee_haut = convoi.camera.tangage
	_souris = Vector2.ZERO

func _entree_conduite(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_souris += e.relative
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT and conduite.outil == Machine.Outil.DRONES:
			(convoi as Surface).commander_drones()
		elif e.button_index == MOUSE_BUTTON_LEFT and conduite.outil == Machine.Outil.CAPACITE: # foreuse et arme se tiennent, elles
			if not conduite.volant and not conduite.utiliser_capacite():
				Sons.jouer("refus", 0.5)
		elif not conduite.volant and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			conduite.outil_suivant(-1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		elif conduite is Porteur and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			conduite.changer_altitude(18.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -18.0)
	elif e is InputEventKey and e.pressed and not e.echo:
		if Jeu.chiffre(e) > 0:
			conduite.choisir_poste(Jeu.chiffre(e) - 1)
			return
		match e.physical_keycode:
			KEY_V:
				rendre_commandes()
			KEY_E:
				if not conduite is Porteur and not conduite.utiliser_capacite():
					Sons.jouer("refus", 0.6)

func _process(_d: float) -> void:
	if convoi == null:
		return
	if conduite:
		if not get_tree().paused:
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
	if e is InputEventMouseButton:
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
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_SPACE:
				Jeu.suspendre(not get_tree().paused)
				Sons.jouer("clic")
			KEY_E:
				utiliser_capacites()
			KEY_V:
				if selection.is_empty():
					Sons.jouer("refus")
				else:
					conduire(selection[0])
			KEY_X:
				for m in selection:
					m.arreter()
			KEY_F:
				var c := convoi.camera
				c.suivi = null if c.suivi or selection.is_empty() else selection[0]
			KEY_TAB:
				selectionner(convoi.machines)
			KEY_M, KEY_SEMICOLON:
				if e.keycode == KEY_M:
					Sons.basculer()
			_:
				var n: int = e.physical_keycode - KEY_1
				if n >= 0 and n < convoi.machines.size():
					if convoi.machines[n] in selection and selection.size() == 1:
						convoi.camera.aller_a(convoi.machines[n].position)
					selectionner([convoi.machines[n]])
