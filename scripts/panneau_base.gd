## Fenêtre de la base (touche B) : stock, échanges avec le vaisseau, raffineries et navette.
class_name PanneauBase
extends Control

const ROLES := ["Générateur", "Foreuse", "Relais", "Abri", "Plateforme", "Entrepôt", "Raffinerie", "Garage", "Tourelle", "Dôme", "Antiaérien"]

var surface: Surface
var _gauche: VBoxContainer
var _droite: VBoxContainer
var _titre: Label
var _signature := ""
var _barres: Array[Array] = []   ## [ProgressBar, dossier] des raffineries et navettes
var _attente := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var voile := ColorRect.new()
	voile.color = Color("05060f", 0.45)
	voile.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(voile)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	voile.add_child(centre)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Jeu.boite(Jeu.FOND, Jeu.JOUEUR, 8))
	p.custom_minimum_size = Vector2(500, 300)
	centre.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	_titre = _label("", Jeu.JOUEUR)
	_titre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(_titre)
	_bouton(h, Touches.texte("Fermer ({base})"), "", func() -> void: surface.interface.ouvrir_base(), 80)
	var c := HBoxContainer.new()
	c.add_theme_constant_override("separation", 12)
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(c)
	_gauche = _colonne(c, 262)
	_droite = _colonne(c, 208)
	refaire()

func _colonne(c: Control, large: float) -> VBoxContainer:
	var d := ScrollContainer.new()
	d.custom_minimum_size.x = large
	d.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	d.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.add_child(d)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d.add_child(v)
	return v

func _label(t: String, c: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_color_override("font_color", c)
	return l

func _bouton(p: Control, t: String, aide: String, action: Callable, large := 0.0) -> Button:
	var b := Button.new()
	b.text = t
	b.tooltip_text = aide
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(large, 15)
	b.pressed.connect(func() -> void:
		Sons.jouer("clic", 0.6)
		action.call()
		refaire())
	p.add_child(b)
	return b

func _process(delta: float) -> void:
	for b in _barres:
		b[0].value = b[1].t
	_attente -= delta
	if _attente <= 0.0: # on ne refait la fenêtre que si quelque chose a changé
		_attente = 0.4
		if _signature != _etat():
			refaire()

func _etat() -> String:
	var c := surface.colonie
	return str([c.stock, Profil.cale, c.batiments.map(func(b: Dictionary) -> Array: return [b.id, b.alimente, b.recette]), Profil.credits])

func refaire() -> void:
	_signature = _etat()
	_barres.clear()
	for v in [_gauche, _droite]:
		for e in v.get_children():
			v.remove_child(e)
			e.queue_free()
	var c := surface.colonie
	_titre.text = "Base de %s     stock %d/%d     courant %d/%d     %d cr/min" % [surface.planete.nom, c.charge(), c.places(), surface.conso_reseau, surface.production_reseau, int(c.rendement())]
	_stock(c)
	_production(c)

func _stock(c: Colonie) -> void:
	var g := GridContainer.new()
	g.columns = 6
	g.add_theme_constant_override("h_separation", 5)
	g.add_theme_constant_override("v_separation", 2)
	_gauche.add_child(g)
	for t in ["Matière", "Base", "", "", "Soute", "Navette"]:
		g.add_child(_label(t, Jeu.TEXTE_DOUX))
	var vide := true
	for id: String in Profil.ressources():
		var a := c.contient(id)
		var b := int(Profil.cale.get(id, 0))
		if a + b == 0:
			continue
		vide = false
		var f := Profil.ressource(id)
		g.add_child(_label(f.nom, f.couleur if f.couleur.get_luminance() > 0.12 else f.couleur.lightened(0.4)))
		g.add_child(_label(str(a), Jeu.TEXTE))
		_bouton(g, "<", "Déposer 10 à la base", _deposer.bind(id, 10), 18).disabled = b == 0 or c.charge() >= c.places()
		_bouton(g, ">", "Charger 10 dans le vaisseau", _charger.bind(id, 10), 18).disabled = a == 0 or Profil.charge() >= Profil.places()
		g.add_child(_label(str(b), Jeu.TEXTE))
		var garde := c.garder.has(id)
		_bouton(g, "Garder" if garde else "Vendre", "La navette vend cette matière, ou la laisse aux raffineries", func() -> void:
			if garde:
				c.garder.erase(id)
			else:
				c.garder[id] = true, 48).add_theme_color_override("font_color", Jeu.JOUEUR if garde else Jeu.TEXTE_DOUX)
	if vide:
		_gauche.add_child(_label("Rien en stock, ni à bord.", Jeu.TEXTE_DOUX))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 3)
	_gauche.add_child(h)
	_bouton(h, "Tout déposer", "Vide la soute dans le stock de la base", func() -> void:
		for id in Profil.cale.keys():
			_deposer(id, 9999), 82).disabled = Profil.cale.is_empty() or c.places() == 0
	_bouton(h, "Tout charger", "Remplit la soute, le plus cher d'abord", func() -> void:
		var ids := c.stock.keys()
		ids.sort_custom(func(a: String, b: String) -> bool: return Profil.ressource(a).prix > Profil.ressource(b).prix)
		for id in ids:
			_charger(id, 9999), 82).disabled = c.stock.is_empty()
	_bouton(h, "Faire le plein", "Air et carburant, avec la glace, le propergol et l'air comprimé du stock", func() -> void:
		var n := 0
		while n < 60 and Profil.recycler(c.stock) != "":
			n += 1
		if n == 0:
			surface.message.emit("Rien pour faire le plein, ou réserves déjà pleines", Jeu.TEXTE_DOUX), 86)

func _deposer(id: String, n: int) -> void:
	var c := surface.colonie
	var q := c.ranger(id, mini(n, int(Profil.cale.get(id, 0))))
	Profil.retirer(id, q)

func _charger(id: String, n: int) -> void:
	var c := surface.colonie
	var q := Profil.ranger(id, mini(n, c.contient(id)))
	c.retirer(id, q)

func _production(c: Colonie) -> void:
	if not c.active():
		for t in ["Pas encore de base ici.", "", "1. Pose un générateur (8 fer).", "2. Pose une foreuse sur un gisement", "    proche (10 fer).", "3. Un entrepôt agrandit le stock,", "    une raffinerie multiplie les prix,", "    une plateforme vend toute seule.", "", "Le fer se trouve dans les astéroïdes."]:
			_droite.add_child(_label(t, Jeu.TEXTE if t.begins_with("Pas") else Jeu.TEXTE_DOUX))
		return
	var compte := {}
	for b in c.batiments:
		var role := Colonie.fiche_batiment(b.id).role
		if not role in [DonneesBatiment.Role.ATELIER, DonneesBatiment.Role.PLATEFORME]:
			var n: Array = compte.get(b.id, [0, 0])
			compte[b.id] = [n[0] + 1, n[1] + int(b.alimente)]
	for b in c.batiments:
		var d := Colonie.fiche_batiment(b.id)
		if d.role == DonneesBatiment.Role.ATELIER:
			_raffinerie(b)
		elif d.role == DonneesBatiment.Role.PLATEFORME:
			_droite.add_child(_label("Navette" if b.alimente else "Navette : pas de courant", Jeu.JOUEUR if b.alimente else Jeu.ENNEMI))
			_droite.add_child(_label("%d places, vend à %d %% du prix" % [Colonie.NAVETTE_PLACES, int(Colonie.NAVETTE_PRIX * 100)], Jeu.TEXTE_DOUX))
			_barre(b, Colonie.NAVETTE_PERIODE, Jeu.VERT)
	_droite.add_child(_label("Bâtiments", Jeu.JOUEUR))
	for id: String in compte:
		var n: Array = compte[id]
		_droite.add_child(_label("%d x %s%s" % [n[0], Colonie.fiche_batiment(id).nom, "" if n[0] == n[1] else "  (%d sans courant)" % (n[0] - n[1])], Jeu.TEXTE if n[0] == n[1] else Jeu.ENNEMI))
	if c.gains > 0:
		_droite.add_child(_label("Navettes : %d cr gagnés" % c.gains, Jeu.ACCENT))

func _raffinerie(b: Dictionary) -> void:
	var r: DonneesRecette = Colonie.recettes().get(b.recette)
	var h := HBoxContainer.new()
	_droite.add_child(h)
	var t := _label("Raffinerie" if b.alimente else "Raffinerie : pas de courant", Jeu.JOUEUR if b.alimente else Jeu.ENNEMI)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	_bouton(h, r.nom if r else "Choisir", "Changer de recette", func() -> void:
		var l := Colonie.recettes().keys()
		b.recette = l[(l.find(b.recette) + 1) % l.size()]
		b.t = 0.0, 84)
	if r == null:
		return
	var l := []
	for id: String in r.entree:
		l.append("%d %s" % [r.entree[id], Profil.ressource(id).nom])
	_droite.add_child(_label("%s" % " + ".join(l), Jeu.TEXTE_DOUX))
	_droite.add_child(_label("> %d %s en %d s (%d cr)" % [r.quantite, Profil.ressource(r.sortie).nom, int(r.duree), Profil.ressource(r.sortie).prix], Jeu.TEXTE_DOUX))
	_barre(b, r.duree, Profil.ressource(r.sortie).couleur)

func _barre(b: Dictionary, maxi_v: float, c: Color) -> void:
	var p := ProgressBar.new()
	p.custom_minimum_size = Vector2(200, 5)
	p.show_percentage = false
	p.max_value = maxi_v
	p.step = 0.05
	p.value = b.t
	p.add_theme_stylebox_override("background", Jeu.boite(Color("05060f"), Color("05060f"), 0))
	p.add_theme_stylebox_override("fill", Jeu.boite(c, c, 0))
	_droite.add_child(p)
	_barres.append([p, b])

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		surface.interface.ouvrir_base()
