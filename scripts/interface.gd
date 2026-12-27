## Interface de jeu : ressources, objectif, sélection, achats, pause et fin de partie.
class_name Interface
extends CanvasLayer

const NOMS_CAPACITES := {
	DonneesVaisseau.Capacite.LANCE: "Lance",
	DonneesVaisseau.Capacite.BOUCLIER: "Bouclier",
	DonneesVaisseau.Capacite.POSTCOMBUSTION: "Turbo",
	DonneesVaisseau.Capacite.SALVE: "Salve",
}

var partie: Partie
var _racine: Control
var _surcouche: Surcouche
var _ferraille: Label
var _flotte: Label
var _objectif: Label
var _assaut: Label
var _pause: Label
var _messages: VBoxContainer
var _cartes: HFlowContainer
var _capacite: Button
var _descendre: Button
var _conduire: Button
var _au_volant := false
var _bas: Array[Control] = []
var _altitude: VBoxContainer
var _achats: VBoxContainer
var _boutons: Array[Dictionary] = []
var _menu: Control
var _curseurs: Array[ImageTexture] = []
var _curseur := -1

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS

func installer(p: Partie) -> void:
	partie = p
	_racine = Control.new()
	_racine.theme = Jeu.theme_interface()
	_racine.set_anchors_preset(Control.PRESET_FULL_RECT)
	_racine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_racine)
	_surcouche = Surcouche.new()
	_surcouche.partie = p
	_racine.add_child(_surcouche)
	_creer_haut()
	_creer_bas()
	_creer_achats()
	_creer_curseurs()
	p.message.connect(afficher_message)
	p.terminee.connect(_fin)
	p.commandes.selection_changee.connect(_maj_selection)

func _label(texte: String, c: Color, titre := false) -> Label:
	var l := Label.new()
	l.text = texte
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_shadow_color", Jeu.FOND)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if titre:
		l.add_theme_font_override("font", Jeu.police_titre)
		l.add_theme_font_size_override("font_size", 18)
	return l

func _panneau(preset: Control.LayoutPreset, marge := 4) -> PanelContainer:
	var p := PanelContainer.new()
	_racine.add_child(p)
	p.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, marge)
	p.grow_horizontal = [Control.GROW_DIRECTION_END, Control.GROW_DIRECTION_BEGIN][int(preset in [Control.PRESET_TOP_RIGHT, Control.PRESET_BOTTOM_RIGHT])]
	p.grow_vertical = [Control.GROW_DIRECTION_END, Control.GROW_DIRECTION_BEGIN][int(preset in [Control.PRESET_BOTTOM_LEFT, Control.PRESET_BOTTOM_RIGHT])]
	return p

func _creer_haut() -> void:
	var p := _panneau(Control.PRESET_TOP_LEFT)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	p.add_child(v)
	_ferraille = _label("0", Jeu.ACCENT, true)
	v.add_child(_ferraille)
	_flotte = _label("", Jeu.TEXTE_DOUX)
	v.add_child(_flotte)

	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 1)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_racine.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 5)
	_objectif = _label("", Jeu.TEXTE)
	_assaut = _label("", Jeu.TEXTE_DOUX)
	_pause = _label("PAUSE TACTIQUE - donne tes ordres", Jeu.ACCENT)
	_messages = VBoxContainer.new()
	_messages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_messages.add_theme_constant_override("separation", 1)
	for l in [_objectif, _assaut, _pause]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c.add_child(l)
	c.add_child(_messages)

func _creer_bas() -> void:
	var p := _panneau(Control.PRESET_BOTTOM_LEFT)
	p.add_theme_stylebox_override("panel", Jeu.boite(Jeu.FOND, Jeu.BORD, 2))
	var m := Minicarte.new()
	m.partie = partie
	p.add_child(m)

	_bas.append(p)
	var h := HBoxContainer.new()
	_bas.append(h)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 3)
	_racine.add_child(h)
	h.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 4)
	h.offset_left = 106
	h.offset_right = -118
	h.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_altitude = VBoxContainer.new()
	_altitude.add_theme_constant_override("separation", 2)
	_altitude.size_flags_vertical = Control.SIZE_SHRINK_END
	for a in [["[{haut}] +", 100.0, "Monter. Tirer d'en haut fait 20 % de dégâts en plus."], ["[{bas}] -", -100.0, "Descendre."]]:
		var b := Button.new()
		Touches.ecrire(b, a[0])
		b.tooltip_text = a[2]
		b.custom_minimum_size = Vector2(38, 15)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(partie.commandes.changer_altitude.bind(a[1]))
		_altitude.add_child(b)
	h.add_child(_altitude)
	_descendre = Button.new()
	Touches.ecrire(_descendre, "[{atterrir}] Descendre")
	_descendre.tooltip_text = "Plonge vers la planète avec le premier vaisseau sélectionné.\nLe temps s'arrête en orbite pendant que tu es au sol."
	_descendre.focus_mode = Control.FOCUS_NONE
	_descendre.pressed.connect(partie.descendre)
	_racine.add_child(_descendre)
	_descendre.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_descendre.offset_left = -108
	_descendre.offset_right = -4
	_descendre.offset_top = 4
	_descendre.offset_bottom = 34
	_conduire = Button.new()
	Touches.ecrire(_conduire, "[{vue}] Conduire")
	_conduire.tooltip_text = "Pilote toi-même le premier vaisseau sélectionné, à la souris.\nViser : souris.  Avancer : clic droit.  Capacité : clic gauche."
	_conduire.focus_mode = Control.FOCUS_NONE
	_conduire.pressed.connect(func() -> void: partie.commandes.conduire(partie.commandes.selection[0]))
	_racine.add_child(_conduire)
	_conduire.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_conduire.offset_left = -108
	_conduire.offset_right = -4
	_conduire.offset_top = 37
	_conduire.offset_bottom = 55
	_capacite = Button.new()
	_capacite.custom_minimum_size = Vector2(62, 32)
	_capacite.focus_mode = Control.FOCUS_NONE
	_capacite.size_flags_vertical = Control.SIZE_SHRINK_END
	_capacite.pressed.connect(partie.commandes.utiliser_capacites)
	h.add_child(_capacite)
	_cartes = HFlowContainer.new()
	_cartes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cartes.size_flags_vertical = Control.SIZE_SHRINK_END
	_cartes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cartes.add_theme_constant_override("h_separation", 2)
	_cartes.add_theme_constant_override("v_separation", 2)
	h.add_child(_cartes)

func _creer_achats() -> void:
	var p := _panneau(Control.PRESET_BOTTOM_RIGHT)
	_bas.append(p)
	_achats = VBoxContainer.new()
	_achats.add_theme_constant_override("separation", 1)
	p.add_child(_achats)
	if not partie.solo:
		_achats.add_child(_label("Renforts", Jeu.JOUEUR))
		for f: DonneesVaisseau in Jeu.charger_fiches(Jeu.DOSSIER_VAISSEAUX):
			if f.cout > 0:
				_ligne_achat(f.nom, f.description, func() -> int: return f.cout, partie.acheter_renfort.bind(f))
	_achats.add_child(_label("Améliorations", Jeu.JOUEUR))
	for a: DonneesAmelioration in Jeu.charger_fiches(Jeu.DOSSIER_AMELIORATIONS):
		_ligne_achat(a.nom, a.description, partie.prix.bind(a), partie.acheter_amelioration.bind(a))

func _ligne_achat(nom: String, description: String, prix: Callable, action: Callable) -> void:
	var b := Button.new()
	b.text = nom
	b.tooltip_text = description
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(104, 14)
	b.pressed.connect(action)
	var l := _label("", Jeu.ACCENT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	b.add_child(l)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.offset_right = -4
	_achats.add_child(b)
	_boutons.append({"b": b, "l": l, "prix": prix})

func _process(_d: float) -> void:
	if partie == null:
		return
	_ferraille.text = "%d ferraille" % partie.ferraille
	_flotte.text = "Flotte %d/%d" % [partie.flottes[0].size(), 1 if partie.solo else partie.secteur.taille_max_flotte]
	if partie.boss_appele:
		_objectif.text = "Détruis le Léviathan"
		_assaut.text = ""
	elif partie.nids.is_empty():
		_objectif.text = "Quelque chose approche..."
		_assaut.text = ""
	else:
		_objectif.text = "Nids détruits %d/%d" % [partie.secteur.nombre_nids - partie.nids.size(), partie.secteur.nombre_nids]
		var s := int(maxf(partie.prochain_assaut, 0.0))
		_assaut.text = "Prochain assaut %d:%02d" % [s / 60, s % 60]
		_assaut.add_theme_color_override("font_color", Jeu.ENNEMI if s < 10 else Jeu.TEXTE_DOUX)
	_pause.visible = get_tree().paused and _menu == null
	for b in _boutons:
		var prix: int = b.prix.call()
		b.l.text = str(prix)
		b.b.disabled = partie.ferraille < prix
		b.l.add_theme_color_override("font_color", Color("5c6b83") if b.b.disabled else Jeu.ACCENT)
	_maj_capacite()
	var sel := partie.commandes.selection
	var volant := partie.commandes.conduite != null
	if volant != _au_volant:
		_au_volant = volant
		for c in _bas:
			c.visible = not volant
	_conduire.visible = not volant and not sel.is_empty()
	_descendre.disabled = partie.refus_descente(sel[0] if not sel.is_empty() else null) != ""
	_descendre.text = Touches.texte("[{atterrir}] Descendre\n%s") % ("sur une planète" if _descendre.disabled else partie.terrain.planete_sous(sel[0].position).fiche.nom)

## Masque tout pendant les trajets vers la planète.
func cacher(oui: bool) -> void:
	_racine.visible = not oui

func _maj_selection() -> void:
	for c in _cartes.get_children():
		c.queue_free()
	for v in partie.commandes.selection:
		_cartes.add_child(CarteVaisseau.new(v, partie))

func _maj_capacite() -> void:
	var noms := []
	var prets := 0
	var attente := INF
	for v in partie.commandes.selection:
		if is_instance_valid(v) and v.fiche.capacite != DonneesVaisseau.Capacite.AUCUNE:
			var n: String = NOMS_CAPACITES[v.fiche.capacite]
			if not n in noms:
				noms.append(n)
			if v.capacite_prete():
				prets += 1
			attente = minf(attente, v.recharge)
	_altitude.visible = not partie.commandes.selection.is_empty()
	_capacite.visible = not noms.is_empty()
	_capacite.disabled = prets == 0
	_capacite.text = Touches.texte("[{turbo}] %s\n%s") % [noms[0] if noms.size() == 1 else "Tout", "Prêt" if prets > 0 else "%d s" % ceili(attente)] if not noms.is_empty() else ""
	_capacite.tooltip_text = "Vise avec la souris, puis appuie sur E.\n" + ", ".join(noms)

# ------------------------------------------------------------------ messages
func afficher_message(texte: String, c: Color) -> void:
	var l := _label(texte, c)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_messages.add_child(l)
	while _messages.get_child_count() > 4:
		var vieux := _messages.get_child(0)
		_messages.remove_child(vieux)
		vieux.queue_free()
	var t := l.create_tween()
	t.tween_interval(4.5)
	t.tween_property(l, "modulate:a", 0.0, 0.6)
	t.tween_callback(l.queue_free)

func annoncer_choc(part: float) -> void:
	_surcouche.choc = {"part": part, "t": partie.temps}

func texte_flottant(t: String, ou: Vector3, c: Color) -> void:
	_surcouche.texte(t, ou, c)

func marque(p: Vector3, c: Color) -> void:
	_surcouche.marque(p, c)

# ------------------------------------------------------------------ menus
func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel") and partie and partie.commandes.conduite:
		partie.commandes.rendre_commandes()
		return
	if e.is_action_pressed("ui_cancel") and partie and not partie.fini and not partie.en_descente:
		if _menu:
			_fermer_menu()
		else:
			Jeu.suspendre(true)
			_ouvrir_menu("Pause", Jeu.TEXTE, [["Reprendre", _fermer_menu], ["Recommencer", Jeu.lancer.bind(partie.solo)], ["Menu principal", Jeu.retour_menu]])

func _fermer_menu() -> void:
	if _menu:
		_menu.queue_free()
		_menu = null
	get_tree().paused = false

func _fin(victoire: bool) -> void:
	Sons.jouer("victoire" if victoire else "defaite")
	var t := int(partie.temps)
	var suite := [["Mission du convoi", Jeu.lancer_sol]] if victoire else []
	_ouvrir_menu("Orbite libérée" if victoire else "Flotte perdue", Jeu.VERT if victoire else Jeu.ENNEMI,
		suite + [["Rejouer", Jeu.lancer.bind(partie.solo)], ["Menu principal", Jeu.retour_menu]],
		"Temps  %d:%02d\nEnnemis détruits  %d" % [t / 60, t % 60, partie.victimes])

func _ouvrir_menu(titre: String, c: Color, boutons: Array, texte := "") -> void:
	_menu = fenetre(_racine, titre, c, boutons, MenuPrincipal.tableau_aide(MenuPrincipal.AIDE) if texte == "" else _label(texte, Jeu.TEXTE_DOUX))
	Jeu.bouton_options(_menu)

## Fenêtre au centre de l'écran, avec un titre, un contenu et des boutons. Sert aussi à la mission au sol.
static func fenetre(racine: Control, titre: String, c: Color, boutons: Array, contenu: Control) -> Control:
	var voile := ColorRect.new()
	voile.color = Color("05060f", 0.6)
	voile.set_anchors_preset(Control.PRESET_FULL_RECT)
	racine.add_child(voile)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	voile.add_child(centre)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Jeu.boite(Jeu.FOND, c, 10))
	centre.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	var t := Label.new()
	t.text = titre
	t.add_theme_color_override("font_color", c)
	t.add_theme_font_override("font", Jeu.police_titre)
	t.add_theme_font_size_override("font_size", 18)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	v.add_child(contenu)
	for b in boutons:
		var n := Button.new()
		n.text = b[0]
		n.custom_minimum_size = Vector2(170, 18)
		n.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		n.pressed.connect(b[1])
		v.add_child(n)
	return voile

# ------------------------------------------------------------------ curseur en pixels
func _creer_curseurs() -> void:
	var dessins := [
		["#.........", "##........", "#o#.......", "#oo#......", "#ooo#.....", "#oooo#....", "#ooooo#...", "#oooooo#..", "#ooo####..", "#o##......", "##........", "#........."],
		["...##.##...", ".##.....##.", ".#.......#.", "#....o....#", "#....o....#", "...ooooo...", "#....o....#", "#....o....#", ".#.......#.", ".##.....##.", "...##.##..."],
	]
	for i in 2:
		var d: Array = dessins[i]
		var img := Image.create_empty(d[0].length(), d.size(), false, Image.FORMAT_RGBA8)
		for y in d.size():
			for x in d[y].length():
				if d[y][x] == "#":
					img.set_pixel(x, y, Jeu.FOND if i == 0 else Jeu.ENNEMI)
				elif d[y][x] == "o":
					img.set_pixel(x, y, Jeu.TEXTE if i == 0 else Color.WHITE)
		img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
		_curseurs.append(ImageTexture.create_from_image(img))
	curseur_attaque(false)

func curseur_attaque(oui: bool) -> void:
	var i := int(oui)
	if i != _curseur and _curseurs.size() == 2:
		_curseur = i
		Input.set_custom_mouse_cursor(_curseurs[i], Input.CURSOR_ARROW, Vector2(11, 11) if oui else Vector2.ZERO)

func _exit_tree() -> void:
	Input.set_custom_mouse_cursor(null)
