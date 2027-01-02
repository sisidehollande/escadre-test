## Le sol de la planète : hauteurs, falaises, canyon, lac gelé, crevasses et recherche de chemin.
class_name Relief
extends Node3D

const CASE := 8.0    ## taille d'une case
const PAS := 4.0     ## hauteur d'une marche à l'écran
const BLOC := 32     ## cases par morceau de terrain affiché
const PENTE_MAX := 6.5 ## différence de hauteur infranchissable entre deux cases

var trajet: DonneesTrajet
var nx := 0
var nz := 0
var demi := Vector2.ZERO      ## moitié du terrain, en unités
var zone := Vector2.ZERO      ## moitié de la zone de jeu : au-delà, le terrain continue, mais le compte à rebours commence
var depart := Vector3.ZERO
## À plusieurs : un terrain de départ par joueur, loin les uns des autres. Les deux premiers sont face à face. Vide en solo.
var sites: Array[Vector3] = []
const NB_SITES := 8
const ANGLES_SITES := [0.0, 180.0, 90.0, 270.0, 45.0, 225.0, 135.0, 315.0]
const RAYON_SITES := 0.55         ## distance au centre, en part de la zone
const GISEMENTS_SITE := 4
const ECART_SITES := 1300.0
var arrivee := Vector3.ZERO
var caches: Array[Dictionary] = []     ## {pos, noeud, pleine}
var crevasses: Array[Dictionary] = []  ## {pos, rayon, angle, vue, noeud}

var _h := PackedFloat32Array()
var _expo := PackedFloat32Array()
var _glace := PackedByteArray()
## Champs et plaines : 0 = rien, sinon 1 + sol + 7 x direction des sillons. Sol : 0 à 3 cultures, 4 chemin, 5 dalles, 6 prairie.
var _champs := PackedByteArray()
var plaines: Array[Dictionary] = [] ## {c (en cases), r (en cases), y, champs, angle, graine}
## Côté d'une case de la grille des chemins, en cases de terrain : 2 ou 3 sur les grandes cartes, pour rester léger.
var _maille := 1
var _grille := AStarGrid2D.new()
var _grille_mecha := AStarGrid2D.new() ## les méchas grimpent là où les roues s'arrêtent
const PENTE_MECHA := 17.0
var _tableaux: Array = []
var matiere := ShaderMaterial.new()
var _voxel := ShaderMaterial.new()
var _mat_crevasse := ShaderMaterial.new()

## Emplacements de minerai (missions de colonisation) : {pos, stock, vu, noeud, foreuse}
var gisements: Array[Dictionary] = []
var _rochers: Array[Dictionary] = []
var pret := false

# cratères : le sol est vraiment creusé, pour les machines, les tirs et l'image
const CRATERES_MAX := 600
const CENDRE := Color("2b211c")
const TERRE := Color("7a5f4c")
var crateres := PackedFloat32Array()   ## x, z, rayon à la suite. Un rayon négatif : le sol est brûlé, pas creusé
var _brule := PackedByteArray()        ## noirci par une explosion, de 0 à 255
var _avant := {}                       ## case -> [hauteur, champ] d'avant les bombes
var _a_creuser: Array[Vector3] = []    ## x, z, rayon : attendent la fin des calculs en cours
var _a_refaire := {}                   ## blocs dont l'image est à recalculer
var _tout_effacer := false
var etranger := false                  ## les cratères viennent du monde d'un autre joueur : on ne les garde pas chez soi
var nouveaux := false                  ## des cratères pas encore notés dans la sauvegarde

func generer(t: DonneesTrajet) -> void:
	preparer(t)
	monter()

## Partie calcul : sans aucun affichage, elle peut tourner dans un autre fil pendant la descente.
func preparer(t: DonneesTrajet) -> void:
	for etape in _etapes(t):
		if annule:
			return
		etape.call()
	pret = not annule

## Mis à vrai pour abandonner un calcul en cours : le joueur s'en va, ou ferme le jeu.
var annule := false
## Vrai quand le jeu continue pendant le calcul : on lui laisse des cœurs du processeur.
var discret := false

func _fils() -> int:
	return maxi(OS.get_processor_count() - 2, 1) if discret else -1

func _etapes(t: DonneesTrajet) -> Array[Callable]:
	trajet = t
	nx = t.longueur
	nz = t.largeur
	demi = Vector2(nx, nz) * CASE * 0.5
	zone = demi - Vector2.ONE * (t.bordure if t is DonneesSurface else 0.0)
	_maille = 3 if nx > 1500 and nx % 3 == 0 and nz % 3 == 0 else (2 if nx > 700 else 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = t.graine if t.graine != 0 else randi()
	var l: Array[Callable] = [_sculpter.bind(rng), _calculer_exposition, _preparer_chemins, _placer_caches.bind(rng), _placer_crevasses.bind(rng)]
	if t is DonneesSurface:
		l.append(_placer_gisements.bind(rng))
	l.append_array([_placer_rochers.bind(rng), _ranger_rochers, _calculer_maillage] as Array[Callable])
	return l

## Partie affichage : crée les objets visibles.
func monter() -> void:
	matiere.shader = preload("res://shaders/relief.gdshader")
	matiere.set_shader_parameter("lueur_lac", trajet.lueur_lac)
	matiere.set_shader_parameter("couleur_givre", trajet.flocons)
	_voxel.shader = preload("res://shaders/voxel.gdshader")
	_afficher_maillage()
	for c in caches:
		c.noeud = _poser("cache", c.pos, c.angle, 1.0)
	_monter_crevasses()
	for r in _rochers:
		r.noeud = _poser(r.modele, r.pos, r.angle, r.echelle)
		r.vie = 2.5 + r.echelle * 2.0
		r.noeud.visibility_range_end = 3000.0 # au loin, un rocher ne se voit plus
	for g in gisements:
		g.noeud = _poser("filon" if g.filon else "gisement", g.pos, g.angle, 1.2)
		g.max = g.stock
		g.noeud.visible = g.vu
	if trajet.bases_visibles:
		_poser("centrale", depart + Vector3(-95, 0, -120), 0.0, 1.0)
		_poser("avant_poste", arrivee + Vector3(90, 0, -80), -0.5, 1.0)

func _placer_gisements(rng: RandomNumberGenerator) -> void:
	var s: DonneesSurface = trajet
	for i in sites.size(): # chacun a les mêmes gisements autour de sa base, aussi riches
		for k in GISEMENTS_SITE:
			for essai in 400:
				var a := rng.randf() * TAU
				var p := sites[i] + Vector3(sin(a), 0, cos(a)) * rng.randf_range(230.0, 520.0 + essai * 1.5)
				if not praticable(p, 5 if essai < 250 else 2) or gisements.any(func(g: Dictionary) -> bool: return p.distance_to(g.pos) < 170.0):
					continue
				p.y = hauteur(p.x, p.z)
				gisements.append({"pos": p, "stock": float((s.stock_gisement.x + s.stock_gisement.y) / 2), "vu": false, "site": i, "noeud": null, "foreuse": null, "angle": rng.randf() * TAU, "filon": false})
				break
	var communs := gisements.size()
	for essai in 4000:
		if gisements.size() - communs >= s.gisements:
			break
		var p := Vector3(rng.randf_range(-zone.x, zone.x) * 0.95, 0, rng.randf_range(-zone.y, zone.y) * 0.95)
		var devant := sites.is_empty() and gisements.size() < s.gisements_visibles
		if devant: # les premiers sont près du point d'arrivée
			p = depart + Vector3(rng.randf_range(-620, 620), 0, rng.randf_range(-620, 620))
		if dans_un_poste(p, 60.0) or not praticable(p, 5) or sur_glace(p) or absf(p.x) > zone.x - 120.0 or absf(p.z) > zone.y - 120.0:
			continue
		var libre := true
		for g in gisements:
			libre = libre and p.distance_to(g.pos) > 260.0
		for c in crevasses:
			libre = libre and p.distance_to(c.pos) > 110.0
		for c in caches:
			libre = libre and p.distance_to(c.pos) > 90.0
		if libre:
			p.y = hauteur(p.x, p.z)
			gisements.append({"pos": p, "stock": float(rng.randi_range(s.stock_gisement.x, s.stock_gisement.y)), "vu": devant, "noeud": null, "foreuse": null, "angle": rng.randf() * TAU, "filon": false})
	# les filons : praticables à pied, mais trop raides ou trop hauts pour les roues
	var nb := 0
	var servis := {} # terrains de départ qui ont déjà leur filon
	for essai in 6000:
		if nb >= s.filons:
			break
		var p := Vector3(rng.randf_range(-zone.x, zone.x) * 0.95, 0, rng.randf_range(-zone.y, zone.y) * 0.95)
		var site := essai / 60 if essai < sites.size() * 60 else -1
		if servis.has(site):
			continue
		if site >= 0:
			p = sites[site] + Vector3(rng.randf_range(-800, 800), 0, rng.randf_range(-800, 800))
		elif nb == 0 and sites.is_empty():
			p = depart + Vector3(rng.randf_range(-700, 700), 0, rng.randf_range(-700, 700))
		if praticable(p, 1) or _grille_mecha.is_point_solid(_noeud(p)) or sur_glace(p):
			continue
		var libre := true
		for g in gisements:
			libre = libre and p.distance_to(g.pos) > 200.0
		if libre and not chemin_mecha(depart if site < 0 else sites[site], p).is_empty():
			p.y = hauteur(p.x, p.z)
			gisements.append({"pos": p, "stock": float(rng.randi_range(s.stock_filon.x, s.stock_filon.y)), "vu": nb == 0 and sites.is_empty(), "noeud": null, "foreuse": null, "angle": rng.randf() * TAU, "filon": true})
			nb += 1
			if site >= 0:
				servis[site] = true

# ------------------------------------------------------------------ génération
## Les bases laissées par les colons : [fiche, position].
var _postes := []

func postes() -> Array:
	if _postes.is_empty() and trajet is DonneesSurface:
		for id: String in trajet.postes:
			var f: DonneesPoste = load("res://donnees/postes/%s.tres" % id)
			_postes.append([f, Vector3(f.place.x * zone.x, 0, f.place.y * zone.y)])
	return _postes

func dans_un_poste(p: Vector3, marge := 0.0) -> bool:
	for q in postes():
		if Vector2(p.x - q[1].x, p.z - q[1].z).length() < q[0].rayon + marge:
			return true
	return false

## Un bâtiment : le sol monte d'un coup pour les machines, les tirs et la caméra, sans changer l'image.
func murer(p: Vector3, large: float, long: float, haut: float) -> void:
	var a := _cellule(p - Vector3(large, 0, long) * 0.5)
	var b := _cellule(p + Vector3(large, 0, long) * 0.5)
	var sol := hauteur(p.x, p.z)
	for x in range(a.x, b.x + 1):
		for z in range(a.y, b.y + 1):
			_h[x * nz + z] = sol + haut
			_grille.set_point_solid(Vector2i(x, z) / _maille)
			_grille_mecha.set_point_solid(Vector2i(x, z) / _maille)

func _bruit(graine: int, frequence: float, octaves := 3) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = graine
	n.frequency = frequence
	n.fractal_octaves = octaves
	return n

func _sculpter(rng: RandomNumberGenerator) -> void:
	var g := rng.randi() % 100000
	var grand := maxf(nx / 448.0, 1.0) if trajet is DonneesSurface else 1.0
	_sc = {"ondul": _bruit(g, 0.011), "mont": _bruit(g + 1, 0.010, 4), "sinueux": _bruit(g + 2, 0.007 / grand, 2), "large": _bruit(g + 3, 0.0021, 2), "grand": grand}
	_h.clear()
	_glace.clear()
	_champs.clear()
	depart = Vector3(-demi.x + 260.0, 0, demi.y * 0.12)
	arrivee = Vector3(demi.x - 260.0, 0, -demi.y * 0.1)
	if trajet is DonneesSurface: # une colonie commence au milieu de sa région
		depart = Vector3(-demi.x * 0.25, 0, demi.y * 0.1)
	var plats := [[depart, 190.0], [arrivee, 170.0]]
	for q in postes():
		plats.append([q[1], q[0].rayon + 15.0])
	var cones: Array = []
	for i in trajet.volcans:
		cones.append([Vector2(rng.randf_range(0.12, 0.88) * nx, rng.randf_range(0.10, 0.62 if grand < 1.5 else 0.9) * nz), rng.randf_range(34.0, 52.0) * lerpf(1.0, 1.5, clampf(grand - 1.0, 0.0, 1.0) * rng.randf()), rng.randf_range(110.0, 170.0)])
	_sc["plats"] = plats
	_sc["cones"] = cones
	# lacs : centre et demi-taille, en part de la carte
	var retrait := lerpf(1.0, 0.55, clampf((grand - 1.0) / 1.5, 0.0, 1.0))
	var lacs := [[0.56, 0.80, 0.21 * retrait, 0.17 * retrait]]
	if grand > 1.5:
		for i in 3:
			lacs.append([[0.17, 0.80, 0.42][i] + rng.randf_range(-0.05, 0.05), [0.30, 0.34, 0.12][i] + rng.randf_range(-0.04, 0.04), rng.randf_range(0.05, 0.085), rng.randf_range(0.045, 0.075)])
	_sc["lacs"] = lacs
	sites.clear()
	if trajet is DonneesSurface and Profil.multi:
		_choisir_sites(g)
		for s in sites:
			plats.append([s, 230.0])
	_sc["pistes"] = _tracer_pistes()
	_choisir_plaines(g)
	_colonnes.resize(nx)
	_ensemble(_sculpter_colonne, nx)
	if annule:
		return
	for c in _colonnes:
		_h.append_array(c[0])
		_glace.append_array(c[1])
		_champs.append_array(c[2])
	_colonnes.clear()
	depart.y = hauteur(depart.x, depart.z)
	arrivee.y = hauteur(arrivee.x, arrivee.z)
	for i in sites.size():
		sites[i].y = hauteur(sites[i].x, sites[i].z)

## À plusieurs, une piste au fond d'un vallon relie chaque terrain de départ à ses voisins : même un char peut aller partout.
## Chaque piste est une suite de points, en cases, qui serpente un peu.
const LARGEUR_PISTE := 5.0
func _tracer_pistes() -> Array:
	var l := []
	var tour := sites.duplicate()
	tour.sort_custom(func(a: Vector3, b: Vector3) -> bool: return atan2(a.x, a.z) < atan2(b.x, b.z))
	for i in tour.size():
		var a := Vector2(tour[i].x + demi.x, tour[i].z + demi.y) / CASE
		var b := Vector2(tour[(i + 1) % tour.size()].x + demi.x, tour[(i + 1) % tour.size()].z + demi.y) / CASE
		var travers := (b - a).normalized().orthogonal()
		var avant := a
		var n := maxi(int(a.distance_to(b) / 14.0), 2)
		for k in range(1, n + 1):
			var u := float(k) / n
			var p: Vector2 = a.lerp(b, u) + travers * (sin(u * TAU) * 9.0 + _sc.sinueux.get_noise_2d(k * 9.0, i * 200.0) * 26.0) * sin(u * PI)
			l.append([avant, p])
			avant = p
	return l

## Un terrain par joueur, à la même distance du centre, loin des bases abandonnées, des lacs et des volcans.
func _choisir_sites(g: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = g + 501
	var tour := rng.randf() * TAU
	for i in NB_SITES:
		var mieux := Vector3.ZERO
		var note := -INF
		for essai in 90:
			var a := tour + deg_to_rad(ANGLES_SITES[i]) + rng.randf_range(-0.2, 0.2)
			var p := Vector3(sin(a) * zone.x, 0, cos(a) * zone.y) * RAYON_SITES * rng.randf_range(0.9, 1.1)
			var ecart := INF
			for q in postes():
				ecart = minf(ecart, Vector2(p.x - q[1].x, p.z - q[1].z).length() - q[0].rayon - 600.0)
			for s in sites:
				ecart = minf(ecart, p.distance_to(s) - ECART_SITES)
			ecart = minf(ecart, p.distance_to(depart) - 700.0)
			var u := Vector2((p.x + demi.x) / CASE, (p.z + demi.y) / CASE)
			for l: Array in _sc.lacs:
				ecart = minf(ecart, (Vector2((u.x / nx - l[0]) / l[2], (u.y / nz - l[1]) / l[3]).length() - 1.7) * 900.0)
			for c: Array in _sc.cones:
				ecart = minf(ecart, (u.distance_to(c[0]) - c[1]) * CASE - 420.0)
			if minf(ecart, 250.0) - essai * 0.5 > note:
				note = minf(ecart, 250.0) - essai * 0.5
				mieux = p
		sites.append(mieux)

## Choisit les plaines : près de l'arrivée et des bases d'abord, puis au hasard, loin des lacs et des volcans.
func _choisir_plaines(g: int) -> void:
	plaines.clear()
	if trajet.plaines <= 0:
		return
	var rng := RandomNumberGenerator.new() # le sien : le reste du monde ne change pas de place
	rng.seed = g + 77
	var ancres := [depart] if sites.is_empty() else sites.duplicate()
	var voulues := trajet.plaines + sites.size()
	for q in postes():
		ancres.append(q[1])
	for essai in voulues * 60:
		if plaines.size() >= voulues:
			break
		var r := rng.randf_range(trajet.taille_plaine.x, trajet.taille_plaine.y) / CASE
		var c := Vector2(rng.randf_range(0.07, 0.93) * nx, rng.randf_range(0.07, 0.93) * nz)
		var pres := plaines.size() < ancres.size() and essai < voulues * 30
		if pres:
			var a: Vector3 = ancres[plaines.size()]
			c = Vector2(a.x + demi.x, a.z + demi.y) / CASE + Vector2.from_angle(rng.randf() * TAU) * r * rng.randf_range(0.35, 0.8)
		var u := c / Vector2(nx, nz)
		var libre := c.x > r * 0.7 and c.y > r * 0.7 and c.x < nx - r * 0.7 and c.y < nz - r * 0.7
		for l: Array in _sc.lacs:
			libre = libre and Vector2((u.x - l[0]) / (l[2] + r / nx * 0.8), (u.y - l[1]) / (l[3] + r / nz * 0.8)).length() > 1.0
		for v: Array in _sc.cones:
			libre = libre and c.distance_to(v[0]) > (r + v[1]) * 0.95
		for p in plaines:
			libre = libre and c.distance_to(p.c) > (r + p.r) * 1.15
		if not libre:
			continue
		var region: float = _sc.large.get_noise_2d(c.x, c.y) if _sc.grand > 1.5 else 0.0
		var y := 52.0 + region * 46.0 + trajet.hauteur_plateau * smoothstep(0.46, 0.26, u.y + region * 0.55)
		plaines.append({"c": c, "r": r, "y": snappedf(34.0 if pres else clampf(y, 30.0, 150.0), PAS), "champs": rng.randf() < trajet.champs, "dir": rng.randi() % 16, "graine": rng.randi() % 10000})
	if trajet.champs > 0.0 and not plaines.is_empty(): # il y en a toujours autour de l'arrivée
		plaines[0].champs = true

## Ce qui couvre la case (x, z) de cette plaine.
func _sol_de_plaine(p: Dictionary, x: int, z: int) -> int:
	var sauvage: int = [0, 1 + 5, 1 + 6][trajet.sauvage]
	if not p.champs:
		return sauvage
	var q: Vector2 = (Vector2(x, z) - p.c).rotated(-p.dir * PI / 16.0)
	var rond := trajet.forme_champs == DonneesTrajet.Forme.CERCLES
	var taille := Vector2(34, 34) if rond else Vector2(38, 21)
	var j := floori(q.y / taille.y)
	q.x += (hash(j * 31 + p.graine) % 100) * 0.01 * taille.x if not rond else 0.0
	var i := floori(q.x / taille.x)
	var tirage := hash(i * 7919 + j * 104729 + p.graine)
	var culture := tirage % 5 # une parcelle sur cinq est en friche
	var ici := Vector2(q.x - i * taille.x, q.y - j * taille.y)
	if rond:
		var d := ici.distance_to(taille * 0.5)
		if d > 15.5 or culture == 4:
			return sauvage
		return 1 + (4 if d < 1.0 else culture) + 7 * ((tirage >> 8) % 16)
	if ici.x < 1.5 or ici.y < 1.5:
		return 1 + 4 + 7 * p.dir
	if culture == 4:
		return sauvage
	return 1 + culture + 7 * ((p.dir + (8 if (tirage >> 8) % 2 == 0 else 0)) % 16)

var _sc := {}        ## bruits et formes utilisés par la sculpture
var _colonnes := []  ## [hauteurs, glace] de chaque colonne, calculées en parallèle

func _sculpter_colonne(x: int) -> void:
	if annule:
		return
	var ondul: FastNoiseLite = _sc.ondul
	var mont: FastNoiseLite = _sc.mont
	var sinueux: FastNoiseLite = _sc.sinueux
	var large: FastNoiseLite = _sc.large
	var vaste: bool = _sc.grand > 1.5
	var haut := PackedFloat32Array()
	haut.resize(nz)
	var gel := PackedByteArray()
	gel.resize(nz)
	var sol := PackedByteArray()
	sol.resize(nz)
	var u := float(x) / nx
	# le fond du canyon serpente d'un bout à l'autre : il est abrité, mais long
	var bord := smoothstep(0.0, 0.12, u) * smoothstep(1.0, 0.88, u)
	var zc := lerpf(depart.z, arrivee.z, u) / CASE + nz * 0.5 + bord * (sinueux.get_noise_1d(x) * nz * 0.42 + sin(u * 21.0) * nz * 0.12)
	var monts := smoothstep(0.03, 0.16, u) * smoothstep(0.97, 0.84, u)
	# on ne garde que ce qui touche cette colonne : le reste ne changerait rien au résultat
	var lacs: Array = _sc.lacs.filter(func(l: Array) -> bool: return absf((u - l[0]) / l[2]) < 2.0)
	var cones: Array = _sc.cones.filter(func(c: Array) -> bool: return absf(x - c[0].x) < c[1] + 1.0)
	var etendues := plaines.filter(func(p: Dictionary) -> bool: return absf(x - p.c.x) < p.r * 1.6)
	var px := x * CASE - demi.x
	var plats: Array = _sc.plats.filter(func(p: Array) -> bool: return absf(px - p[0].x) < p[1] * 1.9 + 1.0)
	var pistes: Array = _sc.pistes.filter(func(p: Array) -> bool: return x > minf(p[0].x, p[1].x) - 24.0 and x < maxf(p[0].x, p[1].x) + 24.0)
	var haut_plateau := trajet.hauteur_plateau
	var haut_monts := trajet.hauteur_montagnes
	var haut_dunes := trajet.dunes
	var terrasses := trajet.terrasses
	var part_bord := 0.35 if vaste else 1.0
	for z in nz:
		var v := float(z) / nz
		var region := large.get_noise_2d(x, z) if vaste else 0.0 # grandes régions : plaines, collines, massifs
		var onduleux := ondul.get_noise_2d(x, z)
		var h := 52.0 + onduleux * 34.0 + region * 46.0
		# plateau au nord, exposé au vent
		var bruit_bord := ondul.get_noise_2d(x * 2 + 500, z * 2) * 0.09
		h += haut_plateau * smoothstep(0.46, 0.26, v + bruit_bord * part_bord + region * 0.55)
		# chaîne de montagnes : infranchissable, sauf par ses cols
		if monts > 0.0:
			var crete := 1.0 - absf(mont.get_noise_2d(x, z)) * 2.4
			if crete > 0.28:
				h += haut_monts * pow(maxf(crete - 0.28, 0.0), 1.7) * monts * (clampf(1.0 + region * 2.6, 0.12, 1.7) if vaste else 1.0)
		# lacs gelés : plats, directs, pleins de crevasses
		var lac := 9.0
		for l in lacs:
			lac = minf(lac, Vector2((u - l[0]) / l[2], (v - l[1]) / l[3]).length() + bruit_bord * 2.0)
		if lac < 1.25:
			h = lerpf(20.0, h, smoothstep(0.92, 1.25, lac))
			if lac < 0.95:
				gel[z] = 1
		elif haut_dunes > 0.0:
			var onde := sin((x * 0.8 + z * 0.35) * 0.19 + onduleux * 5.0)
			h += haut_dunes * (0.5 + 0.5 * onde) * smoothstep(1.25, 1.6, lac)
		if terrasses > 0.0 and lac > 1.25:
			var t := h / terrasses
			h = (floorf(t) + smoothstep(0.30, 0.62, t - floorf(t))) * terrasses
		for c in cones:
			var q: float = Vector2(x - c[0].x, z - c[0].y).length() / c[1]
			if q < 1.0:
				h += c[2] * (pow(1.0 - q, 1.6) if q > 0.2 else pow(0.8, 1.6) - (0.2 - q) * 2.2)
				if q < 0.12:
					gel[z] = 1
		for p in etendues:
			var q: float = Vector2(x - p.c.x, z - p.c.y).length() / p.r
			if q > 1.6:
				continue
			q += ondul.get_noise_2d(x * 0.55 + p.graine, z * 0.55) * 0.45 # un bord irrégulier, comme une vraie plaine
			if q < 1.25 and lac > 1.3:
				var k: float = smoothstep(1.25, 0.86, q) * smoothstep(1.3, 1.9, lac)
				h = lerpf(h, p.y + (0.0 if p.champs else onduleux * 5.0), k)
				if k > 0.985:
					sol[z] = _sol_de_plaine(p, x, z)
		var d := absf(z - zc)
		if d < 25.0: # plus loin, le bruit ne peut pas ramener la case dans le canyon
			d += ondul.get_noise_2d(x * 3, z * 3) * 3.0
		if d < 21.0:
			h = lerpf(26.0 + sinueux.get_noise_2d(x * 2, 90) * 16.0, h, smoothstep(7.5, 20.0, d))
			sol[z] = 0
		if not pistes.is_empty():
			var loin := INF
			for p in pistes:
				if z > minf(p[0].y, p[1].y) - 24.0 and z < maxf(p[0].y, p[1].y) + 24.0:
					var ici := Vector2(x, z)
					loin = minf(loin, ici.distance_to(Geometry2D.get_closest_point_to_segment(ici, p[0], p[1])))
			if loin < 21.0:
				h = lerpf(32.0, h, smoothstep(LARGEUR_PISTE, 20.0, loin))
				if loin < LARGEUR_PISTE + 2.0:
					gel[z] = 0
					sol[z] = 0
		for p in plats:
			var q := Vector2(x * CASE - demi.x - p[0].x, z * CASE - demi.y - p[0].z).length()
			if q < p[1] * 1.9:
				h = lerpf(32.0, h, smoothstep(p[1], p[1] * 1.9, q))
				if q < p[1] * 1.4:
					gel[z] = 0
				if q < p[1] * 1.05: # ni labours ni herbes entre les bâtiments
					sol[z] = 0
		haut[z] = maxf(h, 4.0)
	_colonnes[x] = [haut, gel, sol]

## Compare chaque case à la hauteur moyenne autour d'elle : un creux est abrité, une crête est exposée.
func _calculer_exposition() -> void:
	var somme := PackedFloat32Array()
	somme.resize((nx + 1) * (nz + 1))
	var l := nz + 1
	for x in nx:
		if annule:
			return
		var ligne := 0.0
		for z in nz:
			ligne += _h[x * nz + z]
			somme[(x + 1) * l + z + 1] = somme[x * l + z + 1] + ligne
	_sc["somme"] = somme
	_colonnes.resize(nx)
	_ensemble(_exposer_colonne, nx)
	_expo.clear()
	if annule:
		return
	for c in _colonnes:
		_expo.append_array(c)
	_colonnes.clear()
	_sc.erase("somme")

## Fait n calculs en parallèle, et attend la fin.
func _ensemble(quoi: Callable, n: int) -> void:
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(quoi, n, _fils(), not discret))

func _exposer_colonne(x: int) -> void:
	if annule:
		return
	var somme: PackedFloat32Array = _sc.somme
	var l := nz + 1
	var r := 14
	var a := maxi(x - r, 0) * l
	var b := mini(x + r + 1, nx) * l
	var large := (b - a) / l
	var i := x * nz
	var s := PackedFloat32Array()
	s.resize(nz)
	for z in nz:
		var c := maxi(z - r, 0)
		var d := mini(z + r + 1, nz)
		var y := _h[i + z]
		var moy := (somme[b + d] - somme[a + d] - somme[b + c] + somme[a + c]) / (large * (d - c))
		s[z] = clampf(0.5 + (y - moy) / 34.0 + clampf((y - 60.0) / 160.0, -0.2, 0.5), 0.0, 1.0)
	_colonnes[x] = s

func _preparer_chemins() -> void:
	var gx := nx / _maille
	var gz := nz / _maille
	for g in [_grille, _grille_mecha]:
		g.region = Rect2i(0, 0, gx, gz)
		g.cell_size = Vector2.ONE
		g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		g.update()
	var raide := PackedByteArray()
	raide.resize(gx * gz)
	var bord := ceili(4.0 / _maille)
	_colonnes.resize(gx)
	_ensemble(_mesurer_pentes.bind(bord), gx)
	if annule:
		return
	for x in range(bord, gx - bord):
		var pentes: PackedFloat32Array = _colonnes[x]
		for z in range(bord, gz - bord):
			var p := absf(pentes[z])
			if p > PENTE_MECHA:
				_grille_mecha.set_point_solid(Vector2i(x, z))
			else:
				_grille_mecha.set_point_weight_scale(Vector2i(x, z), 1.0 + p * 0.22)
			if p > PENTE_MAX or pentes[z] < 0.0:
				raide[x * gz + z] = 1
			else:
				_grille.set_point_weight_scale(Vector2i(x, z), 1.0 + p * 0.55)
	_colonnes.clear()
	# marge : un camion est plus large qu'une case
	var marge := [0, 1, -1, gz, -gz, 2, -2, 2 * gz, -2 * gz, gz + 1, gz - 1, 1 - gz, -gz - 1] if _maille == 1 else ([0, 1, -1, gz, -gz] if _maille == 2 else [0]) # maille de 3 : la marge est déjà dans la mesure
	for x in gx:
		for z in gz:
			var pris := x < bord or z < bord or x > gx - bord - 1 or z > gz - bord - 1
			if pris:
				_grille_mecha.set_point_solid(Vector2i(x, z))
			if not pris:
				for d in marge:
					if raide[x * gz + z + d]:
						pris = true
						break
			if pris:
				_grille.set_point_solid(Vector2i(x, z))

## La plus forte pente sous chaque case d'une colonne de la grille des chemins. 99 = lac mortel, négatif = trop près d'une paroi.
func _mesurer_pentes(x: int, bord: int) -> void:
	var gz := nz / _maille
	var s := PackedFloat32Array()
	s.resize(gz)
	_colonnes[x] = s
	if annule or x < bord or x >= nx / _maille - bord:
		return
	var lac_mortel := not trajet.lac_praticable
	for z in range(bord, gz - bord):
		var p := 0.0
		for a in _maille:
			var i := (x * _maille + a) * nz + z * _maille
			for b in _maille:
				p = maxf(p, maxf(absf(_h[i + nz] - _h[i - nz]), absf(_h[i + 1] - _h[i - 1])) * 0.5)
				if lac_mortel and _glace[i] == 1:
					p = 99.0
				i += 1
		if _maille == 3 and p <= PENTE_MAX:
			for a in range(-1, 4):
				var i := (x * _maille + a) * nz + z * _maille - 1
				for b in 5:
					if absf(_h[i + nz] - _h[i - nz]) > PENTE_MAX * 2.0 or absf(_h[i + 1] - _h[i - 1]) > PENTE_MAX * 2.0 or lac_mortel and _glace[i] == 1:
						s[z] = -p - 0.001
						break
					i += 1
				if s[z] < 0.0:
					break
			if s[z] < 0.0:
				continue
		s[z] = p
	_colonnes[x] = s

func _placer_caches(rng: RandomNumberGenerator) -> void:
	for i in trajet.caches:
		var cx := lerpf(-zone.x + 700.0, zone.x - 600.0, (i + 0.5) / trajet.caches)
		for essai in 60:
			# une sur deux en hauteur, une sur deux en bas
			var z := rng.randf_range(-zone.y * 0.85, -zone.y * 0.2) if i % 2 == 0 else rng.randf_range(-zone.y * 0.1, zone.y * 0.8)
			var p := Vector3(cx + rng.randf_range(-190, 190), 0, z)
			if not praticable(p, 3) or dans_un_poste(p, 40.0) or not trajet is DonneesSurface and chemin(depart, p).is_empty():
				continue
			p.y = hauteur(p.x, p.z)
			caches.append({"pos": p, "noeud": null, "angle": rng.randf() * TAU, "pleine": true})
			_boucher(p, 2)
			break

func _placer_crevasses(rng: RandomNumberGenerator) -> void:
	var essais := 0
	while crevasses.size() < trajet.crevasses and essais < 6000:
		essais += 1
		var p := Vector3(rng.randf_range(-zone.x + 560.0, zone.x - 520.0), 0, rng.randf_range(-zone.y * 0.9, zone.y * 0.93))
		var sur_glace := _glace[_case(p)] == 1
		if not sur_glace and rng.randf() < 0.86: # surtout sur le lac
			continue
		if not praticable(p, 1):
			continue
		var libre := true
		for c in crevasses:
			libre = libre and p.distance_to(c.pos) > 105.0
		for c in caches:
			libre = libre and p.distance_to(c.pos) > 90.0
		if not libre:
			continue
		p.y = hauteur(p.x, p.z)
		var angle := rng.randf() * PI
		var rayon := rng.randf_range(26.0, 44.0)
		crevasses.append({"pos": p, "rayon": rayon, "angle": angle, "vue": false, "noeud": null})

func _monter_crevasses() -> void:
	_mat_crevasse.shader = Shader.new()
	_mat_crevasse.shader.code = """shader_type spatial;
render_mode unshaded, shadows_disabled;
void fragment() {
	float bord = abs(UV.x - 0.5) * 2.0;
	ALBEDO = mix(vec3(0.0, 0.002, 0.012), vec3(0.03, 0.25, 0.4), step(0.72, bord + 0.12 * sin(UV.y * 40.0)));
}"""
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for c in crevasses:
		var n := MeshInstance3D.new()
		n.mesh = _maillage_crevasse(rng, c.rayon, c.angle, c.pos)
		n.material_override = _mat_crevasse
		n.position = c.pos
		n.visible = c.vue
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		c.noeud = n

## Ruban en zigzag posé sur le sol.
func _maillage_crevasse(rng: RandomNumberGenerator, rayon: float, angle: float, p: Vector3) -> ArrayMesh:
	var som := PackedVector3Array()
	var uvs := PackedVector2Array()
	var ind := PackedInt32Array()
	var axe := Vector3(sin(angle), 0, cos(angle))
	var cote := axe.rotated(Vector3.UP, PI / 2)
	var n := 9
	for i in n + 1:
		var t := float(i) / n
		var c := axe * (t * 2.0 - 1.0) * rayon + cote * rng.randf_range(-5, 5)
		var l := 7.5 * sin(t * PI) + 0.6
		for s in [-1.0, 1.0]:
			var q: Vector3 = c + cote * l * s
			q.y = snappedf(hauteur(p.x + q.x, p.z + q.z), PAS) + 2.3 - p.y
			som.append(q)
			uvs.append(Vector2(0.5 + 0.5 * s, t))
		if i > 0:
			var k := i * 2
			ind.append_array([k - 2, k - 1, k, k - 1, k + 1, k])
	var tab := []
	tab.resize(Mesh.ARRAY_MAX)
	tab[Mesh.ARRAY_VERTEX] = som
	tab[Mesh.ARRAY_TEX_UV] = uvs
	tab[Mesh.ARRAY_INDEX] = ind
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tab)
	_mat_crevasse.render_priority = 0
	return m

func _placer_rochers(rng: RandomNumberGenerator) -> void:
	var poses := 0
	for essai in trajet.rochers * 6:
		if poses >= trajet.rochers:
			break
		var p := Vector3(rng.randf_range(-demi.x, demi.x) * 0.98, 0, rng.randf_range(-demi.y, demi.y) * 0.96)
		if dans_un_poste(p, 30.0) or p.distance_to(depart) < 330.0 or p.distance_to(arrivee) < 300.0:
			continue
		if not praticable(p, 2) or champ(p) > 0 and (sol_cultive(p) or rng.randf() < 0.8): # une plaine est dégagée
			continue
		var pris := false
		for g in gisements:
			pris = pris or p.distance_to(g.pos) < 95.0
		if pris:
			continue
		p.y = hauteur(p.x, p.z) - 2.0
		var liste := trajet.modeles_rochers
		var modele: String = liste[-1] if _glace[_case(p)] == 1 or rng.randf() < 0.3 else liste[rng.randi() % maxi(liste.size() - 1, 1)]
		var e := rng.randf_range(0.7, 1.35)
		# on ne bouche jamais un passage étroit
		_boucher(p, 2, true)
		if not trajet is DonneesSurface and chemin(depart, arrivee).is_empty(): # un convoi doit toujours pouvoir passer
			_boucher(p, 2, false)
			continue
		_rochers.append({"modele": modele, "pos": p, "angle": rng.randf() * TAU, "echelle": e})
		poses += 1

## Rochers rangés par carré de terrain, pour ne chercher que ceux d'à côté.
const CARRE := 160.0
var _carres := {}

func _ranger_rochers() -> void:
	_carres.clear()
	for i in _rochers.size():
		var c := Vector2i(floori(_rochers[i].pos.x / CARRE), floori(_rochers[i].pos.z / CARRE))
		if not _carres.has(c):
			_carres[c] = PackedInt32Array()
		_carres[c].append(i)

## Numéros des rochers autour d'un point, à moins de 160 unités.
func rochers_pres(p: Vector3) -> PackedInt32Array:
	var l := PackedInt32Array()
	var c := Vector2i(floori(p.x / CARRE), floori(p.z / CARRE))
	for x in range(-1, 2):
		for z in range(-1, 2):
			if _carres.has(c + Vector2i(x, z)):
				l.append_array(_carres[c + Vector2i(x, z)])
	return l

func _boucher(p: Vector3, r: int, oui := true) -> void:
	var c := _noeud(p)
	r = maxi(roundi((r + 0.5) / _maille - 0.5), 0)
	for x in range(-r, r + 1):
		for z in range(-r, r + 1):
			var q := c + Vector2i(x, z)
			if _grille.is_in_boundsv(q):
				_grille.set_point_solid(q, oui)
				_grille_mecha.set_point_solid(q, oui)

func _poser(nom: String, p: Vector3, angle: float, echelle: float) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	var mod := LecteurVox.charger("res://modeles/%s.vox" % nom)
	n.mesh = mod.maillage
	n.material_override = _voxel
	n.position = Vector3(p.x, snappedf(hauteur(p.x, p.z), PAS) + mod.taille.y * 0.42 * echelle, p.z)
	n.rotation.y = angle
	n.scale = Vector3.ONE * echelle
	add_child(n)
	return n

# ------------------------------------------------------------------ maillage en marches
## Une grande carte s'affiche en quatre finesses selon la distance : cases de 8, de 16, de 32, puis de 64 unités.
## Le détail se calcule dans d'autres fils, au fur et à mesure que l'on avance.
const FINESSES := [1, 2, 4, 8]
const LOIN := 3 ## la plus grossière, toujours prête
@export var distance_detail := 1150.0
@export var distance_moyenne := 2700.0
@export var distance_grossiere := 4600.0

var _progressif := false       ## faux sur les petites cartes : tout est affiché en détail
var _blocs: Array[Dictionary] = [] ## {centre, noeuds: un par finesse, veut, montre}
var _bz := 0
var _fins := {}                ## blocs affichés plus finement que LOIN
var _horizon: Array = []       ## terrain très grossier autour de la carte : le monde ne s'arrête pas au bord
var _verrou := Mutex.new()
var _prets: Array = []         ## maillages calculés, à afficher : [bloc, finesse, tableaux]
var _en_cours := 0
var _taches: Array[int] = []
var _tour := 0.0

func _calculer_maillage() -> void:
	var bx := ceili(float(nx) / BLOC)
	_bz = ceili(float(nz) / BLOC)
	_progressif = nx > 700
	_tableaux.resize(bx * _bz)
	_ensemble(_calculer_bloc, bx * _bz)
	if _progressif and not annule:
		_horizon = _tailler_horizon()

func _calculer_bloc(num: int) -> void:
	if annule:
		return
	var d := _centre_bloc(num).distance_to(Vector3(depart.x, 0, depart.z))
	_tableaux[num] = [_tailler(num, 0) if not _progressif or d < 700.0 else null, _tailler(num, 2) if _progressif and d < 3400.0 else null, _tailler(num, LOIN) if _progressif else null]

func _centre_bloc(num: int) -> Vector3:
	return Vector3(((num / _bz) + 0.5) * BLOC * CASE - demi.x, 0, ((num % _bz) + 0.5) * BLOC * CASE - demi.y)

func _afficher_maillage() -> void:
	for num in _tableaux.size():
		_blocs.append({"centre": _centre_bloc(num), "noeuds": [null, null, null, null], "veut": 0, "montre": -1})
		if _tableaux[num][2]:
			_monter_bloc(num, LOIN, _tableaux[num][2])
		if _tableaux[num][1]:
			_monter_bloc(num, 2, _tableaux[num][1])
		if _tableaux[num][0]:
			_monter_bloc(num, 0, _tableaux[num][0])
	if _progressif:
		_grouper_le_loin()
	_tableaux.clear()
	if not _horizon.is_empty():
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _horizon)
		var n := MeshInstance3D.new()
		n.mesh = m
		n.material_override = matiere
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		_horizon = []

static func _en_maillage(tab: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tab)
	return m

func _monter_bloc(num: int, finesse: int, tab: Array) -> void:
	var n := MeshInstance3D.new()
	n.mesh = _en_maillage(tab)
	n.material_override = matiere
	if finesse >= 2:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	_blocs[num].noeuds[finesse] = n
	_montrer(num, finesse)

## Au loin, seize blocs sont dessinés d'un seul coup : la carte graphique reçoit bien moins d'ordres, pour la même image.
## Dès qu'un bloc du groupe s'affiche plus finement, le groupe laisse la place à ses blocs.
const GROUPE := 4
var _groupes := {}             ## numéro du groupe -> {noeud, blocs, fins}

func _groupe(num: int) -> int:
	return (num / _bz / GROUPE) * 1000 + (num % _bz) / GROUPE

func _grouper_le_loin() -> void:
	for num in _tableaux.size():
		_groupes.get_or_add(_groupe(num), {"noeud": null, "blocs": [], "fins": 0}).blocs.append(num)
	for g: Dictionary in _groupes.values():
		var tab := []
		tab.resize(Mesh.ARRAY_MAX)
		var som := PackedVector3Array()
		var nor := PackedVector3Array()
		var cou := PackedColorArray()
		var uvs := PackedVector2Array()
		var ind := PackedInt32Array()
		for num: int in g.blocs:
			var t: Array = _tableaux[num][2]
			var k := som.size()
			som.append_array(t[Mesh.ARRAY_VERTEX])
			nor.append_array(t[Mesh.ARRAY_NORMAL])
			cou.append_array(t[Mesh.ARRAY_COLOR])
			uvs.append_array(t[Mesh.ARRAY_TEX_UV])
			for i: int in t[Mesh.ARRAY_INDEX]:
				ind.append(i + k)
			if _blocs[num].montre != LOIN:
				g.fins += 1
		tab[Mesh.ARRAY_VERTEX] = som
		tab[Mesh.ARRAY_NORMAL] = nor
		tab[Mesh.ARRAY_COLOR] = cou
		tab[Mesh.ARRAY_TEX_UV] = uvs
		tab[Mesh.ARRAY_INDEX] = ind
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tab)
		var n := MeshInstance3D.new()
		n.mesh = m
		n.material_override = matiere
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		g.noeud = n
		_accorder(g)

func _accorder(g: Dictionary) -> void:
	g.noeud.visible = g.fins == 0
	for num: int in g.blocs:
		if _blocs[num].montre == LOIN and _blocs[num].noeuds[LOIN]:
			_blocs[num].noeuds[LOIN].visible = g.fins > 0

## Un seul niveau visible à la fois.
func _montrer(num: int, finesse: int) -> void:
	var b := _blocs[num]
	var g: Variant = _groupes.get(_groupe(num))
	if g:
		var fins: int = g.fins
		g.fins += int(finesse != LOIN) - int(b.montre != LOIN)
		b.montre = finesse
		if (fins == 0) != (g.fins == 0):
			_accorder(g)
	for k in FINESSES.size():
		if b.noeuds[k]:
			b.noeuds[k].visible = k == finesse and (k != LOIN or g == null or g.fins > 0)
	b.montre = finesse
	if finesse == LOIN:
		_fins.erase(num)
	else:
		_fins[num] = true

func _process(delta: float) -> void:
	if _blocs.is_empty():
		return
	if not _progressif:
		_creuser_en_attente()
		for num: int in _a_refaire:
			_blocs[num].noeuds[0].mesh = _en_maillage(_tailler(num, 0))
		_a_refaire.clear()
		return
	for k in 3: # quelques blocs par image, pour ne jamais faire saccader
		_verrou.lock()
		var pret_a: Variant = _prets.pop_front() if not _prets.is_empty() else null
		_verrou.unlock()
		if pret_a == null:
			break
		_en_cours -= 1
		var b := _blocs[pret_a[0]]
		if b.noeuds[pret_a[1]] == null:
			_monter_bloc(pret_a[0], pret_a[1], pret_a[2])
		elif pret_a[3]: # le sol a changé
			b.noeuds[pret_a[1]].mesh = _en_maillage(pret_a[2])
	_taches = _taches.filter(func(t: int) -> bool:
		if WorkerThreadPool.is_task_completed(t):
			WorkerThreadPool.wait_for_task_completion(t)
			return false
		return true)
	if not _a_creuser.is_empty() or _tout_effacer: # personne ne doit lire le sol pendant qu'on le creuse
		if _taches.is_empty():
			_creuser_en_attente()
		return
	_refaire_les_blocs()
	_tour -= delta
	if _tour > 0.0:
		return
	_tour = 0.15
	var cam := get_viewport().get_camera_3d()
	if cam:
		_choisir_finesses(cam.global_position)

func _choisir_finesses(oeil: Vector3) -> void:
	var attente := []
	var part: float = Video.niveau().distance # réglages vidéo : le détail s'arrête plus près
	var detail := distance_detail * part
	var moyenne := distance_moyenne * part
	var grossiere := distance_grossiere * part
	var haut := maxf(oeil.y - 300.0, 0.0)
	var cote := BLOC * CASE
	var tour := ceili((grossiere + 200.0) / cote) + 1
	var cx := floori((oeil.x + demi.x) / cote)
	var cz := floori((oeil.z + demi.y) / cote)
	var autour := {} # seulement les blocs proches, et ceux qu'il faut encore rendre grossiers
	for x in range(maxi(cx - tour, 0), mini(cx + tour + 1, ceili(float(nx) / BLOC))):
		for z in range(maxi(cz - tour, 0), mini(cz + tour + 1, _bz)):
			autour[x * _bz + z] = true
	autour.merge(_fins)
	var seuils := [detail, moyenne, grossiere]
	for num: int in autour:
		var b := _blocs[num]
		var d := Vector3(oeil.x - b.centre.x, haut, oeil.z - b.centre.z).length()
		var f := 0 if d < detail else (1 if d < moyenne else (2 if d < grossiere else LOIN))
		if b.montre == f - 1 and d < seuils[f - 1] + 200.0:
			f = b.montre # on ne change pas d'avis pour quelques mètres
		b.veut = f
		if b.montre != f:
			if b.noeuds[f]:
				_montrer(num, f)
			else:
				attente.append([d, num, f])
		for k in 2: # le détail d'un coin quitté depuis longtemps
			if d > seuils[k] + 1500.0 and b.noeuds[k] and b.montre != k:
				b.noeuds[k].queue_free()
				b.noeuds[k] = null
	attente.sort_custom(func(a: Array, c: Array) -> bool: return a[0] < c[0])
	for a in attente:
		if _en_cours >= 14:
			break
		if _blocs[a[1]].get("calcul", -1) == a[2]:
			continue
		_blocs[a[1]]["calcul"] = a[2]
		_en_cours += 1
		_taches.append(WorkerThreadPool.add_task(_tailler_en_fond.bind(a[1], a[2])))

func _tailler_en_fond(num: int, finesse: int, refait := false) -> void:
	var tab := _tailler(num, finesse)
	_verrou.lock()
	_prets.append([num, finesse, tab, refait])
	_blocs[num]["calcul"] = -1
	_verrou.unlock()

func _exit_tree() -> void:
	for t in _taches:
		WorkerThreadPool.wait_for_task_completion(t)
	_taches.clear()

## Les triangles d'un bloc. Chaque case est une colonne : un dessus, et des parois vers ses voisines plus basses.
func _tailler(num: int, finesse: int) -> Array:
	var pas: int = FINESSES[finesse]
	var cote := CASE * pas
	var x0 := (num / _bz) * BLOC
	var z0 := (num % _bz) * BLOC
	var x1 := mini(x0 + BLOC, nx)
	var z1 := mini(z0 + BLOC, nz)
	var som := PackedVector3Array()
	var nor := PackedVector3Array()
	var cou := PackedColorArray()
	var uvs := PackedVector2Array()
	var ind := PackedInt32Array()
	var neige := [trajet.sol_1, trajet.sol_2, trajet.sol_3]
	var labours := _couleurs_plaine()
	var marque := not _brule.is_empty()
	var c0 := pas / 2 # la case du milieu donne la hauteur de la grosse case
	for x in range(x0, x1, pas):
		for z in range(z0, z1, pas):
			var i := mini(x + c0, nx - 1) * nz + mini(z + c0, nz - 1)
			var y := snappedf(_h[i], PAS)
			var px := x * CASE - demi.x
			var pz := z * CASE - demi.y
			var voisins := [
				snappedf(_h[i + nz * pas], PAS) if x + c0 + pas < nx else 0.0, snappedf(_h[i - nz * pas], PAS) if x + c0 - pas >= 0 else 0.0,
				snappedf(_h[i + pas], PAS) if z + c0 + pas < nz else 0.0, snappedf(_h[i - pas], PAS) if z + c0 - pas >= 0 else 0.0]
			var glace := _glace[i] == 1
			var teinte: Color = trajet.lac if glace else neige[clampi(int(_expo[i] * 3.0), 0, 2)]
			var genre := Vector2(1.0 if glace else 0.0, 0.0)
			if _champs[i] > 0 and not glace:
				var sorte := (_champs[i] - 1) % 7
				teinte = labours[sorte]
				genre = Vector2([0.2, 0.2, 0.2, 0.2, 0.0, 0.35, 0.0][sorte], ((_champs[i] - 1) / 7) * PI / 16.0)
			var noir := _brule[i] / 255.0 if marque else 0.0
			if noir > 0.0:
				var terre := trajet.roche_1.lerp(TERRE, 0.6).lerp(CENDRE, 0.4 + (hash(i) % 5) * 0.09) # au fond, la terre retournée ; autour, la cendre
				var ecart: float = _h[i] - _avant[i][0] if _avant.has(i) else 0.0
				if ecart > 0.5: # le bourrelet : ce que l'explosion a rejeté
					terre = trajet.roche_1.lerp(TERRE, 0.7).lightened(0.05 * (hash(i) % 4))
				teinte = teinte.lerp(terre if absf(ecart) > 0.5 else CENDRE, noir * 0.8)
				if noir > 0.3:
					genre = Vector2.ZERO
			for v in voisins: # le pied des parois est dans l'ombre
				if v > y:
					teinte = teinte.darkened(minf((v - y) * 0.012 / pas, 0.16))
			var k := som.size()
			som.append_array([Vector3(px, y, pz), Vector3(px + cote, y, pz), Vector3(px + cote, y, pz + cote), Vector3(px, y, pz + cote)])
			for j in 4:
				nor.append(Vector3.UP)
				cou.append(teinte)
				uvs.append(genre)
			ind.append_array([k, k + 1, k + 2, k, k + 2, k + 3])
			for c in 4:
				var bas: float = voisins[c]
				if _progressif and (c == 0 and x + pas >= x1 or c == 1 and x == x0 or c == 2 and z + pas >= z1 or c == 3 and z == z0):
					bas = minf(bas, y) - 8.0 * pas - 12.0 # jupe : elle cache les jours entre deux finesses
				if bas >= y:
					continue
				var a: Vector3
				var b: Vector3
				match c:
					0: a = Vector3(px + cote, y, pz + cote); b = Vector3(px + cote, y, pz)
					1: a = Vector3(px, y, pz); b = Vector3(px, y, pz + cote)
					2: a = Vector3(px, y, pz + cote); b = Vector3(px + cote, y, pz + cote)
					3: a = Vector3(px + cote, y, pz); b = Vector3(px, y, pz)
				var saut: float = (y - voisins[c]) / pas
				var roche := trajet.roche_1 if saut <= PAS else (trajet.roche_2 if saut <= PAS * 2.0 else trajet.roche_3)
				if noir > 0.0:
					roche = roche.lerp(CENDRE, noir * 0.45)
				k = som.size()
				som.append_array([a, b, Vector3(b.x, bas, b.z), Vector3(a.x, bas, a.z)])
				for j in 4:
					nor.append([Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD][c])
					cou.append(roche)
					uvs.append(Vector2.ZERO)
				ind.append_array([k, k + 1, k + 2, k, k + 2, k + 3])
	var tab := []
	tab.resize(Mesh.ARRAY_MAX)
	tab[Mesh.ARRAY_VERTEX] = som
	tab[Mesh.ARRAY_NORMAL] = nor
	tab[Mesh.ARRAY_COLOR] = cou
	tab[Mesh.ARRAY_TEX_UV] = uvs
	tab[Mesh.ARRAY_INDEX] = ind
	return tab

# ------------------------------------------------------------------ cratères
## Ajoute un cratère. Il se creuse dès que les calculs en cours sont finis, quelques images plus tard.
func creuser(p: Vector3, rayon: float) -> void:
	if absf(rayon) < CASE or absf(p.x) > demi.x - 80.0 or absf(p.z) > demi.y - 80.0:
		return
	_a_creuser.append(Vector3(p.x, p.z, rayon))
	for i in range(0, crateres.size(), 3): # une bombe au même endroit ne change rien de plus
		if signf(crateres[i + 2]) == signf(rayon) and absf(crateres[i + 2]) >= absf(rayon) and Vector2(crateres[i] - p.x, crateres[i + 1] - p.z).length() < absf(rayon) * 0.25:
			return
	crateres.append_array([p.x, p.z, rayon])
	nouveaux = true
	if crateres.size() > CRATERES_MAX * 3:
		crateres = crateres.slice(3)

## Remplace tous les cratères par ceux-ci : ceux de la sauvegarde, ou ceux du monde d'un autre joueur.
func refaire_crateres(l: PackedFloat32Array) -> void:
	_tout_effacer = not _avant.is_empty()
	_a_creuser.clear()
	crateres.clear()
	for i in range(0, mini(l.size() - l.size() % 3, CRATERES_MAX * 3), 3):
		if is_finite(l[i]) and is_finite(l[i + 1]) and is_finite(l[i + 2]):
			creuser(Vector3(l[i], 0, l[i + 1]), clampf(l[i + 2], -160.0, 160.0))

func _creuser_en_attente() -> void:
	if _tout_effacer:
		_tout_effacer = false
		for i: int in _avant:
			_h[i] = _avant[i][0]
			_champs[i] = _avant[i][1]
			_brule[i] = 0
			_salir(i / nz, i % nz)
		_avant.clear()
	var debut := Time.get_ticks_usec()
	while not _a_creuser.is_empty() and Time.get_ticks_usec() - debut < 6000:
		var c: Vector3 = _a_creuser.pop_front()
		_entailler(c.x, c.y, c.z)

func _salir(x: int, z: int) -> void:
	for d in [[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1]]:
		_a_refaire[clampi((x + d[0]) / BLOC, 0, _blocs.size() / _bz - 1) * _bz + clampi((z + d[1]) / BLOC, 0, _bz - 1)] = true

## Une cuvette, un bourrelet autour, et des traînées de cendre. Tout part du sol d'origine : deux cratères qui se touchent ne creusent pas sans fin.
func _entailler(px: float, pz: float, rayon: float) -> void:
	if _brule.is_empty():
		_brule.resize(nx * nz)
	var r := absf(rayon) / CASE
	var fond := clampf(absf(rayon) * 0.36, 4.0, 30.0)
	var levre := clampf(absf(rayon) * 0.1, 0.0, 7.0)
	var cx := (px + demi.x) / CASE - 0.5
	var cz := (pz + demi.y) / CASE - 0.5
	var loin := ceili(r * 2.1) + 1
	var graine := hash(Vector2i(int(px), int(pz)))
	for x in range(maxi(int(cx) - loin, 2), mini(int(cx) + loin + 2, nx - 2)):
		for z in range(maxi(int(cz) - loin, 2), mini(int(cz) + loin + 2, nz - 2)):
			var d := Vector2(x - cx, z - cz)
			var q := d.length() / r
			var rayons := absf(sin(d.angle() * 4.5 + graine % 7) * 0.6 + sin(d.angle() * 11.0 + graine % 5) * 0.4) # les projections partent en étoile
			q *= 1.0 + (hash(Vector2i(x, z)) % 100 - 50) * 0.0022
			var noir := (1.0 - 0.25 * q if q < 1.0 else maxf(0.75 - (q - 1.0) * lerpf(1.7, 0.72, rayons), 0.0)) * (1.0 if rayon > 0.0 else 0.8)
			if noir <= 0.02:
				continue
			var i := x * nz + z
			if not _avant.has(i):
				_avant[i] = [_h[i], _champs[i]]
			var origine: float = _avant[i][0]
			if rayon > 0.0:
				if q < 1.0:
					_h[i] = maxf(minf(_h[i], origine - fond * (1.0 - q * q)), 2.0)
				elif q < 1.45 and _h[i] >= origine - 0.01:
					_h[i] = maxf(_h[i], origine + levre * (1.0 - (q - 1.0) / 0.45))
			if q < 1.4:
				_champs[i] = 0
			_brule[i] = maxi(_brule[i], int(noir * 255.0))
			_salir(x, z)
	if rayon > 0.0:
		_revoir_les_pentes(Vector2i(int(cx), int(cz)), ceili(r * 1.5))

## Un bord trop raide arrête les roues : la recherche de chemin le contourne.
func _revoir_les_pentes(c: Vector2i, r: int) -> void:
	for x in range((c.x - r) / _maille, (c.x + r) / _maille + 1):
		for z in range((c.y - r) / _maille, (c.y + r) / _maille + 1):
			var g := Vector2i(x, z)
			if not _grille.is_in_boundsv(g):
				continue
			var i := (x * _maille + _maille / 2) * nz + z * _maille + _maille / 2
			if i < nz or i >= _h.size() - nz:
				continue
			var p := maxf(absf(_h[i + nz] - _h[i - nz]), absf(_h[i + 1] - _h[i - 1])) * 0.5
			if p > PENTE_MECHA:
				_grille_mecha.set_point_solid(g)
			if p > PENTE_MAX:
				_grille.set_point_solid(g)

## Recalcule l'image des blocs touchés, celle qu'on voit d'abord. De loin, un cratère ne se voit pas.
func _refaire_les_blocs() -> void:
	for num: int in _a_refaire.keys():
		if _en_cours >= 14:
			return
		var b := _blocs[num]
		if b.get("calcul", -1) != -1:
			continue
		_a_refaire.erase(num)
		for k in 3:
			if b.noeuds[k] and k != b.montre:
				b.noeuds[k].queue_free()
				b.noeuds[k] = null
		if b.montre >= 0 and b.montre < LOIN and b.noeuds[b.montre]:
			b["calcul"] = b.montre
			_en_cours += 1
			_taches.append(WorkerThreadPool.add_task(_tailler_en_fond.bind(num, b.montre, true)))

## Les cratères les plus proches, pour le décor posé par la carte graphique : x, z, rayon.
func trous_pres(p: Vector3, n: int) -> PackedVector3Array:
	var l := []
	for i in range(0, crateres.size(), 3):
		var d := Vector2(crateres[i] - p.x, crateres[i + 1] - p.z).length_squared()
		if d < 1.0e6:
			l.append([d, Vector3(crateres[i], crateres[i + 1], absf(crateres[i + 2]))])
	if l.size() > n:
		l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		l.resize(n)
	return PackedVector3Array(l.map(func(a: Array) -> Vector3: return a[1]))

## Le paysage au-delà du terrain, en cases de 128 unités. On ne peut pas y aller : il ferme l'horizon.
const LARGEUR_HORIZON := 34
func _tailler_horizon() -> Array:
	var pas := 16
	var gx := nx / pas
	var gz := nz / pas
	var l := LARGEUR_HORIZON
	var haut := PackedFloat32Array()
	var lz := gz + l * 2 + 2
	haut.resize((gx + l * 2 + 2) * lz)
	for x in range(-l - 1, gx + l + 1):
		for z in range(-l - 1, gz + l + 1):
			var cx := x * pas + pas / 2
			var cz := z * pas + pas / 2
			var bx := clampi(cx, 0, nx - 1)
			var bz := clampi(cz, 0, nz - 1)
			var d := Vector2(cx - bx, cz - bz).length() / 90.0
			var crete := maxf(1.0 - absf(_sc.mont.get_noise_2d(cx, cz)) * 2.4 - 0.28, 0.0)
			var y: float = 52.0 + _sc.ondul.get_noise_2d(cx, cz) * 34.0 + _sc.large.get_noise_2d(cx, cz) * 46.0 + trajet.hauteur_montagnes * 1.4 * pow(crete, 1.7)
			haut[(x + l + 1) * lz + z + l + 1] = snappedf(maxf(lerpf(_h[bx * nz + bz] - 6.0, y, smoothstep(0.0, 1.0, d)), 4.0), PAS)
	var som := PackedVector3Array()
	var nor := PackedVector3Array()
	var cou := PackedColorArray()
	var uvs := PackedVector2Array()
	var ind := PackedInt32Array()
	var cote := pas * CASE
	var tons := [trajet.sol_1, trajet.sol_2, trajet.sol_3]
	for x in range(-l, gx + l):
		for z in range(-l, gz + l):
			if x >= 0 and x < gx and z >= 0 and z < gz:
				continue
			var i := (x + l + 1) * lz + z + l + 1
			var y := haut[i]
			var px := x * cote - demi.x
			var pz := z * cote - demi.y
			var teinte: Color = tons[clampi(int((y - 30.0) / 34.0), 0, 2)]
			var faces := [[Vector3.UP, Vector3(px, y, pz), Vector3(px + cote, y, pz), Vector3(px + cote, y, pz + cote), Vector3(px, y, pz + cote)]]
			for c in 4:
				var bas: float = haut[i + [lz, -lz, 1, -1][c]]
				if bas >= y:
					continue
				var a: Vector3 = [Vector3(px + cote, y, pz + cote), Vector3(px, y, pz), Vector3(px, y, pz + cote), Vector3(px + cote, y, pz)][c]
				var b: Vector3 = [Vector3(px + cote, y, pz), Vector3(px, y, pz + cote), Vector3(px + cote, y, pz + cote), Vector3(px, y, pz)][c]
				faces.append([[Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD][c], a, b, Vector3(b.x, bas, b.z), Vector3(a.x, bas, a.z)])
			for f in faces:
				var k := som.size()
				for j in 4:
					som.append(f[j + 1])
					nor.append(f[0])
					cou.append(teinte if f[0] == Vector3.UP else trajet.roche_2)
					uvs.append(Vector2.ZERO)
				ind.append_array([k, k + 1, k + 2, k, k + 2, k + 3])
	var tab := []
	tab.resize(Mesh.ARRAY_MAX)
	tab[Mesh.ARRAY_VERTEX] = som
	tab[Mesh.ARRAY_NORMAL] = nor
	tab[Mesh.ARRAY_COLOR] = cou
	tab[Mesh.ARRAY_TEX_UV] = uvs
	tab[Mesh.ARRAY_INDEX] = ind
	return tab

# ------------------------------------------------------------------ questions posées par le reste du jeu
## Case de la grille des chemins sous un point.
func _noeud(p: Vector3) -> Vector2i:
	return _cellule(p) / _maille

func _cellule(p: Vector3) -> Vector2i:
	return Vector2i(clampi(int((p.x + demi.x) / CASE), 0, nx - 1), clampi(int((p.z + demi.y) / CASE), 0, nz - 1))

func _case(p: Vector3) -> int:
	var c := _cellule(p)
	return c.x * nz + c.y

func hauteur(x: float, z: float) -> float:
	var fx := clampf((x + demi.x) / CASE - 0.5, 0.0, nx - 1.001)
	var fz := clampf((z + demi.y) / CASE - 0.5, 0.0, nz - 1.001)
	var i := int(fx) * nz + int(fz)
	var a := fx - int(fx)
	var b := fz - int(fz)
	return lerpf(lerpf(_h[i], _h[i + 1], b), lerpf(_h[i + nz], _h[i + nz + 1], b), a)

## 0 = à l'abri au fond d'un creux, 1 = en plein vent sur une crête.
func exposition(p: Vector3) -> float:
	return _expo[_case(p)]

## Ce qui pousse ici (voir _champs). 0 = rien.
func champ(p: Vector3) -> int:
	return _champs[_case(p)]

func sol_cultive(p: Vector3) -> bool:
	var c := _champs[_case(p)]
	return c > 0 and (c - 1) % 7 < 5

## Couleur du sol sous chaque culture, puis chemin, dalles et prairie.
func _couleurs_plaine() -> Array[Color]:
	var l: Array[Color] = []
	for i in 4: # entre les plants, on voit la terre
		l.append(trajet.chemin.lerp(trajet.cultures[i], 0.45) if i < trajet.cultures.size() else trajet.chemin)
	l.append(trajet.chemin)
	l.append(trajet.couleur_sauvage)
	l.append(trajet.couleur_sauvage)
	return l

func sur_glace(p: Vector3) -> bool:
	return _glace[_case(p)] == 1

## Peut-on rouler de a vers b ? (sert à la conduite directe)
func accessible(a: Vector3, b: Vector3) -> bool:
	if absf(b.x) > demi.x - 40.0 or absf(b.z) > demi.y - 40.0:
		return false
	if not trajet.lac_praticable and sur_glace(b):
		return false
	var d := maxf(Vector2(b.x - a.x, b.z - a.z).length(), 1.0)
	return (hauteur(b.x, b.z) - hauteur(a.x, a.z)) / d < 0.85

func praticable(p: Vector3, marge := 0) -> bool:
	var c := _noeud(p)
	marge = ceili(float(marge) / _maille)
	for x in range(-marge, marge + 1):
		for z in range(-marge, marge + 1):
			var q := c + Vector2i(x, z)
			if not _grille.is_in_boundsv(q) or _grille.is_point_solid(q):
				return false
	return true

## Case praticable la plus proche d'un point (un clic sur une falaise reste utile).
func plus_proche_praticable(p: Vector3, grille := _grille) -> Vector2i:
	var c := _noeud(p)
	for r in 26:
		var mieux := Vector2i(-1, -1)
		var dmin := INF
		for x in range(-r, r + 1):
			for z in range(-r, r + 1):
				if maxi(absi(x), absi(z)) != r:
					continue
				var q := c + Vector2i(x, z)
				if grille.is_in_boundsv(q) and not grille.is_point_solid(q) and Vector2(x, z).length() < dmin:
					dmin = Vector2(x, z).length()
					mieux = q
		if mieux.x >= 0:
			return mieux
	return c

## Itinéraire qui évite falaises, rochers et crevasses repérées. Vide si aucun passage.
func chemin_mecha(a: Vector3, b: Vector3) -> PackedVector3Array:
	return chemin(a, b, _grille_mecha)

func chemin(a: Vector3, b: Vector3, grille := _grille) -> PackedVector3Array:
	var pts := PackedVector3Array()
	var brut := grille.get_id_path(plus_proche_praticable(a, grille), plus_proche_praticable(b, grille))
	for i in brut.size():
		if i % 3 == 0 or i == brut.size() - 1: # un point sur trois suffit
			var x := (brut[i].x + 0.5) * CASE * _maille - demi.x
			var z := (brut[i].y + 0.5) * CASE * _maille - demi.y
			pts.append(Vector3(x, hauteur(x, z), z))
	return pts

func reveler(c: Dictionary) -> void:
	if c.vue:
		return
	c.vue = true
	c.noeud.visible = true
	var axe := Vector3(sin(c.angle), 0, cos(c.angle))
	for k in range(-3, 4):
		_penaliser(c.pos + axe * c.rayon * k / 3.0)

func _penaliser(p: Vector3) -> void:
	var o := _noeud(p)
	for x in range(-3, 4):
		for z in range(-3, 4):
			var q := o + Vector2i(x, z)
			if _grille.is_in_boundsv(q) and not _grille.is_point_solid(q):
				_grille.set_point_weight_scale(q, 40.0) # on contourne, sauf s'il n'y a pas d'autre passage

## Un point est-il sur la crevasse ?
func dans_crevasse(p: Vector3, c: Dictionary) -> bool:
	var d: Vector3 = p - c.pos
	d.y = 0
	if d.length() > c.rayon:
		return false
	var axe := Vector3(sin(c.angle), 0, cos(c.angle))
	return (d - axe * d.dot(axe)).length() < 10.0

## Où un rayon de la caméra touche-t-il le sol ?
func impact(o: Vector3, v: Vector3) -> Vector3:
	if v.y > -0.02:
		v.y = -0.02
	var t := maxf((o.y - 300.0) / -v.y, 0.0)
	var pas := 10.0
	for i in 400:
		var p := o + v * t
		if p.y <= hauteur(p.x, p.z):
			for k in 5: # on affine
				pas *= 0.5
				t += -pas if (o + v * t).y <= hauteur((o + v * t).x, (o + v * t).z) else pas
			return o + v * t
		t += pas
	return o + v * (o.y / -v.y)
