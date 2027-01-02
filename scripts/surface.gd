## Colonisation : le vaisseau descendu de l'orbite largue machines et bâtiments sur la planète.
## Météo, séismes, neige et radio viennent de convoi.gd.
class_name Surface
extends Convoi

## Fiche de la planète. Donnée par l'orbite, ou par le menu.
var planete: DonneesSurface
## Ferraille utilisée quand on joue sans orbite.
var _caisse := 0
## Vaisseau amené de l'orbite (fiche et part de coque restante).
var fiche_vaisseau: DonneesVaisseau
var coque_vaisseau := 1.0
## Ses organes abîmés : {clé: part de vie}.
var organes_vaisseau := {}
## Munitions du vaisseau : le même objet qu'en orbite, ce qui est tiré ici manque là-haut.
var chargeurs_vaisseau: Chargeurs
var porteur: Porteur
## Aventure : ce que la base contient et produit.
var colonie: Colonie
var postes: Array[Poste] = []
var _defense := 0   ## pillards à repousser après une alerte
var batiments: Array[Batiment] = []
## Ce qui appartient aux autres joueurs posés ici (voir sol_partage.gd).
var visiteurs: Array[Machine] = []
var batiments_voisins: Array[Batiment] = []
var objectif_atteint := false
var en_transit := false
var total_extrait := 0.0
var _reseau := 0.0
var _reste := 0.0
var _lots := {}          ## fractions d'unités en attente, par matière
var _soute_dite := false
var _astroport: MeshInstance3D

# ennemis au sol (mode Aventure)
const DOSSIER_HOSTILES := "res://donnees/hostiles/"
const DELAI_ATTAQUE := Vector2(220, 340)
const PORTEE_PORTEUR := 320.0   ## les canons du vaisseau protègent ce qui est dessous
var tirs: TirsSol
var ARME_CHOC := DonneesArme.new() ## « arme » neutre, pour les ennemis percutés
var hostiles: Array[Hostile] = []
var camps: Array[Dictionary] = [] ## {pos, reste, vu, noeud, cle}
var touche_confirmee := 0.0       ## petit repère à l'écran quand un tir porte
var _prochaine_attaque := 150.0
var _canon_porteur := 0.0
var production_reseau := 0
var conso_reseau := 0
## Liaisons électriques à dessiner : [batiment, batiment].
var liens: Array[Array] = []

var ferraille: int:
	get:
		if Jeu.aventure:
			return Profil.credits
		return Jeu.orbite.ferraille if is_instance_valid(Jeu.orbite) else _caisse
	set(v):
		if Jeu.aventure:
			Profil.credits = v
		elif is_instance_valid(Jeu.orbite):
			Jeu.orbite.ferraille = v
		else:
			_caisse = v

func region() -> DonneesSurface:
	return trajet

func _choisir_trajet() -> DonneesTrajet:
	if planete == null:
		planete = Jeu.planete_choisie if Jeu.planete_choisie else Jeu.planetes()[0]
	return planete

func _creer_machines() -> void:
	Reseau.nouvelle.connect(message.emit)
	if fiche_vaisseau == null:
		fiche_vaisseau = load("res://donnees/vaisseaux/amiral.tres")
	if not Jeu.aventure:
		ferraille += region().dotation
	for b in relief.gisements: # un vaisseau ou une machine ne traverse pas un gisement
		relief._boucher(b.pos, 1)
	_origine = relief.depart
	if not relief.sites.is_empty(): # à plusieurs, chacun commence chez soi, loin des autres
		_ma_place = clampi(Reseau.place, 0, relief.sites.size() - 1)
		relief.depart = relief.sites[_ma_place]
		for g in relief.gisements:
			if g.get("site", -1) == _ma_place:
				g.vu = true
				g.noeud.visible = true
	if Jeu.aventure: # avant le vaisseau : il arrive au-dessus de la base
		colonie = Profil.colonie(Profil.planete_id(planete))
		if _ma_place >= 0:
			if colonie.active() and colonie.place != _ma_place: # un autre joueur a pris ce terrain : la base nous suit
				colonie.a_replacer = true
			colonie.place = _ma_place
		if colonie.a_replacer:
			_replacer_base()
	_creer_porteur()
	tirs = TirsSol.new()
	tirs.surface = self
	add_child(tirs)
	if Jeu.aventure:
		for q in relief.postes():
			var p := Poste.new()
			postes.append(p)
			add_child(p)
			p.installer(self, q[0], q[1])
		_creer_camps()
		_creer_faune()
		_restaurer()
		relief.refaire_crateres(Profil.crateres_de(planete)) # après les camps : ils gardent leur place
		_prochaine_attaque = randf_range(DELAI_ATTAQUE.x, DELAI_ATTAQUE.y)
	else: # mission du menu : la faune est là aussi
		_creer_faune()

## Piste d'atterrissage payée par le joueur.
func _creer_astroport() -> void:
	var n := MeshInstance3D.new()
	var mod := LecteurVox.charger("res://modeles/plateforme.vox")
	n.mesh = mod.maillage
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/voxel.gdshader")
	n.material_override = mat
	n.scale = Vector3.ONE * 2.2
	n.position = relief.depart
	_astroport = n
	n.position.y = relief.hauteur(relief.depart.x, relief.depart.z) + mod.taille.y * 0.9
	add_child(n)

func _creer_porteur() -> void:
	porteur = Porteur.new()
	add_child(porteur)
	if Jeu.aventure and _astroport == null and Profil.astroports.has(Profil.planete_id(planete)):
		_creer_astroport()
	var ou := relief.depart
	if colonie and colonie.active() and _astroport == null: # on arrive au-dessus de sa base
		ou = colonie.centre()
	else:
		ou += Reseau.sol.decalage_arrivee()
	porteur.installer_vaisseau(self, fiche_vaisseau, coque_vaisseau, ou + Vector3.UP * 130.0)
	porteur.reprendre_organes(organes_vaisseau)
	porteur.chargeurs = chargeurs_vaisseau
	porteur.reserve.chargeurs = chargeurs_vaisseau
	machines.push_front(porteur)

# ------------------------------------------------------------------ la base (Aventure)
## Remet en place ce que le joueur avait construit.
func _restaurer() -> void:
	_caler_gisements()
	for i in relief.gisements.size():
		var g := relief.gisements[i]
		g.stock = float(colonie.gisements.get(str(i), g.stock))
		if colonie.vus.has(str(i)) and not g.vu:
			g.vu = true
			g.noeud.visible = true
	for d in colonie.batiments:
		var b := _poser_batiment(Colonie.fiche_batiment(d.id), Vector3(d.x, 0, d.z), relief.gisements[d.gisement] if d.gisement >= 0 else {})
		b.reprendre(d)
	_calculer_reseau()

var _origine := Vector3.ZERO ## le point d'arrivée en solo : les camps s'y réfèrent, pour être à la même place chez tous les joueurs
var _ma_place := -1           ## notre terrain de départ, -1 en solo

## Base construite avant l'agrandissement des cartes : on la repose entière sur le terrain plat de l'arrivée.
func _replacer_base() -> void:
	var de := relief.depart - colonie.centre()
	if Profil.astroports.has(Profil.planete_id(planete)): # la piste est au centre
		de += Vector3(0, 0, 230)
	var k := maxi(_ma_place, 0) * Relief.GISEMENTS_SITE
	for d in colonie.batiments:
		d.x = clampf(d.x + de.x, -relief.zone.x + 90.0, relief.zone.x - 90.0)
		d.z = clampf(d.z + de.z, -relief.zone.y + 90.0, relief.zone.y - 90.0)
		if d.gisement >= 0 and k < relief.gisements.size():
			d.gisement = k
			k += 1
	colonie.a_replacer = false

## Le gisement d'une foreuse est toujours sous elle, même si la carte a changé.
func _caler_gisements() -> void:
	for d in colonie.batiments:
		if d.gisement < 0 or d.gisement >= relief.gisements.size():
			d.gisement = -1
			continue
		var g := relief.gisements[d.gisement]
		if Vector2(g.pos.x - d.x, g.pos.z - d.z).length() < 40.0:
			continue
		var y := relief.hauteur(d.x, d.z)
		g.noeud.position += Vector3(d.x, y, d.z) - g.pos
		g.pos = Vector3(d.x, y, d.z)
		g.vu = true
		g.noeud.visible = true

var balise: Balise
var balises_voisines := {} ## numéro du joueur -> Balise de sa base

## La base d'un autre joueur se voit de loin : on peut aller la défendre, ou l'attaquer.
func _suivre_bases_voisines() -> void:
	var coeurs := {}
	for b in batiments_voisins:
		if b.en_service() and (not coeurs.has(b.voisin) or b.fiche.role == DonneesBatiment.Role.GENERATEUR and coeurs[b.voisin].fiche.role != DonneesBatiment.Role.GENERATEUR):
			coeurs[b.voisin] = b
	for p: int in balises_voisines.keys():
		if not coeurs.has(p):
			balises_voisines[p].queue_free()
			balises_voisines.erase(p)
	for p: int in coeurs:
		if not balises_voisines.has(p):
			var n := Balise.new()
			add_child(n)
			n.installer(900.0, 9.0, Jeu.VERT if Reseau.allie(p) else Jeu.ENNEMI)
			balises_voisines[p] = n
		var o: Vector3 = coeurs[p]._sol
		balises_voisines[p].position = Vector3(o.x, relief.hauteur(o.x, o.z) + 95.0, o.z)

## Plante la balise au cœur de la base, dès le premier bâtiment.
func _suivre_balise() -> void:
	if colonie == null or not colonie.active():
		if balise:
			balise.queue_free()
			balise = null
		return
	if balise == null:
		balise = Balise.new()
		add_child(balise)
		balise.installer(900.0, 9.0)
	var c := colonie.centre()
	balise.position = Vector3(c.x, relief.hauteur(c.x, c.z) + 95.0, c.z)

## Recopie dans la base ce qui a changé sur le terrain.
func _synchroniser() -> void:
	if relief.nouveaux and not relief.etranger and Reseau.sol.suis_maitre(): # le monde d'un autre joueur ne change pas le nôtre
		relief.nouveaux = false
		Profil.garder_crateres(planete, relief.crateres)
	_suivre_balise()
	_suivre_bases_voisines()
	for b in batiments:
		if not b.dossier.is_empty():
			b.dossier.alimente = b.alimente
			b.dossier.coque = b.coque / b.fiche.coque
	for i in relief.gisements.size():
		var g := relief.gisements[i]
		if g.vu:
			colonie.vus[str(i)] = true
		if g.foreuse:
			g.stock = float(colonie.gisements.get(str(i), g.stock))
		elif absf(g.stock - g.max) > 0.5:
			colonie.gisements[str(i)] = g.stock

# ------------------------------------------------------------------ les autres joueurs
func toutes() -> Array[Machine]:
	return machines if visiteurs.is_empty() else machines + visiteurs

func ajouter_visiteur(j: JumeauSol) -> void:
	var e := j.dernier()
	var m: Machine
	if j.desc.has("plan"):
		m = Porteur.new()
		m.jumeau = j
		add_child(m)
		m.installer_vaisseau(self, j.fiche, 1.0, e.pos)
	else:
		var id := str(j.desc.get("machine", "")).get_file()
		if not ResourceLoader.exists(Jeu.DOSSIER_MACHINES + id + ".tres"):
			return
		var f := Profil.fiche_mecha(id)
		m = nouvelle_machine(f)
		m.jumeau = j
		add_child(m)
		m.installer(self, f, e.pos, e.cap)
		var armes: Dictionary = Reseau.joueurs[j.peer].armes if Reseau.joueurs.has(j.peer) else {}
		for i in j.desc.get("armes", []):
			if armes.has(i) and m.arsenal.size() < 6:
				var ou := m.point_armement()
				m.armer(armes[i], ou[0], ou[1], ou[2])
	m.position = e.pos
	j.machine = m
	visiteurs.append(m)

func retirer_visiteur(m: Machine, detruite: bool) -> void:
	visiteurs.erase(m)
	if detruite and m.visible and is_inside_tree():
		effets.explosion(m.position + Vector3.UP * 12.0, maxf(m.demi_long, 24.0), m.modele.couleurs)
		Sons.jouer_ici("explosion_grosse" if m is Porteur else "explosion", m.position, 0.7)
	m.vivant = false
	m.queue_free()

func ajouter_batiment_voisin(f: DonneesBatiment, d: Dictionary, peer: int, n: int) -> Batiment:
	var b := Batiment.new()
	b.voisin = peer
	b.n_voisin = n
	add_child(b)
	b.installer(self, f, d.pos, d.pos + Vector3.UP * 120.0)
	var i := int(d.get("g", -1))
	if i >= 0 and i < relief.gisements.size() and relief.gisements[i].foreuse == null:
		b.gisement = relief.gisements[i]
		b.gisement.foreuse = b
		b.gisement.noeud.visible = false
	b.rotation.y = float(d.get("angle", 0.0))
	b.coque = clampf(float(d.get("vie", 1.0)), 0.01, 1.0) * f.coque
	b.alimente = bool(d.get("courant", false))
	b.recevoir_dome(float(d.get("dome", 0.0)))
	if not d.get("neuf", false):
		b.etape = Batiment.Etape.EN_SERVICE
		b.position = b._sol
		b.scale = Vector3.ONE
	batiments_voisins.append(b)
	relief._boucher(b._sol, ceili(b.rayon / Relief.CASE))
	return b

func retirer_batiment_voisin(b: Batiment, detruit: bool) -> void:
	batiments_voisins.erase(b)
	if not b.gisement.is_empty():
		b.gisement.foreuse = null
		b.gisement.noeud.visible = b.gisement.vu and b.gisement.stock > 0.0
	relief._boucher(b._sol, ceili(b.rayon / Relief.CASE), false)
	if detruit and is_inside_tree():
		effets.explosion(b.position + Vector3.UP * 14.0, b.rayon, LecteurVox.charger(b.fiche.modele).couleurs)
	b.queue_free()

## Les ennemis d'ici laissent la place à ceux du maître du monde.
func vider_hostiles() -> void:
	for h in hostiles:
		h.queue_free()
	hostiles.clear()
	for p in postes:
		p.attend = true

func recompter_les_camps() -> void:
	for i in camps.size():
		camps[i].reste = hostiles.filter(func(h: Hostile) -> bool: return h.camp == i).size()
	for i in postes.size():
		postes[i].reprendre_parias(hostiles.filter(func(h: Hostile) -> bool: return h.lieu == i))

func regler_gisement(i: int, stock: float) -> void:
	var g := relief.gisements[i]
	if g.foreuse and not g.foreuse.voisin: # notre foreuse est dessus : c'est la base qui compte
		return
	g.stock = clampf(stock, 0.0, g.max)
	g.noeud.scale = Vector3.ONE * 1.2 * lerpf(0.35, 1.0, g.stock / g.max)
	g.noeud.visible = g.vu and g.stock > 0.0 and g.foreuse == null

func voir_gisement(i: int) -> void:
	var g := relief.gisements[i]
	g.vu = true
	g.noeud.visible = g.stock > 0.0 and g.foreuse == null

func casser_rocher(i: int) -> void:
	var r: Dictionary = relief._rochers[i]
	r.vie = 0.0
	r.noeud.visible = false
	relief._boucher(r.pos, 2, false)

func ecrire_meteo() -> Array:
	return [meteo, suivante, reste_meteo, blizzard, _direction_vent]

func lire_meteo(l: Variant) -> void:
	if not (l is Array and l.size() == 5 and l[0] is int and l[1] is int and l[2] is float and l[3] is float and l[4] is float):
		return
	var avant := meteo
	meteo = clampi(l[0], 0, 2) as Meteo
	suivante = clampi(l[1], 0, 2) as Meteo
	reste_meteo = clampf(l[2], 0.0, 600.0)
	blizzard = lerpf(blizzard, clampf(l[3], 0.0, 1.0), 0.5)
	_direction_vent = l[4]
	if meteo != avant and not en_transit:
		parler(tete(), ["calme", "blizzard", "orage"][meteo])
		if meteo != Meteo.CALME:
			Sons.jouer("alerte", 0.6)

func _meteo_d_ailleurs() -> bool:
	return Reseau.sol.surface == self and not Reseau.sol.suis_maitre()

func _seisme_commence() -> void:
	if Reseau.sol.surface == self:
		Reseau.sol.seisme()

func trembler() -> void:
	_seisme = 0.0
	_faire_seismes(0.0)

func garages() -> Array:
	return batiments.filter(func(b: Batiment) -> bool: return b.alimente and b.fiche.role == DonneesBatiment.Role.GARAGE)

## Les machines laissées au garage ressortent et se remettent au travail.
func _sortir_du_garage() -> void:
	var g := garages()
	if g.is_empty():
		return
	var k := 0
	for id: String in colonie.machines:
		for n in int(colonie.machines[id]):
			var b: Batiment = g[k / 2 % g.size()]
			var p := b.position + Vector3((k % 2) * 44.0 - 22.0, 0, b.rayon + 24.0).rotated(Vector3.UP, b.rotation.y)
			p.y = relief.hauteur(p.x, p.z)
			Profil.mechas[id] = int(Profil.mechas.get(id, 0)) + 1
			var m := ajouter_machine(Profil.fiche_mecha(id), p, b.rotation.y)
			m.set_meta("garage", true)
			if m is Mecha:
				var c := _minerai_a_portee(p)
				if not c.is_empty():
					m.miner(c)
			k += 1
	colonie.machines.clear()
	interface.refaire_fiches()

func _minerai_a_portee(p: Vector3) -> Dictionary:
	var mieux := {}
	for g in relief.gisements:
		if g.vu and g.stock > 0.0 and g.foreuse == null and (mieux.is_empty() or g.pos.distance_to(p) < mieux.pos.distance_to(p)):
			mieux = g
	return mieux

## Au départ, ce qui est garé près d'un garage y reste.
func _rentrer_au_garage(m: Machine) -> bool:
	var place := 0
	for b in garages():
		place += b.fiche.places
	for id in colonie.machines:
		place -= int(colonie.machines[id])
	if place <= 0 or not garages().any(func(b: Batiment) -> bool: return Machine._plat(b.position - m.position).length() < 230.0) and not m.has_meta("garage"):
		return false
	var id := Profil.id_mecha(m.get_meta("fiche"))
	colonie.machines[id] = int(colonie.machines.get(id, 0)) + 1
	Profil.mechas[id] = int(Profil.mechas.get(id, 1)) - 1
	return true

func tete() -> Machine:
	return porteur # null seulement pendant que le vaisseau est en orbite

func _accueillir() -> void:
	meteo = Meteo.CALME
	arriver()

func _survivre(_delta: float) -> void:
	pass # pas de réserve d'oxygène ici : le vaisseau en apporte

func _verifier_fin() -> void:
	pass

# ------------------------------------------------------------------ arrivée et départ
## Le vaisseau perce les nuages et se stabilise au-dessus du sol.
func arriver() -> void:
	en_transit = true
	Voile.colorer(planete.nuages)
	Voile.annoncer("")
	porteur.pilote = false
	var c := Vector3(porteur.but.x, 0, porteur.but.z)
	var fin := relief.hauteur(c.x, c.z) + porteur.altitude
	camera.suivi = null
	camera.aller_a(c, true)
	camera.centre.y = relief.hauteur(c.x, c.z)
	camera.zoomer(700.0, true)
	blizzard = 0.55
	Voile.dissiper(2.4)
	Sons.jouer("descente", 0.8)
	var t := 0.0
	while t < 4.2:
		await get_tree().process_frame
		if not is_inside_tree(): # le joueur est retourné au menu en route
			return
		t += get_process_delta_time()
		var k := clampf(t / 4.2, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - k, 3.0)
		porteur.position = Vector3(c.x + 260.0 * (1.0 - e), lerpf(fin + 1100.0, fin, e), c.z + 420.0 * (1.0 - e))
		porteur.cap = 0.55 * (1.0 - e) + porteur.cap * 0.0
		porteur.rotation = Vector3(-0.55 * (1.0 - e), porteur.cap, 0)
		if k < 0.6:
			for i in 3:
				effets.cube(porteur.position + Vector3(randf_range(-20, 20), -8, randf_range(-50, 50)), Vector3(0, 90, 0), [Color("f5ad38"), Color("f2564b"), Color("8393a8")][randi() % 3], 0.6, 4.0)
			camera.secouer(4.0 * (1.0 - k), camera.centre)
	porteur.pilote = true
	porteur.but = c
	en_transit = false
	commandes.selectionner([porteur])
	parler(porteur, "arrivee_surface" if batiments.is_empty() else "retour_surface")
	if colonie:
		colonie.presente = true
		for b in batiments: # des dégâts ont pu avoir lieu en notre absence
			b.coque = b.dossier.coque * b.fiche.coque
		_sortir_du_garage()
		if colonie.menace > 0.0:
			_defense = colonie.assaillants
			colonie.menace = 0.0
			attaquer_au_sol(_defense, true)
		elif not Profil.sol_libre and not colonie.active() and not Profil.primes.has("conseil:base"):
			Profil.primes["conseil:base"] = true
			message.emit("Avec 18 fer, tu peux fonder une base : un générateur et une foreuse", Jeu.ACCENT)

## Retour en orbite, avec le vaisseau.
func remonter(force := false) -> void:
	if en_transit:
		return
	if not is_instance_valid(Jeu.orbite):
		message.emit("Pas de flotte en orbite : commence une partie en orbite pour relier les deux", Jeu.ACCENT)
		return
	if porteur.armature.poussee() < 0.35 and not force:
		message.emit(Touches.texte("Moteurs trop abîmés pour remonter : répare d'abord ({reparer})"), Jeu.ENNEMI)
		Sons.jouer("refus")
		return
	en_transit = true
	if is_instance_valid(porteur.escadrille):
		porteur.escadrille.tout_ranger()
	Voile.colorer(planete.nuages)
	commandes.rendre_commandes()
	interface.annuler_placement()
	porteur.pilote = false
	camera.suivi = null
	camera.aller_a(porteur.position)
	Sons.jouer("descente", 0.8)
	var depart := porteur.position
	var t := 0.0
	var voile := false
	while t < 3.6:
		await get_tree().process_frame
		if not is_inside_tree(): # le joueur est retourné au menu en route
			return
		t += get_process_delta_time()
		var k := t / 3.6
		porteur.position = depart + porteur.avant() * 420.0 * k * k + Vector3.UP * 1000.0 * k * k
		porteur.rotation = Vector3(0.6 * k, porteur.cap, 0)
		porteur.vel = porteur.avant() * 150.0
		if k > 0.5 and not voile:
			voile = true
			Voile.couvrir(1.5)
	await get_tree().create_timer(0.4).timeout
	if not is_inside_tree(): # le joueur est retourné au menu en route
		return
	coque_vaisseau = porteur.coque / porteur.fiche.coque
	organes_vaisseau = porteur.armature.ecrire()
	_quitter_le_sol()
	Jeu.orbite.revenir_de_surface(self, coque_vaisseau)

## Le vaisseau n'est plus là : la base est rangée jusqu'à la prochaine visite.
func _quitter_le_sol() -> void:
	if Jeu.aventure:
		_rembarquer()
		_synchroniser()
		colonie.presente = false
		_defense = 0
	machines.erase(porteur)
	commandes.selection.erase(porteur)
	commandes.survol = null
	interface.refaire_fiches()
	porteur.queue_free()
	porteur = null

## Le vaisseau s'est écrasé.
func perdre_porteur() -> void:
	if en_transit:
		return
	en_transit = true
	var cause := "Tu t'es écrasé sur %s à %d km/h." % [planete.nom, int(porteur.vitesse_choc * CameraTactique.pilotage().kmh_sol)]
	if is_instance_valid(porteur.escadrille):
		porteur.escadrille.tout_ranger()
	commandes.rendre_commandes()
	interface.annuler_placement()
	camera.suivi = null
	camera.set_process(false) # la caméra reste derrière l'épave
	var ou := porteur.position
	var gros := porteur.demi_long
	var t := 0.0
	while t < 3.2:
		await get_tree().process_frame
		if not is_inside_tree(): # le joueur est retourné au menu en route
			return
		var d := minf(get_process_delta_time(), 0.05)
		t += d
		for i in 2: # l'épave brûle
			if randf() < d * 45.0:
				effets.cube(ou + Vector3(randf_range(-0.6, 0.6) * gros, -4.0, randf_range(-0.6, 0.6) * gros), Vector3.UP * randf_range(18, 48) + vent * 0.12 + Effets._hasard() * 6.0,
					[Color("433533"), Color("282126"), Color("5c5560"), Color("f5ad38"), Color("d6731f")][randi() % 5], randf_range(0.8, 1.8), randf_range(2.5, 6.5))
	camera.set_process(true)
	organes_vaisseau = {}
	coque_vaisseau = 1.0
	_quitter_le_sol()
	if is_instance_valid(Jeu.orbite):
		Jeu.orbite.perdre_au_sol(self, cause)
	else: # mission lancée du menu : la Compagnie en envoie un autre
		message.emit(cause + " Un autre vaisseau arrive", Jeu.ENNEMI)
		reprendre(fiche_vaisseau, 1.0)

## Aventure : les méchas remontent avec le vaisseau, et leur soute avec eux.
func _rembarquer() -> void:
	eboulis.vider_benne()
	for m in machines.duplicate():
		if m != porteur:
			if m is Mecha:
				m.finir_prise()
				if m.soute > 0.0:
					_livrer(m, m.soute, m.position)
			_rentrer_au_garage(m)
			machines.erase(m)
			commandes.selection.erase(m)
			m.queue_free()

const MACHINES_ESSAI := 12 ## au-delà, le jeu ralentirait

## Aventure : nombre de méchas de ce type encore à bord.
func a_bord(f: DonneesMachine) -> int:
	if Profil.sol_libre:
		return 99
	var n := int(Profil.mechas.get(Profil.id_mecha(f), 0))
	for m in machines:
		if m.has_meta("fiche") and m.get_meta("fiche") == f:
			n -= 1
	return n

func baies_libres() -> int:
	var n := int(Profil.plan_sol.bilan().baies)
	for m in machines:
		if m != porteur and not m.has_meta("garage"):
			n -= m.fiche.encombrement
	return n

## Nouvelle descente dans une colonie déjà fondée.
func reprendre(f: DonneesVaisseau, coque_part: float) -> void:
	fiche_vaisseau = f
	coque_vaisseau = coque_part
	_creer_porteur()
	interface.refaire_fiches()
	arriver()

# ------------------------------------------------------------------ largage
## Pourquoi on ne peut pas larguer ici. Chaîne vide = c'est bon.
func refus_largage(f: Resource, p: Vector3) -> String:
	if Jeu.aventure and f is DonneesBatiment:
		if colonie.manque(f) != "":
			return colonie.manque(f)
	elif Jeu.aventure:
		if a_bord(f) <= 0:
			return "Plus de %s à bord" % f.nom
		if Profil.sol_libre:
			pass
		elif porteur.armature.genre_mort(DonneesModule.Genre.BAIE):
			return Touches.texte("Baie de largage en panne : répare ({reparer})")
		elif baies_libres() < f.encombrement:
			return "Pas assez de baies ou de rampes"
	elif ferraille < f.cout:
		return "Pas assez de ferraille"
	if blizzard > 0.6:
		return "%s : largage impossible" % planete.nom_tempete
	if porteur.hauteur_sol > region().altitude_largage:
		return "Vaisseau trop haut"
	if Machine._plat(p - porteur.position).length() > region().rayon_largage:
		return "Trop loin du vaisseau"
	if f is DonneesMachine:
		for m in machines:
			if m.fiche == f and f.genre in [DonneesMachine.Genre.ROUES, DonneesMachine.Genre.SPEEDER]: # les camions et les motos sont uniques, pas les autres
				return "%s est déjà au sol" % f.ia
		var maxi := MACHINES_ESSAI if Profil.sol_libre and Jeu.aventure else region().machines_max
		if machines.size() - 1 >= maxi:
			return "Déjà %d machines au sol" % maxi
		if f.genre == DonneesMachine.Genre.MECHA:
			return "" if not relief._grille_mecha.is_point_solid(relief._noeud(p)) else "Terrain trop accidenté"
		return "" if relief.praticable(p, 1) else "Terrain trop accidenté"
	var b: DonneesBatiment = f
	var r := maxf(LecteurVox.charger(b.modele).taille.x, 30.0) * 0.5
	if b.role == DonneesBatiment.Role.FOREUSE:
		return "" if not gisement_libre(p).is_empty() else "À poser sur un gisement"
	for g in relief.gisements:
		if g.vu and g.pos.distance_to(p) < r + 26.0:
			return "Garde ce gisement pour une foreuse"
	for a in batiments + batiments_voisins:
		if Machine._plat(a._sol - p).length() < a.rayon + r + 6.0:
			return "Trop près d'un bâtiment"
	var mini_h := INF
	var maxi_h := -INF
	for x in [-1.0, 0.0, 1.0]:
		for z in [-1.0, 0.0, 1.0]:
			var h := relief.hauteur(p.x + x * r * 0.8, p.z + z * r * 0.8)
			mini_h = minf(mini_h, h)
			maxi_h = maxf(maxi_h, h)
	if maxi_h - mini_h > 13.0:
		return "Terrain trop accidenté"
	return ""

func gisement_libre(p: Vector3) -> Dictionary:
	for g in relief.gisements:
		if g.vu and not g.filon and g.foreuse == null and g.stock > 0.0 and Machine._plat(g.pos - p).length() < 40.0:
			return g
	return {}

func larguer(f: Resource, p: Vector3) -> bool:
	if en_transit or refus_largage(f, p) != "":
		Sons.jouer("refus")
		return false
	if not Jeu.aventure:
		ferraille -= f.cout
	Sons.jouer("largage")
	if f is DonneesMachine:
		if Jeu.aventure and Profil.sol_libre: # achetée sur place si l'on n'en a plus
			var id := Profil.id_mecha(f)
			var dehors := machines.filter(func(m: Machine) -> bool: return m.has_meta("fiche") and m.get_meta("fiche") == f).size()
			Profil.mechas[id] = maxi(int(Profil.mechas.get(id, 0)), dehors + 1)
		var m := ajouter_machine(f, p, porteur.cap)
		m.allure = 0.0
		effets.onde(m.position + Vector3.UP * 4.0, 50.0, Color("c0ced6"))
		effets.rayon(porteur.position, m.position + Vector3.UP * 20.0, f.couleur, 9.0, 0.5)
		interface.refaire_fiches()
		commandes.selectionner([m])
		parler(m, "mecha_pose" if m is Mecha else ("char_pose" if m is Char else ("giravion_pose" if m is Giravion else ("speeder_pose" if m is Speeder else "deployee"))), {}, 1.0)
		return true
	var g := gisement_libre(p) if f.role == DonneesBatiment.Role.FOREUSE else {}
	var b := _poser_batiment(f, p, g)
	if colonie:
		colonie.payer(f)
		var id: String = f.resource_path.get_file().get_basename()
		var n := relief.gisements.find(g) if not g.is_empty() else -1
		b.dossier = {"id": id, "x": b._sol.x, "z": b._sol.z, "angle": b.rotation.y, "coque": 1.0, "alimente": false, "gisement": n, "recette": "", "t": 0.0}
		if n >= 0:
			colonie.gisements[str(n)] = g.stock
		if f.role == DonneesBatiment.Role.ATELIER: # la recette de la planète, pour commencer
			for k: String in Colonie.recettes():
				if Colonie.recettes()[k].entree.has(planete.ressource) and b.dossier.recette == "":
					b.dossier.recette = k
		colonie.batiments.append(b.dossier)
	recalculer_routes()
	return true

func _poser_batiment(f: DonneesBatiment, p: Vector3, g: Dictionary) -> Batiment:
	var b := Batiment.new()
	var r := maxf(LecteurVox.charger(f.modele).taille.x, 30.0) * 0.4
	if not g.is_empty():
		p = g.pos
		g.foreuse = b
		b.gisement = g
		g.noeud.visible = false
	p.y = -INF
	for x in [-1.0, 0.0, 1.0]:
		for z in [-1.0, 0.0, 1.0]:
			p.y = maxf(p.y, relief.hauteur(p.x + x * r, p.z + z * r))
	p.y = snappedf(p.y, Relief.PAS) + 0.5
	add_child(b)
	b.installer(self, f, p, porteur.position + Vector3.DOWN * 10.0)
	batiments.append(b)
	relief._boucher(p, ceili(b.rayon / Relief.CASE))
	return b

func ajouter_machine(f: DonneesMachine, pos: Vector3, angle: float) -> Machine:
	if f.genre == DonneesMachine.Genre.ROUES:
		return super(f, pos, angle)
	var m := nouvelle_machine(f)
	add_child(m)
	m.set_meta("fiche", f) # un mécha travaille sur une copie de sa fiche, au nom de son pilote
	m.installer(self, f, pos, angle)
	_armer(m, f)
	m.perdue.connect(_sur_perte)
	machines.append(m)
	return m

static func nouvelle_machine(f: DonneesMachine) -> Machine:
	match f.genre:
		DonneesMachine.Genre.MECHA: return Mecha.new()
		DonneesMachine.Genre.CHAR: return Char.new()
		DonneesMachine.Genre.GIRAVION: return Giravion.new()
	return Speeder.new()

## Toutes les machines de combat sont armées, en aventure comme dans les missions.
func _armer(m: Machine, f: DonneesMachine) -> void:
	if f.arme == "":
		return
	for id: String in Profil.armes_montees(Profil.id_mecha(f)) if Jeu.aventure else f.armes_serie:
		if id != "":
			var ou := m.point_armement()
			m.armer(Armurerie.reglee(id) if Jeu.aventure else Armurerie.fiche(id), ou[0], ou[1], ou[2])

## L'armement de ce type de machine a changé : celles qui sont posées le reçoivent.
func rearmer(id: String) -> void:
	for m in machines:
		if m.has_meta("fiche") and Profil.id_mecha(m.get_meta("fiche")) == id:
			for a in m.arsenal:
				a.queue_free()
			m.arsenal.clear()
			m.arme_sol = null
			m.chargeurs = null
			_armer(m, m.get_meta("fiche"))
			if m.arme_sol == null and m.outil == Machine.Outil.ARME:
				m.outil = m.outils()[0] as Machine.Outil if not m.outils().is_empty() else Machine.Outil.CAPACITE
			Reseau.sol.redire(m)

# ------------------------------------------------------------------ bandits au sol
func _creer_camps() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Profil.planete_id(planete)) + Profil.graine
	for i in region().camps:
		for essai in 500:
			var p := Vector3(rng.randf_range(-relief.zone.x, relief.zone.x) * 0.9, 0, rng.randf_range(-relief.zone.y, relief.zone.y) * 0.9)
			if i == 0: # le premier est assez près pour qu'on le croise
				p = _origine + Vector3(sin(essai * 2.4), 0, cos(essai * 2.4)) * rng.randf_range(780, 1050)
			if absf(p.x) > relief.zone.x - 180.0 or absf(p.z) > relief.zone.y - 180.0 or not relief.praticable(p, 4) or relief.sur_glace(p):
				continue
			if relief.dans_un_poste(p, 220.0) or p.distance_to(_origine) < 700.0 or relief.sites.any(func(s: Vector3) -> bool: return s.distance_to(p) < 1000.0) or camps.any(func(c: Dictionary) -> bool: return c.pos.distance_to(p) < 650.0):
				continue
			if relief.gisements.any(func(g: Dictionary) -> bool: return g.pos.distance_to(p) < 120.0):
				continue
			p.y = relief.hauteur(p.x, p.z)
			var cle := "%s:%d" % [Profil.planete_id(planete), i]
			var rase: bool = Profil.camps.has(cle) and Profil.escales - int(Profil.camps[cle]) <= 10
			var c := {"pos": p, "reste": 0, "vu": false, "noeud": relief._poser("camp_bandit", p, rng.randf() * TAU, 1.25), "cle": cle}
			camps.append(c)
			relief._boucher(p, 4)
			if rase:
				break
			for k in 2 + mini(i, 2): # les camps éloignés sont mieux gardés
				_ajouter_hostile("affut", p + Vector3(sin(k * 2.6 + i), 0, cos(k * 2.6 + i)) * 62.0, i)
			for k in 1 + mini(i, 2):
				_ajouter_hostile("motard", p + Vector3(sin(k * 2.1), 0, cos(k * 2.1)) * 90.0, i)
			if i >= 1: # les camps éloignés savent se défendre d'un vaisseau
				_ajouter_hostile("batterie", p + Vector3(-52, 0, 44), i)
			for k in 1 + mini(i, 2) / 2:
				_ajouter_hostile("drone", p + Vector3(sin(k * 3.0 + 1.0), 0, cos(k * 3.0 + 1.0)) * 40.0, i)
			c.reste = hostiles.filter(func(h: Hostile) -> bool: return h.camp == i).size()
			break

## Faune : une seule meute chasse à la fois, et trois bêtes au plus. Ensuite, un répit.
const BETES_MAX := 3
const REPIT := 60.0
const DELAI_MEUTE := 180.0
var _meute_active := 0
var _repit := 12.0
var _numero_meute := 0
var _prochaine_meute := DELAI_MEUTE

func creer_meute(id: String, p: Vector3, nombre := 0) -> void:
	_numero_meute += 1
	var f: DonneesHostile = Jeu.lire(DOSSIER_HOSTILES + id + ".tres")
	for k in (nombre if nombre > 0 else f.meute):
		_ajouter_hostile(id, p + Vector3(sin(k * 2.1), 0, cos(k * 2.1)) * 26.0, Hostile.FAUNE).meute = _numero_meute

## Les meutes de la planète, loin du point d'arrivée.
func _creer_faune() -> void:
	for id: String in planete.faune:
		for g in int(planete.faune[id]):
			_lacher_meute(id)

func _lacher_meute(id: String) -> void:
	for essai in 200:
		var p := Vector3(randf_range(-relief.zone.x, relief.zone.x) * 0.92, 0, randf_range(-relief.zone.y, relief.zone.y) * 0.92)
		if p.distance_to(relief.depart) < 700.0 or relief.sites.any(func(s: Vector3) -> bool: return s.distance_to(p) < 700.0) or relief.dans_un_poste(p, 160.0) or relief.sur_glace(p) or not relief.praticable(p, 3) or machine_proche(p, 700.0):
			continue
		if camps.any(func(c: Dictionary) -> bool: return c.pos.distance_to(p) < 260.0) or hostiles.any(func(h: Hostile) -> bool: return h.camp == Hostile.FAUNE and h.position.distance_to(p) < 600.0):
			continue
		creer_meute(id, p)
		return

## Une bête demande si c'est son tour de chasser. Une bête blessée répond même pendant le répit.
func peut_chasser(h: Hostile) -> bool:
	if _meute_active != 0 and _meute_active != h.meute:
		return false
	if _repit > 0.0 and h.alerte <= 0.0:
		return false
	if hostiles.filter(func(a: Hostile) -> bool: return a != h and a.est_bete() and a.cible != null).size() >= BETES_MAX:
		return false
	_meute_active = h.meute
	return true

func _calmer_la_faune(delta: float) -> void:
	_repit = maxf(_repit - delta, 0.0)
	if _meute_active != 0 and not hostiles.any(func(h: Hostile) -> bool: return h.meute == _meute_active and h.cible != null):
		_meute_active = 0
		_repit = REPIT
	_prochaine_meute -= delta
	if _prochaine_meute <= 0.0: # la nature reprend ses droits, loin des regards
		_prochaine_meute = DELAI_MEUTE
		for id: String in planete.faune:
			var f: DonneesHostile = Jeu.lire(DOSSIER_HOSTILES + id + ".tres")
			if hostiles.filter(func(h: Hostile) -> bool: return h.fiche == f).size() < f.meute * int(planete.faune[id]):
				_lacher_meute(id)

## Carte achetée dans une base habitée : tout apparaît.
func tout_reveler() -> void:
	sonder(Vector3.ZERO, 1e6)
	for c in camps:
		c.vu = true
	for p in postes:
		p.vu = true

func poste_habite(p: Vector3) -> Poste:
	for q in postes:
		if q.accueille(p):
			return q
	return null

## Affiche les nouvelles des contrats.
func annoncer(l: Array) -> void:
	for n in l:
		message.emit(n[0], n[1])

func _ajouter_hostile(id: String, p: Vector3, camp: int) -> Hostile:
	var h := Hostile.new()
	add_child(h)
	h.camp = camp
	h.installer(self, Jeu.lire(DOSSIER_HOSTILES + id + ".tres"), p)
	hostiles.append(h)
	return h

func hostile_proche(p: Vector3, portee: float) -> Hostile:
	var mieux: Hostile = null
	for h in hostiles:
		var d := h.position.distance_to(p)
		if d < portee:
			portee = d
			mieux = h
	return mieux

func machine_proche(p: Vector3, portee: float) -> Machine:
	var mieux: Machine = null
	for m in toutes():
		if m.vivant and not m.volant and m.position.distance_to(p) < portee:
			portee = m.position.distance_to(p)
			mieux = m
	return mieux

## Le vaisseau, s'il vole assez près pour un tir antiaérien.
func cible_en_vol(p: Vector3, portee: float) -> Node3D:
	var mieux: Node3D = null
	if porteur and porteur.pilote and porteur.vivant and not en_transit and porteur.hauteur_sol > 14.0 and porteur.position.distance_to(p) < portee:
		mieux = porteur
		portee = porteur.position.distance_to(p)
	for m in toutes():
		if m != porteur and m.vivant and m.visible and en_l_air(m) and m.position.distance_to(p) < portee:
			mieux = m
			portee = m.position.distance_to(p)
	return mieux

## Rien entre les deux points ? (le relief sert de couvert)
func voit(a: Vector3, b: Vector3) -> bool:
	var n := int(a.distance_to(b) / 22.0)
	for i in range(1, n):
		var p := a.lerp(b, float(i) / n)
		if p.y < relief.hauteur(p.x, p.z) - 1.0:
			return false
	return true

## Où tirer pour toucher une cible qui bouge.
static func anticiper(de: Vector3, but: Vector3, vitesse: Vector3, arme: DonneesArme, tireur := Vector3.ZERO) -> Vector3:
	if arme.type in [DonneesArme.Type.RAYON, DonneesArme.Type.ARC]:
		return but
	return Balistique.solution(arme, de, but, vitesse, tireur, Physique.monde)

## Point visé par le joueur : l'hostile près du viseur, sinon le relief.
## Le radar ou le sonar de la machine que l'on conduit.
func _tenir_radar(delta: float) -> void:
	var m := commandes.conduite
	if m == null or not is_instance_valid(m) or not m.vivant or en_transit:
		return
	if m.radar == null:
		m.radar = RadarSol.de_machine(m)
	m.radar.avancer(delta)

func commander_radar(quoi: String) -> void:
	var m := commandes.conduite
	if m == null or m.radar == null or en_transit:
		return
	var r := m.radar
	var fait := false
	match quoi:
		"cibler":
			fait = r.cibler(camera.oeil_visee(), camera.direction_visee())
		"radar":
			fait = r.changer_de_mode()
			if fait:
				message.emit("Radar allumé" if r.mode == Radar.Mode.VEILLE else "Radar éteint : écoute silencieuse", Jeu.JOUEUR)
		"impulsion":
			fait = r.emettre()
			if fait and m.fiche.capacite == DonneesMachine.Capacite.SONAR and m.capacite_prete(): # son sonar trouve aussi le minerai
				m.utiliser_capacite()
	Sons.jouer("clic" if fait else "refus", 0.6)
	if not fait and r.en_panne():
		message.emit("Radar en panne", Jeu.ENNEMI)

## Le voit-on, à l'œil, au radar ou au sonar ?
func connu(h: Hostile) -> bool:
	var m := commandes.conduite
	return m == null or not is_instance_valid(m) or m.radar == null or m.radar.connait(h)

## Ce qu'une arme peut accrocher. Une bombe : les bâtiments et les tourelles. Un missile : aussi les machines des joueurs adverses.
## Contre un joueur, un canon ne reçoit que le repère d'avance : c'est à toi de viser.
func _accrochables(arme: DonneesArme) -> Array:
	if arme.largage:
		return infrastructures()
	if visiteurs.is_empty():
		return hostiles
	var l := []
	l.append_array(hostiles)
	l.append_array(visiteurs.filter(Reseau.sol.attaquable))
	return l

## Ce qui est bâti chez l'ennemi : ses tourelles, et les bases des joueurs adverses.
func infrastructures() -> Array:
	var l := []
	l.append_array(hostiles.filter(func(h: Hostile) -> bool: return h.vivant and h.fixe()))
	l.append_array(batiments_voisins.filter(Reseau.sol.attaquable_bati))
	return l

func point_vise(de: Vector3, m: Machine, arme: DonneesArme) -> Vector3:
	var oeil := camera.oeil_visee()
	var dir := camera.direction_visee()
	var devant := maxf((m.position - oeil).dot(dir), 0.0) # la caméra est derrière la machine
	var ecart := cos(deg_to_rad(CameraTactique.pilotage().aide_visee_sol))
	if arme.verrouillage > 0.0:
		ecart = cos(deg_to_rad(maxf(arme.cone * 0.5, CameraTactique.pilotage().aide_visee_sol)))
	var mieux: Node3D = null
	for h: Node3D in _accrochables(arme):
		var d := TirsSol.centre_de(h) - oeil
		if d.length() < arme.portee + devant and d.dot(dir) > devant and d.normalized().dot(dir) > ecart:
			ecart = d.normalized().dot(dir)
			mieux = h
	var tenue := m.radar.tenue() as Hostile if m.radar else null # verrouillée : la viser, ou viser son point d'avance, suffit
	if tenue and not arme.largage and TirsSol.centre_de(tenue).distance_to(de) < arme.portee:
		var aide := deg_to_rad(Radar.reglages().aide_canon)
		if dir.angle_to(TirsSol.centre_de(tenue) - oeil) < aide or dir.angle_to(anticiper(de, TirsSol.centre_de(tenue), tenue.vitesse_reelle(), arme, m.vitesse_reelle()) - oeil) < aide:
			mieux = tenue
	if m.arme_sol:
		m.arme_sol.cible = mieux
	if mieux is Machine and not arme.type in [DonneesArme.Type.MISSILE, DonneesArme.Type.PROJECTILE]: # un joueur : le rayon part droit dans le viseur
		return oeil + dir * oeil.distance_to(mieux.position)
	if mieux:
		var but := anticiper(de, TirsSol.centre_de(mieux), mieux.vitesse_reelle(), arme, m.vitesse_reelle())
		if arme.type == DonneesArme.Type.PROJECTILE and not arme.largage and (mieux is Machine or not Balistique.assistee()): # l'obus part là où l'on vise, à la bonne hausse pour cette distance
			var repere := repere_d_avance(de, mieux, arme, m)
			var vise := oeil + dir * oeil.distance_to(repere)
			if mieux is Machine or dir.angle_to(repere - oeil) > deg_to_rad(Balistique.reglages().aide_repere) + TirsSol.rayon_de(mieux) * 0.35 / maxf(oeil.distance_to(repere), 1.0):
				but += vise - repere
		return but
	var p := oeil + dir * (arme.portee + devant)
	for i in int(arme.portee / 8.0):
		var q := oeil + dir * (devant + 10.0 + i * 8.0)
		if q.y < relief.hauteur(q.x, q.z):
			p = q
			break
	return anticiper(de, p, Vector3.ZERO, arme, m.vitesse_reelle())

## Là où sera cette cible quand l'obus arrivera : le viseur doit être dessus. La hausse, elle, se règle toute seule.
func repere_d_avance(de: Vector3, c: Node3D, arme: DonneesArme, m: Machine) -> Vector3:
	return Balistique.solution(arme, de, TirsSol.centre_de(c), c.vitesse_reelle() if c.has_method("vitesse_reelle") else Vector3.ZERO, m.vitesse_reelle(), trajet, false)

## Tout ce que nos tirs peuvent toucher : les ennemis, les machines et les bases des joueurs adverses.
func adversaires() -> Array:
	if visiteurs.is_empty() and batiments_voisins.is_empty():
		return hostiles
	var l := []
	l.append_array(hostiles)
	l.append_array(visiteurs.filter(Reseau.sol.attaquable))
	l.append_array(batiments_voisins.filter(Reseau.sol.attaquable_bati))
	return l

## Ce joueur nous a-t-il attaqués ? Nos défenses automatiques ne tirent sur personne d'autre.
func joueur_hostile(p: int) -> bool:
	if Reseau.rencontre.par_equipes():
		return Reseau.rencontre.combat() and not Reseau.allie(p)
	return Reseau.joueurs.has(p) and Reseau.joueurs[p].hostile > Reseau.horloge()

func en_l_air(n: Node3D) -> bool:
	if n is Hostile:
		return n.fiche.comportement == DonneesHostile.Comportement.DRONE
	return n is Porteur and n.pilote and n.hauteur_sol > 14.0 or n is Giravion and n.en_vol()

## Ce que vise une défense automatique. « antiaerien » : d'abord ce qui vole. « sol » : sinon, ce qui est au sol.
func cible_auto(p: Vector3, portee: float, antiaerien := false, sol := true) -> Node3D:
	var l := []
	l.append_array(hostiles)
	l.append_array(visiteurs.filter(func(m: Machine) -> bool: return joueur_hostile(m.jumeau.peer) and Reseau.sol.attaquable(m)))
	var mieux: Node3D = null
	var note := INF
	for n: Node3D in l:
		var d := n.position.distance_to(p)
		var vole := en_l_air(n)
		if d > portee or not vole and not sol or n is Porteur and not antiaerien:
			continue
		if antiaerien and not vole:
			d += portee
		if d < note:
			note = d
			mieux = n
	return mieux

# ------------------------------------------------------------------ dômes
var _domes: Array[Batiment] = []
var _nb_batis := -1

## Une tourelle dont le sol s'effondre descend avec lui.
func _asseoir_les_tourelles() -> void:
	for h in hostiles:
		if h.fixe():
			h.position.y = move_toward(h.position.y, relief.hauteur(h.position.x, h.position.z), 0.7)

func _compter_les_domes() -> void:
	var n := batiments.size() * 1000 + batiments_voisins.size()
	if n != _nb_batis:
		_nb_batis = n
		_domes.clear()
		for b: Batiment in batiments + batiments_voisins:
			if b.fiche.role == DonneesBatiment.Role.DOME:
				_domes.append(b)

## Ce dôme arrête-t-il les tirs de ce camp ? « de » : le joueur qui tire, 0 pour nous.
func _dome_arrete(b: Batiment, camp: int, de: int) -> bool:
	if not is_instance_valid(b) or not b.dome_leve():
		return false
	if camp == 1:
		return true
	if b.voisin == de or not Reseau.reglages().pvp:
		return false
	if de == 0 or b.voisin == 0:
		return not Reseau.allie(b.voisin + de)
	return true

## Le premier dôme que ce trajet traverse de dehors en dedans : [dôme, point]. Vide s'il n'y en a pas.
func dome_sur(a: Vector3, b: Vector3, camp: int, de: int) -> Array:
	var r := []
	for d in _domes:
		if not _dome_arrete(d, camp, de):
			continue
		var o := a - d.position
		var v := b - a
		var c := o.length_squared() - d.fiche.rayon_effet * d.fiche.rayon_effet
		if c <= 0.0: # il part de dedans
			continue
		var q := v.length_squared()
		var k := o.dot(v)
		var delta := k * k - q * c
		if k >= 0.0 or delta < 0.0 or q < 0.0001:
			continue
		var t := (-k - sqrt(delta)) / q
		if t <= 1.0 and (r.is_empty() or t < r[2]):
			r = [d, a + v * t, t]
	return r

## « p » est-il sous un dôme qui le protège de ce qui éclate en « de_la » ?
func a_couvert(p: Vector3, de_la: Vector3, camp: int, de: int) -> bool:
	for d in _domes:
		if _dome_arrete(d, camp, de) and d.position.distance_to(p) < d.fiche.rayon_effet and d.position.distance_to(de_la) >= d.fiche.rayon_effet - 1.0:
			return true
	return false

## Où tombe une bombe lâchée d'ici à cette vitesse.
func chute_de_bombe(p: Vector3, vit: Vector3, arme: DonneesArme) -> Vector3:
	var v := vit + Vector3.DOWN * arme.vitesse_projectile
	var g := Physique.pesanteur(trajet) * arme.chute
	for i in 240:
		v.y -= g * 0.05
		p += v * 0.05
		if p.y < relief.hauteur(p.x, p.z) + 1.0:
			break
	return p

# ------------------------------------------------------------------ bombes : cratère et souffle
## Une de nos bombes explose. Tous les joueurs de ce monde gardent le même cratère.
func exploser(p: Vector3, arme: DonneesArme) -> void:
	var r := _place_pour_un_cratere(p, arme.cratere) if p.y - relief.hauteur(p.x, p.z) < 26.0 else 0.0
	deflagrer(p, arme, r, 0)
	Reseau.sol.deflagration(p, arme, r)

func deflagrer(p: Vector3, arme: DonneesArme, r: float, de: int) -> void:
	if r != 0.0:
		relief.creuser(p, r)
		for i in relief.rochers_pres(p):
			if relief._rochers[i].vie > 0.0 and Vector2(relief._rochers[i].pos.x - p.x, relief._rochers[i].pos.z - p.z).length() < absf(r) * 1.3 + 8.0:
				casser_rocher(i)
	if arme.souffle > 0.0:
		Souffle.lancer(self, p, arme, de)

## Rayon du trou, réduit s'il gêne. Négatif : on brûle le sol sans le creuser, pour ne pas déterrer un bâtiment ou un gisement.
func _place_pour_un_cratere(p: Vector3, r: float) -> float:
	if r <= 0.0 or relief.sur_glace(p) and not trajet.lac_praticable:
		return 0.0
	for k: float in [1.0, 0.6]:
		if _sol_libre(p, r * k * 1.45):
			return r * k
	return -r * 0.8

func _sol_libre(p: Vector3, r: float) -> bool:
	if relief.dans_un_poste(p, r) or _astroport and _plat_loin(p, relief.depart) < 130.0 + r:
		return false
	for b: Batiment in batiments + batiments_voisins:
		if b.vivant and _plat_loin(b._sol, p) < b.rayon + r:
			return false
	for l: Array in [[relief.gisements, 30.0], [relief.caches, 26.0], [relief.crevasses, 40.0], [camps, 55.0]]:
		for x: Dictionary in l[0]:
			if _plat_loin(x.pos, p) < l[1] + r:
				return false
	return true

func sous_un_dome(p: Vector3) -> bool:
	return _domes.any(func(d: Batiment) -> bool: return is_instance_valid(d) and d.dome_leve() and d.position.distance_to(p) < d.fiche.rayon_effet)

func frapper_dome(b: Batiment, d: float, arme: DonneesArme, ou: Vector3, camp: int, de: int, voulu: bool) -> void:
	b._dome.frapper(ou)
	d *= arme.contre_bouclier
	if camp == 1 or de != 0:
		if camp == 1: # le tir d'un ennemi du jeu : chacun compte pour ce qui est à lui
			b.absorber(d, ou)
	else:
		Reseau.sol.frapper_batiment(b, d, arme, ou, true, voulu)

func tirer_rayon(a: Vector3, dir: Vector3, arme: DonneesArme, voulu := true) -> void:
	var fin := a + dir * arme.portee
	for i in range(1, int(arme.portee / 12.0)):
		var q := a + dir * i * 12.0
		if q.y < relief.hauteur(q.x, q.z):
			fin = q
			break
	var dome := dome_sur(a, fin, 0, 0)
	if not dome.is_empty():
		fin = dome[1]
	var arrete := dome.is_empty()
	var long := a.distance_to(fin)
	var sur_ligne := adversaires().filter(func(h: Node3D) -> bool:
		var t := (TirsSol.centre_de(h) - a).dot(dir)
		return t > 0.0 and t < long and (a + dir * t).distance_to(TirsSol.centre_de(h)) < TirsSol.rayon_de(h) + 4.0)
	sur_ligne.sort_custom(func(x: Node3D, y: Node3D) -> bool: return x.position.distance_to(a) < y.position.distance_to(a))
	for k in mini(sur_ligne.size(), arme.perce + 1):
		var h: Node3D = sur_ligne[k]
		if k == arme.perce:
			fin = TirsSol.centre_de(h)
			arrete = true
		if arme.zone > 0.0:
			tirs._boum(h.position, arme)
		var q := Balistique.frapper_sol(arme, h, TirsSol.centre_de(h), dir)
		tirs.toucher(h, arme.degats * q[1], arme, TirsSol.centre_de(h), voulu)
		if voulu:
			tirs.annoncer(q[0], h, TirsSol.centre_de(h))
	if not arrete:
		frapper_dome(dome[0], arme.degats, arme, fin, 0, 0, voulu)
	effets.rayon(a, fin, arme.couleur, arme.epaisseur, 0.35)
	Reseau.sol.faisceau_parti(0, a, fin, arme.couleur, arme.epaisseur, 0.35, arme.son)
	effets.etincelles(fin, arme.couleur, 6, 60.0, 0.4, 2.0)

## Gros laser : brûle tout ce qu'il traverse pendant « secondes » (0 : on cherche seulement où il s'arrête). Renvoie son bout.
func bruler_au_rayon(a: Vector3, dir: Vector3, arme: DonneesArme, secondes: float, voulu := true) -> Vector3:
	var fin := a + dir * arme.portee
	for i in range(1, int(arme.portee / 6.0)):
		var q := a + dir * i * 6.0
		if q.y < relief.hauteur(q.x, q.z):
			fin = q
			break
	var dome := dome_sur(a, fin, 0, 0)
	if not dome.is_empty():
		fin = dome[1]
	var arrete := dome.is_empty()
	var long := a.distance_to(fin)
	var l := []
	for h: Node3D in adversaires():
		var c := TirsSol.centre_de(h)
		var t := (c - a).dot(dir)
		if h.vivant and t > 0.0 and t < long and (a + dir * t).distance_to(c) < TirsSol.rayon_de(h) + arme.epaisseur * 0.7:
			l.append([t, h])
	l.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	for k in mini(l.size(), arme.perce + 1):
		if k == arme.perce:
			fin = a + dir * l[k][0]
			arrete = true
		if secondes > 0.0:
			tirs.toucher(l[k][1], arme.degats * secondes, arme, TirsSol.centre_de(l[k][1]), voulu)
	if not arrete and secondes > 0.0:
		frapper_dome(dome[0], arme.degats * secondes, arme, fin, 0, 0, voulu)
	return fin

func tirer_arc(a: Vector3, dir: Vector3, arme: DonneesArme, voulu := true) -> void:
	var touches := []
	var p := a
	var h: Node3D = null
	var mieux := 0.55
	var tous := adversaires().filter(func(c: Node3D) -> bool: return not a_couvert(TirsSol.centre_de(c), a, 0, 0))
	for c: Node3D in tous:
		var d := TirsSol.centre_de(c) - a
		if d.length() < arme.portee and d.normalized().dot(dir) > mieux:
			mieux = d.normalized().dot(dir)
			h = c
	var dome := dome_sur(a, a + dir * arme.portee, 0, 0)
	if h == null and not dome.is_empty():
		frapper_dome(dome[0], arme.degats, arme, dome[1], 0, 0, voulu)
		effets.arc(a, dome[1], arme.couleur, arme.epaisseur)
		Reseau.sol.faisceau_parti(1, a, dome[1], arme.couleur, arme.epaisseur, 0.1, arme.son)
		return
	if h == null:
		effets.arc(a, a + dir * arme.portee * 0.6, arme.couleur, arme.epaisseur)
		Reseau.sol.faisceau_parti(1, a, a + dir * arme.portee * 0.6, arme.couleur, arme.epaisseur, 0.1, arme.son)
		return
	for k in arme.perce + 1:
		var q := TirsSol.centre_de(h)
		effets.arc(p, q, arme.couleur, arme.epaisseur)
		Reseau.sol.faisceau_parti(1, p, q, arme.couleur, arme.epaisseur, 0.1, arme.son if k == 0 else "")
		p = q
		touches.append(h)
		tirs.toucher(h, arme.degats * pow(0.8, k), arme, q, voulu)
		var suivant: Node3D = null
		var dmin := 130.0
		for c: Node3D in tous:
			if not c in touches and c.position.distance_to(p) < dmin:
				dmin = c.position.distance_to(p)
				suivant = c
		if suivant == null:
			break
		h = suivant

## Tout le camp réagit quand l'un des siens est touché.
func alerter(h: Hostile) -> void:
	for a in hostiles:
		if a.camp == h.camp and a.position.distance_to(h.position) < (420.0 if h.camp >= -1 else 130.0) and a.meute == h.meute:
			a.alerte = maxf(a.alerte, 9.0)

const PRIME_CAMP := 60
const PRIME_CAMP_LOIN := 25

func hostile_detruit(h: Hostile) -> void:
	hostiles.erase(h)
	var ici := Profil.planete_id(planete)
	if not h.distant and Reseau.sol.surface == self:
		Reseau.sol.hostile_mort(h)
	var a_nous := h.dernier == 0 # sinon, le butin est à celui qui l'a abattu
	if a_nous and h.fiche.butin > 0:
		Profil.credits += h.fiche.butin
		interface.texte_flottant("+%d cr" % h.fiche.butin, h.position + Vector3.UP * 12.0, Jeu.ACCENT)
	if a_nous and h.fiche.depouille != "":
		var n := Profil.ranger(h.fiche.depouille, h.fiche.nb_depouille)
		if n > 0:
			interface.texte_flottant("+%d %s" % [n, Profil.ressource(h.fiche.depouille).nom], h.position + Vector3.UP * 6.0, Profil.ressource(h.fiche.depouille).couleur)
	if a_nous and h.est_bete():
		annoncer(Contrats.signaler(DonneesContrat.Type.CHASSE, ici))
	if h.camp < 0:
		return
	var c := camps[h.camp]
	c.reste -= 1
	if c.reste > 0:
		return
	Profil.camps[c.cle] = Profil.escales
	annoncer(Contrats.signaler(DonneesContrat.Type.CAMP, ici))
	var prime := PRIME_CAMP + PRIME_CAMP_LOIN * h.camp
	Profil.credits += prime
	Profil.ranger("5_ferraille", 8)
	Sons.jouer("victoire")
	var gain := "Camp rasé : %d crédits et de la ferraille" % prime
	if not Profil.primes.has("arme:" + c.cle): # la première fois, le camp cache une arme
		Profil.primes["arme:" + c.cle] = true
		for id in Armurerie.armes_sol():
			if not Profil.possede_arme(id):
				Profil.gagner_arme(id)
				gain = "Camp rasé : %d crédits, et une arme trouvée : %s" % [prime, Armurerie.fiche(id).nom]
				break
	message.emit(gain, Jeu.VERT)

func _bandits_au_sol(delta: float) -> void:
	_attente_defense -= delta
	if _defense > 0 and _attente_defense <= 0.0 and not hostiles.any(func(h: Hostile) -> bool: return h.camp == -1):
		message.emit("Base défendue : +%d cr" % (_defense * 30), Jeu.VERT)
		Profil.credits += _defense * 30
		_defense = 0
		Sons.jouer("victoire")
	touche_confirmee = maxf(touche_confirmee - delta, 0.0)
	for c in camps:
		if not c.vu and machines.any(func(m: Machine) -> bool: return m.position.distance_to(c.pos) < 760.0):
			c.vu = true
			if c.reste > 0:
				message.emit("Camp de bandits repéré", Jeu.ENNEMI)
				Sons.jouer("alerte", 0.5)
	# les canons du vaisseau
	_canon_porteur -= delta
	if _canon_porteur <= 0.0 and porteur and not en_transit:
		_canon_porteur = 0.4
		var h := hostile_proche(porteur.position, PORTEE_PORTEUR)
		if h:
			effets.rayon(porteur.position + Vector3.DOWN * 6.0, h.position, Color("46c8ee"), 1.6, 0.16)
			Reseau.sol.faisceau_parti(0, porteur.position + Vector3.DOWN * 6.0, h.position, Color("46c8ee"), 1.6, 0.16, "laser")
			h.encaisser(9.0, Armurerie.fiche("laser"), h.position)
			Sons.jouer_ici("laser", porteur.position, 0.5)
	# de temps en temps, des motards viennent chercher les machines
	if machine_proche(Vector3.ZERO, INF) == null or en_transit or not Reseau.sol.suis_maitre():
		return
	_prochaine_attaque -= delta
	if _prochaine_attaque <= 0.0:
		_prochaine_attaque = randf_range(DELAI_ATTAQUE.x, DELAI_ATTAQUE.y)
		if camps.any(func(c: Dictionary) -> bool: return c.reste > 0) and hostiles.filter(func(h: Hostile) -> bool: return h.camp == -1).size() < 6:
			var autres := visiteurs.filter(func(v: Machine) -> bool: return not v.volant and v.vivant and v.visible)
			if not autres.is_empty() and randf() < float(autres.size()) / (autres.size() + 1.0): # à plusieurs, chacun son tour
				lancer_motards(clampi(1 + Profil.escales / 5, 1, 4), false, autres.pick_random().position)
			else:
				attaquer_au_sol(clampi(1 + Profil.escales / 5, 1, 4))

## « base » : ils visent les bâtiments plutôt que la machine la plus proche.
func attaquer_au_sol(n: int, base := false) -> void:
	var m := commandes.conduite if commandes.conduite and not commandes.conduite.volant else machine_proche(porteur.position if porteur else Vector3.ZERO, INF)
	var la := m.position if m else (porteur.position if porteur else relief.depart)
	if (base or m == null) and not batiments.is_empty():
		la = batiments.pick_random().position
	_attente_defense = 5.0
	if Reseau.sol.surface == self and not Reseau.sol.suis_maitre():
		Reseau.sol.demander_attaque(n, base, la)
	else:
		lancer_motards(n, base, la)
	message.emit("Motards bandits en approche" if n > 1 else "Un motard bandit approche", Jeu.ENNEMI)
	Sons.jouer("alerte", 0.7)

var _attente_defense := 0.0

## Un endroit à 620 d'ici d'où une moto peut vraiment venir jusqu'à nous.
func place_d_assaut(la: Vector3) -> Vector3:
	var a := randf() * TAU
	var secours := Vector3.INF
	var chemins := 0
	for essai in 40:
		var p := la + Vector3(sin(a), 0, cos(a)) * (620.0 + essai * 8.0)
		a += 2.4
		if absf(p.x) > relief.zone.x - 80.0 or absf(p.z) > relief.zone.y - 80.0 or not relief.praticable(p, 2) or relief.dans_un_poste(p, 60.0):
			continue
		if secours == Vector3.INF:
			secours = p
		var route := relief.chemin(p, la)
		chemins += 1
		if route.size() > 2 and route.size() < 120 or chemins >= 5:
			return p if route.size() > 2 else secours
	return secours if secours != Vector3.INF else la + Vector3(sin(a), 0, cos(a)) * 400.0

func batiment_proche(p: Vector3) -> Batiment:
	var mieux: Batiment = null
	var d := INF
	for b: Batiment in batiments + batiments_voisins:
		if b.en_service() and b.position.distance_to(p) < d:
			d = b.position.distance_to(p)
			mieux = b
	return mieux

## Un pillard qui n'a plus rien à faire ici s'en va, sans prime pour personne.
func hostile_reparti(h: Hostile) -> void:
	hostiles.erase(h)
	if not h.distant and Reseau.sol.surface == self:
		h.dernier = -1
		Reseau.sol.hostile_mort(h)

func lancer_motards(n: int, base: bool, la: Vector3) -> void:
	var centre := place_d_assaut(la)
	for k in n:
		var p := centre
		for essai in 12:
			p = centre + Vector3(randf_range(-60, 60), 0, randf_range(-60, 60))
			if relief.praticable(p, 1):
				break
			p = centre
		var h := _ajouter_hostile("motard", p, -1)
		h.alerte = 60.0
		h.poste = la
		h.assaut = base

## Ce qu'un hostile peut viser : une machine, ou un bâtiment s'il attaque la base.
func cible_proche(p: Vector3, portee: float, batiments_aussi: bool) -> Node3D:
	var c: Node3D = machine_proche(p, portee)
	if batiments_aussi:
		var d := c.position.distance_to(p) if c else portee
		for b in batiments + batiments_voisins:
			if b.en_service() and b.position.distance_to(p) < d:
				d = b.position.distance_to(p)
				c = b
	for d in drones_en_vol(): # un drone très proche détourne l'attention
		if d.position.distance_to(p) < (c.position.distance_to(p) if c else portee) * 0.6:
			c = d
	return c

# ------------------------------------------------------------------ drones du vaisseau
func drones_en_vol() -> Array[Drone]:
	if porteur and is_instance_valid(porteur.escadrille):
		return porteur.escadrille.en_vol()
	return []

## Touche T, depuis le vaisseau ou n'importe quelle machine.
func basculer_drones() -> void:
	if en_transit or porteur == null:
		return
	if not is_instance_valid(porteur.escadrille):
		message.emit("Ton vaisseau n'a pas de baie à drones", Jeu.TEXTE_DOUX)
		Sons.jouer("refus", 0.6)
		return
	porteur.escadrille.basculer()

## Hostile placé près du viseur, ou null.
func hostile_vise(portee := 900.0) -> Hostile:
	var oeil := camera.oeil_visee()
	var dir := camera.direction_visee()
	var ecart := 0.978
	var mieux: Hostile = null
	for h in hostiles:
		var d := TirsSol.centre_de(h) - oeil
		if d.length() < portee and d.normalized().dot(dir) > ecart:
			ecart = d.normalized().dot(dir)
			mieux = h
	return mieux

## Gisement sous le viseur : {g}, ou dictionnaire vide.
func gisement_vise() -> Dictionary:
	var oeil := camera.oeil_visee()
	var dir := camera.direction_visee()
	for i in range(2, 90):
		var q := oeil + dir * i * 12.0
		if q.y > relief.hauteur(q.x, q.z) + 14.0:
			continue
		for g in relief.gisements:
			if g.vu and not g.filon and g.foreuse == null and g.stock > 0.0 and Machine._plat(g.pos - q).length() < 46.0:
				return {"g": g}
		if q.y < relief.hauteur(q.x, q.z):
			break
	return {}

func commander_drones() -> void:
	if is_instance_valid(porteur.escadrille):
		porteur.escadrille.ordonner(hostile_vise(), gisement_vise())

# ------------------------------------------------------------------ chocs
## Bâtiments et ennemis s'ajoutent aux machines (voir convoi.gd).
func obstacles(m: Machine) -> Array[Dictionary]:
	var l := super(m)
	for a in visiteurs:
		if not a.volant and a.vivant and a.visible and Machine._plat(a.position - m.position).length() < 80.0 and absf(a.position.y - m.position.y) < 50.0:
			l.append({"n": a, "pos": a.position, "rayon": minf(a.demi_large, 16.0), "masse": a.fiche.masse, "vit": a.vitesse_reelle()})
	for b in batiments + batiments_voisins:
		if b.en_service() and Machine._plat(b.position - m.position).length() < b.rayon + 30.0 and m.position.y < b.position.y + b.hauteur():
			l.append({"n": b, "pos": b.position, "rayon": b.rayon * 0.85, "masse": INF, "vit": Vector3.ZERO})
	for h in hostiles:
		if absf(h.position.y - m.position.y) < h.rayon + 9.0 and Machine._plat(h.position - m.position).length() < 60.0:
			l.append({"n": h, "pos": h.position, "rayon": h.rayon * 0.8, "masse": INF if h.fixe() else h.fiche.masse, "vit": h.vit})
	return l

func percuter(o: Dictionary, part: float, ou: Vector3, elan: Vector3) -> void:
	if TirsSol.est_a_un_autre(o.n): # son propriétaire voit le choc aussi, et compte ses propres dégâts
		return
	if o.n is Batiment:
		if part * Chocs.reglages().batiment > 0.01:
			o.n.blesser(part * Chocs.reglages().batiment * o.n.fiche.coque)
	elif o.n is Hostile:
		if not o.n.fixe():
			o.n.vit += elan * 0.7
		o.n.encaisser(part * Chocs.reglages().percuter * o.n.fiche.coque, ARME_CHOC, ou)
	else:
		super(o, part, ou, elan)

# ------------------------------------------------------------------ dépôts et refuges des méchas
const ROLES_DEPOT := [DonneesBatiment.Role.PLATEFORME, DonneesBatiment.Role.ABRI, DonneesBatiment.Role.ENTREPOT, DonneesBatiment.Role.GARAGE]

## Aventure : ce dépôt appartient-il à la base (et pas au vaisseau) ?
func _depot_de_base(p: Vector3) -> bool:
	if colonie == null:
		return false
	var d := depot_proche(p)
	return d != Vector3.INF and batiments.any(func(b: Batiment) -> bool: return b.fiche.role in ROLES_DEPOT and b.en_service() and b.position == d)

func _depots() -> Array[Vector3]:
	var l: Array[Vector3] = []
	for b in batiments:
		if b.en_service() and b.fiche.role in ROLES_DEPOT:
			l.append(b.position)
	for m in machines:
		if m.fiche.depot_mobile and m.vivant:
			l.append(m.position)
	if porteur and not en_transit and porteur.hauteur_sol < region().altitude_largage + 25.0:
		l.append(Vector3(porteur.position.x, relief.hauteur(porteur.position.x, porteur.position.z), porteur.position.z))
	return l

func depot_proche(p: Vector3) -> Vector3:
	var mieux := Vector3.INF
	for d in _depots():
		if mieux == Vector3.INF or d.distance_to(p) < mieux.distance_to(p):
			mieux = d
	return mieux

## Le mécha vide sa soute s'il est assez près d'un dépôt. Renvoie vrai pendant le déchargement.
func deposer(m: Mecha, delta: float) -> bool:
	var d := depot_proche(m.position)
	if d == Vector3.INF or m.soute <= 0.0 or Machine._plat(d - m.position).length() > 85.0:
		return false
	var au_vaisseau := porteur != null and not en_transit and Machine._plat(d - porteur.position).length() < 1.0
	if Jeu.aventure:
		var plein := colonie.charge() >= colonie.places() if _depot_de_base(m.position) else Profil.charge() >= Profil.places()
		if plein:
			return true # il attend que la soute se libère
	if au_vaisseau and not eboulis.appeler(m.position):
		return true # la benne descend, ou remonte pleine
	if m.jet > 0.0:
		return true
	# un bloc sort de la hotte et part en cloche vers la benne, ou vers la trémie du bâtiment
	var q := minf(minf(BLOC_DEPOSE, m.soute), eboulis.limite() - eboulis.contenu if au_vaisseau else BLOC_DEPOSE)
	var cristal := clampf(m.soute_filon / maxf(m.soute, 0.01), 0.0, 1.0)
	m.jet = q / DEBIT_DEPOSE
	m.visee = atan2(-(d.x - m.position.x), -(d.z - m.position.z)) if not m.conduit else m.visee
	eboulis.jeter(m.hotte(), eboulis.fond() if au_vaisseau else d + Vector3.UP * 26.0, q, randf() < cristal)
	if au_vaisseau:
		m.soute -= q
		m.soute_filon = maxf(m.soute_filon - q * cristal, 0.0)
		eboulis.remplir(q, q * cristal)
	elif Jeu.aventure:
		_livrer(m, q, m.position + Vector3.UP * 55.0)
	else:
		m.soute -= q
		extraire(q, m.position + Vector3.UP * 55.0)
	return true

const BLOC_DEPOSE := 6.0   ## taille d'un bloc jeté hors de la hotte
const DEBIT_DEPOSE := 38.0 ## unités par seconde

## La benne arrive à bord du vaisseau.
func encaisser_benne(q: float, cristal: float, ou: Vector3) -> void:
	if Jeu.aventure:
		_encaisser(q, cristal, false, ou)
		Sons.jouer("recolte", 0.6)
	else:
		extraire(q, ou)

func deposer_si_mecha(m: Machine, delta: float) -> void:
	if m is Mecha:
		deposer(m, delta)

## Près du vaisseau ou d'un abri, le pilote refait le plein d'oxygène.
func _plat_loin(a: Vector3, b: Vector3) -> float:
	return Machine._plat(a - b).length()

func dans_refuge(p: Vector3) -> bool:
	if porteur and Machine._plat(porteur.position - p).length() < 190.0:
		return true
	if poste_habite(p):
		return true
	if visiteurs.any(func(m: Machine) -> bool: return m is Porteur and m.visible and Machine._plat(m.position - p).length() < 190.0):
		return true
	for b in batiments + batiments_voisins:
		if b.alimente and b.fiche.role == DonneesBatiment.Role.ABRI and b.position.distance_to(p) < b.fiche.rayon_effet:
			return true
	return false

func refuge_proche(p: Vector3) -> Vector3:
	var mieux := Vector3.INF
	if porteur:
		mieux = Vector3(porteur.position.x, 0, porteur.position.z)
	for b in batiments + batiments_voisins:
		if b.alimente and b.fiche.role == DonneesBatiment.Role.ABRI and (mieux == Vector3.INF or Machine._plat(b.position - p).length() < Machine._plat(mieux - p).length()):
			mieux = b.position + Vector3(0, 0, b.rayon + 24.0)
	return mieux

## Un autre mécha travaille-t-il déjà sur ce minerai ?
func convoite(g: Dictionary, sauf: Mecha) -> bool:
	for m in machines:
		if m is Mecha and m != sauf and m.minerai == g:
			return true
	return false

func batiment_pret(b: Batiment) -> void:
	_calculer_reseau()
	Sons.jouer("achat", 0.7)
	if b.fiche.role == DonneesBatiment.Role.RELAIS:
		var n := sonder(b.position, b.fiche.rayon_effet)
		for c in relief.crevasses:
			if c.pos.distance_to(b.position) < b.fiche.rayon_effet:
				relief.reveler(c)
		effets.onde(b.position + Vector3.UP * 30.0, b.fiche.rayon_effet, Jeu.JOUEUR)
		if n > 0:
			message.emit("Relais : %d gisement(s) détecté(s)" % n, Jeu.ACCENT)
	if not b.alimente and b.fiche.energie < 0:
		message.emit(("%s : il manque du courant, ajoute un générateur" if b.relie else "%s : hors réseau, rapproche-le d'un générateur ou d'un relais") % b.fiche.nom, Jeu.ENNEMI)

func perdre_batiment(b: Batiment) -> void:
	batiments.erase(b)
	if colonie:
		colonie.batiments.erase(b.dossier)
	if not b.gisement.is_empty():
		b.gisement.foreuse = null
		b.gisement.noeud.visible = true
	relief._boucher(b._sol, ceili(b.rayon / Relief.CASE), false)
	message.emit("Bâtiment détruit : %s" % b.fiche.nom, Jeu.ENNEMI)
	b.queue_free()
	_calculer_reseau()

# ------------------------------------------------------------------ réseau électrique
## Relie les bâtiments à portée les uns des autres, puis partage le courant de chaque groupe.
func _calculer_reseau() -> void:
	liens.clear()
	production_reseau = 0
	conso_reseau = 0
	var libres := batiments.filter(func(b: Batiment) -> bool: return b.en_service())
	for b in libres:
		b.alimente = false
		b.relie = false
	while not libres.is_empty():
		var groupe: Array[Batiment] = [libres.pop_back()]
		var i := 0
		while i < groupe.size():
			var a := groupe[i]
			i += 1
			for b in libres.duplicate():
				if a.position.distance_to(b.position) < maxf(a.fiche.rayon_reseau, b.fiche.rayon_reseau):
					groupe.append(b)
					libres.erase(b)
					liens.append([a, b])
		var dispo := 0
		for b in groupe:
			dispo += maxi(b.fiche.energie, 0)
		production_reseau += dispo
		groupe.sort_custom(func(a: Batiment, b: Batiment) -> bool: return batiments.find(a) < batiments.find(b))
		for b in groupe:
			b.relie = groupe.size() > 1
			if b.fiche.energie >= 0:
				b.alimente = true
			else:
				conso_reseau -= b.fiche.energie
				if dispo + b.fiche.energie >= 0: # les premiers posés sont servis d'abord
					dispo += b.fiche.energie
					b.alimente = true

func compter(role: DonneesBatiment.Role) -> int:
	return batiments.filter(func(b: Batiment) -> bool: return b.fiche.role == role and b.alimente and (role != DonneesBatiment.Role.FOREUSE or b.gisement.stock > 0.0)).size()

## Ferraille par minute de toutes les foreuses en marche.
func revenu() -> float:
	var r := 0.0
	for b in batiments:
		if b.fiche.role == DonneesBatiment.Role.FOREUSE and b.alimente and b.gisement.stock > 0.0:
			r += b.fiche.production
	return r

func extraire(q: float, ou: Vector3) -> void:
	_reste += q
	total_extrait += q
	var n := int(_reste)
	if n > 0:
		_reste -= n
		ferraille += n
		interface.texte_flottant("+%d" % n, ou, Jeu.ACCENT)

## Aventure : le minerai va dans la soute du vaisseau. Quatre unités extraites donnent une unité vendable.
func _livrer(m: Mecha, q: float, ou: Vector3) -> void:
	var cristal := q * clampf(m.soute_filon / maxf(m.soute, 0.01), 0.0, 1.0)
	m.soute -= q
	m.soute_filon = maxf(m.soute_filon - cristal, 0.0)
	_encaisser(q, cristal, _depot_de_base(m.position), ou)

func _encaisser(q: float, cristal: float, base: bool, ou: Vector3) -> void:
	total_extrait += q
	for k in [["9_cristal", cristal], [planete.ressource, q - cristal]]:
		_lots[k[0]] = float(_lots.get(k[0], 0.0)) + k[1] * 0.25
		var n := int(_lots[k[0]])
		if n > 0:
			_lots[k[0]] -= n
			var pris := colonie.ranger(k[0], n) if base else Profil.ranger(k[0], n)
			if pris > 0:
				interface.texte_flottant("+%d %s" % [pris, Profil.ressource(k[0]).nom], ou, Profil.ressource(k[0]).couleur)
			if pris < n and not _soute_dite:
				_soute_dite = true
				message.emit("Stock de la base plein : ajoute un entrepôt" if base else Touches.texte("Soute pleine : remonte vendre ta récolte ({atterrir})"), Jeu.ACCENT)

## Appelé par l'orbite pendant qu'on n'est pas au sol : sans plateforme, rien ne remonte.
func produire_a_distance(delta: float) -> int:
	if compter(DonneesBatiment.Role.PLATEFORME) == 0:
		return 0
	for b in batiments:
		if b.fiche.role == DonneesBatiment.Role.FOREUSE and b.alimente and b.gisement.stock > 0.0:
			var q := minf(b.fiche.production / 60.0 * delta, b.gisement.stock)
			b.gisement.stock -= q
			_reste += q
	var n := int(_reste)
	_reste -= n
	return n

# ------------------------------------------------------------------ boucle
## Compte à rebours quand la machine pilotée sort de la zone.
var limite := Limite.new()

func _surveiller_limite(delta: float) -> void:
	var m := commandes.conduite
	if en_transit or fini or m == null or not is_instance_valid(m) or not m.vivant:
		limite.arreter()
		return
	if not limite.suivre(m.position, Vector3(relief.zone.x, INF, relief.zone.y), delta):
		return
	limite.arreter()
	if m != porteur:
		m.coque = 0.0
		m._mourir()
		return
	# le vaisseau ne se perd pas au sol : le pilote automatique reprend la main
	message.emit("Hors de la zone : le pilote automatique te ramène", Jeu.ENNEMI)
	if is_instance_valid(Jeu.orbite):
		remonter(true)
	else: # mission lancée du menu : pas d'orbite où aller
		commandes.rendre_commandes()
		commandes.selectionner([porteur])
		porteur.aller(PackedVector3Array([relief.depart]))

## Ordres de la roue.
var consignes := ConsignesSol.new(self)

func _process(delta: float) -> void:
	super(delta)
	_compter_les_domes()
	if not relief.crateres.is_empty():
		_asseoir_les_tourelles()
	_surveiller_limite(delta)
	_tenir_radar(delta)
	consignes.avancer(delta)
	for m in machines:
		if m.atelier > 0.0: # l'atelier des machines soigne aussi les bâtiments
			for b in batiments:
				if b.position.distance_to(m.position) < m.fiche.rayon_capacite:
					b.coque = minf(b.coque + b.fiche.coque * 0.04 * delta, b.fiche.coque)
	if Jeu.aventure:
		_bandits_au_sol(delta)
		_respirer(delta)
	if tirs and Reseau.sol.suis_maitre():
		_calmer_la_faune(delta)
	if colonie and not en_transit:
		for n in Profil.avancer_colonies(delta):
			message.emit(n[0], n[1])
	_reseau -= delta
	if _reseau <= 0.0:
		_reseau = 0.5
		_calculer_reseau()
		if Jeu.aventure:
			_synchroniser()
			return
		if ferraille < 40 and revenu() == 0.0: # petit subside, pour ne jamais rester bloqué
			_reste += 0.2
			if _reste >= 1.0:
				_reste -= 1.0
				ferraille += 1
		if not objectif_atteint and compter(DonneesBatiment.Role.FOREUSE) >= region().objectif_foreuses and compter(DonneesBatiment.Role.PLATEFORME) > 0:
			objectif_atteint = true
			ferraille += region().prime_objectif
			message.emit("Base opérationnelle. Prime de la Compagnie : %d ferraille" % region().prime_objectif, Jeu.VERT)
			parler(porteur, "base_prete")
			Sons.jouer("victoire")

## L'air de la planète ronge les filtres. Près du vaisseau ou d'un abri, on refait le plein.
const USURE_AIR := 0.22

func _respirer(delta: float) -> void:
	if porteur and porteur.chargeurs and porteur.hauteur_sol < 60.0 and porteur.vel.length() < 20.0: # posé près d'une de nos bases : elle refait ses munitions
		if batiments.any(func(b: Batiment) -> bool: return b.alimente and _plat_loin(b.position, porteur.position) < 260.0):
			porteur.chargeurs.recharger(0.03, delta)
	for m in machines:
		if m.volant or not m.vivant:
			continue
		if dans_refuge(m.position):
			if m.chargeurs:
				m.chargeurs.recharger(0.05, delta)
			if m is Speeder:
				m.energie = minf(m.energie + m.fiche.energie * 0.08 * delta, m.fiche.energie)
		else:
			m.energie = maxf(m.energie - planete.toxicite * USURE_AIR * delta, 0.0)

func sonder(p: Vector3, rayon: float) -> int:
	var n := 0
	for g in relief.gisements:
		if not g.vu and g.pos.distance_to(p) < rayon:
			g.vu = true
			g.noeud.visible = true
			effets.onde(g.pos + Vector3.UP * 6.0, 70.0, Jeu.ACCENT)
			n += 1
	return n

func _ouvrir_cache(m: Machine) -> void:
	ferraille += 45
	interface.texte_flottant("+45", m.position + Vector3.UP * 30.0, Jeu.ACCENT)
	parler(m, "cache_surface")

func _seisme_ailleurs() -> void:
	for b in batiments:
		if randf() < 0.07 + 0.2 * (1.0 - relief.exposition(b.position)):
			var p := b.position + Vector3(randf_range(-60, 60), 0, randf_range(-60, 60))
			p.y = relief.hauteur(p.x, p.z)
			_chutes.append({"pos": p, "t": -randf_range(2.2, 4.0), "rayon": randf_range(22, 32), "n": null})

## Les pierres qui tombent du ciel s'écrasent sur un dôme levé, et l'usent un peu.
const USURE_PIERRE := 45.0

func _arretee_en_vol(c: Dictionary) -> bool:
	if c.t < -0.75:
		return false
	var haut: float = 620.0 * maxf(-c.t, 0.0) + 6.0
	for d in _domes:
		if not is_instance_valid(d) or not d.dome_leve():
			continue
		var r: float = d.fiche.rayon_effet
		var plat := _plat_loin(d.position, c.pos)
		if plat >= r or c.pos.y + haut > d.position.y + sqrt(r * r - plat * plat):
			continue
		var ou := Vector3(c.pos.x, d.position.y + sqrt(r * r - plat * plat), c.pos.z)
		d._dome.frapper(ou)
		d.absorber(USURE_PIERRE, ou)
		for k in 18:
			effets.cube(ou, Effets._hasard() * randf_range(20, 80) + Vector3.UP * 25.0, [trajet.roche_2, trajet.sol_3, trajet.roche_3][randi() % 3], randf_range(0.6, 1.5), randf_range(2.0, 5.0))
		effets.onde(ou, 46.0, Color("b4f7f5"))
		Sons.jouer_ici("impact", ou, 0.7)
		return true
	return false

func _impact_ailleurs(c: Dictionary) -> void:
	for b in batiments.duplicate():
		if b.en_service() and Machine._plat(b.position - c.pos).length() < c.rayon + b.rayon * 0.6:
			b.blesser(trajet.degats_rocher * 1.6)

func _sur_perte(m: Machine) -> void:
	message.emit("Signal perdu : %s (%s)" % [m.fiche.ia, m.fiche.nom], Jeu.ENNEMI)
	if commandes.conduite == m:
		commandes.rendre_commandes()
	if Jeu.aventure and m != porteur:
		var id := Profil.id_mecha(m.get_meta("fiche"))
		Profil.mechas[id] = maxi(int(Profil.mechas.get(id, 0)) - 1, 0)
	machines.erase(m)
	interface.refaire_fiches()
