## Fenêtres du jeu à plusieurs : héberger ou rejoindre, puis la liste des joueurs.
class_name Salon
extends VBoxContainer

var _nom: LineEdit
var _equipe: OptionButton
var _mode: OptionButton
var _modes: Array[String] = []
var _classe: OptionButton
var _detail: Label
var _adresse: LineEdit
var _etat: Label
var _maison: VBoxContainer
var _boutons: Array[Button] = []

func _init() -> void:
	add_theme_constant_override("separation", 5)
	custom_minimum_size.x = 330

func _ready() -> void:
	_nom = _saisie(Reseau.pseudo, 16)
	_equipe = _choix(Reseau.reglages().equipes, Reseau.equipe)
	_ranger("Ton nom", _nom).add_child(_texte("version %s" % Reseau.VERSION, Jeu.TEXTE_DOUX))
	_ranger("Équipe", _equipe)
	add_child(HSeparator.new())
	_modes = Rencontre.modes()
	_mode = _choix(_modes.map(func(m: String) -> String: return Rencontre.lire_mode(m).nom), maxi(_modes.find(Reseau.dernier_mode), 0))
	_mode.item_selected.connect(func(_i: int) -> void: _decrire())
	var l := _ranger("Ouvrir une partie", _mode)
	l.add_child(_bouton("Héberger", _heberger))
	_classe = _choix(Rencontre.CLASSES.map(func(c: Array) -> String: return c[0]), Reseau.derniere_classe)
	_ranger("Vaisseaux", _classe)
	_detail = _texte("", Jeu.TEXTE_DOUX)
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.custom_minimum_size = Vector2(330, 22)
	add_child(_detail)
	_decrire()
	add_child(HSeparator.new())
	_adresse = _saisie(Reseau.adresse, 60)
	_adresse.placeholder_text = "adresse de l'hôte"
	_adresse.text_submitted.connect(func(_t: String) -> void: _rejoindre(_adresse.text))
	l = _ranger("Rejoindre un ami", _adresse)
	l.add_child(_bouton("Rejoindre", func() -> void: _rejoindre(_adresse.text)))
	_maison = VBoxContainer.new()
	_maison.add_theme_constant_override("separation", 2)
	add_child(_maison)
	_etat = _texte("", Jeu.TEXTE_DOUX)
	_etat.custom_minimum_size.y = 22
	_etat.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_etat)
	Reseau.refuse.connect(_sur_refus)
	Reseau.accepte.connect(Jeu.lancer_multi)
	Reseau.change.connect(_montrer_maison)
	Reseau.change.connect(func() -> void:
		if Reseau.phase == Reseau.Phase.APPEL and Reseau.trouve:
			_dire("Hôte trouvé, il prépare ta place...", Jeu.VERT))
	Reseau.ecouter(true)
	_montrer_maison()

func _exit_tree() -> void:
	Reseau.ecouter(false)
	if Reseau.phase == Reseau.Phase.APPEL:
		Reseau.quitter()

func _texte(t: String, c: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_color_override("font_color", c)
	return l

func _saisie(t: String, long: int) -> LineEdit:
	var e := LineEdit.new()
	e.text = t
	e.max_length = long
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.add_theme_stylebox_override("normal", Jeu.boite(Color("05060f"), Jeu.BORD, 3))
	e.add_theme_stylebox_override("focus", Jeu.boite(Color.TRANSPARENT, Jeu.JOUEUR, 3))
	return e

func _choix(l: Array, i: int) -> OptionButton:
	var o := OptionButton.new()
	for t: String in l:
		o.add_item(t)
	o.select(clampi(i, 0, l.size() - 1))
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return o

func _ranger(t: String, c: Control) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	var l := _texte(t, Jeu.JOUEUR)
	l.custom_minimum_size.x = 92
	h.add_child(l)
	h.add_child(c)
	add_child(h)
	return h

func _bouton(t: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(76, 18)
	b.pressed.connect(action)
	_boutons.append(b)
	return b

## Ce que fait le mode choisi. La taille des vaisseaux ne sert que dans une rencontre.
func _decrire() -> void:
	var m := Rencontre.lire_mode(_modes[_mode.selected])
	_detail.text = m.description
	_classe.disabled = m.genre == DonneesMode.Genre.LIBRE
	_classe.get_parent().visible = not _classe.disabled
	_equipe.disabled = m.genre != DonneesMode.Genre.LIBRE # dans une rencontre, les équipes se font au salon

func _se_nommer() -> void:
	Reseau.pseudo = Reseau._propre(_nom.text)
	Reseau.equipe = _equipe.selected

func _dire(t: String, c: Color) -> void:
	_etat.text = t
	_etat.add_theme_color_override("font_color", c)

func _heberger() -> void:
	_se_nommer()
	Reseau.dernier_mode = _modes[_mode.selected]
	Reseau.derniere_classe = _classe.selected
	var r := Reseau.heberger(Rencontre.lire_mode(Reseau.dernier_mode).tout_debloque, Reseau.dernier_mode, _classe.selected)
	if r != "":
		_dire(r, Jeu.ENNEMI)
		Sons.jouer("refus")
		return
	Sons.jouer("achat")
	Jeu.lancer_multi()

func _rejoindre(ou: String) -> void:
	if Reseau.phase == Reseau.Phase.APPEL:
		return
	_se_nommer()
	var r := Reseau.rejoindre(ou)
	if r != "":
		_dire(r, Jeu.ENNEMI)
		Sons.jouer("refus")
		return
	_dire("Appel de %s..." % ou, Jeu.ACCENT)
	for b in _boutons:
		b.disabled = true

func _sur_refus(raison: String) -> void:
	_dire(raison, Jeu.ENNEMI)
	Sons.jouer("refus")
	for b in _boutons:
		b.disabled = false

## Parties entendues sur le réseau de la maison.
func _montrer_maison() -> void:
	for c in _maison.get_children():
		c.queue_free()
	for a: String in Reseau.trouvees:
		var t: Dictionary = Reseau.trouvees[a]
		var b := Button.new()
		b.text = "%s chez %s   %d/%d" % [t.mode if t.mode != "" else "Partie", t.pseudo, t.joueurs, t.places]
		b.disabled = t.joueurs >= t.places or t.version != Reseau.VERSION
		b.tooltip_text = "Sur ton réseau (%s)" % a if t.version == Reseau.VERSION else "Version différente du jeu"
		b.pressed.connect(_rejoindre.bind(a))
		_maison.add_child(b)

# ------------------------------------------------------------------ pendant la partie
## Qui joue, où, et l'adresse à donner aux amis.
static func liste() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.custom_minimum_size.x = 300
	var remplir := func() -> void:
		if not is_instance_valid(v) or v.is_queued_for_deletion():
			return
		for c in v.get_children():
			c.queue_free()
		_remplir(v)
	Reseau.change.connect(remplir)
	v.tree_exited.connect(func() -> void:
		if Reseau.change.is_connected(remplir):
			Reseau.change.disconnect(remplir))
	_remplir(v)
	return v

static func _remplir(v: VBoxContainer) -> void:
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 12)
	v.add_child(g)
	var ajoute := func(nom: String, equipe: int, lieu: String, n: int, c: Color) -> void:
		for x in [[nom, c], [Reseau.reglages().equipes[equipe] if equipe > 0 else "seul", Jeu.TEXTE_DOUX], [lieu, Jeu.TEXTE_DOUX], ["%d victoire%s" % [n, "s" if n > 1 else ""], Jeu.TEXTE_DOUX]]:
			var l := Label.new()
			l.text = x[0]
			l.add_theme_color_override("font_color", x[1])
			g.add_child(l)
	ajoute.call(Reseau.pseudo + " (toi)", Reseau.equipe, Reseau._lieu, Reseau.victoires, Color.WHITE)
	for p: int in Reseau.joueurs:
		var j: Variant = Reseau.joueurs[p]
		ajoute.call(j.pseudo, j.equipe, j.lieu, j.victoires, Jeu.JOUEUR if Reseau.allie(p) else Jeu.ENNEMI)
	if not Reseau.hote:
		return
	v.add_child(HSeparator.new())
	var l := Label.new()
	l.add_theme_color_override("font_color", Jeu.TEXTE_DOUX)
	var maison := Reseau.adresses_locales()
	l.text = "Pour te rejoindre depuis la maison : %s" % (maison[0] if not maison.is_empty() else "?")
	v.add_child(l)
	var h := HBoxContainer.new()
	v.add_child(h)
	var m := Label.new()
	h.add_child(m)
	if Reseau._fil_box:
		m.text = "Par internet : je demande à ta box d'ouvrir le port..."
		m.add_theme_color_override("font_color", Jeu.TEXTE_DOUX)
	elif Reseau.port_ouvert and Reseau.adresse_publique != "":
		m.text = "Par internet : %s" % Reseau.adresse_publique
		m.add_theme_color_override("font_color", Jeu.VERT)
		var b := Button.new()
		b.text = "Copier"
		b.pressed.connect(func() -> void: DisplayServer.clipboard_set(Reseau.adresse_publique))
		h.add_child(b)
	else:
		m.text = "Par internet : ouvre le port UDP %d sur ta box\n(voir « Jouer à plusieurs » dans LISEZMOI.md)" % Reseau.reglages().port
		m.add_theme_color_override("font_color", Jeu.ACCENT)
