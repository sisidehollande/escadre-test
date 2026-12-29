## Mission au sol : amener un convoi de machines jusqu'à l'avant-poste, malgré le climat.
class_name Convoi
extends Node3D

signal message(texte: String, couleur: Color)
signal terminee(victoire: bool)

enum Meteo { CALME, BLIZZARD, MAGNETIQUE }

@onready var rendu: Rendu = $Rendu
@onready var relief: Relief = $Relief
@onready var effets: Effets = $Effets
@onready var camera: CameraTactique = $Camera
@onready var commandes: CommandesConvoi = $Commandes
@onready var interface: InterfaceConvoi = $Interface

var trajet: DonneesTrajet
var machines: Array[Machine] = []
var fini := false
var temps := 0.0
var oxygene := 1.0            ## 1 = plein, 0 = vide

# météo
var meteo := Meteo.CALME
var suivante := Meteo.BLIZZARD
var reste_meteo := 40.0
var blizzard := 0.0           ## force actuelle, de 0 à 1
var magnetique := 0.0
var vent := Vector3(20, 0, 6)
var _direction_vent := 0.3
var _seisme := 45.0
var _secousse := 0.0
var _chutes: Array[Dictionary] = [] ## rochers annoncés ou en train de tomber

var _repliques := {}
var _dernieres := {}
var _neige: ShaderMaterial
var _derive := Vector3.ZERO
var _traces := MultiMesh.new()
var _num_trace := 0
var _alertes := {}
var _controle := 0.0
var _defilement := Defilement.new()
var eboulis := Eboulis.new()   ## blocs tombés au sol, et benne du vaisseau

## Un monde préparé puis abandonné sans être affiché : ces deux-là n'ont pas encore de parent.
func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_PREDELETE:
		for n in [_defilement, eboulis]:
			if is_instance_valid(n) and n.get_parent() == null:
				n.free()

func _ready() -> void:
	trajet = _choisir_trajet()
	Physique.monde = trajet
	_repliques = load("res://donnees/repliques.json").data
	if not relief.pret: # déjà calculé si l'on arrive de l'orbite
		relief.preparer(trajet)
	relief.monter()
	effets.camera = camera
	effets.air = 1.6 * trajet.densite_air
	effets.pesanteur = Physique.pesanteur(trajet)
	Sons.milieu(true)
	camera.rendu = rendu
	camera.relief = relief
	camera.limite = relief.zone.x - (60.0 if relief.zone == relief.demi else 0.0)
	camera.limite_z = relief.zone.y - (60.0 if relief.zone == relief.demi else 0.0)
	camera.zoom_min = 150.0
	camera.zoom_max = 1150.0
	camera.inclinaison_pres = 36.0
	camera.inclinaison_loin = 58.0
	oxygene = 1.0
	reste_meteo = randf_range(trajet.duree_calme.x, trajet.duree_calme.y)
	_seisme = trajet.entre_seismes.y
	_creer_neige()
	_creer_traces()
	add_child(_defilement)
	_defilement.installer(relief)
	add_child(eboulis)
	eboulis.installer(self)
	_creer_machines()
	camera.aller_a(relief.depart, true)
	camera.centre.y = relief.depart.y
	camera.zoomer(430.0, true)
	camera._placer(0.0)
	commandes.installer(self)
	interface.installer(self)
	commandes.selectionner(machines)
	_accueillir()

# Ces fonctions sont redéfinies par surface.gd pour la mission de colonisation.
func _choisir_trajet() -> DonneesTrajet:
	return load(Jeu.TRAJET)

func _creer_machines() -> void:
	for i in trajet.convoi.size():
		ajouter_machine(trajet.convoi[i], relief.depart + Vector3(70 - i * 92, 0, 10), -PI / 2)

func ajouter_machine(f: DonneesMachine, pos: Vector3, angle: float) -> Machine:
	var m := Machine.new()
	add_child(m)
	m.installer(self, f, pos, angle)
	m.perdue.connect(_sur_perte)
	machines.append(m)
	return m

func _accueillir() -> void:
	parler.call_deferred(tete(), "depart")

func _survivre(delta: float) -> void:
	oxygene = maxf(oxygene - delta / trajet.oxygene, 0.0)
	if oxygene <= 0.0:
		_finir(false)

## Les blocs qui menacent autre chose que les machines.
func _seisme_ailleurs() -> void:
	pass

func _impact_ailleurs(_c: Dictionary) -> void:
	pass

func _verifier_fin() -> void:
	var t := tete()
	for m in vivantes():
		if not m.arrivee and m.position.distance_to(relief.arrivee) < 290.0:
			m.arrivee = true
			if m == t:
				parler(m, "arrivee")
			Sons.jouer("achat")
	if oxygene < 0.25:
		parler(t, "oxygene", {}, 40.0)
	if not fini and t.arrivee and vivantes().all(func(m: Machine) -> bool: return m.arrivee):
		_finir(true)

func _ouvrir_cache(m: Machine) -> void:
	oxygene = minf(oxygene + trajet.oxygene_cache, 1.0)
	parler(m, "cache")

## La machine où se trouve le superviseur.
func tete() -> Machine:
	for m in machines:
		if m.fiche.habitee:
			return m
	return machines[0]

## Toutes les machines du monde, celles des autres joueurs comprises (voir surface.gd).
func toutes() -> Array[Machine]:
	return machines

func vivantes() -> Array[Machine]:
	return machines.filter(func(m: Machine) -> bool: return m.vivant)

# ------------------------------------------------------------------ messages radio des IA
## Fait parler l'IA d'une machine. Les phrases sont dans donnees/repliques.json.
func parler(m: Machine, sujet: String, valeurs := {}, attente := 7.0) -> void:
	if m == null or not _repliques.has(sujet) or (not m.vivant and sujet != "perte"):
		return
	if temps - _dernieres.get(sujet, -99.0) < attente:
		return
	_dernieres[sujet] = temps
	var liste: Array = _repliques[sujet]
	valeurs["vent"] = int(vitesse_vent())
	valeurs["tempete"] = trajet.nom_tempete.to_lower()
	valeurs["temperature"] = trajet.temperature
	var t: String = liste[randi() % liste.size()].format(valeurs)
	message.emit("%s : %s" % [m.fiche.ia, t], m.fiche.couleur)

func vitesse_vent() -> float:
	return 24.0 + (trajet.vent_max - 24.0) * blizzard + 6.0 * sin(temps * 1.3)

# ------------------------------------------------------------------ boucle principale
func _process(delta: float) -> void:
	temps += delta
	_faire_meteo(delta)
	_faire_seismes(delta)
	_controle -= delta
	if _controle <= 0.0:
		_controle = 0.2
		_controler()
	if not fini:
		_survivre(delta)
	_derive += vent * delta
	_neige.set_shader_parameter("derive", _derive)
	_neige.set_shader_parameter("centre", camera.centre)
	_neige.set_shader_parameter("intensite", clampf(0.12 + blizzard, 0.0, 1.0))
	relief.matiere.set_shader_parameter("givre", blizzard)
	var pilotee := commandes.conduite
	var au_volant := pilotee != null and is_instance_valid(pilotee)
	_defilement.suivre(camera.global_position, pilotee.vitesse_reelle() if au_volant else Vector3.ZERO, au_volant, delta, pilotee.hauteur_sol if au_volant and pilotee.volant else 0.0, pilotee.position if au_volant else Vector3.INF, vent)
	rendu.ambiance_sol(trajet, blizzard, magnetique, temps, camera.recul)

func _meteo_d_ailleurs() -> bool:
	return false

func _faire_meteo(delta: float) -> void:
	reste_meteo -= delta
	if _meteo_d_ailleurs(): # un autre joueur la fait pour nous
		reste_meteo = maxf(reste_meteo, 0.2)
		_seisme = maxf(_seisme, 0.2)
	if reste_meteo <= 0.0 and not fini:
		var avant := meteo
		meteo = suivante
		match meteo:
			Meteo.BLIZZARD:
				reste_meteo = randf_range(trajet.duree_blizzard.x, trajet.duree_blizzard.y)
				_direction_vent = randf() * TAU
				suivante = Meteo.CALME
				parler(tete(), "blizzard")
				Sons.jouer("alerte", 0.6)
			Meteo.MAGNETIQUE:
				reste_meteo = randf_range(trajet.duree_magnetique.x, trajet.duree_magnetique.y)
				suivante = Meteo.CALME
				parler(tete(), "orage")
				Sons.jouer("alerte", 0.6)
			_:
				reste_meteo = randf_range(trajet.duree_calme.x, trajet.duree_calme.y)
				suivante = Meteo.BLIZZARD if avant == Meteo.MAGNETIQUE or randf() < 0.4 else Meteo.MAGNETIQUE
				parler(tete(), "calme")
	# les 6 dernières secondes de calme, le vent se lève : c'est l'avertissement
	var vise := 1.0 if meteo == Meteo.BLIZZARD else (0.25 if suivante == Meteo.BLIZZARD and reste_meteo < 8.0 else 0.0)
	blizzard = move_toward(blizzard, vise, delta * 0.22)
	magnetique = move_toward(magnetique, 1.0 if meteo == Meteo.MAGNETIQUE else 0.0, delta * 0.5)
	vent = Vector3(cos(_direction_vent), -0.12, sin(_direction_vent)) * (26.0 + 330.0 * blizzard)
	Sons.ambiance_vent(0.15 + 0.85 * blizzard)

func _seisme_commence() -> void:
	pass

func _faire_seismes(delta: float) -> void:
	_seisme -= delta
	if _seisme <= 0.0 and not fini:
		_seisme = randf_range(trajet.entre_seismes.x, trajet.entre_seismes.y)
		_secousse = 3.2
		_seisme_commence()
		parler(tete(), "seisme")
		Sons.jouer("seisme")
		# des blocs se détachent des parois au-dessus de chaque machine encaissée
		_seisme_ailleurs()
		for m in vivantes():
			if m.volant:
				continue
			var paroi := 1.0 - relief.exposition(m.position)
			for i in int(1 + 1.7 * paroi):
				var p := m.position + m.avant() * randf_range(-20, 150) + Vector3(randf_range(-75, 75), 0, randf_range(-75, 75))
				p.y = relief.hauteur(p.x, p.z)
				_chutes.append({"pos": p, "t": -randf_range(2.2, 4.2), "rayon": randf_range(24, 34), "n": null})
	if _secousse > 0.0:
		_secousse -= delta
		camera.secouer(7.0 * minf(_secousse, 1.0), camera.centre)
	for i in range(_chutes.size() - 1, -1, -1):
		var c := _chutes[i]
		c.t += delta
		if c.t > -0.75 and c.n == null:
			var n := MeshInstance3D.new()
			n.mesh = LecteurVox.charger("res://modeles/%s.vox" % trajet.modeles_rochers[randi() % 2 % trajet.modeles_rochers.size()]).maillage
			n.material_override = relief._voxel
			n.scale = Vector3.ONE * randf_range(0.7, 1.0)
			n.rotation = Vector3(randf(), randf(), randf()) * TAU
			add_child(n)
			c.n = n
		if c.n:
			c.n.position = c.pos + Vector3.UP * (620.0 * maxf(-c.t, 0.0) + 6.0)
			c.n.rotate_x(delta * 4.0)
		if _arretee_en_vol(c):
			if c.n:
				c.n.queue_free()
			_chutes.remove_at(i)
			continue
		if c.t >= 0.0:
			_impact(c)
			_chutes.remove_at(i)

## Un dôme arrête la pierre avant qu'elle ne touche le sol. Redéfini par surface.gd.
func _arretee_en_vol(_c: Dictionary) -> bool:
	return false

func _impact(c: Dictionary) -> void:
	for k in 26:
		effets.cube(c.pos + Vector3.UP * 5.0, Effets._hasard() * randf_range(20, 90) + Vector3.UP * 40.0, [trajet.sol_2, trajet.roche_2, trajet.sol_3][randi() % 3], randf_range(0.6, 1.5), randf_range(2.0, 6.0))
	effets.onde(c.pos + Vector3.UP * 4.0, c.rayon * 1.6, Color("aebdc9"))
	camera.secouer(5.0, c.pos)
	Sons.jouer_ici("explosion", c.pos, 0.7)
	c.n.queue_free()
	_impact_ailleurs(c)
	for m in vivantes():
		if not m.volant and absf(m.position.y - c.pos.y) < 60.0 and Machine._plat(m.position - c.pos).length() < c.rayon + m.demi_large * 0.7:
			if m.protege > 0.0: # un seul bloc par secousse peut faire mal
				continue
			m.protege = 4.0
			m.blesser(trajet.degats_rocher, m.position + Vector3.UP * 14.0)
			parler(m, "rocher")

## Vérifications faites 5 fois par seconde : crevasses, caches, radio, arrivée.
func _controler() -> void:
	var t := tete()
	for m in vivantes():
		if m.volant or m is Giravion and m.en_vol():
			continue
		m.a_portee_radio = magnetique < 0.5 or m == t or m.position.distance_to(t.position) < trajet.portee_radio_orage
		for c in relief.crevasses:
			var d: float = c.pos.distance_to(m.position)
			if d > 190.0:
				continue
			# la machine de tête sonde le sol devant elle en roulant
			if not c.vue and m == t and d < c.rayon + 40.0:
				relief.reveler(c)
				recalculer_routes()
				parler(m, "crevasse_vue")
			if m is Mecha and not m.au_sol: # il est en train de sauter par-dessus
				continue
			if m.bloquee <= 0.0 and not c.has("prise_%s" % m.name) and relief.dans_crevasse(m.position + m.avant() * m.demi_long * 0.5, c):
				c["prise_%s" % m.name] = true # une même crevasse ne piège qu'une fois chaque machine
				relief.reveler(c)
				m.bloquee = 1.6 if m is Mecha else 4.5
				m.blesser(trajet.degats_crevasse, m.position)
				camera.secouer(8.0, m.position)
				parler(m, "crevasse_chute")
				Sons.jouer_ici("explosion_grosse", m.position, 0.7)
				recalculer_routes()
		for c in relief.caches:
			if c.pleine and m.position.distance_to(c.pos) < 85.0:
				c.pleine = false
				for a in vivantes():
					if a.position.distance_to(c.pos) < 330.0: # tout le convoi proche en profite
						a.energie = minf(a.energie + a.fiche.energie * 0.6, a.fiche.energie)
				_ouvrir_cache(m)
				effets.onde(c.pos + Vector3.UP * 6.0, 120.0, Jeu.VERT)
				Sons.jouer("recolte")
		if m.energie < m.fiche.energie * 0.25 and not _alertes.get([m, "e"], false):
			_alertes[[m, "e"]] = true
			parler(m, "energie_basse", {}, 1.0)
		elif m.energie > m.fiche.energie * 0.4:
			_alertes[[m, "e"]] = false
		if blizzard > 0.6 and m.exposition > 0.7:
			parler(m, "expose", {}, 16.0)
	_verifier_fin()

## Ce que « m » peut percuter autour de lui : {n, pos, rayon, masse, vit}. Une masse INF ne bouge pas.
func obstacles(m: Machine) -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	for a in machines:
		if a == m or a.volant or not a.vivant or Machine._plat(a.position - m.position).length() > 80.0:
			continue
		var haut := 55.0 if a is Mecha else 26.0
		if m.position.y > a.position.y + haut or m.position.y < a.position.y - 14.0:
			continue
		var bouts := [0.0] if a.demi_long < 24.0 else [-0.55, 0.55] # un camion est long : deux cercles
		for k in bouts:
			l.append({"n": a, "pos": a.position + a.avant() * a.demi_long * k, "rayon": minf(a.demi_large, 16.0), "masse": a.fiche.masse, "vit": a.vitesse_reelle()})
	return l

## L'objet « o » vient d'être percuté. « part » : part de sa coque qu'il perd.
func percuter(o: Dictionary, part: float, ou: Vector3, _elan: Vector3) -> void:
	if part * o.n.fiche.fragilite > 0.01:
		o.n.blesser(part * o.n.fiche.fragilite * o.n.fiche.coque, ou)

func recalculer_routes() -> void:
	for m in vivantes():
		if m.route.size() > 1:
			var r := relief.chemin(m.position, m.destination())
			if r.size() > 1:
				r.remove_at(0)
			if not r.is_empty():
				m.route = r

func _sur_perte(m: Machine) -> void:
	if commandes.conduite == m:
		commandes.rendre_commandes()
	var autre: Machine = null
	for a in vivantes():
		autre = a
	message.emit("Signal perdu : %s (%s)" % [m.fiche.ia, m.fiche.nom], Jeu.ENNEMI)
	if m.fiche.habitee:
		_finir(false)
	elif autre:
		parler(tete(), "perte", {"nom": m.fiche.ia})

## Ce que le sonar trouve en plus des crevasses (minerai, dans la mission de colonisation).
func sonder(_p: Vector3, _rayon: float) -> int:
	return 0

func _finir(victoire: bool) -> void:
	if fini:
		return
	fini = true
	commandes.rendre_commandes()
	await get_tree().create_timer(2.5, false).timeout
	terminee.emit(victoire)

# ------------------------------------------------------------------ neige et traces de roues
func _creer_neige() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var c := BoxMesh.new()
	c.size = Vector3.ONE * 1.5
	mm.mesh = c
	mm.instance_count = 1100
	for i in 1100:
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(randf(), randf(), randf()) * 900.0))
	_neige = ShaderMaterial.new()
	_neige.shader = preload("res://shaders/neige.gdshader")
	_neige.set_shader_parameter("couleur", trajet.flocons.darkened(0.12))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = _neige
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3.ONE * -20000, Vector3.ONE * 40000)
	add_child(n)

func _creer_traces() -> void:
	_traces.transform_format = MultiMesh.TRANSFORM_3D
	var c := BoxMesh.new()
	c.size = Vector3(5.0, 0.5, 7.0)
	_traces.mesh = c
	_traces.instance_count = 1400
	_traces.visible_instance_count = 0
	var m := StandardMaterial3D.new()
	m.albedo_color = trajet.sol_1.darkened(0.38)
	m.roughness = 1.0
	var n := MultiMeshInstance3D.new()
	n.multimesh = _traces
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3.ONE * -20000, Vector3.ONE * 40000)
	add_child(n)

func traces(p: Vector3, cap: float, ecart: float) -> void:
	for s in [-1.0, 1.0]:
		var q: Vector3 = p + Vector3(cos(cap), 0, -sin(cap)) * ecart * s
		q.y = snappedf(relief.hauteur(q.x, q.z), Relief.PAS) + 0.2
		_traces.set_instance_transform(_num_trace, Transform3D(Basis(Vector3.UP, cap), q))
		_num_trace = (_num_trace + 1) % _traces.instance_count
		_traces.visible_instance_count = maxi(_traces.visible_instance_count, _num_trace)
