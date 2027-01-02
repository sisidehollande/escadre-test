## Éditeur de vaisseau : on dessine au pixel, vu de dessus, et le modèle 3D suit.
class_name Editeur
extends Control

signal modifie            ## le dessin a changé : refaire le modèle 3D
signal termine

enum Outil { CRAYON, GOMME, SEAU, PIPETTE, BOMBER, CREUSER, MODULE }

const ORIGINE := Vector2(8, 38)
const TEXTES := {
	Outil.CRAYON: "Crayon : clic gauche dessine, clic droit efface",
	Outil.GOMME: "Gomme : efface la coque",
	Outil.SEAU: "Seau : remplit une zone de même couleur",
	Outil.PIPETTE: "Pipette : reprend une couleur du dessin",
	Outil.BOMBER: "Bomber : la coque monte (3 crans)",
	Outil.CREUSER: "Creuser : la coque descend (3 crans)",
	Outil.MODULE: "Clic gauche pose ou reprend, clic droit lâche ou enlève",
}

var plan: Plan
## Taille d'un pixel du dessin à l'écran : elle dépend du gabarit.
var CASE := 5
var outil := Outil.MODULE
var teinte := 15
var taille := 1
var symetrie := true
var module_choisi := ""
var marque := ""           ## marque ouverte au catalogue, vide = pièces d'origine
var rayon := 3
var retournee := false     ## la pièce tenue est retournée à la main
var _portee := false       ## la pièce tenue vient du plan : on la repose une seule fois
var _vue := ""
var _marques: Array[String] = []
var _onglets: Array[Button] = []
var _bandeau: Control
var _fiche: Control
var _analyse: Control
var _credits: Label
var _vente: Button
var _col_pixels: Control
var _col_pieces: Control
var _mode_pieces: Button
var _mode_pixels: Button
var _sym2: Button
var _solide := PackedByteArray()  ## matière du plan, gardée tant qu'il ne change pas
var _place_vue := {}
var _exemple := -1
var _avis_jusqua := 0
var _achats_modele: Array[String] = [] ## pièces achetées pour le dernier exemple

var _survol := Vector2i(-1, -1)
var _trait := 0            ## bouton de souris enfoncé : 1 gauche, 2 droit
var _dernier := Vector2i(-1, -1)
var _annuler: Array[Plan] = []
var _refaire: Array[Plan] = []
var _deja := {}            ## pixels déjà bombés pendant ce trait
var _toile: Control
var _nuancier: Control
var _aide: Label
var _compte: Label
var _soucis: Label
var _nom: LineEdit
var _boutons := {}
var _liste: VBoxContainer
var _lignes: Array[Dictionary] = []
var _bouton_sym: Button
var _bouton_taille: Button
var _teintes: Array[int] = []
var _attente := 0.0
var _images := {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	plan = Profil.plan
	CASE = clampi(mini(200 / plan.large, 280 / plan.long), 2, 8)
	for i in range(1, Plan.nb_couleurs() + 1):
		_teintes.append(i)
	for i: int in Plan.LUMIERES:
		_teintes.append(i)
	_panneau_gauche()
	_panneau_droit()
	_rafraichir()

func _bloc(preset: Control.LayoutPreset, x0: float, x1: float) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", Jeu.boite(Jeu.FOND, Jeu.BORD, 0))
	add_child(p)
	p.set_anchors_and_offsets_preset(preset)
	p.offset_left = x0
	p.offset_right = x1
	return p

func _texte(p: Control, t: String, x: float, y: float, c := Jeu.TEXTE_DOUX) -> Label:
	var l := Label.new()
	l.text = t
	l.position = Vector2(x, y)
	l.add_theme_color_override("font_color", c)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	return l

func _bouton(p: Control, t: String, r: Rect2, aide: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.tooltip_text = aide
	b.focus_mode = Control.FOCUS_NONE
	b.clip_text = false
	b.pressed.connect(func() -> void:
		Sons.jouer("clic", 0.6)
		action.call())
	p.add_child(b) # la taille se règle après : elle dépend de la police du thème
	b.position = r.position
	b.size = r.size
	return b

func _panneau_gauche() -> void:
	var p: Control = _bloc(Control.PRESET_LEFT_WIDE, 0, 320)
	_nom = LineEdit.new()
	_nom.text = plan.nom
	_nom.max_length = 18
	_nom.tooltip_text = "Nom du vaisseau"
	_nom.add_theme_stylebox_override("normal", Jeu.boite(Jeu.FOND_CLAIR, Jeu.BORD, 3))
	_nom.add_theme_stylebox_override("focus", Jeu.boite(Jeu.FOND_CLAIR, Jeu.JOUEUR, 3))
	_nom.add_theme_constant_override("minimum_character_width", 1)
	_nom.text_changed.connect(func(t: String) -> void: plan.nom = t if t.strip_edges() != "" else "Sans nom")
	_nom.text_submitted.connect(func(_t: String) -> void: _nom.release_focus())
	p.add_child(_nom)
	_nom.position = Vector2(8, 4)
	_nom.size = Vector2(100, 18)
	_compte = _texte(p, "", 113, 10)
	_aide = _texte(p, "", 8, 25)
	_toile = Control.new()
	_toile.position = ORIGINE
	_toile.size = Vector2(plan.large, plan.long) * CASE
	_toile.clip_contents = true
	_toile.draw.connect(_dessiner_toile)
	_toile.gui_input.connect(_souris_toile)
	_toile.mouse_exited.connect(func() -> void:
		_survol = Vector2i(-1, -1)
		_toile.queue_redraw())
	p.add_child(_toile)
	_soucis = _texte(p, "", 8, 320, Jeu.ENNEMI)
	_soucis.size = Vector2(300, 36)
	_soucis.add_theme_constant_override("line_spacing", -1)

	_mode_pieces = _bouton(p, "Pièces", Rect2(216, 4, 47, 17), "Assembler des pièces (Tab)", choisir_outil.bind(Outil.MODULE))
	_mode_pixels = _bouton(p, "Pixels", Rect2(265, 4, 47, 17), "Dessiner et peindre la coque au pixel (Tab)", choisir_outil.bind(Outil.CRAYON))
	_col_pieces = Control.new()
	_col_pieces.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(_col_pieces)
	_col_pieces.position = Vector2(216, 38)
	_col_pieces.size = Vector2(96, 280)
	_sym2 = _bouton(_col_pieces, "Miroir", Rect2(0, 0, 47, 15), "Pose, reprend et enlève des deux côtés à la fois", func() -> void:
		symetrie = not symetrie
		_rafraichir())
	_bouton(_col_pieces, "Annuler", Rect2(49, 0, 47, 15), "Ctrl + Z", annuler)
	_analyse = Control.new()
	_analyse.position = Vector2(0, 21)
	_analyse.size = Vector2(96, 230)
	_analyse.tooltip_text = "Disque jaune : centre de masse. Flèche bleue : poussée. Aligne-les pour un vaisseau qui file droit."
	_analyse.draw.connect(_dessiner_analyse)
	_col_pieces.add_child(_analyse)
	_bouton(_col_pieces, "Exemple suivant", Rect2(0, 262, 96, 15), "Charge un vaisseau tout monté. Les pièces qui te manquent sont achetées, et reprises au même prix si tu passes au suivant.", func() -> void:
		var l := Plan.modeles(plan.gabarit)
		if not l.is_empty():
			_exemple = (_exemple + 1) % l.size()
			charger_modele(l[_exemple][0]))
	_col_pixels = Control.new()
	_col_pixels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(_col_pixels)
	p = _col_pixels
	var x := 216.0
	var y := 38.0
	for o in [[Outil.CRAYON, "Crayon", "B"], [Outil.GOMME, "Gomme", "N"], [Outil.SEAU, "Seau", "F"], [Outil.PIPETTE, "Pipette", "I"], [Outil.BOMBER, "Bomber", "U"], [Outil.CREUSER, "Creuser", "J"]]:
		var k := _boutons.size()
		_boutons[o[0]] = _bouton(p, o[1], Rect2(x + (k % 2) * 49, y + (k / 2) * 17, 47, 15), "%s (touche %s)" % [TEXTES[o[0]], o[2]], choisir_outil.bind(o[0]))
	y += 56
	_bouton_taille = _bouton(p, "", Rect2(x, y, 47, 15), "Taille du pinceau", func() -> void:
		taille = taille % 4 + 1
		_rafraichir())
	_bouton_sym = _bouton(p, "Miroir", Rect2(x + 49, y, 47, 15), "Dessine les deux côtés à la fois", func() -> void:
		symetrie = not symetrie
		_rafraichir())
	y += 17
	_bouton(p, "Annuler", Rect2(x, y, 47, 15), "Ctrl + Z", annuler)
	_bouton(p, "Refaire", Rect2(x + 49, y, 47, 15), "Ctrl + Y", refaire)
	y += 20
	_nuancier = Control.new()
	_nuancier.position = Vector2(x, y)
	_nuancier.size = Vector2(90, 77)
	_nuancier.tooltip_text = "Couleurs. Celles qui ont un point blanc brillent dans le noir."
	_nuancier.draw.connect(_dessiner_nuancier)
	_nuancier.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			var i := int(e.position.x / 11.0) + int(e.position.y / 11.0) * 8
			if i >= 0 and i < _teintes.size():
				teinte = _teintes[i]
				if not outil in [Outil.CRAYON, Outil.SEAU]:
					outil = Outil.CRAYON
				_rafraichir())
	p.add_child(_nuancier)
	y += 82
	_texte(p, "Modèles", x, y)
	y += 11
	for f: Array in Plan.modeles(plan.gabarit).slice(0, 4):
		_bouton(p, f[1], Rect2(x, y, 96, 15), "Remplace le dessin. Les pièces qui te manquent sont achetées (elles se revendent au même prix).", charger_modele.bind(f[0]))
		y += 17
	_bouton(p, "Image PNG...", Rect2(x, y, 96, 15), "Reprend un dessin fait dans un autre logiciel (%d x %d pixels, nez en haut)." % [plan.large, plan.long], _importer)
	y += 17
	_bouton(p, "Tout effacer", Rect2(x, y, 96, 15), "Page blanche (Ctrl + Z pour revenir)", func() -> void:
		_memoriser()
		plan.couleur.fill(0)
		plan.relief.fill(Plan.RELIEF_MAX)
		plan.modules.clear()
		_change())

# ------------------------------------------------------------------ catalogue
## Rayons du catalogue : titre, aide, genres de pièces (voir donnees_module.gd).
const RAYONS := [
	["Postes", "Postes de pilotage, scanners, radars, oxygène", [11, 9, 24, 25, 7]],
	["Coques", "Fuselages, nez, pylônes, blindages", [12, 18]],
	["Ailes", "Plus d'ailes, plus de manœuvre", [13]],
	["Moteurs", "Moteurs complets, ou à monter : chambre + tuyère, pompes, radiateurs", [0, 14, 15, 16, 17]],
	["Cuves", "Réservoirs et soutes", [6, 4]],
	["Armes", "Canons, bombes et boucliers", [1, 5, 27]],
	["Outils", "Foreuses, grappins, camouflage, leurres et onde de choc", [2, 3, 19, 21, 22, 26]],
	["Baies", "Méchas, speeders, vaisseaux et drones transportés", [8, 10, 20]],
]

func _panneau_droit() -> void:
	var p := _bloc(Control.PRESET_RIGHT_WIDE, -178, 0)
	_texte(p, "Pièces", 7, 6, Jeu.JOUEUR)
	_credits = _texte(p, "", 60, 6, Jeu.ACCENT)
	_credits.size.x = 111
	_credits.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for i in RAYONS.size():
		_onglets.append(_bouton(p, RAYONS[i][0], Rect2([5, 45, 86, 121, 5, 47, 89, 131][i], 17 + (i / 4) * 16, [39, 40, 34, 52, 41, 41, 41, 42][i], 15), RAYONS[i][1], func() -> void:
			rayon = i
			_remplir_catalogue()
			_rafraichir()))
	_marques.append("")
	_marques.append_array(Plan.toutes_les_marques())
	_bandeau = Control.new()
	_bandeau.position = Vector2(5, 51)
	_bandeau.size = Vector2(168, 26)
	_bandeau.draw.connect(_dessiner_marques)
	_bandeau.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and e.position.y < 15.0:
			var i := int(e.position.x / 24.0)
			if i < _marques.size():
				choisir_marque(_marques[i])
		elif e is InputEventMouseMotion:
			var i := int(e.position.x / 24.0)
			_bandeau.tooltip_text = "" if i >= _marques.size() else (Plan.marque(_marques[i]).nom + " : " + Plan.marque(_marques[i]).description if _marques[i] != "" else "Arsenal : les pièces d'origine, sans avantage ni défaut."))
	p.add_child(_bandeau)
	var d := ScrollContainer.new()
	d.position = Vector2(5, 79)
	d.size = Vector2(170, 150)
	d.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(d)
	_liste = VBoxContainer.new()
	_liste.add_theme_constant_override("separation", 1)
	d.add_child(_liste)
	_fiche = Control.new()
	_fiche.position = Vector2(5, 232)
	_fiche.size = Vector2(168, 84)
	_fiche.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fiche.draw.connect(_dessiner_fiche)
	p.add_child(_fiche)
	_vente = _bouton(p, "Revendre", Rect2(5, 319, 80, 15), "Revend une pièce libre au prix d'achat", func() -> void:
		if Profil.vendre_module(_vedette()):
			Sons.jouer("achat", 0.6)
		_rafraichir())
	_bouton(p, "Retourner", Rect2(88, 319, 85, 15), "Retourne la pièce tenue (touche R)", retourner)
	var fini := _bouton(p, "Terminer", Rect2(5, 337, 168, 18), "Retour au hangar", func() -> void: termine.emit())
	fini.add_theme_color_override("font_color", Jeu.VERT)
	_remplir_catalogue()

## Le rayon ouvert, dans la marque choisie (ou d'origine si la marque ne fait pas cette pièce).
func _remplir_catalogue() -> void:
	for c in _liste.get_children():
		_liste.remove_child(c)
		c.queue_free()
	_lignes.clear()
	var ids: Array[String] = []
	for g: int in RAYONS[rayon][2]:
		for id in Plan.tous_les_modules():
			if Plan.module(id).genre == g and (marque == "" or Plan.marque(marque).vend(g)):
				ids.append(id if marque == "" else id + "@" + marque)
	for id in ids:
		var f := Plan.module(id)
		var b := Button.new()
		b.text = Plan.module(id.get_slice("@", 0)).nom
		b.icon = image_module(id)
		b.add_theme_constant_override("icon_max_width", 14)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(158, 17)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(choisir_module.bind(id))
		b.mouse_entered.connect(func() -> void:
			_vue = id
			_fiche.queue_redraw())
		b.mouse_exited.connect(func() -> void:
			if _vue == id:
				_vue = ""
				_fiche.queue_redraw())
		var l := Label.new()
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(l)
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		l.offset_right = -4
		_liste.add_child(b)
		_lignes.append({"id": id, "b": b, "l": l, "prix": f.prix})
	if ids.is_empty():
		var l := Label.new()
		l.text = "%s n'en fabrique pas" % Plan.marque(marque).nom
		l.add_theme_color_override("font_color", Jeu.TEXTE_DOUX)
		_liste.add_child(l)

func choisir_marque(id: String) -> void:
	marque = id
	Sons.jouer("clic", 0.6)
	if module_choisi != "" and not _portee: # la pièce tenue change de fabricant avec le catalogue
		var base := module_choisi.get_slice("@", 0)
		if id == "":
			module_choisi = base
		elif Plan.marque(id).vend(Plan.module(base).genre):
			module_choisi = base + "@" + id
	_remplir_catalogue()
	_rafraichir()

func _dessiner_marques() -> void:
	var pal := Plan.palette()
	for i in _marques.size():
		var r := Rect2(i * 24, 0, 23, 14)
		var q: DonneesMarque = null if _marques[i] == "" else Plan.marque(_marques[i])
		var fond: Color = pal[q.claire] if q else Color("3e4a61")
		_bandeau.draw_rect(r, fond)
		_bandeau.draw_rect(Rect2(r.position + Vector2(0, 11), Vector2(23, 3)), pal[q.accent] if q else Jeu.ACCENT)
		var t := q.logo if q else "A"
		_bandeau.draw_string(Jeu.police_texte, r.position + Vector2(12 - t.length() * 3, 9), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("05060f") if fond.get_luminance() > 0.35 else Color.WHITE)
		if _marques[i] == marque:
			_bandeau.draw_rect(Rect2(r.position + Vector2(0.5, 0.5), r.size - Vector2.ONE), Color.WHITE, false, 1.0)
	var q: DonneesMarque = null if marque == "" else Plan.marque(marque)
	_bandeau.draw_string(Jeu.police_texte, Vector2(1, 24), q.nom + " : " + q.devise if q else "Arsenal : pièces d'origine", HORIZONTAL_ALIGNMENT_LEFT, 168, 8, Jeu.TEXTE_DOUX)

## Pièce dont la fiche est affichée : survolée au catalogue, tenue, ou survolée sur le plan.
func _vedette() -> String:
	if _vue != "":
		return _vue
	if module_choisi != "":
		return module_choisi
	var i := plan.module_en(_survol.x, _survol.y) if _survol.x >= 0 and outil == Outil.MODULE else -1
	return plan.modules[i].id if i >= 0 else ""

const UNITES := {0: "Poussée %d", 2: "Forage %.1f", 3: "Portée %d", 4: "Soute +%d", 5: "Bouclier +%d", 6: "Carburant +%d", 7: "Oxygène +%d", 8: "Places au sol %d", 9: "Portée %d", 10: "Places de pont %d", 11: "Oxygène +%d", 13: "Manœuvre +%d %%", 14: "Poussée %d", 15: "Poussée x%.2f", 17: "Refroidit %.1f", 19: "Furtif %d s", 20: "Drones : %d", 23: "Freinage %d", 24: "Portée +%d", 25: "Écoute +%d %%", 21: "Leurres +%d", 22: "Paillettes +%d"}

func _dessiner_fiche() -> void:
	_fiche.draw_rect(Rect2(Vector2.ZERO, _fiche.size), Color(Jeu.FOND_CLAIR, 0.8))
	var id := _vedette()
	var ecrire := func(t: String, x: float, y: float, c: Color, large := 162.0) -> void:
		_fiche.draw_string(Jeu.police_texte, Vector2(x, y), t, HORIZONTAL_ALIGNMENT_LEFT, large, 8, c)
	if id == "":
		ecrire.call("Choisis une pièce, puis pose-la", 4, 12, Jeu.TEXTE_DOUX)
		ecrire.call("sur le plan. Clique une pièce", 4, 23, Jeu.TEXTE_DOUX)
		ecrire.call("posée pour la reprendre.", 4, 34, Jeu.TEXTE_DOUX)
		return
	var f := Plan.module(id)
	ecrire.call(f.nom, 4, 11, Jeu.ACCENT)
	var y := 22.0
	for l in _couper(f.description, 160.0).slice(0, 3):
		ecrire.call(l, 4, y, Jeu.TEXTE_DOUX)
		y += 10.0
	var t := []
	if f.genre == DonneesModule.Genre.POMPE:
		t.append("Poussée +%d %%" % int(f.valeur * 100.0))
	elif f.genre in [DonneesModule.Genre.CANON, DonneesModule.Genre.BOMBES]:
		var a := Plan._arme_de(f, true)
		t.append("Dégâts %d/s" % roundi(Armurerie.puissance(a)))
		t.append("Portée %d" % int(a.portee))
		if Balistique.perforant(a):
			t.append("Perce %d mm" % roundi(a.penetration))
	elif UNITES.has(f.genre) and f.valeur > 0.0:
		t.append(UNITES[f.genre] % f.valeur)
	t.append("Masse %.1f" % f.masse)
	if f.solidite > 0.5: t.append("Coque +%d" % f.solidite)
	if f.manoeuvre > 0.0: t.append("Manœuvre +%d %%" % f.manoeuvre)
	if f.chaleur > 0.0: t.append("Chaleur %.1f" % f.chaleur)
	if absf(f.conso - 1.0) > 0.01: t.append("Conso x%.2f" % f.conso)
	for i in t.size():
		ecrire.call(t[i], 4 + 82 * (i % 2), 56 + 10 * (i / 2), Jeu.TEXTE, 80.0)

func _couper(texte: String, large: float) -> Array[String]:
	var l: Array[String] = [""]
	for mot in texte.split(" "):
		var essai: String = (l[-1] + " " + mot).strip_edges()
		if Jeu.police_texte.get_string_size(essai, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x > large and l[-1] != "":
			l.append(mot)
		else:
			l[-1] = essai
	return l

# ------------------------------------------------------------------ analyse de vol
func _dessiner_analyse() -> void:
	var b := plan.bilan()
	var y := 9.0
	var ligne := func(y: float, nom: String, v: String, c: Color) -> void: # une fonction locale garde l'ancien y : on le lui passe
		_analyse.draw_string(Jeu.police_texte, Vector2(0, y), nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Jeu.TEXTE_DOUX)
		_analyse.draw_string(Jeu.police_texte, Vector2(50, y), v, HORIZONTAL_ALIGNMENT_RIGHT, 46, 8, c)
	var barre := func(y: float, v: float, c: Color) -> void:
		_analyse.draw_rect(Rect2(0, y + 3, 96, 3), Color("05060f"))
		_analyse.draw_rect(Rect2(0, y + 3, roundf(96.0 * clampf(v, 0.0, 1.0)), 3), c)
	for l in [["Vitesse", "%d" % b.vitesse, b.vitesse / 300.0, Jeu.JOUEUR], ["Manœuvre", "%d" % b.virage, b.virage / 210.0, Jeu.JOUEUR], ["Coque", "%d" % b.coque, b.coque / (600.0 if plan.large < 50 else 3000.0), Jeu.VERT], ["Bouclier", "%d" % b.bouclier, b.bouclier / 500.0, Jeu.JOUEUR]]:
		ligne.call(y, l[0], l[1], Jeu.TEXTE)
		barre.call(y, l[2], l[3])
		y += 16.0
	var chaud: bool = b.chaleur > b.froid
	ligne.call(y, "Chaleur", "%.0f / %.0f" % [b.chaleur, b.froid], Jeu.ENNEMI if chaud else Jeu.TEXTE)
	barre.call(y, b.chaleur / maxf(b.froid, 0.1), Jeu.ENNEMI if chaud else Jeu.ACCENT)
	y += 17.0
	for l in [["Masse", "%.0f" % b.masse], ["Poussée", "%.0f" % b.poussee], ["Carburant", "%d" % b.carburant], ["Conso", "x%.2f" % b.conso], ["Oxygène", "%d" % b.oxygene], ["Soute", "%d" % b.soute], ["Forage", "%.1f" % b.forage], ["Canons", str(b.canons)], ["Sol, pont", "%d, %d" % [b.baies, b.ponts]]]:
		ligne.call(y, l[0], l[1], Jeu.TEXTE)
		y += 10.0
	y += 3.0
	var avis := "Bien équilibré"
	var c := Jeu.VERT
	if chaud:
		avis = "Surchauffe : poussée bridée à %d %%. Ajoute un radiateur" % int(b.bride * 100.0)
		c = Jeu.ENNEMI
	elif plan.pieces_perdues() > 0:
		avis = "Une pompe ou une tuyère ne sert à rien : colle-la à une chambre"
		c = Jeu.ACCENT
	elif b.desaxe > 0.0:
		avis = "Poussée décalée : il tire de côté et tourne moins bien"
		c = Jeu.ACCENT
	elif b.poussee > 0.0 and b.vitesse < 70.0:
		avis = "Lourd pour ses moteurs"
		c = Jeu.ACCENT
	for l in _couper(avis, 96.0):
		_analyse.draw_string(Jeu.police_texte, Vector2(0, y), l, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, c)
		y += 10.0

# ------------------------------------------------------------------ choix
func choisir_outil(o: Outil) -> void:
	outil = o
	module_choisi = ""
	_portee = false
	_rafraichir()

func choisir_module(id: String) -> void:
	module_choisi = id
	_portee = false
	retournee = false
	outil = Outil.MODULE
	Sons.jouer("clic", 0.6)
	_rafraichir()

func libres(id: String) -> int:
	return Profil.disponibles(id) - plan.nombre(id)

## Image d'un module vu de dessus, pour la toile et les boutons.
func image_module(id: String) -> ImageTexture:
	if not _images.has(id):
		_images[id] = Editeur.dessiner_module(id)
	return _images[id]

static func dessiner_module(id: String) -> ImageTexture:
	var f := Plan.module(id)
	var t := f.taille()
	var img := Image.create_empty(t.x, t.y, false, Image.FORMAT_RGBA8)
	for y in t.y:
		for x in t.x:
			var c := f.dessin[y][x]
			if c != ".":
				img.set_pixel(x, y, Plan.palette()[Plan.teinte_de(f, c)])
	return ImageTexture.create_from_image(img)

func _rafraichir() -> void:
	for o in _boutons:
		_boutons[o].add_theme_color_override("font_color", Jeu.ACCENT if o == outil else Jeu.TEXTE)
	_bouton_sym.add_theme_color_override("font_color", Jeu.ACCENT if symetrie else Jeu.TEXTE)
	_bouton_taille.text = "Taille %d" % taille
	if Time.get_ticks_msec() > _avis_jusqua:
		_aide.text = TEXTES[outil]
	for l in _lignes:
		var n := libres(l.id)
		l.l.text = "x%d" % n if n > 0 else "%d cr" % l.prix
		l.b.add_theme_color_override("font_color", Jeu.ACCENT if l.id == module_choisi else Jeu.TEXTE)
		l.l.add_theme_color_override("font_color", Jeu.VERT if n > 0 else (Jeu.ACCENT if Profil.credits >= l.prix else Color("5c6b83")))
	_credits.text = Profil.texte_credits()
	_vente.disabled = _vedette() == "" or libres(_vedette()) <= 0
	for i in _onglets.size():
		_onglets[i].add_theme_color_override("font_color", Jeu.ACCENT if i == rayon else Jeu.TEXTE)
	var pieces := outil == Outil.MODULE
	_col_pieces.visible = pieces
	_col_pixels.visible = not pieces
	_mode_pieces.add_theme_color_override("font_color", Jeu.ACCENT if pieces else Jeu.TEXTE)
	_mode_pixels.add_theme_color_override("font_color", Jeu.TEXTE if pieces else Jeu.ACCENT)
	_sym2.add_theme_color_override("font_color", Jeu.ACCENT if symetrie else Jeu.TEXTE)
	_bandeau.queue_redraw()
	_fiche.queue_redraw()
	_analyse.queue_redraw()
	var b := plan.bilan()
	var trop: bool = b.pixels > Profil.pixels_max()
	_compte.text = "%d / %d pixels" % [b.pixels, Profil.pixels_max()]
	_compte.add_theme_color_override("font_color", Jeu.ENNEMI if trop else Jeu.TEXTE_DOUX)
	var pb := plan.problemes(Profil.pixels_max(), Profil.stock_pour_actif())
	_soucis.text = "\n".join(pb.slice(0, 3)) if not pb.is_empty() else "Prêt à voler"
	_soucis.add_theme_color_override("font_color", Jeu.VERT if pb.is_empty() else Jeu.ENNEMI)
	_toile.queue_redraw()
	_nuancier.queue_redraw()

static func resume(b: Dictionary) -> String:
	return "Coque %d\nBouclier %d\nVitesse %d\nManiabilité %d\nMasse %d\nSoute %d\nOxygène %d\nCarburant %d\nForage %.1f\nCanons %d  Sol %d  Pont %d" % [b.coque, b.bouclier, b.vitesse, b.virage, b.masse, b.soute, b.oxygene, b.carburant, b.forage, b.canons, b.baies, b.ponts] \
		+ ("\nCamouflage %d s" % roundi(b.furtif) if b.furtif > 0.0 else "") + "\nRadar %d" % roundi(b.radar / 10.0) + ("\nDrones %d" % b.drones.size() if not b.drones.is_empty() else "")

# ------------------------------------------------------------------ souris et clavier
func _case(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CASE), floori(p.y / CASE))

func _souris_toile(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		_nom.release_focus()
		if e.pressed:
			_trait = 1 if e.button_index == MOUSE_BUTTON_LEFT else 2
			_memoriser()
			_deja.clear()
			_dernier = _case(e.position)
			appliquer(_dernier, _trait == 2)
		elif _trait != 0:
			_trait = 0
			modifie.emit()
			_rafraichir()
	elif e is InputEventMouseMotion:
		var avant := _survol
		_survol = _case(e.position)
		if _survol != avant and outil == Outil.MODULE:
			_fiche.queue_redraw()
		if _trait != 0 and outil != Outil.MODULE and _survol != _dernier:
			var n := maxi(absi(_survol.x - _dernier.x), absi(_survol.y - _dernier.y))
			for i in range(1, n + 1): # on relie les cases pour ne pas laisser de trous
				appliquer(Vector2i((Vector2(_dernier).lerp(Vector2(_survol), float(i) / n)).round()), _trait == 2)
			_dernier = _survol
		_toile.queue_redraw()
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		taille = clampi(taille + (1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1), 1, 4)
		_rafraichir()

func _unhandled_key_input(e: InputEvent) -> void:
	if not is_visible_in_tree() or not e.is_pressed() or _nom.has_focus():
		return
	if e.ctrl_pressed:
		if e.keycode == KEY_Z and e.shift_pressed or e.keycode == KEY_Y:
			refaire()
		elif e.keycode == KEY_Z:
			annuler()
		else:
			return
	else:
		match e.keycode:
			KEY_B: choisir_outil(Outil.CRAYON)
			KEY_N: choisir_outil(Outil.GOMME)
			KEY_F: choisir_outil(Outil.SEAU)
			KEY_I: choisir_outil(Outil.PIPETTE)
			KEY_U: choisir_outil(Outil.BOMBER)
			KEY_J: choisir_outil(Outil.CREUSER)
			KEY_R: retourner()
			KEY_TAB: choisir_outil(Outil.CRAYON if outil == Outil.MODULE else Outil.MODULE)
			_: return
	get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if _attente > 0.0: # le modèle suit le pinceau, sans recalculer à chaque pixel
		_attente -= delta
		if _attente <= 0.0:
			modifie.emit()
			_rafraichir()

# ------------------------------------------------------------------ dessin
## Les cases touchées par le pinceau, avec leur reflet.
func _cases(c: Vector2i) -> Array[Vector2i]:
	var l: Array[Vector2i] = []
	for y in taille:
		for x in taille:
			var p := c + Vector2i(x, y) - Vector2i.ONE * (taille / 2)
			for q in [p, Vector2i(plan.large - 1 - p.x, p.y)] if symetrie else [p]:
				if q.x >= 0 and q.y >= 0 and q.x < plan.large and q.y < plan.long and not q in l:
					l.append(q)
	return l

func appliquer(c: Vector2i, efface := false) -> void:
	match outil:
		Outil.MODULE:
			if efface:
				if module_choisi != "": # d'abord lâcher la pièce tenue, qui retourne en réserve
					module_choisi = ""
					_portee = false
					_rafraichir()
				else:
					enlever_module(c)
			elif module_choisi == "":
				prendre_module(c)
			else:
				poser_module(c)
			return
		Outil.PIPETTE:
			var v := plan.pixel(c.x, c.y)
			if v > 0:
				teinte = v
				_rafraichir()
			return
		Outil.SEAU:
			_remplir(c, 0 if efface else teinte)
		Outil.BOMBER, Outil.CREUSER:
			var sens := 1 if (outil == Outil.BOMBER) != efface else -1
			for q in _cases(c):
				var i := q.x + q.y * plan.large
				if plan.couleur[i] != 0 and not _deja.has(i):
					_deja[i] = true
					plan.relief[i] = clampi(plan.relief[i] + sens, 0, Plan.RELIEF_MAX * 2)
		_:
			var v := 0 if efface or outil == Outil.GOMME else teinte
			var libre := Profil.pixels_max() - plan.nb_pixels()
			for q in _cases(c):
				var i := q.x + q.y * plan.large
				if v != 0 and plan.couleur[i] == 0:
					if libre <= 0:
						continue
					libre -= 1
				plan.couleur[i] = v
				if v == 0:
					plan.relief[i] = Plan.RELIEF_MAX
	_change()

func _change() -> void:
	_solide = PackedByteArray()
	_place_vue = {}
	if _attente <= 0.0:
		_attente = 0.08 if plan.large < 50 else 0.25
	_toile.queue_redraw()

func _remplir(c: Vector2i, v: int) -> void:
	if c.x < 0 or c.y < 0 or c.x >= plan.large or c.y >= plan.long:
		return
	for depart in [c, Vector2i(plan.large - 1 - c.x, c.y)] if symetrie else [c]:
		var d: Vector2i = depart
		var ancien := plan.pixel(d.x, d.y)
		if ancien == v:
			continue
		var zone: Array[Vector2i] = [d]
		var vus := {d: true}
		var k := 0
		while k < zone.size():
			var p := zone[k]
			k += 1
			for s in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = p + s
				if q.x >= 0 and q.y >= 0 and q.x < plan.large and q.y < plan.long and not vus.has(q) and plan.pixel(q.x, q.y) == ancien:
					vus[q] = true
					zone.append(q)
		if ancien == 0 and zone.size() > Profil.pixels_max() - plan.nb_pixels(): # fond ouvert, ou pas assez de pixels
			Sons.jouer("refus")
			_aide.text = "Zone trop grande : ferme le contour d'abord"
			continue
		for q in zone:
			plan.couleur[q.x + q.y * plan.large] = v
			if v == 0:
				plan.relief[q.x + q.y * plan.large] = Plan.RELIEF_MAX

## Coin du module quand on le tient par le milieu.
func _coin(c: Vector2i, id: String) -> Vector2i:
	var t := Plan.module(id).taille()
	var p := c - t / 2
	if symetrie and absf(p.x + t.x * 0.5 - plan.large * 0.5) < 1.6: # il s'aimante sur l'axe
		p.x = (plan.large - t.x) / 2
	return p

## Une aile est dessinée pour la gauche : elle se retourne toute seule du côté droit.
func _a_retourner(x: int, large: int) -> bool:
	return (x + large * 0.5 > plan.large * 0.5) != retournee

## Où la pièce tenue va se poser : elle s'aimante au vaisseau. {p, refus, m}
func _place(c: Vector2i) -> Dictionary:
	if _place_vue.get("c") == c and _place_vue.get("id") == module_choisi and _place_vue.get("r") == retournee and _place_vue.get("s") == symetrie:
		return _place_vue
	if _solide.is_empty():
		_solide = plan.matiere()
	var coin := _coin(c, module_choisi)
	var t := Plan.module(module_choisi).taille()
	var m := _a_retourner(coin.x, t.x)
	var refus := plan.refus_module(module_choisi, coin.x, coin.y, -1, _solide, m)
	var p := coin
	var genre := Plan.module(module_choisi).genre
	var moteur := genre in [DonneesModule.Genre.POMPE, DonneesModule.Genre.TUYERE]
	if moteur: # d'abord la chambre la plus proche
		var proche := 99.0
		for dy in range(-7, 8):
			for dx in range(-7, 8):
				var q := coin + Vector2i(dx, dy)
				var d := Vector2(dx, dy).length()
				if d < proche and _sert_une_chambre(genre, Rect2i(q, t)) and plan.refus_module(module_choisi, q.x, q.y, -1, _solide, m) == "":
					proche = d
					p = q
		if proche < 99.0:
			refus = ""
			moteur = false
	if refus != "" and (moteur or not genre in [DonneesModule.Genre.POMPE, DonneesModule.Genre.TUYERE]):
		var axe := symetrie and coin.x == (plan.large - t.x) / 2
		var mieux := 99.0
		for dy in range(-4, 5):
			for dx in range(-4, 5):
				var d := Vector2(dx, dy).length()
				if d < mieux and not (axe and dx != 0) and plan.refus_module(module_choisi, coin.x + dx, coin.y + dy, -1, _solide, m) == "":
					mieux = d
					p = coin + Vector2i(dx, dy)
		if mieux < 99.0:
			refus = ""
	_place_vue = {"c": c, "id": module_choisi, "r": retournee, "s": symetrie, "p": p, "refus": refus, "m": m}
	return _place_vue

func _sert_une_chambre(genre: int, r: Rect2i) -> bool:
	for n in plan.modules:
		if Plan.module(n.id).genre == DonneesModule.Genre.CHAMBRE:
			var c := Plan.rect(n)
			if genre == DonneesModule.Genre.POMPE and Plan._colles(c, r) or genre == DonneesModule.Genre.TUYERE and Plan._sous(c, r):
				return true
	return false

func _nouveau(id: String, p: Vector2i, m: bool) -> Dictionary:
	var d := {"id": id, "x": p.x, "y": p.y}
	if m and not _symetrique(id):
		d["m"] = true
	return d

static func _symetrique(id: String) -> bool:
	return Plan.module(id).dessin.all(func(l: String) -> bool: return l == l.reverse())

## Prend une pièce en réserve, ou l'achète.
func _se_procurer(id: String) -> bool:
	return libres(id) > 0 or Profil.acheter_module(id)

func poser_module(c: Vector2i) -> bool:
	if module_choisi == "" or c.x < 0:
		return false
	var e := _place(c)
	var r: String = e.refus
	if r == "" and not _portee and plan.nb_pixels() + plan.modules.size() > 0 and Garage.trop_grosse(plan, module_choisi):
		r = "Trop grosse pour ce vaisseau : agrandis-le d'abord"
	if r == "" and not _se_procurer(module_choisi):
		r = "Pas assez de crédits : elle coûte %d cr" % Plan.module(module_choisi).prix
	if r != "":
		Sons.jouer("refus")
		_aide.text = r
		return false
	var p: Vector2i = e.p
	plan.modules.append(_nouveau(module_choisi, p, e.m))
	var q := Vector2i(plan.large - p.x - Plan.module(module_choisi).taille().x, p.y)
	if symetrie and absi(q.x - p.x) > 1:
		for dx in [0, -1, 1]: # un pixel de jeu, pour les corps de largeur impaire
			if plan.refus_module(module_choisi, q.x + dx, q.y, -1, PackedByteArray(), not e.m) == "":
				if _se_procurer(module_choisi):
					plan.modules.append(_nouveau(module_choisi, q + Vector2i(dx, 0), not e.m))
				break
	Sons.jouer("achat", 0.6)
	if _portee:
		module_choisi = ""
		_portee = false
	_change()
	_rafraichir()
	return true

## Reprend en main une pièce posée (et sa jumelle).
func prendre_module(c: Vector2i) -> void:
	var i := plan.module_en(c.x, c.y)
	if i < 0:
		return
	var m := plan.modules[i]
	var t := Plan.module(m.id).taille()
	retournee = false
	if not _symetrique(m.id):
		retournee = _a_retourner(m.x, t.x) != bool(m.get("m", false))
	enlever_module(c)
	module_choisi = m.id
	_portee = true
	_rafraichir()

func retourner() -> void:
	retournee = not retournee
	_toile.queue_redraw()

func enlever_module(c: Vector2i) -> bool:
	var i := plan.module_en(c.x, c.y)
	if i < 0:
		return false
	var m := plan.modules[i]
	plan.modules.remove_at(i)
	if symetrie:
		var x: int = plan.large - int(m.x) - Plan.module(m.id).taille().x
		for j in plan.modules.size():
			if absi(x - int(m.x)) > 1 and plan.modules[j].id == m.id and absi(int(plan.modules[j].x) - x) <= 1 and plan.modules[j].y == m.y:
				plan.modules.remove_at(j)
				break
	Sons.jouer("ordre", 0.6)
	_change()
	return true

# ------------------------------------------------------------------ annuler, modèles, image
func _memoriser() -> void:
	_annuler.append(plan.copie())
	if _annuler.size() > 60:
		_annuler.pop_front()
	_refaire.clear()

func _remettre(p: Plan) -> void:
	plan.couleur = p.couleur
	plan.relief = p.relief
	plan.modules = p.modules
	_change()

func annuler() -> void:
	if not _annuler.is_empty():
		_refaire.append(plan.copie())
		_remettre(_annuler.pop_back())

func refaire() -> void:
	if not _refaire.is_empty():
		_annuler.append(plan.copie())
		_remettre(_refaire.pop_back())

## Message qui reste affiché quelques secondes.
func _dire(t: String) -> void:
	_avis_jusqua = Time.get_ticks_msec() + 4000
	_aide.text = t

func charger_modele(chemin: String) -> void:
	_memoriser()
	var p := Plan.charger(chemin)
	var garde: Array[Dictionary] = []
	var compte := {}
	var achats := 0
	var cout := 0
	plan.modules = [] # les pièces de l'exemple précédent repartent au magasin
	for id in _achats_modele:
		Profil.vendre_module(id)
	_achats_modele.clear()
	var manque := 0
	for m in p.modules:
		compte[m.id] = int(compte.get(m.id, 0)) + 1
		if compte[m.id] > Profil.disponibles(m.id): # on complète avec des pièces neuves, tant qu'on peut payer
			if not Profil.acheter_module(m.id):
				manque += Plan.module(m.id).prix
				continue
			achats += 1
			_achats_modele.append(m.id)
			cout += Plan.module(m.id).prix
		garde.append(m)
	p.modules = garde
	_remettre(p)
	_rafraichir()
	if manque > 0:
		_dire("Il te manque %d cr pour toutes les pièces" % manque)
	elif achats > 0:
		_dire("%d pièces achetées pour %d cr" % [achats, cout])

var _fichier: FileDialog

func _importer() -> void:
	if is_instance_valid(_fichier): # déjà ouverte
		return
	var f := FileDialog.new()
	_fichier = f
	f.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	f.access = FileDialog.ACCESS_FILESYSTEM
	f.use_native_dialog = true
	f.filters = PackedStringArray(["*.png ; Images PNG"])
	f.title = "Choisir une image, nez en haut"
	f.file_selected.connect(func(c: String) -> void:
		importer(c)
		f.queue_free())
	f.canceled.connect(f.queue_free)
	add_child(f)
	f.popup_centered(Vector2i(420, 280))

func importer(chemin: String) -> void:
	var img := Image.load_from_file(chemin)
	if img == null or img.is_empty():
		_aide.text = "Image illisible"
		Sons.jouer("refus")
		return
	_memoriser()
	plan.importer_image(img)
	_change()

# ------------------------------------------------------------------ affichage
func _dessiner_toile() -> void:
	var t := Vector2(plan.large, plan.long) * CASE
	_toile.draw_rect(Rect2(-Vector2.ONE, t + Vector2.ONE * 2), Jeu.BORD)
	_toile.draw_rect(Rect2(Vector2.ZERO, t), Color("080b1a"))
	for y in range(0, plan.long, 4):
		for x in range(0, plan.large, 4):
			if (x + y) % 8 == 0:
				_toile.draw_rect(Rect2(x * CASE, y * CASE, 4 * CASE, 4 * CASE), Color("0e1330"))
	var pal := Plan.palette()
	var bombe := outil in [Outil.BOMBER, Outil.CREUSER]
	for y in plan.long:
		for x in plan.large:
			var i := x + y * plan.large
			var v := plan.couleur[i]
			if v == 0:
				continue
			var r := plan.relief[i] - Plan.RELIEF_MAX
			var c := pal[v]
			if bombe: # on voit le relief pendant qu'on le sculpte
				c = Color.from_hsv(0.58 - r * 0.08, 0.5, 0.45 + r * 0.14)
			_toile.draw_rect(Rect2(x * CASE, y * CASE, CASE, CASE), c)
			if r != 0 and not bombe:
				_toile.draw_rect(Rect2(x * CASE, y * CASE, CASE, 1), Color(1, 1, 1, 0.12) if r > 0 else Color(0, 0, 0, 0.25))
	var sous := plan.module_en(_survol.x, _survol.y) if outil == Outil.MODULE and module_choisi == "" and _survol.x >= 0 else -1
	for porteuse in [true, false]:
		for i in plan.modules.size():
			var m := plan.modules[i]
			if Plan.module(m.id).porteuse == porteuse:
				_dessiner_module(m.id, Vector2i(m.x, m.y), Color.WHITE, Color.WHITE if i == sous else Color(Jeu.TEXTE_DOUX, 0.0 if porteuse else 0.5), m.get("m", false))
	if outil == Outil.MODULE:
		_dessiner_reperes()
	_toile.draw_rect(Rect2(t.x * 0.5, 0, 1, t.y), Color(Jeu.JOUEUR, 0.28 if symetrie else 0.08))
	_toile.draw_string(Jeu.police_texte, Vector2(t.x * 0.5 - 9, 8), "Nez", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(Jeu.TEXTE_DOUX, 0.7))
	if _survol.x < 0:
		return
	if outil == Outil.MODULE:
		if module_choisi == "":
			return
		var e := _place(_survol)
		var bord := Jeu.ENNEMI if e.refus != "" else (Jeu.VERT if libres(module_choisi) > 0 else (Jeu.ACCENT if Profil.credits >= Plan.module(module_choisi).prix else Jeu.ENNEMI))
		_dessiner_module(module_choisi, e.p, Color(1, 1, 1, 0.8), bord, e.m)
		var w := Plan.module(module_choisi).taille().x
		if symetrie and absi(plan.large - e.p.x - w - e.p.x) > 1:
			_dessiner_module(module_choisi, Vector2i(plan.large - e.p.x - w, e.p.y), Color(1, 1, 1, 0.45), Color(bord, 0.5), not e.m)
		if e.refus != "":
			_aide.text = e.refus
		elif libres(module_choisi) <= 0:
			_aide.text = "Achat et pose : %d cr" % Plan.module(module_choisi).prix
		else:
			_aide.text = TEXTES[Outil.MODULE]
	else:
		for q in _cases(_survol):
			_toile.draw_rect(Rect2(q.x * CASE + 0.5, q.y * CASE + 0.5, CASE - 1, CASE - 1), Color.WHITE, false, 1.0)

## Raccords des moteurs, centre de masse et poussée.
func _dessiner_reperes() -> void:
	for e in plan.moteurs():
		var r := Plan.rect(plan.modules[e.chambre])
		var bas := Vector2(r.position.x + r.size.x * 0.5, r.end.y) * CASE
		if e.tuyere < 0:
			_toile.draw_rect(Rect2(bas + Vector2(-9, 1), Vector2(19, 10)), Color(Jeu.FOND, 0.9))
			_toile.draw_string(Jeu.police_texte, bas + Vector2(-8, 9), "Tuy?", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Jeu.ENNEMI)
		else:
			_toile.draw_rect(Rect2(bas + Vector2(-r.size.x * CASE * 0.5, -1), Vector2(r.size.x * CASE, 2)), Jeu.VERT)
	var b := plan.bilan()
	if b.masse <= 4.5:
		return
	var m: Vector2 = (b.cm * CASE).round()
	var k: Vector2 = (b.cp * CASE).round()
	if b.poussee > 0.0:
		var c := Jeu.JOUEUR if b.desaxe <= 0.0 else Jeu.ENNEMI
		_toile.draw_line(k, Vector2(k.x, m.y), Color(c, 0.6), 1.0)
		_toile.draw_colored_polygon(PackedVector2Array([k + Vector2(-5, 3), k + Vector2(6, 3), k + Vector2(0.5, -4)]), c)
	_toile.draw_circle(m, 5.0, Color("05060f"))
	_toile.draw_circle(m, 4.0, Color("ffe795"))
	_toile.draw_rect(Rect2(m - Vector2(3, 3), Vector2(3, 3)), Color("05060f"))
	_toile.draw_rect(Rect2(m, Vector2(3, 3)), Color("05060f"))

func _dessiner_module(id: String, p: Vector2i, teinte_image: Color, bord: Color, retourne := false) -> void:
	var r := Rect2(Vector2(p) * CASE, Vector2(Plan.module(id).taille()) * CASE)
	_toile.draw_texture_rect(image_module(id), Rect2(r.position, r.size * Vector2(-1, 1)) if retourne else r, false, teinte_image)
	if bord.a > 0.0:
		_toile.draw_rect(Rect2(r.position + Vector2(0.5, 0.5), r.size - Vector2.ONE), bord, false, 1.0)

func _dessiner_nuancier() -> void:
	for i in _teintes.size():
		var r := Rect2((i % 8) * 11, (i / 8) * 11, 10, 10)
		_nuancier.draw_rect(r, Plan.palette()[_teintes[i]])
		if _teintes[i] >= LecteurVox.IDX_LUMIERE:
			_nuancier.draw_rect(Rect2(r.position + Vector2(4, 4), Vector2(2, 2)), Color.WHITE)
		if _teintes[i] == teinte:
			_nuancier.draw_rect(Rect2(r.position + Vector2(0.5, 0.5), r.size - Vector2.ONE), Color.WHITE, false, 1.0)
			_nuancier.draw_rect(Rect2(r.position - Vector2(0.5, 0.5), r.size + Vector2.ONE), Jeu.FOND, false, 1.0)
