## Commandes du mode Aventure : on pilote toujours son vaisseau, et on choisit la machine à utiliser.
class_name CommandesAventure
extends Commandes

func aventure() -> Aventure:
	return partie as Aventure

func _entree_conduite(e: InputEvent) -> void:
	var a := aventure()
	if e is InputEventMouseMotion:
		_souris += e.relative
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			a.outil_suivant(-1)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			a.outil_suivant(1)
	elif e is InputEventKey and e.pressed and not e.echo:
		_touche_aventure(e)

func _touche_aventure(e: InputEventKey) -> void:
	var a := aventure()
	if Jeu.chiffre(e) > 0:
		a.choisir_poste(Jeu.chiffre(e) - 1)
		return
	match e.physical_keycode:
		KEY_E:
			if Profil.carburant <= 0.0 or not conduite or not conduite.utiliser_capacite(point_vise()):
				Sons.jouer("refus", 0.5)
		KEY_R: a.recycler()
		KEY_H: a.basculer_reparation()
		KEY_F: a.accoster()
		KEY_G: a.descendre()
		KEY_P: a.payer_bandits()
		KEY_L: a.lancer_ou_apponter()
		KEY_X: a.basculer_furtif()
		KEY_T: a.basculer_drones()
		KEY_TAB: a.changer_de_vaisseau()
		KEY_V:
			if conduite:
				rendre_commandes()
			else:
				conduire(a.vaisseau)
		KEY_SEMICOLON, KEY_M:
			if e.keycode == KEY_M:
				Sons.basculer()

## En vue d'ensemble, les mêmes touches marchent. Le clic droit envoie le vaisseau quelque part.
func _touche(e: InputEventKey) -> void:
	if e.physical_keycode in [KEY_R, KEY_H, KEY_F, KEY_G, KEY_P, KEY_L, KEY_TAB, KEY_V, KEY_T] or Jeu.chiffre(e) > 0:
		_touche_aventure(e)
	elif e.physical_keycode == KEY_X and is_instance_valid(aventure().vaisseau) and aventure().vaisseau.fiche.furtivite > 0.0:
		_touche_aventure(e)
	else:
		super(e)
