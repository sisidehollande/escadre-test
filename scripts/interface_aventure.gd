## Affichage du mode Aventure : réserves, machines, soute, alertes.
class_name InterfaceAventure
extends Interface

var _credits: Label
var _etat: Label
var _alerte: Label
var _invite: Label
var roue: RoueOrdres
var roue_ping: RoueOrdres
var _resultat: Control
var _carte: PanelContainer

func aventure() -> Aventure:
	return partie as Aventure

func installer(p: Partie) -> void:
	partie = p
	_racine = Control.new()
	_racine.theme = Jeu.theme_interface()
	_racine.set_anchors_preset(Control.PRESET_FULL_RECT)
	_racine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_racine)
	_surcouche = SurcoucheAventure.new()
	_surcouche.partie = p
	_racine.add_child(_surcouche)

	var haut := VBoxContainer.new()
	haut.add_theme_constant_override("separation", 1)
	haut.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_racine.add_child(haut)
	haut.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 5)
	_alerte = _label("", Jeu.ENNEMI, true)
	_etat = _label("", Jeu.TEXTE_DOUX)
	_messages = VBoxContainer.new()
	_messages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_messages.add_theme_constant_override("separation", 1)
	for l in [_alerte, _etat]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		haut.add_child(l)
	haut.add_child(_messages)
	_invite = _label("", Jeu.ACCENT)
	_invite.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_racine.add_child(_invite)
	_invite.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_invite.anchor_top = 0.5
	_invite.anchor_bottom = 0.5
	_invite.offset_left = -160
	_invite.offset_right = 160
	_invite.offset_top = 46
	_invite.offset_bottom = 70

	_credits = _label("", Jeu.ACCENT, true)
	_credits.position = Vector2(8, 4)
	_racine.add_child(_credits)
	_carte = PanelContainer.new()
	_carte.add_theme_stylebox_override("panel", Jeu.boite(Jeu.FOND, Jeu.BORD, 2))
	var m := Minicarte.new()
	m.partie = p
	_carte.add_child(m)
	_racine.add_child(_carte)
	_carte.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 4)
	_carte.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	roue = RoueOrdres.new()
	roue.consignes = aventure().consignes
	_racine.add_child(roue)
	roue_ping = RoueOrdres.new()
	roue_ping.consignes = Reseau.pings
	_racine.add_child(roue_ping)
	Reseau.rencontre.interrompue.connect(_hote_parti)
	var f := FichesEscadre.new()
	f.a = aventure()
	_racine.add_child(f)
	_creer_curseurs()
	p.message.connect(afficher_message)

func _process(_d: float) -> void:
	if partie == null:
		return
	var a := aventure()
	if a.arene:
		_suivre_rencontre(a)
		return
	_credits.text = Profil.texte_credits()
	_carte.modulate = Color(1, 1, 1, randf_range(0.05, 0.35)) if a.evenement == Aventure.Evenement.IONIQUE else Color.WHITE
	_etat.text = ""
	_alerte.text = Touches.texte("Pause   [{pause}] reprendre") if get_tree().paused and not _menu else ""
	if a.fini:
		_invite.text = ""
		return
	if a.raid_menace > 0.0 and Profil.charge() >= 6:
		_alerte.text = "Bandits" if a.commandes.conduite else Touches.texte("Bandits : [{payer}] payer   %d s") % ceili(a.raid_menace)
	elif a.alerte_eruption > 0.0:
		_alerte.text = "Éruption solaire dans %d s" % ceili(a.alerte_eruption)
	elif a.evenement == Aventure.Evenement.ERUPTION:
		_alerte.text = "Éruption solaire   %d s" % ceili(a.reste_evenement)
	elif a.evenement == Aventure.Evenement.IONIQUE:
		_alerte.text = "Orage ionique   %d s" % ceili(a.reste_evenement)
	_invite.text = _texte_invite(a)
	_invite.add_theme_color_override("font_color", Jeu.ACCENT)
	if a.alerte_eruption > 0.0 or a.evenement == Aventure.Evenement.ERUPTION:
		_invite.text = "À l'abri" if a.a_l_abri else "Exposé au soleil"
		_invite.add_theme_color_override("font_color", Jeu.VERT if a.a_l_abri else Jeu.ENNEMI)

# ------------------------------------------------------------------ rencontres
func _suivre_rencontre(a: Aventure) -> void:
	_credits.text = ""
	_alerte.text = " " # la place du bandeau, dessiné par la surcouche
	_etat.text = ""
	_invite.text = ""
	if Reseau.rencontre.en_jeu() and is_instance_valid(a.observe) and a.observe.jumeau:
		_etat.text = Touches.texte("Tu suis %s   [{changer}] suivant") % Reseau.pseudo_de(a.observe.jumeau.peer)

func fermer_resultat() -> void:
	if _resultat:
		_resultat.queue_free()
		_resultat = null
	if _menu:
		_fermer_menu()

func resultat() -> void:
	var r := Reseau.rencontre
	if _menu:
		_fermer_menu()
	var gagne := r.gagnants == Reseau.equipe if r.gagnants > 0 else false
	Sons.jouer("victoire" if gagne else "defaite")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	var l := _label(PanneauRencontre.resultat(r), Jeu.TEXTE)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	v.add_child(PanneauRencontre.tableau(r))
	_resultat = fenetre(_racine, "Victoire" if gagne else ("Égalité" if r.gagnants == 0 else "Défaite"), Jeu.VERT if gagne else (Jeu.ACCENT if r.gagnants == 0 else Jeu.ENNEMI),
		[["Retour au salon", _rentrer], ["Quitter la partie", Jeu.retour_menu]], v)

func _hote_parti() -> void:
	if not is_inside_tree() or not aventure().arene:
		return
	fermer_resultat()
	aventure().rendre_profil()
	aventure().fini = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_resultat = fenetre(_racine, "Partie terminée", Jeu.ACCENT, [["Menu principal", Jeu.retour_menu]], _label("L'hôte a quitté la partie.", Jeu.TEXTE_DOUX))

func _texte_invite(a: Aventure) -> String:
	if not is_instance_valid(a.vaisseau) or not a.vaisseau.vivant:
		return ""
	var c := a.comptoir_proche()
	if not c.is_empty():
		return Touches.texte("[{accoster}] Accoster à %s") % c.fiche.nom
	var p := a.terrain.planete_sous(a.vaisseau.position)
	if not p.is_empty():
		return Touches.texte("[{atterrir}] Descendre sur %s") % p.fiche.nom
	return ""

func naufrage(cause: String) -> void:
	Sons.jouer("defaite")
	_menu = fenetre(_racine, "Vaisseau perdu", Jeu.ENNEMI, [["Retour au port", _rentrer], ["Menu principal", Jeu.retour_menu]],
		_label(cause + "\nTa capsule rentre à Port Brumaire. Le chantier reconstruit ton vaisseau.\n" + ("Ta cargaison dérive là où tu es tombé." if Profil.multi else ("La cargaison est perdue." if Profil.illimites else "La cargaison est perdue, et 20 % de tes crédits aussi.")), Jeu.TEXTE_DOUX))

func _rentrer() -> void:
	get_tree().paused = false
	Jeu.oublier()
	get_tree().change_scene_to_file("res://scenes/hangar.tscn")

func _unhandled_input(e: InputEvent) -> void:
	var a := aventure()
	if a and a.arene and is_instance_valid(a.observe) and not _menu and not _resultat: # éliminé : la souris tourne autour de l'allié suivi
		if e is InputEventMouseMotion:
			a.souris_vue(e.relative)
		elif Touches.action(e, Touches.ESPACE) in ["changer", "tirer"]:
			a.observer_suivant()
			return
	if partie and Touches.action(e, Touches.PARTOUT) == "fiche":
		basculer_fiche()
		return
	if e.is_action_pressed("ui_cancel") and partie and (not partie.fini or a.arene) and not partie.en_descente and not _resultat:
		if _menu:
			_fermer_menu()
		else:
			Jeu.suspendre(true)
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			if Reseau.actif():
				_menu = fenetre(_racine, "Partie à plusieurs", Jeu.TEXTE, [["Reprendre", _fermer_menu], ["Commandes", _montrer_aide], ["Quitter la partie", Jeu.retour_menu]], Salon.liste())
				Jeu.bouton_options(_menu)
				return
			_menu = fenetre(_racine, "Pause", Jeu.TEXTE, [["Reprendre", _fermer_menu], ["Menu principal (reprise au dernier habitat)", Jeu.retour_menu]], MenuPrincipal.tableau_aide(MenuPrincipal.AIDE_AVENTURE))
			Jeu.bouton_options(_menu)

## Touche « fiche » : l'état complet du vaisseau que l'on pilote. Le jeu s'arrête, sauf à plusieurs.
func basculer_fiche() -> void:
	if _menu:
		if _menu is FicheVaisseau:
			_fermer_menu()
		return
	var a := aventure()
	if a.fini or a.en_descente or not is_instance_valid(a.vaisseau) or not a.vaisseau.vivant or _resultat:
		return
	var f := FicheVaisseau.new()
	f.releve = _relever
	f.fermer = _fermer_menu
	f.reparer = a.basculer_reparation
	_menu = f
	_racine.add_child(f)
	Jeu.suspendre(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sons.jouer("clic")

func _relever() -> Dictionary:
	var a := aventure()
	if not is_instance_valid(a.vaisseau) or not a.vaisseau.vivant:
		return {}
	var d := FicheVaisseau.d_un_vaisseau(a.vaisseau, Profil.flotte[a.vaisseau.get_meta("numero")].plan, a.vaisseau == a.principal)
	if a.vaisseau == a.principal:
		for i in a.escadre():
			var dehors: bool = a.en_vol.has(i)
			d.a_bord.append([Profil.flotte[i].plan.nom, "en vol" if dehors else "à quai", Jeu.JOUEUR if dehors else Jeu.TEXTE_DOUX])
	return d

func _montrer_aide() -> void:
	_menu.queue_free()
	_menu = fenetre(_racine, "Commandes", Jeu.TEXTE, [["Reprendre", _fermer_menu]], MenuPrincipal.tableau_aide(MenuPrincipal.AIDE_AVENTURE))

func _fermer_menu() -> void:
	super()
	if partie.commandes.conduite or is_instance_valid(aventure().observe):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
