## Écran titre.
class_name MenuPrincipal
extends Node3D

const AIDE := [
	["Clic gauche", "sélectionner (glisser : cadre)"],
	["Clic droit", "déplacer ou attaquer"],
	["Clic droit glissé", "choisir l'orientation"],
	["{haut} / {bas}", "monter / descendre"],
	["{atterrir}", "descendre sur la planète"],
	["Molette", "zoom (clic : tourner, incliner)"],
	["{avancer} {gauche} {reculer} {droite}, ou flèches", "déplacer la vue"],
	["{turbo}", "capacité spéciale, vers la souris"],
	["{vue}", "conduire le vaisseau à la souris"],
	["{pause}", "pause tactique"],
	["{tout} / {suivre} / {stop}", "tout / suivre / stop"],
	["Ctrl + {arme_1} à {arme_9}", "créer un groupe (sans Ctrl : rappeler)"],
	["{son} / {plein_ecran} / Échap", "son / plein écran / menu"],
]
const AIDE_SOL := [
	["Clic droit", "rouler jusque-là, en colonne"],
	["Clic gauche, 1 à 3", "choisir une machine"],
	["{turbo}", "capacité de la machine choisie"],
	["{tout} / {suivre} / {stop}", "tout le convoi / suivre / stop"],
	["Molette", "zoom (clic : tourner, incliner)"],
	["{pause}", "pause tactique"],
	["", ""],
	["Barre verte", "coque"],
	["Barre orange", "énergie : moteur et chauffage"],
	["Blizzard", "abrite-toi dans les creux"],
	["Orage magnétique", "reste près de la tête"],
	["Cercle rouge", "un bloc va tomber : bouge"],
	["Caches vertes", "énergie et oxygène"],
]

const AIDE_BASE := [
	["Bouton à droite", "choisir quoi larguer"],
	["Clic gauche", "larguer (Maj : plusieurs)"],
	["Clic droit", "annuler, ou déplacer la sélection"],
	["{haut} / {bas}", "vaisseau : monter / descendre"],
	["{atterrir}", "remonter en orbite"],
	["{turbo}", "capacité des machines"],
	["", ""],
	["Générateur", "donne le courant autour de lui"],
	["Foreuse", "se pose sur du minerai"],
	["Relais", "étend le réseau, trouve du minerai"],
	["Abri", "recharge et répare"],
	["Plateforme", "envoie le minerai en orbite"],
	["Sonar", "trouve le minerai caché"],
	["Tempête", "largage impossible : monte"],
]
const AIDE_MECHA := [
	["Clic droit sur minerai", "le mécha mine et livre tout seul"],
	["{vue}", "conduire une machine / vue d'ensemble"],
	["Souris", "regarder et viser"],
	["{avancer} {gauche} {reculer} {droite}", "se déplacer (ou clic droit : avancer)"],
	["{tirer}", "tirer, ou utiliser l'outil choisi"],
	["Chiffres, ou molette", "armes, puis foreuse et capacité"],
	["{sauter}", "mécha : sauter. Speeder : turbo"],
	["Vaisseau", "les gaz restent. {monter}, {plonger} : hauteur. {turbo} : turbo"],
	["Char", "{gauche} {droite} : la caisse. Souris : la tourelle"],
	["Giravion", "{monter}, {plonger} : hauteur. {turbo} : turbo"],
	["{leurres} / {paillettes}", "vaisseau, giravion : leurres chaleur / radars"],
	["{regarder}, maintenu", "regarder autour sans changer de cap"],
	["{ordres}, maintenu", "roue d'ordres pour les autres"],
	["{cibler} / {impulsion}", "verrouiller une cible / impulsion de sonar"],
	["{drones} / {reparer}", "drones / réparer le vaisseau"],
	["{frein} / {fiche}", "arrêt d'urgence / état du vaisseau"],
	["{accoster} / {base} / {acheter}", "parler aux habitants / ta base / acheter"],
	["{atterrir}", "remonter en orbite"],
	["Cristaux violets", "seuls les méchas y grimpent"],
	["Dépôt", "benne du vaisseau, abri, plateforme"],
	["Oxygène", "se refait près du vaisseau ou d'un abri"],
]

const AIDE_AVENTURE := [
	["{avancer}, ou clic droit", "pousser. Gaz lâchés, l'élan reste"],
	["{reculer} / {frein}", "freiner / arrêt d'urgence (ou deux fois {reculer})"],
	["{tirer}, maintenu", "utiliser la machine choisie"],
	["Chiffres, ou molette", "choisir une arme ou un outil"],
	["{turbo}", "turbo (brûle du carburant)"],
	["{recycler} / {payer}", "recycler glace et propergol / payer les bandits"],
	["{accoster} / {atterrir}", "accoster / descendre sur une planète"],
	["{lancer} / {choix_pont}", "lancer ou rappeler un vaisseau / choisir lequel"],
	["{changer} / {vue}", "changer de vaisseau / vue d'ensemble"],
	["{ordres}, maintenu", "roue d'ordres pour les autres, au sol aussi"],
	["{leurres} / {paillettes}", "leurres contre la chaleur / contre les radars"],
	["{cibler}", "radar : verrouiller la cible visée, ou la lâcher"],
	["{radar} / {impulsion}", "écoute silencieuse / impulsion de sonar"],
	["{furtif} / {drones} / {onde}", "furtif / drones / onde de choc"],
	["{ping}", "à plusieurs : montrer aux alliés. Maintenu : la roue"],
	["{parler} / {echanger}", "à plusieurs : écrire / échanger, vendre"],
	["{regarder} / {monter} / {plonger}", "regarder autour / monter / descendre"],
	["Vaisseau au sol", "les gaz restent. Reculer : ralentir. {turbo} : turbo"],
	["Bombes, au sol", "les cercles montrent où elles tombent. Trop bas, tu prends le souffle"],
	["{fiche} / {reparer}", "état du vaisseau / réparer, éteindre le feu"],
	["Au sol : {accoster}, {base}", "parler aux habitants, gérer ta base"],
	["Faille brillante", "vise-la : trois fois plus. Passe lentement sur les blocs"],
	["Éruption solaire", "cache-toi derrière un astéroïde ou une planète"],
]

var _vitrine: Array[MeshInstance3D] = []
var _temps := 0.0
var _fenetre: Control
var _rendu: Rendu

func _ready() -> void:
	_rendu = $Rendu
	$Camera3D.look_at_from_position(Vector3(20, 105, 262), Vector3(-34, -6, 0))
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/voxel.gdshader")
	for f in [["amiral", Vector3(40, 0, 0)], ["fregate", Vector3(-6, -8, 62)], ["destroyer", Vector3(102, -14, -46)], ["corvette", Vector3(98, 6, 48)], ["corvette", Vector3(8, 4, -62)]]:
		var n := MeshInstance3D.new()
		var mod := LecteurVox.charger("res://modeles/%s.vox" % f[0])
		n.mesh = mod.maillage
		n.material_override = mat
		n.position = f[1]
		n.rotation.y = 0.95
		n.set_meta("y", f[1].y)
		add_child(n)
		_vitrine.append(n)
		for r in mod.reacteurs:
			var fl := MeshInstance3D.new()
			var c := CylinderMesh.new()
			c.top_radius = r.rayon * 0.95
			c.bottom_radius = 0.0
			c.height = r.rayon * 8.0
			c.rings = 6
			c.radial_segments = 8
			c.cap_top = false
			fl.mesh = c
			var m := ShaderMaterial.new()
			m.shader = preload("res://shaders/flamme.gdshader")
			fl.material_override = m
			fl.rotation.x = -PI / 2
			fl.position = r.pos + Vector3(0, 0, c.height * 0.5)
			n.add_child(fl)
	_interface()

func _process(delta: float) -> void:
	_temps += delta
	_rendu.suivre(Vector3(-_temps * 60.0 + 900.0, 0, _temps * 42.0 + 400.0), 0.0)
	for i in _vitrine.size():
		var n := _vitrine[i]
		n.position.y = n.get_meta("y") + sin(_temps * 0.7 + i * 1.7) * 2.0
		n.rotation.z = sin(_temps * 0.5 + i * 2.1) * 0.05

func _interface() -> void:
	var couche := CanvasLayer.new()
	couche.layer = 10
	add_child(couche)
	var r := Control.new()
	r.theme = Jeu.theme_interface()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	couche.add_child(r)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	r.add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE, Control.PRESET_MODE_MINSIZE, 24)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var titre := Label.new()
	titre.text = "Escadre"
	titre.add_theme_font_override("font", Jeu.police_titre)
	titre.add_theme_font_size_override("font_size", 54)
	titre.add_theme_color_override("font_color", Jeu.TEXTE)
	titre.add_theme_color_override("font_shadow_color", Color("0d4a7c"))
	titre.add_theme_constant_override("shadow_offset_x", 3)
	titre.add_theme_constant_override("shadow_offset_y", 3)
	v.add_child(titre)
	if Profil.existe():
		_bouton(v, "Reprendre l'aventure", "Reprend au dernier habitat où tu as accosté.", Jeu.lancer_aventure.bind(false))
		_bouton(v, "Nouvelle aventure", "Repart de zéro.", _confirmer.bind(r))
	else:
		_bouton(v, "Aventure", "Dessine ton vaisseau, explore, mine, vends et survis.", Jeu.lancer_aventure.bind(true))
	_bouton(v, "Partie libre", "Tout est débloqué, vaisseau colossal compris. Sauvegarde à part.", Jeu.lancer_libre)
	_bouton(v, "Jouer à plusieurs", "Jusqu'à huit dans le même espace. L'un héberge, les autres le rejoignent.", _ouvrir_salon.bind(r))
	var essais := Label.new()
	essais.text = "Autres modes"
	essais.add_theme_color_override("font_color", Jeu.TEXTE_DOUX)
	v.add_child(essais)
	var g := GridContainer.new()
	g.columns = 2
	v.add_child(g)
	for m in [["Orbite : la flottille", "Un vaisseau amiral et son escorte.", Jeu.lancer.bind(false)],
			["Orbite : un seul vaisseau", "Ton vaisseau amiral, renforcé, seul contre l'essaim.", Jeu.lancer.bind(true)],
			["Au sol : choisir une planète", "Fonde une base directement sur une planète.", _choisir_planete.bind(r)],
			["Au sol : le convoi", "Trois machines, une planète glacée, un avant-poste à ravitailler.", Jeu.lancer_sol]]:
		var p := Button.new()
		p.text = m[0]
		p.tooltip_text = m[1]
		p.custom_minimum_size = Vector2(143, 17)
		p.pressed.connect(m[2])
		g.add_child(p)
	var esp := Control.new()
	esp.custom_minimum_size.y = 1
	v.add_child(esp)
	var bas := HBoxContainer.new()
	bas.add_theme_constant_override("separation", 4)
	v.add_child(bas)
	for c in [["Aide : aventure", AIDE_AVENTURE], ["orbite", AIDE], ["sol", AIDE_SOL], ["base", AIDE_BASE], ["conduite", AIDE_MECHA]]:
		var a := Button.new()
		a.text = c[0]
		a.pressed.connect(func() -> void:
			if is_instance_valid(_fenetre):
				_fenetre.queue_free()
			_fenetre = Interface.fenetre(r, "Commandes", Jeu.TEXTE, [["Fermer", func() -> void: _fenetre.queue_free()]], tableau_aide(c[1])))
		bas.add_child(a)
	var options := Button.new()
	options.text = "Options"
	options.pressed.connect(func() -> void: Options.ouvrir(r))
	bas.add_child(options)
	var q := Button.new()
	q.text = "Quitter"
	q.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	q.custom_minimum_size = Vector2(70, 16)
	q.pressed.connect(get_tree().quit)
	v.add_child(q)

func _ouvrir_salon(racine: Control) -> void:
	if is_instance_valid(_fenetre):
		_fenetre.queue_free()
	_fenetre = Interface.fenetre(racine, "Jouer à plusieurs", Jeu.JOUEUR, [["Fermer", func() -> void: _fenetre.queue_free()]], Salon.new())

func _bouton(v: Control, texte: String, detail: String, action: Callable) -> void:
	var b := Button.new()
	b.text = texte
	b.tooltip_text = detail
	b.add_theme_font_override("font", Jeu.police_titre)
	b.add_theme_font_size_override("font_size", 18)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(250, 26)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(func() -> void:
		Sons.jouer("achat")
		action.call())
	v.add_child(b)

static func tableau_aide(aide: Array) -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 1)
	for ligne in aide:
		for k in 2:
			var l := Label.new()
			Touches.ecrire(l, ligne[k])
			l.add_theme_color_override("font_color", [Jeu.JOUEUR, Jeu.TEXTE_DOUX][k])
			g.add_child(l)
	return g

func _confirmer(racine: Control) -> void:
	var l := Label.new()
	l.text = "Ta partie en cours sera effacée."
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fenetre = Interface.fenetre(racine, "Tout recommencer ?", Jeu.ENNEMI, [["Oui, nouvelle aventure", Jeu.lancer_aventure.bind(true)], ["Non", func() -> void: _fenetre.queue_free()]], l)

## Liste des planètes, lue dans donnees/planetes/.
func _choisir_planete(racine: Control) -> void:
	var boutons := []
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 2)
	for p: DonneesSurface in Jeu.planetes():
		for t in [[p.nom, p.globe_clair], ["%d °C" % p.temperature, Jeu.TEXTE], [p.description, Jeu.TEXTE_DOUX]]:
			var l := Label.new()
			l.text = t[0]
			l.add_theme_color_override("font_color", t[1])
			g.add_child(l)
		boutons.append([p.nom, Jeu.lancer_surface.bind(p)])
	boutons.append(["Retour", func() -> void: _fenetre.queue_free()])
	if is_instance_valid(_fenetre):
		_fenetre.queue_free()
	_fenetre = Interface.fenetre(racine, "Où descendre ?", Jeu.TEXTE, boutons, g)
