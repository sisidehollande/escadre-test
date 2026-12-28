## La discussion entre joueurs (accès : Reseau.causerie). Elle s'affiche par-dessus tous les écrans : port, espace et sol.
## Une touche ouvre la ligne, Entrée envoie, Tab passe de « tous » à « équipe », Échap ferme.
class_name Causerie
extends CanvasLayer

const LONGUEUR := 160
const DUREE := 11.0
const GARDEES := 40
const VISIBLES := 6
const VISIBLES_EN_ECRIVANT := 10
const LARGE := 236.0
## On peut envoyer cinq messages de suite, puis un par seconde.
const RESERVE := 5.0

var messages: Array[Dictionary] = []   ## {texte, couleur, t}
var a_l_equipe := false
var _jetons := RESERVE
var _depuis := {}                      ## anti-abus : joueur -> jetons
var _racine: Control
var _liste: VBoxContainer
var _barre: PanelContainer
var _ligne: LineEdit
var _canal: Label
var _panneau: PanneauEchange
var _vus := -1
var _aide_dite := false

func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_racine = Control.new()
	_racine.theme = Jeu.theme_interface()
	_racine.set_anchors_preset(Control.PRESET_FULL_RECT)
	_racine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_racine)
	_liste = VBoxContainer.new()
	_liste.add_theme_constant_override("separation", 1)
	_liste.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_racine.add_child(_liste)
	_barre = PanelContainer.new()
	_barre.add_theme_stylebox_override("panel", Jeu.boite(Color(Jeu.FOND, 0.95), Jeu.JOUEUR, 2))
	_racine.add_child(_barre)
	var h := HBoxContainer.new()
	_barre.add_child(h)
	_canal = Label.new()
	h.add_child(_canal)
	_ligne = LineEdit.new()
	_ligne.max_length = LONGUEUR
	_ligne.context_menu_enabled = false
	_ligne.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for e in ["normal", "focus"]:
		_ligne.add_theme_stylebox_override(e, StyleBoxEmpty.new())
	_ligne.text_submitted.connect(func(_t: String) -> void: _valider())
	h.add_child(_ligne)
	_barre.visible = false

func ecrit() -> bool:
	return _barre.visible

func vider() -> void:
	messages.clear()
	fermer_ligne()
	fermer_panneau()

# ------------------------------------------------------------------ afficher
## Ajoute une ligne, sans rien envoyer.
func noter(texte: String, couleur: Color) -> void:
	messages.append({"texte": texte, "couleur": couleur, "t": 0.0})
	if messages.size() > GARDEES:
		messages.pop_front()
	_vus = -1

## Quelqu'un est là pour la première fois : on dit une fois comment lui parler.
func accueillir() -> void:
	if not _aide_dite:
		_aide_dite = true
		noter(Touches.texte("[{parler}] écrire   [{echanger}] échanger"), Jeu.TEXTE_DOUX)

func _process(delta: float) -> void:
	_jetons = minf(_jetons + delta, RESERVE)
	for p: int in _depuis:
		_depuis[p] = minf(_depuis[p] + delta, RESERVE + 2.0)
	for m in messages:
		m.t += delta
	var a_voir := messages.slice(-3 if is_instance_valid(_panneau) else -VISIBLES_EN_ECRIVANT) if ecrit() else messages.slice(-3 if is_instance_valid(_panneau) else -VISIBLES).filter(func(m: Dictionary) -> bool: return m.t < DUREE)
	var cle := hash([a_voir.map(func(m: Dictionary) -> int: return hash(m.texte)), ecrit(), messages.size()])
	if cle != _vus:
		_vus = cle
		_refaire(a_voir)
	for i in mini(a_voir.size(), _liste.get_child_count()):
		_liste.get_child(i).modulate.a = 1.0 if ecrit() else clampf(DUREE - a_voir[i].t, 0.0, 1.0)
	_placer()
	if is_instance_valid(_panneau) and not Reseau.actif():
		fermer_panneau()

func _refaire(l: Array) -> void:
	for e in _liste.get_children():
		_liste.remove_child(e)
		e.queue_free()
	for m: Dictionary in l:
		var p := PanelContainer.new()
		var fond := Jeu.boite(Color(Jeu.FOND, 0.86), Color.TRANSPARENT, 0)
		fond.set_border_width_all(0)
		fond.content_margin_left = 3
		fond.content_margin_right = 3
		p.add_theme_stylebox_override("panel", fond)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var t := Label.new()
		t.text = m.texte
		t.add_theme_color_override("font_color", m.couleur)
		t.add_theme_constant_override("line_spacing", 0)
		if Jeu.police_texte.get_string_size(m.texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x > LARGE - 8.0:
			t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			t.custom_minimum_size.x = LARGE - 6.0
		p.add_child(t)
		_liste.add_child(p)

## Au port, les menus occupent les côtés : on parle en bas, au milieu. Ailleurs, à gauche, entre la soute et la radio.
func _placer() -> void:
	var v := _racine.size
	var au_port := get_tree().current_scene is Hangar
	var bas := v.y - 24.0 if au_port or is_instance_valid(_panneau) else 158.0
	var x := 6.0
	if is_instance_valid(_panneau):
		x = roundf((v.x - LARGE) * 0.5)
	elif au_port:
		x = 238.0 # entre le menu et la fiche du vaisseau
	_barre.position = Vector2(x, bas)
	_barre.size = Vector2(LARGE, 0)
	_liste.reset_size()
	_liste.position = Vector2(x, bas - 2.0 - _liste.size.y)

# ------------------------------------------------------------------ écrire
func ouvrir_ligne() -> void:
	if Reseau.joueurs.is_empty():
		noter("Tu es seul dans la partie", Jeu.TEXTE_DOUX)
		return
	_barre.visible = true
	Touches.muettes = true
	_montrer_canal()
	_ligne.text = ""
	_ligne.grab_focus()
	_ligne.edit()
	_vus = -1

func fermer_ligne() -> void:
	if not ecrit():
		return
	_barre.visible = false
	_ligne.release_focus()
	Touches.muettes = false
	_vus = -1

func _montrer_canal() -> void:
	if Reseau.equipe == 0:
		a_l_equipe = false
	_canal.text = "Équipe :" if a_l_equipe else "Tous :"
	_canal.add_theme_color_override("font_color", Jeu.JOUEUR if a_l_equipe else Jeu.VERT)

func _valider() -> void:
	var t := propre(_ligne.text)
	fermer_ligne()
	if t != "":
		dire(t, a_l_equipe)

static func propre(t: String) -> String:
	var r := ""
	for c in t.strip_edges().left(LONGUEUR):
		if c.unicode_at(0) >= 32:
			r += c
	return r

func dire(t: String, equipe := false) -> void:
	if _jetons < 1.0:
		noter("Doucement : attends un instant", Jeu.TEXTE_DOUX)
		return
	_jetons -= 1.0
	for p: int in Reseau.joueurs:
		if not equipe or Reseau.allie(p):
			_message.rpc_id(p, t, equipe)
	noter("%s%s : %s" % ["[Équipe] " if equipe else "", Reseau.pseudo, t], Color.WHITE)

@rpc("any_peer", "reliable")
func _message(t: String, equipe: bool) -> void:
	var p := multiplayer.get_remote_sender_id()
	t = propre(t)
	if not Reseau.joueurs.has(p) or t == "":
		return
	_depuis[p] = float(_depuis.get(p, RESERVE + 2.0)) - 1.0
	if _depuis[p] < 0.0:
		return
	noter("%s%s : %s" % ["[Équipe] " if equipe else "", Reseau.pseudo_de(p), t], InterfaceSurface.couleur_joueur(p))
	Sons.jouer("radio", 0.4)

# ------------------------------------------------------------------ fenêtre d'échange
func ouvrir_panneau() -> void:
	if is_instance_valid(_panneau) or not Reseau.actif():
		return
	_panneau = PanneauEchange.new()
	_racine.add_child(_panneau)
	_racine.move_child(_panneau, 0)

func fermer_panneau() -> void:
	if is_instance_valid(_panneau):
		_panneau.queue_free()
		_panneau = null

func basculer_panneau() -> void:
	if is_instance_valid(_panneau):
		_panneau.quitter()
	else:
		Sons.jouer("clic")
		ouvrir_panneau()

func _input(e: InputEvent) -> void:
	if not Reseau.actif():
		return
	if ecrit():
		if e is InputEventKey and e.pressed and e.keycode in [KEY_ESCAPE, KEY_TAB]:
			get_viewport().set_input_as_handled()
			if e.keycode == KEY_ESCAPE:
				fermer_ligne()
			elif Reseau.equipe > 0:
				a_l_equipe = not a_l_equipe
				_montrer_canal()
		return
	var f := get_viewport().gui_get_focus_owner()
	if f is LineEdit or f is TextEdit: # on écrit ailleurs : nom du vaisseau, adresse
		return
	match Touches.action(e, Touches.PARTOUT):
		"parler":
			get_viewport().set_input_as_handled()
			ouvrir_ligne()
		"echanger":
			get_viewport().set_input_as_handled()
			basculer_panneau()
