## Mini-carte. Clic gauche : déplacer la caméra. Clic droit : envoyer la sélection.
class_name Minicarte
extends Control

var partie: Partie
var _glisse := false

func _ready() -> void:
	custom_minimum_size = Vector2(92, 92)
	mouse_filter = Control.MOUSE_FILTER_STOP

func _process(_d: float) -> void:
	queue_redraw()

func _vers(p: Vector3) -> Vector2:
	return (Vector2(p.x, p.z) / partie.secteur.taille + Vector2(0.5, 0.5)) * size

func _depuis(p: Vector2) -> Vector3:
	var q := (p / size - Vector2(0.5, 0.5)) * partie.secteur.taille
	return Vector3(q.x, 0, q.y)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			_glisse = e.pressed
			if e.pressed:
				partie.camera.suivi = null
				partie.camera.aller_a(_depuis(e.position))
		elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
			partie.commandes.ordre_aller(_depuis(e.position))
		accept_event()
	elif e is InputEventMouseMotion and _glisse:
		partie.camera.aller_a(_depuis(e.position))

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("05060f"))
	if partie is Aventure and is_instance_valid(partie.vaisseau) and partie.vaisseau.armature.hors_service("3_radar"):
		for i in 90: # radar détruit : de la neige
			draw_rect(Rect2(Vector2(randf(), randf()) * size, Vector2(randf_range(1, 9), 1)), Color(0.5, 0.65, 0.8, randf_range(0.1, 0.5)))
		draw_string(Jeu.police_texte, Vector2(8, size.y * 0.5 + 3), "Radar en panne", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Jeu.ENNEMI)
		return
	var k := size.x / partie.secteur.taille
	for n in partie.terrain.nebuleuses:
		draw_circle(_vers(n.pos), n.rayon * k, Color("38307a", 0.5), true, -1, false)
	for r in partie.terrain.rochers:
		if r.rayon > 0.0:
			draw_rect(Rect2(_vers(r.pos).floor(), Vector2.ONE), Color("67534b"))
	for e in partie.terrain.epaves:
		draw_rect(Rect2(_vers(e.pos).floor(), Vector2(2, 2)), Jeu.ACCENT)
	for a in partie.terrain.planetes if not (partie is Aventure and partie.arene) else []:
		if partie.secteur.mondes:
			draw_circle(_vers(a.pos), a.rayon * k, a.fiche.globe_moyen.darkened(0.25), true, -1, false)
			var camp := Factions.de_la_planete(Profil.planete_id(a.fiche))
			draw_arc(_vers(a.pos), a.rayon * k, 0, TAU, 24, Factions.fiche(camp).couleur if camp != "" else a.fiche.globe_clair, 1.0)
			continue
		draw_arc(_vers(a.pos), a.zone * k, 0, TAU, 24, a.fiche.globe_clair.darkened(0.15), 1.0)
	if partie is Aventure:
		for id in partie.balises:
			Balise.icone(self, _vers(partie.balises[id].position).floor())
	if not (partie is Aventure and partie.arene):
		var s := _vers(partie.terrain.station_pos).floor()
		draw_rect(Rect2(s - Vector2(2, 0), Vector2(5, 1)), Jeu.VERT)
		draw_rect(Rect2(s - Vector2(0, 2), Vector2(1, 5)), Jeu.VERT)
	if partie is Aventure:
		for c in partie.comptoirs:
			var q := _vers(c.pos).floor()
			var camp := Factions.du_comptoir(c.id)
			var t := Factions.fiche(camp).couleur if camp != "" else Jeu.VERT
			draw_rect(Rect2(q - Vector2(2, 0), Vector2(5, 1)), t)
			draw_rect(Rect2(q - Vector2(0, 2), Vector2(1, 5)), t)
	var clignote := fmod(partie.temps, 1.0) < 0.6
	if partie is Aventure and Reseau.actif():
		for r in Reseau.pings.actifs: # les repères des alliés
			var q := _vers(r.pos).clamp(Vector2(4, 4), size - Vector2(4, 4)).floor()
			var teinte: Color = Pings.MESSAGES[r.id][2]
			draw_arc(q, 3.0 + fmod(partie.temps, 0.9) * 5.0, 0, TAU, 14, teinte, 1.0)
			draw_rect(Rect2(q - Vector2.ONE, Vector2(3, 3)), teinte)
	for n in partie.nids:
		if partie is Aventure and not (n.repere and partie.connu(n)):
			continue
		draw_rect(Rect2(_vers(n.position).floor() - Vector2(2, 2), Vector2(5, 5)), Jeu.ENNEMI, false, 1.0)
	for v in partie.amis:
		draw_rect(Rect2(_vers(v.position).floor() - Vector2.ONE, Vector2(3, 3)), Jeu.JOUEUR)
	for v: Vaisseau in partie.flottes[1]:
		if v.repere and (not partie is Aventure or partie.connu(v)):
			draw_rect(Rect2(_vers(v.position).floor(), Vector2.ONE * (3 if v == partie.boss and clignote or v.jumeau and not v.jumeau.pnj else 1)), Factions.fiche(v.faction).couleur if v.epargne else Jeu.ENNEMI)
	if partie.commandes.conduite: # au volant : une flèche dans le sens du vaisseau
		var v := partie.commandes.conduite
		var o := _vers(v.position).clamp(Vector2.ZERO, size) # hors du secteur, il reste au bord
		var d := Vector2(v.avant().x, v.avant().z)
		draw_line(o, o + d * 6.0, Color.WHITE, 1.0)
		var missiles := partie.projectiles.menaces(v)
		if not missiles.is_empty() and fmod(partie.temps, 0.24) < 0.16: # trop près pour l'échelle de la carte : on montre d'où ils viennent
			draw_arc(o, 11.0, 0, TAU, 20, Jeu.ENNEMI, 1.0)
			for t in missiles:
				var q := Vector2(t.pos.x - v.position.x, t.pos.z - v.position.z).normalized() * 11.0
				draw_rect(Rect2((o + q).floor() - Vector2.ONE, Vector2(3, 3)), Jeu.ENNEMI)
		draw_rect(Rect2(o.floor() - Vector2.ONE, Vector2(3, 3)), Color.WHITE)
		return
	for v: Vaisseau in partie.flottes[0]:
		var gros := 2 if v.demi_long > 40.0 else 1
		draw_rect(Rect2(_vers(v.position).floor(), Vector2.ONE * gros), Color.WHITE if v in partie.commandes.selection else Jeu.JOUEUR)
	# zone vue par la caméra
	var t := partie.get_viewport().get_visible_rect().size
	var pts := PackedVector2Array()
	for c in [Vector2.ZERO, Vector2(t.x, 0), t, Vector2(0, t.y), Vector2.ZERO]:
		pts.append(_vers(partie.camera.sol_sous(c, partie.camera.hauteur)).clamp(Vector2.ZERO, size - Vector2.ONE).round())
	draw_polyline(pts, Color(1, 1, 1, 0.45), 1.0)
