## Interface de la mission au sol : oxygène, vent, machines, radio des IA, mini-carte en relief.
class_name InterfaceConvoi
extends CanvasLayer

const NOMS := {
	DonneesMachine.Capacite.SONAR: "Sonar",
	DonneesMachine.Capacite.TRANSFERT: "Transfert",
	DonneesMachine.Capacite.ATELIER: "Atelier",
}

var convoi: Convoi
var _racine: Control
var _dessin: Control
var _carte: Control
var _objectif: Label
var _meteo: Label
var _pause: Label
var _radio: VBoxContainer
var _capacite: Button
var _menu: Control
var _conduire: Button
var _au_volant := false
var _marques: Array[Dictionary] = []
var _image: ImageTexture
var _fiches: Array[Control] = []
# mise en page, changée par interface_surface.gd
var largeur_carte := 238.0
var x_fiches := 250.0
var largeur_fiche := 95.0

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS

func _label(t: String, c: Color, titre := false) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_shadow_color", Jeu.FOND)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if titre:
		l.add_theme_font_override("font", Jeu.police_titre)
		l.add_theme_font_size_override("font_size", 18)
	return l

func installer(c: Convoi) -> void:
	convoi = c
	_racine = Control.new()
	_racine.theme = Jeu.theme_interface()
	_racine.set_anchors_preset(Control.PRESET_FULL_RECT)
	_racine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_racine)
	_dessin = Control.new()
	_dessin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_racine.add_child(_dessin)
	_dessin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dessin.draw.connect(_dessiner)

	var haut := VBoxContainer.new()
	haut.mouse_filter = Control.MOUSE_FILTER_IGNORE
	haut.add_theme_constant_override("separation", 1)
	_racine.add_child(haut)
	haut.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 5)
	_objectif = _label("", Jeu.TEXTE)
	_meteo = _label("", Jeu.TEXTE_DOUX)
	_pause = _label("PAUSE TACTIQUE - donne tes ordres", Jeu.ACCENT)
	for l in [_objectif, _meteo, _pause]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		haut.add_child(l)

	_radio = VBoxContainer.new()
	_radio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radio.add_theme_constant_override("separation", 2)
	_racine.add_child(_radio)
	_radio.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_radio.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_radio.offset_left = 6
	_radio.offset_bottom = -84

	_creer_carte()
	_capacite = Button.new()
	_capacite.focus_mode = Control.FOCUS_NONE
	_capacite.pressed.connect(c.commandes.utiliser_capacites)
	_racine.add_child(_capacite)
	_capacite.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_capacite.offset_left = -84
	_capacite.offset_right = -4
	_capacite.offset_top = -38
	_capacite.offset_bottom = -4
	_conduire = Button.new()
	Touches.ecrire(_conduire, "[{vue}] Conduire")
	_conduire.tooltip_text = "Prends toi-même les commandes, à la souris.\nViser : souris.  Avancer : clic droit.  Agir : clic gauche."
	_conduire.focus_mode = Control.FOCUS_NONE
	_conduire.pressed.connect(func() -> void:
		if not c.commandes.selection.is_empty():
			c.commandes.conduire(c.commandes.selection[0]))
	_racine.add_child(_conduire)
	_conduire.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_conduire.offset_left = -84
	_conduire.offset_right = -4
	_conduire.offset_top = -59
	_conduire.offset_bottom = -41
	refaire_fiches()
	c.message.connect(_afficher)
	c.terminee.connect(_fin)

# ------------------------------------------------------------------ fiches des machines
func refaire_fiches() -> void:
	for f in _fiches:
		f.queue_free()
	_fiches.clear()
	for i in convoi.machines.size():
		_creer_fiche(convoi.machines[i], i)
	for f in _fiches: # elles restent cachées si l'on est au volant
		f.visible = not _au_volant

func _creer_fiche(m: Machine, i: int) -> void:
	var f := Control.new()
	f.tooltip_text = "%s - %s\n%s" % [m.fiche.ia, m.fiche.nom, m.fiche.description]
	_racine.add_child(f)
	f.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	f.offset_left = x_fiches + i * (largeur_fiche + 3)
	f.offset_right = f.offset_left + largeur_fiche
	_fiches.append(f)
	f.offset_top = -48
	f.offset_bottom = -4
	f.draw.connect(_dessiner_fiche.bind(f, m, i))
	f.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			if e.double_click:
				convoi.camera.aller_a(m.position)
			convoi.commandes.selectionner([m], e.shift_pressed))
	f.set_process(true)

func _dessiner_fiche(f: Control, m: Machine, i: int) -> void:
	var choisi := m in convoi.commandes.selection
	f.draw_rect(Rect2(Vector2.ZERO, f.size), Color(Jeu.FOND, 0.9))
	f.draw_rect(Rect2(Vector2(0.5, 0.5), f.size - Vector2.ONE), (Jeu.JOUEUR if choisi else Jeu.BORD) if m.vivant else Color("741631"), false, 1.0)
	var t := m.modele.icone.get_size()
	var k := minf(0.66, (largeur_fiche - 56.0) / t.x)
	if largeur_fiche < 75.0: # fiche étroite : le nom d'abord
		k = 0.0
	f.draw_texture_rect(m.modele.icone, Rect2((Vector2(largeur_fiche - 3, 15) - Vector2(t.x, t.y * 0.5) * k).round(), (t * k).round()), false, Color.WHITE if m.vivant else Color(0.3, 0.3, 0.35))
	_texte(f, "%d %s" % [i + 1, m.fiche.ia], Vector2(4, 10), m.fiche.couleur)
	if not m.vivant:
		_texte(f, "Signal perdu", Vector2(4, 36), Jeu.ENNEMI)
		return
	var etat := ""
	var c := Jeu.TEXTE_DOUX
	if m.arrivee: etat = "Arrivé"; c = Jeu.VERT
	elif m.bloquee > 0.0: etat = "Treuil"; c = Jeu.ENNEMI
	elif not m.a_portee_radio: etat = "Muet"; c = Color("9d78f2")
	elif m.energie <= 0.0: etat = "Gelé"; c = Jeu.ENNEMI
	elif convoi.blizzard > 0.4 and m.exposition > 0.55: etat = "Exposé"; c = Jeu.ACCENT
	elif m.volant: etat = "En vol"
	elif m is Mecha: etat = ["Libre", "Mine", "Livre", "Rentre"][m.tache]; c = Jeu.ACCENT if m.tache == Mecha.Tache.MINER else Jeu.TEXTE_DOUX
	elif m.exposition < 0.4: etat = "Abrité"; c = Jeu.VERT
	_texte(f, etat, Vector2(4, 20), c)
	for b in [[27, m.coque / m.fiche.coque, Jeu.VERT if m.coque > m.fiche.coque * 0.4 else Jeu.ENNEMI], [32, m.energie / m.fiche.energie, (Jeu.JOUEUR if m is Mecha else Jeu.ACCENT) if m.energie > m.fiche.energie * 0.25 else Jeu.ENNEMI], [37, m.soute / m.fiche.soute, Jeu.ACCENT] if m is Mecha else [37, 1.0 - m.recharge / m.fiche.recharge_capacite, Color.WHITE if m.recharge <= 0.0 else Color("5c6b83")]]:
		if m.volant and b[0] > 27: # un vaisseau n'a que sa coque à surveiller ici
			continue
		f.draw_rect(Rect2(4, b[0], largeur_fiche - 8, 3), Color("05060f"))
		f.draw_rect(Rect2(4, b[0], roundf((largeur_fiche - 8.0) * clampf(b[1], 0, 1)), 3), b[2])

func _texte(sur: CanvasItem, s: String, p: Vector2, c: Color) -> void:
	sur.draw_string(Jeu.police_texte, p + Vector2.ONE, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Jeu.FOND)
	sur.draw_string(Jeu.police_texte, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, c)

# ------------------------------------------------------------------ mini-carte en relief
func _creer_carte() -> void:
	var r := convoi.relief
	var img := Image.create_empty(int(r.zone.x / 16.0), int(r.zone.y / 16.0), false, Image.FORMAT_RGB8)
	var tons: Array[Color] = [] # du plus bas au plus haut, aux couleurs de la planète
	for i in 7:
		tons.append(Color("0a0d1c").lerp(r.trajet.sol_3, pow(i / 6.0, 1.25) * 0.85 + 0.04))
	var teintes_champs := r._couleurs_plaine()
	for x in img.get_width():
		for z in img.get_height():
			var p := Vector3(x * 32 - r.zone.x + 16, 0, z * 32 - r.zone.y + 16)
			img.set_pixel(x, z, r.trajet.lac.darkened(0.25) if r.sur_glace(p) else teintes_champs[(r.champ(p) - 1) % 7].darkened(0.45) if r.champ(p) > 0 else tons[clampi(int(r.hauteur(p.x, p.z) / 32.0), 0, 6)])
	_image = ImageTexture.create_from_image(img)
	_carte = Control.new()
	_racine.add_child(_carte)
	var l := largeur_carte
	_carte.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_carte.offset_left = 5
	_carte.offset_right = 5 + l
	_carte.offset_top = -5 - roundf(l * r.zone.y / r.zone.x)
	_carte.offset_bottom = -5
	_carte.draw.connect(_dessiner_carte)
	_carte.gui_input.connect(func(e: InputEvent) -> void:
		if (e is InputEventMouseButton and e.pressed) or (e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT):
			var p := Vector3((e.position.x / _carte.size.x * 2.0 - 1.0) * r.zone.x, 0, (e.position.y / _carte.size.y * 2.0 - 1.0) * r.zone.y)
			if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT:
				convoi.commandes.ordre_aller(p)
			elif e is InputEventMouseMotion or e.button_index == MOUSE_BUTTON_LEFT:
				convoi.camera.suivi = null
				convoi.camera.aller_a(p))

func _sur_carte(p: Vector3) -> Vector2:
	return ((Vector2(p.x, p.z) / convoi.relief.zone + Vector2.ONE) * 0.5 * _carte.size).floor().clamp(Vector2.ZERO, _carte.size)

func _dessiner_carte() -> void:
	var c := _carte
	c.draw_rect(Rect2(Vector2.ONE * -2, c.size + Vector2.ONE * 4), Jeu.BORD)
	c.draw_texture_rect(_image, Rect2(Vector2.ZERO, c.size), false)
	var clignote := fmod(convoi.temps, 1.0) < 0.6
	for m in convoi.vivantes():
		var avant := _sur_carte(m.position)
		for i in m.route.size():
			var q := _sur_carte(m.route[i])
			if avant.distance_to(q) >= 3.0:
				c.draw_rect(Rect2(q, Vector2.ONE), Jeu.JOUEUR)
				avant = q
	for k in convoi.relief.crevasses:
		if k.vue:
			c.draw_rect(Rect2(_sur_carte(k.pos), Vector2(2, 2)), Jeu.ENNEMI)
	for k in convoi.relief.caches:
		if k.pleine:
			c.draw_rect(Rect2(_sur_carte(k.pos) - Vector2.ONE, Vector2(3, 3)), Jeu.VERT)
	_dessiner_lieux(c, clignote)
	for m in convoi.vivantes():
		c.draw_rect(Rect2(_sur_carte(m.position) - Vector2.ONE, Vector2(3, 3)), Color.WHITE if m in convoi.commandes.selection else Jeu.JOUEUR)
	var t := convoi.get_viewport().get_visible_rect().size
	var pts := PackedVector2Array()
	for q in [Vector2.ZERO, Vector2(t.x, 0), t, Vector2(0, t.y), Vector2.ZERO]:
		pts.append(_sur_carte(convoi.camera.sol_sous(q)).clamp(Vector2.ZERO, c.size - Vector2.ONE))
	c.draw_polyline(pts, Color(1, 1, 1, 0.5), 1.0)
	if convoi.magnetique > 0.2: # parasites
		for i in int(convoi.magnetique * 130.0):
			c.draw_rect(Rect2(Vector2(randf(), randf()) * c.size, Vector2(randf_range(1, 14), 1)), Color(Color("9d78f2") if randf() < 0.6 else Color.BLACK, 0.7))

func _dessiner_lieux(c: Control, clignote: bool) -> void:
	c.draw_rect(Rect2(_sur_carte(convoi.relief.arrivee) - Vector2(2, 2), Vector2(5, 5)), Jeu.ACCENT, not clignote, 1.0 if clignote else -1.0)

# ------------------------------------------------------------------ par-dessus la vue
func marque(p: Vector3, c: Color) -> void:
	_marques.append({"p": p, "c": c, "t": 0.0})

func _ecran(p: Vector3) -> Vector2:
	return convoi.camera.unproject_position(p).round()

func _dessiner_chutes(d: Control) -> void:
	# cercles rouges : un bloc va tomber ici
	for k in convoi._chutes:
		var pts := PackedVector2Array()
		for i in 17:
			var p: Vector3 = k.pos + Vector3(sin(TAU * i / 16.0), 0, cos(TAU * i / 16.0)) * k.rayon
			p.y = convoi.relief.hauteur(p.x, p.z) + 2.0
			pts.append(_ecran(p))
		d.draw_polyline(pts, Color(Jeu.ENNEMI, 1.0 if fmod(convoi.temps * 5.0, 1.0) < 0.6 else 0.35), 1.0)

## Ce qui disparaît quand on conduit.
func a_cacher() -> Array:
	return [_carte, _capacite] + _fiches

func _reperes_conduite(_d: Control, m: Machine) -> void:
	_fleche(convoi.relief.arrivee, Jeu.ACCENT, "Avant-poste %d" % int(m.position.distance_to(convoi.relief.arrivee) / 10.0))
	for k in convoi.relief.caches:
		if k.pleine and k.pos.distance_to(m.position) < 900.0:
			_fleche(k.pos, Jeu.VERT, "Cache %d" % int(k.pos.distance_to(m.position) / 10.0))

func _fleche(p: Vector3, c: Color, nom: String) -> void:
	if convoi.camera.is_position_behind(p):
		return
	var e := convoi.camera.unproject_position(p + Vector3.UP * 60.0).round()
	if Rect2(Vector2(4, 24), _dessin.size - Vector2(8, 84)).has_point(e):
		_dessin.draw_colored_polygon(PackedVector2Array([e + Vector2(0, 5), e + Vector2(-4, -1), e + Vector2(4, -1)]), c)
		_texte(_dessin, nom, e + Vector2(-10, -4), c)

## Tableau de bord de la machine que l'on conduit.
func _dessiner_cockpit(d: Control, m: Machine) -> void:
	var c := (d.size * 0.5).round()
	var barres := [["Coque", m.coque / m.fiche.coque, Jeu.VERT]]
	var teinte := Jeu.TEXTE
	var nom := m.fiche.nom
	var cam := convoi.camera
	if cam.regard.length() > 0.01 or cam.plongee > 0.0: # regard libre : le viseur reste où il était
		if cam.regard.length() > 0.01:
			_texte(d, "Regard libre", Vector2(roundf(d.size.x * 0.5) - 26, 44), Jeu.TEXTE_DOUX)
		var loin := cam.oeil_visee() + cam.direction_visee() * 900.0
		c = _ecran(loin) if not cam.is_position_behind(loin) else Vector2(-99, -99)
	var arme := m.arme_sol.arme if m.arme_sol else null
	if m is Speeder or m is Porteur:
		_lignes_vitesse(d, m.vitesse_reelle().length())
	if m is Mecha:
		nom = "%s  -  %s" % [m.pilote, m.fiche.nom]
		barres += [["Oxygène", m.energie / m.fiche.energie, Jeu.JOUEUR], ["Saut", m.carburant, Color.WHITE], ["Soute", m.soute / m.fiche.soute, Jeu.ACCENT]]
		if m.fiche.bouclier > 0.0:
			barres.append(["Bouclier", m.bouclier / m.fiche.bouclier, Jeu.JOUEUR])
		var cible: Dictionary = m._cible_devant()
		if not cible.is_empty() and m.outil == Machine.Outil.FOREUSE:
			teinte = Jeu.ACCENT if cible.has("filon") else Jeu.JOUEUR
			_texte(d, ("Filon %d" if cible.filon else "Minerai %d") % int(cible.stock) if cible.has("filon") else "Rocher", c + Vector2(14, 4), teinte)
		if m.fore:
			d.draw_arc(c + Vector2(0.5, 0.5), 11.0, convoi.temps * 9.0, convoi.temps * 9.0 + 4.0, 14, teinte, 1.0)
		if m.soute >= m.fiche.soute:
			_texte(d, "Soute pleine : va au vaisseau ou à un dépôt", c + Vector2(-140, 40), Jeu.ACCENT)
	elif m is Porteur:
		if Jeu.aventure:
			barres.append(["Soute", Profil.charge() / maxf(Profil.places(), 1.0), Jeu.ACCENT])
		_nez_du_vaisseau(d, m)
		_compteur_vol(d, m)
		Schema.parasites(d, d.size, 1.0 - minf(m.armature.rendement("2_optique"), lerpf(0.5, 1.0, m.armature.rendement("1_poste"))))
		Schema.dessiner(d, Vector2(d.size.x - 116, d.size.y - 67 - Schema.TAILLE.y - (10.0 if m.en_stationnaire() else 0.0)), m.armature, m.modele, m.repare, m.peut_reparer(), convoi.temps)
	else:
		barres += [["Énergie", m.energie / m.fiche.energie, Jeu.ACCENT]]
		if m.fiche.capacite != DonneesMachine.Capacite.AUCUNE:
			barres.append([NOMS[m.fiche.capacite], 1.0 - m.recharge / m.fiche.recharge_capacite, Color.WHITE])
		if m is Speeder:
			_compteur(d, m)
	if arme and m.outil == Machine.Outil.ARME:
		teinte = arme.couleur
		_viser(d, m, c)
	for v in [Vector2(-7, 0), Vector2(4, 0), Vector2(0, -7), Vector2(0, 4)]: # viseur
		d.draw_rect(Rect2(c + v, Vector2(4, 1) if v.y == 0 else Vector2(1, 4)), teinte)
	Jeu.dessiner_choc(d, _choc.part, _choc.t)
	_outils(d, m)
	var haut := 46.0 + 13.0 * maxi((barres.size() + 1) / 2 - 2, 0)
	var y := d.size.y - 6.0 - haut
	d.draw_rect(Rect2(6, y, 160, haut), Color(Jeu.FOND, 0.85))
	d.draw_rect(Rect2(6.5, y + 0.5, 159, haut - 1.0), m.fiche.couleur.darkened(0.3), false, 1.0)
	_texte(d, nom, Vector2(11, y + 10), m.fiche.couleur)
	for i in barres.size():
		var o := Vector2(11 + 77 * (i % 2), y + 20 + 13 * (i / 2))
		_texte(d, barres[i][0], o + Vector2(0, 2), Jeu.TEXTE_DOUX)
		d.draw_rect(Rect2(o.x, o.y + 4, 70, 3), Color("05060f"))
		d.draw_rect(Rect2(o.x, o.y + 4, roundf(70 * clampf(barres[i][1], 0, 1)), 3), barres[i][2] if barres[i][1] > 0.25 or i > 1 else Jeu.ENNEMI)

## Là où pointe le nez du vaisseau : il court après le viseur.
func _nez_du_vaisseau(d: Control, m: Porteur) -> void:
	var p := m.position + Vector3.UP * (m.demi_long * 0.45 + 20.0) + CameraTactique._dir(m.cap, m.pique) * 1200.0
	if convoi.camera.is_position_behind(p):
		return
	var e := _ecran(p)
	if e.distance_to(d.size * 0.5) < 8.0 and convoi.camera.regard.length() < 0.01 and convoi.camera.plongee == 0.0:
		return
	var t := Color(Jeu.JOUEUR, 0.85)
	d.draw_arc(e + Vector2(0.5, 0.5), 3.0, 0, TAU, 10, t, 1.0)
	d.draw_rect(Rect2(e + Vector2(-8, 0), Vector2(4, 1)), t)
	d.draw_rect(Rect2(e + Vector2(5, 0), Vector2(4, 1)), t)

## Instruments de vol : vitesse, altitude, régime et turbo.
func _compteur_vol(d: Control, m: Porteur) -> void:
	var o := Vector2(d.size.x - 118, d.size.y - 63)
	d.draw_rect(Rect2(o, Vector2(112, 57)), Color(Jeu.FOND, 0.85))
	d.draw_rect(Rect2(o + Vector2(0.5, 0.5), Vector2(111, 56)), Jeu.ACCENT if m.turbo_actif else Jeu.BORD, false, 1.0)
	var v := str(int(m.vel.length() * CameraTactique.pilotage().kmh_sol))
	d.draw_string(Jeu.police_titre, o + Vector2(6, 18), v, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Jeu.ACCENT if m.turbo_actif else Color.WHITE)
	_texte(d, "km/h", o + Vector2(10 + Jeu.police_titre.get_string_size(v, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x, 17), Jeu.TEXTE_DOUX)
	var alt := "%d m" % int(m.hauteur_sol)
	_texte(d, alt, o + Vector2(107 - Jeu.police_texte.get_string_size(alt, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x, 17), Jeu.ENNEMI if m.hauteur_sol < 40.0 and m.vel.y < -20.0 else Jeu.JOUEUR)
	_texte(d, "Gaz", o + Vector2(6, 30), Jeu.TEXTE_DOUX)
	for i in 10:
		d.draw_rect(Rect2(o + Vector2(38 + i * 7, 25), Vector2(5, 5)), Jeu.VERT if m.gaz * 10.0 > i + 0.01 else Color("1c2338"))
	_texte(d, "Turbo", o + Vector2(6, 42), Jeu.TEXTE_DOUX)
	d.draw_rect(Rect2(o + Vector2(38, 37), Vector2(68, 4)), Color("05060f"))
	d.draw_rect(Rect2(o + Vector2(38, 37), Vector2(roundf(68 * m.turbo), 4)), Jeu.JOUEUR if m.turbo > 0.15 else Jeu.ENNEMI)
	# le vent : la flèche montre où il pousse, vu depuis le vaisseau (en haut = devant)
	var fort := convoi.vitesse_vent()
	var teinte_vent := Jeu.JOUEUR if fort < 60.0 else (Jeu.ACCENT if fort < 110.0 else Jeu.ENNEMI)
	_texte(d, "Vent", o + Vector2(6, 53), Jeu.TEXTE_DOUX)
	_texte(d, "%d km/h" % int(fort), o + Vector2(54, 53), teinte_vent)
	var s := Vector2(convoi.vent.x, convoi.vent.z).normalized().rotated(m.cap)
	var pivot := o + Vector2(43, 50)
	d.draw_line(pivot - s * 5.0, pivot + s * 1.0, teinte_vent, 1.0)
	d.draw_colored_polygon(PackedVector2Array([pivot + s * 5.0, pivot + s.orthogonal() * 3.0, pivot - s.orthogonal() * 3.0]), teinte_vent)
	if m.en_stationnaire():
		_texte(d, "Stationnaire", o + Vector2(44, -4), Jeu.TEXTE_DOUX)
	_alerter_en_vol(d, m)

## Un danger en vol, et la touche qui en sort. Un missile passe avant.
func _alerter_en_vol(d: Control, m: Porteur) -> void:
	HudVol.voile(d, m.voile_g)
	var g := HudVol.texte_g(m.g_subis)
	_texte(d, g, Vector2(d.size.x - 118 + 6, d.size.y - 67), HudVol.teinte_g(m.g_subis))
	if convoi is Surface and not (convoi as Surface).tirs.menaces(m).is_empty() and not m.armature.hors_service("3_radar"):
		return
	var y := roundf(d.size.y * 0.5) - 84.0
	if m.impact_dans < INF:
		HudVol.danger(d, "REMONTE", y, "monter", "monter", convoi.temps)
	elif m.en_panne() and not m.repare:
		HudVol.danger(d, "PLUS DE POUSSÉE", y, "reparer", "réparer", convoi.temps)
	elif m.armature.en_feu() and not m.repare:
		HudVol.danger(d, "FEU À BORD", y, "reparer", "éteindre", convoi.temps)

## Un choc : ce qu'il a coûté s'affiche sous le viseur.
var _choc := {"part": 0.0, "t": 9.0}

func annoncer_choc(part: float, _ou: Vector3) -> void:
	_choc = {"part": part, "t": 0.0}

## Repère de tir. Redéfini par interface_surface.gd.
func _viser(_d: Control, _m: Machine, _c: Vector2) -> void:
	pass

## Armes et outils de la machine, chacun avec son chiffre.
func _outils(d: Control, m: Machine) -> void:
	var l := m.postes()
	if l.is_empty() or l.size() < 2 and m.arme_sol == null and l[0][0] != Machine.Outil.DRONES:
		return
	var gauche := 172.0
	var zone := d.size.x - gauche - (124.0 if m is Speeder or m is Porteur else 6.0)
	var noms := l.map(func(p: Array) -> String: return p[1].arme.nom + (" %d" % p[1].compte() if p[1].compte() >= 0 else "") if p[0] == Machine.Outil.ARME else ("Foreuse" if p[0] == Machine.Outil.FOREUSE else ("Drones" if p[0] == Machine.Outil.DRONES else NOMS[m.fiche.capacite])))
	var besoin: float = noms.reduce(func(t: float, n: String) -> float: return t + Jeu.police_texte.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 22.0, 0.0)
	var haut := noms.size() / 2 if besoin > zone + 40.0 and noms.size() > 4 else 0 # deux rangées s'il y a trop d'armes
	var places := Jeu.ranger_postes(noms.slice(0, haut), gauche, zone) if haut > 0 else []
	places += Jeu.ranger_postes(noms.slice(haut), gauche, zone)
	for i in l.size():
		var r := Rect2(places[i][0], d.size.y - (44 if i < haut else 24), places[i][1], 18)
		var t := "Foreuse"
		var plein := 1.0
		var teinte := Jeu.ACCENT
		var reste := -1
		if l[i][0] == Machine.Outil.ARME:
			reste = l[i][1].compte()
			t = l[i][1].arme.nom
			plein = l[i][1].charge() if l[i][1].arme.echauffe <= 0.0 else 1.0 - l[i][1].chaleur
			teinte = l[i][1].arme.couleur if not l[i][1].bloquee and l[i][1].chaleur < 0.75 else Jeu.ENNEMI
		elif l[i][0] == Machine.Outil.CAPACITE:
			t = NOMS[m.fiche.capacite]
			plein = 1.0 - m.recharge / m.fiche.recharge_capacite
			teinte = Color.WHITE
		elif l[i][0] == Machine.Outil.DRONES:
			t = "Drones"
			plein = m.escadrille.energie()
			teinte = Jeu.JOUEUR
		Jeu.dessiner_poste(d, r, i + 1, t, i == m.poste_actuel(), plein, teinte, reste)

## Compteur de vitesse et jauge de turbo.
func _compteur(d: Control, m: Speeder) -> void:
	var o := Vector2(d.size.x - 118, d.size.y - 52)
	d.draw_rect(Rect2(o, Vector2(112, 46)), Color(Jeu.FOND, 0.85))
	d.draw_rect(Rect2(o + Vector2(0.5, 0.5), Vector2(111, 45)), (Jeu.ACCENT if m.turbo_actif else Jeu.BORD), false, 1.0)
	if m is Giravion: # l'altitude, au-dessus de la vitesse
		_texte(d, "%d m" % int(maxf(m.hauteur_sol - Giravion.GARDE_POSE, 0.0)), o + Vector2(2, -4), Jeu.JOUEUR if m.en_vol() else Jeu.TEXTE_DOUX)
	var v := str(int(m.vit.length() * CameraTactique.pilotage().kmh_sol))
	var l := Jeu.police_titre.get_string_size(v, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	d.draw_string(Jeu.police_titre, o + Vector2(62 - l, 20), v, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Jeu.ACCENT if m.turbo_actif else Color.WHITE)
	_texte(d, "km/h", o + Vector2(68, 19), Jeu.TEXTE_DOUX)
	for i in 20: # une barrette par tranche de vitesse
		var plein := CameraTactique.impression(m.vit.length() * 1.2) * 20.0 > i
		var c := Jeu.VERT if i < 10 else (Jeu.ACCENT if i < 15 else Jeu.ENNEMI)
		d.draw_rect(Rect2(o + Vector2(6 + i * 5, 25), Vector2(4, 6)), c if plein else Color("1c2338"))
	_texte(d, "Turbo", o + Vector2(6, 42), Jeu.TEXTE_DOUX)
	d.draw_rect(Rect2(o + Vector2(38, 37), Vector2(68, 4)), Color("05060f"))
	d.draw_rect(Rect2(o + Vector2(38, 37), Vector2(roundf(68 * m.turbo), 4)), Jeu.JOUEUR if m.turbo > 0.12 else Jeu.ENNEMI)

## Traits qui filent vers les bords de l'écran.
func _lignes_vitesse(d: Control, v: float) -> void:
	var f := clampf((v - 190.0) / 220.0, 0.0, 1.0)
	if f <= 0.0:
		return
	var c := d.size * 0.5
	var pas := int(convoi.temps * 24.0)
	for i in int(8 + 26 * f):
		var h := absi(hash(i * 7919 + pas * 104729))
		var a := float(h % 6283) / 1000.0
		var dir := Vector2(cos(a), sin(a) * 0.72)
		var k := 0.62 + float(h / 7 % 100) / 260.0
		var p := c + dir * c.x * k
		var q := p + dir * lerpf(12.0, 60.0, f) * (0.5 + float(h / 13 % 100) / 100.0)
		if absf(p.y - c.y) < 200.0:
			d.draw_line(p.round(), q.round(), Color(convoi.trajet.flocons, 0.16 + 0.34 * f), 1.0)

func _dessiner() -> void:
	var d := _dessin
	var cmd := convoi.commandes
	if cmd.conduite and is_instance_valid(cmd.conduite):
		_reperes_conduite(d, cmd.conduite)
		_dessiner_chutes(d)
		_dessiner_cockpit(d, cmd.conduite)
		if convoi is Surface:
			(convoi as Surface).limite.dessiner(d, convoi.camera, convoi.temps)
		return
	for m in convoi.vivantes():
		var choisi := m in cmd.selection
		if choisi and m.route.size() > 0:
			var a := _ecran(m.position)
			for q in m.route:
				var b := _ecran(q + Vector3.UP * 3.0)
				if a.distance_to(b) > 5.0:
					d.draw_rect(Rect2(b, Vector2(2, 1)), Color(m.fiche.couleur, 0.8))
					a = b
			d.draw_rect(Rect2(_ecran(m.route[-1]) - Vector2.ONE * 2, Vector2.ONE * 5), m.fiche.couleur, false, 1.0)
		if choisi or m == cmd.survol:
			var c := _ecran(m.position + Vector3.UP * 11.0)
			var r := maxf(roundf(c.distance_to(convoi.camera.unproject_position(m.position + Vector3.UP * 11.0 + convoi.camera.global_basis.x * m.demi_long))), 7.0)
			var l := maxf(roundf(r * 0.3), 3.0)
			for s in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				var coin: Vector2 = c + s * r
				d.draw_rect(Rect2(coin - Vector2(l if s.x > 0 else 0.0, 0), Vector2(l, 1)), m.fiche.couleur)
				d.draw_rect(Rect2(coin - Vector2(0, l if s.y > 0 else 0.0), Vector2(1, l)), m.fiche.couleur)
			if m == cmd.survol:
				_texte(d, m.fiche.ia, c + Vector2(-12, r + 11), m.fiche.couleur)
	_dessiner_chutes(d)
	# portée radio pendant l'orage
	if convoi.magnetique > 0.3 and not convoi.tete().volant:
		var t := convoi.tete()
		for i in 64:
			var p := t.position + Vector3(sin(TAU * i / 64.0), 0, cos(TAU * i / 64.0)) * convoi.trajet.portee_radio_orage
			p.y = convoi.relief.hauteur(p.x, p.z) + 3.0
			d.draw_rect(Rect2(_ecran(p), Vector2(2, 1)), Color("9d78f2"))
	for m in _marques:
		var c := _ecran(m.p)
		var r := roundf(lerpf(12.0, 3.0, m.t / 0.5))
		for s in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			d.draw_rect(Rect2(c + s * r - Vector2.ONE, Vector2(2, 2)), m.c)
	if cmd.cadre:
		var r := Rect2(cmd.cadre_debut, Vector2.ZERO).expand(cmd.cadre_fin)
		d.draw_rect(Rect2(r.position.round(), r.size.round()), Color(Jeu.JOUEUR, 0.12))
		d.draw_rect(Rect2(r.position.round() + Vector2(0.5, 0.5), r.size.round()), Jeu.JOUEUR, false, 1.0)
	d.draw_rect(Rect2(roundf(d.size.x * 0.5) - 158, 3, 316, 26), Color(Jeu.FOND, 0.72)) # fond du texte du haut
	_dessiner_etat(d)

## Coin haut gauche et repères sur les lieux. Redéfini par interface_surface.gd.
func _dessiner_etat(d: Control) -> void:
	# oxygène du superviseur
	d.draw_rect(Rect2(4, 4, 112, 28), Color(Jeu.FOND, 0.9))
	d.draw_rect(Rect2(4.5, 4.5, 111, 27), Jeu.BORD, false, 1.0)
	var s := int(convoi.oxygene * convoi.trajet.oxygene)
	var co := Jeu.JOUEUR if convoi.oxygene > 0.25 else Jeu.ENNEMI
	_texte(d, "Oxygène %d:%02d" % [s / 60, s % 60], Vector2(9, 15), co)
	d.draw_rect(Rect2(9, 21, 102, 5), Color("05060f"))
	d.draw_rect(Rect2(9, 21, roundf(102.0 * convoi.oxygene), 5), co)
	_repere(convoi.relief.arrivee, Jeu.ACCENT, "Avant-poste")
	for k in convoi.relief.caches:
		if k.pleine and k.pos.distance_to(convoi.tete().position) < 1100.0:
			_repere(k.pos, Jeu.VERT, "Cache")

## Étiquette sur un lieu, ou flèche au bord de l'écran s'il est hors champ.
func _repere(p: Vector3, c: Color, nom: String) -> void:
	var t := _dessin.size
	var e := convoi.camera.unproject_position(p + Vector3.UP * 60.0)
	if convoi.camera.is_position_behind(p):
		e = Vector2(t.x - e.x, t.y * 2.0)
	var texte := "%s %d" % [nom, int(p.distance_to(convoi.tete().position) / 10.0)]
	var l := Jeu.police_texte.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	var zone := Rect2(Vector2(14, 46), t - Vector2(28, 150))
	if zone.has_point(e):
		_texte(_dessin, texte, (e - Vector2(l * 0.5, 4)).round(), c)
		_dessin.draw_rect(Rect2((e + Vector2(-1, 0)).round(), Vector2(2, 4)), c)
		return
	var dir := e - zone.get_center()
	var k := minf(absf(zone.size.x * 0.5 / dir.x) if dir.x != 0 else INF, absf(zone.size.y * 0.5 / dir.y) if dir.y != 0 else INF)
	var o := (zone.get_center() + dir * k).round()
	dir = dir.normalized()
	var cote := dir.orthogonal()
	_dessin.draw_colored_polygon(PackedVector2Array([o + dir * 6, o + cote * 4 - dir * 2, o - cote * 4 - dir * 2]), c)
	_texte(_dessin, texte, Vector2(clampf(o.x - l * 0.5, 3, t.x - l - 3), o.y + 14).round(), c)

func _process(delta: float) -> void:
	_choc.t += delta
	if convoi == null:
		return
	for m in _marques:
		m.t += delta
	_marques = _marques.filter(func(m: Dictionary) -> bool: return m.t < 0.5)
	_dessin.queue_redraw()
	_carte.queue_redraw()
	for f in _fiches:
		f.queue_redraw()
	_objectif.text = _texte_objectif()
	var volant := convoi.commandes.conduite != null
	if volant != _au_volant: # au volant, on ne garde que l'essentiel
		_au_volant = volant
		for c in a_cacher():
			c.visible = not volant
	_conduire.visible = not volant and not convoi.commandes.selection.is_empty()
	var s := int(maxf(convoi.reste_meteo, 0.0))
	match convoi.meteo:
		Convoi.Meteo.BLIZZARD:
			_meteo.text = "%s  vent %d km/h  -  encore %d s" % [convoi.trajet.nom_tempete, convoi.vitesse_vent(), s]
			_meteo.add_theme_color_override("font_color", Jeu.ACCENT)
		Convoi.Meteo.MAGNETIQUE:
			_meteo.text = "%s  -  encore %d s" % [convoi.trajet.nom_orage, s]
			_meteo.add_theme_color_override("font_color", Color("9d78f2"))
		_:
			_meteo.text = "%d °C  vent %d km/h  -  %s dans %d s" % [convoi.trajet.temperature, convoi.vitesse_vent(), (convoi.trajet.nom_tempete if convoi.suivante == Convoi.Meteo.BLIZZARD else convoi.trajet.nom_orage).to_lower(), s]
			_meteo.add_theme_color_override("font_color", Jeu.TEXTE_DOUX if s > 10 else Jeu.ACCENT)
	_pause.visible = get_tree().paused and _menu == null
	var noms := []
	var prets := 0
	var attente := INF
	for m in convoi.commandes.selection:
		if m.fiche.capacite != DonneesMachine.Capacite.AUCUNE:
			noms.append(NOMS[m.fiche.capacite])
			prets += int(m.capacite_prete())
			attente = minf(attente, m.recharge)
	_capacite.visible = not noms.is_empty() and not volant
	_capacite.disabled = prets == 0
	if not noms.is_empty():
		_capacite.text = Touches.texte("[{turbo}] %s\n%s") % [noms[0] if noms.size() == 1 else "Tout", "Prêt" if prets > 0 else "%d s" % ceili(attente)]
		_capacite.tooltip_text = "Sonar : révèle les crevasses.\nTransfert : partage l'énergie de la citerne.\nAtelier : répare les machines proches, à l'arrêt."

func _texte_objectif() -> String:
	return "Rejoins l'avant-poste avec %s" % convoi.tete().fiche.ia

func _afficher(texte: String, c: Color) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Jeu.boite(Color(Jeu.FOND, 0.85), c.darkened(0.45), 3))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var l := _label(texte, c.lerp(Color.WHITE, 0.25))
	var maxi_l := 300.0 if convoi.commandes.conduite == null else 176.0 # au volant, le milieu de l'écran reste libre
	if Jeu.police_texte.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x > maxi_l:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = maxi_l
	p.add_child(l)
	_radio.add_child(p)
	while _radio.get_child_count() > 3:
		var v := _radio.get_child(0)
		_radio.remove_child(v)
		v.queue_free()
	Sons.jouer("radio", 0.35)
	var t := p.create_tween()
	t.tween_interval(6.5)
	t.tween_property(p, "modulate:a", 0.0, 0.6)
	t.tween_callback(p.queue_free)

# ------------------------------------------------------------------ menus
func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel") and convoi and convoi.commandes.conduite: # Échap : on rend d'abord les commandes
		convoi.commandes.rendre_commandes()
		return
	if e.is_action_pressed("ui_cancel") and convoi and not convoi.fini:
		if _menu:
			_fermer()
		else:
			Jeu.suspendre(true)
			if Reseau.actif():
				_menu = Interface.fenetre(_racine, "Partie à plusieurs", Jeu.TEXTE, [["Reprendre", _fermer], ["Commandes", _montrer_aide], ["Quitter la partie", Jeu.retour_menu]], Salon.liste())
				Jeu.bouton_options(_menu)
				return
			_menu = Interface.fenetre(_racine, "Pause", Jeu.TEXTE, _boutons_pause(), MenuPrincipal.tableau_aide(MenuPrincipal.AIDE_MECHA if convoi is Surface else MenuPrincipal.AIDE_SOL))
			Jeu.bouton_options(_menu)

func _montrer_aide() -> void:
	_menu.queue_free()
	_menu = Interface.fenetre(_racine, "Commandes", Jeu.TEXTE, [["Reprendre", _fermer]], MenuPrincipal.tableau_aide(MenuPrincipal.AIDE_MECHA))

func _boutons_pause() -> Array:
	return [["Reprendre", _fermer], ["Recommencer", Jeu.lancer_sol], ["Menu principal", Jeu.retour_menu]]

func _fermer() -> void:
	if _menu:
		_menu.queue_free()
		_menu = null
	get_tree().paused = false

func _fin(victoire: bool) -> void:
	Sons.jouer("victoire" if victoire else "defaite")
	var n := convoi.vivantes().size()
	var t := int(convoi.temps)
	var texte := "Temps  %d:%02d\nMachines sauvées  %d/%d" % [t / 60, t % 60, n if victoire else 0, convoi.machines.size()]
	if not victoire:
		texte += "\n" + ("L'oxygène est épuisé." if convoi.oxygene <= 0.0 else "La machine de tête est perdue.")
	_menu = Interface.fenetre(_racine, "Avant-poste ravitaillé" if victoire else "Convoi perdu", Jeu.VERT if victoire else Jeu.ENNEMI, [["Rejouer", Jeu.lancer_sol], ["Menu principal", Jeu.retour_menu]], _label(texte, Jeu.TEXTE_DOUX))
