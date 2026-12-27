## Informations gardées d'un écran à l'autre (accessible partout sous le nom « Jeu »).
extends Node

const DOSSIER_VAISSEAUX := "res://donnees/vaisseaux/"
const DOSSIER_AMELIORATIONS := "res://donnees/ameliorations/"
const SECTEUR := "res://donnees/secteurs/secteur_01.tres"

const DOSSIER_MACHINES := "res://donnees/machines/"
const DOSSIER_BATIMENTS := "res://donnees/batiments/"
const DOSSIER_PLANETES := "res://donnees/planetes/"
const TRAJET := "res://donnees/trajets/trajet_01.tres"

## Couleurs de l'interface.
const FOND := Color("0c1024")
const FOND_CLAIR := Color("151a3c")
const BORD := Color("3e4a61")
const TEXTE := Color("d8e4e6")
const TEXTE_DOUX := Color("8393a8")
const JOUEUR := Color("46c8ee")
const ENNEMI := Color("f2564b")
const ACCENT := Color("f5ad38")
const VERT := Color("68c258")

## Vrai pendant une partie en mode Aventure (vaisseau dessiné par le joueur, voir aventure.gd et profil.gd).
var aventure := false
## false = flottille, true = un seul vaisseau.
var mode_solo := false
## Les deux mondes d'une partie. Celui où l'on n'est pas est sorti de l'écran, mais garde son état.
var orbite: Node
## Une colonie par planète visitée : fiche de planète -> surface.
var surfaces := {}
## Planète choisie dans le menu, quand on joue au sol sans orbite.
var planete_choisie: DonneesSurface
var secteur: DonneesSecteur = load(SECTEUR)
var police_texte: Font = load("res://polices/texte.ttf")
var police_titre: Font = load("res://polices/titre.ttf")

var _lues := {}

## Lit une fiche une seule fois, puis la garde en mémoire : on évite de relire le disque en pleine partie.
func lire(chemin: String) -> Resource:
	if not _lues.has(chemin):
		_lues[chemin] = load(chemin)
	return _lues[chemin]

func planetes() -> Array[Resource]:
	return charger_fiches(DOSSIER_PLANETES)

## Charge toutes les fiches d'un dossier, triées par nom de fichier.
func charger_fiches(dossier: String) -> Array[Resource]:
	var liste: Array[Resource] = []
	for f in ResourceLoader.list_directory(dossier):
		if f.ends_with(".tres"):
			liste.append(load(dossier + f))
	return liste

## Remplace un monde par l'autre à l'écran, sans détruire celui qu'on quitte.
func echanger(de: Node, vers: Node) -> void:
	var parent := de.get_parent()
	var principal := get_tree().current_scene == de
	parent.remove_child(de)
	parent.add_child(vers)
	if principal:
		get_tree().current_scene = vers

## Libère les mondes mis de côté avant de changer d'écran.
func oublier() -> void:
	for m in [orbite] + surfaces.values():
		if is_instance_valid(m) and not m.is_inside_tree():
			m.queue_free()
	orbite = null
	surfaces.clear()

## Mode Aventure : on commence toujours dans un hangar.
## Partie libre : tout est débloqué, avec sa propre sauvegarde. Pour essayer les gros vaisseaux sans attendre.
func lancer_libre() -> void:
	oublier()
	Profil.multi = false
	Profil.libre = true
	if not Profil.charger():
		Profil.partie_libre()
	aventure = true
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/hangar.tscn")

## Partie à plusieurs : le profil est déjà ouvert par reseau.gd.
func lancer_multi() -> void:
	oublier()
	aventure = true
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/hangar.tscn")

## Met le jeu en pause, sauf à plusieurs : le monde des autres continue.
func suspendre(oui: bool) -> void:
	get_tree().paused = oui and not Reseau.actif()

func lancer_aventure(nouvelle: bool) -> void:
	oublier()
	Profil.multi = false
	Profil.libre = false
	if nouvelle or not Profil.charger():
		Profil.nouvelle_partie()
	aventure = true
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/hangar.tscn")

func lancer(solo: bool) -> void:
	oublier()
	aventure = false
	mode_solo = solo
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/partie.tscn")

func lancer_sol() -> void:
	_charger_sol("res://scenes/convoi.tscn", "Descente vers Frimaire...")

## Colonie sans passer par l'orbite, pour essayer directement.
func lancer_surface(p: DonneesSurface = null) -> void:
	planete_choisie = p if p else planetes()[0]
	_charger_sol("res://scenes/surface.tscn", "Descente vers %s..." % planete_choisie.nom)

func _charger_sol(scene: String, texte: String) -> void:
	oublier()
	aventure = false
	# le relief se calcule en quelques secondes : on prévient le joueur
	var couche := CanvasLayer.new()
	couche.layer = 50
	var fond := ColorRect.new()
	fond.color = FOND
	fond.set_anchors_preset(Control.PRESET_FULL_RECT)
	var l := Label.new()
	l.text = texte
	l.add_theme_font_override("font", police_titre)
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", TEXTE)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	fond.add_child(l)
	couche.add_child(fond)
	add_child(couche)
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().paused = false
	# le relief se calcule dans un autre fil : la fenêtre continue de répondre
	var s: Convoi = load(scene).instantiate()
	_relief_sol = s.get_node("Relief")
	_fil_sol = Thread.new()
	_fil_sol.start(_relief_sol.preparer.bind(s._choisir_trajet()))
	while _fil_sol.is_alive():
		await get_tree().process_frame
	_fil_sol.wait_to_finish()
	_fil_sol = null
	get_tree().change_scene_to_node(s)
	await get_tree().scene_changed
	couche.queue_free()

var _fil_sol: Thread
var _relief_sol: Relief

func _exit_tree() -> void:
	if _fil_sol: # le jeu se ferme pendant un chargement
		_relief_sol.annule = true
		_fil_sol.wait_to_finish()
		_relief_sol.owner.free()

func retour_menu() -> void:
	Voile.lever()
	Reseau.quitter()
	Profil.multi = false
	Profil.libre = false
	oublier()
	aventure = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/menu.tscn")

func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_pressed() and not e.is_echo() and e.keycode == KEY_F11:
		var plein := DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN
		plein_ecran(plein)
		var f := ConfigFile.new()
		f.set_value("fenetre", "plein_ecran", plein)
		f.save(FICHIER_AFFICHAGE)

const FICHIER_AFFICHAGE := "user://affichage.cfg"

func plein_ecran(oui: bool) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if oui else DisplayServer.WINDOW_MODE_WINDOWED)

## Le jeu exporté s'ouvre en plein écran, ou comme le joueur l'a laissé (F11). Depuis Godot, il reste dans sa fenêtre.
func _ready() -> void:
	if not OS.has_feature("template") or DisplayServer.get_name() == "headless":
		return
	var f := ConfigFile.new()
	f.load(FICHIER_AFFICHAGE)
	if f.get_value("fenetre", "plein_ecran", true) and not "--fenetre" in OS.get_cmdline_user_args():
		plein_ecran(true)

## Style commun à tous les textes et boutons.
func theme_interface() -> Theme:
	var t := Theme.new()
	t.default_font = police_texte
	t.default_font_size = 8
	t.set_color("font_color", "Label", TEXTE)
	t.set_stylebox("panel", "PanelContainer", boite(Color(FOND, 0.88), BORD, 4))
	t.set_stylebox("panel", "TooltipPanel", boite(FOND, ACCENT, 4))
	t.set_color("font_color", "TooltipLabel", TEXTE)
	for etat in {"normal": [FOND_CLAIR, BORD], "hover": [Color("22255a"), JOUEUR], "pressed": [Color("0d4a7c"), JOUEUR], "disabled": [FOND, Color("283044")], "focus": [Color.TRANSPARENT, Color.TRANSPARENT]}.keys():
		var c: Array = {"normal": [FOND_CLAIR, BORD], "hover": [Color("22255a"), JOUEUR], "pressed": [Color("0d4a7c"), JOUEUR], "disabled": [FOND, Color("283044")], "focus": [Color.TRANSPARENT, Color.TRANSPARENT]}[etat]
		t.set_stylebox(etat, "Button", boite(c[0], c[1], 3))
	t.set_color("font_color", "Button", TEXTE)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color("5c6b83"))
	return t

func boite(fond: Color, bord: Color, marge: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fond
	s.border_color = bord
	s.set_border_width_all(1)
	s.set_content_margin_all(marge)
	s.anti_aliasing = false
	return s

## Chiffre tapé (rangée du haut ou pavé numérique), de 1 à 9. 0 = autre touche.
static func chiffre(e: InputEventKey) -> int:
	for base in [KEY_1, KEY_KP_1]:
		if e.physical_keycode >= base and e.physical_keycode < base + 9:
			return e.physical_keycode - base + 1
	return 0

## Range des cases de largeurs différentes dans une zone. Les plus longues cèdent de la place d'abord. Renvoie [x, largeur].
func ranger_postes(noms: Array, gauche: float, zone: float) -> Array:
	var l := noms.map(func(t: String) -> float: return ceilf(police_texte.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x) + 19.0)
	var total := func() -> float: return l.reduce(func(a: float, b: float) -> float: return a + b, 0.0) + 3.0 * l.size()
	while total.call() > zone and l.max() > 36.0:
		l[l.find(l.max())] -= 1.0
	var x := gauche + roundf((zone - total.call()) * 0.5)
	var r := []
	for w: float in l:
		r.append([x, w])
		x += w + 3.0
	return r

## Une case : chiffre, nom raccourci s'il le faut, et barre de recharge.
func dessiner_poste(d: CanvasItem, r: Rect2, numero: int, nom: String, choisi: bool, plein: float, teinte: Color) -> void:
	d.draw_rect(r, Color(FOND, 0.85))
	d.draw_rect(Rect2(r.position + Vector2(0.5, 0.5), r.size - Vector2.ONE), ACCENT if choisi else BORD, false, 1.0)
	var c := ACCENT if choisi else TEXTE
	d.draw_string(police_texte, r.position + Vector2(4, 11), str(numero), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE if choisi else JOUEUR)
	var tient := func(t: String) -> bool: return police_texte.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x <= r.size.x - 17.0
	if not tient.call(nom):
		nom = nom.get_slice(" ", 0)
	while not tient.call(nom) and nom.length() > 2:
		nom = nom.left(-1)
	d.draw_string(police_texte, r.position + Vector2(13, 11), nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, c)
	d.draw_rect(Rect2(r.position + Vector2(4, 14), Vector2(roundf((r.size.x - 8.0) * clampf(plein, 0, 1)), 2)), teinte)

## Après un choc : cadre rouge bref et part de coque perdue. Une part négative : le bouclier a tout pris.
func dessiner_choc(d: Control, part: float, t: float) -> void:
	if t > 1.4 or part == 0.0:
		return
	var teinte := ENNEMI if part > 0.0 else JOUEUR
	var c := Color(teinte, clampf(1.6 - t * 1.6, 0.0, 1.0))
	if t < 0.3:
		for i in 3:
			d.draw_rect(Rect2(i + 0.5, i + 0.5, d.size.x - 1 - i * 2, d.size.y - 1 - i * 2), Color(teinte, (0.3 - t) * 2.6), false, 1.0)
	var s := "Choc  -%d %%" % maxi(roundi(part * 100.0), 1) if part > 0.0 else "Choc absorbé"
	var w := police_titre.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	d.draw_rect(Rect2(roundf((d.size.x - w) * 0.5) - 6, roundf(d.size.y * 0.5) + 41, w + 12, 22), Color(FOND, 0.8 * c.a))
	d.draw_string(police_titre, Vector2(roundf((d.size.x - w) * 0.5), roundf(d.size.y * 0.5) + 58), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, c)

# ------------------------------------------------------------------ réglage du son
## Petit bouton « Son » dans le coin d'une fenêtre : il ouvre les quatre curseurs.
func bouton_son(fenetre: Control) -> void:
	var b := Button.new()
	b.text = "Son"
	b.custom_minimum_size = Vector2(48, 16)
	b.position = Vector2(8, 8)
	b.pressed.connect(ouvrir_son.bind(fenetre))
	fenetre.add_child(b)

func ouvrir_son(racine: Control) -> void:
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 6)
	for k: String in Sons.FAMILLES:
		var t := Label.new()
		t.text = "Général" if k == "General" else k
		g.add_child(t)
		var valeur := Label.new()
		valeur.custom_minimum_size.x = 34
		valeur.text = "%d %%" % roundi(Sons.curseurs[k] * 100.0)
		var c := HSlider.new()
		c.min_value = 0.0
		c.max_value = 1.0
		c.step = 0.05
		c.value = Sons.curseurs[k]
		c.custom_minimum_size = Vector2(150, 12)
		c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		c.value_changed.connect(func(v: float) -> void:
			Sons.regler(k, v)
			valeur.text = "%d %%" % roundi(v * 100.0)
			if k != "Musique":
				Sons.jouer("clic" if k == "Interface" else "explosion"))
		g.add_child(c)
		g.add_child(valeur)
	var f: Array[Control] = []
	f.append(Interface.fenetre(racine, "Son", TEXTE, [["Fermer", func() -> void: f[0].queue_free()]], g))
