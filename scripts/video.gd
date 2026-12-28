## Réglages vidéo (menu Options, page Vidéo). Accessible partout sous le nom « Video ».
## En automatique, le jeu mesure sa propre vitesse et allège l'image tout seul si la machine peine.
## Pour alléger autre chose : lire Video.niveau() ou une valeur de NIVEAUX, et écouter le signal « change ».
extends Node

signal change

const FICHIER := "user://video.cfg"
enum { AUTO = 0 }
## Du plus léger au plus beau.
## ombres : taille de la carte d'ombres, 0 = aucune. halo : lueur autour de ce qui brille. contours : traits sombres des formes.
## distance : terrain détaillé au sol. effets : part des étincelles et débris. decor : part des cailloux et poussières. fond : finesse du ciel étoilé.
## rendu : finesse de l'image 3D (1 = tous les pixels).
const NIVEAUX := [
	{"nom": "Minimale", "ombres": 0, "halo": false, "contours": false, "distance": 0.4, "effets": 0.35, "decor": 0.15, "lampes": 1, "rendu": 0.7},
	{"nom": "Basse", "ombres": 0, "halo": false, "contours": true, "distance": 0.55, "effets": 0.6, "decor": 0.35, "lampes": 2, "rendu": 1.0},
	{"nom": "Moyenne", "ombres": 1024, "halo": true, "contours": true, "distance": 0.75, "effets": 0.85, "decor": 0.7, "lampes": 4, "rendu": 1.0},
	{"nom": "Haute", "ombres": 2048, "halo": true, "contours": true, "distance": 1.0, "effets": 1.0, "decor": 1.0, "lampes": 5, "rendu": 1.0},
]
const LIMITES := [0, 30, 60, 120, 144]

var qualite := AUTO         ## 0 = automatique, sinon un niveau + 1
var niveau_auto := 3
var synchro := true         ## l'image attend l'écran : pas de déchirure
var limite := 0             ## images par seconde au plus, 0 = celles de l'écran
var compteur := false       ## affiche les images par seconde

var _etiquette: Label
var _avis: Label
var _calme := 4.0           ## secondes avant de recommencer à mesurer : un chargement ne compte pas
var _lentes := 0.0
var _mesures := 0.0
var _scene: Node
var _dernier := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var f := ConfigFile.new()
	if f.load(FICHIER) == OK:
		qualite = clampi(int(f.get_value("video", "qualite", AUTO)), 0, NIVEAUX.size())
		niveau_auto = clampi(int(f.get_value("video", "niveau_auto", 3)) + 1, 0, NIVEAUX.size() - 1) # à chaque lancement, on retente un cran plus beau
		synchro = bool(f.get_value("video", "synchro", true))
		limite = int(f.get_value("video", "limite", 0))
		compteur = bool(f.get_value("video", "compteur", false))
	var couche := CanvasLayer.new()
	couche.layer = 90
	add_child(couche)
	_etiquette = Label.new()
	_etiquette.add_theme_font_override("font", Jeu.police_texte)
	_etiquette.add_theme_font_size_override("font_size", 8)
	_etiquette.add_theme_color_override("font_color", Color("68c258"))
	_etiquette.position = Vector2(4, 348)
	couche.add_child(_etiquette)
	_avis = _etiquette.duplicate()
	_avis.position = Vector2(0, 40)
	_avis.add_theme_stylebox_override("normal", Jeu.boite(Color(Jeu.FOND, 0.9), Jeu.BORD, 5))
	_avis.visible = false
	couche.add_child(_avis)
	appliquer()

func retenir() -> void:
	var f := ConfigFile.new()
	for k in ["qualite", "niveau_auto", "synchro", "limite", "compteur"]:
		f.set_value("video", k, get(k))
	f.save(FICHIER)

func numero() -> int:
	return niveau_auto if qualite == AUTO else qualite - 1

func niveau() -> Dictionary:
	return NIVEAUX[numero()]

func regler(quoi: String, valeur: Variant) -> void:
	set(quoi, valeur)
	if quoi == "qualite":
		niveau_auto = 3 # on redonne sa chance à la machine
		_calme = 3.0
	appliquer()
	retenir()

func appliquer() -> void:
	var n := niveau()
	Engine.max_fps = limite if limite > 0 else 240
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if synchro else DisplayServer.VSYNC_DISABLED)
		if n.ombres > 0:
			RenderingServer.directional_shadow_atlas_set_size(n.ombres, true)
	get_tree().root.scaling_3d_scale = n.rendu
	_etiquette.visible = compteur
	change.emit()

# ------------------------------------------------------------------ mode automatique
const SEUIL := 1.0 / 38.0     ## une image plus longue que cela est lente
const DUREE := 5.0            ## on juge sur ce temps

func _process(_delta: float) -> void:
	var t := Time.get_ticks_usec()
	var vrai := (t - _dernier) / 1e6
	_dernier = t
	if compteur:
		_etiquette.text = "%d images/s   %s" % [Engine.get_frames_per_second(), NIVEAUX[numero()].nom]
	if qualite != AUTO or niveau_auto == 0 or DisplayServer.get_name() == "headless" or OS.has_feature("movie"):
		return
	if get_tree().current_scene != _scene or get_tree().paused or not DisplayServer.window_is_focused():
		_scene = get_tree().current_scene
		_calme = 4.0
	if vrai > 0.5: # un chargement, pas une machine lente
		_calme = maxf(_calme, 2.0)
	if _calme > 0.0:
		_calme -= vrai
		_lentes = 0.0
		_mesures = 0.0
		return
	_mesures += vrai
	if vrai > (SEUIL if limite == 0 or limite > 40 else 1.35 / limite):
		_lentes += vrai
	if _mesures < DUREE:
		return
	var part := _lentes / _mesures
	_mesures = 0.0
	_lentes = 0.0
	if part > 0.6:
		niveau_auto -= 1
		_calme = 3.0
		appliquer()
		retenir()
		_avis.text = "Image allégée pour rester fluide : qualité %s" % str(NIVEAUX[niveau_auto].nom).to_lower()
		_avis.visible = true
		_avis.reset_size()
		_avis.position.x = roundf((640.0 - _avis.size.x) * 0.5)
		get_tree().create_timer(5.0).timeout.connect(func() -> void: _avis.visible = false)
