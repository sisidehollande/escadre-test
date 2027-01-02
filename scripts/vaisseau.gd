## Un vaisseau, joueur ou ennemi. Ses statistiques viennent de sa fiche (donnees/vaisseaux/).
class_name Vaisseau
extends Node3D

signal detruit(v: Vaisseau)

enum Ordre { AUCUN, ALLER, ATTAQUER }
enum Role { AUCUN, GARDE, ASSAUT }

const JOUEUR := 0
const ENNEMI := 1
## Altitude maximale, au-dessus et au-dessous du plan de jeu.
const COULEUR_MOTEUR := [Color("46c8ee"), Color("f2564b")]

var partie: Partie
var fiche: DonneesVaisseau
var camp := JOUEUR
var vivant := true
var groupe := 0

# état
var coque := 1.0
var coque_max := 1.0
var bouclier := 0.0
var bouclier_max := 0.0
var bonus_degats := 1.0
var bonus_moteur := 1.0
var recharge := 0.0           ## temps avant de pouvoir réutiliser la capacité
var boost := 0.0              ## temps de postcombustion restant
var lance_charge := 0.0       ## temps avant le tir de la lance (0 = rien en cours)
var lance_dir := Vector3.FORWARD
var repere := true            ## vu par les capteurs du joueur
var dans_nebuleuse := false

# mouvement
var vel := Vector3.ZERO
var altitude := 0.0           ## altitude demandée
var hauteur := 0.0            ## altitude actuelle
var _vit_y := 0.0
var _tangage := 0.0
var cap := 0.0                ## angle du nez ; 0 = vers le haut de la carte
var demi_long := 20.0
var demi_large := 8.0
var demi_haut := 5.0
var portee_choc2 := 900.0
var portee_combat := 250.0

# conduite directe par le joueur (touche V)
var conduit := false
var croisiere := 1.0        ## multiplie la vitesse quand on file droit, loin de tout (voir aventure.gd)
var manette := Vector2.ZERO
var visee := 0.0
var visee_haut := 0.0

# tir à la main (mode Aventure)
var tir_manuel := false
var gachette := false
var armes_en_main := ""      ## armes tenues à la main : un nom, ou vide pour toutes
var point_tir := Vector3.ZERO
var cible_tir: Vaisseau     ## ennemi sous le viseur, ou null : chaque canon anticipe sa course
var ecart_tir := Vector3.ZERO ## de combien le viseur est à côté du repère d'avance
var montee := 0.0           ## propulseurs verticaux, de -1 à 1

# physique du vol (réglages : donnees/physique.tres)
enum Urgence { AUCUNE, RETROFUSEES, RETOURNEMENT }
var urgence := Urgence.AUCUNE ## arrêt d'urgence en cours
var retro := 1.0              ## gaz des rétrofusées, de 0 à 1
var charge := 1.0             ## 1 = soute vide ; plus elle est pleine, plus le vaisseau est lourd à pousser
var effort := 0.0             ## ce que le moteur donne vraiment, de 0 à 1 : c'est lui qui brûle le carburant
var g_subis := 0.0            ## accélération ressentie à bord, en g
var voile_g := 0.0            ## vue voilée par les g, de 0 à 1
var _translation := Vector3.ZERO ## vitesse donnée par les propulseurs de translation
var _gaz_tenus := false       ## les gaz étaient déjà ouverts quand l'arrêt d'urgence a commencé
var _long_trajet := false     ## ordre d'aller loin : à mi-chemin, il se retourne pour freiner avec son moteur
var _retourne := false
var choc_dans := INF          ## secondes avant de heurter un astéroïde, si rien ne change. INF = la route est libre
var _guet := 0.0
## Ennemi qui menace sans tirer.
var pacifique := false
## Effets laissés par certaines armes.
var ionise := 0.0
var feu := 0.0
var _feu_dps := 0.0

## Mode furtif : plus près que cette distance, un ennemi voit quand même le vaisseau.
const DISTANCE_REPERAGE := 120.0
## Le premier tir en sortant du camouflage fait plus mal, pendant ce nombre de secondes.
const DUREE_SURPRISE := 1.6
const BONUS_SURPRISE := 1.6
var furtif := false
var camouflage := 1.0         ## réserve, de 0 à 1
var surprise := 0.0
var _voile := 0.0             ## fondu à l'écran, de 0 à 1

## Jeu à plusieurs : ce vaisseau est simulé chez un autre joueur, on n'en montre que le double (voir reseau.gd).
var jumeau: Jumeau
var dernier_tireur := 0       ## numéro du joueur qui nous a touchés en dernier
var temps_tireur := -99.0

var escadrille: Escadrille
var chargeurs: Chargeurs       ## munitions ; null = sans limite (ennemis, modes de stratégie)
var reserve: Leurres.Reserve   ## leurres thermiques et paillettes
## Missiles tenus à la main : nom de l'arme -> {cible, part}. part = 1 : verrouillé, on peut tirer.
var verrous := {}
var radar: Radar              ## l'écran du pilote, null pour les autres
var veilles := {}             ## autres joueurs dont le radar nous balaie : numéro -> [instant, il nous tient]
var radar_sur_nous := 0.0      ## secondes restantes : un radar ennemi nous tient
var faction := ""             ## « 1_givre », « 2_moisson », ou vide : un vaisseau de patrouille
var epargne := false          ## il ne se bat pas contre le joueur, et nos tourelles ne le prennent pas pour cible
var _signaler_coupure := 0    ## vient d'être touché par une charge ionique (1) ou magnétique (2)
var rayon_sur_nous := 0.0     ## secondes restantes : un gros laser se charge en nous visant
var _dit_verrou := 0.0
var _repos_choc := 0.0
var _vu_la := Vector3.ZERO    ## dernière position connue de sa cible

# ordres
var ordre := Ordre.AUCUN
var destination := Vector3.ZERO
var cap_final := INF
var cible: Vaisseau
var poste := Vector3.ZERO      ## endroit où revenir après une riposte
var role := Role.AUCUN
var allure_max := INF         ## vitesse commune quand plusieurs vaisseaux partent ensemble
var _riposte := false

var armature: Armature        ## ses organes : moteurs, radar, réservoirs... (voir armature.gd)
var repare := false           ## l'équipage répare (touche H)
var _alerte_panne := 0.0
var _mat_tourelles: ShaderMaterial
var _boucliers := 0.0         ## bouclier max quand tout marche

var tourelles: Array[Tourelle] = []
var modele: LecteurVox.Modele
var _corps: MeshInstance3D
var _matiere: ShaderMaterial
var _mat_flammes: ShaderMaterial
var _flammes: Array[Node3D] = []
var _bulle: MeshInstance3D
var _mat_bulle: ShaderMaterial

var _rotation_v := 0.0
var _roulis := 0.0
var _depuis_degat := 99.0
var _eclat := 0.0
var _flash_bouclier := 0.0
var _arrivee := 1.0
var _reflexion := 0.0
var _degage := 0.0
var _point_degage := Vector3.ZERO
var _sens := 1.0
var _phase := 0.0
var _poussee := 0.0

func installer(p: Partie, f: DonneesVaisseau, c: int, pos: Vector3, angle: float) -> void:
	partie = p
	fiche = f
	camp = c
	position = pos
	poste = pos
	altitude = pos.y
	hauteur = pos.y
	cap = angle
	rotation.y = angle
	coque_max = f.coque
	coque = coque_max
	bouclier_max = f.bouclier
	bouclier = bouclier_max
	_boucliers = bouclier_max
	_sens = 1.0 if randf() < 0.5 else -1.0
	_phase = randf() * TAU
	_reflexion = randf() * 0.5

	modele = LecteurVox.charger(f.modele)
	demi_large = modele.taille.x * 0.5
	demi_haut = modele.taille.y * 0.5
	demi_long = modele.taille.z * 0.5
	portee_choc2 = pow(maxf(demi_long, demi_large) + 12.0, 2)

	_matiere = ShaderMaterial.new()
	_matiere.shader = preload("res://shaders/voxel.gdshader")
	_matiere.set_shader_parameter("demi_longueur", demi_long + 2.0)
	_matiere.set_shader_parameter("couleur_reacteur", COULEUR_MOTEUR[c])
	_corps = MeshInstance3D.new()
	_corps.mesh = modele.maillage
	_corps.material_override = _matiere
	add_child(_corps)

	armature = Armature.monter(f, modele, coque_max)
	armature.change.connect(_sur_organe)
	_mat_tourelles = _matiere.duplicate() # les plaies de la coque n'ont pas de sens sur une tourelle
	var somme := 0.0
	for i in mini(f.armes.size(), modele.tourelles.size()):
		if f.armes[i] == null:
			continue
		var t := Tourelle.new()
		t.position = modele.tourelles[i]
		_corps.add_child(t)
		t.installer(f.armes[i], self, _mat_tourelles)
		tourelles.append(t)
		for o in armature.de("a_canon"):
			if o.tourelle == i:
				t.organe = o
		somme += f.armes[i].portee
	if tourelles.size() > 0:
		portee_combat = somme / tourelles.size()

	reserve = Leurres.Reserve.new(f.leurres, f.paillettes)

	_mat_flammes = ShaderMaterial.new()
	_mat_flammes.shader = preload("res://shaders/flamme.gdshader")
	_mat_flammes.set_shader_parameter("couleur", COULEUR_MOTEUR[c])
	for r in modele.reacteurs:
		var flamme := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = r.rayon * 0.95
		cone.bottom_radius = 0.0
		cone.height = 1.0
		cone.radial_segments = 8
		cone.rings = 6
		cone.cap_top = false
		flamme.mesh = cone
		flamme.material_override = _mat_flammes
		flamme.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flamme.rotation.x = -PI / 2.0
		var support := Node3D.new()
		flamme.position.z = 0.5
		support.position = r.pos
		support.set_meta("l", r.rayon * 7.0)
		support.add_child(flamme)
		_corps.add_child(support)
		_flammes.append(support)

	if bouclier_max > 0.0:
		_bulle = MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 1.0
		s.height = 2.0
		s.radial_segments = 24
		s.rings = 12
		_bulle.mesh = s
		_bulle.scale = Vector3(demi_large * 1.35 + 4.0, demi_haut * 1.3 + 4.0, demi_long * 1.2 + 4.0)
		_mat_bulle = ShaderMaterial.new()
		_mat_bulle.shader = preload("res://shaders/bouclier.gdshader")
		_mat_bulle.set_shader_parameter("couleur", COULEUR_MOTEUR[c])
		_bulle.material_override = _mat_bulle
		_bulle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_bulle.visible = false
		add_child(_bulle)

## Un réglage du shader, pour la coque et ses tourelles.
func _teindre(nom: String, valeur: Variant) -> void:
	_matiere.set_shader_parameter(nom, valeur)
	_mat_tourelles.set_shader_parameter(nom, valeur)

## Fait apparaître le vaisseau par un saut en hyperespace.
func arriver_en_saut() -> void:
	_arrivee = 0.0
	_teindre("arrivee", 0.0)
	var av := avant()
	partie.effets.rayon(position - av * demi_long * 9.0, position + av * demi_long * 2.0, COULEUR_MOTEUR[camp], demi_large * 0.5, 0.5)
	partie.effets.eclair(position, COULEUR_MOTEUR[camp], 5.0, demi_long * 6.0, 0.5)
	Sons.jouer_ici("saut", position, 0.9)

func vue() -> Vector3:
	var geant := clampf((demi_long - 70.0) / 90.0, 0.0, 1.0) # un géant se regarde de plus loin
	return Vector3(demi_long * (2.5 + 0.35 * geant) + 58.0, demi_long * (0.55 + 0.15 * geant) + 16.0, 0.0)

func avant() -> Vector3:
	return Vector3(-sin(cap), 0, -cos(cap))

## Vitesse dans les trois dimensions.
func vitesse() -> Vector3:
	return Vector3(vel.x, _vit_y, vel.z)

## Arrêt complet, sans physique : départ d'une manche, retour au quai.
func figer() -> void:
	vel = Vector3.ZERO
	_vit_y = 0.0
	_translation = Vector3.ZERO
	urgence = Urgence.AUCUNE

## Accélération du moteur principal : sa poussée, divisée par la masse de tout ce qu'il traîne.
func accelere() -> float:
	return fiche.acceleration * bonus_moteur * armature.poussee() * charge * (3.0 if boost > 0.0 else 1.0)

## Accélération des propulseurs d'appoint. « part » : appoint_cote ou appoint_frein.
func appoint(part: float) -> float:
	var a := fiche.acceleration * charge * lerpf(0.35, 1.0, armature.rendement("6_commandes"))
	return maxf(a * part, minf(Physique.reglages().appoint_min, a))

## Des rétrofusées trop faibles pour cette masse ne valent pas un retournement.
static func frein_utile(frein: float, moteur: float) -> bool:
	return frein > moteur * 1.5

func a_des_retrofusees() -> bool:
	return frein_utile(fiche.frein, fiche.acceleration) and not armature.genre_mort(DonneesModule.Genre.FREIN)

func vitesse_max() -> float:
	return fiche.vitesse * bonus_moteur * armature.poussee() * (2.3 if boost > 0.0 else 1.0) * (0.45 if ionise > 0.0 else 1.0)

## Tirer d'en haut touche le dessus de la coque, moins blindé : +20 % de dégâts.
func bonus_hauteur(v: Node3D) -> float:
	return 1.2 if position.y - v.position.y > 60.0 else 1.0

func bonus_portee() -> float:
	return (partie.bonus_portee if camp == JOUEUR else 1.0) * (0.6 if dans_nebuleuse else 1.0)

# ------------------------------------------------------------------ ordres
func aller(point: Vector3, orientation := INF) -> void:
	ordre = Ordre.ALLER
	destination = Vector3(point.x, 0, point.z)
	poste = Vector3(point.x, poste.y, point.z)
	cap_final = orientation
	allure_max = INF
	cible = null
	_riposte = false
	var d := Vector2(point.x - position.x, point.z - position.z).length()
	if not _retourne:
		_long_trajet = d > 2.2 * _distance_retournement(vitesse_max() * croisiere) + 200.0

func attaquer(v: Vaisseau, riposte := false) -> void:
	if v == null or not v.vivant:
		return
	ordre = Ordre.ATTAQUER
	cible = v
	_vu_la = v.position
	_riposte = riposte
	_degage = 0.0
	if not riposte:
		altitude = clampf(v.hauteur, -plafond(), plafond()) # on se met à sa hauteur ; R et A permettent ensuite de changer
		poste = position

## Un choc contre un rocher, un habitat ou un autre vaisseau. « n » : direction qui l'éloigne de l'obstacle.
func percuter(force: float, n: Vector3, ou: Vector3, poids := 1.0) -> void:
	if jumeau: # son propre ordinateur calcule le choc
		return
	if _repos_choc > 0.0 or force < 30.0 or not vivant:
		return
	_repos_choc = Chocs.reglages().repos
	_translation = Vector3.ZERO
	var d := minf(Chocs.part(force, true) * poids, 1.0)
	partie.camera.secouer(clampf(force * 0.035 * poids, 1.0, 13.0), position)
	Sons.jouer_ici("collision" if d >= 0.01 else "impact", position, clampf(0.4 + d * 1.5, 0.0, 1.0))
	Chocs.gerbe(partie.effets, ou, d, vel + n * 30.0, modele.couleurs)
	if d >= 0.01:
		var avant_choc := coque
		_encaisser_choc(d, ou, n)
		if conduit:
			partie.interface.annoncer_choc(maxf((avant_choc - coque) / coque_max, 0.01) if coque < avant_choc or bouclier <= 0.0 else -d)

## Le bouclier amortit d'abord. Ce qui passe casse les organes près de l'impact et use un peu la coque.
func _encaisser_choc(d: float, ou: Vector3, n: Vector3) -> void:
	if _arrivee < 0.6:
		return
	var reg := Armature.reglages()
	_depuis_degat = 0.0
	couper_furtif()
	_eclat = minf(1.0, _eclat + 0.1 + d)
	if bouclier > 0.0:
		var pris := minf(bouclier / coque_max, d)
		bouclier -= pris * coque_max
		_flash_bouclier = maxf(_flash_bouclier, 0.85)
		d -= pris
		if d < 0.005:
			return
	armature.choquer(_corps.to_local(ou - n * 2.0), d)
	var mien := camp == JOUEUR
	var perte := d * coque_max * (reg.choc_coque if mien else reg.choc_coque_ennemi)
	if mien and coque > coque_max * reg.choc_mortel_sous: # le vaisseau reste en un seul morceau : à toi de le réparer
		perte = minf(perte, maxf(coque - coque_max * reg.choc_laisse, 0.0))
	coque -= perte
	if coque <= 0.0:
		_mourir()

## Altitude la plus haute (et la plus basse) du secteur.
func plafond() -> float:
	return partie.secteur.hauteur

## Un point de la coque, dans le monde, avec l'inclinaison du vaisseau.
func sur_coque(p: Vector3) -> Vector3:
	return _corps.to_global(p)

## Monte (+) ou descend (-).
func changer_altitude(de: float) -> void:
	altitude = clampf(snappedf(altitude, 100.0) + de, -plafond(), plafond())

func arreter() -> void:
	ordre = Ordre.AUCUN
	cible = null
	poste = position
	cap_final = INF
	_riposte = false

# ------------------------------------------------------------------ capacité spéciale
func capacite_prete() -> bool:
	return vivant and fiche.capacite != DonneesVaisseau.Capacite.AUCUNE and recharge <= 0.0 and lance_charge <= 0.0

func utiliser_capacite(point: Vector3) -> bool:
	if not capacite_prete():
		return false
	match fiche.capacite:
		DonneesVaisseau.Capacite.POSTCOMBUSTION:
			boost = 4.0
			Sons.jouer_ici("saut", position, 0.6)
		DonneesVaisseau.Capacite.BOUCLIER:
			for v: Vaisseau in partie.flottes[camp]:
				if v.position.distance_to(position) < 280.0 and v.bouclier_max > 0.0:
					v.bouclier = minf(v.bouclier_max, v.bouclier + v.bouclier_max * 0.6)
					v._flash_bouclier = 1.4
			partie.effets.onde(position, 280.0, COULEUR_MOTEUR[camp])
			Sons.jouer_ici("bouclier", position)
		DonneesVaisseau.Capacite.SALVE:
			var arme: DonneesArme = null
			for t in tourelles:
				if t.arme.type == DonneesArme.Type.MISSILE:
					arme = t.arme
			var cibles := partie.a_portee(point, 1 - camp, 450.0)
			if arme == null or cibles.is_empty():
				return false
			for i in 10:
				var cote := avant().rotated(Vector3.UP, (PI / 2.0 if i % 2 else -PI / 2.0) + randf_range(-0.5, 0.5))
				partie.projectiles.tirer(arme, position + cote * demi_large + avant() * (i - 5) * 3.0, cote, camp, bonus_degats, cibles[i % cibles.size()], vel, 1.0, self)
			Sons.jouer_ici("missile", position, 1.0)
		DonneesVaisseau.Capacite.LANCE:
			var d := point - position # en 3D : la lance peut viser plus haut ou plus bas
			lance_dir = d.normalized() if d.length() > 1.0 else avant()
			lance_charge = fiche.charge_lance
			Sons.jouer_ici("charge", position)
	recharge = fiche.recharge_capacite
	return true

const PORTEE_LANCE := 1000.0

func _tirer_lance() -> void:
	var a := position + lance_dir * demi_long * 0.9
	var b := position + lance_dir * PORTEE_LANCE
	partie.effets.rayon(a, b, COULEUR_MOTEUR[camp], 15.0, 0.55)
	partie.effets.rayon(a, b, Color.WHITE, 6.0, 0.4)
	partie.effets.eclair(a, COULEUR_MOTEUR[camp], 6.0, 260.0, 0.4)
	partie.camera.secouer(9.0, position)
	Sons.jouer_ici("lance", position, 1.0)
	for v: Vaisseau in partie.flottes[1 - camp].duplicate():
		var d := v.position - position
		var t := d.dot(lance_dir)
		if t > 0.0 and t < PORTEE_LANCE + v.demi_long and (d - lance_dir * t).length() < v.demi_large * 0.6 + v.demi_long * 0.3 + 10.0:
			partie.effets.etincelles(v.position, Color.WHITE, 16, 90.0, 0.6, 3.0)
			v.encaisser(fiche.degats_lance * bonus_degats, null, position + lance_dir * t, lance_dir)

# ------------------------------------------------------------------ munitions
func a_munitions(a: DonneesArme) -> bool:
	return chargeurs == null or chargeurs.pret(a.nom)

## Un coup part. Faux si le chargeur est vide.
func prendre_munition(a: DonneesArme) -> bool:
	if chargeurs == null:
		return true
	if not chargeurs.prendre(a.nom):
		return false
	if chargeurs.compte(a.nom) == 0:
		partie.message.emit("%s : plus de munitions%s" % [a.nom, "" if conduit else " (%s)" % fiche.nom], Jeu.ENNEMI)
		if conduit:
			Sons.jouer("alerte", 0.5)
	return true

# ------------------------------------------------------------------ missiles et leurres
## Lâche une salve. Renvoie faux s'il n'en reste plus.
func lacher_leurres(genre: int) -> bool:
	if not vivant or jumeau or not reserve.prendre(genre):
		return false
	montrer_leurres(genre)
	Reseau.leurres_partis(self, genre)
	return true

func montrer_leurres(genre: int) -> void:
	partie.projectiles.leurres.lacher(self, genre, position, vel + Vector3.UP * _vit_y, -avant(), demi_large)

## Un pilote automatique lâche ses leurres quand un missile approche, s'il y pense à temps.
func _se_proteger() -> void:
	if reserve.plein[0] + reserve.plein[1] == 0 or partie.projectiles.tirs.is_empty():
		return
	var r := Leurres.reglages()
	for t in partie.projectiles.menaces(self):
		if t.pos.distance_to(position) > r.reflexe:
			return
		if randf() > r.adresse:
			continue
		if r.chance_fusee[t.arme.guidage] > 0.3:
			lacher_leurres(Leurres.Genre.FUSEES)
		elif r.chance_paillettes[t.arme.guidage] > 0.3:
			lacher_leurres(Leurres.Genre.PAILLETTES)

## Missiles du vaisseau conduit : chaque sorte cherche une cible près du viseur et la garde tant qu'elle reste dans son cône.
func _accrocher(delta: float) -> void:
	if not (conduit and tir_manuel):
		verrous.clear()
		return
	var oeil := partie.camera.oeil_visee()
	var dir := partie.camera.direction_visee()
	_dit_verrou = maxf(_dit_verrou - delta, 0.0)
	var vus := {}
	for t in tourelles:
		var a := t.arme
		if a.verrouillage <= 0.0 or vus.has(a.nom) or t.organe and t.organe.pv <= 0.0:
			continue
		vus[a.nom] = true
		var v: Dictionary = verrous.get_or_add(a.nom, {"cible": null, "part": 0.0, "voit": true, "t": 0.0})
		var portee := t.portee_manuelle()
		var tenue := cible_radar() if a.guidage in [DonneesArme.Guidage.RADAR, DonneesArme.Guidage.LOURD] else null # le missile prend la cible du radar
		if tenue and v.cible != tenue and _dans_le_cone(tenue, oeil, dir, a.cone * 2.0, portee * 1.15):
			v.cible = tenue
			v.part = 0.0
			v.t = 0.0
		if not is_instance_valid(v.cible) or not v.cible.vivant:
			v.cible = null
			v.part = 0.0
		if v.cible and not _dans_le_cone(v.cible, oeil, dir, a.cone * (2.2 if v.cible == tenue else 1.0) * (Leurres.reglages().souplesse if v.part >= 1.0 else 1.25), portee * 1.15):
			v.cible = null
			v.part = 0.0
		if v.cible == null:
			var mieux := INF
			for e: Vaisseau in partie.flottes[1 - camp]:
				if e.repere and _dans_le_cone(e, oeil, dir, a.cone, portee):
					var ecart := dir.angle_to(e.position - oeil)
					if ecart < mieux:
						mieux = ecart
						v.cible = e
			v.t = 0.0
		if v.cible == null:
			continue
		v.t -= delta
		if v.t <= 0.0: # regarder s'il y a un rocher entre eux coûte cher : pas à chaque image
			v.t = 0.2
			v.voit = partie.voit(position, v.cible.position)
		var k := Autodirecteur.accroche(a, position, v.cible) if v.voit else 0.0
		var avant_: float = v.part
		v.part = clampf(v.part + (delta / a.verrouillage * k * (Radar.reglages().aide_missile if v.cible == tenue else 1.0) if k > 0.0 else -delta * 1.6), 0.0, 1.0)
		if armes_en_main == a.nom or armes_en_main == "":
			if v.part >= 1.0 and avant_ < 1.0:
				Sons.jouer("verrou", 0.8)
			if a.guidage in [DonneesArme.Guidage.RADAR, DonneesArme.Guidage.LOURD]:
				v.cible.eclairer()

func _dans_le_cone(e: Vaisseau, oeil: Vector3, dir: Vector3, cone: float, portee: float) -> bool:
	var d := e.position - oeil
	return e.position.distance_to(position) - e.demi_long * 0.6 < portee and dir.angle_to(d) < deg_to_rad(cone) + atan2(e.demi_long * 0.5, d.length())

## Cible verrouillée par ce missile, ou null.
func cible_verrouillee(a: DonneesArme) -> Vaisseau:
	var v: Dictionary = verrous.get(a.nom, {})
	return v.cible if not v.is_empty() and v.part >= 1.0 and is_instance_valid(v.cible) else null

## Son radar est-il allumé ? On l'entend alors de loin.
func emet_radar() -> bool:
	if jumeau:
		return jumeau.radar if not jumeau.pnj else fiche.radar_allume
	return radar.mode == Radar.Mode.VEILLE if radar else fiche.radar_allume and camp == ENNEMI

## La cible que tient le radar, ou null.
func cible_radar() -> Vaisseau:
	return radar.tenue() as Vaisseau if radar else null

## Le radar de bord suit-il encore cette cible ?
func tient(a: DonneesArme, c: Node3D) -> bool:
	return cible_verrouillee(a) == c

## Un radar ennemi nous tient : le pilote entend l'alerte.
func eclairer() -> void:
	if jumeau:
		Reseau.eclairer(self)
	else:
		radar_sur_nous = 0.5

# ------------------------------------------------------------------ mode furtif
## Masse estimée d'après la taille : elle sert aux chocs.
func masse() -> float:
	return INF if fiche.conduite == DonneesVaisseau.Conduite.BASE else demi_long * demi_large * demi_haut

## Un ennemi placé en p ne voit pas ce vaisseau.
func invisible_pour(p: Vector3) -> bool:
	return furtif and position.distance_to(p) > DISTANCE_REPERAGE + demi_long

## Allume ou coupe le camouflage. Renvoie pourquoi c'est impossible, ou une chaîne vide.
func basculer_furtif() -> String:
	if furtif:
		couper_furtif()
		return ""
	if fiche.furtivite <= 0.0:
		return "Il faut un module de camouflage (atelier)"
	if armature.hors_service("i_furtif") or armature.hors_service("4_coeur"):
		return "Camouflage en panne"
	if camouflage < 0.25:
		return "Camouflage en recharge"
	furtif = true
	Sons.jouer_ici("furtif", position, 0.9)
	partie.effets.onde(position, demi_long * 1.6, Color("46c8ee"))
	return ""

func couper_furtif() -> void:
	if not furtif or jumeau:
		return
	furtif = false
	Sons.jouer_ici("furtif_fin", position, 0.8)

## Tirer, forer ou lancer un drone trahit le vaisseau. Le premier tir, lui, surprend.
func se_devoiler() -> void:
	if furtif:
		couper_furtif()
		surprise = DUREE_SURPRISE

func _camoufler(delta: float) -> void:
	if furtif: # aller vite use la réserve, le turbo encore plus
		camouflage -= delta / fiche.furtivite * (0.55 + 0.45 * vel.length() / maxf(fiche.vitesse, 1.0) + (1.5 if boost > 0.0 else 0.0))
		if camouflage <= 0.0:
			camouflage = 0.0
			couper_furtif()
			if camp == JOUEUR:
				partie.message.emit("Camouflage épuisé", Jeu.ENNEMI)
	else:
		camouflage = minf(camouflage + delta / (fiche.furtivite * 1.4), 1.0)
	_voile = move_toward(_voile, 1.0 if furtif else 0.0, delta * 2.2)
	_teindre("furtif", _voile)

# ------------------------------------------------------------------ dégâts
## La trajectoire a → b traverse-t-elle le vaisseau ?
func contient(a: Vector3, b: Vector3) -> bool:
	var av := avant()
	for k in 2:
		var d := (b if k == 0 else (a + b) * 0.5) - position
		var z := d.dot(av) / (demi_long + 1.0)
		var x := (d.x * av.z - d.z * av.x) / (demi_large + 1.5)
		if x * x + z * z <= 1.0:
			return true
	return false

## « dir » : direction du tir, pour savoir quels organes il traverse. Pour un obus, sa longueur est la vitesse d'impact, comparée à celle
## de la sortie du canon. « zone » : rayon, pour une explosion. Renvoie ce que le blindage en a fait (Balistique.Impact).
func encaisser(d: float, arme: DonneesArme, ou: Vector3, dir := Vector3.ZERO, zone := 0.0) -> int:
	if not vivant or _arrivee < 0.6:
		return 0
	if jumeau: # le vrai vaisseau est ailleurs : on montre l'impact, et le coup part vers lui
		if jumeau.pnj or not Reseau.protege(position):
			_montrer_impact(ou)
		Reseau.toucher(self, d, arme, ou, dir, zone)
		return _blindage(arme, ou, dir, zone)[0] if bouclier <= 0.0 else 0
	_depuis_degat = 0.0
	couper_furtif()
	if arme and arme.ionisation > 0.0:
		ionise = maxf(ionise, arme.ionisation)
	if arme and arme.coupure > 0.0:
		couper_armes(arme, ou)
	if arme and arme.brulure > 0.0 and bouclier <= 0.0:
		feu = 3.0
		_feu_dps = maxf(_feu_dps, arme.brulure) if feu > 0.0 else arme.brulure
	if bouclier > 0.0:
		bouclier -= d * (arme.contre_bouclier if arme else 1.0)
		_flash_bouclier = maxf(_flash_bouclier, 0.85)
		var local := (ou - position).rotated(Vector3.UP, -cap)
		_mat_bulle.set_shader_parameter("impact", (local / _bulle.scale).normalized() + Vector3(0, 0.3, 0))
		partie.effets.etincelles(ou, COULEUR_MOTEUR[camp], 3, 40.0)
		if bouclier > 0.0:
			return 0
		d = -bouclier
		bouclier = 0.0
		if arme and arme.type == DonneesArme.Type.FAISCEAU: # même en cédant, le bouclier arrête le rayon
			d = 0.0
		if camp == JOUEUR:
			Sons.jouer_ici("bouclier_perdu", position, 0.8)
	d *= arme.contre_coque if arme else 1.0
	var l := _corps.to_local(ou)
	var impact := _blindage(arme, ou, dir, zone)
	if impact[0] in [Balistique.Impact.RICOCHET, Balistique.Impact.ARRETE]:
		if impact[0] == Balistique.Impact.ARRETE:
			armature.effleurer(l, _corps.global_basis.orthonormalized().inverse() * dir, d * Balistique.reglages().dehors)
			if not vivant:
				return impact[0]
		coque -= d * impact[1]
		partie.effets.etincelles(ou, Color("ffe795"), 4, 90.0, 0.25, 1.3)
		if coque <= 0.0:
			_mourir()
		elif role == Role.GARDE and ordre != Ordre.ATTAQUER:
			attaquer(partie.plus_proche(position, 1 - camp, 1200.0, self))
		return impact[0]
	d *= impact[1]
	if arme and arme.brulure > 0.0 and randf() < 0.25: # une arme incendiaire met le feu à ce qu'elle touche
		for o in armature.organes:
			if o.feu <= 0.0 and o.pv > 0.0 and o.fiche.feu > 0.0 and armature._ecart(o, l) < demi_long * 0.3:
				o.feu = Armature.reglages().feu_duree
				break
	var part_coque := armature.souffler(l, zone, d) if zone > 0.0 else armature.traverser(l, _corps.global_basis.orthonormalized().inverse() * dir, d)
	if not vivant: # un organe a explosé
		return impact[0]
	d *= part_coque
	coque -= d
	_eclat = minf(1.0, _eclat + 0.06 + d / coque_max * 2.0)
	partie.effets.etincelles(ou, Color("f5ad38"), 3, 55.0)
	if randf() < 0.4 and modele.couleurs.size() > 0:
		partie.effets.etincelles(ou, modele.couleurs[randi() % modele.couleurs.size()], 1, 30.0, 1.2, 2.2)
	if coque <= 0.0:
		_mourir()
	elif role == Role.GARDE and ordre != Ordre.ATTAQUER: # on ne se laisse pas tirer dessus sans réagir
		attaquer(partie.plus_proche(position, 1 - camp, 1200.0, self))
	return impact[0]

func _blindage(arme: DonneesArme, ou: Vector3, dir: Vector3, zone: float) -> Array:
	return Balistique.frapper(arme, Balistique.blindage_vaisseau(self), _corps.to_local(ou), _corps.global_basis.orthonormalized().inverse() * dir, armature.demi, zone)

## Charge ionique ou magnétique : les armes qui la craignent se taisent, près de l'impact. Un géant n'en perd qu'une partie.
func couper_armes(arme: DonneesArme, ou: Vector3) -> void:
	var duree := arme.coupure * (0.5 if bouclier > 0.0 else 1.0)
	var pris := false
	for t in tourelles:
		if t.arme.craint(arme.coupe) and t.global_position.distance_to(ou) < maxf(arme.zone, 20.0) * 2.0:
			pris = t.couper_arme(duree) or pris
	if pris:
		_signaler_coupure = arme.coupe
		partie.effets.arc(ou, position + Effets._hasard() * demi_large, arme.couleur, 1.6)

## Secondes avant que cette arme retire, si tous ses canons sont coupés. 0 : il en reste au moins un.
func coupure_de(nom: String) -> float:
	var reste := INF
	for t in tourelles:
		if t.arme.nom == nom or nom == "":
			reste = minf(reste, maxf(t.coupee, 0.0))
	return reste if reste != INF else 0.0

## Le plus chaud des canons de ce nom : [chaleur de 0 à 1, surchauffé].
func chaleur_de(nom: String) -> Array:
	var c := [0.0, false]
	for t in tourelles:
		if t.arme.echauffe > 0.0 and (t.arme.nom == nom or nom == "") and t.chaleur >= c[0]:
			c = [t.chaleur, t.bloquee]
	return c

## Tout est réparé et rechargé, entre deux vagues.
func remettre_a_neuf() -> void:
	coque = coque_max
	bouclier = bouclier_max
	feu = 0.0
	repare = false
	armature.lire({})
	armature.marquer(_matiere)
	if chargeurs:
		chargeurs.remplir()

func _montrer_impact(ou: Vector3) -> void:
	if bouclier > 0.0 and _bulle:
		_flash_bouclier = maxf(_flash_bouclier, 0.85)
		_mat_bulle.set_shader_parameter("impact", ((ou - position).rotated(Vector3.UP, -cap) / _bulle.scale).normalized() + Vector3(0, 0.3, 0))
		partie.effets.etincelles(ou, COULEUR_MOTEUR[camp], 3, 40.0)
	else:
		_eclat = minf(1.0, _eclat + 0.12)
		partie.effets.etincelles(ou, Color("f5ad38"), 3, 55.0)

func reparer(quantite: float) -> void:
	if jumeau:
		return
	coque = minf(coque_max, coque + quantite)
	armature.soigner(quantite / coque_max)

## Le plus mal en point entre la coque et ses organes, de 0 à 1.
func sante() -> float:
	var p := coque / coque_max
	for o in armature.organes:
		p = minf(p, 0.4 + 0.6 * o.part())
	return p

# ------------------------------------------------------------------ organes
## Un organe a changé d'état : ce qui se voit et s'entend tout de suite.
func _sur_organe(o: Armature.Organe, avant: int, choc: bool) -> void:
	armature.marquer(_matiere)
	if o.etat() < 3 or avant == 3 or not vivant:
		return
	var ou := _corps.to_global(o.centre)
	var gros := clampf(maxf(o.demi.x, o.demi.z) * 0.5, 2.0, 12.0)
	partie.effets.etincelles(ou, Color("ffe795"), 12, 80.0, 0.6, 2.2)
	for i in 10: # des morceaux s'envolent
		partie.effets.cube(ou, vel * 0.4 + Effets._hasard() * randf_range(25, 80), modele.couleurs[randi() % modele.couleurs.size()] if modele.couleurs.size() > 0 else Color("5c6b83"), randf_range(0.7, 1.6), randf_range(1.2, 0.8 + gros * 0.6))
	Sons.jouer_ici("collision" if choc else "impact", ou, 0.5)
	if o.fiche.explosion > 0.0 and not (choc and camp == JOUEUR): # un choc ne fait pas exploser ton vaisseau, il le met en panne
		o.feu = 0.0
		partie.effets.explosion(ou, gros * 2.2, modele.couleurs, vel)
		if conduit:
			partie.camera.secouer(7.0, position)
		coque -= coque_max * o.fiche.explosion
		armature.souffler(o.centre, demi_long * 0.45, coque_max * o.fiche.explosion)
		if coque <= 0.0:
			_mourir()
			return
	partie.organe_perdu(self, o)

## L'équipage répare, si le vaisseau est presque arrêté. « jusque » : part de vie rendue à l'organe.
## Renvoie l'organe qui vient d'être fini, ou null.
func faire_reparer(delta: float, jusque: float) -> Armature.Organe:
	var o := armature.travailler(delta, jusque)
	if armature.reparation and randf() < delta * 10.0:
		partie.effets.etincelles(_corps.to_global(armature.reparation.centre + Vector3(0, armature.reparation.demi.y, 0)), Color("ffe795"), 2, 28.0, 0.3, 1.3)
	return o

func _souffrir(delta: float) -> void:
	if repare and not partie is Aventure: # l'aventure s'en occupe elle-même, avec sa ferraille
		var a_faire := armature.a_reparer(Armature.reglages().sans_ferraille)
		if a_faire == null or not conduit:
			repare = false
			armature.arreter_reparation()
		elif (vel + Vector3.UP * _vit_y).length() < Armature.reglages().vitesse_max or a_faire.feu > 0.0:
			faire_reparer(delta, Armature.reglages().sans_ferraille)
	bouclier_max = _boucliers * armature.bouclier()
	bouclier = minf(bouclier, bouclier_max)
	if furtif and (armature.hors_service("i_furtif") or armature.hors_service("4_coeur")):
		couper_furtif()
	if armature.en_feu():
		coque -= armature.bruler(delta) * coque_max
		if coque <= 0.0 and vivant:
			_mourir()

func _mourir() -> void:
	vivant = false
	Reseau.noter_mort(self)
	_exploser()
	detruit.emit(self)
	queue_free()

func _exploser() -> void:
	var r := maxf(demi_long, demi_large)
	partie.effets.explosion(position, r, modele.couleurs, vel)
	if r > 45.0: # les gros vaisseaux explosent en plusieurs fois
		for i in 6:
			var p := position + avant() * randf_range(-0.8, 0.8) * demi_long + avant().rotated(Vector3.UP, PI / 2) * randf_range(-0.5, 0.5) * demi_large
			partie.get_tree().create_timer(0.12 + i * 0.13, false).timeout.connect(partie.effets.explosion.bind(p, r * 0.45, modele.couleurs, vel))

# ------------------------------------------------------------------ double d'un vaisseau simulé ailleurs
## À chaque image : il rejoue la trajectoire reçue. Il ne décide de rien.
func _suivre_jumeau(delta: float) -> void:
	var e := jumeau.lire(Reseau.instant(jumeau.peer))
	if e == null:
		return
	position = e.pos
	hauteur = e.pos.y
	altitude = e.pos.y
	vel = Vector3(e.vel.x, 0, e.vel.z)
	_vit_y = e.vel.y
	cap = e.cap
	_tangage = e.tangage
	_roulis = e.roulis
	_poussee = e.poussee
	rotation = Vector3(0, cap, 0)
	_corps.rotation = Vector3(_tangage, 0, _roulis)
	point_tir = e.tir
	boost = 0.2 if e.drapeaux & Jumeau.Drapeau.TURBO else 0.0
	pacifique = e.drapeaux & Jumeau.Drapeau.PACIFIQUE != 0
	jumeau.radar = e.drapeaux & Jumeau.Drapeau.RADAR != 0
	ionise = 0.2 if e.drapeaux & Jumeau.Drapeau.IONISE else 0.0
	coque = maxf(e.coque * coque_max, 0.1)
	bouclier_max = _boucliers
	bouclier = e.bouclier * _boucliers
	var cache := e.drapeaux & Jumeau.Drapeau.FURTIF != 0
	if cache != furtif:
		furtif = cache
		if position.distance_to(partie.camera.global_position) < 900.0:
			Sons.jouer_ici("furtif" if furtif else "furtif_fin", position, 0.7)
	_voile = move_toward(_voile, 1.0 if furtif else 0.0, delta * 2.2)
	_teindre("furtif", _voile)
	if _arrivee < 1.0:
		_arrivee = minf(_arrivee + delta * 1.4, 1.0)
		_teindre("arrivee", _arrivee)
	for t in tourelles:
		if t.organe == null or t.organe.pv > 0.0:
			t._pointer(point_tir - t.global_position, 4.0 * delta)
	if e.drapeaux & Jumeau.Drapeau.FORE:
		partie.effets.rayon(sur_coque(Vector3(0, demi_haut, -demi_long * 0.7)), e.fore, Color("f5ad38"), 1.6, 0.06)
		if randf() < delta * 20.0:
			partie.effets.etincelles(e.fore, Color("f5ad38"), 2, 45.0, 0.5, 2.0)
	_poser_drones(e.drones, delta)

func _poser_drones(l: Array, delta: float) -> void:
	var gardes := {}
	for x in l:
		gardes[x[0]] = x[1]
	for d in jumeau.drones.duplicate():
		if not gardes.has(d.k):
			jumeau.drones.erase(d)
			d.queue_free()
		else:
			d.placer(gardes[d.k], delta)
			gardes.erase(d.k)
	for k: int in gardes:
		if k < fiche.drones.size():
			var d := DroneDistant.new()
			partie.add_child(d)
			d.installer(jumeau, k, Escadrille.fiche(fiche.drones[k]))
			jumeau.drones.append(d)

## Pannes reçues : la coque montre ses plaies, et on annonce ce qui vient de casser.
func montrer_organes(d: Dictionary, feux: Array) -> void:
	var avant := {}
	for o in armature.organes:
		avant[o.cle] = o.etat()
	armature.lire(d)
	for o in armature.organes:
		o.feu = 5.0 if o.cle in feux else 0.0
		if o.etat() == 3 and avant[o.cle] < 3 and jumeau.annonce:
			partie.effets.etincelles(_corps.to_global(o.centre), Color("ffe795"), 12, 80.0, 0.6, 2.2)
			partie.organe_perdu(self, o)
	jumeau.annonce = true # les premières pannes reçues sont anciennes : on ne les annonce pas
	armature.marquer(_matiere)

## Il a explosé, ou il est rentré au port, descendu sur une planète, parti.
func finir_double(explose: bool) -> void:
	if not vivant:
		return
	vivant = false
	if is_inside_tree() and visible:
		if explose:
			_exploser()
		else:
			partie.effets.rayon(position, position + avant() * demi_long * 12.0, COULEUR_MOTEUR[camp], demi_large * 0.4, 0.5)
	partie.retirer_double(self)
	queue_free()

# ------------------------------------------------------------------ à chaque image
func _process(delta: float) -> void:
	if not vivant:
		return
	delta = minf(delta, 0.05)
	_phase += delta
	_depuis_degat += delta
	recharge = maxf(recharge - delta, 0.0)
	boost = maxf(boost - delta, 0.0)
	surprise = maxf(surprise - delta, 0.0)
	if jumeau:
		_suivre_jumeau(delta)
		_afficher(delta)
		return
	_repos_choc = maxf(_repos_choc - delta, 0.0)
	radar_sur_nous = maxf(radar_sur_nous - delta, 0.0)
	rayon_sur_nous = maxf(rayon_sur_nous - delta, 0.0)
	_tenir_onde(delta)
	reserve.avancer(delta)
	_accrocher(delta)
	if fiche.furtivite > 0.0:
		_camoufler(delta)
	if ionise > 0.0:
		ionise -= delta
		if randf() < delta * 9.0:
			partie.effets.arc(position + Effets._hasard() * demi_long, position + Effets._hasard() * demi_long, Color("9d78f2"), 0.8)
	_souffrir(delta)
	if not vivant:
		return
	if feu > 0.0:
		feu -= delta
		coque -= _feu_dps * delta
		if randf() < delta * 26.0:
			partie.effets.cube(position + Effets._hasard() * demi_long * 0.6, vel * 0.8 + Effets._hasard() * 14.0, [Color("ffe795"), Color("f5ad38"), Color("d9731f")][randi() % 3], 0.6, 3.0)
		if feu <= 0.0:
			_feu_dps = 0.0
		if coque <= 0.0:
			_mourir()
			return
	if _arrivee < 1.0:
		_arrivee = minf(_arrivee + delta * 1.4, 1.0)
		_teindre("arrivee", _arrivee)
	if bouclier < bouclier_max and _depuis_degat > 4.0 and not dans_nebuleuse:
		bouclier = minf(bouclier + fiche.regen_bouclier * delta, bouclier_max)
	if lance_charge > 0.0:
		lance_charge -= delta
		partie.effets.cube(position + lance_dir * demi_long + Effets._hasard() * 22.0, -Effets._hasard() * 8.0, COULEUR_MOTEUR[camp], 0.3, 2.0)
		if lance_charge <= 0.0:
			lance_charge = 0.0
			_tirer_lance()
	_reflexion -= delta
	if _reflexion <= 0.0:
		_reflexion = 0.5
		dans_nebuleuse = partie.terrain.dans_nebuleuse(position)
		if not conduit:
			_se_proteger()
		_reflechir()
	if fiche.conduite == DonneesVaisseau.Conduite.BASE:
		cap += 0.05 * delta
		rotation.y = cap
	else:
		_piloter(delta)
	for t in tourelles:
		t.actualiser(delta)
	_afficher(delta)

func _reflechir() -> void:
	if ordre == Ordre.ATTAQUER and is_instance_valid(cible):
		if not cible.invisible_pour(position):
			_vu_la = cible.position + cible.vel
		else: # il va fouiller là où il l'a perdu
			aller(_vu_la + Vector3(randf_range(-120, 120), 0, randf_range(-120, 120)))
	if ordre == Ordre.ATTAQUER and (not is_instance_valid(cible) or not cible.vivant):
		ordre = Ordre.AUCUN
		cible = null
		if _riposte:
			aller(poste)
		else:
			poste = position
	if fiche.conduite == DonneesVaisseau.Conduite.BASE:
		return
	if camp == JOUEUR:
		_reflechir_joueur()
	else:
		_reflechir_ennemi()

## Le turbo sert à rattraper une proie ou à fuir, jamais à la dépasser quand elle est à portée de canon.
func _capacite_utile(v: Vaisseau) -> bool:
	var d := v.position - position
	var loin := d.length()
	if fiche.capacite != DonneesVaisseau.Capacite.POSTCOMBUSTION:
		return loin < 650.0
	return loin > maxf(portee_combat * 2.2, 520.0) and avant().dot(d / maxf(loin, 1.0)) > 0.9

func _reflechir_joueur() -> void:
	if conduit:
		return
	if partie.solo or fiche.conduite == DonneesVaisseau.Conduite.LOURD:
		return
	if _riposte and ordre == Ordre.ATTAQUER and position.distance_to(poste) > 480.0:
		aller(poste)
	elif ordre == Ordre.AUCUN:
		var v := partie.plus_proche(position, ENNEMI, 420.0, self)
		if v:
			attaquer(v, true)
	elif ordre == Ordre.ATTAQUER and not jumeau and is_instance_valid(cible) and cible.vivant and capacite_prete() and fiche.capacite == DonneesVaisseau.Capacite.POSTCOMBUSTION and _capacite_utile(cible):
		utiliser_capacite(cible.position) # nos ailiers savent aussi rattraper

func _reflechir_ennemi() -> void:
	if pacifique:
		return
	var v := partie.plus_proche(position, JOUEUR, fiche.capteurs * 1.6, self)
	if v and ordre != Ordre.ATTAQUER and v.position.distance_to(position) > fiche.capteurs * Radar.signature(v): # moteur coupé et radar éteint, on passe plus près sans être vu
		v = null
	if v and v.position.distance_to(position) < fiche.capteurs * maxf(Radar.signature(v), 1.0):
		if ordre != Ordre.ATTAQUER or position.distance_to(cible.position) > position.distance_to(v.position) * 1.5:
			attaquer(v, true)
		if capacite_prete() and _capacite_utile(v):
			utiliser_capacite(v.position + v.vel * fiche.charge_lance * 0.5)
	elif role == Role.ASSAUT:
		if ordre == Ordre.AUCUN or not partie.flotte_invisible():
			aller(partie.dernier_contact())
			altitude = partie.altitude_flotte()
	elif ordre == Ordre.AUCUN and randf() < 0.12:
		var p := poste
		aller(p + Vector3(randf_range(-220, 220), 0, randf_range(-220, 220)))
		altitude = clampf(p.y + randf_range(-80, 80), -plafond(), plafond())
		poste = p

## Distance horizontale à garder pour rester à portée malgré la différence d'altitude.
func _recul_tir(r: float, dy: float) -> float:
	return maxf(sqrt(maxf(r * r - dy * dy, 0.0)), 40.0)

## Vitesse dont les propulseurs avant peuvent venir à bout sur cette distance.
func _freinable(dist: float) -> float:
	return sqrt(1.5 * appoint(Physique.reglages().appoint_frein) * maxf(dist, 0.0))

## Place qu'il faut pour se retourner, puis s'arrêter au moteur principal.
func _distance_retournement(v: float) -> float:
	return v * v / maxf(1.6 * accelere(), 1.0) + v * (PI / maxf(deg_to_rad(fiche.virage) * armature.agilite() * lerpf(0.55, 1.0, charge), 0.05) + 0.75)

func _piloter(delta: float) -> void:
	if conduit:
		_voler_a_la_main(delta)
		return
	urgence = Urgence.AUCUNE
	_translation = Vector3.ZERO
	var ph := Physique.reglages()
	if _sonne > 0.0: # emporté : il tourne sur lui-même, moteurs coupés
		_sonne -= delta
		cap = wrapf(cap + _vrille * delta, -PI, PI)
		_vrille *= exp(-1.5 * delta)
		position += vel * delta
		partie.terrain.repousser(self)
		hauteur += _vit_y * delta
		partie.decoller(self, delta)
		effort = 0.0
		_poussee = lerpf(_poussee, 0.0, 1.0 - exp(-7.0 * delta))
		position.y = hauteur
		_pencher(delta, 0.0)
		return
	var vmax := vitesse_max() * croisiere
	var but := position
	var allure := 0.0
	var regard := INF
	match ordre:
		Ordre.ALLER:
			but = destination
			var dist := Vector2(position.x - but.x, position.z - but.z).length()
			allure = minf(minf(vmax, allure_max), _freinable(dist - 4.0) + 2.0)
			if _long_trajet or _retourne: # retournement : poussée à fond, puis le moteur face à la route pour freiner
				var va := vel.length()
				if not _retourne:
					allure = minf(vmax, allure_max)
					_retourne = va > vmax * 0.4 and dist <= _distance_retournement(va)
					if not _retourne and va <= _freinable(dist - 4.0) * 0.9 and dist < _distance_retournement(vmax):
						_long_trajet = false
				elif va < 14.0 or va <= _freinable(dist - 4.0) * 0.8:
					_retourne = false
					_long_trajet = false
			if dist < 10.0 + demi_long * 0.12 and vel.length() < 40.0:
				ordre = Ordre.AUCUN
		Ordre.ATTAQUER:
			if is_instance_valid(cible) and cible.vivant:
				var c := cible.position
				var dist := Vector2(position.x - c.x, position.z - c.z).length()
				var dy := hauteur - c.y
				allure = vmax
				# les ennemis et les chasseurs vont chercher leur cible à son altitude
				if camp == ENNEMI or fiche.conduite == DonneesVaisseau.Conduite.CHASSEUR:
					altitude = clampf(c.y + ((cible.demi_haut + demi_haut + 34.0) * _sens if fiche.conduite == DonneesVaisseau.Conduite.CHASSEUR else _etage(cible)), -plafond(), plafond())
				match fiche.conduite:
					DonneesVaisseau.Conduite.CHASSEUR:
						if _degage > 0.0:
							_degage -= delta
							but = _point_degage
						else:
							but = c + cible.vel * 0.6 + avant().rotated(Vector3.UP, PI / 2) * _sens * (cible.demi_large + demi_large + 20.0)
							if dist < cible.demi_long * 0.8 + demi_long + 45.0 + vel.length() * 0.35: # il passe à côté, puis il s'éloigne
								_degage = randf_range(1.4, 2.4)
								_sens = -_sens
								var cote := signf(avant().rotated(Vector3.UP, PI / 2).dot(position - c))
								_point_degage = position + avant().rotated(Vector3.UP, (cote if cote != 0.0 else _sens) * randf_range(0.35, 1.1)) * (420.0 + cible.demi_long)
					DonneesVaisseau.Conduite.ESCORTE:
						var r := maxf(_recul_tir(portee_combat * 0.7 + cible.demi_long * 0.4, dy), demi_long + cible.demi_long + 30.0)
						var a := atan2(position.x - c.x, position.z - c.z) + _sens * 0.55
						but = c + Vector3(sin(a), 0, cos(a)) * r
						allure = vmax if dist > r * 1.4 else vmax * 0.7
					_:
						var r := maxf(_recul_tir(portee_combat * 0.72 + cible.demi_long * 0.4, dy), demi_long + cible.demi_long + 30.0)
						if dist > r:
							but = c
							allure = minf(vmax, _freinable(dist - r) + 5.0)
						else:
							regard = atan2(-(c.x - position.x), -(c.z - position.z)) + _sens * 0.6
		_:
			regard = cap_final

	var vers := but - position
	vers.y = 0
	var voulu := vers.normalized() * allure if vers.length() > 1.0 else Vector3.ZERO
	voulu += partie.terrain.evitement(self, voulu) * vmax
	voulu += partie.ecartement(self) * vmax
	_esquiver(delta)
	voulu += Vector3(_esquive.x, 0, _esquive.z) * vmax
	if lance_charge > 0.0:
		regard = atan2(-lance_dir.x, -lance_dir.z)
		voulu = Vector3.ZERO
	if _coupe_gaz > 0.0 or onde_charge > 0.0:
		voulu = Vector3.ZERO
	var cap_vise := cap
	if ordre != Ordre.ALLER:
		_retourne = false
	if _retourne and vel.length() > 2.0:
		cap_vise = atan2(vel.x, vel.z)
	elif voulu.length() > 4.0:
		cap_vise = atan2(-voulu.x, -voulu.z)
	elif regard != INF:
		cap_vise = regard
	var ecart := _tourner(delta, cap_vise)
	var aligne := maxf(cos(ecart), 0.0)
	if fiche.conduite == DonneesVaisseau.Conduite.CHASSEUR:
		aligne = maxf(aligne, 0.55)
	var pousse := minf(voulu.length(), vmax) * aligne
	var avant_v := vitesse()
	if _retourne: # le moteur face à la route : il freine de toute sa poussée
		pousse = fiche.vitesse if aligne > 0.94 else 0.0
		if aligne > 0.94:
			vel = vel.move_toward(Vector3.ZERO, accelere() * delta)
	else:
		vel = Physique.pousser(vel, avant() * pousse, avant(), accelere(), appoint(ph.appoint_cote), appoint(ph.appoint_frein), delta)
	position += vel * delta
	partie.terrain.repousser(self)
	var montee_auto := vitesse_max() * 0.55
	var etage := altitude if _evite <= 0.0 else clampf(_etage_sur, -plafond(), plafond())
	_vit_y = move_toward(_vit_y, clampf((etage - hauteur) * (0.9 if _evite <= 0.0 else 1.8), -montee_auto, montee_auto), fiche.acceleration * (1.0 if _evite <= 0.0 else 1.6) * delta)
	hauteur += _vit_y * delta
	partie.decoller(self, delta)
	effort = clampf(pousse / maxf(fiche.vitesse, 1.0), 0.0, 1.0)
	_ressentir(avant_v, delta)
	_poussee = lerpf(_poussee, clampf(pousse / maxf(fiche.vitesse, 1.0), 0.0, 2.2), 1.0 - exp(-5.0 * delta))
	position.y = hauteur + sin(_phase * 0.9) * 1.2
	_pencher(delta, clampf(_vit_y / maxf(fiche.vitesse, 1.0), -0.5, 0.5) * 0.9)

var _esquive := Vector3.ZERO  ## poussée pour éviter un croisement
var _etage_sur := 0.0         ## altitude où il passera sans toucher personne
var _evite := 0.0             ## secondes restantes à garder cette altitude
var _regarde := randf() * 0.15

## Regarde devant lui sept fois par seconde.
func _esquiver(delta: float) -> void:
	_evite -= delta
	_regarde -= delta
	if _regarde > 0.0:
		return
	_regarde = 0.14
	var e := partie.esquive(self)
	_esquive = Vector3(e.x, 0, e.z)
	if absf(e.y) > 1.0:
		_etage_sur = hauteur + e.y
		_evite = 0.7

## Deux vaisseaux de même taille ne se battent pas au même étage : chacun prend le sien.
func _etage(c: Vaisseau) -> float:
	return (c.demi_haut + demi_haut + 14.0) * (0.6 if get_instance_id() > c.get_instance_id() else -0.6)

## Tourne le nez vers « cap_vise », à son rythme. Renvoie l'angle qu'il restait à faire.
func _tourner(delta: float, cap_vise: float) -> float:
	var virage := deg_to_rad(fiche.virage) * armature.agilite() * lerpf(0.55, 1.0, charge) * (1.3 if boost > 0.0 else 1.0) * (2.5 if lance_charge > 0.0 else 1.0)
	var ecart := angle_difference(cap, cap_vise)
	_rotation_v = move_toward(_rotation_v, clampf(ecart * 2.6, -virage, virage), virage * 3.0 * delta)
	cap = wrapf(cap + _rotation_v * delta + deg_to_rad(Armature.reglages().embardee) * armature.desequilibre() * -clampf(_poussee, 0.0, 1.0) * delta, -PI, PI)
	return ecart

func _pencher(delta: float, nez: float) -> void:
	_tangage = lerpf(_tangage, nez, 1.0 - exp(-clampf(deg_to_rad(fiche.virage) * 2.2, 0.8, 3.5) * delta))
	_roulis = lerpf(_roulis, clampf(_rotation_v / maxf(deg_to_rad(90.0), 0.1), -1.0, 1.0) * 0.75, 1.0 - exp(-4.0 * delta))
	rotation = Vector3(0, cap, 0)
	_corps.rotation = Vector3(sin(_phase * 0.7) * 0.012 + _tangage, 0, _roulis)

## Ce que l'équipage encaisse, d'après le changement de vitesse.
func _ressentir(avant_v: Vector3, delta: float) -> void:
	var g := (vitesse() - avant_v).length() / maxf(delta, 0.001) / Physique.reglages().g
	g_subis = lerpf(g_subis, g, 1.0 - exp(-7.0 * delta))
	voile_g = Physique.voiler(voile_g, g_subis, delta) if conduit else 0.0

## Au volant. Rien ne freine dans l'espace : gaz coupés, il garde sa vitesse et son nez tourne librement.
## Avancer pousse vers le nez, reculer freine aux propulseurs avant, et la dérive se corrige sur les côtés.
func _voler_a_la_main(delta: float) -> void:
	var ph := Physique.reglages()
	var p := CameraTactique.pilotage()
	var v := vitesse()
	var avant_v := v
	var gaz := maxf(manette.y, 0.0)
	var freine := manette.y < 0.0
	_retourne = false
	_long_trajet = false
	if gaz <= 0.0:
		_gaz_tenus = false
	if urgence != Urgence.AUCUNE:
		if gaz > 0.0 and not _gaz_tenus or v.length() < 6.0 or urgence == Urgence.RETROFUSEES and (retro <= 0.0 or not a_des_retrofusees()):
			urgence = Urgence.AUCUNE
		else:
			gaz = 0.0
	var cap_vise := visee
	var pique_vise := visee_haut
	if lance_charge > 0.0:
		cap_vise = atan2(-lance_dir.x, -lance_dir.z)
		gaz = 0.0
	elif urgence == Urgence.RETOURNEMENT:
		cap_vise = atan2(v.x, v.z)
		pique_vise = clampf(asin(clampf(-v.y / v.length(), -1.0, 1.0)), -1.45, 1.45)
	_tourner(delta, cap_vise)
	var nez := CameraTactique._dir(cap, _tangage)
	var moteur := accelere()
	# translation : ce que les propulseurs donnent, ils le reprennent quand on lâche la touche
	var lat := maxf(vitesse_max() * p.montee, p.montee_min)
	var veut := (Vector3(cos(cap), 0, -sin(cap)) * manette.x + Vector3.UP * montee) * lat if urgence == Urgence.AUCUNE else Vector3.ZERO
	var t := _translation.move_toward(veut, maxf(appoint(ph.translation), ph.translation_min) * delta)
	v += t - _translation
	_translation = t
	var fourni := 0.0
	match urgence:
		Urgence.RETROFUSEES:
			v = v.move_toward(Vector3.ZERO, fiche.frein * charge * delta)
			retro -= delta / ph.retro_duree
			_translation = Vector3.ZERO
			_cracher(delta)
		Urgence.RETOURNEMENT:
			_translation = Vector3.ZERO
			if nez.dot(-v.normalized()) > 0.93:
				v += nez * minf(moteur * delta, maxf(v.dot(-nez), 0.0))
				fourni = 1.0
			v = v.move_toward(Vector3.ZERO, appoint(ph.appoint_frein) * 0.5 * delta)
		_:
			if gaz > 0.0:
				var voulu := nez * vitesse_max() * croisiere * gaz + _translation
				fourni = gaz * clampf(0.35 + 0.65 * (voulu - v).dot(nez) / maxf(moteur * 0.25, 1.0), 0.35, 1.0)
				v = Physique.pousser(v, voulu, nez, moteur, appoint(ph.appoint_cote), appoint(ph.appoint_frein), delta)
				v += partie.terrain.evitement(self, v) * Chocs.reglages().aide_pilotage * appoint(ph.appoint_cote) * delta
			elif freine or Touches.assistance: # l'assistance freine dès qu'on lâche les gaz (menu Options)
				v = v.move_toward(_translation, appoint(ph.appoint_frein) * delta)
			elif (v - _translation).length() < ph.maintien: # presque arrêté : il tient sa place
				v = v.move_toward(_translation, appoint(ph.appoint_cote) * delta)
			elif partie.secteur.mondes: # moteur coupé, les planètes l'attirent
				v += Physique.attraction(position, partie.terrain.planetes) * delta
	if urgence != Urgence.RETROFUSEES:
		retro = minf(retro + delta / ph.retro_recharge, 1.0)
	v += partie.ecartement(self) * maxf(appoint(ph.appoint_cote), 30.0) * 2.0 * delta
	var reste := plafond() + partie.secteur.bordure_haute - absf(hauteur) # le vrai bout du monde, bien après la limite
	if signf(v.y) == signf(hauteur):
		v.y = clampf(v.y, -maxf(reste, 0.0) * 1.5, maxf(reste, 0.0) * 1.5)
	vel = Vector3(v.x, 0, v.z)
	_vit_y = v.y
	_ressentir(avant_v, delta)
	position += vel * delta
	partie.terrain.repousser(self)
	hauteur += _vit_y * delta
	altitude = clampf(hauteur, -plafond(), plafond())
	effort = fourni
	_poussee = lerpf(_poussee, fourni * (1.7 if boost > 0.0 else 1.0) * (1.0 + (croisiere - 1.0) * 0.3), 1.0 - exp(-7.0 * delta))
	position.y = hauteur
	_pencher(delta, pique_vise)
	partie.heurter(self)
	_guetter(delta)

# ------------------------------------------------------------------ onde de choc
var onde := 1.0           ## recharge du générateur, de 0 à 1
var onde_charge := 0.0    ## secondes avant qu'elle parte
var _sonne := 0.0         ## bousculé : l'équipage reprend ses esprits
var _vrille := 0.0
var _t_onde := randf()
var _coupe_gaz := 0.0     ## l'IA lâche ses gaz avant de la lancer

func a_une_onde() -> bool:
	return fiche.onde > 0.0 and not armature.genre_mort(DonneesModule.Genre.REPULSEUR)

## Puissance demandée aux moteurs, de 0 à 1 et plus.
func _gaz() -> float:
	return maxf(effort, 1.0 if boost > 0.0 or croisiere > 1.05 else 0.0)

## Pourquoi elle ne part pas. Chaîne vide : elle est prête.
func refus_onde() -> String:
	if fiche.onde <= 0.0:
		return "Pas de générateur d'onde : il se monte sur les gros vaisseaux"
	if not a_une_onde():
		return "Générateur d'onde hors service"
	if onde < 1.0 or onde_charge > 0.0:
		return "Onde de choc : encore %d s" % ceili((1.0 - onde) * Physique.reglages().onde_recharge)
	if _gaz() > Physique.reglages().onde_gaz_max:
		return "Lâche les gaz : l'onde a besoin du réacteur"
	return ""

func charger_onde() -> void:
	if refus_onde() != "" or not vivant:
		return
	onde_charge = Physique.reglages().onde_charge
	couper_furtif()
	Sons.jouer_ici("charge", position, 0.6)

func _tenir_onde(delta: float) -> void:
	var ph := Physique.reglages()
	if fiche.onde <= 0.0:
		return
	if onde_charge > 0.0:
		onde_charge -= delta
		for i in 3: # la lumière est aspirée vers la coque
			var d := Effets._hasard()
			partie.effets.cube(position + d * demi_long * 1.5, vitesse() - d * demi_long * 2.4, Color("b4f7f5"), 0.4, 2.4)
		if _gaz() > ph.onde_gaz_max or not a_une_onde(): # pleins gaz : elle avorte
			onde_charge = 0.0
			onde = 0.75
			Sons.jouer_ici("refus", position, 0.5)
			return
		if onde_charge <= 0.0:
			onde_charge = 0.0
			onde = 0.0
			var f := ph.onde_force * lerpf(1.0, ph.onde_en_marche, clampf(_gaz() / ph.onde_gaz_max, 0.0, 1.0))
			OndeDeChoc.lancer(partie, self, position, fiche.onde + demi_long, f, masse())
			Reseau.onde_partie(self, position, fiche.onde + demi_long, f, masse())
		return
	onde = minf(onde + delta / ph.onde_recharge * armature.courant(), 1.0)
	if conduit or onde < 1.0 or pacifique:
		return
	if _coupe_gaz > 0.0:
		_coupe_gaz -= delta
		if _gaz() < ph.onde_gaz_max * 0.5:
			charger_onde()
		return
	_t_onde -= delta
	if _t_onde > 0.0: # l'équipage la déclenche seul quand on le serre de trop près
		return
	_t_onde = 0.6
	var pres := 0
	for v: Vaisseau in partie.flottes[1 - camp]:
		if v.vivant and not v.epargne and v.position.distance_to(position) < demi_long + fiche.onde * 0.4:
			pres += 1
	if pres >= 2 or not partie.projectiles.menaces(self).is_empty() and partie.projectiles.menaces(self)[0].pos.distance_to(position) < 220.0:
		_coupe_gaz = 1.2

## Une onde de choc l'emporte.
func bousculer(elan: Vector3) -> void:
	vel += Vector3(elan.x, 0, elan.z)
	_vit_y += elan.y
	_sonne = maxf(_sonne, clampf(elan.length() / 220.0, 0.3, 1.4))
	_vrille = clampf(elan.length() / 160.0, 0.2, 2.2) * (1.0 if randf() < 0.5 else -1.0)
	onde_charge = 0.0
	if conduit:
		partie.camera.secouer(clampf(elan.length() * 0.05, 2.0, 12.0), position)
		urgence = Urgence.AUCUNE
	partie.effets.etincelles(position, Color("b4f7f5"), 8, 90.0, 0.4, 2.0)

## Ce qui se trouve sur sa course, pas devant son nez : avec de l'élan, ce n'est pas la même chose.
func _guetter(delta: float) -> void:
	_guet -= delta
	if _guet > 0.0:
		return
	_guet = 0.15
	choc_dans = INF
	var v := vitesse()
	var l := v.length()
	if l < Chocs.reglages().seuil_espace + 25.0:
		return
	var devant := partie.terrain.viser_rocher(position, v / l, l * 2.6, demi_large * 0.8)
	if not devant.is_empty() and masse() < Chocs.reglages().broyer * 4.0 * pow(partie.terrain.rochers[devant.id].rayon, 3.0):
		choc_dans = position.distance_to(devant.point) / l
		Sons.jouer("alerte_missile", 0.5)

## Arrêt d'urgence. Avec des rétrofusées, il pile. Sans elles, il se retourne et freine au moteur principal.
func freiner_d_urgence() -> bool:
	if not vivant or not conduit or lance_charge > 0.0:
		return false
	if urgence != Urgence.AUCUNE: # un second appui annule
		urgence = Urgence.AUCUNE
		return true
	if vitesse().length() < 25.0:
		return false
	_gaz_tenus = manette.y > 0.0
	if a_des_retrofusees() and retro > 0.2:
		urgence = Urgence.RETROFUSEES
		boost = 0.0
		partie.camera.secouer(5.0, position)
		Sons.jouer_ici("saut", position, 0.7)
		var u := vitesse().normalized()
		for i in 26:
			partie.effets.cube(position + u * demi_long + Effets._hasard() * demi_large, vitesse() + u * randf_range(60, 190) + Effets._hasard() * 60.0, [Color("ffffff"), Color("b4f7f5"), Color("ffe795")][i % 3], randf_range(0.3, 0.7), randf_range(1.6, 3.4))
	else:
		urgence = Urgence.RETOURNEMENT
		Sons.jouer("ordre", 0.6)
	return true

## Jets des rétrofusées, vers l'avant de la course.
func _cracher(delta: float) -> void:
	var u := vitesse().normalized()
	partie.camera.secouer(1.6, position)
	if randf() < delta * 16.0:
		Sons.jouer_ici("propulseur", position, 0.6)
	var cote := Vector3(-u.z, 0, u.x).normalized()
	for i in 5:
		var p := position + u * demi_long * randf_range(0.2, 0.8) + cote * demi_large * (0.7 if i % 2 else -0.7)
		partie.effets.cube(p, vitesse() + u * randf_range(110, 230) + Effets._hasard() * 26.0, [Color("ffffff"), Color("b4f7f5"), Color("46c8ee"), Color("ffe795")][randi() % 4], randf_range(0.15, 0.4), clampf(demi_large * 0.22, 1.6, 6.0))

## Le tir d'un obus repousse celui qui le tire.
func reculer_du_tir(arme: DonneesArme, dir: Vector3) -> void:
	if jumeau or not Physique.a_une_masse(arme) or fiche.conduite == DonneesVaisseau.Conduite.BASE:
		return
	var dv := dir * -minf(arme.degats * arme.plombs * Physique.reglages().recul / masse(), 9.0)
	vel += Vector3(dv.x, 0, dv.z)
	_vit_y += dv.y

func _afficher(delta: float) -> void:
	visible = repere or camp == JOUEUR or jumeau != null and not jumeau.pnj and not furtif
	if not visible:
		return
	_eclat = maxf(_eclat - delta * 5.0, 0.0)
	_teindre("eclat", _eclat)
	_teindre("degats", clampf(1.0 - coque / coque_max, 0.0, 1.0) * 0.55)
	_matiere.set_shader_parameter("poussee", clampf(_poussee, 0.15, 1.3))
	for f in _flammes:
		f.scale = Vector3(1, 1, maxf(f.get_meta("l") * _poussee * randf_range(0.85, 1.1) * (1.0 - 0.85 * _voile) * _moteur_de(f), 0.01))
	_fumer(delta)
	if boost > 0.0 or not furtif and (demi_long < 20.0 and _poussee > 0.6 and randf() < 0.35):
		for r in modele.reacteurs:
			partie.effets.cube(position + (r.pos as Vector3).rotated(Vector3.UP, cap), vel * 0.15, COULEUR_MOTEUR[camp].darkened(0.25), 0.55, 1.5 if boost <= 0.0 else 2.4)
	if coque < coque_max * 0.45 and randf() < delta * 14.0: # fumée et feu
		var p := position + avant() * randf_range(-0.7, 0.6) * demi_long
		partie.effets.cube(p, Effets._hasard() * 9.0 + vel * 0.75, [Color("433533"), Color("5c6b83"), Color("d9731f")][randi() % 3], 1.1, clampf(demi_large * 0.25, 1.6, 5.0))
	if _bulle:
		_flash_bouclier = maxf(_flash_bouclier - delta * 2.6, 0.0)
		_bulle.visible = _flash_bouclier > 0.01
		if _bulle.visible:
			_mat_bulle.set_shader_parameter("force", _flash_bouclier)

## Rendement du moteur qui alimente cette flamme : elle crachote, puis s'éteint.
func _moteur_de(f: Node3D) -> float:
	if not f.has_meta("organe"):
		var mieux: Armature.Organe = null
		for o in armature.de("5_moteur"):
			if mieux == null or armature._ecart(o, f.position) < armature._ecart(mieux, f.position):
				mieux = o
		f.set_meta("organe", mieux)
	var o: Armature.Organe = f.get_meta("organe")
	if o == null:
		return 1.0
	var r := o.rendement()
	return r if r >= 1.0 else (0.0 if randf() > r * 1.3 else r)

## Fumée et flammes, à la place exacte de ce qui est touché.
func _fumer(delta: float) -> void:
	for o in armature.organes:
		if o.feu > 0.0 and randf() < delta * 22.0:
			partie.effets.cube(_corps.to_global(o.centre + Vector3(randf_range(-1, 1) * o.demi.x, o.demi.y, randf_range(-1, 1) * o.demi.z)), vel * 0.8 + Effets._hasard() * 17.0,
				[Color("ffe795"), Color("f5ad38"), Color("d6731f"), Color("433533")][randi() % 4], 0.7, clampf(o.demi.x * 0.6, 1.4, 4.5))
		elif o.etat() >= 2 and o.id in ["5_moteur", "4_coeur", "7_reservoir", "9_munitions"] and randf() < delta * 5.0:
			partie.effets.cube(_corps.to_global(o.centre), vel * 0.8 + Effets._hasard() * 11.0, Color("433533") if randf() < 0.7 else Color("5c6b83"), 1.2, clampf(o.demi.x * 0.8, 1.6, 5.0))
