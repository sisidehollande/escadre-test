## Commandes du mode Aventure : on pilote toujours son vaisseau, et on choisit la machine à utiliser.
class_name CommandesAventure
extends Commandes

func aventure() -> Aventure:
	return partie as Aventure

func _entree_conduite(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_souris += e.relative
	else:
		_touche_aventure(e, Touches.ESPACE)

func _touche_aventure(e: InputEvent, ou: int) -> void:
	var a := aventure()
	if Touches.chiffre(e) > 0:
		a.choisir_poste(Touches.chiffre(e) - 1)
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
		"payer": a.payer_bandits()
		"lancer": a.lancer_ou_apponter()
		"furtif": a.basculer_furtif()
		"leurres": leurrer(Leurres.Genre.FUSEES)
		"paillettes": leurrer(Leurres.Genre.PAILLETTES)
		"drones": a.basculer_drones()
		"changer": a.changer_de_vaisseau()
		"vue":
			if conduite:
				rendre_commandes()
			else:
				conduire(a.vaisseau)

## En vue d'ensemble, les mêmes touches marchent. Le clic droit envoie le vaisseau quelque part.
func _touche(e: InputEvent) -> void:
	var t := Touches.action(e, Touches.ESPACE)
	if t in ["recycler", "reparer", "accoster", "atterrir", "payer", "lancer", "changer", "vue", "drones"] or Touches.chiffre(e) > 0 \
			or t == "furtif" and is_instance_valid(aventure().vaisseau) and aventure().vaisseau.fiche.furtivite > 0.0:
		_touche_aventure(e, Touches.ESPACE)
	else:
		super(e)
