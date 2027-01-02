## Interface de la colonie : ferraille, énergie, menu de largage, gisements et réseau électrique.
class_name InterfaceSurface
extends InterfaceConvoi

var _boutons: Array[Dictionary] = []
var _remonter: Button
var _bouton_base: Button
var _panneau_largage: Control
var _altitudes: Array[Button] = []
var _textes: Array[Dictionary] = []

func surface() -> Surface:
	return convoi

var roue: RoueOrdres

func ordres() -> CommandesSurface:
	return convoi.commandes

func installer(c: Convoi) -> void:
	largeur_carte = 96.0
	x_fiches = 107.0
	largeur_fiche = 67.0
	super(c)
	roue = RoueOrdres.new()
	roue.consignes = surface().consignes
	_racine.add_child(roue)
	_radio.offset_bottom = -108
	_creer_largage()
	_remonter = Button.new()
	Touches.ecrire(_remonter, "[{atterrir}] Orbite")
	_remonter.tooltip_text = "Remonter en orbite avec le vaisseau. La colonie reste en place."
	_remonter.focus_mode = Control.FOCUS_NONE
	_remonter.pressed.connect(surface().remonter)
	_racine.add_child(_remonter)
	_remonter.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_remonter.offset_left = -84
	_remonter.offset_right = -4
	_remonter.offset_top = 4
	_remonter.offset_bottom = 22
	_capacite.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_capacite.offset_left = -84
	_capacite.offset_right = -4
	_capacite.offset_top = 25
	_capacite.offset_bottom = 56
	if Jeu.aventure:
		_bouton_base = Button.new()
		Touches.ecrire(_bouton_base, "[{base}] Base")
		_bouton_base.tooltip_text = "Stock, raffineries, navette"
		_bouton_base.focus_mode = Control.FOCUS_NONE
		_bouton_base.pressed.connect(ouvrir_base)
		_racine.add_child(_bouton_base)
		_bouton_base.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		_bouton_base.offset_left = -172
		_bouton_base.offset_right = -88
		_bouton_base.offset_top = 4
		_bouton_base.offset_bottom = 22
	_conduire.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_placer(_conduire, 59, 77)
	for a in [["[{haut}] +", 55.0, 80], ["[{bas}] -", -55.0, 80]]:
		var b := Button.new()
		Touches.ecrire(b, a[0])
		b.tooltip_text = "Altitude du vaisseau"
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func() -> void: surface().porteur.changer_altitude(a[1]))
		_racine.add_child(b)
		b.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		_placer(b, 80, 95)
		if a[1] > 0.0:
			b.offset_right = -46
		else:
			b.offset_left = -42
		_altitudes.append(b)

func _placer(c: Control, haut: float, bas: float) -> void:
	c.offset_left = -84
	c.offset_right = -4
	c.offset_top = haut
	c.offset_bottom = bas

func _creer_largage() -> void:
	var p := PanelContainer.new()
	_panneau_largage = p
	_racine.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 4)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	p.add_child(v)
	if Jeu.aventure:
		_largage_aventure(v)
		return
	v.add_child(_label("Bâtiments", Jeu.JOUEUR))
	for f in Jeu.charger_fiches(Jeu.DOSSIER_BATIMENTS):
		if f.aventure_seule:
			continue
		_ligne(v, f, "%s\nÉnergie %+d" % [f.description, f.energie])
	for genre in [DonneesMachine.Genre.MECHA, DonneesMachine.Genre.SPEEDER, DonneesMachine.Genre.CHAR, DonneesMachine.Genre.GIRAVION]:
		v.add_child(_label(["Camions", "Méchas", "Speeders", "Chars", "Giravions"][genre], Jeu.JOUEUR))
		for f in Jeu.charger_fiches(Jeu.DOSSIER_MACHINES):
			if f.cout > 0 and f.genre == genre:
				_ligne(v, f, f.description)

## Aventure : seulement les méchas que le joueur possède.
func _largage_aventure(v: Control) -> void:
	var onglets := HBoxContainer.new()
	onglets.add_theme_constant_override("separation", 2)
	v.add_child(onglets)
	var pages: Array[VBoxContainer] = []
	var tetes: Array[Button] = []
	for nom in ["Bâtir", "Machines"]:
		var page := VBoxContainer.new()
		page.add_theme_constant_override("separation", 1)
		pages.append(page)
		v.add_child(page)
		var t := Button.new()
		t.text = nom
		t.focus_mode = Control.FOCUS_NONE
		t.custom_minimum_size = Vector2(52, 15)
		tetes.append(t)
		onglets.add_child(t)
	var montrer := func(n: int) -> void:
		annuler_placement()
		for i in 2:
			pages[i].visible = i == n
			tetes[i].add_theme_color_override("font_color", Jeu.ACCENT if i == n else Jeu.TEXTE_DOUX)
	for i in 2:
		tetes[i].pressed.connect(montrer.bind(i))
	for f in Jeu.charger_fiches(Jeu.DOSSIER_BATIMENTS):
		_ligne(pages[0], f, "%s\nCourant %+d\nIl faut : %s" % [f.description, f.energie, "rien, c'est offert pour essayer" if Profil.sol_libre else _cout_en_matieres(f)])
	var n := 0
	for f in Jeu.charger_fiches(Jeu.DOSSIER_MACHINES):
		if f.genre != DonneesMachine.Genre.ROUES and (Profil.sol_libre or int(Profil.mechas.get(Profil.id_mecha(f), 0)) + int(Profil.colonie(Profil.planete_id(surface().planete)).machines.get(Profil.id_mecha(f), 0)) > 0):
			_ligne(pages[1], f, f.description)
			n += 1
	if Profil.sol_libre:
		var b := Button.new()
		Touches.ecrire(b, "[{acheter}] Acheter")
		b.tooltip_text = "Matières et armes, sans quitter la planète"
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(ouvrir_achats)
		v.add_child(b)
	if n == 0:
		pages[1].add_child(_label("Aucune. Achète un speeder\nou un mécha dans un habitat.", Jeu.TEXTE_DOUX))
	montrer.call(0 if n == 0 or Profil.colonie(Profil.planete_id(surface().planete)).active() or int(Profil.cale.get("1_fer", 0)) >= 18 else 1)

static func _cout_en_matieres(f: DonneesBatiment) -> String:
	var l := []
	for id: String in f.materiaux:
		l.append("%d %s" % [f.materiaux[id], Profil.ressource(id).nom])
	return " + ".join(l)

func _ligne(v: Control, f: Resource, aide: String) -> void:
	var b := Button.new()
	b.text = f.nom if f is DonneesBatiment or f.genre != DonneesMachine.Genre.ROUES else f.ia
	b.tooltip_text = aide
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(106, 13)
	b.pressed.connect(func() -> void: ordres().choisir(f))
	var l := _label(str(f.cout), Jeu.ACCENT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	b.add_child(l)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.offset_right = -4
	v.add_child(b)
	_boutons.append({"b": b, "l": l, "f": f})

var _achats: PanneauAchats

## Mode essai : tout s'achète sur place.
func ouvrir_achats() -> void:
	if is_instance_valid(_achats):
		_achats.queue_free()
		_achats = null
		return
	if surface().en_transit or not Profil.sol_libre:
		return
	Sons.jouer("clic")
	ordres().rendre_commandes()
	_achats = PanneauAchats.new()
	_achats.surface = surface()
	_racine.add_child(_achats)

var _base: PanneauBase

func ouvrir_base() -> void:
	if is_instance_valid(_base):
		_base.queue_free()
		_base = null
		return
	if surface().en_transit:
		return
	Sons.jouer("clic")
	ordres().rendre_commandes()
	_base = PanneauBase.new()
	_base.surface = surface()
	_racine.add_child(_base)

func annuler_placement() -> void:
	ordres().a_poser = null

func texte_flottant(t: String, ou: Vector3, c: Color) -> void:
	_textes.append({"s": t, "p": ou, "c": c, "t": 0.0})

func _texte_objectif() -> String:
	var s := surface()
	if s.en_transit:
		return ""
	if Jeu.aventure:
		return "%s : %s   toxicité %d/3" % [s.planete.nom, Profil.ressource(s.planete.ressource).nom, s.planete.toxicite]
	if s.objectif_atteint:
		return "Base opérationnelle  -  %d ferraille par minute" % int(s.revenu())
	return "%s : foreuses %d/%d, plateforme %d/1" % [s.planete.nom, s.compter(DonneesBatiment.Role.FOREUSE), s.region().objectif_foreuses, s.compter(DonneesBatiment.Role.PLATEFORME)]

## Touche « fiche » : l'état du vaisseau ou de la machine que l'on conduit.
func basculer_fiche() -> void:
	if _menu:
		if _menu is FicheVaisseau:
			_fermer_fiche()
		return
	_fiche_de = ordres().conduite if ordres().conduite else (ordres().selection[0] if ordres().selection.size() > 0 else surface().porteur)
	if _relever().is_empty():
		return
	var f := FicheVaisseau.new()
	f.releve = _relever
	f.fermer = _fermer_fiche
	if _fiche_de is Porteur:
		f.reparer = _fiche_de.basculer_reparation
	_menu = f
	_racine.add_child(f)
	Jeu.suspendre(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sons.jouer("clic")

var _fiche_de: Variant

func _fermer_fiche() -> void:
	_fermer()
	if ordres().conduite:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _relever() -> Dictionary:
	if not is_instance_valid(_fiche_de) or not _fiche_de.vivant:
		return {}
	return FicheVaisseau.d_un_porteur(_fiche_de, Profil.plan) if _fiche_de is Porteur else FicheVaisseau.d_une_machine(_fiche_de)

func _unhandled_input(e: InputEvent) -> void:
	if convoi and not surface().en_transit and Jeu.aventure and Touches.action(e, Touches.PARTOUT) == "fiche":
		basculer_fiche()
		return
	if _menu is FicheVaisseau and e.is_action_pressed("ui_cancel"):
		_fermer_fiche()
		return
	if convoi and not surface().en_transit: # pas de menu pendant l'arrivée ou le départ
		super(e)

func _boutons_pause() -> Array:
	return [["Reprendre", _fermer], ["Menu principal", Jeu.retour_menu]]

func _process(delta: float) -> void:
	super(delta)
	if convoi == null:
		return
	for t in _textes:
		t.t += delta
	_textes = _textes.filter(func(t: Dictionary) -> bool: return t.t < 1.4)
	_racine.modulate.a = 0.0 if surface().en_transit else 1.0
	_remonter.visible = is_instance_valid(Jeu.orbite)
	if ordres().conduite:
		_remonter.visible = false
	if _bouton_base:
		_bouton_base.visible = ordres().conduite == null
	for b in _altitudes:
		b.visible = surface().porteur in ordres().selection and ordres().conduite == null
	for b in _boutons:
		if Jeu.aventure:
			if b.f is DonneesBatiment:
				b.l.text = "libre" if Profil.sol_libre else "+".join(b.f.materiaux.values().map(func(n: int) -> String: return str(n)))
				b.b.disabled = surface().colonie.manque(b.f) != ""
			else:
				b.l.text = "libre" if Profil.sol_libre else str(surface().a_bord(b.f))
				b.b.disabled = surface().a_bord(b.f) <= 0 or not Profil.sol_libre and surface().baies_libres() < b.f.encombrement
		else:
			b.b.disabled = surface().ferraille < b.f.cout
		b.b.add_theme_color_override("font_color", Jeu.ACCENT if ordres().a_poser == b.f else Jeu.TEXTE)
		b.l.add_theme_color_override("font_color", Color("5c6b83") if b.b.disabled else Jeu.ACCENT)

## Les autres machines, et ce qu'elles font.
func _equipe(d: Control, m: Machine) -> void:
	var l := []
	for x in surface().machines:
		if x != m and x.vivant and not (x is Porteur and surface().en_transit):
			l.append({"nom": x.fiche.nom, "part": x.coque / x.fiche.coque, "id": ConsignesSol.consigne_de(x), "couleur": Jeu.TEXTE if x.coque > x.fiche.coque * 0.3 else Jeu.ENNEMI})
	if not l.is_empty():
		RoueOrdres.liste(d, Vector2(d.size.x - 108, 100), "Équipe", l)

func _cercle(centre: Vector3, rayon: float, c: Color, points := 48) -> void:
	for i in points:
		var p := centre + Vector3(sin(TAU * i / points), 0, cos(TAU * i / points)) * rayon
		p.y = convoi.relief.hauteur(p.x, p.z) + 3.0
		var e := _ecran(p)
		_dessin.draw_rect(Rect2(e, Vector2(2, 1)), c)

func a_cacher() -> Array:
	return super() + [_panneau_largage]

func _reperes_conduite(d: Control, m: Machine) -> void:
	_dessiner_hostiles(d)
	HudMissiles.alerte(d, convoi.camera, m, surface().tirs.menaces(m), false, convoi.temps, m is Porteur and m.armature.hors_service("3_radar"))
	if m is Porteur or m is Giravion:
		HudMissiles.reserve(d, m.reserve, Vector2(11, d.size.y - 57))
	d.draw_rect(Rect2(4, 4, 92, 16), Color(Jeu.FOND, 0.75))
	_texte(d, ("Soute %d/%d" % [Profil.charge(), Profil.places()]) if Jeu.aventure else "Ferraille %d" % surface().ferraille, Vector2(9, 15), Jeu.ACCENT)
	var dep := surface().depot_proche(m.position)
	if dep != Vector3.INF and not m.volant:
		_fleche(dep, Jeu.VERT, "Dépôt %d" % int(dep.distance_to(m.position) / 10.0))
	for g in convoi.relief.gisements:
		if g.vu and g.stock > 0.0 and g.foreuse == null and g.pos.distance_to(m.position) < 700.0 and g.pos.distance_to(m.position) > 70.0:
			_fleche(g.pos, Color("9d78f2") if g.filon else Jeu.ACCENT, str(int(g.pos.distance_to(m.position) / 10.0)))

	for k in surface().camps:
		if k.vu and k.reste > 0 and k.pos.distance_to(m.position) > 170.0:
			_fleche(k.pos, Jeu.ENNEMI, "Camp %d" % int(k.pos.distance_to(m.position) / 10.0))
	if surface().balise:
		_vers_la_base(d, m, surface().balise.position, "Ta base", Balise.COULEUR)
	var rang := 0
	for p: int in surface().balises_voisines:
		rang += 1
		_vers_la_base(d, m, surface().balises_voisines[p].position, "Base de %s" % Reseau.pseudo_de(p), Jeu.VERT if Reseau.allie(p) else Jeu.ENNEMI, rang)
	_dessiner_voisins(d, m)
	if Jeu.aventure:
		_dessiner_drones(d, Vector2(172, d.size.y - 40))
		_radar(d, m)
		_equipe(d, m)
		_bases_des_colons(d, true)
		_suivi_contrats(d, 28.0)
	for t in _textes:
		if not convoi.camera.is_position_behind(t.p):
			_texte(d, t.s, (_ecran(t.p) - Vector2(8, t.t * 16.0)).round(), t.c)

static func couleur_joueur(p: int) -> Color:
	if Reseau.allie(p):
		return Jeu.JOUEUR
	return Jeu.ENNEMI if Reseau.joueurs.has(p) and Reseau.joueurs[p].hostile > Reseau.horloge() else Jeu.VERT

## Ce que pilote chaque joueur posé ici : une machine, sinon son vaisseau.
func _principales() -> Dictionary:
	var l := {}
	for v in surface().visiteurs:
		if v.visible and v.vivant and (not l.has(v.jumeau.peer) or v.jumeau.pilotee()):
			l[v.jumeau.peer] = v
		elif v is Porteur and v.visible and v.vivant and not l[v.jumeau.peer].jumeau.pilotee():
			l[v.jumeau.peer] = v
	return l

## Le nom des autres joueurs au-dessus de ce qu'ils pilotent, ou une flèche au bord de l'écran.
func _dessiner_voisins(d: Control, m: Machine) -> void:
	if surface().visiteurs.is_empty():
		return
	var ici := m.position if m else convoi.camera.centre
	var l := _principales()
	for p: int in l:
		var v: Machine = l[p]
		var c := couleur_joueur(p)
		var haut := v.position + Vector3.UP * (v.modele.taille.y * 0.5 + 10.0 if v is Porteur else (62.0 if v is Mecha else 26.0))
		var nom := "%s %d" % [Reseau.pseudo_de(p), int(v.position.distance_to(ici) / 10.0)]
		var w := Jeu.police_texte.get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		var derriere := convoi.camera.is_position_behind(haut)
		var e := _ecran(haut)
		if derriere or e.x < 20 or e.x > d.size.x - 20 or e.y < 26 or e.y > d.size.y - 80: # hors de vue
			if m == null:
				continue
			var vers := v.position - m.position
			var droite := angle_difference(m.visee + convoi.camera.regard.x, atan2(-vers.x, -vers.z)) < 0.0
			var y := roundf(d.size.y * 0.42) + 16.0 + 12.0 * (l.keys().find(p) % 5)
			var x := d.size.x - 12.0 if droite else 12.0
			var s := 1.0 if droite else -1.0
			d.draw_colored_polygon(PackedVector2Array([Vector2(x + s * 5, y), Vector2(x - s, y - 4), Vector2(x - s, y + 4)]), c)
			_texte(d, nom, Vector2(x - 6 - w if droite else x + 6, y + 3), c)
			continue
		_texte(d, nom, (e - Vector2(w * 0.5, 8)).round(), c)
		d.draw_rect(Rect2(e - Vector2(12, 4), Vector2(24, 3)), Color(Jeu.FOND, 0.85))
		d.draw_rect(Rect2(e - Vector2(11, 3), Vector2(roundf(22.0 * clampf(v.coque / v.fiche.coque, 0.0, 1.0)), 1)), c)

## Où est ma base : une maison au-dessus d'elle, ou une flèche au bord de l'écran quand elle est hors de vue.
func _vers_la_base(d: Control, m: Machine, p: Vector3, texte: String, teinte: Color, rang := 0) -> void:
	var l := Machine._plat(p - m.position).length()
	if l < 140.0:
		return
	var nom := "%s %d" % [texte, int(l / 10.0)]
	var w := Jeu.police_texte.get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	var cam := convoi.camera
	if not cam.is_position_behind(p):
		var e := _ecran(p)
		if e.x > 8 and e.x < d.size.x - 8:
			e.y = clampf(e.y, 60.0, d.size.y - 90.0)
			Balise.icone(d, e, teinte)
			_texte(d, nom, (e - Vector2(w * 0.5, 7)).round(), teinte)
			return
	var v := p - m.position
	var droite := angle_difference(m.visee + cam.regard.x, atan2(-v.x, -v.z)) < 0.0
	var x := d.size.x - 12.0 if droite else 12.0
	var s := 1.0 if droite else -1.0
	var y := roundf(d.size.y * 0.42) + rang * 13.0
	d.draw_colored_polygon(PackedVector2Array([Vector2(x + s * 5, y), Vector2(x - s, y - 4), Vector2(x - s, y + 4)]), teinte)
	Balise.icone(d, Vector2(x - s * 8, y + 1), teinte)
	_texte(d, nom, Vector2(x - 14 - w if droite else x + 14, y + 3), teinte)

## Cases des drones du vaisseau, repère au-dessus de chacun, et ce que ferait un clic.
func _dessiner_drones(d: Control, o: Vector2) -> void:
	var p := surface().porteur
	if p == null or not is_instance_valid(p.escadrille):
		return
	p.escadrille.dessiner(d, o)
	for x in p.escadrille.en_vol():
		if not convoi.camera.is_position_behind(x.position):
			var e := _ecran(x.position)
			d.draw_rect(Rect2(e + Vector2(-1, -9), Vector2(3, 1)), x.fiche.couleur)
			d.draw_rect(Rect2(e + Vector2(0, -8), Vector2(1, 1)), x.fiche.couleur)
	if ordres().conduite == p and p.outil == Machine.Outil.DRONES:
		var h := surface().hostile_vise()
		var quoi := "Attaquer" if h else ("Miner" if not surface().gisement_vise().is_empty() else "")
		_texte(d, quoi, (d.size * 0.5 + Vector2(-Jeu.police_texte.get_string_size(quoi, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x * 0.5, 26)).round(), Jeu.JOUEUR)

## Ce qui entoure la machine, vu de dessus et tourné dans son sens de marche : radar du vaisseau, ou sonar.
func _radar(d: Control, m: Machine) -> void:
	var r := m.radar
	if r == null:
		return
	var points := []
	if fmod(convoi.temps, 0.24) < 0.16: # missiles qui arrivent
		for t in surface().tirs.menaces(m):
			points.append([t.pos, Color.WHITE, 2])
	for g in convoi.relief.gisements:
		if g.vu and g.stock > 0.0:
			points.append([g.pos, Color("9d78f2") if g.filon else Jeu.ACCENT, 1])
	for k in convoi.relief.caches:
		if k.pleine:
			points.append([k.pos, Jeu.VERT, 1])
	if surface().porteur and surface().porteur != m:
		points.append([surface().porteur.position, Jeu.JOUEUR, 2])
	for v in surface().visiteurs:
		if v.visible and v.vivant:
			points.append([v.position, couleur_joueur(v.jumeau.peer), 3 if v.jumeau.pilotee() else 2])
	for k in surface().camps:
		if k.vu and k.reste > 0:
			points.append([k.pos, Jeu.ENNEMI.darkened(0.2), 2])
	for q in surface().postes:
		if q.vu or q.centre.distance_to(m.position) < 1500.0:
			points.append([q.centre, q.couleur() if q.vu else Color("ffa088"), 2])
		for k in q.cachettes:
			if q.vu and not k.vide and k.pos.distance_to(m.position) < 400.0:
				points.append([k.pos, Color("ffe795"), 1])
	if surface().balise:
		points.append([surface().balise.position, Balise.COULEUR, 3])
	for p: int in surface().balises_voisines:
		points.append([surface().balises_voisines[p].position, Jeu.VERT if Reseau.allie(p) else Jeu.ENNEMI, 3])
	HudRadar.ecran(d, r, Vector2(d.size.x - 40, 40), 34.0, m.visee + convoi.camera.regard.x, points, convoi.temps)
	var cible := r.tenue() as Hostile
	var avance := Vector3.INF
	var portee := 0.0
	if cible and m.arme_sol and m.outil == Machine.Outil.ARME:
		var arme := m.arme_sol.arme
		portee = arme.portee
		if arme.type == DonneesArme.Type.PROJECTILE:
			avance = Surface.anticiper(m.arme_sol.global_position, TirsSol.centre_de(cible), cible.vitesse_reelle(), arme, m.vitesse_reelle())
	HudRadar.marques(d, convoi.camera, r, avance, portee * 1.15, convoi.temps)

func _viser(d: Control, m: Machine, c: Vector2) -> void:
	var s := surface()
	if s.touche_confirmee > 0.0:
		for v in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			d.draw_line(c + v * 8.0, c + v * 12.0, Color.WHITE, 1.0)
	var h := m.arme_sol.cible
	var arme := m.arme_sol.arme
	if arme.largage and arme.type != DonneesArme.Type.MISSILE:
		_repere_de_bombe(d, m, arme)
		return
	if arme.type == DonneesArme.Type.FAISCEAU:
		HudVol.jauge_laser(d, c, arme, m.arme_sol.part_charge, m.arme_sol.tient, m.arme_sol.charge(), true)
	if arme.verrouillage > 0.0:
		HudMissiles.cone(d, convoi.camera, c, arme)
		if h and is_instance_valid(h) and h.vivant:
			HudMissiles.accrochage(d, convoi.camera, arme, TirsSol.centre_de(h), m.arme_sol.verrou, m.arme_sol._voit, convoi.temps)
		return
	if h and is_instance_valid(h) and h.vivant and arme.type == DonneesArme.Type.PROJECTILE and not convoi.camera.is_position_behind(h.position):
		var ou := s.repere_d_avance(m.arme_sol.global_position, h, arme, m)
		var t := Balistique.pronostic_sol(arme, m.arme_sol.global_position, h, m.vitesse_reelle(), convoi.trajet)
		if t == Color.WHITE:
			t = arme.couleur
		if h is Machine or not Balistique.assistee():
			HudVol.repere_d_avance(d, _ecran(TirsSol.centre_de(h)), _ecran(ou), t)
		else:
			d.draw_rect(Rect2(_ecran(ou) - Vector2(2, 2), Vector2(5, 5)), t, false, 1.0)

## Là où tomberaient les bombes si on les lâchait maintenant : le tapis entier, de la première à la dernière.
func _repere_de_bombe(d: Control, m: Machine, arme: DonneesArme) -> void:
	var de := m.position + Vector3.DOWN * (m.modele.taille.y * 0.5 + 4.0)
	var vit := m.vitesse_reelle()
	var a := surface().chute_de_bombe(de, vit, arme)
	var b := surface().chute_de_bombe(de + vit * 0.15 * (arme.rafale - 1), vit, arme)
	var pret := m.arme_sol.charge() >= 1.0 and m.arme_sol.compte() != 0
	var c := arme.couleur if pret else Color(Jeu.TEXTE_DOUX, 0.7)
	for x in surface().infrastructures(): # dessous, ça vaut le coup
		if pret and Machine._plat(x.position - a.lerp(b, 0.5)).length() < arme.zone + a.distance_to(b) * 0.5:
			c = Jeu.ENNEMI
	if convoi.camera.is_position_behind(a) or convoi.camera.is_position_behind(b):
		return
	_cercle(a, arme.zone, c, 28)
	if a.distance_to(b) > 12.0:
		_cercle(b, arme.zone, c, 28)
		for i in 7:
			d.draw_rect(Rect2(_ecran(a.lerp(b, i / 6.0)), Vector2(2, 1)), c)
	var e := _ecran(a)
	d.draw_line(e - Vector2(5, 0), e + Vector2(5, 0), c, 1.0)
	d.draw_line(e - Vector2(0, 5), e + Vector2(0, 5), c, 1.0)
	if arme.souffle > 0.0 and de.y - a.y < arme.souffle * (1.0 - Souffle.DEBUT_DEGATS): # il sera encore au-dessus quand elle explosera
		_texte(d, "Trop bas", e + Vector2(-18, 16), Jeu.ENNEMI if fmod(convoi.temps, 0.4) < 0.26 else Jeu.ACCENT)
	_texte(d, "%.1f s" % (Machine._plat(a - de).length() / maxf(Machine._plat(vit).length(), 1.0)) if Machine._plat(vit).length() > 20.0 else "", e + Vector2(9, 3), c)

## Cadre et barre de vie des hostiles visibles.
func _dessiner_hostiles(d: Control) -> void:
	var s := surface()
	for h in s.hostiles:
		if convoi.camera.is_position_behind(h.position) or h.position.distance_to(convoi.camera.global_position) > 1300.0 or not s.connu(h):
			continue
		if ordres().conduite and ordres().conduite.radar and ordres().conduite.radar.verrou == h: # le cadre du radar le montre déjà
			continue
		var e := _ecran(h.position + Vector3.UP * 5.0)
		if not Rect2(Vector2.ZERO, d.size).has_point(e):
			continue
		var r := clampf(roundf(_ecran(h.position + convoi.camera.global_basis.x * h.rayon).distance_to(_ecran(h.position))), 4.0, 26.0)
		var c := Jeu.ENNEMI if h.ionise <= 0.0 else Color("9d78f2")
		for v in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			d.draw_rect(Rect2(e + v * r - Vector2(2 if v.x > 0 else 0, 0), Vector2(3, 1)), c)
		if h.coque < h.fiche.coque:
			d.draw_rect(Rect2(e + Vector2(-10, -r - 6), Vector2(20, 3)), Color(Jeu.FOND, 0.9))
			d.draw_rect(Rect2(e + Vector2(-10, -r - 6), Vector2(roundf(20.0 * clampf(h.coque / h.fiche.coque, 0, 1)), 3)), c)

func _dessiner_lieux(c: Control, clignote: bool) -> void:
	_lieux_colonie(c, clignote)
	for b in surface().batiments_voisins:
		c.draw_rect(Rect2(_sur_carte(b.position) - Vector2.ONE, Vector2(2, 2)), couleur_joueur(b.voisin).darkened(0.25))
	for v in surface().visiteurs:
		if v.visible and v.vivant:
			c.draw_rect(Rect2(_sur_carte(v.position) - Vector2(1, 1), Vector2(4, 4) if v.jumeau.pilotee() or v is Porteur else Vector2(2, 2)), couleur_joueur(v.jumeau.peer))
	for q in surface().postes:
		var v := _sur_carte(q.centre)
		var t: Color = q.couleur() if q.vu else Color("ffa088")
		c.draw_rect(Rect2(v - Vector2(3, 3), Vector2(7, 7)), t, false, 1.0)
		c.draw_rect(Rect2(v - Vector2(1, 1), Vector2(3, 3)), t)
	for k in surface().camps:
		if k.vu and k.reste > 0:
			c.draw_rect(Rect2(_sur_carte(k.pos) - Vector2(2, 2), Vector2(5, 5)), Jeu.ENNEMI, not clignote, 1.0 if clignote else -1.0)
	for h in surface().hostiles:
		if (h.alerte > 0.0 or h.cible) and surface().connu(h):
			c.draw_rect(Rect2(_sur_carte(h.position), Vector2(2, 2)), Jeu.ENNEMI)

## Les bases des colons : la plus proche est fléchée, avec ses cachettes et la fouille en cours.
func _bases_des_colons(d: Control, conduite: bool) -> void:
	var m := ordres().conduite
	var ou: Vector3 = m.position if m else convoi.camera.centre
	var proche: Poste = null
	for p in surface().postes:
		if (not p.vu or p.interessant()) and (proche == null or p.centre.distance_to(ou) < proche.centre.distance_to(ou)):
			proche = p
	if proche and conduite and ou.distance_to(proche.centre) > proche.fiche.rayon:
		_fleche(proche.centre, proche.couleur() if proche.vu else Color("ffa088"), "%s %d" % [proche.fiche.nom if proche.vu else "Signal inconnu", int(ou.distance_to(proche.centre) / 10.0)])
	if m and surface().poste_habite(m.position):
		var t := Touches.texte("[{accoster}] Parler aux habitants de %s") % surface().poste_habite(m.position).fiche.nom
		_texte(d, t, Vector2(roundf((d.size.x - Jeu.police_texte.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x) * 0.5), d.size.y - 34.0), Jeu.VERT)
	for p in surface().postes:
		if not p.vu:
			continue
		for c in p.cachettes:
			if c.vide or c.pos.distance_to(ou) > (260.0 if conduite else 1200.0) or convoi.camera.is_position_behind(c.pos):
				continue
			var e := _ecran(c.pos + Vector3.UP * 26.0)
			if not Rect2(Vector2(4, 30), d.size - Vector2(8, 80)).has_point(e):
				continue
			_texte(d, "Cachette", e - Vector2(20, 4), Color("ffe795"))
			if c.t > 0.0:
				d.draw_rect(Rect2(e + Vector2(-20, 0), Vector2(41, 4)), Color(Jeu.FOND, 0.9))
				d.draw_rect(Rect2(e + Vector2(-19, 1), Vector2(roundf(39.0 * c.t / Poste.TEMPS_FOUILLE), 2)), Jeu.VERT)

var _accueil: PanneauPoste

func ouvrir_poste() -> void:
	if is_instance_valid(_accueil):
		_accueil.queue_free()
		_accueil = null
		return
	var m := ordres().conduite
	var p := surface().poste_habite(m.position) if m else null
	for a in ordres().selection:
		if p == null and surface().poste_habite(a.position):
			p = surface().poste_habite(a.position)
	if p == null or surface().en_transit:
		return
	Sons.jouer("clic")
	ordres().rendre_commandes()
	_accueil = PanneauPoste.new()
	_accueil.surface = surface()
	_accueil.poste = p
	_racine.add_child(_accueil)

func _suivi_contrats(d: Control, y: float) -> void:
	for c in Profil.contrats:
		var t := Contrats.suivi(c)
		d.draw_rect(Rect2(3, y - 8, Jeu.police_texte.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 14, 11), Color(Jeu.FOND, 0.75))
		d.draw_rect(Rect2(6, y - 4, 3, 3), Jeu.ACCENT)
		_texte(d, t, Vector2(13, y), Jeu.TEXTE)
		y += 12.0

func _dessiner_etat(d: Control) -> void:
	var s := surface()
	if s.en_transit:
		return
	if Jeu.aventure:
		_dessiner_drones(d, Vector2(120, 4))
		_bases_des_colons(d, false)
		_suivi_contrats(d, 54.0)
	_dessiner_hostiles(d)
	_dessiner_voisins(d, null)
	var o := ordres()
	d.draw_rect(Rect2(4, 4, 112, 38), Color(Jeu.FOND, 0.9))
	d.draw_rect(Rect2(4.5, 4.5, 111, 37), Jeu.BORD, false, 1.0)
	if Jeu.aventure:
		_texte(d, "Soute %d/%d" % [Profil.charge(), Profil.places()], Vector2(9, 15), Jeu.ENNEMI if Profil.charge() >= Profil.places() else Jeu.ACCENT)
		_texte(d, "Mode essai : tout est libre" if Profil.sol_libre else "Places libres %d" % s.baies_libres(), Vector2(9, 26), Jeu.TEXTE_DOUX)
	else:
		_texte(d, "Ferraille %d" % s.ferraille, Vector2(9, 15), Jeu.ACCENT)
		_texte(d, "Énergie %d/%d" % [s.conso_reseau, s.production_reseau], Vector2(9, 26), Jeu.VERT if s.conso_reseau <= s.production_reseau else Jeu.ENNEMI)
	_texte(d, "Altitude %d" % int(s.porteur.hauteur_sol), Vector2(9, 37), Jeu.TEXTE_DOUX if s.porteur.hauteur_sol < s.region().altitude_largage else Color("9d78f2"))
	for m in s.machines: # chargement des méchas
		if m is Mecha and m.soute > 0.5:
			var e := _ecran(m.position + Vector3.UP * 62.0)
			d.draw_rect(Rect2(e - Vector2(11, 1), Vector2(22, 4)), Color(Jeu.FOND, 0.85))
			d.draw_rect(Rect2(e - Vector2(10, 0), Vector2(roundf(20.0 * m.soute / m.fiche.soute), 2)), Jeu.ACCENT)
	# tige du vaisseau jusqu'au sol, comme en orbite
	var pied := Vector3(s.porteur.position.x, convoi.relief.hauteur(s.porteur.position.x, s.porteur.position.z) + 2.0, s.porteur.position.z)
	d.draw_line(_ecran(s.porteur.position), _ecran(pied), Color(Jeu.JOUEUR, 0.45), 1.0)
	_cercle(pied, 18.0, Color(Jeu.JOUEUR, 0.8), 20)
	for l in s.liens: # câbles
		if is_instance_valid(l[0]) and is_instance_valid(l[1]):
			var c := Jeu.VERT if l[0].alimente and l[1].alimente else Jeu.ENNEMI
			var a := _ecran(l[0].position + Vector3.UP * 12.0)
			var b := _ecran(l[1].position + Vector3.UP * 12.0)
			var n := int(a.distance_to(b) / 5.0)
			for i in n:
				d.draw_rect(Rect2(a.lerp(b, (i + fmod(convoi.temps * 2.0, 1.0)) / maxf(n, 1)).round(), Vector2(2, 1)), Color(c, 0.75))
	for b in s.batiments:
		if not b.en_service():
			continue
		var e := _ecran(b.position + Vector3.UP * (b._corps.position.y * 2.4 + 8.0))
		if b.coque < b.fiche.coque * 0.98:
			var part: float = b.coque / b.fiche.coque
			d.draw_rect(Rect2(e - Vector2(13, 1), Vector2(26, 4)), Color(Jeu.FOND, 0.85))
			d.draw_rect(Rect2(e - Vector2(12, 0), Vector2(roundf(24 * part), 2)), Jeu.VERT if part > 0.4 else Jeu.ENNEMI)
		if not b.alimente and fmod(convoi.temps, 1.0) < 0.65:
			_texte(d, "Pas de courant", e - Vector2(38, 4), Jeu.ENNEMI)
		elif b.fiche.role == DonneesBatiment.Role.DOME:
			_texte(d, "Dôme %d %%" % roundi(100.0 * b.bouclier / b.fiche.bouclier) if b.dome_leve() else "Dôme : %d s" % ceili(b.releve), e - Vector2(18, 4), Jeu.JOUEUR if b.dome_leve() else Jeu.ENNEMI)
		elif b.fiche.role == DonneesBatiment.Role.FOREUSE:
			_texte(d, str(int(b.gisement.stock)) if b.gisement.stock > 0.0 else ("Épuisé" if b.dossier.is_empty() else "Filet"), e - Vector2(9, 4), Jeu.ACCENT)
	for g in convoi.relief.gisements:
		if g.vu and g.foreuse == null and g.stock > 0.0:
			_repere_gisement(g)
	if s.balise:
		var e := _ecran(s.balise.position)
		Balise.icone(d, e)
		_texte(d, "Ta base", e - Vector2(18, 7), Balise.COULEUR)
	for t in _textes:
		_texte(d, t.s, (_ecran(t.p) - Vector2(8, t.t * 16.0)).round(), t.c)
	if o.a_poser:
		_dessiner_placement(o)

func _repere_gisement(g: Dictionary) -> void:
	var e := convoi.camera.unproject_position(g.pos + Vector3.UP * 34.0)
	if Rect2(Vector2(10, 45), _dessin.size - Vector2(20, 60)).has_point(e) and not convoi.camera.is_position_behind(g.pos):
		_texte(_dessin, ("Filon %d" if g.filon else "Minerai %d") % int(g.stock), (e - Vector2(30, 0)).round(), Color("9d78f2") if g.filon else Jeu.ACCENT)

func _dessiner_placement(o: CommandesSurface) -> void:
	var s := surface()
	var ok := o.refus == ""
	var c := Jeu.VERT if ok else Jeu.ENNEMI
	_cercle(Vector3(s.porteur.position.x, 0, s.porteur.position.z), s.region().rayon_largage, Color(Jeu.JOUEUR, 0.9), 90)
	var r := 30.0
	if o.a_poser is DonneesBatiment:
		r = LecteurVox.charger(o.a_poser.modele).taille.x * 0.5
		if o.a_poser.rayon_effet > 0.0:
			_cercle(o.point_pose, o.a_poser.rayon_effet, Color(Jeu.JOUEUR, 0.8), 90)
		if o.a_poser.rayon_reseau > 0.0:
			_cercle(o.point_pose, o.a_poser.rayon_reseau, Color(Jeu.VERT, 0.55), 60)
			for b in s.batiments: # à quoi serait-il relié ?
				if b.position.distance_to(o.point_pose) < maxf(b.fiche.rayon_reseau, o.a_poser.rayon_reseau):
					_dessin.draw_line(_ecran(b.position + Vector3.UP * 12.0), _ecran(o.point_pose + Vector3.UP * 12.0), Color(Jeu.VERT, 0.8), 1.0)
	var pts := PackedVector2Array()
	for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)]:
		var p := o.point_pose + Vector3(q.x * r, 0, q.y * r)
		p.y = convoi.relief.hauteur(p.x, p.z) + 2.0
		pts.append(_ecran(p))
	_dessin.draw_polyline(pts, c, 1.0)
	_dessin.draw_line(_ecran(s.porteur.position), _ecran(o.point_pose), Color(c, 0.5), 1.0)
	if Jeu.aventure and o.a_poser is DonneesBatiment:
		var t := "%s : %s     courant %+d" % [o.a_poser.nom, "libre" if Profil.sol_libre else _cout_en_matieres(o.a_poser), o.a_poser.energie]
		var w := Jeu.police_texte.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		_dessin.draw_rect(Rect2(roundf(_dessin.size.x * 0.5 - w * 0.5) - 6, 34, w + 12, 14), Color(Jeu.FOND, 0.9))
		_texte(_dessin, t, Vector2(roundf(_dessin.size.x * 0.5 - w * 0.5), 44), Jeu.ACCENT)
	if not ok:
		_texte(_dessin, o.refus, _ecran(o.point_pose) + Vector2(12, -8), c)

func _lieux_colonie(c: Control, _clignote: bool) -> void:
	for g in convoi.relief.gisements:
		if g.vu and g.stock > 0.0:
			c.draw_rect(Rect2(_sur_carte(g.pos), Vector2(2, 2)), Color("9d78f2") if g.filon else Jeu.ACCENT)
	if surface().balise:
		Balise.icone(c, _sur_carte(surface().balise.position) + Vector2(0, -5))
	for b in surface().batiments:
		c.draw_rect(Rect2(_sur_carte(b.position) - Vector2.ONE, Vector2(3, 3)), Jeu.JOUEUR if b.alimente else Jeu.ENNEMI)
