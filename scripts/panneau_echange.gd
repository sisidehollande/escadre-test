## Fenêtre des échanges : d'abord les joueurs présents, puis les deux offres côte à côte. La logique est dans echanges.gd.
class_name PanneauEchange
extends Control

const GENRES := [["m", "Matières"], ["p", "Pièces"], ["v", "Machines"]]

var _haut: VBoxContainer          ## refait à chaque changement
var _bas: VBoxContainer           ## nos réserves : on ne refait que ce qui change, la liste peut être longue
var _rangs: Array[Dictionary] = [] ## {cle, reste, boutons}
var _liste_vue := ""
var _genre := "m"
var _souris := Input.MOUSE_MODE_VISIBLE
var _defile := 0
var _rouleau: ScrollContainer
var _attente := 0.0
var _signature := ""

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_souris = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Touches.bloquees = true
	var voile := ColorRect.new()
	voile.color = Color("05060f", 0.4)
	voile.set_anchors_preset(Control.PRESET_FULL_RECT)
	voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(voile)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Jeu.boite(Color(Jeu.FOND, 0.97), Jeu.ACCENT, 7))
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.offset_top = 8
	p.custom_minimum_size = Vector2(540, 0)
	add_child(p)
	var tout := VBoxContainer.new()
	tout.add_theme_constant_override("separation", 4)
	p.add_child(tout)
	_haut = VBoxContainer.new()
	_haut.add_theme_constant_override("separation", 4)
	tout.add_child(_haut)
	_bas = VBoxContainer.new()
	_bas.add_theme_constant_override("separation", 4)
	tout.add_child(_bas)
	_ech().change.connect(refaire)
	Reseau.change.connect(refaire)
	refaire()

func _exit_tree() -> void:
	Touches.bloquees = false
	var s: Variant = get_tree().current_scene
	if _souris == Input.MOUSE_MODE_CAPTURED and is_instance_valid(s) and (s is Partie or s is Convoi) and s.commandes.conduite: # il pilote toujours
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _ech() -> Echanges:
	return Reseau.echanges

## Fermer la fenêtre ferme aussi l'échange en cours.
func quitter() -> void:
	_ech().fermer()
	if not _ech().ouvert(): # sinon, il attend la réponse de l'autre
		Reseau.causerie.fermer_panneau()

func _process(delta: float) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		_souris = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_attente -= delta
	if _attente <= 0.0: # les distances et la soute changent toutes seules
		_attente = 0.5
		if _etat() != _signature:
			refaire()

func _etat() -> String:
	var l := []
	for p: int in Reseau.joueurs:
		l.append([p, _ech().refus(p)])
	return str([l, Profil.charge(), _ech().refus_accord() if _ech().ouvert() else "", Profil.cale.size()])

func _input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel") and not Reseau.causerie.ecrit():
		get_viewport().set_input_as_handled()
		quitter()

# ------------------------------------------------------------------ morceaux
func _label(p: Control, t: String, c: Color, large := 0.0, droite := false) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_color_override("font_color", c)
	if large > 0.0:
		l.custom_minimum_size.x = large
		l.clip_text = true
		l.tooltip_text = t
	if droite:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	p.add_child(l)
	return l

func _bouton(p: Control, t: String, large: float, action: Callable, c := Jeu.TEXTE) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(large, 15)
	b.add_theme_color_override("font_color", c)
	b.pressed.connect(func() -> void:
		Sons.jouer("clic", 0.5)
		action.call())
	p.add_child(b)
	return b

func _rang(p: Control) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	p.add_child(h)
	return h

func _espace(p: Control) -> void:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_child(c)

func refaire() -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_signature = _etat()
	if is_instance_valid(_rouleau):
		_defile = _rouleau.scroll_vertical
	for e in _haut.get_children():
		_haut.remove_child(e)
		e.queue_free()
	if _ech().ouvert():
		_echange()
	else:
		_joueurs()
	_maj_reserves()

# ------------------------------------------------------------------ choisir quelqu'un
func _joueurs() -> void:
	var h := _rang(_haut)
	_label(h, "Échanger avec un joueur", Jeu.ACCENT)
	_espace(h)
	_bouton(h, Touches.texte("Fermer ({echanger})"), 90, quitter)
	if Reseau.joueurs.is_empty():
		_label(_haut, "Personne d'autre dans la partie.", Jeu.TEXTE_DOUX)
	for p: int in Reseau.joueurs:
		var r := _rang(_haut)
		_label(r, Reseau.pseudo_de(p), InterfaceSurface.couleur_joueur(p), 110)
		var non := _ech().refus(p)
		_label(r, non if non != "" else ("te propose un échange" if _ech().invites.has(p) else str(Reseau.joueurs[p].lieu)), Jeu.ACCENT if _ech().invites.has(p) and non == "" else Jeu.TEXTE_DOUX, 270)
		_espace(r)
		if _ech().invites.has(p):
			_bouton(r, "Refuser", 54, _ech().refuser_invitation.bind(p))
			_bouton(r, "Accepter", 64, _ech().accepter_invitation.bind(p), Jeu.VERT).disabled = non != ""
		else:
			var attend := _ech().demande == p
			_bouton(r, "En attente..." if attend else "Proposer", 78, _ech().proposer.bind(p)).disabled = non != "" or attend

# ------------------------------------------------------------------ les deux offres
func _echange() -> void:
	var e := _ech()
	var lui := Reseau.pseudo_de(e.avec)
	var h := _rang(_haut)
	_label(h, "Échange avec %s" % lui, Jeu.ACCENT)
	_espace(h)
	_bouton(h, Touches.texte("Fermer ({echanger})"), 90, quitter)
	var c := _rang(_haut)
	c.add_theme_constant_override("separation", 8)
	_offre(c, "Tu donnes", e.a_moi, e.ok_moi, true)
	_offre(c, "%s donne" % lui, e.a_lui, e.ok_lui, false)
	# l'accord
	var a := _rang(_haut)
	var non := e.refus_accord()
	var t := ""
	var couleur := Jeu.TEXTE_DOUX
	if e.ok_moi:
		t = "Tu es d'accord. En attente de %s" % lui if not e._annule_demande else "Un instant..."
	elif non != "":
		t = non
		couleur = Jeu.TEXTE_DOUX if non == "Rien à échanger" else Jeu.ENNEMI
	elif e.a_lui.is_empty():
		t = "Attention : %s ne donne rien" % lui
		couleur = Jeu.ACCENT
	elif e.ok_lui:
		t = "%s est d'accord : à toi" % lui
		couleur = Jeu.VERT
	_label(a, t, couleur, 380)
	_espace(a)
	if e.ok_moi:
		_bouton(a, "Modifier", 120, e.se_raviser).disabled = e._annule_demande
	else:
		_bouton(a, "Accepter l'échange", 120, e.accepter, Jeu.VERT).disabled = non != ""

func _offre(p: Control, titre: String, d: Dictionary, ok: bool, mienne: bool) -> void:
	var b := PanelContainer.new()
	b.add_theme_stylebox_override("panel", Jeu.boite(Color("05060f", 0.8), Jeu.VERT if ok else Jeu.BORD, 4))
	b.custom_minimum_size = Vector2(258, 84)
	p.add_child(b)
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	b.add_child(s)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(v)
	var h := _rang(v)
	_label(h, titre, Jeu.JOUEUR if mienne else Jeu.VERT)
	_espace(h)
	_label(h, "valeur %s cr" % Echanges.milliers(_ech().valeur(d)), Jeu.TEXTE_DOUX)
	for k: String in d:
		var l := _rang(v)
		_label(l, Echanges.milliers(d[k]), Jeu.ACCENT, 62, true)
		_label(l, _ech().nom(k), _teinte(k), 140)
		if mienne and not ok:
			_espace(l)
			_bouton(l, "x", 14, _ech().offrir.bind(k, -1000000000))
	if d.is_empty():
		_label(v, "rien", Color("5c6b83"))

func _teinte(k: String) -> Color:
	if k.begins_with("m:"):
		var c := Profil.ressource(k.substr(2)).couleur
		return c if c.get_luminance() > 0.12 else c.lightened(0.4)
	return Jeu.ACCENT if k == "c" else Jeu.TEXTE

## Ce que l'on peut ajouter à son offre.
func _maj_reserves() -> void:
	var e := _ech()
	_bas.visible = e.ouvert()
	if not e.ouvert():
		_liste_vue = ""
		return
	var l := e.lignes(_genre)
	for k: String in e.de_cote: # mis de côté en attendant : la ligne reste
		if k.begins_with(_genre + ":") and not k in l:
			l.append(k)
	if str([_genre, l]) != _liste_vue:
		_liste_vue = str([_genre, l])
		_reserves(e, l)
	for r in _rangs:
		var reste: int = INF_CREDITS if r.cle == "c" else e.possede(r.cle) - int(e.a_moi.get(r.cle, 0)) * int(e.de_cote.is_empty())
		if r.reste:
			r.reste.text = Echanges.milliers(reste)
		for b in r.boutons:
			b[0].disabled = e.ok_moi or b[1] > 0 and reste <= 0 or b[1] < 0 and not e.a_moi.has(r.cle)

const INF_CREDITS := 1 ## les crédits sont vérifiés par offrir()

func _reserves(e: Echanges, l: Array[String]) -> void:
	for n in _bas.get_children():
		_bas.remove_child(n)
		n.queue_free()
	_rangs.clear()
	_bas.add_child(HSeparator.new())
	var o := _rang(_bas)
	for g in GENRES:
		_bouton(o, g[1], 66, func() -> void:
			_genre = g[0]
			_defile = 0
			if is_instance_valid(_rouleau):
				_rouleau.scroll_vertical = 0
			refaire(), Jeu.ACCENT if g[0] == _genre else Jeu.TEXTE_DOUX)
	_espace(o)
	_label(o, "Crédits", Jeu.ACCENT)
	var bc := []
	for n: int in [-1000, -100, 100, 1000]:
		bc.append([_bouton(o, ("+%d" if n > 0 else "%d") % n, 38, e.offrir.bind("c", n)), n])
	_rangs.append({"cle": "c", "reste": null, "boutons": bc})
	_rouleau = ScrollContainer.new()
	_rouleau.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_rouleau.custom_minimum_size.y = 104
	_bas.add_child(_rouleau)
	var v := GridContainer.new()
	v.columns = 2
	v.add_theme_constant_override("h_separation", 12)
	v.add_theme_constant_override("v_separation", 2)
	_rouleau.add_child(v)
	for k in l:
		var h := _rang(v)
		_label(h, e.nom(k), _teinte(k), 104)
		var r := _label(h, "", Jeu.TEXTE, 32, true)
		var bs := []
		for n: int in ([-1, 1, 10] if _genre == "m" else [-1, 1]):
			bs.append([_bouton(h, ("+%d" if n > 0 else "%d") % n, 22, e.offrir.bind(k, n)), n])
		bs.append([_bouton(h, "tout", 26, e.offrir.bind(k, 1000000000)), 1])
		_rangs.append({"cle": k, "reste": r, "boutons": bs})
	if l.is_empty():
		_label(v, {"m": "Ta soute est vide.", "p": "Aucune pièce libre : celles qui sont montées restent à bord.", "v": "Aucune machine à bord."}[_genre], Jeu.TEXTE_DOUX)
	_remettre.call_deferred()

func _remettre() -> void:
	if is_instance_valid(_rouleau):
		_rouleau.scroll_vertical = _defile
