## Commandes du mode Aventure : on pilote toujours son vaisseau, et on choisit la machine à utiliser.
class_name CommandesAventure
extends Commandes

func aventure() -> Aventure:
	return partie as Aventure

func _entree_conduite(e: InputEvent) -> void:
	if _entree_ping(e):
		return
	if roue() and roue().ouverte:
		roue().entree(e)
		return
	if Touches.action(e, Touches.ESPACE) == "ordres":
		if not roue().ouvrir():
			partie.message.emit("Personne à qui donner un ordre : lance un vaisseau du pont" if Profil.pont() > 0 else "Tu es seul : il faut un pont d'envol et une escadre", Jeu.TEXTE_DOUX)
			Sons.jouer("refus", 0.5)
		return
	if e is InputEventMouseMotion:
		_souris += e.relative
	else:
		_touche_aventure(e, Touches.ESPACE)

## Ping : un appui court montre ce que l'on vise, un appui long ouvre la roue. Vrai si l'évènement est pris.
var _appui_ping := -1.0

func _entree_ping(e: InputEvent) -> bool:
	var rp := roue_ping()
	if rp and rp.ouverte:
		rp.entree(e)
		return true
	if Reseau.actif() and Touches.action(e, Touches.ESPACE) == "ping":
		_appui_ping = 0.0
		return true
	return false

func _tenir_ping(d: float) -> void:
	if _appui_ping < 0.0:
		return
	var rp := roue_ping()
	if partie.fini or get_tree().paused or aventure().en_descente:
		_appui_ping = -1.0
		rp.fermer()
		return
	_appui_ping += d
	if Touches.tenue("ping"):
		if _appui_ping > Pings.APPUI_LONG and not rp.ouverte and not rp.ouvrir():
			_appui_ping = -1.0
			Reseau.pings.envoyer("ici") # dit pourquoi : il n'y a pas d'allié
		if rp.ouverte and conduite:
			conduite.gachette = false
		return
	_appui_ping = -1.0
	if rp.ouverte:
		rp.valider()
	else:
		Reseau.pings.envoyer_vise()

func roue_ping() -> RoueOrdres:
	return (partie.interface as InterfaceAventure).roue_ping

func roue() -> RoueOrdres:
	return (partie.interface as InterfaceAventure).roue

## La roue reste ouverte tant que la touche est tenue. Pendant ce temps, on ne tire pas.
func _process(d: float) -> void:
	super(d)
	if partie and roue_ping():
		_tenir_ping(d)
	if partie == null or roue() == null or not roue().ouverte:
		return
	if conduite == null or partie.fini or get_tree().paused or aventure().en_descente:
		roue().fermer()
		return
	conduite.gachette = false
	if not Touches.tenue("ordres"):
		roue().valider()

func _touche_aventure(e: InputEvent, ou: int) -> void:
	var a := aventure()
	if Touches.chiffre(e) > 0:
		a.choisir_poste(Touches.chiffre(e) - 1)
		return
	if conduite and Touches.veut_piler(e, ou):
		piler()
		return
	match Touches.action(e, ou):
		"precedente": a.outil_suivant(-1)
		"suivante": a.outil_suivant(1)
		"turbo":
			if Profil.carburant <= 0.0 or not conduite or not conduite.utiliser_capacite(point_vise()):
				Sons.jouer("refus", 0.5)
		"recycler": a.recycler()
		"reparer": a.basculer_reparation()
		"accoster": a.accoster()
		"atterrir": a.descendre()
		"payer":
			if a.raid_menace > 0.0:
				a.payer_bandits()
			else:
				a.patrouilles.changer_de_camp()
		"lancer": a.lancer_ou_apponter()
		"choix_pont": a.choisir_sur_le_pont()
		"furtif": a.basculer_furtif()
		"leurres": leurrer(Leurres.Genre.FUSEES)
		"paillettes": leurrer(Leurres.Genre.PAILLETTES)
		"drones": a.basculer_drones()
		"onde": a.lancer_onde()
		"cibler", "radar", "impulsion": a.commander_radar(Touches.action(e, ou))
		"changer": a.changer_de_vaisseau()
		"vue":
			if conduite:
				rendre_commandes()
			else:
				a.piloter_la_selection()

## En vue d'ensemble, les mêmes touches marchent. Le clic droit envoie le vaisseau quelque part.
func _touche(e: InputEvent) -> void:
	if _entree_ping(e):
		return
	var t := Touches.action(e, Touches.ESPACE)
	if Touches.chiffre(e) > 0: # comme au sol : un chiffre choisit un vaisseau
		var l: Array = aventure().en_vol.values()
		if Touches.chiffre(e) <= l.size():
			choisir(l[Touches.chiffre(e) - 1], e.shift_pressed)
		return
	if t in ["recycler", "reparer", "accoster", "atterrir", "payer", "lancer", "choix_pont", "changer", "vue", "drones"] \
			or t == "furtif" and is_instance_valid(aventure().vaisseau) and aventure().vaisseau.fiche.furtivite > 0.0:
		_touche_aventure(e, Touches.ESPACE)
	else:
		super(e)

## Un géant remplit l'image : la vue d'ensemble prend du recul pour montrer aussi son escorte.
func rendre_commandes() -> void:
	var v := conduite
	super()
	if v and is_instance_valid(v):
		partie.camera.zoomer(maxf(560.0, v.demi_long * 5.0 + 300.0))

func choisir(v: Vaisseau, ajouter := false) -> void:
	if v in selection and not ajouter:
		partie.camera.aller_a(v.position)
	selectionner([v], ajouter)

## Un ordre donné ici tient jusqu'à ce qu'on reprenne le vaisseau ou qu'on le rappelle.
func ordre_aller(point: Vector3, angle := INF) -> void:
	_liberer()
	super(point, angle)

func ordre_attaquer(cible: Vaisseau) -> void:
	_liberer()
	super(cible)

func _liberer() -> void:
	for v in selection:
		for m in ["rentre", "consigne"]:
			v.remove_meta(m)
		v.set_meta("libre", true)

## Double-clic sur un de ses vaisseaux : on en prend les commandes tout de suite.
func _clic_gauche(e: InputEventMouseButton) -> void:
	if e.pressed and e.double_click:
		var v := vaisseau_sous(e.position)
		if v and v in aventure().en_vol.values():
			aventure().piloter(v)
			return
	super(e)
