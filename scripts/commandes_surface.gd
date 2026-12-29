## Commandes de la colonie : largage, vol du vaisseau, et tout ce que commandes_convoi.gd sait déjà faire.
class_name CommandesSurface
extends CommandesConvoi

## Fiche en cours de placement (machine ou bâtiment), ou null.
var a_poser: Resource
var point_pose := Vector3.ZERO
var refus := ""

func surface() -> Surface:
	return convoi

## La roue reste ouverte tant que la touche est tenue. Pendant ce temps, on ne tire pas.
func _tenir_la_roue() -> void:
	if convoi == null or roue() == null or not roue().ouverte:
		return
	if conduite == null or convoi.fini or get_tree().paused or surface().en_transit:
		roue().fermer()
		return
	conduite.veut_agir = false
	if not Touches.tenue("ordres"):
		roue().valider()

func _process(d: float) -> void:
	super(d)
	_tenir_la_roue()
	if conduite:
		surface().deposer_si_mecha(conduite, d) # la soute se vide toute seule près d'un dépôt
		return
	if a_poser == null or convoi == null:
		return
	point_pose = convoi.camera.sol_sous(souris())
	if a_poser is DonneesBatiment and a_poser.role == DonneesBatiment.Role.FOREUSE:
		var g := surface().gisement_libre(point_pose)
		if not g.is_empty(): # la foreuse s'aimante sur le gisement
			point_pose = g.pos
	refus = surface().refus_largage(a_poser, point_pose)

func _pres_des_habitants() -> bool:
	var l: Array = [conduite] if conduite else selection
	return l.any(func(m: Machine) -> bool: return surface().poste_habite(m.position) != null)

func conduire(m: Machine) -> void:
	a_poser = null
	m.remove_meta("consigne")
	super(m)

func choisir(f: Resource) -> void:
	a_poser = null if a_poser == f else f
	Sons.jouer("clic")

func roue() -> RoueOrdres:
	return (convoi.interface as InterfaceSurface).roue

func ordre_aller(point: Vector3) -> void:
	for m in selection: # un ordre donné ici remplace celui de la roue
		m.remove_meta("consigne")
	var tous := selection.duplicate()
	var p := surface().porteur
	if p in selection:
		p.but = Vector3(point.x, 0, point.z)
		selection.erase(p)
		convoi.interface.marque(point, Jeu.JOUEUR)
		if selection.is_empty():
			Sons.jouer("ordre", 0.6)
	# les méchas prennent leur propre chemin, ou vont miner ce qu'on leur montre
	var cible := _minerai_sous(point)
	var k := 0
	for m in selection.filter(func(a: Machine) -> bool: return a is Mecha):
		selection.erase(m)
		if not cible.is_empty():
			m.miner(cible)
			convoi.interface.marque(cible.pos, Jeu.ACCENT)
		else:
			var q := point + Vector3(cos(k * 2.4), 0, sin(k * 2.4)) * 24.0 * sqrt(k)
			var r := convoi.relief.chemin_mecha(m.position, q)
			if r.size() > 1:
				r.remove_at(0)
			m.aller(r)
			convoi.interface.marque(q, Jeu.JOUEUR)
		k += 1
	if k > 0:
		Sons.jouer("ordre", 0.6)
	for m in selection.filter(func(a: Machine) -> bool: return a is Giravion): # il va tout droit
		selection.erase(m)
		m.aller(PackedVector3Array([point + Vector3(cos(k * 2.4), 0, sin(k * 2.4)) * 60.0 * sqrt(k)]))
		convoi.interface.marque(m.route[0], Jeu.JOUEUR)
		k += 1
		Sons.jouer("ordre", 0.6)
	if not selection.is_empty():
		super(point)
	selection.assign(tous)

func _minerai_sous(p: Vector3) -> Dictionary:
	for g in convoi.relief.gisements:
		if g.vu and g.stock > 0.0 and g.foreuse == null and Machine._plat(g.pos - p).length() < 42.0:
			return g
	return {}

func _unhandled_input(e: InputEvent) -> void:
	if convoi == null or surface().en_transit:
		return
	if conduite and roue().ouverte:
		roue().entree(e)
		return
	var t := Touches.action(e, Touches.ENSEMBLE if conduite == null else groupe_de(conduite))
	if Jeu.aventure and t == "base":
		convoi.interface.ouvrir_base()
		return
	if Jeu.aventure and t == "acheter":
		convoi.interface.ouvrir_achats()
		return
	if Jeu.aventure and t == "drones":
		surface().basculer_drones()
		return
	if Jeu.aventure and Touches.action(e, Touches.MACHINE) == "accoster" and (is_instance_valid(convoi.interface._accueil) or _pres_des_habitants()):
		convoi.interface.ouvrir_poste()
		return
	if t == "reparer" and surface().porteur and (conduite == null or conduite is Porteur):
		surface().porteur.basculer_reparation()
		return
	if conduite and t == "ordres":
		if not roue().ouvrir():
			convoi.message.emit("Personne à qui donner un ordre : largue une machine", Jeu.TEXTE_DOUX)
			Sons.jouer("refus", 0.5)
		return
	if conduite:
		if conduite is Porteur:
			if t == "atterrir":
				surface().remonter()
				return
		if conduite is Porteur or conduite is Giravion:
			if t in ["leurres", "paillettes"]:
				if not conduite.lacher_leurres(Leurres.Genre.FUSEES if t == "leurres" else Leurres.Genre.PAILLETTES):
					Sons.jouer("refus", 0.4)
				return
		super(e)
		return
	if a_poser and e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT:
			if surface().larguer(a_poser, point_pose):
				if not e.shift_pressed: # Maj maintenue : on en pose plusieurs
					a_poser = null
			elif refus != "":
				convoi.message.emit(refus, Jeu.ENNEMI)
			return
		if e.button_index == MOUSE_BUTTON_RIGHT:
			a_poser = null
			return
	match t:
		"atterrir":
			surface().remonter()
			return
		"haut":
			surface().porteur.changer_altitude(55.0)
			return
		"bas":
			surface().porteur.changer_altitude(-55.0)
			return
	super(e)
