## Chef d'orchestre d'une partie : crée la carte et les flottes, lance les assauts, décide de la victoire.
class_name Partie
extends Node3D

signal message(texte: String, couleur: Color)
signal terminee(victoire: bool)
signal flotte_changee

@onready var rendu: Rendu = $Rendu
@onready var terrain: Terrain = $Terrain
@onready var effets: Effets = $Effets
@onready var projectiles: Projectiles = $Projectiles
@onready var camera: CameraTactique = $Camera
@onready var commandes: Commandes = $Commandes
@onready var interface: Interface = $Interface

var secteur: DonneesSecteur
var solo := false
var fini := false
var temps := 0.0
var ferraille := 0
var victimes := 0
## flottes[0] = joueur, flottes[1] = ennemis.
var flottes: Array = [[], []]
## Jeu à plusieurs : vaisseaux des équipiers. On ne les vise pas, et nos tirs ne les touchent pas.
var amis: Array[Vaisseau] = []
var nids: Array[Vaisseau] = []
var boss: Vaisseau
var boss_appele := false

# améliorations achetées
var niveaux := {}
var bonus_degats := 1.0
var bonus_coque := 1.0
var bonus_bouclier := 1.0
var bonus_vitesse := 1.0
var bonus_portee := 1.0

## Vaisseau en train de descendre ou resté au sol.
var descendu: Vaisseau
var planete := {} ## celle où l'on descend : voir terrain.gd
var en_descente := false
var _fil: Thread
var prochain_assaut := 60.0
var numero_assaut := 0
var _detection := 0.0
var _alerte := 0.0

func _ready() -> void:
	Jeu.orbite = self
	secteur = Jeu.secteur
	solo = Jeu.mode_solo
	projectiles.partie = self
	effets.camera = camera
	Sons.milieu(false)
	camera.rendu = rendu
	camera.limite = secteur.taille * 0.5
	terrain.generer(secteur)
	rendu.fond.set_shader_parameter("couleur_1", secteur.couleur_nebuleuse_1)
	rendu.fond.set_shader_parameter("couleur_2", secteur.couleur_nebuleuse_2)
	ferraille = secteur.ferraille_depart
	prochain_assaut = secteur.delai_premier_assaut

	var depart := terrain.station_pos + Vector3(190, 0, -190)
	var liste := secteur.flotte_solo if solo else secteur.flotte_flottille
	var places := formation(liste, depart, -PI / 4.0)
	for i in liste.size():
		var v := ajouter(liste[i], Vaisseau.JOUEUR, places[i], -PI / 4.0)
		v.arriver_en_saut()
	for p in terrain.positions_nids:
		var n := ajouter(secteur.nid, Vaisseau.ENNEMI, p, randf() * TAU)
		nids.append(n)
		for i in secteur.garnison.size():
			var a := TAU * i / secteur.garnison.size()
			var g := ajouter(secteur.garnison[i], Vaisseau.ENNEMI, p + Vector3(sin(a), randf_range(-0.4, 0.4), cos(a)) * randf_range(130, 240), a)
			g.role = Vaisseau.Role.GARDE
	_detecter()
	camera.aller_a(depart, true)
	camera.zoomer(620.0, true)
	camera._placer(0.0)
	commandes.installer(self)
	interface.installer(self)
	commandes.selectionner(flottes[0])
	message.emit.call_deferred("%s : détruis les %d nids vorash" % [secteur.nom, nids.size()], Jeu.ACCENT)

# ------------------------------------------------------------------ vaisseaux
func ajouter(f: DonneesVaisseau, camp: int, pos: Vector3, angle: float) -> Vaisseau:
	var v := Vaisseau.new()
	add_child(v)
	v.installer(self, f, camp, pos, angle)
	flottes[camp].append(v)
	v.detruit.connect(_sur_destruction)
	if camp == Vaisseau.JOUEUR:
		_appliquer_bonus(v, true)
	return v

## Montre le vaisseau d'un autre joueur.
func ajouter_double(j: Jumeau) -> Vaisseau:
	var ami := not j.pnj and Reseau.allie(j.peer)
	var e := j.dernier()
	var v := Vaisseau.new()
	v.jumeau = j
	add_child(v)
	v.installer(self, j.fiche, Vaisseau.JOUEUR if ami else Vaisseau.ENNEMI, e.pos, e.cap)
	if ami:
		amis.append(v)
	else:
		flottes[1].append(v)
		v.repere = false
	v.arriver_en_saut()
	return v

func retirer_double(v: Vaisseau) -> void:
	amis.erase(v)
	flottes[1].erase(v)

func _appliquer_bonus(v: Vaisseau, neuf := false) -> void:
	var s := secteur.bonus_solo if solo else 1.0
	var part_c := 1.0 if neuf else v.coque / v.coque_max
	var part_b := 1.0 if neuf or v.bouclier_max <= 0.0 else v.bouclier / v.bouclier_max
	v.coque_max = v.fiche.coque * bonus_coque * s
	v.coque = v.coque_max * part_c
	v.bouclier_max = v.fiche.bouclier * bonus_bouclier * s
	v._boucliers = v.bouclier_max
	v.bouclier = v.bouclier_max * part_b
	v.bonus_degats = bonus_degats * s
	v.bonus_moteur = bonus_vitesse * (1.35 if solo else 1.0)

## Un organe vient de casser. On prévient le joueur, chez lui comme chez l'ennemi.
var _dit_organe := 0.0
func organe_perdu(v: Vaisseau, o: Armature.Organe) -> void:
	if v.conduit:
		message.emit("%s : hors service" % o.nom, Jeu.ENNEMI)
	elif v.repere and temps > _dit_organe and v.position.distance_to(camera.global_position) < 1600.0:
		_dit_organe = temps + 0.45 # un vaisseau qui fond perd tout d'un coup : une ligne à la fois
		interface.texte_flottant("%s hors service" % o.fiche.court, v.position + Vector3.UP * v.demi_haut * 2.0, Jeu.ACCENT if v.camp == Vaisseau.ENNEMI else Jeu.ENNEMI)

func _sur_destruction(v: Vaisseau) -> void:
	flottes[v.camp].erase(v)
	if v.camp == Vaisseau.ENNEMI:
		victimes += 1
		if v.fiche.butin > 0:
			gagner_ferraille(v.fiche.butin, v.position)
		if v in nids:
			nids.erase(v)
			message.emit("Nid détruit. Il en reste %d" % nids.size() if nids.size() > 0 else "Tous les nids sont détruits !", Jeu.VERT)
			if nids.is_empty():
				prochain_assaut = INF
				get_tree().create_timer(7.0, false).timeout.connect(_appeler_boss)
		elif v == boss:
			_finir(true)
	else:
		message.emit("Vaisseau perdu : %s" % v.fiche.nom, Jeu.ENNEMI)
		flotte_changee.emit()
		if flottes[0].is_empty():
			_finir(false)

func _finir(victoire: bool) -> void:
	if fini:
		return
	fini = true
	commandes.rendre_commandes()
	await get_tree().create_timer(2.5, false).timeout
	terminee.emit(victoire)

func _appeler_boss() -> void:
	if fini or boss_appele or secteur.boss == null:
		return
	boss_appele = true
	var c := centre_flotte()
	var dir := (-c).normalized() if c.length() > 100.0 else Vector3.RIGHT
	var m := secteur.taille * 0.48
	var p := (c + dir * 900.0).clamp(Vector3(-m, 0, -m), Vector3(m, 0, m))
	boss = ajouter(secteur.boss, Vaisseau.ENNEMI, p, atan2(-(c.x - p.x), -(c.z - p.z)))
	boss.altitude = altitude_flotte()
	boss.role = Vaisseau.Role.ASSAUT
	boss.arriver_en_saut()
	message.emit("%s sort de l'hyperespace !" % secteur.boss.nom, Jeu.ENNEMI)
	Sons.jouer("alerte")

# ------------------------------------------------------------------ boucle principale
func _process(delta: float) -> void:
	temps += delta
	if not en_descente: # les plateformes expédient le minerai de chaque planète
		for c in Jeu.surfaces.values():
			ferraille += c.produire_a_distance(delta)
	_alerte -= delta
	_detection -= delta
	if _detection <= 0.0:
		_detection = 0.25
		_detecter()
		_station_et_epaves(0.25)
	terrain.suivre_camera(camera.centre)
	if not fini and nids.size() > 0:
		prochain_assaut -= delta
		if prochain_assaut <= 0.0:
			_lancer_assaut()

func _lancer_assaut() -> void:
	prochain_assaut = secteur.delai_entre_assauts
	if secteur.assaut.is_empty() or flottes[1].size() > 60:
		return
	var nb := secteur.taille_premier_assaut + int(numero_assaut * secteur.croissance_assaut)
	var c := centre_flotte()
	var origine := nids[0]
	for n in nids:
		if n.position.distance_to(c) < origine.position.distance_to(c):
			origine = n
	# le nid envoie ses troupes en saut, à mi-distance si la flotte est très loin
	var p := origine.position.lerp(c, 0.45) if origine.position.distance_to(c) > 1900.0 else origine.position
	for i in nb:
		var f := secteur.assaut[(i + numero_assaut) % secteur.assaut.size()]
		var v := ajouter(f, Vaisseau.ENNEMI, p + Vector3(randf_range(-170, 170), randf_range(-120, 120), randf_range(-170, 170)), atan2(-(c.x - p.x), -(c.z - p.z)))
		v.role = Vaisseau.Role.ASSAUT
		v.arriver_en_saut()
	numero_assaut += 1
	message.emit("Assaut vorash n°%d en approche" % numero_assaut, Jeu.ENNEMI)
	Sons.jouer("alerte")

func _detecter() -> void:
	if not flotte_invisible():
		_contact = centre_flotte()
	for e: Vaisseau in flottes[1]:
		var vu := false
		for v: Vaisseau in flottes[0]:
			var portee := v.fiche.capteurs * lerpf(0.35, 1.0, v.armature.rendement("3_radar")) * (0.6 if v.dans_nebuleuse else 1.0) * (0.55 if e.dans_nebuleuse else 1.0)
			if v.position.distance_to(e.position) < portee + e.demi_long:
				vu = not (e.jumeau and e.invisible_pour(v.position))
				break
		if not vu and terrain.station_pos.distance_to(e.position) < 800.0:
			vu = true
		e.repere = vu

func _station_et_epaves(dt: float) -> void:
	for v: Vaisseau in flottes[0]:
		if v.coque < v.coque_max and Vector2(v.position.x - terrain.station_pos.x, v.position.z - terrain.station_pos.z).length() < 330.0:
			v.reparer(v.coque_max * 0.035 * dt)
			if randf() < 0.4:
				effets.rayon(terrain.station_pos + Vector3(0, 12, 0), v.position + Vector3(randf() - 0.5, 0, randf() - 0.5) * v.demi_long, Jeu.VERT, 1.0, 0.25)
		for i in range(terrain.epaves.size() - 1, -1, -1):
			var e: Dictionary = terrain.epaves[i]
			if Vector2(v.position.x - e.pos.x, v.position.z - e.pos.z).length() < 110.0 + v.demi_large:
				e.temps += dt
				effets.rayon(v.position, e.pos + Vector3(randf() - 0.5, 0.1, randf() - 0.5) * 40.0, Jeu.ACCENT, 1.0, 0.2)
				if e.temps >= 2.5:
					terrain.epaves.remove_at(i)
					effets.etincelles(e.pos, Jeu.ACCENT, 26, 80.0, 0.9, 2.4)
					e.noeud.queue_free()
					gagner_ferraille(randi_range(35, 60), e.pos)
					message.emit("Épave récupérée", Jeu.ACCENT)
					Sons.jouer("recolte")

func gagner_ferraille(n: int, ou: Vector3) -> void:
	ferraille += n
	interface.texte_flottant("+%d" % n, ou, Jeu.ACCENT)

# ------------------------------------------------------------------ achats
func acheter_renfort(f: DonneesVaisseau) -> bool:
	if fini or solo or ferraille < f.cout or flottes[0].size() >= secteur.taille_max_flotte:
		Sons.jouer("refus")
		return false
	ferraille -= f.cout
	var tous: bool = commandes.selection.size() == flottes[0].size()
	var c := centre_flotte()
	var p := c + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * 130.0
	p.y = altitude_flotte()
	var v := ajouter(f, Vaisseau.JOUEUR, p, flottes[0][0].cap)
	v.arriver_en_saut()
	if tous: # toute la flotte était sélectionnée : le renfort rejoint la sélection
		commandes.selectionner([v], true)
	message.emit("%s rejoint la flotte" % f.nom, Jeu.JOUEUR)
	flotte_changee.emit()
	return true

func prix(a: DonneesAmelioration) -> int:
	return int(round(a.cout * pow(a.hausse_prix, niveaux.get(a, 0)) / 5.0) * 5)

func acheter_amelioration(a: DonneesAmelioration) -> bool:
	var p := prix(a)
	if fini or ferraille < p:
		Sons.jouer("refus")
		return false
	ferraille -= p
	niveaux[a] = niveaux.get(a, 0) + 1
	match a.effet:
		DonneesAmelioration.Effet.DEGATS: bonus_degats += a.valeur
		DonneesAmelioration.Effet.COQUE: bonus_coque += a.valeur
		DonneesAmelioration.Effet.BOUCLIER: bonus_bouclier += a.valeur
		DonneesAmelioration.Effet.VITESSE: bonus_vitesse += a.valeur
		DonneesAmelioration.Effet.PORTEE: bonus_portee += a.valeur
	for v: Vaisseau in flottes[0]:
		if a.effet == DonneesAmelioration.Effet.REPARATION:
			v.reparer(v.coque_max * a.valeur)
		else:
			_appliquer_bonus(v)
		effets.onde(v.position, v.demi_long * 1.6, Jeu.VERT)
	Sons.jouer("achat")
	return true

# ------------------------------------------------------------------ descente sur la planète
var _avance := {} ## relief calculé d'avance pendant l'approche : fiche -> surface

## À l'approche d'un monde, son relief commence à se calculer dans un autre fil : l'arrivée au sol n'attend plus.
func preparer_surface(fiche: DonneesSurface) -> void:
	if _fil or Jeu.surfaces.has(fiche) or _avance.has(fiche):
		return
	var s: Surface = load("res://scenes/surface.tscn").instantiate()
	s.planete = fiche
	_avance[fiche] = s
	_lancer_calcul(s, fiche, true)

var _calcule: Surface ## celle dont le relief est en cours de calcul

## « discret » : le joueur pilote encore, le calcul passe après le jeu.
func _lancer_calcul(s: Surface, fiche: DonneesSurface, discret: bool) -> void:
	_calcule = s
	var r: Relief = s.get_node("Relief")
	r.discret = discret
	_fil = Thread.new()
	_fil.start(r.preparer.bind(fiche), Thread.PRIORITY_LOW if discret else Thread.PRIORITY_NORMAL)

## Le joueur s'en va avant la fin : on abandonne tout de suite, sans figer l'écran.
func _abandonner_calcul() -> void:
	if _fil == null:
		return
	if is_instance_valid(_calcule):
		_calcule.get_node("Relief").annule = true
	_fil.wait_to_finish()
	_fil = null
	if is_instance_valid(_calcule) and not _calcule.get_node("Relief").pret:
		for l: Dictionary in [_avance, Jeu.surfaces]:
			for f in l.keys():
				if l[f] == _calcule:
					l.erase(f)
		_calcule.free()

func _finir_calcul() -> void:
	if _fil and not _fil.is_alive():
		_fil.wait_to_finish()
		_fil = null

## Pourquoi on ne peut pas descendre. Chaîne vide = c'est bon.
func refus_descente(v: Vaisseau) -> String:
	if v == null:
		return "Sélectionne un vaisseau"
	if nids.is_empty() and not fini:
		return "Impossible : le Léviathan est là"
	if terrain.planete_sous(v.position).is_empty():
		return "Place-toi au-dessus d'une planète (cercle blanc)"
	return ""

func descendre() -> void:
	if en_descente or fini:
		return
	var v: Vaisseau = commandes.selection[0] if not commandes.selection.is_empty() else null
	var r := refus_descente(v)
	if r != "":
		message.emit(r, Jeu.ENNEMI)
		Sons.jouer("refus")
		return
	get_tree().paused = false
	en_descente = true
	descendu = v
	planete = terrain.planete_sous(v.position)
	var fiche: DonneesSurface = planete.fiche
	Voile.colorer(fiche.nuages)
	# le relief se calcule dans un autre fil pendant le plongeon
	var s: Surface
	if Jeu.surfaces.has(fiche):
		s = Jeu.surfaces[fiche]
		Jeu.surfaces.erase(fiche) # la plus récente passe en dernier
		Jeu.surfaces[fiche] = s
	elif _avance.has(fiche): # déjà en calcul depuis l'approche
		s = _avance[fiche]
		_avance.erase(fiche)
		s.get_node("Relief").discret = false # le joueur attend : on accélère
		Jeu.surfaces[fiche] = s
	else:
		s = load("res://scenes/surface.tscn").instantiate()
		s.planete = fiche
		Jeu.surfaces[fiche] = s
		_abandonner_calcul() # une autre planète se calculait encore
		_lancer_calcul(s, fiche, false)
	if Jeu.aventure: # deux mondes en mémoire au plus : les autres se recalculent, la base est dans la sauvegarde
		for f in Jeu.surfaces.keys():
			if Jeu.surfaces.size() > 2 and f != fiche:
				Jeu.surfaces[f].queue_free()
				Jeu.surfaces.erase(f)
	await _plonger(v)
	if not is_inside_tree(): # le joueur est retourné au menu en route
		return
	Voile.annoncer("%s\n%d °C" % [fiche.nom, fiche.temperature] + ("\n" + fiche.air if Jeu.aventure else ""))
	while _fil and _fil.is_alive():
		await get_tree().process_frame
		if not is_inside_tree(): # le joueur est retourné au menu en route
			return
	if _fil:
		_fil.wait_to_finish()
		_fil = null
	Voile.annoncer("")
	var neuve := not s.is_node_ready()
	s.fiche_vaisseau = v.fiche
	s.coque_vaisseau = v.coque / v.coque_max
	s.organes_vaisseau = v.armature.ecrire()
	s.chargeurs_vaisseau = v.chargeurs
	_fin_trajet()
	Jeu.echanger(self, s)
	if not neuve:
		s.reprendre(v.fiche, v.coque / v.coque_max)

func _debut_trajet(v: Vaisseau) -> void:
	commandes.rendre_commandes()
	v.process_mode = Node.PROCESS_MODE_DISABLED # plus de tirs ni de pilotage pendant le trajet
	v._arrivee = 0.0 # intouchable
	v.repere = true
	interface.cacher(true)
	commandes.set_process_unhandled_input(false)
	camera.set_process(false)
	camera.set_process_unhandled_input(false)

func _fin_trajet() -> void:
	en_descente = false
	interface.cacher(false)
	commandes.set_process_unhandled_input(true)
	camera.set_process(true)
	camera.set_process_unhandled_input(true)

## Le vaisseau pique vers la planète, la caméra derrière lui.
func _plonger(v: Vaisseau) -> void:
	_debut_trajet(v)
	v.arreter()
	Sons.jouer("descente", 1.0)
	var a := v.position
	var p: Vector3 = planete.pos
	var n := (a - p).normalized()
	var b: Vector3 = p + n * planete.rayon * 1.03
	if secteur.mondes: # on traverse les nuages en biais, face au sol
		b = p + n * (planete.rayon + 12.0)
	var regard := camera.global_transform
	var duree := 5.2 if not secteur.mondes else 3.6
	var t := 0.0
	var voile := false
	while t < duree:
		await get_tree().process_frame
		if not is_inside_tree(): # le joueur est retourné au menu en route
			return
		t += get_process_delta_time()
		var k := clampf(t / duree, 0.0, 1.0)
		_placer_trajet(v, a, b, k * k * (1.6 - 0.6 * k), smoothstep(0.0, 0.25, k), regard, -n)
		if k > 0.45: # échauffement dans l'atmosphère
			var av := -v.global_basis.z
			for i in 5:
				effets.cube(v.position + av * v.demi_long * randf_range(0.4, 1.0) + Effets._hasard() * v.demi_large, -av * randf_range(60, 150) + Effets._hasard() * 18.0, [Color("ffe795"), Color("f5ad38"), Color("f2564b")][randi() % 3], 0.5, randf_range(1.5, 4.0))
			v._matiere.set_shader_parameter("eclat", (k - 0.45) * 0.7)
			camera.position += Effets._hasard() * 3.0 * (k - 0.45)
		if k > 0.7 and not voile:
			voile = true
			Voile.couvrir(duree * 0.27)
	v._matiere.set_shader_parameter("eclat", 0.0)

func _placer_trajet(v: Vaisseau, a: Vector3, b: Vector3, k: float, vue: float, regard: Transform3D, dir: Vector3) -> void:
	v.position = a.lerp(b, k)
	var cible := Basis.looking_at(dir, Vector3.FORWARD if absf(dir.y) > 0.9 else Vector3.UP)
	v.global_basis = Basis(Vector3.UP, v.cap).slerp(cible, clampf(vue * 1.0, 0.0, 1.0))
	v.visible = true
	for f in v._flammes:
		f.scale = Vector3(1, 1, f.get_meta("l") * 1.6)
	var oeil := v.position - dir * (v.demi_long * 2.2 + 110.0) + cible.y * (v.demi_long * 0.75 + 34.0)
	var derriere := Transform3D(Basis(), oeil).looking_at(v.position + dir * 260.0, cible.y)
	camera.global_transform = regard.interpolate_with(derriere, vue)
	rendu.suivre(Vector3(camera.position.x, 0, camera.position.z), camera.lacet)

## Appelé par la surface : le vaisseau ressort des nuages et rejoint la flotte.
func revenir_de_surface(de: Surface, coque_part: float) -> void:
	Jeu.echanger(de, self)
	var v := descendu
	descendu = null
	en_descente = true
	_debut_trajet(v)
	v.coque = v.coque_max * coque_part
	v.armature.lire(de.organes_vaisseau)
	v.armature.marquer(v._matiere)
	var p: Vector3 = planete.pos
	var d_ou := (v.position - p).normalized() # il ressort là où il est entré
	var b := centre_flotte() if les_notres().size() > 1 else p + Vector3(120, 0, 120)
	b = Vector3(b.x + 60.0, 0.0, b.z + 60.0)
	if Vector2(b.x - p.x, b.z - p.z).length() > 900.0: # flotte loin : il ressort au-dessus de la planète
		b = Vector3(p.x, 0.0, p.z)
	if secteur.mondes:
		b = p + d_ou * (planete.rayon + Terrain.ORBITE - 60.0)
		b.y = clampf(b.y, -secteur.hauteur + 150.0, secteur.hauteur - 150.0)
		v.cap = atan2(-d_ou.x, -d_ou.z) # le nez vers le large
		v.visee = v.cap
		camera.tangage = 0.0
	var n := (b - p).normalized()
	var a: Vector3 = p + n * planete.rayon * 1.03
	camera.aller_a(b, true)
	camera.hauteur = b.y
	camera._placer(0.0)
	var fin := camera.global_transform
	Voile.dissiper(1.4)
	Sons.jouer("descente", 0.7)
	var t := 0.0
	while t < 4.0:
		await get_tree().process_frame
		if not is_inside_tree(): # le joueur est retourné au menu en route
			return
		t += get_process_delta_time()
		var k := clampf(t / 4.0, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - k, 2.2)
		_placer_trajet(v, a, b, e, 1.0 - smoothstep(0.55, 1.0, k), fin, n)
	v.position = b
	v.hauteur = b.y
	v.altitude = b.y
	v.vel = Vector3.ZERO
	v.rotation = Vector3(0, v.cap, 0)
	v._arrivee = 1.0
	v.process_mode = Node.PROCESS_MODE_INHERIT
	v.arreter()
	_fin_trajet()
	commandes.selectionner([v])

## Appelé par la surface : le vaisseau descendu s'est écrasé.
func perdre_au_sol(de: Surface, _raison: String) -> void:
	Jeu.echanger(de, self)
	var v := descendu
	descendu = null
	Voile.dissiper(1.0)
	v.visible = false
	v.vivant = false
	v.coque = 0.0
	if secteur.mondes:
		v.position = planete.pos + (v.position - planete.pos).normalized() * (planete.rayon + Terrain.ORBITE)
		v.hauteur = v.position.y
	camera.aller_a(v.position, true)
	commandes.selection.erase(v)
	Reseau.noter_mort(v)
	v.detruit.emit(v)
	v.queue_free()

func _exit_tree() -> void:
	_abandonner_calcul()

func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_PREDELETE: # reliefs préparés pour rien
		for s in _avance.values():
			if is_instance_valid(s):
				s.free()

# ------------------------------------------------------------------ chocs
## Corps que le vaisseau du joueur peut percuter : {n, pos, l, w, h, cap, masse, vit}. Moitiés de longueur, largeur, hauteur.
func obstacles(v: Vaisseau) -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	var r0 := maxf(v.demi_long, v.demi_large)
	for id in terrain.rochers_autour(v.position, r0):
		var r := terrain.rochers[id]
		if r.pos.distance_to(v.position) < r.rayon + r0:
			var t: float = r.rayon * 0.85
			l.append({"n": null, "pos": r.pos, "l": t, "w": t, "h": t, "cap": 0.0, "masse": 4.0 * t * t * t, "vit": Vector3.ZERO, "rocher": id})
	for camp in 3:
		for a: Vaisseau in flottes[camp] if camp < 2 else amis:
			if a != v and a.vivant and a.position.distance_to(v.position) < r0 + maxf(a.demi_long, a.demi_large):
				l.append({"n": a, "pos": a.position, "l": a.demi_long * 0.95, "w": a.demi_large * 0.95, "h": a.demi_haut, "cap": a.cap, "masse": a.masse(), "vit": a.vel})
	for e in terrain.epaves:
		if e.pos.distance_to(v.position) < r0 + 40.0:
			l.append({"n": null, "pos": e.pos, "l": 24.0, "w": 13.0, "h": 11.0, "cap": e.noeud.rotation.y, "masse": INF, "vit": Vector3.ZERO})
	return l

## Le vaisseau conduit par le joueur bute sur ce qu'il touche. Les autres ont un pilote automatique qui les écarte.
func heurter(v: Vaisseau) -> void:
	var reg := Chocs.reglages()
	for o in obstacles(v):
		var d: Vector3 = v.position - o.pos
		var dist := d.length()
		var n := d / dist if dist > 0.1 else -v.avant()
		var libre := Chocs.rayon(n, v.demi_long * 0.95, v.demi_large * 0.95, v.demi_haut, v.cap) + Chocs.rayon(n, o.l, o.w, o.h, o.cap)
		if dist >= libre or not v.vivant:
			continue
		if o.has("rocher") and v.masse() > reg.broyer * o.masse: # un géant passe à travers les petits astéroïdes
			_broyer(o.rocher, v)
			continue
		var fixe: bool = is_inf(o.masse) or o.has("rocher")
		var poids := 1.0 if fixe else Chocs.partage(v.masse(), o.masse)
		var recul := n * (libre - dist)
		var ou: Vector3 = o.pos + n * Chocs.rayon(n, o.l, o.w, o.h, o.cap)
		v.position += recul * (1.0 if fixe else poids * 0.5 + 0.25)
		v.hauteur += recul.y * (1.0 if fixe else poids * 0.5 + 0.25)
		var vitesse := v.vel + Vector3.UP * v._vit_y
		var approche := -vitesse.dot(n)
		if approche > 0.0: # il rebondit, plus ou moins selon le poids de l'autre
			vitesse += n * approche * (1.0 + reg.rebond) * poids
			v.vel = Vector3(vitesse.x, 0, vitesse.z)
			v._vit_y = vitesse.y
			v._translation = Vector3.ZERO
		if not fixe or o.n:
			var a: Vaisseau = o.n
			var rapproche: float = approche + a.vel.dot(n)
			if not fixe and a.jumeau == null:
				a.vel -= n * maxf(approche, 0.0) * (1.0 - poids * 0.5) * 0.8 * Vector3(1, 0, 1)
			a.percuter(rapproche if a.camp != v.camp else approche, -n, ou, Chocs.partage(o.masse, v.masse()) if not fixe else 0.02)
		v.percuter(approche, n, ou, poids)

## Un petit astéroïde écrasé par la proue d'un géant.
func _broyer(id: int, v: Vaisseau) -> void:
	var r := terrain.rochers[id]
	camera.secouer(clampf(r.rayon * 0.12, 1.0, 5.0), v.position)
	Sons.jouer_ici("collision", r.pos, 0.5)
	v.vel *= 0.94
	_vider_rocher(id)

## Redéfini par l'aventure, où il laisse du minerai.
func _vider_rocher(id: int) -> void:
	var r := terrain.rochers[id]
	effets.explosion(r.pos, minf(r.rayon, 26.0), PackedColorArray([Color("67534b"), Color("8e7763"), Color("433533")]), Vector3.ZERO)
	terrain.retirer_rocher(id)

# ------------------------------------------------------------------ camouflage
var _contact := Vector3.ZERO

## Tous nos vaisseaux sont camouflés.
func flotte_invisible() -> bool:
	var l := les_notres()
	return not l.is_empty() and l.all(func(v: Vaisseau) -> bool: return v.furtif)

## Là où les ennemis croient trouver la flotte : sa vraie place, ou l'endroit où ils l'ont perdue.
func dernier_contact() -> Vector3:
	return _contact if not flotte_invisible() else _contact + Vector3(randf_range(-320, 320), 0, randf_range(-320, 320))

# ------------------------------------------------------------------ drones
var escadrilles: Array[Escadrille] = []

func drones_en_vol() -> Array[Drone]:
	var l: Array[Drone] = []
	for e in escadrilles:
		l.append_array(e.en_vol())
	return l

# ------------------------------------------------------------------ outils
## « pour » : celui qui cherche. Dans une escarmouche, les factions se battent entre elles sans toucher au joueur qui n'a pas choisi.
func plus_proche(p: Vector3, camp: int, portee: float, pour: Vaisseau = null) -> Vaisseau:
	var mieux: Vaisseau = null
	var dmin := portee
	for v: Vaisseau in flottes[camp]:
		if camp == Vaisseau.ENNEMI and (not v.repere or not Reseau.a_viser(v)) or v.invisible_pour(p):
			continue
		if v.epargne and (pour == null or pour.faction == "") or pour and pour.epargne and v.faction == "":
			continue
		var d := v.position.distance_to(p) - maxf(v.demi_long, v.demi_large) * 0.6
		if d < dmin:
			dmin = d
			mieux = v
	return mieux

## Rien entre les deux points ? Astéroïdes et planètes cachent un vaisseau aux missiles.
func voit(a: Vector3, b: Vector3) -> bool:
	var d := b - a
	var l := d.length()
	return l < 1.0 or terrain.viser_rocher(a, d / l, l).is_empty() and not terrain.cache_par_monde(a, b)

## Plus aucun radar ne marche. Redéfini par l'aventure, pendant les tempêtes ioniques.
func radars_brouilles() -> bool:
	return false

## Vaisseaux que traverse vraiment un rayon épais, du plus proche au plus loin : [distance, vaisseau].
func sur_le_rayon(a: Vector3, dir: Vector3, portee: float, camp: int, epais: float) -> Array:
	var l := []
	for v: Vaisseau in flottes[camp]:
		var loin := (v.position - a).length()
		if not v.vivant or loin - v.demi_long > portee:
			continue
		var c := v._corps
		var gonfle := 1.25 if v.bouclier > 0.0 else 1.0 # la bulle dépasse de la coque
		var t := Armature._boite(c.to_local(a), c.global_basis.orthonormalized().inverse() * dir, Vector3.ZERO, Vector3(v.demi_large, v.demi_haut, v.demi_long) * gonfle + Vector3.ONE * epais * 0.5)
		if t.y >= maxf(t.x, 0.0) and t.x < portee:
			l.append([maxf(t.x, 0.0), v])
	l.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	return l

## Premier vaisseau traversé par un rayon, ou null.
func premier_sur_ligne(a: Vector3, dir: Vector3, portee: float, camp: int) -> Vaisseau:
	var mieux: Vaisseau = null
	var tmin := portee
	for v: Vaisseau in flottes[camp]:
		var t := (v.position - a).dot(dir)
		if t > 0.0 and t < tmin and (a + dir * t).distance_to(v.position) < maxf(v.demi_large, v.demi_haut) + 6.0:
			tmin = t
			mieux = v
	return mieux

func a_portee(p: Vector3, camp: int, portee: float) -> Array[Vaisseau]:
	var l: Array[Vaisseau] = []
	for v: Vaisseau in flottes[camp]:
		if (camp == Vaisseau.JOUEUR or v.repere) and v.position.distance_to(p) < portee + v.demi_long:
			l.append(v)
	return l

## Nos vaisseaux, sans les patrouilles qui nous aident.
func les_notres() -> Array:
	return flottes[0].filter(func(v: Vaisseau) -> bool: return v.faction == "")

func altitude_flotte() -> float:
	var s := 0.0
	var l := les_notres()
	for v: Vaisseau in l:
		s += v.hauteur
	return s / maxf(l.size(), 1)

func centre_flotte() -> Vector3:
	var l := les_notres()
	if l.is_empty():
		return terrain.station_pos
	var s := Vector3.ZERO
	for v: Vaisseau in l:
		s += v.position
	s /= l.size()
	return Vector3(s.x, 0, s.z)

## Pousse les vaisseaux trop proches les uns des autres.
func ecartement(v: Vaisseau) -> Vector3:
	var p := Vector3.ZERO
	for camp in 2:
		for a: Vaisseau in flottes[camp]:
			if a == v:
				continue
			var d := v.position - a.position
			if absf(d.y) > v.demi_haut + a.demi_haut + 14.0: # à des étages différents
				continue
			d.y = 0
			var seuil := (v.demi_long + a.demi_long) * 0.62 + 8.0
			if a.fiche.conduite == DonneesVaisseau.Conduite.BASE:
				seuil = a.demi_long + v.demi_long * 0.6 + 10.0
			elif v.demi_long > a.demi_long * 1.8: # les gros ne s'écartent pas pour les petits
				continue
			var l := d.length()
			if l < seuil and l > 0.01:
				p += d / l * (1.0 - l / seuil) * 1.3
	return p

## Croisements à venir : renvoie où pousser (x et z, de -1 à 1) et de combien monter ou descendre (y, en unités).
## Un vaisseau large et plat s'évite mieux par-dessus que sur les côtés.
func esquive(v: Vaisseau) -> Vector3:
	var pousse := Vector3.ZERO
	var monte := 0.0
	var moi := v.vitesse()
	var loin := 3.0 + v.demi_long * 0.03 # un géant s'y prend plus tôt
	for camp in 3:
		for a: Vaisseau in flottes[camp] if camp < 2 else amis:
			if a == v or not a.vivant or a.has_meta("rentre") or v.has_meta("rentre"):
				continue
			var d := a.position - v.position
			var w := a.vitesse() - moi
			var longs := v.demi_long + a.demi_long
			if d.length() > longs + 60.0 + w.length() * loin:
				continue
			var t := clampf(-d.dot(w) / maxf(w.length_squared(), 1.0), 0.0, loin)
			var p := d + w * t # l'écart quand ils seront au plus près
			var plat := Vector3(p.x, 0, p.z)
			var n := plat.normalized() if plat.length() > 1.0 else v.avant().cross(Vector3.UP)
			var large := Chocs.rayon(n, v.demi_long, v.demi_large, 1000.0, v.cap) + Chocs.rayon(n, a.demi_long, a.demi_large, 1000.0, a.cap) + 18.0
			var haut := v.demi_haut + a.demi_haut + 16.0
			if plat.length() > large or absf(p.y) > haut:
				continue
			# qui s'écarte ? le plus petit, et toujours l'IA devant un joueur
			var part := 0.65
			if a.conduit or a.jumeau or a.fiche.conduite == DonneesVaisseau.Conduite.BASE or a.demi_long > v.demi_long * 1.5:
				part = 1.1
			elif v.demi_long > a.demi_long * 1.5:
				part = 0.2
			var sens := -signf(p.y) if absf(p.y) > 2.0 else (1.0 if v.get_instance_id() > a.get_instance_id() else -1.0)
			var presse := 1.0 - t / loin * 0.6
			monte += sens * (haut - absf(p.y)) * 1.5 * part
			pousse -= n * (1.0 - plat.length() / large) * presse * part
	return Vector3(pousse.x, clampf(monte, -160.0, 160.0), pousse.z).clamp(Vector3(-1.2, -160, -1.2), Vector3(1.2, 160, 1.2))

## Deux coques ne se traversent pas : celle que pilote l'IA est repoussée dehors.
func decoller(v: Vaisseau, delta: float) -> void:
	for camp in 3:
		for a: Vaisseau in flottes[camp] if camp < 2 else amis:
			if a == v or not a.vivant or a.has_meta("rentre") or v.has_meta("rentre"):
				continue
			var d := v.position - a.position
			var dist := d.length()
			if dist > v.demi_long + a.demi_long:
				continue
			var n := d / dist if dist > 0.1 else Vector3.UP
			var libre := Chocs.rayon(n, v.demi_long * 0.95, v.demi_large * 0.95, v.demi_haut, v.cap) + Chocs.rayon(n, a.demi_long * 0.95, a.demi_large * 0.95, a.demi_haut, a.cap)
			if dist >= libre:
				continue
			var part := 1.0 if a.conduit or a.jumeau else Chocs.partage(v.masse(), a.masse())
			# par le plus court chemin : le plus souvent, par-dessus ou par-dessous
			var haut := v.demi_haut + a.demi_haut
			var dehors := n * (libre - dist)
			if haut - absf(d.y) < libre - dist:
				dehors = Vector3.UP * (signf(d.y) if absf(d.y) > 0.5 else (1.0 if v.get_instance_id() > a.get_instance_id() else -1.0)) * (haut - absf(d.y))
			var pas := (dehors * part).limit_length(minf(120.0 * delta, dehors.length()))
			v.position += Vector3(pas.x, 0, pas.z)
			v.hauteur += pas.y
			var vers := -v.vel.dot(n)
			if vers > 0.0:
				v.vel += Vector3(n.x, 0, n.z) * vers * part * 0.6

## Ce qui flotte autour d'une onde de choc. L'aventure y ajoute les blocs de minerai.
func souffler_les_debris(ou: Vector3, rayon: float, _force: float, touches: Dictionary) -> void:
	for id in terrain.rochers_autour(ou, rayon): # les cailloux éclatent, les vrais astéroïdes tiennent bon
		var r := terrain.rochers[id]
		if r.rayon > 0.0 and r.rayon < 16.0 and not touches.has(id) and r.pos.distance_to(ou) < rayon * 0.9 and touches.size() < 60:
			touches[id] = true
			_vider_rocher(id)

## Places d'une formation en V centrée sur un point : les plus gros au milieu, les petits devant et sur les côtés.
func formation(liste: Array, centre: Vector3, angle: float) -> Array[Vector3]:
	var ordre := range(liste.size())
	var tailles: Array[Vector3] = []
	for x in liste:
		var f: DonneesVaisseau = x.fiche if x is Vaisseau else x
		tailles.append(LecteurVox.charger(f.modele).taille)
	ordre.sort_custom(func(a: int, b: int) -> bool: return tailles[a].z > tailles[b].z if tailles[a].z != tailles[b].z else a < b)
	var places: Array[Vector3] = []
	places.resize(liste.size())
	var bord := [0.0, 0.0]
	for k in ordre.size():
		var i: int = ordre[k]
		var l := maxf(tailles[i].x, tailles[i].z * 0.45) + 16.0
		var p := Vector3.ZERO
		if k == 0:
			bord = [l * 0.5, l * 0.5]
		else:
			var cote := 0 if bord[0] <= bord[1] else 1
			p.x = (bord[cote] + l * 0.5) * (1.0 if cote == 0 else -1.0)
			p.z = -absf(p.x) * 0.3 if tailles[i].z < 40.0 else absf(p.x) * 0.25
			bord[cote] += l
		places[i] = centre + p.rotated(Vector3.UP, angle)
	return places
