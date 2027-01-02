## Contenu de la fenêtre Options : la vidéo, le son et les touches.
class_name Options
extends VBoxContainer

var _pages: VBoxContainer
var _onglets: Array[Button] = []
var _groupe := 0
var _attend := []            ## [action, place] : on attend une touche
var _case: Button
var _message: Label

## Ouvre la fenêtre par-dessus « racine ».
static func ouvrir(racine: Control, page := 2) -> Options:
	var o := Options.new()
	var f: Array[Control] = []
	f.append(Interface.fenetre(racine, "Options", Jeu.TEXTE, [["Fermer", func() -> void: f[0].queue_free()]], o))
	o.montrer(page)
	return o

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	custom_minimum_size = Vector2(430, 232)
	add_theme_constant_override("separation", 5)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(h)
	for i in 4:
		_onglets.append(_bouton(["Son", "Touches", "Vidéo", "Combat"][i], 90, montrer.bind(i)))
	for i in [2, 0, 1, 3]:
		h.add_child(_onglets[i])
	_pages = VBoxContainer.new()
	_pages.add_theme_constant_override("separation", 5)
	add_child(_pages)

func _bouton(t: String, l: float, f: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(l, 16)
	b.focus_mode = Control.FOCUS_NONE # sinon Espace appuierait dessus
	b.clip_text = true
	b.pressed.connect(func() -> void:
		Sons.jouer("clic")
		f.call())
	return b

func montrer(page: int) -> void:
	_annuler()
	for n in _pages.get_children():
		_pages.remove_child(n)
		n.queue_free()
	for i in _onglets.size():
		_onglets[i].add_theme_color_override("font_color", Jeu.ACCENT if i == page else Jeu.TEXTE_DOUX)
	match page:
		0: _page_son()
		1: _page_touches()
		3: _page_combat()
		_: _page_video()

# ------------------------------------------------------------------ son
func _page_son() -> void:
	_case_a_cocher(_pages, "Couper tout le son", Sons.muet, Sons.couper, "ou touche %s" % Touches.nom("son"))
	var g := GridContainer.new()
	g.columns = 3
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 6)
	_pages.add_child(g)
	for k: String in Sons.FAMILLES:
		var t := Label.new()
		t.text = "Général" if k == "General" else k
		g.add_child(t)
		var valeur := Label.new()
		valeur.custom_minimum_size.x = 34
		valeur.text = "%d %%" % roundi(Sons.curseurs[k] * 100.0)
		var c := HSlider.new()
		c.min_value = 0.0
		c.max_value = 1.0
		c.step = 0.05
		c.value = Sons.curseurs[k]
		c.custom_minimum_size = Vector2(150, 12)
		c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		c.value_changed.connect(func(v: float) -> void:
			Sons.regler(k, v)
			valeur.text = "%d %%" % roundi(v * 100.0)
			if k != "Musique":
				Sons.jouer("clic" if k == "Interface" else "explosion"))
		g.add_child(c)
		g.add_child(valeur)

# ------------------------------------------------------------------ vidéo
const DETAILS := ["Pour les machines très modestes : image 3D réduite, sans ombres ni contours.", "Sans ombres ni halos, moins d'étincelles, décor allégé.", "Ombres simples, un peu moins de détail au loin.", "Tout est affiché."]

func _page_video() -> void:
	var g := GridContainer.new()
	g.columns = 2
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 6)
	_pages.add_child(g)
	var noms := ["Automatique"]
	for n in Video.NIVEAUX:
		noms.append(n.nom)
	_liste(g, "Qualité", noms, Video.qualite, func(i: int) -> void:
		Video.regler("qualite", i)
		montrer(2))
	_liste(g, "Images par seconde", Video.LIMITES.map(func(n: int) -> String: return "Comme l'écran" if n == 0 else "%d au plus" % n), maxi(Video.LIMITES.find(Video.limite), 0), func(i: int) -> void:
		Video.regler("limite", Video.LIMITES[i]))
	var d := Label.new()
	d.text = ("Le jeu s'allège tout seul s'il ralentit. En ce moment : %s." % str(Video.niveau().nom).to_lower()) if Video.qualite == Video.AUTO else DETAILS[Video.numero()]
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d.add_theme_color_override("font_color", Jeu.TEXTE_DOUX)
	_pages.add_child(d)
	_case_a_cocher(_pages, "Plein écran", DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN, Jeu.choisir_plein_ecran, "ou touche %s" % Touches.nom("plein_ecran"))
	_case_a_cocher(_pages, "Synchronisation verticale", Video.synchro, func(oui: bool) -> void: Video.regler("synchro", oui), "évite l'image déchirée")
	_case_a_cocher(_pages, "Compteur d'images", Video.compteur, func(oui: bool) -> void: Video.regler("compteur", oui), "")

func _liste(g: Control, t: String, choix: Array, i: int, f: Callable) -> void:
	var l := Label.new()
	l.text = t
	g.add_child(l)
	var o := OptionButton.new()
	for c: String in choix:
		o.add_item(c)
	o.select(i)
	o.focus_mode = Control.FOCUS_NONE
	o.custom_minimum_size = Vector2(150, 16)
	o.item_selected.connect(func(n: int) -> void:
		Sons.jouer("clic")
		f.call(n))
	g.add_child(o)

func _case_a_cocher(v: Control, t: String, oui: bool, f: Callable, note: String) -> void:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	var etat := [oui]
	var l := Label.new()
	l.text = t
	l.custom_minimum_size.x = 150
	h.add_child(l)
	var c := [null] # une fonction garde la valeur d'une variable au moment où on l'écrit : le bouton n'existe pas encore
	var b := _bouton("Oui" if oui else "Non", 50, func() -> void:
		etat[0] = not etat[0]
		f.call(etat[0])
		c[0].text = "Oui" if etat[0] else "Non"
		c[0].add_theme_color_override("font_color", Jeu.VERT if etat[0] else Jeu.TEXTE_DOUX))
	c[0] = b
	b.add_theme_color_override("font_color", Jeu.VERT if oui else Jeu.TEXTE_DOUX)
	h.add_child(b)
	var n := Label.new()
	n.text = note
	n.custom_minimum_size.x = 130
	n.add_theme_color_override("font_color", Jeu.TEXTE_DOUX)
	h.add_child(n)

# ------------------------------------------------------------------ combat
func _page_combat() -> void:
	_case_a_cocher(_pages, "Visée assistée des canons", Balistique.assistee(), Balistique.assister, "ils tirent seuls devant la cible")

# ------------------------------------------------------------------ touches
func _page_touches() -> void:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 2)
	_pages.add_child(h)
	for i in Touches.GROUPES.size():
		var b := _bouton(Touches.GROUPES[i], 71, func() -> void:
			_groupe = i
			montrer(1))
		b.add_theme_color_override("font_color", Jeu.ACCENT if i == _groupe else Jeu.TEXTE_DOUX)
		h.add_child(b)
	var g := GridContainer.new()
	g.columns = 3
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	g.add_theme_constant_override("h_separation", 4)
	g.add_theme_constant_override("v_separation", 1)
	_pages.add_child(g)
	for id: String in Touches.ACTIONS:
		if Touches.ACTIONS[id][0] != _groupe:
			continue
		var l := Label.new()
		l.text = Touches.ACTIONS[id][1]
		l.custom_minimum_size.x = 210
		l.add_theme_color_override("font_color", Jeu.TEXTE)
		g.add_child(l)
		for place in 2:
			var c: int = Touches.touches_de(id)[place]
			var b := _bouton(Touches.nom_touche(c) if c != 0 else "-", 100, Callable())
			b.custom_minimum_size.y = 15
			var vide: bool = c == 0 and Touches.touches_de(id) == [0, 0]
			b.add_theme_color_override("font_color", Jeu.ENNEMI if vide else (Jeu.ACCENT if c != Touches.d_origine(id)[place] else (Jeu.TEXTE if c != 0 else Jeu.TEXTE_DOUX)))
			for s in b.pressed.get_connections():
				b.pressed.disconnect(s.callable)
			b.pressed.connect(_attendre.bind(id, place, b))
			g.add_child(b)
	var bas := HBoxContainer.new()
	bas.alignment = BoxContainer.ALIGNMENT_CENTER
	if _groupe == 0:
		_case_a_cocher(_pages, "Freiner tout seul sans les gaz", Touches.assistance, Touches.choisir_assistance, "dans l'espace")
	_message = Label.new()
	_message.custom_minimum_size = Vector2(286, 0)
	_message.add_theme_color_override("font_color", Jeu.TEXTE_DOUX)
	bas.add_child(_message)
	bas.add_child(_bouton("Tout remettre", 130, func() -> void:
		Touches.tout_remettre()
		montrer(1)
		_message.text = "Touches d'origine"))
	_pages.add_child(bas)

func _attendre(id: String, place: int, b: Button) -> void:
	Sons.jouer("clic")
	_annuler()
	_attend = [id, place]
	_case = b
	b.text = "Appuie..."
	b.add_theme_color_override("font_color", Jeu.VERT)
	b.add_theme_color_override("font_hover_color", Jeu.VERT)
	_message.text = "Échap : annuler   Suppr : vider"

func _annuler() -> void:
	if _attend.is_empty():
		return
	var c: int = Touches.touches_de(_attend[0])[_attend[1]]
	_attend = []
	if is_instance_valid(_case):
		_case.text = Touches.nom_touche(c) if c != 0 else "-"
		_case.remove_theme_color_override("font_hover_color")
		_case.add_theme_color_override("font_color", Jeu.TEXTE)
	if is_instance_valid(_message):
		_message.text = ""

func _input(e: InputEvent) -> void:
	if _attend.is_empty():
		if e.is_action_pressed("ui_cancel"): # Échap ferme d'abord cette fenêtre
			get_viewport().set_input_as_handled()
			_voile().queue_free()
		return
	if e is InputEventKey: # aucune touche ne passe au jeu pendant ce temps
		get_viewport().set_input_as_handled()
	var c := Touches.code(e)
	if c == 0:
		return
	if c == -1 and not _case.get_global_rect().has_point(_case.get_global_mouse_position()): # un clic ailleurs annule
		_annuler()
		return
	get_viewport().set_input_as_handled()
	if c == KEY_ESCAPE:
		_annuler()
		return
	var id: String = _attend[0]
	if not Touches._acceptee(id, c):
		_message.text = "La molette ne peut pas être tenue"
		Sons.jouer("refus", 0.5)
		return
	var echanges := Touches.poser(id, _attend[1], 0 if c == KEY_DELETE else c)
	_attend = []
	Sons.jouer("achat", 0.6)
	montrer(1)
	if not echanges.is_empty():
		_message.text = "   ".join(echanges.map(func(a: String) -> String:
			return "%s : %s" % [Touches.ACTIONS[a][1], Touches.nom(a) if Touches.touches_de(a) != [0, 0] else "aucune touche"]))
		_message.add_theme_color_override("font_color", Jeu.ACCENT)

func _voile() -> Node:
	var n: Node = self
	while not n is ColorRect:
		n = n.get_parent()
	return n
