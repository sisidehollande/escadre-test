## Petite fiche d'un vaisseau sélectionné, en bas de l'écran.
class_name CarteVaisseau
extends Control

var v: Vaisseau
var partie: Partie

func _init(vaisseau: Vaisseau, p: Partie) -> void:
	v = vaisseau
	partie = p
	custom_minimum_size = Vector2(42, 32)
	tooltip_text = "%s\n%s" % [v.fiche.nom, v.fiche.description]

func _process(_d: float) -> void:
	queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and is_instance_valid(v):
		if e.double_click:
			partie.camera.aller_a(v.position)
		else:
			partie.commandes.selectionner([v])
		accept_event()

func _draw() -> void:
	if not is_instance_valid(v) or not v.vivant:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(Jeu.FOND, 0.9))
	draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2.ONE), Jeu.BORD, false, 1.0)
	var img := v.modele.icone
	var t := img.get_size()
	var k := minf(1.0, minf(37.0 / t.x, 18.0 / t.y))
	draw_texture_rect(img, Rect2((Vector2(21, 11) - t * k * 0.5).round(), (t * k).round()), false)
	_barre(22, v.bouclier / maxf(v.bouclier_max, 1.0), Jeu.JOUEUR)
	_barre(25, v.coque / v.coque_max, Jeu.VERT if v.coque > v.coque_max * 0.5 else (Jeu.ACCENT if v.coque > v.coque_max * 0.25 else Jeu.ENNEMI))
	if v.fiche.capacite != DonneesVaisseau.Capacite.AUCUNE:
		_barre(28, 1.0 - v.recharge / v.fiche.recharge_capacite, Color.WHITE if v.recharge <= 0.0 else Color("5c6b83"))

func _barre(y: float, part: float, c: Color) -> void:
	draw_rect(Rect2(3, y, 36, 2), Color("05060f"))
	draw_rect(Rect2(3, y, roundf(36 * clampf(part, 0, 1)), 2), c)
