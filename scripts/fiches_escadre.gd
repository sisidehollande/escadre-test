## Vue d'ensemble dans l'espace : une fiche par vaisseau en vol, comme pour les machines au sol.
## Clic ou chiffre : choisir. Double-clic : prendre ses commandes.
class_name FichesEscadre
extends Control

const LARGE := 80.0
const HAUT := 33.0

var a: Aventure

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

func _process(_d: float) -> void:
	var n := a.en_vol.size()
	visible = a.commandes.conduite == null and not a.fini and not a.en_descente and n > 0
	if not visible:
		return
	var ecran := get_viewport_rect().size
	var par_rang := maxi(int((ecran.x - 162.0 - 122.0) / (LARGE + 3.0)), 1)
	size = Vector2(minf(n, par_rang) * (LARGE + 3.0), ceilf(float(n) / par_rang) * (HAUT + 3.0))
	position = Vector2(162.0, ecran.y - 16.0 - size.y)
	queue_redraw()

func _place(i: int) -> Rect2:
	var par_rang := maxi(int(size.x / (LARGE + 3.0)), 1)
	return Rect2((i % par_rang) * (LARGE + 3.0), (i / par_rang) * (HAUT + 3.0), LARGE, HAUT)

func _gui_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		return
	var l := a.en_vol.values()
	for i in l.size():
		if _place(i).has_point(e.position) and is_instance_valid(l[i]):
			accept_event()
			if e.double_click:
				a.piloter(l[i])
			else:
				(a.commandes as CommandesAventure).choisir(l[i], e.shift_pressed)
			return

func _ecrire(t: String, p: Vector2, c: Color) -> void:
	draw_string(Jeu.police_texte, p, t, HORIZONTAL_ALIGNMENT_LEFT, LARGE - 6.0, 8, c)

func _draw() -> void:
	var cles := a.en_vol.keys()
	for i in cles.size():
		var v: Vaisseau = a.en_vol[cles[i]]
		if not is_instance_valid(v):
			continue
		var r := _place(i)
		var choisi: bool = v in a.commandes.selection
		draw_rect(r, Color(Jeu.FOND, 0.9))
		draw_rect(Rect2(r.position + Vector2(0.5, 0.5), r.size - Vector2.ONE), Jeu.JOUEUR if choisi else Jeu.BORD, false, 1.0)
		_ecrire("%d %s" % [i + 1, v.fiche.nom], r.position + Vector2(4, 10), Color.WHITE if choisi else Jeu.TEXTE)
		var etat := a.etat_de(cles[i])
		_ecrire(etat if v != a.vaisseau else "Ton vaisseau", r.position + Vector2(4, 20), Jeu.ENNEMI if etat == "Attaque" else (Jeu.VERT if v == a.vaisseau else Jeu.TEXTE_DOUX))
		var part := clampf(v.coque / v.coque_max, 0.0, 1.0)
		draw_rect(Rect2(r.position + Vector2(4, 26), Vector2(LARGE - 8, 3)), Color("05060f"))
		draw_rect(Rect2(r.position + Vector2(4, 26), Vector2(roundf((LARGE - 8) * part), 3)), Jeu.VERT if part > 0.4 else Jeu.ENNEMI)
