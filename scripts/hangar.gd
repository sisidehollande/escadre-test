## Comptoir où l'on accoste : hangar pour dessiner son vaisseau, marché, boutique et services.
class_name Hangar
extends Node3D

enum Page { ACCUEIL, ATELIER, MARCHE, BOUTIQUE, FLOTTE, ARMURERIE, CONTRATS, MARCHAND, GARAGE }

const PLATEFORME := Vector3(0, 6, 8)

@onready var rendu: Rendu = $Rendu
@onready var camera: Camera3D = $Camera3D

var page := Page.ACCUEIL
var _racine: Control
var _contenu: Control
var _credits: Label
var _maquette: MeshInstance3D
var _canons: Array[Node] = []
var _matiere := ShaderMaterial.new()
var _matiere_coque: ShaderMaterial
var _tourne := 0.6
var _temps := 0.0
var _fenetre: Control
var _glisse := false
var _souffle := 0.0
var _parti := false

func _ready() -> void:
	Profil.assurer()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Input.set_custom_mouse_cursor(null)
	var fiche := comptoir()
	_matiere.shader = preload("res://shaders/voxel.gdshader")
	_matiere.set_shader_parameter("poussee", 0.15)
	_matiere_coque = _matiere.duplicate()
	var decor := MeshInstance3D.new()
	var mod := LecteurVox.charger("res://modeles/hangar.vox")
	decor.mesh = mod.maillage
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/voxel.gdshader")
	decor.material_override = mat
	decor.scale = Vector3.ONE * 2.0
	decor.position = Vector3(0, mod.taille.y * 0.84, 0) # le pivot du modèle est à 42 % de sa hauteur
	add_child(decor)
	for l in [[Vector3(-70, 70, 30), Color("46c8ee"), 5.0], [Vector3(70, 60, 40), Color("f5ad38"), 4.0], [Vector3(0, 80, 60), Color("d8e4e6"), 4.5], [Vector3(-95, 50, -40), Color("46c8ee"), 5.0], [Vector3(95, 50, -40), Color("f5ad38"), 4.0]]:
		var o := OmniLight3D.new()
		o.position = l[0]
		o.light_color = l[1]
		o.light_energy = l[2]
		o.omni_range = 230.0
		o.omni_attenuation = 0.8
		add_child(o)
	_maquette = MeshInstance3D.new()
	_maquette.material_override = _matiere_coque
	add_child(_maquette)
	refaire_maquette()

	var couche := CanvasLayer.new()
	couche.layer = 10
	add_child(couche)
	_racine = Control.new()
	_racine.theme = Jeu.theme_interface()
	_racine.set_anchors_preset(Control.PRESET_FULL_RECT)
	couche.add_child(_racine)
	_racine.gui_input.connect(_tourner_a_la_souris)
	Profil.change.connect(_maj_credits)
	Reseau.rencontre.change.connect(_suivre_rencontre)
	Reseau.rencontre.interrompue.connect(func() -> void:
		if is_instance_valid(_fenetre):
			_fenetre.queue_free()
		_fenetre = Interface.fenetre(_racine, "Partie terminée", Jeu.ACCENT, [["Menu principal", Jeu.retour_menu]], _label("L'hôte a quitté la partie.", Jeu.TEXTE_DOUX)))
	Reseau.change.connect(func() -> void:
		if page == Page.ACCUEIL and not _parti and is_instance_valid(_contenu):
			ouvrir(Page.ACCUEIL))
	ouvrir(Page.ACCUEIL)
	_placer_camera(1.0)
	if not Profil.nouvelles.is_empty():
		_message.call_deferred(fiche.nom, "\n".join(Profil.nouvelles.map(func(n: Array) -> String: return n[0])), "Merci")
		Profil.nouvelles = []
	if not Profil.primes.has("bienvenue"):
		Profil.primes["bienvenue"] = true
		_bienvenue.call_deferred(fiche)

func comptoir() -> DonneesComptoir:
	return Profil.comptoirs()[Profil.comptoir]

func _bienvenue(fiche: DonneesComptoir) -> void:
	_message(fiche.nom, "Les mondes sont devenus toxiques. Leurs bases sont presque toutes vides,\net ce qui reste de nous tourne autour de l'étoile, dans des habitats.\n\nVoici la Luciole, ton premier vaisseau. Mine les astéroïdes,\nprends des contrats, et descends chercher ce qu'on a laissé en bas.\n\nSurveille ton carburant : la glace le recharge.", "C'est parti")

func _message(titre: String, texte: String, bouton: String) -> void:
	if is_instance_valid(_fenetre):
		_fenetre.queue_free()
	_fenetre = Interface.fenetre(_racine, titre, Jeu.JOUEUR, [[bouton, func() -> void: _fenetre.queue_free()]], _label(texte, Jeu.TEXTE))

# ------------------------------------------------------------------ maquette et caméra
## Vaisseau exposé sur la plateforme : celui qui est à quai, ou celui que l'on modifie.
var _montre := 0

func _a_montrer() -> int:
	if page == Page.GARAGE:
		return _au_garage
	return Profil.actif if page in [Page.ATELIER, Page.FLOTTE, Page.ARMURERIE] else Profil.vaisseau_amarre()

## Reconstruit le modèle 3D à partir du dessin.
func refaire_maquette() -> void:
	_montre = _a_montrer()
	var plan: Plan = Profil.flotte[_montre].plan
	var m := plan.construire()
	_maquette.mesh = m.maillage
	for c in _canons:
		c.queue_free()
	_canons.clear()
	var f := plan.fiche(Profil.cle_modele(_montre))
	m = LecteurVox.charger(Profil.cle_modele(_montre))
	for i in mini(f.armes.size(), m.tourelles.size()):
		var t := MeshInstance3D.new()
		t.mesh = LecteurVox.charger(f.armes[i].modele, true).maillage
		t.material_override = _matiere
		t.position = m.tourelles[i]
		_maquette.add_child(t)
		_canons.append(t)
	_maquette.set_meta("bas", m.taille.y * 0.42)
	_montrer_organes()

## Vue aux rayons X : la coque devient une trame, et les organes apparaissent dedans.
var _rayons_x := false
var _organes: Array[MeshInstance3D] = []

func _armature_montree() -> Armature:
	var cle := Profil.cle_modele(_montre)
	var f: DonneesVaisseau = Profil.flotte[_montre].plan.fiche(cle)
	var a := Armature.monter(f, LecteurVox.charger(cle), f.coque)
	a.lire(Profil.flotte[_montre].get("organes", {}))
	return a

func _montrer_organes() -> void:
	for n in _organes:
		n.queue_free()
	_organes.clear()
	var a := _armature_montree()
	a.marquer(_matiere_coque)
	var voir := _rayons_x and page == Page.ACCUEIL
	_matiere_coque.set_shader_parameter("furtif", 0.62 if voir else 0.0)
	_matiere.set_shader_parameter("furtif", 0.62 if voir else 0.0)
	if not voir:
		return
	for o in a.organes:
		var n := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = o.demi * 1.9
		n.mesh = b
		var mat := StandardMaterial3D.new()
		mat.albedo_color = o.fiche.couleur if o.etat() == 0 else Armature.COULEURS[o.etat()]
		mat.albedo_color = mat.albedo_color.darkened(0.35)
		mat.emission_enabled = true
		mat.emission = mat.albedo_color
		mat.emission_energy_multiplier = 0.25
		n.material_override = mat
		n.position = o.centre
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_maquette.add_child(n)
		_organes.append(n)

func _process(delta: float) -> void:
	_temps += delta
	if not _a_evaluer.is_empty():
		_avancer_garage()
	if not _glisse:
		_tourne += delta * (0.22 if page == Page.ATELIER else 0.12)
	_souffle = lerpf(_souffle, 1.0 if _parti else 0.0, delta * 2.0)
	_maquette.rotation.y = _tourne
	var grand := LecteurVox.charger(Profil.cle_modele(_montre)).taille.z
	_maquette.scale = Vector3.ONE * minf(1.0, 74.0 / grand) # un amiral ne tient pas dans le hangar : on montre une maquette
	_maquette.position = PLATEFORME + Vector3(0, _maquette.get_meta("bas") * _maquette.scale.x + 5.0 + sin(_temps * 0.9) * 0.8, 0)
	_placer_camera(1.0 - exp(-5.0 * delta))
	rendu.suivre(Vector3(_temps * 6.0, 0, 300), 0.0)

## La vue se décale pour laisser la place aux panneaux.
func _placer_camera(k: float) -> void:
	var grand := minf(maxf(LecteurVox.charger(Profil.cle_modele(_montre)).taille.z, LecteurVox.charger(Profil.cle_modele(_montre)).taille.x), 74.0)
	var recul := 62.0 + grand * 1.4
	var haut := 0.42
	var ecart := -0.22
	match page:
		Page.ATELIER:
			recul = 70.0 + grand * 1.75
			haut = 0.85
			ecart = -0.17
		Page.ARMURERIE, Page.CONTRATS:
			ecart = -0.62
		Page.MARCHE, Page.BOUTIQUE, Page.FLOTTE, Page.MARCHAND:
			ecart = -0.42
	var oeil := PLATEFORME + Vector3(0, sin(haut), cos(haut)) * recul + Vector3(0, 6, 0)
	var vue := Transform3D(Basis(), oeil).looking_at(PLATEFORME + Vector3(0, 9, 0), Vector3.UP)
	camera.global_transform = camera.global_transform.interpolate_with(vue, k)
	camera.h_offset = lerpf(camera.h_offset, ecart * recul * 0.62, k)

func _tourner_a_la_souris(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		_glisse = e.pressed
	elif e is InputEventMouseMotion and _glisse:
		_tourne += e.relative.x * 0.012

# ------------------------------------------------------------------ pages
func _label(texte: String, c: Color, titre := false) -> Label:
	var l := Label.new()
	l.text = texte
	l.add_theme_color_override("font_color", c)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if titre:
		l.add_theme_font_override("font", Jeu.police_titre)
		l.add_theme_font_size_override("font_size", 18)
	return l

func _bouton(parent: Control, texte: String, aide: String, action: Callable, large := 0.0, titre := false) -> Button:
	var b := Button.new()
	b.text = texte
	b.tooltip_text = aide
	b.focus_mode = Control.FOCUS_NONE
	if titre:
		b.add_theme_font_override("font", Jeu.police_titre)
		b.add_theme_font_size_override("font_size", 18)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(large, 26 if titre else 16)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _maj_credits() -> void:
	if is_instance_valid(_credits):
		_credits.text = "%s   Soute %d/%d" % [Profil.texte_credits(), Profil.charge(), Profil.places()]

func ouvrir(p: Page) -> void:
	if p != Page.ACCUEIL and Reseau.rencontre.active() and Reseau.rencontre.suis_pret(): # on change de vaisseau : plus prêt
		Reseau.rencontre.demander("pret", "")
	page = p
	if is_instance_valid(_maquette) and _montre != _a_montrer():
		refaire_maquette()
	elif is_instance_valid(_maquette):
		_montrer_organes()
	if is_instance_valid(_contenu):
		_contenu.queue_free()
	_credits = null
	if p == Page.ATELIER:
		var e := Editeur.new()
		_contenu = e
		_racine.add_child(e)
		e.modifie.connect(refaire_maquette)
		e.termine.connect(func() -> void:
			refaire_maquette()
			_ajuster_reserves()
			Profil.sauver()
			ouvrir(Page.ACCUEIL))
		return
	_contenu = Control.new()
	_contenu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_contenu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_racine.add_child(_contenu)
	match p:
		Page.ACCUEIL: _accueil()
		Page.MARCHE: _marche()
		Page.BOUTIQUE: _boutique()
		Page.FLOTTE: _flotte()
		Page.ARMURERIE: _armurerie()
		Page.CONTRATS: _contrats()
		Page.MARCHAND: _marchand()
		Page.GARAGE: _garage()
	_maj_credits()

## Le dessin a pu réduire les réservoirs ou la soute.
func _ajuster_reserves() -> void:
	var b := Profil.plan.bilan()
	Profil.oxygene = minf(Profil.oxygene, b.oxygene)
	Profil.carburant = minf(Profil.carburant, b.carburant)

func _colonne(large: float) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Jeu.boite(Color(Jeu.FOND, 0.94), Jeu.BORD, 8))
	_contenu.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	p.offset_left = 8
	p.offset_top = 8
	p.offset_bottom = -8
	p.offset_right = 8 + large
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	p.add_child(v)
	return v

# ------------------------------------------------------------------ salon d'une rencontre
var _pret_vu := false

func _suivre_rencontre() -> void:
	if page == Page.ACCUEIL and not _parti and is_instance_valid(_contenu) and _pret_vu != Reseau.rencontre.suis_pret():
		ouvrir(Page.ACCUEIL)

## Pendant une rencontre, le hangar ne sert qu'à choisir et préparer son vaisseau.
func _accueil_rencontre() -> void:
	var r := Reseau.rencontre
	_pret_vu = r.suis_pret()
	var v := _colonne(222)
	v.add_child(_label("Salon", Jeu.ACCENT, true))
	_paragraphe(v, r.mode.description, Jeu.TEXTE_DOUX, 200)
	v.add_child(HSeparator.new())
	_bouton(v, "Choisir un vaisseau", "", ouvrir.bind(Page.FLOTTE), 200, true)
	_bouton(v, "Concevoir le vaisseau", "", ouvrir.bind(Page.ATELIER), 200, true)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	v.add_child(h)
	_bouton(h, "Garage", "", func() -> void:
		_au_garage = Profil.actif
		ouvrir(Page.GARAGE), 98, true)
	_bouton(h, "Armurerie", "", ouvrir.bind(Page.ARMURERIE), 98, true)
	_bouton(v, "Inviter : adresse et joueurs", "", func() -> void:
		if is_instance_valid(_fenetre):
			_fenetre.queue_free()
		_fenetre = Interface.fenetre(_racine, "Partie à plusieurs", Jeu.JOUEUR, [["Fermer", func() -> void: _fenetre.queue_free()]], Salon.liste()), 200)
	var esp := Control.new()
	esp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(esp)
	var pb: Array = Profil.plan.problemes(Profil.pixels_max(), Profil.stock_pour_actif()).slice(0, 2)
	var gros := r.refus_vaisseau(Profil.actif)
	if gros != "":
		pb.append(gros)
	if not pb.is_empty():
		_paragraphe(v, "\n".join(pb), Jeu.ENNEMI, 200)
	var pret := _bouton(v, "Annuler" if _pret_vu else "Prêt", "", func() -> void:
		Sons.jouer("achat" if not r.suis_pret() else "clic", 0.6)
		if not r.suis_pret():
			Profil.sauver()
		r.demander("pret", "" if r.suis_pret() else Profil.plan.nom), 200, true)
	pret.add_theme_color_override("font_color", Jeu.TEXTE if _pret_vu else Jeu.VERT)
	pret.disabled = not pb.is_empty()
	_bouton(v, "Quitter la partie", "", func() -> void:
		Profil.sauver()
		Jeu.retour_menu(), 200)
	_fiche_vaisseau()
	_contenu.add_child(PanneauRencontre.new())

func _accueil() -> void:
	if Reseau.rencontre.active():
		_accueil_rencontre()
		return
	var f := comptoir()
	var v := _colonne(222)
	v.add_child(_label(f.nom, Jeu.ACCENT, true))
	var d := _label(f.description, Jeu.TEXTE_DOUX)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size.x = 200
	v.add_child(d)
	if f.population > 0 and not f.mobile:
		v.add_child(_label("%s survivants   %s" % [_milliers(f.population), Contrats.nom_rang(Profil.comptoir)], Jeu.JOUEUR))
	var camp := Factions.du_comptoir(Profil.comptoir)
	if camp != "":
		var bf := _bouton(v, "%s : %s" % [Factions.fiche(camp).nom, "tu en fais partie" if Profil.engagement == camp else Factions.relation(camp)], "Les deux factions, ce qu'elles pensent de toi, et comment t'engager.", _factions, 200)
		bf.add_theme_color_override("font_color", Factions.fiche(camp).couleur)
	_credits = _label("", Jeu.TEXTE)
	v.add_child(_credits)
	if Reseau.actif():
		_bouton(v, "Joueurs en ligne : %d" % (Reseau.joueurs.size() + 1), "Qui joue, où, et comment te rejoindre.", func() -> void:
			if is_instance_valid(_fenetre):
				_fenetre.queue_free()
			_fenetre = Interface.fenetre(_racine, "Partie à plusieurs", Jeu.JOUEUR, [["Fermer", func() -> void: _fenetre.queue_free()]], Salon.liste()), 200)
	if Profil.vaisseau_amarre() != Profil.actif:
		v.add_child(_label("À quai : %s. %s attend au large" % [Profil.flotte[Profil.vaisseau_amarre()].plan.nom, Profil.plan.nom], Jeu.VERT))
	v.add_child(HSeparator.new())
	var hg := HBoxContainer.new()
	hg.add_theme_constant_override("separation", 4)
	v.add_child(hg)
	_bouton(hg, "Garage", "Monter sur ton vaisseau les armes et les modules achetés.", func() -> void:
		_au_garage = Profil.actif
		ouvrir(Page.GARAGE), 200 if f.mobile else 98, true)
	if not f.mobile:
		_bouton(hg, "Armurerie", "Armes, munitions spéciales et améliorations.", ouvrir.bind(Page.ARMURERIE), 98, true)
	if f.hangar:
		_bouton(v, "Concevoir le vaisseau", "L'atelier : coque, couleurs, relief et modules.", ouvrir.bind(Page.ATELIER), 200, true)
		_bouton(v, "Flotte et chantier", "Choisir, acheter et charger tes vaisseaux.", ouvrir.bind(Page.FLOTTE), 200, true)
	if f.mobile:
		_bouton(v, "Étal du marchand", "Pièces de marque d'occasion.", ouvrir.bind(Page.MARCHAND), 200, true)
	else:
		_bouton(v, "Contrats", "Du travail, et de quoi se faire connaître ici.", ouvrir.bind(Page.CONTRATS), 200, true)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	v.add_child(h)
	_bouton(h, "Marché", "Vendre ta récolte.", ouvrir.bind(Page.MARCHE), 200 if f.mobile else 98, true)
	if not f.mobile:
		_bouton(h, "Boutique", "Méchas, speeders et agrandissements.", ouvrir.bind(Page.BOUTIQUE), 98, true)
	var r := Profil.prix_reparation()
	var b1 := _bouton(v, "Vaisseaux intacts" if r == 0 else "Réparer coque et organes : %d cr" % r, "Remet à neuf tous tes vaisseaux.", _reparer, 200)
	b1.disabled = r == 0
	var q := Profil.prix_plein()
	var b2 := _bouton(v, "Réservoirs et munitions pleins" if q == 0 else "Carburant et munitions : %d cr" % q, "L'habitat offre la moitié du plein à chaque escale.", _plein, 200)
	b2.disabled = q == 0
	var esp := Control.new()
	esp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(esp)
	var pb := Profil.plan.problemes(Profil.pixels_max(), Profil.stock_pour_actif())
	if not pb.is_empty():
		var l := _label("\n".join(pb.slice(0, 3)), Jeu.ENNEMI)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 200
		v.add_child(l)
	var go := _bouton(v, "Décoller", "Quitter les quais.", decoller, 200, true)
	go.add_theme_color_override("font_color", Jeu.VERT)
	go.disabled = not pb.is_empty()
	_bouton(v, "Menu principal", "La partie est sauvegardée.", func() -> void:
		Profil.sauver()
		Jeu.retour_menu(), 200)
	_fiche_vaisseau()

static func _milliers(n: int) -> String:
	return "%d %03d" % [n / 1000, n % 1000] if n >= 1000 else str(n)

func _paragraphe(v: Control, texte: String, c: Color, large: float) -> Label:
	var l := _label(texte, c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = large
	v.add_child(l)
	return l

func _parole(v: Control, large: float) -> void:
	var f := comptoir()
	if not f.paroles.is_empty():
		_paragraphe(v, "%s : « %s »" % [f.contact, f.paroles[Profil.escales % f.paroles.size()]], Jeu.TEXTE_DOUX, large)

# ------------------------------------------------------------------ factions
class Embleme extends Control:
	var id := ""
	func _init(f: String) -> void:
		id = f
		custom_minimum_size = Vector2(29, 28)
	func _draw() -> void:
		Factions.embleme(self, id, Vector2(1, 0), Color.TRANSPARENT, 3.0)

## Les deux factions côte à côte.
func _factions() -> void:
	if is_instance_valid(_fenetre):
		_fenetre.queue_free()
	var ici := Factions.du_comptoir(Profil.comptoir)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	for id: String in Factions.fiches():
		var f := Factions.fiche(id)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 3)
		v.custom_minimum_size.x = 232
		h.add_child(v)
		var t := HBoxContainer.new()
		t.add_theme_constant_override("separation", 7)
		v.add_child(t)
		t.add_child(Embleme.new(id))
		var n := VBoxContainer.new()
		n.add_theme_constant_override("separation", 0)
		t.add_child(n)
		n.add_child(_label(f.nom, f.couleur, true))
		n.add_child(_label("« %s »" % f.devise, Jeu.TEXTE_DOUX))
		_paragraphe(v, f.description, Jeu.TEXTE, 230)
		_paragraphe(v, "Habitats : %s" % ", ".join(f.habitats.map(func(x: String) -> String: return Profil.comptoirs()[x].nom)), Jeu.TEXTE_DOUX, 230)
		_paragraphe(v, "Mondes : %s" % ", ".join(f.planetes.map(func(x: String) -> String: return load("res://donnees/planetes/%s.tres" % x).nom)), Jeu.TEXTE_DOUX, 230)
		var b := ProgressBar.new()
		b.custom_minimum_size = Vector2(230, 7)
		b.show_percentage = false
		b.min_value = -100
		b.max_value = 100
		b.value = Factions.points(id)
		b.add_theme_stylebox_override("background", Jeu.boite(Color("05060f"), Color("05060f"), 0))
		b.add_theme_stylebox_override("fill", Jeu.boite(f.couleur, f.couleur, 0))
		v.add_child(b)
		v.add_child(_label("Tu en fais partie   %+d" % Factions.points(id) if Profil.engagement == id else "Tu es %s   %+d%s" % [Factions.relation(id), Factions.points(id), "   ses patrouilles t'attaquent" if Factions.hostile(id) else ""], f.couleur if not Factions.hostile(id) else Jeu.ENNEMI))
		if Profil.engagement == id:
			_bouton(v, "Quitter %s" % Factions.le(id), "", func() -> void:
				Factions.quitter()
				_factions_change(), 230)
		elif id == ici:
			var refus := Factions.refus_engagement(id)
			var e := _bouton(v, "S'engager" if refus == "" else refus, "", func() -> void:
				Factions.s_engager(id)
				Sons.jouer("victoire", 0.8)
				_factions_change(), 230)
			e.disabled = refus != ""
		else:
			v.add_child(_label("On s'engage dans un de ses habitats", Jeu.TEXTE_DOUX))
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 8)
	c.add_child(h)
	_paragraphe(c, "S'engager : ses patrouilles t'aident, ses habitats paient 10 % de plus, et l'autre faction t'attaque.", Jeu.TEXTE_DOUX, 470)
	_fenetre = Interface.fenetre(_racine, "Les factions", Color.WHITE, [["Fermer", func() -> void: _fenetre.queue_free()]], c)

func _factions_change() -> void:
	ouvrir(page)
	_factions()

# ------------------------------------------------------------------ contrats
func _contrats() -> void:
	var id := Profil.comptoir
	var v := _entete(506, "Contrats")
	_parole(v, 480)
	var points := int(Profil.reputation.get(id, 0))
	var r := Contrats.rang(id)
	var suite := "" if r + 1 >= Contrats.RANGS.size() else ", encore %d pour devenir : %s" % [Contrats.RANGS[r + 1][0] - points, Contrats.RANGS[r + 1][1].to_lower()]
	v.add_child(_label("Réputation à %s : %s%s" % [comptoir().nom, Contrats.nom_rang(id).to_lower(), suite], Jeu.JOUEUR))
	var h := HBoxContainer.new()
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.add_theme_constant_override("separation", 10)
	v.add_child(h)
	var cols := []
	for t in ["Propositions", "En cours (%d/%d)" % [Profil.contrats.size(), Contrats.ACTIFS_MAX]]:
		var d := ScrollContainer.new()
		d.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		d.custom_minimum_size.x = 238
		h.add_child(d)
		var c := VBoxContainer.new()
		c.add_theme_constant_override("separation", 2)
		d.add_child(c)
		c.add_child(_label(t, Jeu.ACCENT))
		cols.append(c)
	var fache := Factions.du_comptoir(id) != "" and Factions.points(Factions.du_comptoir(id)) <= Factions.HOSTILE
	var offres := Contrats.offres(id) if not fache else ([] as Array[Dictionary])
	for c in offres:
		_fiche_contrat(cols[0], c, c.texte)
		var refus := Contrats.refus(c)
		var b := _bouton(cols[0], "Accepter" if refus == "" else refus, "", func() -> void:
			if Contrats.accepter(c):
				_achat_fait(), 228)
		b.disabled = refus != ""
	if offres.is_empty():
		_paragraphe(cols[0], "Rien de plus pour l'instant. Reviens dans quelques escales." if not fache else "%s ne te confie plus rien. Fais-toi pardonner : défends ses vaisseaux." % Factions.fiche(Factions.du_comptoir(id)).nom, Jeu.TEXTE_DOUX, 226)
	for c in Profil.contrats:
		_fiche_contrat(cols[1], c, "Pour %s.  Avancement : %d/%d" % [Profil.comptoirs()[c.habitat].nom, c.fait, c.n])
		var l := HBoxContainer.new()
		l.add_theme_constant_override("separation", 3)
		cols[1].add_child(l)
		var q := Contrats.livrable(c, id)
		if q > 0:
			_bouton(l, "Livrer %d" % q, "", func() -> void:
				_message("Contrat", Contrats.livrer(c), "Bien")
				_achat_fait(), 112).add_theme_color_override("font_color", Jeu.VERT)
		_bouton(l, "Abandonner", "Un point de réputation en moins.", func() -> void:
			Contrats.abandonner(c)
			_achat_fait(), 112)
	if Profil.contrats.is_empty():
		_paragraphe(cols[1], "Aucun contrat. Le suivi s'affiche à l'écran, dans l'espace comme au sol.", Jeu.TEXTE_DOUX, 226)

func _fiche_contrat(v: Control, c: Dictionary, texte: String) -> void:
	v.add_child(HSeparator.new())
	_paragraphe(v, c.titre, Jeu.TEXTE, 226)
	_paragraphe(v, texte, Jeu.TEXTE_DOUX, 226)
	v.add_child(_label("%d cr   réputation +%d" % [c.prime, Contrats.fiche(c).reputation], Jeu.VERT))

# ------------------------------------------------------------------ marchand itinérant
const ARTICLES := 7

func _marchand() -> void:
	var v := _entete(352, "Étal du marchand")
	_parole(v, 330)
	var d := ScrollContainer.new()
	d.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(d)
	var l := VBoxContainer.new()
	l.add_theme_constant_override("separation", 2)
	d.add_child(l)
	var periode := Profil.escales / 3
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("marchand %d %d" % [Profil.graine, periode])
	l.add_child(_label("Pièces de marque à -%d %%" % roundi((1.0 - Profil.REMISE_MARCHAND) * 100), Jeu.JOUEUR))
	for k in ARTICLES:
		var id := Poste.piece_au_hasard(500 if k < 4 else 1700, rng)
		var cle := "%d:%d" % [periode, k]
		if Profil.marchand_pris.has(cle):
			continue
		var f := Plan.module(id)
		_article(l, Editeur.dessiner_module(id), f.nom, f.description, roundi(f.prix * Profil.REMISE_MARCHAND), 0, func() -> bool:
			if not Profil.payer(roundi(f.prix * Profil.REMISE_MARCHAND)):
				return false
			Profil.marchand_pris[cle] = true
			Profil.stock[id] = int(Profil.stock.get(id, 0)) + 1
			Profil.remises[id] = int(Profil.remises.get(id, 0)) + 1
			_apres_achat.call_deferred(id)
			return true)
	var arme := Armurerie.armes_sol().filter(func(a: String) -> bool: return not Profil.possede_arme(a))
	if not arme.is_empty():
		var a: String = arme[rng.randi() % arme.size()]
		var p := roundi(Armurerie.fiche(a).prix * Profil.REMISE_MARCHAND)
		l.add_child(_label("Arme pour speeders et méchas", Jeu.JOUEUR))
		_article(l, LecteurVox.charger(Armurerie.fiche(a).modele).icone, Armurerie.fiche(a).nom, Armurerie.fiche(a).description, p, 0, func() -> bool:
			if not Profil.payer(p):
				return false
			Profil.gagner_arme(a)
			return true)

func _fiche_vaisseau() -> void:
	var p := PanelContainer.new()
	_contenu.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 8)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var v := VBoxContainer.new()
	p.add_child(v)
	var plan: Plan = Profil.flotte[_a_montrer()].plan
	v.add_child(_label(plan.nom, Jeu.JOUEUR, true))
	_bouton(v, "Voir les chiffres" if _rayons_x else "Voir l'armature", "Ce que le vaisseau a dans le ventre, et ce qui est cassé.", func() -> void:
		_rayons_x = not _rayons_x
		refaire_maquette()
		ouvrir(Page.ACCUEIL), 110)
	if not _rayons_x:
		v.add_child(_label(Editeur.resume(plan.bilan()), Jeu.TEXTE))
		return
	var a := _armature_montree()
	var vus := {}
	for o in a.organes: # un type d'organe par ligne, avec le pire état
		if not vus.has(o.id):
			vus[o.id] = [o, 0, 0]
		vus[o.id][1] += 1
		vus[o.id][2] = maxi(vus[o.id][2], o.etat())
	var ids := vus.keys()
	ids.sort()
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("v_separation", 0)
	g.add_theme_constant_override("h_separation", 8)
	v.add_child(g)
	for id: String in ids:
		var f: DonneesOrgane = vus[id][0].fiche
		var n := _label(f.nom + (" x%d" % vus[id][1] if vus[id][1] > 1 else ""), f.couleur.lightened(0.15))
		n.mouse_filter = Control.MOUSE_FILTER_STOP
		n.tooltip_text = "S'il casse : " + f.panne
		g.add_child(n)
		var e: int = vus[id][2]
		g.add_child(_label(Armature.NOMS_ETATS[e], Jeu.TEXTE_DOUX if e == 0 else Armature.COULEURS[e]))

func _reparer() -> void:
	if Profil.payer(Profil.prix_reparation()):
		Profil.reparer()
		_achat_fait()
	else: # pas assez d'argent : on répare ce qu'on peut
		var part := float(Profil.credits) / maxf(Profil.prix_reparation(), 1.0)
		if Profil.credits <= 0:
			Sons.jouer("refus")
			return
		Profil.reparer(part)
		Profil.payer(Profil.credits)
		_achat_fait()

func _plein() -> void:
	var b := Profil.plan.bilan()
	if Profil.payer(Profil.prix_plein()):
		Profil.oxygene = b.oxygene
		Profil.carburant = b.carburant
		Profil.recharger_munitions()
		_achat_fait()
	else:
		Sons.jouer("refus")

func _achat_fait() -> void:
	Sons.jouer("achat")
	Profil.sauver()
	ouvrir(page)

# ------------------------------------------------------------------ marché
func _entete(large: float, titre: String) -> VBoxContainer:
	var v := _colonne(large)
	var h := HBoxContainer.new()
	v.add_child(h)
	var t := _label(titre, Jeu.ACCENT, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	_bouton(h, "Retour", "", ouvrir.bind(Page.ACCUEIL), 60)
	_credits = _label("", Jeu.TEXTE)
	v.add_child(_credits)
	return v

func _deja_vue(id: String) -> bool:
	if id.unicode_at(0) < 58: # les matières brutes commencent par un chiffre
		return true
	return Profil.colonies.values().any(func(c: Colonie) -> bool: return c.contient(id) > 0 or c.batiments.any(func(b: Dictionary) -> bool: return b.recette != "" and Colonie.recettes().has(b.recette) and Colonie.recettes()[b.recette].sortie == id))

func _marche() -> void:
	var v := _entete(352, "Marché")
	var g := GridContainer.new()
	g.columns = 6
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 3)
	var d := ScrollContainer.new()
	d.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(d)
	d.add_child(g)
	for t in ["Matière", "À bord", "Ici", "Ailleurs, au mieux", "", ""]:
		g.add_child(_label(t, Jeu.TEXTE_DOUX))
	for id: String in Profil.ressources():
		var f := Profil.ressource(id)
		var n := int(Profil.cale.get(id, 0))
		if n == 0 and f.frequence <= 0.0 and not _deja_vue(id): # on ne montre que ce qu'on sait produire
			continue
		var ici := Profil.prix_matiere(id)
		var mieux := ""
		var haut := 0
		for c: String in Profil.comptoirs():
			if c != Profil.comptoir and Profil.primes.has("vu:" + c) and Profil.prix_matiere(id, c) > haut:
				haut = Profil.prix_matiere(id, c)
				mieux = "%d  %s" % [haut, Profil.comptoirs()[c].nom]
		g.add_child(_label(f.nom, f.couleur if f.couleur.get_luminance() > 0.12 else f.couleur.lightened(0.4)))
		g.add_child(_label(str(n) if n > 0 else "-", Jeu.TEXTE if n > 0 else Color("5c6b83")))
		g.add_child(_label("%d cr" % ici, Jeu.VERT if ici >= haut and haut > 0 or ici >= f.prix * 1.25 else Jeu.TEXTE))
		g.add_child(_label(mieux if mieux != "" else "?", Jeu.TEXTE_DOUX))
		for k in [[10, "10"], [n, "Tout"]]:
			var b := _bouton(g, k[1], "", _vendre.bind(id, k[0]), 34)
			b.disabled = n == 0
	var total := 0
	for id in Profil.cale:
		total += Profil.prix_matiere(id) * int(Profil.cale[id])
	var tout := _bouton(v, "Tout vendre : %d cr" % total if total > 0 else "Soute vide", "", _tout_vendre, 330, true)
	tout.disabled = total == 0

func _vendre(id: String, n: int) -> void:
	Profil.vendre(id, n)
	_achat_fait()

func _tout_vendre() -> void:
	for id in Profil.cale.keys():
		Profil.vendre(id, int(Profil.cale[id]))
	_achat_fait()

# ------------------------------------------------------------------ boutique
var _defile := 0

func _boutique() -> void:
	var v := _entete(352, "Boutique")
	var d := ScrollContainer.new()
	d.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(d)
	var l := VBoxContainer.new()
	l.add_theme_constant_override("separation", 2)
	d.add_child(l)
	if Profil.chantier + 1 < Profil.CHANTIERS.size():
		var c: Array = Profil.CHANTIERS[Profil.chantier + 1]
		l.add_child(_label("Chantier naval", Jeu.JOUEUR))
		_article(l, null, "Chantier niveau %d" % (Profil.chantier + 2), "Des coques jusqu'à %d %% de la taille de base, pour tous tes vaisseaux." % int(c[0] * 100.0) if c[0] < 5.0 else "Toute la grille de dessin, pour tous tes vaisseaux.", c[1], -1, Profil.agrandir_chantier)
	l.add_child(_label("Pièces de vaisseau", Jeu.JOUEUR))
	l.add_child(_label("Moteurs, ailes, soutes, armes : tout s'achète dans l'atelier, sept marques au choix. Le garage les monte pour toi.", Jeu.TEXTE_DOUX))
	if comptoir().hangar:
		_bouton(l, "Ouvrir l'atelier", "", ouvrir.bind(Page.ATELIER), 200)
	else:
		l.add_child(_label("Pas d'atelier ici : va à Port Brumaire ou à l'Arche Vendémiaire.", Jeu.ACCENT))
	l.add_child(_label("Machines à débarquer sur une planète", Jeu.JOUEUR))
	l.add_child(_label("Un speeder tient sur une rampe, un mécha dans une baie.", Jeu.TEXTE_DOUX))
	for f: Resource in Jeu.charger_fiches(Jeu.DOSSIER_MACHINES):
		if f.genre != DonneesMachine.Genre.ROUES:
			var id := Profil.id_mecha(f)
			_article(l, LecteurVox.charger(f.modele).icone, f.nom, f.description, f.cout * Profil.PRIX_MECHA, int(Profil.mechas.get(id, 0)), Profil.acheter_mecha.bind(id))
	l.add_child(_label("Astroports", Jeu.JOUEUR))
	l.add_child(_label("Un très grand vaisseau ne peut se poser que là.", Jeu.TEXTE_DOUX))
	for p: Resource in Jeu.planetes():
		if not Profil.astroports.has(Profil.planete_id(p)):
			_article(l, null, "Astroport de %s" % p.nom, p.description, Profil.PRIX_ASTROPORT, 0, Profil.acheter_astroport.bind(Profil.planete_id(p)))
	d.set_deferred("scroll_vertical", _defile)
	d.get_v_scroll_bar().value_changed.connect(func(x: float) -> void: _defile = int(x))

func _article(l: Control, image: Texture2D, nom: String, texte: String, prix: int, possede: int, action: Callable) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	l.add_child(h)
	var t := TextureRect.new()
	t.custom_minimum_size = Vector2(24, 24)
	t.texture = image
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(t)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(_label(nom + ("   (possédé : %d)" % possede if possede > 0 else ""), Jeu.TEXTE))
	var d := _label(texte, Jeu.TEXTE_DOUX)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size.x = 218
	v.add_child(d)
	var b := _bouton(h, "%d cr" % prix, "Acheter", func() -> void:
		if action.call():
			_achat_fait()
		else:
			Sons.jouer("refus"), 56)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = Profil.credits < prix

# ------------------------------------------------------------------ garage
static var _icones := {}

static func _icone_module(id: String) -> ImageTexture:
	if not _icones.has(id):
		_icones[id] = Editeur.dessiner_module(id)
	return _icones[id]

var _au_garage := 0      ## numéro du vaisseau sur lequel on travaille
var _defile_garage := 0
var _dernier_achat := "" ## il passe en tête de liste

## Ce que donne une pièce sur ce vaisseau, en une ligne.
func _compatible(e: Dictionary, plan: Plan) -> String:
	if e.refus != "":
		return "Ne fonctionne pas sur %s : %s" % [plan.nom, e.refus]
	if e.retire >= 0:
		return "Va sur %s, à la place de : %s" % [plan.nom, Plan.module(plan.modules[e.retire].id).nom]
	return "Va sur %s" % plan.nom

## Une pièce vient d'être achetée : on la monte tout de suite, ou elle attend en stockage.
func _apres_achat(id: String) -> void:
	var plan: Plan = Profil.plan
	var e := Garage.essayer(plan, id)
	var nom := Plan.module(id).nom
	if e.refus != "":
		_dernier_achat = id
		_rayon = _rayon_de(id)
		_message(nom, "%s.\nElle reste en stockage." % _compatible(e, plan), "Compris")
		return
	if is_instance_valid(_fenetre):
		_fenetre.queue_free()
	_dernier_achat = id
	_rayon = _rayon_de(id)
	var texte := "Installer sur %s ?" % plan.nom
	if e.retire >= 0:
		texte = "Plus de place libre sur %s.\nElle prendrait celle de : %s." % [plan.nom, Plan.module(plan.modules[e.retire].id).nom]
	_fenetre = Interface.fenetre(_racine, nom, Jeu.JOUEUR, [["Installer", func() -> void:
		_fenetre.queue_free()
		_installer(Profil.actif, id)], ["Garder en stockage", func() -> void: _fenetre.queue_free()]], _label(texte, Jeu.TEXTE))

func _installer(i: int, id: String) -> void:
	if not Garage.monter(Profil.flotte[i].plan, id):
		Sons.jouer("refus")
		return
	_apres_montage(i)

func _demonter(i: int, id: String) -> void:
	var r := Garage.demonter(Profil.flotte[i].plan, id)
	if r != "":
		_message(Plan.module(id).nom, "Impossible de la retirer : %s" % (r.left(1).to_lower() + r.substr(1)), "Compris")
		Sons.jouer("refus")
		return
	_apres_montage(i)

func _apres_montage(i: int) -> void:
	refaire_maquette()
	_ajuster_reserves()
	_achat_fait()

func _garage() -> void:
	_au_garage = clampi(_au_garage, 0, Profil.flotte.size() - 1)
	var plan: Plan = Profil.flotte[_au_garage].plan
	var v := _entete(352, "Garage")
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	v.add_child(h)
	var suivant := func(pas: int) -> void:
		_au_garage = posmod(_au_garage + pas, Profil.flotte.size())
		_defile_garage = 0
		ouvrir(Page.GARAGE)
	if Profil.flotte.size() > 1:
		_bouton(h, "<", "Vaisseau précédent", suivant.bind(-1), 20)
	var n := _label(plan.nom, Jeu.JOUEUR, true)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(n)
	if Profil.flotte.size() > 1:
		_bouton(h, ">", "Vaisseau suivant", suivant.bind(1), 20)
	var d := ScrollContainer.new()
	d.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(d)
	var l := VBoxContainer.new()
	l.add_theme_constant_override("separation", 3)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d.add_child(l)
	var rang := HBoxContainer.new()
	rang.add_theme_constant_override("separation", 3)
	l.add_child(rang)
	for k in RAYONS.size():
		var b := _bouton(rang, RAYONS[k][0], "", func() -> void:
			_rayon = k
			_defile_garage = 0
			ouvrir(Page.GARAGE), 100)
		b.add_theme_color_override("font_color", Jeu.ACCENT if k == _rayon else Jeu.TEXTE_DOUX)
	l.add_child(_label("En stockage", Jeu.ACCENT))
	_a_evaluer.clear()
	var ranges := Profil.stock.keys().filter(func(id: String) -> bool: return _du_rayon(id) and Garage.en_stock(id) > 0)
	var classement := {}
	for id: String in ranges:
		classement[id] = ("0" if id == _dernier_achat else ("2" if Garage.trop_grosse(plan, id) else "1")) + id
	ranges.sort_custom(func(a: String, b: String) -> bool: return classement[a] < classement[b])
	for id: String in ranges:
		var li := _ligne_garage(l, id, Garage.en_stock(id), "...", Jeu.TEXTE_DOUX, "Installer", _installer.bind(_au_garage, id), false)
		if Garage.connu(plan, id):
			_evaluer(li, plan, id)
		else:
			_a_evaluer.append([li, plan, id])
	if ranges.is_empty():
		l.add_child(_label("Rien. Achète des pièces à l'armurerie ou chez le marchand.", Jeu.TEXTE_DOUX))
	l.add_child(_label("Monté sur %s" % plan.nom, Jeu.ACCENT))
	var montes := {}
	for m in plan.modules:
		montes[m.id] = int(montes.get(m.id, 0)) + 1
	var ids := montes.keys()
	ids.sort_custom(func(a: String, b: String) -> bool:
		var ca := Plan.module(a).genre == DonneesModule.Genre.CANON
		return ca if ca != (Plan.module(b).genre == DonneesModule.Genre.CANON) else a < b)
	for id: String in ids:
		if _du_rayon(id) and not Plan.module(id).porteuse: # le fuselage et les ailes se changent à l'atelier
			_ligne_garage(l, id, montes[id], Plan.module(id).description, Jeu.TEXTE_DOUX, "Retirer", _demonter.bind(_au_garage, id), true)
	d.set_deferred("scroll_vertical", _defile_garage)
	d.get_v_scroll_bar().value_changed.connect(func(x: float) -> void: _defile_garage = int(x))

## Rayons du garage : nom, genres de pièces.
const RAYONS := [["Armes", [DonneesModule.Genre.CANON, DonneesModule.Genre.BOMBES, DonneesModule.Genre.LEURRES, DonneesModule.Genre.PAILLETTES, DonneesModule.Genre.DRONES, DonneesModule.Genre.REPULSEUR]],
	["Moteurs", [DonneesModule.Genre.MOTEUR, DonneesModule.Genre.CHAMBRE, DonneesModule.Genre.TUYERE, DonneesModule.Genre.POMPE, DonneesModule.Genre.RADIATEUR, DonneesModule.Genre.RESERVOIR, DonneesModule.Genre.FREIN]], ["Équipement", []]]
var _rayon := 0
var _a_evaluer: Array = []  ## lignes qui attendent leur calcul : [ligne, plan, pièce]

func _rayon_de(id: String) -> int:
	var g := Plan.module(id).genre
	return 0 if g in RAYONS[0][1] else (1 if g in RAYONS[1][1] else 2)

func _du_rayon(id: String) -> bool:
	return _rayon_de(id) == _rayon

## Une ligne par image : sur un géant, tout calculer d'un coup figeait l'écran.
func _avancer_garage() -> void:
	var t := Time.get_ticks_usec()
	while not _a_evaluer.is_empty() and Time.get_ticks_usec() - t < 5000:
		var x: Array = _a_evaluer.pop_front()
		if is_instance_valid(x[0]):
			_evaluer(x[0], x[1], x[2])

func _evaluer(li: HBoxContainer, plan: Plan, id: String) -> void:
	var e := Garage.essayer(plan, id)
	var t: Label = li.get_child(1).get_child(1)
	var b: Button = li.get_child(2)
	t.text = _compatible(e, plan) + ("" if e.refus == "" else ". Reste en stockage")
	t.add_theme_color_override("font_color", Jeu.VERT if e.refus == "" else Jeu.ENNEMI)
	b.text = "Stockage" if e.refus != "" else ("Installer" if e.retire < 0 else "Remplacer")
	b.disabled = e.refus != ""

func _ligne_garage(l: Control, id: String, n: int, texte: String, c: Color, bouton: String, action: Callable, actif: bool) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	l.add_child(h)
	var t := TextureRect.new()
	t.custom_minimum_size = Vector2(24, 24)
	t.texture = _icone_module(id)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(t)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(_label(Plan.module(id).nom + ("   x%d" % n if n > 1 else ""), Jeu.TEXTE))
	_paragraphe(v, texte, c, 214)
	var b := _bouton(h, bouton, "", action, 62)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = not actif
	return h

# ------------------------------------------------------------------ armurerie
var _arme_vue := "sol_impulsion"
var _module_vu := ""     ## module de canon choisi, vide pour une arme au sol
var _defile_armes := 0

func _armurerie() -> void:
	var v := _entete(506, "Armurerie")
	var h := HBoxContainer.new()
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	var d := ScrollContainer.new()
	d.custom_minimum_size.x = 166
	d.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	h.add_child(d)
	var l := VBoxContainer.new()
	l.add_theme_constant_override("separation", 1)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d.add_child(l)
	var grosses := Armurerie.armes_vaisseau().filter(func(a: Array) -> bool: return Garage.trop_grosse(Profil.plan, a[0]))
	l.add_child(_label("Pour %s" % Profil.plan.nom, Jeu.JOUEUR))
	for a in Armurerie.armes_vaisseau().filter(func(x: Array) -> bool: return not x in grosses) + [null] + grosses:
		if a == null:
			if not grosses.is_empty():
				l.add_child(_label("Trop grosses pour lui", Jeu.ENNEMI))
			continue
		var n := Profil.possedes(a[0])
		_choix_arme(l, a[1], a[0], Plan.module(a[0]).nom, "x%d" % n if n > 0 else "%d cr" % Plan.module(a[0]).prix, n > 0)
	l.add_child(_label("Machines au sol", Jeu.JOUEUR))
	for id in Armurerie.armes_sol():
		var a := Profil.possede_arme(id)
		_choix_arme(l, id, "", Armurerie.fiche(id).nom, "à toi" if a else "%d cr" % Armurerie.fiche(id).prix, a)
	d.set_deferred("scroll_vertical", _defile_armes)
	d.get_v_scroll_bar().value_changed.connect(func(x: float) -> void: _defile_armes = int(x))
	var droite := VBoxContainer.new()
	droite.add_theme_constant_override("separation", 3)
	droite.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(droite)
	_fiche_arme(droite)
	_equipements(v)

func _choix_arme(l: Control, id: String, mod: String, nom: String, etat: String, possede: bool) -> void:
	var b := Button.new()
	b.text = nom
	b.icon = LecteurVox.charger(Armurerie.fiche(id).modele).icone
	b.add_theme_constant_override("icon_max_width", 20)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(154, 16)
	b.add_theme_color_override("font_color", Jeu.ACCENT if _arme_vue == id else (Jeu.TEXTE if possede else Color("8393a8")))
	b.pressed.connect(func() -> void:
		_arme_vue = id
		_module_vu = mod
		Sons.jouer("clic", 0.6)
		ouvrir(Page.ARMURERIE))
	l.add_child(b)
	var t := _label(etat, Jeu.VERT if possede else Jeu.ACCENT)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	b.add_child(t)
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	t.offset_right = -4

func _fiche_arme(v: VBoxContainer) -> void:
	var id := _arme_vue
	var a := Armurerie.reglee(id)
	var base := Armurerie.fiche(id)
	var possede := Profil.possedes(_module_vu) > 0 if _module_vu != "" else Profil.possede_arme(id)
	var prix := Plan.module(_module_vu).prix if _module_vu != "" else base.prix
	v.add_child(_label(Plan.module(_module_vu).nom if _module_vu != "" else base.nom, a.couleur, true))
	var t := _label(Plan.module(_module_vu).description if _module_vu != "" else base.description, Jeu.TEXTE_DOUX)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size = Vector2(300, 18)
	v.add_child(t)
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 1)
	v.add_child(g)
	var p := Armurerie.puissance(a)
	var lignes := [["Dégâts par seconde", "%d" % roundi(p), p / 60.0], ["Portée", "%d" % int(a.portee), a.portee / 750.0], ["Contre la coque", "x%.1f" % a.contre_coque, a.contre_coque / 2.0], ["Contre le bouclier", "x%.1f" % a.contre_bouclier, a.contre_bouclier / 2.5]]
	if a.obus != DonneesArme.Obus.AUCUN:
		lignes.insert(1, ["Pénétration", "%d mm" % roundi(a.penetration), a.penetration / 330.0])
	if a.type == DonneesArme.Type.PROJECTILE and not a.largage:
		lignes.insert(2, ["Vitesse de l'obus" if a.obus != DonneesArme.Obus.AUCUN else "Vitesse du tir", "%d m/s" % roundi(a.vitesse_projectile), a.vitesse_projectile / 1300.0])
	for l in lignes:
		if _module_vu == "" and l[0] == "Contre le bouclier": # rien n'a de bouclier au sol
			continue
		g.add_child(_label(l[0], Jeu.TEXTE_DOUX))
		g.add_child(_label(l[1], Jeu.TEXTE))
		var b := ProgressBar.new()
		b.custom_minimum_size = Vector2(120, 6)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.show_percentage = false
		b.max_value = 1.0
		b.step = 0.01
		b.value = clampf(l[2], 0.02, 1.0)
		b.add_theme_stylebox_override("background", Jeu.boite(Color("05060f"), Color("05060f"), 0))
		b.add_theme_stylebox_override("fill", Jeu.boite(a.couleur, a.couleur, 0))
		g.add_child(b)
	var effets := []
	if a.plombs > 1: effets.append("%d plombs" % a.plombs)
	if a.type == DonneesArme.Type.FAISCEAU: effets.append("Charge %.1f s   Rayon %.1f s : %d dégâts" % [a.charge, a.duree, roundi(a.degats * a.duree)])
	if a.coupure > 0.0: effets.append(("Coupe les armes à énergie %d s" if a.coupe == DonneesArme.Coupe.IONIQUE else "Bloque canons et missiles %d s") % roundi(a.coupure))
	if a.zone > 0.0: effets.append("Explosion %d" % int(a.zone))
	if a.perce > 0: effets.append(("%d rebonds" if a.type == DonneesArme.Type.ARC else "Traverse %d") % a.perce)
	if a.brulure > 0.0: effets.append("Feu %d/s" % int(a.brulure))
	if a.ionisation > 0.0: effets.append("Ralentit %.1f s" % a.ionisation)
	if a.type == DonneesArme.Type.MISSILE: effets.append(["Guidé", "Suit la chaleur", "Suit l'image", "Radar", "Radar du vaisseau", "Suit le viseur"][a.guidage])
	if a.verrouillage > 0.0: effets.append("Verrouille en %.1f s" % a.verrouillage)
	if a.antimissile: effets.append("Abat les missiles")
	effets.append("Énergie, sans munitions" if a.chargeur <= 0 else "%d munitions" % a.chargeur)
	_paragraphe(v, "   ".join(effets), a.couleur, 300)
	if _module_vu != "":
		var e := Garage.essayer(Profil.plan, _module_vu)
		v.add_child(_label(_compatible(e, Profil.plan), Jeu.VERT if e.refus == "" else Jeu.ENNEMI))
	else:
		v.add_child(_label("Pour les speeders et les méchas, pas pour un vaisseau", Jeu.ACCENT))
	var achat := _bouton(v, ("Acheter : %d cr" if not possede else "En acheter un autre : %d cr") % prix if not possede or _module_vu != "" else "Tu as cette arme", "", func() -> void:
		if Profil.acheter_module(_module_vu) if _module_vu != "" else Profil.acheter_arme(id):
			_achat_fait()
			if _module_vu != "":
				_apres_achat(_module_vu)
			else:
				_message(base.nom, "Arme de speeder et de mécha : elle ne fonctionne pas sur un vaisseau.\nChoisis la machine qui la porte en bas de cette page.", "Compris")
		else:
			Sons.jouer("refus"), 300)
	achat.disabled = Profil.credits < prix or possede and _module_vu == ""
	v.add_child(_label("Munition", Jeu.JOUEUR))
	var f := GridContainer.new()
	f.columns = 3
	f.add_theme_constant_override("h_separation", 3)
	f.add_theme_constant_override("v_separation", 2)
	v.add_child(f)
	for m: String in Armurerie.munitions():
		var mu: DonneesMunition = Armurerie.munitions()[m]
		var a_moi: bool = mu.prix == 0 or Profil.munitions.has(m)
		var b := _bouton(f, mu.nom if a_moi else "%s  %d cr" % [mu.nom, mu.prix], mu.description + ("" if a_moi else "\nÀ payer une fois, pour toutes tes armes."), func() -> void:
			if Armurerie.charger_munition(id, m):
				_achat_fait()
			else:
				Sons.jouer("refus"), 100)
		b.disabled = not possede or not a_moi and Profil.credits < mu.prix
		if Armurerie.reglage(id).munition == m:
			b.add_theme_color_override("font_color", Jeu.VERT)
	v.add_child(_label(Armurerie.munitions()[Armurerie.reglage(id).munition].description, Jeu.TEXTE_DOUX))
	v.add_child(_label("Améliorations", Jeu.JOUEUR))
	var e := HBoxContainer.new()
	e.add_theme_constant_override("separation", 3)
	v.add_child(e)
	for piste: String in Armurerie.PISTES:
		var n := int(Armurerie.reglage(id)[piste])
		var plein := n >= Armurerie.NIVEAU_MAX
		var cout := Armurerie.prix_amelioration(id, piste)
		var b := _bouton(e, "%s %d/%d\n%s" % [Armurerie.PISTES[piste][0], n, Armurerie.NIVEAU_MAX, "Au maximum" if plein else "%d cr" % cout], "+%d %% par niveau" % int(Armurerie.PISTES[piste][1] * 100.0), func() -> void:
			if Armurerie.ameliorer(id, piste):
				_achat_fait()
			else:
				Sons.jouer("refus"), 100)
		b.custom_minimum_size.y = 28
		b.disabled = not possede or plein or Profil.credits < cout

## Les armes de chaque machine, une par chiffre. Un clic passe à la suivante.
func _equipements(v: VBoxContainer) -> void:
	v.add_child(_label("Armement de tes machines : un chiffre par arme (clique pour changer)", Jeu.JOUEUR))
	var d := ScrollContainer.new()
	d.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var g := VBoxContainer.new()
	g.add_theme_constant_override("separation", 2)
	d.add_child(g)
	v.add_child(d)
	for m: String in Profil.mechas:
		if int(Profil.mechas[m]) <= 0:
			continue
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 3)
		g.add_child(h)
		var n := _label(Profil.fiche_mecha(m).nom, Jeu.TEXTE)
		n.custom_minimum_size.x = 68
		h.add_child(n)
		var l := Profil.armes_montees(m)
		for i in l.size():
			_bouton(h, "%d  %s" % [i + 1, Armurerie.fiche(l[i]).nom if l[i] != "" else "vide"], "Touche %s quand tu conduis" % Touches.nom("arme_%d" % (i + 1)), func() -> void:
				Profil.changer_arme(m, i)
				_achat_fait(), 132)
	d.custom_minimum_size.y = minf(g.get_child_count() * 18.0, 54.0)
	if g.get_child_count() == 0:
		v.add_child(_label("Tu n'as pas encore de speeder ni de mécha.", Jeu.TEXTE_DOUX))

# ------------------------------------------------------------------ flotte
func _flotte() -> void:
	var v := _entete(352, "Flotte")
	var d := ScrollContainer.new()
	d.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(d)
	var l := VBoxContainer.new()
	l.add_theme_constant_override("separation", 3)
	d.add_child(l)
	var pont := Profil.pont()
	var embarques := Profil.embarques()
	if pont > 0:
		var pris := 0
		for i in embarques:
			pris += Profil.flotte[i].plan.fiche_gabarit().encombrement
		l.add_child(_label("Ponts d'envol de %s : %d places sur %d" % [Profil.plan.nom, pris, pont], Jeu.VERT))
	var geant := int(Profil.flotte[Profil.actif].get("id", 0))
	for i in Profil.flotte.size(): # l'escadre d'un géant n'apparaît qu'avec lui, juste en dessous
		if Profil.est_de_l_escadre(i) and i != Profil.actif:
			continue
		_ligne_flotte(l, i, pont, i in embarques)
		if i == Profil.actif and pont > 0:
			for k in Profil.flotte.size():
				if int(Profil.flotte[k].get("mere", 0)) == geant:
					_ligne_flotte(l, k, pont, k in embarques)
	l.add_child(_label("Acheter un vaisseau, avec ses modules de départ", Jeu.JOUEUR))
	for id in Plan.tous_les_gabarits():
		var g := Profil.fiche_gabarit(id)
		_article(l, Plan.charger(g.plan).icone(), g.nom, g.description, g.prix, 0, _acheter_vaisseau.bind(id))

func _acheter_vaisseau(id: String) -> bool:
	if not Profil.acheter_vaisseau(id):
		return false
	_choisir(Profil.flotte.size() - 1)
	return true

func _ligne_flotte(l: Control, i: int, pont: int, embarque: bool) -> void:
	var f: Dictionary = Profil.flotte[i]
	var g: DonneesGabarit = f.plan.fiche_gabarit()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	l.add_child(h)
	var t := TextureRect.new()
	t.custom_minimum_size = Vector2(40, 26)
	t.texture = f.plan.icone()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(t)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(_label(f.plan.nom, Jeu.ACCENT if i == Profil.actif else Jeu.TEXTE))
	v.add_child(_label("%s   Coque %d %%" % [g.nom, int(f.coque * 100.0)], Jeu.TEXTE_DOUX))
	if Profil.est_de_l_escadre(i) and i != Profil.actif:
		v.add_child(_label("Escadre de bord", Jeu.JOUEUR))
	if i == Profil.actif:
		v.add_child(_label("Vaisseau de sortie", Jeu.VERT))
		return
	if pont > 0 and g.encombrement > 0:
		var a := _bouton(h, "À bord" if embarque else ("Plus de place" if f.a_bord else "À quai"), "Transporter ce vaisseau sur le pont d'envol.", func() -> void:
			f.a_bord = not f.a_bord
			_achat_fait(), 66)
		a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		a.add_theme_color_override("font_color", Jeu.VERT if embarque else Jeu.TEXTE_DOUX)
	var b := _bouton(h, "Prendre", "En faire ton vaisseau de sortie.", func() -> void:
		_choisir(i)
		_achat_fait(), 56)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER

func _choisir(i: int) -> void:
	Profil.actif = i
	Profil.amarre = -1 # c'est lui qui sortira d'ici
	Profil.au_large = []
	_ajuster_reserves()
	refaire_maquette()

# ------------------------------------------------------------------ départ
func decoller() -> void:
	if _parti or not Profil.plan.problemes(Profil.pixels_max(), Profil.stock_pour_actif()).is_empty():
		Sons.jouer("refus")
		return
	_parti = true
	Profil.primes["vu:" + Profil.comptoir] = true
	Profil.sauver()
	Sons.jouer("descente", 0.7)
	_matiere.set_shader_parameter("poussee", 1.2)
	if is_instance_valid(Jeu.orbite): # on retrouve l'espace comme on l'a laissé
		var a: Node = Jeu.orbite
		Jeu.echanger(self, a)
		a.repartir()
		queue_free()
	else:
		get_tree().change_scene_to_file("res://scenes/aventure.tscn")

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		if is_instance_valid(_fenetre):
			_fenetre.queue_free()
		elif page == Page.ATELIER:
			_contenu.termine.emit()
		elif page != Page.ACCUEIL:
			ouvrir(Page.ACCUEIL)
