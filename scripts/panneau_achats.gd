## Mode essai (donnees/essai.tres) : acheter des matières et des armes sans quitter la planète.
class_name PanneauAchats
extends Control

const LOT := 10

var surface: Surface
var _v: VBoxContainer
var _page := 0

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
	p.add_theme_stylebox_override("panel", Jeu.boite(Jeu.FOND, Jeu.ACCENT, 8))
	p.custom_minimum_size = Vector2(470, 280)
	centre.add_child(p)
	_v = VBoxContainer.new()
	_v.add_theme_constant_override("separation", 4)
	p.add_child(_v)
	refaire()

func _label(p: Control, t: String, c: Color, large := 0.0) -> Label:
	var l := Label.new()
	l.text = t
	l.custom_minimum_size.x = large
	l.clip_text = large > 0.0
	l.add_theme_color_override("font_color", c)
	p.add_child(l)
	return l

func _bouton(p: Control, t: String, large: float, action: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.clip_text = true
	b.custom_minimum_size = Vector2(large, 15)
	b.pressed.connect(func() -> void:
		action.call()
		if is_inside_tree():
			refaire())
	p.add_child(b)
	return b

func refaire() -> void:
	for e in _v.get_children():
		_v.remove_child(e)
		e.queue_free()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 3)
	_v.add_child(h)
	for i in 2:
		var b := _bouton(h, ["Matières", "Armes des machines"][i], 120, func() -> void: _page = i)
		b.add_theme_color_override("font_color", Jeu.ACCENT if i == _page else Jeu.TEXTE_DOUX)
	var vide := Control.new()
	vide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(vide)
	_bouton(h, Touches.texte("Fermer ({acheter})"), 90, func() -> void: surface.interface.ouvrir_achats())
	if _page == 0:
		_matieres()
	else:
		_armes()

func _matieres() -> void:
	var c := surface.colonie
	_label(_v, "Soute %d/%d      base %d/%d" % [Profil.charge(), Profil.places(), c.charge(), c.places()], Jeu.TEXTE_DOUX)
	var g := GridContainer.new()
	g.columns = 6
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 2)
	_v.add_child(g)
	for id: String in Profil.ressources():
		var f := Profil.ressource(id)
		_label(g, f.nom, f.couleur if f.couleur.get_luminance() > 0.12 else f.couleur.lightened(0.4), 82)
		_label(g, str(int(Profil.cale.get(id, 0)) + c.contient(id)), Jeu.TEXTE, 26)
		_bouton(g, "+%d" % LOT, 34, func() -> void:
			var pris := Profil.ranger(id, LOT)
			pris += c.ranger(id, LOT - pris) # la soute d'abord, puis le stock de la base
			Sons.jouer("achat" if pris > 0 else "refus", 0.6)
			if pris == 0:
				surface.message.emit("Soute et base pleines", Jeu.ENNEMI))
	var b := HBoxContainer.new()
	_v.add_child(b)
	_bouton(b, "Vider la soute", 110, func() -> void:
		for id in Profil.cale.keys():
			Profil.retirer(id, 99999)
		Sons.jouer("clic")).disabled = Profil.cale.is_empty()

## Chaque machine et ses places d'arme : un clic passe à l'arme suivante. Les machines déjà posées sont rééquipées tout de suite.
func _armes() -> void:
	for id in Armurerie.armes_sol(): # tout est en vente, rien ne se paie : autant tout avoir
		if not Profil.possede_arme(id):
			Profil.armes_sol[id] = true
	_label(_v, "Clique sur une arme pour la changer. Les machines déjà posées s'équipent aussitôt.", Jeu.TEXTE_DOUX)
	for f: DonneesMachine in Jeu.charger_fiches(Jeu.DOSSIER_MACHINES):
		if f.genre == DonneesMachine.Genre.ROUES:
			continue
		var m := Profil.id_mecha(f)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 3)
		_v.add_child(h)
		_label(h, f.nom, Jeu.TEXTE, 74)
		var l := Profil.armes_montees(m)
		for i in l.size():
			_bouton(h, "%d  %s" % [i + 1, Armurerie.fiche(l[i]).nom if l[i] != "" else "vide"], 122, func() -> void:
				Profil.changer_arme(m, i)
				surface.rearmer(m)
				Sons.jouer("achat", 0.6))

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and (e.keycode == KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		surface.interface.ouvrir_achats()
