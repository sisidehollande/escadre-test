## Fenêtre d'une base habitée (touche F) : vendre, acheter, demander des renseignements.
class_name PanneauPoste
extends Control

## Ils achètent un peu moins cher qu'en orbite, et vendent plus cher.
const RACHAT := 0.85
const VENTE := 1.6
const PRIX_CARTE := 60

var surface: Surface
var poste: Poste
var _v: VBoxContainer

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
	p.add_theme_stylebox_override("panel", Jeu.boite(Jeu.FOND, Jeu.VERT, 8))
	centre.add_child(p)
	_v = VBoxContainer.new()
	_v.add_theme_constant_override("separation", 4)
	_v.custom_minimum_size.x = 330
	p.add_child(_v)
	refaire()

func _label(t: String, c: Color, titre := false) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_color_override("font_color", c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 320
	if titre:
		l.add_theme_font_override("font", Jeu.police_titre)
		l.add_theme_font_size_override("font_size", 18)
	_v.add_child(l)
	return l

func _bouton(t: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(320, 17)
	b.pressed.connect(func() -> void:
		action.call()
		if is_inside_tree():
			refaire())
	_v.add_child(b)
	return b

func _prix(id: String, facteur: float) -> int:
	return maxi(roundi(Profil.ressource(id).prix * facteur), 1)

func refaire() -> void:
	for e in _v.get_children():
		_v.remove_child(e)
		e.queue_free()
	var f := poste.fiche
	_label(f.nom, Jeu.VERT, true)
	if not f.paroles.is_empty():
		_label("%s : « %s »" % [f.contact, f.paroles[(Profil.escales + int(poste.centre.x)) % f.paroles.size()]], Jeu.TEXTE_DOUX)
	_label("Ici, l'air est filtré : tes machines se rechargent et se réparent.", Jeu.TEXTE)
	_label("%s     Soute %d/%d" % [Profil.texte_credits(), Profil.charge(), Profil.places()], Jeu.ACCENT)
	var total := 0
	for id: String in Profil.cale:
		total += _prix(id, RACHAT) * int(Profil.cale[id])
	_bouton("Vendre toute la soute : %d cr" % total, func() -> void:
		for id: String in Profil.cale.keys():
			var q := Profil.retirer(id, 99999)
			Profil.credits += _prix(id, RACHAT) * q
		Sons.jouer("achat")).disabled = total == 0
	for id: String in f.ventes:
		var c := _prix(id, VENTE) * 5
		_bouton("Acheter 5 %s : %d cr" % [Profil.ressource(id).nom.to_lower(), c], func() -> void:
			if Profil.places() - Profil.charge() >= 5 and Profil.payer(c):
				Profil.ranger(id, 5)
				Sons.jouer("achat")
			else:
				Sons.jouer("refus")).disabled = Profil.credits < c or Profil.places() - Profil.charge() < 5
	var cle := "carte:" + f.nom
	_bouton("Carte déjà achetée" if Profil.primes.has(cle) else "Acheter leur carte (gisements, camps, bases) : %d cr" % PRIX_CARTE, func() -> void:
		if Profil.payer(PRIX_CARTE):
			Profil.primes[cle] = true
			surface.tout_reveler()
			Sons.jouer("sonar")
		else:
			Sons.jouer("refus")).disabled = Profil.primes.has(cle) or Profil.credits < PRIX_CARTE
	_bouton(Touches.texte("Repartir ({accoster})"), func() -> void: surface.interface.ouvrir_poste())

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		surface.interface.ouvrir_poste()
