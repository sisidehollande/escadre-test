## Dessine par-dessus le jeu : sélection, barres de vie, trajectoires, flèches au bord de l'écran.
class_name Surcouche
extends Control

var partie: Partie
var _marques: Array[Dictionary] = []
var _textes: Array[Dictionary] = []
var _etiquettes: Array[Rect2] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func marque(p: Vector3, c: Color) -> void:
	_marques.append({"p": p, "c": c, "t": 0.0})

func texte(t: String, p: Vector3, c: Color) -> void:
	_textes.append({"s": t, "p": p, "c": c, "t": 0.0})

func _process(d: float) -> void:
	for l in [_marques, _textes]:
		for m in l:
			m.t += d
	_marques = _marques.filter(func(m: Dictionary) -> bool: return m.t < 0.5)
	_textes = _textes.filter(func(m: Dictionary) -> bool: return m.t < 1.4)
	queue_redraw()

func _ecran(p: Vector3) -> Vector2:
	return partie.camera.unproject_position(p).round()

## Taille en pixels d'une longueur placée à la position p.
func _pixels(p: Vector3, longueur: float) -> float:
	var cam := partie.camera
	var dist := maxf((p - cam.global_position).dot(-cam.global_basis.z), 1.0)
	return longueur * size.y * 0.5 / (tan(deg_to_rad(cam.fov) * 0.5) * dist)

var choc := {"part": 0.0, "t": -9.0} ## dernier choc du vaisseau conduit

func _draw() -> void:
	if partie == null:
		return
	var cmd := partie.commandes
	if cmd.conduite and is_instance_valid(cmd.conduite):
		_cockpit(cmd.conduite)
		Jeu.dessiner_choc(self, choc.part, partie.temps - choc.t)
	for v in cmd.selection:
		_trajet(v)
	for flotte in partie.flottes:
		for v: Vaisseau in flotte:
			if v.visible:
				if v != cmd.conduite:
					_vaisseau(v, v in cmd.selection, v == cmd.survol)
	for v in partie.amis:
		_vaisseau(v, false, false)
	if cmd.visee and cmd.visee_angle != INF:
		var av := Vector3(-sin(cmd.visee_angle), 0, -cos(cmd.visee_angle))
		for i in cmd.places.size():
			var l := cmd.selection[i].demi_long if i < cmd.selection.size() else 10.0
			_fleche_sol(cmd.places[i] + Vector3(0, cmd.selection[i].altitude if i < cmd.selection.size() else 0.0, 0), av, l, Jeu.JOUEUR)
	for m in _marques:
		var c := _ecran(m.p)
		var r := roundf(lerpf(12.0, 3.0, m.t / 0.5))
		for s in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_rect(Rect2(c + s * r - Vector2(1, 1), Vector2(2, 2)), m.c)
	for t in _textes:
		var c := _ecran(t.p) - Vector2(8, 10 + t.t * 16.0)
		_ecrire(t.s, c.round(), t.c)
	if cmd.cadre:
		var r := Rect2(cmd.cadre_debut, Vector2.ZERO).expand(cmd.cadre_fin)
		draw_rect(Rect2(r.position.round(), r.size.round()), Color(Jeu.JOUEUR, 0.12))
		draw_rect(Rect2(r.position.round() + Vector2(0.5, 0.5), r.size.round()), Jeu.JOUEUR, false, 1.0)
	_indicateurs()

## Vitesse affichée, dans la même unité qu'au sol.
static func kmh(v: Vaisseau) -> String:
	return "%d km/h" % roundi((v.vel + Vector3.UP * v._vit_y).length() * CameraTactique.pilotage().kmh)

## Tableau de bord du vaisseau que l'on conduit.
func _cockpit(v: Vaisseau) -> void:
	HudVol.voile(self, v.voile_g)
	_nez(v)
	_alerter(v)
	_canons(v, _viseur())
	_missiles(v, _viseur())
	HudMissiles.reserve(self, v.reserve, Vector2(11, size.y - 57))
	var y := size.y - 52.0
	draw_rect(Rect2(6, y, 160, 46), Color(Jeu.FOND, 0.85))
	draw_rect(Rect2(6.5, y + 0.5, 159, 45), Jeu.JOUEUR.darkened(0.3), false, 1.0)
	_ecrire(v.fiche.nom, Vector2(11, y + 10), Jeu.JOUEUR)
	var vit := kmh(v)
	_ecrire(vit, Vector2(160 - HudMissiles._largeur(vit), y + 10), Color.WHITE)
	_ecrire(HudVol.texte_g(v.g_subis), Vector2(84, y + 10), HudVol.teinte_g(v.g_subis))
	var b := [["Coque", v.coque / v.coque_max, Jeu.VERT], ["Bouclier", v.bouclier / maxf(v.bouclier_max, 1.0), Jeu.JOUEUR], ["Capacité", 1.0 - v.recharge / v.fiche.recharge_capacite, Color.WHITE], ["Altitude", (v.hauteur + v.plafond()) / (v.plafond() * 2.0), Jeu.ACCENT]]
	for i in 4:
		var o := Vector2(11 + 77 * (i % 2), y + 20 + 13 * (i / 2))
		_ecrire(b[i][0], o + Vector2(0, 2), Jeu.TEXTE_DOUX)
		draw_rect(Rect2(o.x, o.y + 4, 70, 3), Color("05060f"))
		draw_rect(Rect2(o.x, o.y + 4, roundf(70 * clampf(b[i][1], 0, 1)), 3), b[i][2])
	Schema.dessiner(self, Vector2(size.x - 116, size.y - 6 - Schema.TAILLE.y), v.armature, v.modele, v.repare, (v.vel + Vector3.UP * v._vit_y).length() < Armature.reglages().vitesse_max or v.armature.en_feu(), partie.temps)
	Schema.parasites(self, size, 1.0 - v.armature.rendement("2_optique"))

## Un danger, et la touche qui en sort. Un missile passe avant : son alerte est dessinée par _missiles().
func _alerter(v: Vaisseau) -> void:
	var o := v.position + Vector3.UP * v.vue().y
	HudVol.elan(self, partie.camera, o, v.vitesse(), partie.camera.direction_visee())
	if not partie.projectiles.menaces(v).is_empty() and not v.armature.hors_service("3_radar"):
		return
	var y := roundf(size.y * 0.5) - 84.0
	if v.urgence == Vaisseau.Urgence.AUCUNE and v.choc_dans < INF:
		HudVol.danger(self, "OBSTACLE", y, "frein", "arrêt d'urgence", partie.temps)
	elif v.armature.en_feu() and not v.repare:
		HudVol.danger(self, "FEU À BORD", y, "reparer", "éteindre", partie.temps)
	elif v.armature.hors_service("5_moteur") and not v.repare:
		HudVol.danger(self, "MOTEURS MORTS", y, "reparer", "réparer", partie.temps)

## Missiles : ceux qui arrivent, et la cible que l'arme en main accroche.
func _missiles(v: Vaisseau, c: Vector2) -> void:
	var arrivent := partie.projectiles.menaces(v)
	if v.rayon_sur_nous > 0.0:
		HudVol.danger(self, "LASER EN CHARGE", roundf(size.y * 0.5) - (122.0 if arrivent.is_empty() else 148.0), "", "Écarte-toi, ou garde ton bouclier levé" if v.bouclier > 0.0 else "Écarte-toi", partie.temps)
	HudMissiles.alerte(self, partie.camera, v, arrivent, v.radar_sur_nous > 0.0, partie.temps, v.armature.hors_service("3_radar"))
	if not v.tir_manuel:
		return
	var vus := {}
	for t in v.tourelles:
		var a := t.arme
		if a.verrouillage <= 0.0 or vus.has(a.nom) or v.armes_en_main != "" and v.armes_en_main != a.nom:
			continue
		vus[a.nom] = true
		if v.armes_en_main == a.nom or v.tourelles.all(func(x: Tourelle) -> bool: return x.arme.nom == a.nom):
			HudMissiles.cone(self, partie.camera, c, a)
		var k: Dictionary = v.verrous.get(a.nom, {})
		if not k.is_empty() and is_instance_valid(k.cible) and (v.armes_en_main != "" or k.part >= 1.0 or vus.size() == 1):
			HudMissiles.accrochage(self, partie.camera, a, k.cible.position, k.part, k.voit, partie.temps)

## Place du viseur à l'écran : au centre, sauf quand on regarde ailleurs (C).
func _viseur() -> Vector2:
	var cam := partie.camera
	if cam.regard.length() < 0.01:
		return (size * 0.5).round()
	_ecrire("Regard libre", Vector2(roundf(size.x * 0.5) - 26, 30), Jeu.TEXTE_DOUX)
	var p := cam.oeil_visee() + cam.direction_visee() * 1500.0
	return _ecran(p) if not cam.is_position_behind(p) else Vector2(-99, -99)

## Petit repère du nez : le vaisseau vole vers lui, puis il rejoint le viseur.
func _nez(v: Vaisseau) -> void:
	var p := v.position + Vector3.UP * v.vue().y - v._corps.global_basis.z.normalized() * 1500.0
	if partie.camera.is_position_behind(p):
		return
	var e := _ecran(p)
	if e.distance_to(size * 0.5) < 9.0 and partie.camera.regard.length() < 0.01:
		return
	var t := Color(Jeu.JOUEUR, 0.8)
	draw_arc(e + Vector2(0.5, 0.5), 3.0, 0, TAU, 10, t, 1.0)
	draw_rect(Rect2(e + Vector2(-8, 0), Vector2(4, 1)), t)
	draw_rect(Rect2(e + Vector2(5, 0), Vector2(4, 1)), t)

## Viseur des canons : croix là où l'on pointe, cadre sur l'ennemi pris pour cible, petit cercle là où chaque arme regarde vraiment.
func _canons(v: Vaisseau, c: Vector2) -> void:
	var cible := v.cible_tir if is_instance_valid(v.cible_tir) else null
	var canon := Commandes.canon_d_avance(v)
	var t := Jeu.ENNEMI if cible else Jeu.TEXTE
	if cible and canon and Balistique.perforant(canon.arme): # vert : l'obus percera, rouge : non
		var p := Balistique.pronostic(canon.arme, v.position, cible, v.vitesse())
		t = p if p != Color.WHITE else Jeu.TEXTE
	if cible and canon and not Balistique.assistee():
		_repere_d_avance(v, cible, canon, t)
	for q in [Vector2(-8, 0), Vector2(5, 0), Vector2(0, -8), Vector2(0, 5)]:
		draw_rect(Rect2(c + q, Vector2(4, 1) if q.y == 0 else Vector2(1, 4)), t)
	if cible and cible == v.cible_radar(): # le cadre du radar dit déjà tout
		cible = null
	if cible and not partie.camera.is_position_behind(cible.position):
		var loin := v.position.distance_to(cible.position) - v.demi_long * 0.5
		var portee := 0.0
		for a in v.tourelles:
			if v.armes_en_main == "" or v.armes_en_main == a.arme.nom:
				portee = maxf(portee, a.portee_manuelle())
		var assez := loin < portee * (1.25 if portee > 0.0 else 0.0)
		var q := Jeu.ENNEMI if assez else Jeu.TEXTE_DOUX
		var e := _ecran(cible.position)
		draw_rect(Rect2(e - Vector2(8, 8), Vector2(17, 17)), q, false, 1.0)
		var pannes := cible.armature.soucis().filter(func(o: Armature.Organe) -> bool: return o.pv <= 0.0)
		for i in mini(pannes.size(), 3): # ce qu'on lui a déjà cassé
			_ecrire(pannes[i].fiche.court, (e + Vector2(-Jeu.police_texte.get_string_size(pannes[i].fiche.court, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x * 0.5, 27 + i * 9)).round(), Color(Jeu.ACCENT, 0.85))
		var d := str(int(loin / 10.0)) if assez else "%d  trop loin" % int(loin / 10.0)
		_ecrire(d, (e + Vector2(-Jeu.police_texte.get_string_size(d, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x * 0.5, 18)).round(), q) # dessous : à côté, il y a le repère d'avance
	if not v.tir_manuel:
		return
	var gros: Tourelle = null
	for a in v.tourelles: # le gros laser le plus avancé
		if a.arme.type == DonneesArme.Type.FAISCEAU and (v.armes_en_main == "" or v.armes_en_main == a.arme.nom) and not (a.organe and a.organe.pv <= 0.0):
			if gros == null or a.tient + a.part_charge > gros.tient + gros.part_charge or a.tient + a.part_charge == 0.0 and gros.tient + gros.part_charge == 0.0 and a.refroidie() > gros.refroidie():
				gros = a
	if gros:
		HudVol.jauge_laser(self, c, gros.arme, gros.part_charge, gros.tient, gros.refroidie(), v.armes_en_main != "")
	var vues := {}
	for a in v.tourelles:
		if vues.get(a.arme.nom, 0) >= 2 or v.armes_en_main != "" and v.armes_en_main != a.arme.nom:
			continue
		vues[a.arme.nom] = int(vues.get(a.arme.nom, 0)) + 1
		var p := a.global_position + a.direction() * a.global_position.distance_to(v.point_tir)
		if partie.camera.is_position_behind(p):
			continue
		var e := _ecran(p)
		if e.distance_to(c) > 6.0 and Rect2(Vector2.ZERO, size).has_point(e):
			draw_arc(e + Vector2(0.5, 0.5), 3.5, 0, TAU, 10, Color(a.arme.couleur, 0.85), 1.0)

## Le rond à viser pour que l'obus et la cible arrivent ensemble.
func _repere_d_avance(v: Vaisseau, e: Vaisseau, canon: Tourelle, t: Color) -> void:
	var p := Commandes.point_d_avance(v, e)
	if partie.camera.is_position_behind(p) or v.position.distance_to(p) > Commandes.portee_reelle(v, canon, p) * 1.15:
		return
	HudVol.repere_d_avance(self, _ecran(e.position), _ecran(p), t)

func _ecrire(s: String, p: Vector2, c: Color) -> void:
	draw_string(Jeu.police_texte, p + Vector2(1, 1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Jeu.FOND)
	draw_string(Jeu.police_texte, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, c)

func _trajet(v: Vaisseau) -> void:
	var but := Vector3.INF
	var c := Jeu.JOUEUR
	if v.ordre == Vaisseau.Ordre.ALLER:
		but = Vector3(v.destination.x, v.altitude, v.destination.z)
	elif v.ordre == Vaisseau.Ordre.ATTAQUER and is_instance_valid(v.cible):
		but = v.cible.position
		c = Jeu.ENNEMI
	if but == Vector3.INF:
		return
	_pointilles(_ecran(v.position), _ecran(but), Color(c, 0.6))
	if v.ordre == Vaisseau.Ordre.ALLER:
		draw_rect(Rect2(_ecran(but) - Vector2(1, 1), Vector2(3, 3)), c, false, 1.0)

func _pointilles(a: Vector2, b: Vector2, c: Color) -> void:
	var l := a.distance_to(b)
	if l > 3000.0 or l < 2.0:
		return
	var d := (b - a) / l
	var k := fmod(partie.temps * 14.0, 8.0)
	while k < l:
		var p := a + d * k
		if p.x > -5 and p.y > -5 and p.x < size.x + 5 and p.y < size.y + 5:
			draw_rect(Rect2(p.round(), Vector2(1, 1)), c)
			draw_rect(Rect2((p + d * 2.0).round(), Vector2(1, 1)), c)
		k += 8.0

func _fleche_sol(p: Vector3, av: Vector3, l: float, c: Color) -> void:
	var cote := av.rotated(Vector3.UP, PI / 2)
	var pts := PackedVector2Array([_ecran(p + av * l), _ecran(p - av * l * 0.7 + cote * l * 0.5), _ecran(p - av * l * 0.4), _ecran(p - av * l * 0.7 - cote * l * 0.5), _ecran(p + av * l)])
	draw_polyline(pts, c, 1.0)

## Tige verticale entre le vaisseau et le plan de jeu : c'est elle qui fait lire l'altitude.
func _tige(v: Vaisseau, choisi: bool) -> void:
	if absf(v.hauteur) < 20.0 and not (choisi and absf(v.altitude) > 20.0):
		return
	var pied := Vector3(v.position.x, 0, v.position.z)
	var a := _ecran(v.position)
	var b := _ecran(pied)
	var c := Color(Jeu.JOUEUR if v.camp == Vaisseau.JOUEUR else Jeu.ENNEMI, 0.75 if choisi else 0.38)
	draw_line(a, b, c, 1.0)
	var r := clampf(v.demi_long * 0.35, 6.0, 30.0)
	var anneau := PackedVector2Array()
	for i in 13:
		anneau.append(_ecran(pied + Vector3(sin(TAU * i / 12.0), 0, cos(TAU * i / 12.0)) * r))
	draw_polyline(anneau, c, 1.0)
	if choisi:
		_ecrire("%+d" % int(v.altitude), b + Vector2(5, 3), c)

func _vaisseau(v: Vaisseau, choisi: bool, survole: bool) -> void:
	_tige(v, choisi)
	if v.lance_charge > 0.0: # trajectoire de la lance pendant la charge
		var a := _ecran(v.position + v.lance_dir * v.demi_long)
		var b := _ecran(v.position + v.lance_dir * Vaisseau.PORTEE_LANCE)
		draw_line(a, b, Color(Vaisseau.COULEUR_MOTEUR[v.camp], 0.35 + 0.35 * sin(partie.temps * 40.0)), maxf(_pixels(v.position, 20.0), 1.0))
	var c := _ecran(v.position)
	var r := maxf(roundf(_pixels(v.position, v.demi_long * 0.8 + v.demi_large * 0.3)), 6.0)
	if c.x < -r or c.y < -r or c.x > size.x + r or c.y > size.y + r:
		return
	var coul := Jeu.JOUEUR if v.camp == Vaisseau.JOUEUR else Jeu.ENNEMI
	if v.faction != "" and v.position.distance_to(partie.camera.global_position) < 2600.0: # son emblème, au-dessus de lui
		coul = Factions.fiche(v.faction).couleur
		Factions.embleme(self, v.faction, (c + Vector2(-4, -r - 18)).round(), coul if v.camp == Vaisseau.JOUEUR or v.epargne else Jeu.ENNEMI)
	if choisi or survole:
		var l := maxf(roundf(r * 0.3), 3.0)
		for s in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var coin: Vector2 = c + s * r
			var t := Color(coul, 1.0 if choisi else 0.6)
			draw_rect(Rect2(coin - Vector2(l if s.x > 0 else 0.0, 0), Vector2(l, 1)), t)
			draw_rect(Rect2(coin - Vector2(0, l if s.y > 0 else 0.0), Vector2(1, l)), t)
	if choisi or survole or v.coque < v.coque_max * 0.995 and v.demi_long > 14.0:
		var larg := clampf(r * 1.3, 10.0, 60.0)
		var o := (c + Vector2(-larg * 0.5, -r - 5)).round()
		_barre(o, larg, v.coque / v.coque_max, Jeu.VERT if v.coque > v.coque_max * 0.5 else (Jeu.ACCENT if v.coque > v.coque_max * 0.25 else Jeu.ENNEMI))
		if v.bouclier_max > 0.0:
			_barre(o - Vector2(0, 3), larg, v.bouclier / v.bouclier_max, Jeu.JOUEUR)
	if survole:
		_ecrire(v.fiche.nom, c + Vector2(-Jeu.police_texte.get_string_size(v.fiche.nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x * 0.5, r + 11).round(), coul)
	if v.jumeau and not v.jumeau.pnj and not v.furtif and v.position.distance_to(partie.camera.global_position) < 4000.0: # le nom du joueur
		var t := Reseau.pseudo_de(v.jumeau.peer)
		_ecrire(t, c + Vector2(-Jeu.police_texte.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x * 0.5, -r - 11).round(), coul)
	if v.groupe > 0:
		_ecrire(str(v.groupe), c + Vector2(r + 2, r), Jeu.TEXTE_DOUX)

func _barre(p: Vector2, l: float, part: float, c: Color) -> void:
	draw_rect(Rect2(p - Vector2(1, 1), Vector2(l + 2, 4)), Color(Jeu.FOND, 0.85))
	draw_rect(Rect2(p, Vector2(roundf(l * clampf(part, 0, 1)), 2)), c)

## Nom d'une vraie planète, au-dessus d'elle, avec la distance de son sol.
func _nommer_monde(a: Dictionary) -> void:
	var cam := partie.camera
	var haut: Vector3 = a.pos + cam.global_basis.y * a.rayon * 1.05
	if cam.is_position_behind(a.pos) or cam.is_position_behind(haut):
		return
	var e := _ecran(haut)
	if not Rect2(Vector2(60, 60), size - Vector2(120, 170)).has_point(e):
		return
	var t := "%s  %d °C" % [a.fiche.nom, a.fiche.temperature]
	if partie.terrain.cache_par_monde(cam.global_position, haut): # derrière une autre planète
		return
	_nommer(t, e, Color(1, 1, 1, 0.75))

## Écrit un nom dans l'image, décalé vers le bas s'il en recouvre un autre.
var _noms: Array[Rect2] = []

func _nommer(t: String, e: Vector2, c: Color) -> void:
	var l := Jeu.police_texte.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	var r := Rect2(e.round() - Vector2(roundf(l * 0.5), 8), Vector2(l, 10))
	for k in 5:
		if not _noms.any(func(q: Rect2) -> bool: return q.intersects(r)):
			break
		r.position.y += 11.0
	_noms.append(r)
	_ecrire(t, r.position + Vector2(0, 8), c)

## Cercle au-dessus de la planète : la zone d'où l'on peut descendre.
func _zone_descente() -> void:
	var sel := partie.commandes.selection
	for a in partie.terrain.planetes:
		if partie.secteur.mondes:
			_nommer_monde(a)
			continue
		var p: Vector3 = a.pos
		var dedans: bool = not sel.is_empty() and partie.terrain.planete_sous(sel[0].position) == a
		for i in 90:
			var q := Vector3(p.x + sin(TAU * i / 90.0) * a.zone, 0, p.z + cos(TAU * i / 90.0) * a.zone)
			if not partie.camera.is_position_behind(q):
				draw_rect(Rect2(_ecran(q), Vector2(2, 1)), Color(1, 1, 1, 0.6 if dedans else 0.25))
		var e := _ecran(p + Vector3(0, 0, a.rayon * 1.05))
		if partie.commandes.conduite != null and e.y > size.y - 80.0 and e.x < 240.0: # caché par le tableau de bord
			continue
		if partie.commandes.conduite != null and e.y > size.y * 0.58 and absf(e.x - size.x * 0.5) < 120.0: # le vaisseau est là
			continue
		if not partie.camera.is_position_behind(p) and Rect2(Vector2(20, 40), size - Vector2(40, 90)).has_point(e):
			var t := "%s  %d °C" % [a.fiche.nom, a.fiche.temperature]
			_ecrire(t, (e - Vector2(Jeu.police_texte.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x * 0.5, 0)).round(), Color(1, 1, 1, 0.75))

func _indicateurs() -> void:
	_etiquettes.clear()
	_zone_descente()
	for n in partie.nids:
		_indicateur(n.position, Jeu.ENNEMI, "NID")
	if is_instance_valid(partie.boss) and partie.boss.vivant:
		_indicateur(partie.boss.position, Jeu.ENNEMI, "LÉVIATHAN")
	_indicateur(partie.terrain.station_pos, Jeu.VERT, "STATION")
	var visible_ici := func(v: Vaisseau) -> bool: return Rect2(Vector2.ZERO, size).has_point(partie.camera.unproject_position(v.position))
	if not partie.flottes[0].is_empty() and not partie.flottes[0].any(visible_ici):
		_indicateur(partie.centre_flotte(), Jeu.JOUEUR, "FLOTTE")

func _indicateur(p: Vector3, c: Color, nom: String) -> void:
	var zone := Rect2(Vector2(16, 34), size - Vector2(32, 138))
	var e := partie.camera.unproject_position(p)
	if partie.camera.is_position_behind(p):
		e = Vector2(size.x - e.x, size.y * 2.0)
	if Rect2(Vector2.ZERO, size).has_point(e):
		return
	var centre := size * 0.5
	var d := e - centre
	var k := minf(absf(zone.size.x * 0.5 / d.x) if d.x != 0 else INF, absf(zone.size.y * 0.5 / d.y) if d.y != 0 else INF)
	var o := (zone.get_center() + d * k).round()
	if o.y < 66 and absf(o.x - centre.x) < 130: # on laisse la place aux messages du haut
		o.y = 66
	if o.y > size.y - 205: # on contourne les panneaux du bas
		o.x = clampf(o.x, 40.0 if o.y < size.y - 115 else 140.0, size.x - 156.0)
	for r in _etiquettes: # deux flèches au même endroit : on décale
		if r.has_point(o):
			o.y -= 24
	_etiquettes.append(Rect2(o - Vector2(40, 14), Vector2(80, 28)))
	var dir := d.normalized()
	var cote := dir.orthogonal()
	draw_colored_polygon(PackedVector2Array([o + dir * 6, o + cote * 4 - dir * 2, o - cote * 4 - dir * 2]), c)
	var dist := "%s %d" % [nom, int(p.distance_to(partie.centre_flotte()) / 10.0)]
	if nom == "FLOTTE":
		dist = nom
	var l := Jeu.police_texte.get_string_size(dist, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	_ecrire(dist, Vector2(clampf(o.x - l * 0.5, 3, size.x - l - 3), o.y + (15 if dir.y < 0.3 else -8)).round(), c)
