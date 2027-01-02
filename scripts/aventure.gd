## Mode Aventure dans l'espace : le joueur mine, commerce et survit avec les vaisseaux qu'il a dessinés.
## « principal » est le vaisseau sorti du hangar ; il peut en transporter d'autres. « vaisseau » est celui que l'on pilote.
## Les réglages les plus utiles sont dans les constantes ci-dessous.
class_name Aventure
extends Partie

enum Outil { FOREUSE, CANONS, GRAPPIN, DRONES }
enum Evenement { CALME, ERUPTION, IONIQUE }

const SECTEUR := "res://donnees/secteurs/aventure_01.tres"
const NOMS_OUTILS := ["Foreuse", "Canons", "Grappin", "Drones"]

## Réserves consommées par seconde.
const CARBURANT := 0.5
const CARBURANT_TURBO := 1.1
## Forage : portée, et gain quand on vise la faille.
const PORTEE_FORAGE := 430.0
const GAIN_FAILLE := 3.0
## Distance pour accoster.
const RAYON_COMPTOIR := 340.0
## Délais en secondes, au hasard entre les deux.
const DELAI_EVENEMENT := Vector2(420, 720)
## Part des événements qui sont des éruptions solaires. Les autres sont des orages ioniques.
const PART_ERUPTION := 0.35
const DELAI_RAID := Vector2(120, 200)
const DEGATS_ERUPTION := 14.0
## Camouflé, il faut ce temps pour que les bandits abandonnent.
const OUBLI_BANDITS := 9.0

var vaisseau: Vaisseau
var principal: Vaisseau
## Vaisseaux en vol : numéro dans Profil.flotte -> vaisseau.
var en_vol := {}
var bilan := {}      ## caractéristiques du vaisseau piloté
var reserves := {}   ## caractéristiques du vaisseau principal : air, carburant et soute sont communs
var comptoirs: Array[Dictionary] = [] ## {pos, id, fiche}
var outil := Outil.FOREUSE
var chaleur := 0.0
var surchauffe := 0.0
## Astéroïde visé : {id, point}, et si l'on est sur sa faille.
var vise := {}
var sur_faille := false
var recolte := Recolte.new()           ## blocs qui dérivent, bras articulé et harpon
var evenement := Evenement.CALME
var reste_evenement := 0.0            ## temps avant la fin (ou le début, pendant l'alerte)
var alerte_eruption := 0.0
var a_l_abri := true
var raid_menace := 0.0                ## temps laissé par les bandits pour payer
var consignes := ConsignesVol.new(self) ## ordres de la roue
var patrouilles := Patrouilles.new(self) ## les deux factions
var limite := Limite.new()            ## compte à rebours quand on sort du secteur
var _attente := 2.4                   ## temps laissé pour voir l'explosion
var _cause := ""                      ## ce qui a détruit le vaisseau, si ce n'est ni un tir ni l'asphyxie
var _bandits: Array[Vaisseau] = []
var _prochain_evenement := 90.0
var _prochain_raid := 100.0
var _force_eruption := 0.0
var _force_ionique := 0.0
var _conseils := {}
var _matieres := {}
var _reste := 0.0
var _son_forage := 0.0
var _taille_bloc := 2

## Vrai quand la carte est prête : le réseau peut y montrer les autres.
var ouverte := false
## Vrai : on est dans l'arène d'une rencontre (rencontre.gd), sans habitats ni planètes.
var arene := false
## Bout du rayon de la foreuse, pour que les autres le voient. Zéro = éteinte.
var rayon_foreuse := Vector3.ZERO

func _ready() -> void:
	Profil.assurer()
	Jeu.orbite = self
	solo = false
	arene = Reseau.rencontre.en_jeu()
	secteur = load(Reseau.rencontre.mode.secteur if arene else SECTEUR).duplicate()
	secteur.graine = Reseau.rencontre.graine if arene else Profil.graine
	projectiles.partie = self
	add_child(recolte)
	recolte.installer(self)
	effets.camera = camera
	Sons.milieu(false)
	camera.rendu = rendu
	camera.limite = secteur.taille * 0.5
	terrain.generer(secteur)
	terrain.etirer(secteur.epaisseur)
	rendu.fond.set_shader_parameter("couleur_1", secteur.couleur_nebuleuse_1)
	rendu.fond.set_shader_parameter("couleur_2", secteur.couleur_nebuleuse_2)
	if arene:
		_degager_departs()
	else:
		_placer_comptoirs()
	_garnir_asteroides()
	if not Profil.primes.has("nid") and not Reseau.actif():
		for p in terrain.positions_nids:
			nids.append(ajouter(secteur.nid, Vaisseau.ENNEMI, p, randf() * TAU))
			for i in secteur.garnison.size():
				var a := TAU * i / secteur.garnison.size()
				ajouter(secteur.garnison[i], Vaisseau.ENNEMI, p + Vector3(sin(a), randf_range(-0.4, 0.4), cos(a)) * randf_range(130, 240), a).role = Vaisseau.Role.GARDE
	commandes.installer(self)
	interface.installer(self)
	Reseau.nouvelle.connect(message.emit)
	if arene:
		preparer_manche()
	else:
		repartir()
	ouverte = true

# ------------------------------------------------------------------ mise en place
func _placer_comptoirs() -> void:
	var m := secteur.taille * 0.5
	if terrain._station: # remplacée par le premier habitat
		terrain._station.visible = false
	for id: String in Profil.comptoirs():
		var f: DonneesComptoir = Profil.comptoirs()[id]
		var p := Vector3(f.place.x * m, 0, f.place.y * m)
		if comptoirs.is_empty(): # la station de la carte est le port de départ
			p = terrain.station_pos
		elif not f.mobile:
			for i in terrain.rochers.size():
				if terrain.rochers[i].rayon > 0.0 and Vector2(terrain.rochers[i].pos.x - p.x, terrain.rochers[i].pos.z - p.z).length() < 420.0:
					terrain.retirer_rocher(i)
		var n := MeshInstance3D.new()
		n.mesh = LecteurVox.charger(f.modele).maillage
		n.material_override = terrain._matiere
		n.scale = Vector3.ONE * f.echelle
		var pivot := Node3D.new()
		pivot.position = p + Vector3(0, -34, 0)
		pivot.rotation.y = f.place.x * 3.0 + 0.6
		pivot.add_child(n)
		add_child(pivot)
		comptoirs.append({"pos": p, "id": id, "fiche": f, "noeud": n, "pivot": pivot})
	_voyager(0.0)

## Les habitats sont des corps pleins : on s'y cogne.
func obstacles(v: Vaisseau) -> Array[Dictionary]:
	var l := super(v)
	for c in comptoirs:
		if Vector2(c.pivot.position.x - v.position.x, c.pivot.position.z - v.position.z).length() < 420.0:
			var t: Vector3 = LecteurVox.charger(c.fiche.modele).taille * c.fiche.echelle * 0.5
			var r := (t.x + t.z) * 0.36 if t.z < t.x * 1.8 else t.z * 0.9
			l.append({"n": null, "pos": c.pivot.position, "l": r, "w": r if t.z < t.x * 1.8 else t.x * 0.9, "h": t.y, "cap": c.pivot.rotation.y, "masse": INF, "vit": Vector3.ZERO})
	return l

## Vitesse du marchand, en unités par seconde.
const VITESSE_CARAVANE := 34.0

## Le marchand va d'un habitat à l'autre. Il s'arrête quand on l'approche.
func _voyager(delta: float) -> void:
	for c in comptoirs:
		var f: DonneesComptoir = c.fiche
		c.noeud.rotate_object_local(f.axe.normalized(), f.rotation_par_s * TAU * delta)
		if not f.mobile:
			continue
		var etapes := comptoirs.filter(func(e: Dictionary) -> bool: return not e.fiche.mobile)
		if is_instance_valid(vaisseau) and Vector2(vaisseau.position.x - c.pos.x, vaisseau.position.z - c.pos.z).length() > RAYON_COMPTOIR * 1.25:
			Profil.caravane += VITESSE_CARAVANE * delta
		if Reseau.actif(): # la même place pour tous : elle ne s'arrête pas
			Profil.caravane = Reseau.caravane()
		var tour := 0.0
		for i in etapes.size():
			tour += etapes[i].pos.distance_to(etapes[(i + 1) % etapes.size()].pos)
		var d := fmod(Profil.caravane + tour * 0.12, tour)
		for i in etapes.size():
			var a: Vector3 = etapes[i].pos
			var b: Vector3 = etapes[(i + 1) % etapes.size()].pos
			var l := a.distance_to(b)
			if d > l:
				d -= l
				continue
			var cote := (b - a).normalized().rotated(Vector3.UP, PI / 2)
			c.pos = a.lerp(b, d / l) + cote * (420.0 + 160.0 * sin(d / l * PI)) # il passe au large
			c.pivot.position = c.pos + Vector3(0, -30, 0)
			c.pivot.rotation.y = atan2(-(b - a).x, -(b - a).z)
			break

## Donne un minerai à chaque astéroïde, toujours le même pour une partie donnée.
func _garnir_asteroides() -> void:
	var choix := []
	var total := 0.0
	for id: String in Profil.ressources():
		var f := Profil.ressource(id)
		if f.frequence > 0.0:
			total += f.frequence
			choix.append([id, total])
	var cube := BoxMesh.new()
	for i in terrain.rochers.size():
		var r := terrain.rochers[i]
		if r.rayon <= 0.0:
			continue
		var rng := RandomNumberGenerator.new() # chaque rocher a son tirage : vider l'un ne change pas les autres
		rng.seed = hash([Profil.graine, i])
		var t := rng.randf() * total
		for c in choix:
			if t <= c[1]:
				r["matiere"] = c[0]
				break
		r["stock"] = r.rayon * rng.randf_range(0.6, 0.95)
		r["faille"] = Vector3.ZERO
		r["change"] = 0.0
		if Reseau.actif():
			r.stock = minf(r.stock, float(Reseau._stocks.get(i, INF)))
		if Profil.epuises.has(str(i)):
			terrain.retirer_rocher(i)
			continue
		# roche nue, sauf la glace qui a ses veines claires
		var mod := LecteurVox.charger("res://modeles/asteroide_%d.vox" % ((4 if r.rayon > 24.0 else 2) if r.matiere == "2_glace" else (3 if r.rayon > 24.0 else 1)))
		r.noeud.mesh = mod.maillage
		r.noeud.scale = Vector3.ONE * r.rayon / ((mod.taille.x + mod.taille.z) * 0.25)
		var mat := _matiere_de(r.matiere)
		var pepites := SurfaceTool.new() # un seul maillage par astéroïde : la carte graphique ne reçoit qu'un ordre au lieu de sept
		for k in rng.randi_range(5, 9) if r.pos.y > -300.0 else rng.randi_range(3, 5): # des pépites de couleur : on reconnaît le minerai à l'œil
			var cote := rng.randf_range(3.0, 6.5)
			var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
			var ou: Vector3 = d * r.rayon / r.noeud.scale.x * rng.randf_range(0.8, 0.98)
			var tour := Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU)
			pepites.append_from(cube, 0, Transform3D(tour.scaled_local(Vector3.ONE * cote), ou))
		var n := MeshInstance3D.new()
		n.mesh = pepites.commit()
		n.material_override = mat
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r.noeud.add_child(n)

func _matiere_de(id: String) -> StandardMaterial3D:
	if not _matieres.has(id):
		var m := StandardMaterial3D.new()
		m.albedo_color = Profil.ressource(id).couleur
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = 0.35
		_matieres[id] = m
	return _matieres[id]

## Sortie d'un comptoir, au début ou après une escale.
func repartir() -> void:
	fini = false
	for v in en_vol.values():
		if is_instance_valid(v):
			flottes[0].erase(v)
			v.queue_free()
	en_vol.clear()
	for b in _bandits:
		if is_instance_valid(b):
			flottes[1].erase(b)
			b.queue_free()
	_bandits.clear()
	raid_menace = 0.0
	reserves = Profil.plan.bilan()
	var c := comptoirs[0]
	for d in comptoirs:
		if d.id == Profil.comptoir:
			c = d
	var a: float = atan2(c.pos.x, c.pos.z) # le nez vers le centre de la carte
	var p: Vector3 = c.pos + Vector3(-sin(a), 0, -cos(a)) * 250.0
	var petit := Profil.vaisseau_amarre()
	if petit != Profil.actif: # le grand vaisseau est resté au large : on repart avec celui qu'on avait amarré
		var o: Array = Profil.au_large
		principal = _sortir(Profil.actif, Vector3(o[0], o[1], o[2]), o[3])
		vaisseau = _sortir(petit, p, a)
	else:
		principal = _sortir(Profil.actif, p, a)
		if principal.demi_long > 70.0: # un géant part de plus loin, sinon il toucherait l'habitat
			principal.position = c.pos + Vector3(-sin(a), 0, -cos(a)) * (180.0 + principal.demi_long)
		vaisseau = principal
	Profil.amarre = -1
	Profil.au_large = []
	_placer_balises()
	chaleur = 0.0
	surchauffe = 0.0
	evenement = Evenement.CALME
	alerte_eruption = 0.0
	_prochain_evenement = randf_range(DELAI_EVENEMENT.x, DELAI_EVENEMENT.y)
	_prochain_raid = randf_range(DELAI_RAID.x, DELAI_RAID.y)
	camera.aller_a(p, true)
	camera.zoomer(500.0, true)
	camera._placer(0.0)
	piloter(vaisseau)
	message.emit("%s, départ autorisé" % c.fiche.nom, Jeu.VERT)
	if bilan.forage > 0.0:
		conseil("mine", "Approche un astéroïde et garde {tirer} enfoncé sur sa faille brillante")

## Une balise plantée sur chaque planète où le joueur a une base : planète -> balise.
var balises := {}

func _placer_balises() -> void:
	for id: String in balises.keys():
		if not Profil.colonies.has(id) or not Profil.colonies[id].active():
			balises[id].queue_free()
			balises.erase(id)
	for a in terrain.planetes:
		var id := Profil.planete_id(a.fiche)
		if balises.has(id) or not Profil.colonies.has(id) or not Profil.colonies[id].active():
			continue
		var b := Balise.new()
		terrain.add_child(b)
		b.position = a.pos + Vector3(0, a.rayon, 0) # au pôle, visible de tous les côtés
		b.installer(900.0, 34.0)
		balises[id] = b

# ------------------------------------------------------------------ rencontres : équipes et vagues
var observe: Vaisseau                 ## éliminé, on regarde ce vaisseau
var _souris_vue := Vector2.ZERO
var _relance := 0.0
var _place_depart := Vector3.ZERO

func _pilote_en_vie() -> bool:
	return not fini and is_instance_valid(vaisseau) and vaisseau.vivant

## Aucun rocher là où les camps apparaissent.
func _degager_departs() -> void:
	if terrain._station:
		terrain._station.visible = false
	var e: float = Reseau.rencontre.mode.ecart * 0.5
	for p in [Vector3.ZERO, Vector3(0, 0, e), Vector3(0, 0, -e)]:
		for i in terrain.rochers.size():
			var r := terrain.rochers[i]
			if r.rayon > 0.0 and Vector2(r.pos.x - p.x, r.pos.z - p.z).length() < 620.0 + r.rayon:
				terrain.retirer_rocher(i)

## Début d'une manche ou d'une vague. Dans une vague, celui qui a tenu reste où il est : on répare et on recharge sur place.
func preparer_manche() -> void:
	var r := Reseau.rencontre
	interface.fermer_resultat()
	for i in Profil.flotte.size():
		if i == Profil.actif or i in en_vol:
			Profil.flotte[i].coque = 1.0
			Profil.flotte[i].organes = {}
			Profil.flotte[i].munitions = {}
	reserves = Profil.plan.bilan()
	Profil.oxygene = reserves.oxygene
	Profil.carburant = reserves.carburant
	if _cale_avant == null:
		_cale_avant = Profil.cale
	Profil.cale = {}
	if r.en_vagues() and _pilote_en_vie():
		for v: Vaisseau in en_vol.values():
			v.remettre_a_neuf()
		_place_depart = vaisseau.position
	else:
		_sortir_dans_l_arene(r.place(r.moi()))
	r.demander("arrive", r.manche)

## La soute et les vaisseaux du joueur, comme avant la rencontre.
var _cale_avant: Variant = null

func rendre_profil() -> void:
	if _cale_avant != null:
		Profil.cale = _cale_avant
		_cale_avant = null
	for v in Profil.flotte:
		v.coque = 1.0
		v.organes = {}
		v.munitions = {}
	Profil.sauver()

func _sortir_dans_l_arene(ou: Array) -> void:
	for v in en_vol.values():
		if is_instance_valid(v):
			flottes[0].erase(v)
			v.queue_free()
	en_vol.clear()
	for b in _bandits:
		if is_instance_valid(b):
			flottes[1].erase(b)
			b.queue_free()
	_bandits.clear()
	projectiles.tirs.clear()
	fini = false
	observe = null
	camera.pilote = null
	principal = _sortir(Profil.actif, ou[0], ou[1])
	principal.visee = ou[1]
	_place_depart = ou[0]
	camera.aller_a(ou[0], true)
	camera._placer(0.0)
	piloter(principal)

func commencer_manche() -> void:
	var r := Reseau.rencontre
	if not _pilote_en_vie():
		return
	Sons.jouer("alerte", 0.6)
	if r.en_vagues():
		_lancer_vague()

## Mes assaillants arrivent. Les alliés voient les leurs, et peuvent tirer sur tous.
func _lancer_vague() -> void:
	var r := Reseau.rencontre
	var f := Rencontre.force(vaisseau.fiche)
	var l := r.composer_vague(f)
	var a := TAU * absf(sin(r.graine * 0.37 + r.manche * 2.1)) + r.dedans.find(r.moi()) * 0.5
	var centre := vaisseau.position * 0.6 + Vector3(sin(a), 0, cos(a)) * 1500.0
	for i in l.size():
		_ajouter_assaillant(l[i], centre + Vector3((i - (l.size() - 1) * 0.5) * 110.0, randf_range(-90, 90), 0).rotated(Vector3.UP, a), 1.0)
	if r.manche == r.mode.vagues and r.dedans[0] == r.moi():
		var b := _ajouter_assaillant(r.mode.boss, centre + Vector3(sin(a), 0, cos(a)) * 700.0, 1.0)
		b.coque_max = clampf(r.force_commune(f) * 4.5, 1500.0, r.mode.boss.coque)
		b.coque = b.coque_max
		b.bouclier_max = minf(b.bouclier_max, b.coque_max * 0.15)
		b._boucliers = b.bouclier_max
		b.bouclier = b.bouclier_max
	r.demander("vague", r.manche)

func _ajouter_assaillant(f: DonneesVaisseau, p: Vector3, coque_part: float) -> Vaisseau:
	var m := secteur.taille * 0.47
	p = p.clamp(Vector3(-m, -900, -m), Vector3(m, 900, m))
	var d := vaisseau.position - p
	var b := ajouter(f, Vaisseau.ENNEMI, p, atan2(-d.x, -d.z))
	b.hauteur = p.y
	b.altitude = p.y
	b.arriver_en_saut()
	b.coque = b.coque_max * coque_part
	b.role = Vaisseau.Role.ASSAUT
	b.repere = true
	_bandits.append(b)
	b.attaquer(vaisseau)
	return b

## À chaque image : on tient les vaisseaux au départ, on relance les assaillants, on suit un allié si l'on est tombé.
func _tenir_arene(delta: float) -> void:
	var r := Reseau.rencontre
	if not r.en_jeu():
		return
	_bandits = _bandits.filter(func(b: Variant) -> bool: return is_instance_valid(b) and b.vivant)
	if not _pilote_en_vie():
		_observer(delta)
		return
	if r.etape == Rencontre.Etape.DEPART:
		vaisseau.figer()
		vaisseau.gachette = false
		vaisseau.position = _place_depart
		vaisseau.hauteur = _place_depart.y
		vaisseau.altitude = _place_depart.y
	_relance -= delta
	if _relance <= 0.0:
		_relance = 1.0
		for b in _bandits:
			b.repere = true
			if b.ordre != Vaisseau.Ordre.ATTAQUER or not is_instance_valid(b.cible) or not b.cible.vivant:
				b.attaquer(vaisseau)

## Notre vaisseau est détruit : nos assaillants passent à un allié, et on regarde la suite.
func _tomber() -> void:
	var r := Reseau.rencontre
	var allies := r.vivants.filter(func(p: int) -> bool: return p != r.moi() and Reseau.allie(p))
	r.demander("tombe", r.manche)
	Sons.jouer("defaite", 0.5)
	if r.en_vagues() and not allies.is_empty() and not _bandits.is_empty():
		var l := []
		for b in _bandits:
			if is_instance_valid(b) and b.vivant:
				l.append([b.fiche.resource_path.get_file().get_basename(), b.position, b.coque / b.coque_max, b.coque_max])
				flottes[1].erase(b)
				b.queue_free()
		_bandits.clear()
		Reseau.rencontre.confier.rpc_id(allies[randi() % allies.size()], l)

## Les assaillants d'un allié tombé s'en prennent à nous.
func adopter(l: Array) -> void:
	for x in l.slice(0, 12):
		if x is Array and x.size() == 4 and x[0] is String and x[1] is Vector3 and ResourceLoader.exists(Jeu.DOSSIER_VAISSEAUX + x[0].get_file() + ".tres"):
			var b := _ajouter_assaillant(load(Jeu.DOSSIER_VAISSEAUX + x[0].get_file() + ".tres"), x[1], 1.0)
			b.coque_max = clampf(float(x[3]), 10.0, 30000.0)
			b.coque = b.coque_max * clampf(float(x[2]), 0.02, 1.0)

func _observer(_delta: float) -> void:
	if is_instance_valid(observe) and observe.vivant:
		camera.tourner(_souris_vue, -1.2, 1.2)
	else:
		observer_suivant()
	_souris_vue = Vector2.ZERO

func observer_suivant() -> void:
	var l := amis.filter(func(v: Variant) -> bool: return is_instance_valid(v) and v.vivant)
	if l.is_empty():
		if is_instance_valid(camera.pilote) and camera.pilote != observe:
			return
		observe = null
		camera.pilote = null
		return
	observe = l[(l.find(observe) + 1) % l.size()]
	observe.visee = observe.cap
	camera.tangage = -0.12
	camera.pilote = observe
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func souris_vue(d: Vector2) -> void:
	_souris_vue += d

## La rencontre est jouée : résultat, puis retour au salon.
func finir_rencontre() -> void:
	if is_instance_valid(vaisseau):
		vaisseau.gachette = false
	for b in _bandits:
		if is_instance_valid(b):
			flottes[1].erase(b)
			b.queue_free()
	_bandits.clear()
	fini = true
	commandes.rendre_commandes()
	camera.pilote = null
	observe = null
	rendre_profil()
	interface.resultat()

# ------------------------------------------------------------------ plusieurs vaisseaux
func _sortir(i: int, p: Vector3, angle: float) -> Vaisseau:
	var plan: Plan = Profil.flotte[i].plan
	var v := ajouter(plan.fiche(Profil.cle_modele(i)), Vaisseau.JOUEUR, p, angle)
	v.coque = v.coque_max * clampf(Profil.flotte[i].coque, 0.05, 1.0)
	v.bonus_degats = plan.fiche_gabarit().degats
	v.armature.lire(Profil.flotte[i].get("organes", {}))
	v.armature.marquer(v._matiere)
	v.set_meta("numero", i)
	v.chargeurs = Chargeurs.du_plan(plan, Profil.flotte[i].get("munitions", {}))
	v.reserve.chargeurs = v.chargeurs
	en_vol[i] = v
	if not v.fiche.drones.is_empty():
		v.escadrille = Escadrille.new()
		add_child(v.escadrille)
		v.escadrille.installer(v, v.fiche.drones)
		escadrilles.append(v.escadrille)
	return v

func piloter(v: Vaisseau) -> void:
	vaisseau = v
	for m in ["rentre", "libre", "consigne"]:
		v.remove_meta(m)
	bilan = Profil.flotte[v.get_meta("numero")].plan.bilan()
	groupe = ""
	var l := _outils_possibles()
	if not outil in l:
		outil = (l[0] if not l.is_empty() else Outil.CANONS) as Outil
	commandes.conduire(v)

## Vaisseaux transportés qui n'ont pas encore décollé.
func a_quai() -> Array[int]:
	if Reseau.rencontre.par_equipes():
		return []
	return Profil.embarques().filter(func(i: int) -> bool: return not en_vol.has(i))

## Vaisseau de l'escadre que la touche L lancera ou rappellera : son numéro dans Profil.flotte.
var choix_pont := -1

## L'escadre du pont : tous les vaisseaux transportés, sauf ceux qui sont détruits.
func escadre() -> Array[int]:
	if Reseau.rencontre.par_equipes():
		return []
	return Profil.embarques() if Profil.pont() > 0 else ([] as Array[int])

## Le choix de la touche L. S'il n'existe plus, le premier vaisseau à quai, sinon le premier de la liste.
func choix_du_pont() -> int:
	var l := escadre()
	if not choix_pont in l:
		var quai := a_quai()
		choix_pont = quai[0] if not quai.is_empty() else (l[0] if not l.is_empty() else -1)
	return choix_pont

## Touche K : le vaisseau suivant de la liste.
func choisir_sur_le_pont() -> void:
	var l := escadre()
	if l.size() < 2:
		Sons.jouer("refus", 0.5)
		return
	choix_pont = l[(l.find(choix_du_pont()) + 1) % l.size()]
	Sons.jouer("clic", 0.6)

## Il rentre tout seul et se pose sur le pont.
func rappeler(v: Vaisseau, dire := true) -> void:
	v.set_meta("rentre", true)
	for m in ["libre", "consigne"]:
		v.remove_meta(m)
	v.arreter()
	if not dire:
		return
	message.emit("%s rentre au pont" % v.fiche.nom, Jeu.TEXTE_DOUX)
	Sons.jouer("ordre", 0.6)

## Ce que fait un vaisseau de l'escadre, pour l'affichage.
func etat_de(i: int) -> String:
	if not en_vol.has(i):
		return "À bord"
	var v: Vaisseau = en_vol[i]
	if v == vaisseau and commandes.conduite == v:
		return "Aux commandes"
	if v.has_meta("rentre"):
		return "Rentre"
	if v.has_meta("consigne"):
		return {"attaquer": "Attaque", "chasser": "Attaque libre", "tenir": "En poste", "patrouiller": "Patrouille", "miner": "Mine"}[v.get_meta("consigne").id]
	if v.ordre == Vaisseau.Ordre.ATTAQUER:
		return "Attaque"
	return "En poste" if v.has_meta("libre") else "Escorte"

## Touche L, depuis le géant : il lance le vaisseau choisi, qui l'escorte, ou il le rappelle. Le joueur garde ses commandes.
## Depuis un petit vaisseau : il se pose sur le pont.
func lancer_ou_apponter() -> void:
	if not is_instance_valid(principal) or fini:
		return
	if Reseau.rencontre.par_equipes():
		message.emit("Un vaisseau par pilote dans ce mode", Jeu.TEXTE_DOUX)
		Sons.jouer("refus", 0.5)
		return
	if vaisseau != principal:
		if vaisseau.position.distance_to(principal.position) > principal.demi_long + 190.0:
			message.emit("Trop loin de %s pour apponter" % principal.fiche.nom, Jeu.TEXTE_DOUX)
			Sons.jouer("refus")
			return
		var rentre := vaisseau
		piloter(principal)
		_ranger_vaisseau(rentre)
		return
	var i := choix_du_pont()
	if i < 0:
		message.emit("Aucun vaisseau sur le pont" if Profil.pont() > 0 else "Il faut un pont d'envol pour transporter des vaisseaux", Jeu.TEXTE_DOUX)
		Sons.jouer("refus")
		return
	if en_vol.has(i): # déjà dehors : L le fait rentrer, ou annule son retour
		if en_vol[i].has_meta("rentre"):
			en_vol[i].remove_meta("rentre")
			Sons.jouer("ordre", 0.6)
		else:
			rappeler(en_vol[i])
		return
	lancer(i)

## Le géant lance ce vaisseau. Faux si le pont est cassé.
func lancer(i: int) -> bool:
	if principal.armature.genre_mort(DonneesModule.Genre.PONT):
		message.emit(Touches.texte("Pont d'envol en panne : répare ({reparer})"), Jeu.ENNEMI)
		Sons.jouer("refus")
		return false
	var k := en_vol.size() # en alternant les bords, pour que deux lancés de suite ne se touchent pas
	var cote := principal.avant().rotated(Vector3.UP, PI / 2.0 if k % 2 else -PI / 2.0)
	var v := _sortir(i, principal.position + cote * (principal.demi_large + 34.0) + principal.avant() * principal.demi_long * 0.3 * (k % 3 - 1) + Vector3.UP * 12.0, principal.cap)
	v.vel = principal.vel + principal.avant() * 60.0
	effets.onde(v.position, 60.0, Jeu.JOUEUR)
	Sons.jouer("largage")
	var quai := a_quai() # prêt pour le suivant
	if not quai.is_empty():
		choix_pont = quai[0]
	conseil("escorte", "Il t'escorte. Garde {ordres} enfoncé pour lui donner un ordre")
	return true

func _ranger_vaisseau(v: Vaisseau) -> void:
	if v.escadrille:
		v.escadrille.tout_ranger()
	var i: int = v.get_meta("numero")
	Profil.flotte[i].coque = v.coque / v.coque_max
	Profil.flotte[i].organes = v.armature.ecrire()
	Profil.flotte[i].munitions = {} # rechargé sur le pont
	en_vol.erase(i)
	flottes[0].erase(v)
	effets.onde(v.position, 50.0, Jeu.VERT)
	Sons.jouer("achat")
	v.queue_free()

## Touche Tab : passer d'un vaisseau à l'autre.
func changer_de_vaisseau() -> void:
	var l := en_vol.values()
	if l.size() < 2:
		Sons.jouer("refus")
		return
	piloter(l[(l.find(vaisseau) + 1) % l.size()])

## Vue d'ensemble : on prend les commandes du vaisseau sélectionné, comme au sol.
func piloter_la_selection() -> void:
	for v: Vaisseau in commandes.selection:
		if v in en_vol.values():
			piloter(v)
			return
	piloter(vaisseau)

## Les vaisseaux que l'on ne pilote pas suivent, sauf quand ils se battent.
func _escorter() -> void:
	var k := 0
	for v: Vaisseau in en_vol.values():
		if v == vaisseau or not v.vivant:
			continue
		if v.has_meta("rentre") and v != principal:
			if v.position.distance_to(principal.position) < principal.demi_long + 190.0:
				_ranger_vaisseau(v)
			else:
				v.aller(principal.position)
				v.altitude = principal.hauteur
			continue
		if v != principal and v.chargeurs.a_sec() and is_instance_valid(principal): # plus rien à tirer : il va se recharger
			rappeler(v, false)
			message.emit("%s : plus de munitions, je rentre" % v.fiche.nom, Jeu.ACCENT)
			continue
		if consignes.conduire(v):
			continue
		if v.has_meta("libre"): # il a reçu un ordre depuis la vue d'ensemble : il n'escorte plus
			continue
		k += 1
		if v.ordre == Vaisseau.Ordre.ATTAQUER:
			continue
		var gros := v == principal
		var loin := (principal.demi_long + 260.0) if gros else 70.0 + 45.0 * k
		var place := vaisseau.position - vaisseau.avant() * loin * 0.7 + vaisseau.avant().rotated(Vector3.UP, PI / 2) * loin * (0.8 if k % 2 else -0.8)
		if v.position.distance_to(place) > (320.0 if gros else 40.0):
			v.aller(place)
		v.altitude = vaisseau.hauteur

func masse_relative() -> float:
	return clampf(bilan.masse / 75.0, 0.5, 2.4)

## Un conseil, donné une seule fois par partie.
func conseil(cle: String, texte: String) -> void:
	if not Profil.primes.has("conseil:" + cle):
		Profil.primes["conseil:" + cle] = true
		message.emit(Touches.texte(texte), Jeu.JOUEUR)

func _appliquer_bonus(_v: Vaisseau, _neuf := false) -> void:
	pass # les caractéristiques viennent du dessin

func _outils_possibles() -> Array[int]:
	var l: Array[int] = []
	if bilan.forage > 0.0: l.append(Outil.FOREUSE)
	if bilan.canons > 0: l.append(Outil.CANONS)
	if bilan.grappin > 0.0: l.append(Outil.GRAPPIN)
	if not bilan.drones.is_empty(): l.append(Outil.DRONES)
	return l

func choisir_outil(o: int) -> void:
	for p in postes():
		if p.outil == o:
			prendre(p)
			return
	message.emit("%s : il te faut la pièce" % NOMS_OUTILS[o], Jeu.TEXTE_DOUX)
	Sons.jouer("refus")

## Armes tenues à la main : un nom d'arme, ou vide pour toutes. Les autres tirent toutes seules.
var groupe := ""

## Ce que donnent les chiffres : toutes les armes, chaque type d'arme, puis la foreuse et le grappin.
func postes() -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	var types := []
	for a in vaisseau.fiche.armes if is_instance_valid(vaisseau) else []:
		if not a.nom in types:
			types.append(a.nom)
	if types.size() == 1:
		l.append({"nom": types[0], "outil": Outil.CANONS, "groupe": ""})
	elif types.size() > 1:
		l.append({"nom": "Tout", "outil": Outil.CANONS, "groupe": ""})
		for t in types:
			l.append({"nom": t, "outil": Outil.CANONS, "groupe": t})
	for o in _outils_possibles():
		if o != Outil.CANONS:
			l.append({"nom": NOMS_OUTILS[o], "outil": o, "groupe": ""})
	return l

func poste_actuel() -> int:
	var l := postes()
	for i in l.size():
		if l[i].outil == outil and (outil != Outil.CANONS or l[i].groupe == groupe):
			return i
	return 0

func prendre(p: Dictionary) -> void:
	if p.outil != outil or p.groupe != groupe:
		Sons.jouer("clic", 0.7)
	outil = p.outil as Outil
	groupe = p.groupe

func choisir_poste(i: int) -> void:
	var l := postes()
	if i >= 0 and i < l.size():
		prendre(l[i])

func outil_suivant(sens: int) -> void:
	var n := postes().size()
	if n > 1:
		choisir_poste(posmod(poste_actuel() + sens, n))

# ------------------------------------------------------------------ boucle
func _process(delta: float) -> void:
	temps += delta
	delta = minf(delta, 0.05)
	_detection -= delta
	if _detection <= 0.0:
		_detection = 0.25
		_detecter()
		if not en_descente and not fini and is_instance_valid(vaisseau):
			_escorter()
	_tenir_radar(delta)
	terrain.suivre_camera(camera.centre)
	if arene:
		_tenir_arene(delta)
		if not _pilote_en_vie() or Reseau.rencontre.etape == Rencontre.Etape.DEPART:
			return
	_voyager(delta)
	_ambiance(delta)
	if en_descente or fini or not is_instance_valid(vaisseau) or not vaisseau.vivant:
		limite.arreter()
		return
	for n in Profil.avancer_colonies(delta) if not arene else []:
		message.emit(n[0], n[1])
		Sons.jouer("alerte" if n[1] == Jeu.ENNEMI else "achat", 0.6)
	_survivre(delta)
	if limite.suivre(vaisseau.position, Vector3(secteur.taille * 0.5, vaisseau.plafond(), secteur.taille * 0.5), delta):
		_cause = "Tu as quitté la zone."
		limite.arreter()
		vaisseau.coque = 0.0
		vaisseau._mourir()
	if fini or not is_instance_valid(vaisseau) or not vaisseau.vivant:
		return
	if not arene:
		_approcher_monde(delta)
	if en_descente:
		return
	consignes.avancer(delta)
	_reparer_en_vol(delta)
	_utiliser_outil(delta)
	recolte.avancer(delta, vaisseau)
	if arene:
		return
	_suivre_evenements(delta)
	_suivre_raid(delta)
	patrouilles.avancer(delta)
	if vaisseau._signaler_coupure > 0:
		message.emit("Charge ionique : armes à énergie coupées" if vaisseau._signaler_coupure == DonneesArme.Coupe.IONIQUE else "Impulsion magnétique : canons et missiles bloqués", Jeu.ENNEMI)
		vaisseau._signaler_coupure = 0

# ------------------------------------------------------------------ planètes et croisière
var _entree_prete := true ## faux tant qu'on n'a pas repris de l'altitude après un séjour au sol
var _dit_orbite := 0.0

## Autour d'une planète : l'air chauffe la coque, puis le vaisseau descend tout seul s'il continue.
func _approcher_monde(delta: float) -> void:
	_finir_calcul()
	_croiser(delta)
	_dit_orbite -= delta
	var a := terrain.monde_proche(vaisseau.position)
	if a.is_empty():
		return
	var h := Terrain.altitude_sur(a, vaisseau.position) - vaisseau.demi_long * 0.5
	if h < 4200.0 and refus_vaisseau(vaisseau, a.fiche) == "":
		preparer_surface(a.fiche)
	if h > Terrain.ORBITE * 0.75:
		_entree_prete = true
	if h > Terrain.AIR:
		return
	var n: Vector3 = (vaisseau.position - a.pos).normalized()
	var k := 1.0 - clampf((h - Terrain.ENTREE) / (Terrain.AIR - Terrain.ENTREE), 0.0, 1.0)
	var vit := vaisseau.vel + Vector3.UP * vaisseau._vit_y
	if vit.length() > 60.0: # échauffement
		var av := vit.normalized()
		for i in 2:
			if randf() < k:
				effets.cube(vaisseau.position + av * vaisseau.demi_long * randf_range(0.5, 1.0) + Effets._hasard() * vaisseau.demi_large, -av * randf_range(40, 110) + Effets._hasard() * 14.0, [Color("ffe795"), Color("f5ad38"), Color("f2564b")][randi() % 3], 0.45, randf_range(1.4, 3.4))
		camera.secouer(1.2 * k, vaisseau.position)
	if h > Terrain.ENTREE or vit.dot(n) > 5.0:
		return
	var refus := refus_descente(vaisseau)
	if refus == "" and _entree_prete:
		_entree_prete = false
		descendre()
	elif refus != "" and _dit_orbite <= 0.0:
		_dit_orbite = 14.0
		message.emit(refus, Jeu.ACCENT)
		Sons.jouer("alerte", 0.4)

## En ligne droite et loin de tout, le vaisseau prend sa vitesse de croisière. Il la quitte dès qu'il approche de quelque chose.
func _croiser(delta: float) -> void:
	var p := CameraTactique.pilotage()
	var v := vaisseau
	var libre := v.conduit and v.manette.y > 0.9 and v.boost <= 0.0 and not v.gachette and _bandits.is_empty() and v.armature.poussee() > 0.6 and Profil.carburant > 0.0
	if libre:
		var dir := (v.vel + Vector3.UP * v._vit_y).normalized()
		var stop := maxf(v.vitesse().length_squared() - v.vitesse_max() * v.vitesse_max(), 0.0) / (2.0 * v.appoint(Physique.reglages().appoint_frein)) # il faut la place de ralentir
		var a := terrain.monde_proche(v.position)
		var vers_sol: float = maxf(-dir.dot((v.position - a.pos).normalized()), 0.0) if not a.is_empty() else 0.0
		libre = a.is_empty() or Terrain.altitude_sur(a, v.position) > 500.0 + (1000.0 + stop) * vers_sol
		libre = libre and comptoirs.all(func(c: Dictionary) -> bool: return c.pos.distance_to(v.position) > 750.0 + stop * maxf(dir.dot((c.pos - v.position).normalized()), 0.0))
		libre = libre and plus_proche(v.position, Vaisseau.ENNEMI, 1500.0) == null
		libre = libre and terrain.viser_rocher(v.position, dir, 1100.0 + stop, v.demi_large + 45.0).is_empty()
	_droit = minf(_droit + delta, p.croisiere_delai) if libre else 0.0
	var but: float = p.croisiere if _droit >= p.croisiere_delai else 1.0
	v.croisiere = move_toward(v.croisiere, but, delta * (0.6 if but > v.croisiere else 2.6))
	for autre: Vaisseau in en_vol.values(): # l'escorte suit
		if autre != v:
			autre.croisiere = maxf(v.croisiere, 1.5 if autre.position.distance_to(v.position) > 900.0 else 1.0)

var _droit := 0.0
var _flotte_sans_gaz := 0.0

func comptoir_proche() -> Dictionary:
	for c in comptoirs:
		if Vector2(vaisseau.position.x - c.pos.x, vaisseau.position.z - c.pos.z).length() < RAYON_COMPTOIR + vaisseau.demi_long * 0.5:
			return c
	return {}

func _survivre(delta: float) -> void:
	if is_instance_valid(principal):
		principal.charge = Physique.part_chargee(float(reserves.masse), Profil.charge())
	_flotte_sans_gaz = _flotte_sans_gaz + delta if vaisseau.conduit and vaisseau.manette.y == 0.0 and vaisseau.vitesse().length() > 90.0 else 0.0
	if _flotte_sans_gaz > 2.5:
		conseil("inertie", "Dans le vide, rien ne te freine : [{reculer}] ralentit, [{frein}] t'arrête net")
	var pousse := vaisseau.effort # gaz coupés, on file sur son élan sans rien brûler
	Profil.carburant = maxf(Profil.carburant - (CARBURANT * pousse * masse_relative() * float(reserves.conso) + (CARBURANT_TURBO if vaisseau.boost > 0.0 else 0.0)) * delta, 0.0)
	# le support de vie est un organe comme un autre : tant qu'il marche, on ne manque de rien. Critique ou mort, on vit sur la réserve.
	var reg := Armature.reglages()
	var o2 := vaisseau.armature.rendement("8_oxygene")
	if o2 >= 0.7 or not comptoir_proche().is_empty():
		Profil.oxygene = minf(Profil.oxygene + reg.air_neuf * delta, reserves.oxygene)
	else:
		Profil.oxygene = maxf(Profil.oxygene - reg.air_en_panne * lerpf(1.0, 0.45, o2 / 0.7) * delta, 0.0)
	var brut := vaisseau.armature.rendement("7_reservoir")
	Profil.carburant = maxf(Profil.carburant - Armature.reglages().fuite_carburant * maxf(0.7 - brut, 0.0) * 1.4 * delta, 0.0)
	vaisseau.bonus_moteur = 1.0 if Profil.carburant > 0.0 else 0.3 # à sec, il reste les moteurs auxiliaires
	if Profil.carburant <= 0.0:
		vaisseau.boost = 0.0
	for k in [[Profil.oxygene / reserves.oxygene, "air", "Bientôt plus d'air : répare le support de vie ({reparer})"], [Profil.carburant / reserves.carburant, "carburant", "Carburant bas : rentre, ou recycle de la glace ({recycler})"]]:
		if k[0] < 0.25 and not _conseils.has(k[1]):
			_conseils[k[1]] = true
			message.emit(Touches.texte(k[2]), Jeu.ENNEMI)
			Sons.jouer("alerte", 0.7)
		elif k[0] > 0.4:
			_conseils.erase(k[1])
	if Profil.oxygene <= 0.0:
		_abimer(vaisseau.coque_max * 0.03 * delta)

## Dégâts qui ne viennent pas d'un tir : ils ignorent le bouclier.
func _abimer(d: float) -> void:
	vaisseau.coque -= d
	if vaisseau.coque <= 0.0:
		vaisseau._mourir()

## Touche H : l'équipage se met au travail, ou s'arrête. Il commence par le feu, puis par le plus grave.
func basculer_reparation() -> void:
	if not is_instance_valid(vaisseau) or fini or en_descente:
		return
	if vaisseau.repare:
		vaisseau.repare = false
		vaisseau.armature.arreter_reparation()
		return
	if vaisseau.armature.a_reparer(_moyens()) == null:
		message.emit("Rien à réparer en vol. Le port fera le reste" if not vaisseau.armature.soucis().is_empty() else "Tout marche à bord", Jeu.TEXTE_DOUX)
		Sons.jouer("refus", 0.5)
		return
	vaisseau.repare = true
	Sons.jouer("ordre", 0.6)

## Avec une ferraille en soute, la réparation est meilleure.
func _moyens() -> float:
	return Armature.reglages().avec_ferraille if int(Profil.cale.get("5_ferraille", 0)) > 0 else Armature.reglages().sans_ferraille

## Vrai quand le vaisseau est assez lent pour réparer. Le feu, lui, s'éteint à toute vitesse.
func peut_reparer() -> bool:
	return (vaisseau.vel + Vector3.UP * vaisseau._vit_y).length() < Armature.reglages().vitesse_max or vaisseau.armature.en_feu()

func _reparer_en_vol(delta: float) -> void:
	var a := vaisseau.armature
	if a.en_feu():
		conseil("feu", "Au feu ! Touche {reparer} : l'équipage l'éteint, même en vol")
	if not vaisseau.repare or not peut_reparer():
		return
	if a.a_reparer(_moyens()) == null:
		vaisseau.repare = false
		a.arreter_reparation()
		message.emit("Réparations finies", Jeu.VERT)
		return
	var feu := a.reparation != null and a.reparation.feu > 0.0
	var jusque := _moyens()
	var o := vaisseau.faire_reparer(delta, jusque)
	if o == null:
		return
	if not feu and jusque > Armature.reglages().sans_ferraille + 0.01:
		Profil.retirer("5_ferraille", 1)
	interface.texte_flottant("Feu éteint" if feu else "%s réparé" % o.fiche.court, vaisseau.position, Jeu.VERT)
	Sons.jouer("achat", 0.5)

## Un organe a cassé : ce que ça change dans l'aventure.
func organe_perdu(v: Vaisseau, o: Armature.Organe) -> void:
	super(v, o)
	if v.camp != Vaisseau.JOUEUR:
		return
	if v == vaisseau:
		Sons.jouer("alerte", 0.35)
		conseil("panne", "Une pièce est hors service : arrête-toi et appuie sur H pour réparer")
	if arene: # pas de débris à ramasser pendant une rencontre
		return
	if o.id == "c_soute": # le chargement s'échappe par le trou
		for id: String in Profil.cale.keys():
			var n := ceili(int(Profil.cale[id]) * 0.3)
			Profil.retirer(id, n)
			for k in mini(n, 6):
				recolte.semer(v.sur_coque(o.centre), id, maxi(n / mini(n, 6), 1), v.vel * 0.7 + Effets._hasard() * 40.0)
	elif randf() < 0.5:
		recolte.semer(v.sur_coque(o.centre), "5_ferraille", 1, v.vel * 0.5 + Effets._hasard() * 30.0)

func recycler() -> void:
	if Profil.oxygene > reserves.oxygene - 1.0 and Profil.carburant > reserves.carburant - 1.0:
		message.emit("Réserves déjà pleines", Jeu.TEXTE_DOUX)
		return
	var quoi := Profil.recycler()
	if quoi != "":
		Sons.jouer("recolte")
		interface.texte_flottant("%s : réserves remplies" % quoi, vaisseau.position, Jeu.JOUEUR)
	else:
		message.emit("Rien à recycler : il faut de la glace, du propergol ou de l'air comprimé", Jeu.TEXTE_DOUX)
		Sons.jouer("refus")

# ------------------------------------------------------------------ machines du vaisseau
func _utiliser_outil(delta: float) -> void:
	rayon_foreuse = Vector3.ZERO
	var actif := vaisseau.conduit and vaisseau.gachette
	var panne := outil_en_panne()
	if panne != "" and actif:
		actif = false
		if not _clic_drones:
			message.emit(panne, Jeu.ENNEMI)
			Sons.jouer("refus", 0.5)
		_clic_drones = true
		return
	var oeil := camera.oeil_visee()
	var dir := camera.direction_visee()
	vaisseau.tir_manuel = vaisseau.conduit and outil == Outil.CANONS and evenement != Evenement.IONIQUE
	vaisseau.armes_en_main = groupe
	vise = {}
	sur_faille = false
	if outil != Outil.GRAPPIN and not recolte.prise.is_empty(): # changer de poste décroche le câble
		recolte.lacher()
	surchauffe = maxf(surchauffe - delta, 0.0)
	if outil == Outil.FOREUSE and bilan.forage > 0.0 and vaisseau.conduit:
		vise = _roche_visee(oeil, dir, delta)
		if actif and surchauffe <= 0.0:
			vaisseau.se_devoiler()
			_forer(delta, dir)
			return
	elif outil == Outil.GRAPPIN and vaisseau.conduit:
		if actif:
			vaisseau.se_devoiler()
		recolte.commander(actif, oeil, dir, bilan.grappin)
	elif outil == Outil.DRONES:
		if vaisseau.conduit:
			vise = terrain.viser_rocher(oeil, dir, PORTEE_DRONES)
		if actif and not _clic_drones:
			vaisseau.escadrille.ordonner(ennemi_vise(oeil, dir), {"id": vise.id} if not vise.is_empty() and terrain.rochers[vise.id].has("matiere") else {})
	_clic_drones = actif
	chaleur = maxf(chaleur - delta * 0.34, 0.0)

## Pourquoi la foreuse ou le grappin ne marche plus, ou une chaîne vide.
func souffler_les_debris(ou: Vector3, rayon: float, force: float, touches: Dictionary) -> void:
	super(ou, rayon, force, touches)
	for i in recolte.blocs.size():
		var b := recolte.blocs[i]
		var cle := "bloc%d" % b.noeud.get_instance_id()
		if not touches.has(cle) and b.pos.distance_to(ou) < rayon:
			touches[cle] = true
			b.vit += (b.pos - ou).normalized() * force

## Touche B : l'onde de choc.
func lancer_onde() -> void:
	var refus := vaisseau.refus_onde()
	if refus == "":
		vaisseau.charger_onde()
	else:
		message.emit(refus, Jeu.ENNEMI if vaisseau.fiche.onde > 0.0 else Jeu.TEXTE_DOUX)
		Sons.jouer("refus", 0.6)

func outil_en_panne() -> String:
	if not outil in [Outil.FOREUSE, Outil.GRAPPIN]:
		return ""
	var genre := DonneesModule.Genre.FOREUSE if outil == Outil.FOREUSE else DonneesModule.Genre.GRAPPIN
	return Touches.texte("%s en panne : répare ({reparer})") % NOMS_OUTILS[outil] if vaisseau.armature.genre_mort(genre) else ""

## Portée des ordres donnés aux drones.
const PORTEE_DRONES := 900.0
var _clic_drones := false

## Le radar de bord suit le vaisseau que l'on pilote.
func _tenir_radar(delta: float) -> void:
	if not is_instance_valid(vaisseau) or not vaisseau.vivant or en_descente:
		return
	if vaisseau.radar == null:
		vaisseau.radar = Radar.de(vaisseau)
	for v: Vaisseau in en_vol.values(): # un seul écran, celui du pilote
		if v != vaisseau:
			v.radar = null
	vaisseau.radar.avancer(delta)

## Touches du radar : « cibler », « radar » ou « impulsion ».
func commander_radar(quoi: String) -> void:
	if not is_instance_valid(vaisseau) or fini or en_descente or vaisseau.radar == null:
		return
	var r := vaisseau.radar
	var fait := false
	match quoi:
		"cibler":
			fait = r.cibler(camera.oeil_visee(), camera.direction_visee())
			if fait and r.verrou:
				conseil("verrou", "Cible prise : tire dans le rond vert")
		"radar":
			fait = r.changer_de_mode()
			if fait:
				message.emit("Radar allumé" if r.mode == Radar.Mode.VEILLE else "Radar éteint : écoute silencieuse", Jeu.JOUEUR)
		"impulsion":
			fait = r.emettre()
	Sons.jouer("clic" if fait else "refus", 0.6)
	if not fait and r.en_panne():
		message.emit("Radar en panne", Jeu.ENNEMI)

## Ennemi placé près du viseur, ou null.
func ennemi_vise(oeil: Vector3, dir: Vector3) -> Vaisseau:
	var mieux: Vaisseau = null
	var ecart := 0.985
	for e: Vaisseau in flottes[1]:
		var d := e.position - oeil
		if e.repere and d.length() < PORTEE_DRONES + 200.0 and d.normalized().dot(dir) > ecart:
			ecart = d.normalized().dot(dir)
			mieux = e
	if mieux == null and is_instance_valid(vaisseau) and vaisseau.cible_radar(): # à défaut, celui que tient le radar
		var c := vaisseau.cible_radar()
		if c.repere and c.position.distance_to(oeil) < PORTEE_DRONES + 200.0:
			return c
	return mieux

## Le voit-on, à l'œil, au radar ou par un allié ?
func connu(v: Vaisseau) -> bool:
	return vaisseau.radar == null or vaisseau.radar.connait(v) if is_instance_valid(vaisseau) else true

## Touche X.
func basculer_furtif() -> void:
	if not is_instance_valid(vaisseau) or fini or en_descente:
		return
	var r := vaisseau.basculer_furtif()
	if r != "":
		message.emit(r, Jeu.TEXTE_DOUX)
		Sons.jouer("refus", 0.6)
	elif vaisseau.furtif:
		conseil("furtif", "Camouflé : tirer, forer ou te cogner te trahit")

## Touche T.
func basculer_drones() -> void:
	if not is_instance_valid(vaisseau) or fini or en_descente:
		return
	if vaisseau.escadrille == null:
		message.emit("Il faut une baie à drones (atelier)", Jeu.TEXTE_DOUX)
		Sons.jouer("refus", 0.6)
		return
	vaisseau.escadrille.basculer()
	conseil("drones", "Poste Drones : clic gauche sur un ennemi ou un astéroïde")

func _roche_visee(oeil: Vector3, dir: Vector3, delta: float) -> Dictionary:
	var v := terrain.viser_rocher(oeil + dir * maxf((vaisseau.position - oeil).dot(dir), 0.0), dir, PORTEE_FORAGE + 400.0)
	if v.is_empty():
		return v
	var r := terrain.rochers[v.id]
	v["a_portee"] = v.point.distance_to(vaisseau.position) < PORTEE_FORAGE
	r.change -= delta
	var vers: Vector3 = (oeil - r.pos).normalized()
	if r.faille == Vector3.ZERO or r.change <= 0.0 or r.faille.dot(vers) < 0.35: # la faille se déplace, toujours de notre côté
		r.change = randf_range(3.0, 5.0)
		r.faille = (vers + Effets._hasard() * 0.75).normalized()
		if r.faille.dot(vers) < 0.5:
			r.faille = vers
	sur_faille = (v.point - r.pos).normalized().dot(r.faille) > 0.93
	return v

func _forer(delta: float, dir: Vector3) -> void:
	var depart := vaisseau.sur_coque(Vector3(0, vaisseau.demi_haut, -vaisseau.demi_long * 0.7))
	var touche: bool = not vise.is_empty() and vise.a_portee
	var fin: Vector3 = vise.point if touche else camera.oeil_visee() + dir * (PORTEE_FORAGE + camera.oeil_visee().distance_to(vaisseau.position))
	var c := Color("ffe795") if sur_faille else Color("f5ad38")
	effets.rayon(depart, fin, c, 2.6 if sur_faille else 1.6, 0.06)
	rayon_foreuse = fin
	chaleur += delta * (0.13 if sur_faille else 0.27) * (0.7 if bilan.forage > 3.0 else 1.0)
	_son_forage -= delta
	if _son_forage <= 0.0:
		_son_forage = 0.28
		Sons.jouer("forage", 0.55 if touche else 0.25, 0.08)
	if chaleur >= 1.0:
		surchauffe = 2.6
		chaleur = 1.0
		message.emit("Foreuse en surchauffe", Jeu.ENNEMI)
		Sons.jouer("refus")
		return
	if not touche:
		return
	var r := terrain.rochers[vise.id]
	effets.etincelles(fin, c if randf() < 0.5 else Profil.ressource(r.matiere).couleur, 2, 45.0, 0.5, 2.0)
	var q := minf(bilan.forage * (GAIN_FAILLE if sur_faille else 1.0) * delta, r.stock)
	r.stock -= q
	if Reseau.actif():
		Reseau.roche_usee(vise.id, r.stock)
	_reste += q
	if _reste >= _taille_bloc: # un bloc se détache et part vers la foreuse, en tournant
		_reste -= _taille_bloc
		_detacher(fin, r, _taille_bloc)
		_taille_bloc = randi_range(1, 4) * maxi(roundi(bilan.forage / 4.0), 1)
	if r.stock <= 0.01:
		_epuiser(vise.id)

func _detacher(p: Vector3, r: Dictionary, n: int) -> void:
	conseil("blocs", "Les blocs dérivent : reste près d'eux, doucement, et le bras les range")
	var dehors: Vector3 = (p - r.pos).normalized()
	var vers := (vaisseau.position + vaisseau.vel - p).normalized()
	recolte.semer(p + dehors * 4.0, r.matiere, n, (vers + dehors * 0.15 + Effets._hasard() * 0.13).normalized() * Recolte.reglages().ejection * randf_range(0.8, 1.2))
	Sons.jouer_ici("chute", p, 0.5)

## Un drone ou un équipier prend du minerai. Renvoie ce qu'il a vraiment pris.
func extraire_roche(id: int, q: float) -> float:
	var r := terrain.rochers[id]
	q = minf(q, r.stock)
	r.stock -= q
	if Reseau.actif():
		Reseau.roche_usee(id, r.stock)
	if r.stock <= 0.01:
		_epuiser(id)
	return q

func _epuiser(id: int) -> void:
	var r := terrain.rochers[id]
	for i in 2:
		recolte.semer(r.pos + Effets._hasard() * r.rayon * 0.4, r.matiere, 1 + int(_reste) * (1 - i), Effets._hasard() * 22.0)
	_reste = 0.0
	effets.explosion(r.pos, minf(r.rayon, 26.0), PackedColorArray([Color("67534b"), Color("8e7763"), Color("433533"), Profil.ressource(r.matiere).couleur]), Vector3.ZERO)
	terrain.retirer_rocher(id)
	Profil.epuises[str(id)] = Profil.escales
	if Reseau.actif():
		Reseau.roche_vide(id)

## Un autre joueur a fini cet astéroïde.
func voir_roche_finie(id: int) -> void:
	var r := terrain.rochers[id]
	if r.rayon <= 0.0:
		return
	if is_inside_tree():
		effets.explosion(r.pos, minf(r.rayon, 26.0), PackedColorArray([Color("67534b"), Color("8e7763"), Color("433533")]), Vector3.ZERO)
	terrain.retirer_rocher(id)

## Écrasé par un géant : une partie du minerai s'éparpille autour.
func _vider_rocher(id: int) -> void:
	var r := terrain.rochers[id]
	if not r.has("matiere"):
		super(id)
		return
	var reste := int(r.stock * 0.4)
	while reste > 0:
		var n := mini(randi_range(1, 4), reste)
		reste -= n
		recolte.semer(r.pos + Effets._hasard() * r.rayon * 0.7, r.matiere, n, Effets._hasard() * 45.0)
	_epuiser(id)

# ------------------------------------------------------------------ météo de l'espace
func _suivre_evenements(delta: float) -> void:
	if Reseau.actif():
		_suivre_meteo_commune(delta)
		return
	if evenement == Evenement.CALME and alerte_eruption <= 0.0:
		_prochain_evenement -= delta
		if _prochain_evenement <= 0.0:
			if randf() < PART_ERUPTION:
				alerte_eruption = 13.0
				message.emit("Éruption solaire dans 13 s : cache-toi derrière un astéroïde", Jeu.ENNEMI)
				Sons.jouer("alerte")
			else:
				evenement = Evenement.IONIQUE
				reste_evenement = 24.0
				message.emit("Orage ionique : boucliers et radar en panne", Color("9d78f2"))
				Sons.jouer("bouclier_perdu")
		return
	a_l_abri = abrite()
	if alerte_eruption > 0.0:
		alerte_eruption -= delta
		if alerte_eruption <= 0.0:
			evenement = Evenement.ERUPTION
			reste_evenement = 9.0
			Sons.jouer("lance", 0.8)
			camera.secouer(6.0, camera.centre)
		return
	reste_evenement -= delta
	_subir_meteo(delta)
	if reste_evenement <= 0.0:
		evenement = Evenement.CALME
		_prochain_evenement = randf_range(DELAI_EVENEMENT.x, DELAI_EVENEMENT.y)
		message.emit("Le calme est revenu", Jeu.VERT)

func _subir_meteo(delta: float) -> void:
	if evenement == Evenement.ERUPTION and not a_l_abri:
		_abimer(DEGATS_ERUPTION * delta)
		vaisseau._eclat = maxf(vaisseau._eclat, 0.35)
		if randf() < delta * 20.0:
			effets.etincelles(vaisseau.position + Effets._hasard() * vaisseau.demi_long, Color("f5ad38"), 2, 30.0)
	elif evenement == Evenement.IONIQUE:
		vaisseau.bouclier = maxf(vaisseau.bouclier - vaisseau.bouclier_max * 0.5 * delta, 0.0)
		vaisseau._depuis_degat = 0.0

## À plusieurs : la même météo pour tous, tirée de l'horloge de l'hôte.
func _suivre_meteo_commune(delta: float) -> void:
	var m := Reseau.meteo()
	var veut := Evenement.CALME
	if m.genre == "ionique":
		veut = Evenement.IONIQUE
	elif m.genre == "eruption" and m.alerte <= 0.0:
		veut = Evenement.ERUPTION
	if m.alerte > 0.0 and alerte_eruption <= 0.0:
		message.emit("Éruption solaire dans %d s : cache-toi derrière un astéroïde" % ceili(m.alerte), Jeu.ENNEMI)
		Sons.jouer("alerte")
	alerte_eruption = m.alerte
	reste_evenement = m.reste
	if veut != evenement:
		if veut == Evenement.CALME:
			message.emit("Le calme est revenu", Jeu.VERT)
		elif veut == Evenement.IONIQUE:
			message.emit("Orage ionique : boucliers et radar en panne", Color("9d78f2"))
			Sons.jouer("bouclier_perdu")
		else:
			Sons.jouer("lance", 0.8)
			camera.secouer(6.0, camera.centre)
		evenement = veut
	if m.genre != "":
		a_l_abri = abrite()
		_subir_meteo(delta)

## À l'abri du soleil : derrière un astéroïde ou une planète, dans une nébuleuse ou près d'un comptoir.
func abrite() -> bool:
	if not comptoir_proche().is_empty() or terrain.dans_nebuleuse(vaisseau.position):
		return true
	var s := rendu.vers_soleil()
	for a in terrain.planetes if secteur.mondes else []: # la nuit d'une planète
		var d: Vector3 = a.pos - vaisseau.position
		var t := d.dot(s)
		if t > 0.0 and (d - s * t).length() < a.rayon:
			return true
	return not terrain.viser_rocher(vaisseau.position, s, 900.0).is_empty()

func _ambiance(delta: float) -> void:
	_force_eruption = move_toward(_force_eruption, 1.0 if evenement == Evenement.ERUPTION else (0.25 if alerte_eruption > 0.0 else 0.0), delta * 1.2)
	_force_ionique = move_toward(_force_ionique, 1.0 if evenement == Evenement.IONIQUE else 0.0, delta * 0.8)
	rendu.ambiance_espace(_force_eruption, _force_ionique, temps)

# ------------------------------------------------------------------ bandits
func valeur_soute() -> int:
	var t := 0
	for id: String in Profil.cale:
		t += Profil.ressource(id).prix * int(Profil.cale[id])
	return t

func radars_brouilles() -> bool:
	return evenement == Evenement.IONIQUE

func _suivre_raid(delta: float) -> void:
	_bandits = _bandits.filter(func(b: Variant) -> bool: return is_instance_valid(b) and b.vivant)
	if not _bandits.is_empty() and flotte_invisible() and not _bandits.any(func(b: Vaisseau) -> bool: return b.ordre == Vaisseau.Ordre.ATTAQUER):
		_oubli += delta
		if _oubli > OUBLI_BANDITS:
			_oubli = 0.0
			_disperser_bandits()
			message.emit("Ils ont perdu ta trace", Jeu.VERT)
			return
	else:
		_oubli = 0.0
	if raid_menace > 0.0:
		raid_menace -= delta
		if raid_menace <= 0.0:
			_attaquer_joueur()
		return
	if not _bandits.is_empty() or evenement != Evenement.CALME or alerte_eruption > 0.0 or patrouilles.combat:
		return
	if not comptoir_proche().is_empty() or flotte_invisible(): # personne ne rançonne un vaisseau qu'il ne voit pas
		return
	_prochain_raid -= delta
	if _prochain_raid <= 0.0:
		_prochain_raid = randf_range(DELAI_RAID.x, DELAI_RAID.y)
		lancer_raid()

## Un petit vaisseau n'attire jamais une armada, un géant n'est pas attaqué par un seul chasseur.
const GROS_VAISSEAU := 5000
const RAID_MAX := {0: 3, 900: 4, 1800: 5, 3000: 6, 5000: 7, 12000: 9, 18000: 12} ## prix du gabarit -> bandits au plus

static func taille_du_raid(voulu: int, prix: int) -> int:
	var haut := 3
	for p: int in RAID_MAX:
		if prix >= p:
			haut = RAID_MAX[p]
	return clampi(voulu + (haut / 3 if prix >= GROS_VAISSEAU else 0), 1, haut)

func lancer_raid() -> void:
	var nb := taille_du_raid(1 + valeur_soute() / 220 + Profil.escales / 5, Profil.plan.fiche_gabarit().prix)
	var gros := Profil.plan.fiche_gabarit().prix >= GROS_VAISSEAU
	var av := vaisseau.avant()
	var centre := vaisseau.position + av * 330.0
	for i in nb:
		var f := secteur.assaut[(secteur.assaut.size() - 1 - i if gros else i) % secteur.assaut.size()] # devant un géant, ils envoient d'abord les lourds
		var p := centre + Vector3((i - (nb - 1) * 0.5) * 75.0, randf_range(-30, 30), randf_range(-40, 40)).rotated(Vector3.UP, vaisseau.cap)
		var b := ajouter(f, Vaisseau.ENNEMI, p, vaisseau.cap + PI)
		b.arriver_en_saut()
		b.pacifique = true
		_bandits.append(b)
	Sons.jouer("alerte")
	if Profil.charge() >= 6:
		raid_menace = 12.0
		message.emit("Bandits : lâche la moitié de ta soute, ou on tire !", Jeu.ENNEMI)
	else:
		raid_menace = 3.0
		message.emit("Bandits : rien en soute ? On prendra le vaisseau !", Jeu.ENNEMI)

## Le joueur cède : les bandits prennent la moitié de la cargaison et repartent.
func payer_bandits() -> void:
	if raid_menace <= 0.0 or Profil.charge() < 6:
		return
	raid_menace = 0.0
	for id: String in Profil.cale.keys():
		var n := ceili(int(Profil.cale[id]) * 0.5)
		Profil.retirer(id, n)
	_disperser_bandits()
	message.emit("Les bandits prennent leur part et filent", Jeu.ACCENT)

var _oubli := 0.0

## Ils repartent en saut.
func _disperser_bandits() -> void:
	raid_menace = 0.0
	for b in _bandits:
		patrouilles.adverse.erase(b)
		effets.rayon(b.position, b.position + b.avant() * 900.0, Vaisseau.COULEUR_MOTEUR[1], 6.0, 0.5)
		flottes[1].erase(b)
		b.queue_free()
	_bandits.clear()
	Sons.jouer("saut")

func _attaquer_joueur() -> void:
	raid_menace = 0.0
	for b in _bandits:
		b.pacifique = false
		b.role = Vaisseau.Role.ASSAUT
		if not vaisseau.invisible_pour(b.position):
			b.attaquer(vaisseau)
	message.emit("Les bandits attaquent !", Jeu.ENNEMI)
	conseil("canons", "{suivante} ou {arme_1} : prends les canons. {turbo} : turbo pour fuir")

func _detecter() -> void:
	super()
	for b in _bandits:
		if is_instance_valid(b):
			b.repere = true
	for v in amis:
		v.repere = true
	if is_instance_valid(vaisseau) and vaisseau.radar:
		for n: Variant in vaisseau.radar.contacts:
			if is_instance_valid(n):
				n.repere = true

func _sur_destruction(v: Vaisseau) -> void:
	flottes[v.camp].erase(v)
	if v.faction != "":
		patrouilles.detruit(v)
		return
	if v.camp == Vaisseau.JOUEUR:
		_perdre(v)
		return
	victimes += 1
	var a_un_autre := Reseau.actif() and Reseau.joueurs.has(v.dernier_tireur) and v.temps_tireur > Reseau.horloge() - 15.0
	if arene:
		if v in _bandits:
			_bandits.erase(v)
		if not a_un_autre:
			Reseau.rencontre.demander("detruit")
		return
	if not a_un_autre:
		for n in Contrats.signaler(DonneesContrat.Type.BANDITS):
			message.emit(n[0], n[1])
	if v.fiche.butin > 0:
		for i in clampi(v.fiche.butin / 12, 1, 8):
			recolte.semer(v.position + Effets._hasard() * 12.0, "5_ferraille", randi_range(1, 3), v.vel * 0.5 + Effets._hasard() * 34.0)
		if not a_un_autre:
			Profil.credits += v.fiche.butin
			interface.texte_flottant("Prime +%d cr" % v.fiche.butin, v.position, Jeu.ACCENT)
	if v in nids:
		nids.erase(v)
		Profil.primes["nid"] = true
		Profil.credits += 600
		message.emit("Nid vorash détruit : prime de 600 crédits", Jeu.VERT)
		Sons.jouer("victoire")
	if v in _bandits:
		_bandits.erase(v)
		if _bandits.is_empty():
			message.emit("Bandits éliminés", Jeu.VERT)
	elif raid_menace > 0.0 and is_instance_valid(vaisseau):
		_attaquer_joueur()

## Un de nos vaisseaux est détruit. S'il en reste un en vol, le joueur continue avec lui.
func _perdre(v: Vaisseau) -> void:
	if Reseau.actif() and v == principal and not arene:
		_semer_cargaison(v)
	var i: int = v.get_meta("numero")
	Profil.flotte[i].coque = 0.0
	Profil.flotte[i].organes = {}
	Profil.flotte[i].munitions = {}
	en_vol.erase(i)
	if en_vol.is_empty():
		_naufrage()
		return
	_cause = ""
	message.emit("Vaisseau perdu : %s. Le port pourra le reconstruire" % v.fiche.nom, Jeu.ENNEMI)
	if v == principal: # l'amiral est perdu : le petit continue avec ses propres réserves
		principal = en_vol.values()[0]
		Profil.actif = principal.get_meta("numero")
		reserves = Profil.plan.bilan()
		Profil.oxygene = minf(Profil.oxygene, reserves.oxygene)
		Profil.carburant = minf(Profil.carburant, reserves.carburant)
		while Profil.charge() > Profil.places():
			Profil.retirer(Profil.cale.keys()[0], Profil.charge() - Profil.places())
	if v == vaisseau:
		piloter(principal)

## À plusieurs, la cargaison d'un vaisseau détruit part à la dérive : elle est à qui la ramasse.
func _semer_cargaison(v: Vaisseau) -> void:
	var total := Profil.charge()
	if total <= 0:
		return
	var par_bloc := maxi(ceili(total * Reseau.reglages().part_pillage / Reseau.reglages().blocs_pillage), 1)
	for id: String in Profil.cale.keys():
		var n := floori(int(Profil.cale[id]) * Reseau.reglages().part_pillage)
		while n > 0:
			var q := mini(par_bloc, n)
			n -= q
			recolte.semer(v.position + Effets._hasard() * v.demi_long * 0.6, id, q, v.vel * 0.3 + Effets._hasard() * 42.0)
	Profil.cale = {}

## Prime d'un bandit abattu, ici ou chez un équipier.
func toucher_prime(butin: int) -> void:
	if arene:
		return
	for n in Contrats.signaler(DonneesContrat.Type.BANDITS):
		message.emit(n[0], n[1])
	if butin > 0:
		Profil.credits += butin
		interface.texte_flottant("Prime +%d cr" % butin, vaisseau.position, Jeu.ACCENT)

func _naufrage() -> void:
	if fini:
		return
	fini = true
	vaisseau.gachette = false
	commandes.rendre_commandes()
	if arene:
		_tomber()
		return
	var cause := _cause if _cause != "" else ("Tu as manqué d'oxygène." if Profil.oxygene <= 0.0 else "Ta coque n'a pas tenu.")
	if _cause == "" and Reseau.actif() and Reseau.joueurs.has(vaisseau.dernier_tireur) and vaisseau.temps_tireur > Reseau.horloge() - 15.0:
		cause = "%s t'a détruit." % Reseau.pseudo_de(vaisseau.dernier_tireur)
	await get_tree().create_timer(_attente, false).timeout
	if not is_inside_tree(): # le joueur est retourné au menu en route
		return
	_cause = ""
	Profil.naufrage()
	interface.naufrage(cause)

# ------------------------------------------------------------------ comptoirs et planètes
func accoster() -> void:
	var c := comptoir_proche()
	if c.is_empty() or fini or en_descente:
		Sons.jouer("refus")
		return
	if not _bandits.is_empty():
		message.emit("Impossible d'accoster avec des ennemis aux trousses", Jeu.ENNEMI)
		Sons.jouer("refus")
		return
	commandes.rendre_commandes()
	for e in escadrilles:
		e.tout_ranger()
	for i in en_vol:
		Profil.flotte[i].coque = en_vol[i].coque / en_vol[i].coque_max
		Profil.flotte[i].organes = en_vol[i].armature.ecrire()
		Profil.flotte[i].munitions = en_vol[i].chargeurs.ecrire()
	Profil.amarre = -1
	Profil.au_large = []
	if vaisseau != principal and is_instance_valid(principal): # seul le petit vaisseau s'amarre
		Profil.amarre = vaisseau.get_meta("numero")
		Profil.au_large = [principal.position.x, principal.hauteur, principal.position.z, principal.cap]
	Profil.faire_escale(c.id)
	Profil.primes["vu:" + c.id] = true
	Profil.nouvelles = Contrats.accoster(c.id)
	Sons.jouer("achat")
	var h: Node = load("res://scenes/hangar.tscn").instantiate()
	Jeu.echanger(self, h)

func refus_descente(v: Vaisseau) -> String:
	if v == null:
		return "Pas de vaisseau"
	if arene:
		return "Pas pendant une rencontre"
	if not _bandits.is_empty():
		return "Pas avec des ennemis aux trousses"
	if terrain.planete_sous(v.position).is_empty():
		return "Approche-toi d'une planète"
	return refus_vaisseau(v, terrain.planete_sous(v.position).fiche)

## Pourquoi ce vaisseau ne peut pas se poser sur ce monde. Chaîne vide = c'est bon.
func refus_vaisseau(v: Vaisseau, f: DonneesSurface) -> String:
	var g: DonneesGabarit = Profil.flotte[v.get_meta("numero")].plan.fiche_gabarit()
	if v.armature.poussee() < 0.35:
		return Touches.texte("Moteurs trop abîmés pour descendre : répare d'abord ({reparer})")
	if g.orbite_seulement:
		return Touches.texte("%s reste en orbite : lance un vaisseau du pont ({lancer})") % v.fiche.nom
	if not g.se_pose and not Profil.astroports.has(Profil.planete_id(f)):
		return Touches.texte("%s est trop grand : il faut un astroport, ou lance un petit vaisseau ({lancer})") % v.fiche.nom
	return ""

func descendre() -> void:
	vaisseau.gachette = false
	commandes.selectionner([vaisseau])
	if refus_descente(vaisseau) == "":
		vaisseau.couper_furtif()
		for e in escadrilles:
			e.tout_ranger()
		Profil.plan_sol = Profil.flotte[vaisseau.get_meta("numero")].plan
		if bilan.baies == 0:
			conseil("baie", "Sans rampe ni baie, tu ne pourras rien débarquer : vois la boutique")
	await super()

func perdre_au_sol(de: Surface, raison: String) -> void:
	_prochain_raid = maxf(_prochain_raid, 45.0)
	_prochain_evenement = maxf(_prochain_evenement, 30.0)
	_placer_balises()
	_cause = raison
	_attente = 0.4
	super(de, raison)
	_attente = 2.4

func revenir_de_surface(de: Surface, coque_part: float) -> void:
	_prochain_raid = maxf(_prochain_raid, 45.0)
	_prochain_evenement = maxf(_prochain_evenement, 30.0)
	_placer_balises()
	await super(de, coque_part)
	if not is_inside_tree(): # le joueur est retourné au menu en route
		return
	piloter(vaisseau)
