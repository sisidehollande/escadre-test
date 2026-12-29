## Le vaisseau descendu de l'orbite : il survole le relief et largue machines et bâtiments.
class_name Porteur
extends Machine

const VITESSE := 95.0
const ALTITUDES := Vector2(80.0, 300.0)

var altitude := 130.0       ## hauteur demandée au-dessus du sol
var hauteur_sol := 130.0    ## hauteur réelle au-dessus du sol
var but := Vector3.ZERO
var pilote := true          ## faux pendant l'arrivée et le départ
var vel := Vector3.ZERO
var _roulis := 0.0
var _repos_choc := 0.0
var _tangage := 0.0
var _flammes: Array[Node3D] = []
var armature: Armature      ## ses organes, les mêmes que dans l'espace
var repare := false         ## l'équipage répare (touche H)
var reserve: Leurres.Reserve ## leurres thermiques et paillettes
var _tourelles: Array[MeshInstance3D] = []
var _mat_tourelles: ShaderMaterial

# vol à la main : on montre une direction, le nez suit et l'aile se penche (réglages : donnees/pilotage.tres)
var gaz := 0.0              ## régime, de 0 à 1 : il reste où on le laisse
var turbo := 1.0            ## réserve, de 0 à 1
var turbo_actif := false
var veut_turbo := false
var montee := 0.0           ## Espace et Ctrl, de -1 à 1
var _pousse := 0.0          ## accélération, lissée, de -1 à 1
var allure_air := 0.0       ## vitesse le long du nez
var pique := 0.0            ## angle du nez avec l'horizon
var _taux := 0.0
var _taux_pique := 0.0
var _coup_de_gaz := 0.0     ## la molette pousse un peu vers le haut ou le bas
var vitesse_air := 200.0
var poussee_air := 100.0    ## accélération du moteur dans l'air, soute vide
var frein_retro := 0.0      ## freinage des rétrofusées dans le vide, 0 = aucune
var retro := 1.0            ## leur gaz, de 0 à 1
var urgence := false        ## arrêt d'urgence en cours
var g_subis := 0.0
var voile_g := 0.0
var masse_vide := 100.0
var _charge := 1.0
var _chute := 0.0           ## après un arrêt brutal, l'air ne porte plus : il tombe le temps que ses propulseurs reprennent
var virage_air := 50.0

func installer_vaisseau(c: Convoi, f: DonneesVaisseau, coque_part: float, pos: Vector3) -> void:
	volant = true
	convoi = c
	# une fiche de machine à partir de celle du vaisseau, pour l'interface
	fiche = DonneesMachine.new()
	fiche.nom = f.nom
	fiche.ia = "Vaisseau"
	fiche.description = "Largue machines et bâtiments autour de lui. R et A : monter et descendre."
	fiche.coque = f.coque
	fiche.energie = 100.0
	fiche.couleur = Color("d8e4e6")
	coque = f.coque * coque_part
	var reg := CameraTactique.pilotage()
	vitesse_air = minf(reg.vitesse_base + reg.vitesse_part * f.vitesse, reg.vitesse_max) / sqrt(c.trajet.densite_air) # un air épais freine davantage
	poussee_air = Physique.reglages().poussee_base + Physique.reglages().poussee_part * f.acceleration
	frein_retro = f.frein
	masse_vide = f.masse
	virage_air = deg_to_rad(minf(reg.virage_base + reg.virage_part * f.virage, reg.virage_max))
	energie = 100.0
	modele = LecteurVox.charger(f.modele)
	demi_long = modele.taille.z * 0.5
	demi_large = modele.taille.x * 0.5
	_matiere = ShaderMaterial.new()
	_matiere.shader = preload("res://shaders/voxel.gdshader")
	_corps = Node3D.new()
	add_child(_corps)
	_coque = MeshInstance3D.new()
	_coque.mesh = modele.maillage
	_coque.material_override = _matiere
	_corps.add_child(_coque)
	armature = Armature.monter(f, modele, f.coque)
	radar = RadarSol.du_porteur(self, f)
	armature.change.connect(_sur_organe)
	reserve = Leurres.Reserve.new(f.leurres, f.paillettes)
	_mat_tourelles = _matiere.duplicate()
	for i in mini(f.armes.size(), modele.tourelles.size()):
		var t := MeshInstance3D.new()
		t.mesh = LecteurVox.charger(f.armes[i].modele, true).maillage
		t.material_override = _mat_tourelles
		t.position = modele.tourelles[i]
		_corps.add_child(t)
		_tourelles.append(t)
	armes_vaisseau = f.armes
	bombes_vaisseau = f.bombes
	if Jeu.aventure and jumeau == null: # ses canons servent aussi au-dessus du sol, un poste par type d'arme
		var compte := {}
		for a in f.armes:
			compte[a.nom] = int(compte.get(a.nom, 0)) + 1
		for a in f.armes:
			if compte.has(a.nom):
				var groupe: DonneesArme = a.duplicate()
				groupe.degats *= compte[a.nom]
				groupe.set_meta("canons", compte[a.nom])
				groupe.portee = maxf(groupe.portee, 420.0) # il tire de haut
				compte.erase(a.nom)
				armer(groupe, _corps, Vector3(0, -modele.taille.y * 0.2, -demi_long * 0.4), Vector3.ZERO)
				arsenal[-1]._mesh.visible = false
				arsenal[-1].par_coup = groupe.get_meta("canons")
		var racks := {}
		for a in f.bombes: # une salve lâche une bombe par soute
			racks[a.nom] = int(racks.get(a.nom, 0)) + 1
		for a in f.bombes:
			if racks.has(a.nom):
				armer(a, _corps, Vector3(0, -modele.taille.y * 0.3, 0), Vector3.ZERO)
				arsenal[-1]._mesh.visible = false
				arsenal[-1].par_coup = racks[a.nom]
				racks.erase(a.nom)
		if not f.drones.is_empty():
			escadrille = EscadrilleSol.new()
			c.add_child(escadrille)
			escadrille.installer(self, f.drones)
			if arsenal.is_empty():
				outil = Outil.DRONES
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/flamme.gdshader")
	for r in modele.reacteurs:
		var cone := CylinderMesh.new()
		cone.top_radius = r.rayon * 0.95
		cone.bottom_radius = 0.0
		cone.height = 1.0
		cone.radial_segments = 8
		cone.cap_top = false
		var fl := MeshInstance3D.new()
		fl.mesh = cone
		fl.material_override = mat
		fl.rotation.x = -PI / 2
		fl.position.z = 0.5
		fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var s := Node3D.new()
		s.position = r.pos
		s.set_meta("l", r.rayon * 7.0)
		s.add_child(fl)
		_corps.add_child(s)
		_flammes.append(s)
	var l := SpotLight3D.new() # projecteur vers le sol
	l.rotation_degrees.x = -72.0
	l.spot_range = 420.0
	l.spot_angle = 26.0
	l.light_color = Color("cfeaff")
	l.light_energy = 26.0
	_corps.add_child(l)
	position = pos
	but = pos

func outils() -> Array[int]:
	var l := super()
	if escadrille:
		l.append(Outil.DRONES)
	return l

func vitesse_reelle() -> Vector3:
	return vel

func changer_altitude(de: float) -> void:
	if conduit:
		_coup_de_gaz = clampf(_coup_de_gaz + signf(de) * 0.35, -1.0, 1.0)
		return
	altitude = clampf(altitude + de, ALTITUDES.x, ALTITUDES.y)

func vue() -> Vector3:
	return Vector3(demi_long * 2.4 + 60.0, demi_long * 0.55 + 22.0, 0.0)

## La caméra recule et le champ s'ouvre avec la vitesse.
func cadrage() -> Dictionary:
	var e := CameraTactique.impression(vel.length())
	return {
		"recul": (demi_long * 2.2 + 54.0) * (1.0 - 0.26 * e) + _pousse * 20.0, # il prend de l'avance quand il accélère
		"hauteur": demi_long * 0.45 + 20.0,
		"garde": 9.0,
		"champ": 58.0 + 42.0 * pow(e, 1.1),
		"roulis": _roulis * 0.22,
		"tremble": (0.08 + 0.3 * float(turbo_actif)) * e * e + 0.28 * secousse_vent,
		"plongee": 0.48 if bombarde() else 0.0,
	}

## Soutes à bombes de ce type encore en état.
func soutes_en_etat(nom: String) -> int:
	return armature.de("l_bombes").filter(func(o: Armature.Organe) -> bool: return o.pv > 0.0 and o.nom.begins_with(nom)).size()

## Des bombes sont-elles prêtes à tomber ? La vue plonge alors vers le sol, pour voir où.
func bombarde() -> bool:
	return conduit and outil == Outil.ARME and arme_sol != null and is_instance_valid(arme_sol) and arme_sol.arme.largage and arme_sol.arme.type != DonneesArme.Type.MISSILE

func en_stationnaire() -> bool:
	return allure_air < CameraTactique.pilotage().stationnaire

func destination() -> Vector3:
	return but

func arreter() -> void:
	but = position

func sante() -> float:
	var p := coque / fiche.coque
	for o in armature.organes:
		p = minf(p, 0.4 + 0.6 * o.part())
	return p

# ------------------------------------------------------------------ organes
## Remet les dégâts reçus dans l'espace, ou ceux du dernier passage.
func reprendre_organes(d: Dictionary) -> void:
	armature.lire(d)
	armature.marquer(_matiere)

## Plus assez de poussée pour tenir en l'air.
func en_panne() -> bool:
	return armature.rendement("5_moteur") * armature.rendement("4_coeur") < 0.12

func _sur_organe(o: Armature.Organe, avant: int, _choc: bool) -> void:
	armature.marquer(_matiere)
	if o.tourelle >= 0 and o.tourelle < _tourelles.size():
		_tourelles[o.tourelle].rotation.x = -0.45 if o.pv <= 0.0 else 0.0
	if o.etat() < 3 or avant == 3:
		return
	var ou := _corps.to_global(o.centre)
	convoi.effets.etincelles(ou, Color("ffe795"), 12, 80.0, 0.6, 2.2)
	for i in 10:
		convoi.effets.cube(ou, vel * 0.3 + Effets._hasard() * randf_range(25, 70) + Vector3.UP * 20.0, modele.couleurs[randi() % modele.couleurs.size()] if modele.couleurs.size() > 0 else Color("5c6b83"), randf_range(0.7, 1.5), randf_range(1.4, 4.0))
	convoi.message.emit("%s : hors service" % o.nom, Jeu.ENNEMI)
	if o.id in ["5_moteur", "4_coeur"] and en_panne():
		convoi.message.emit(Touches.texte("Plus de poussée : il se pose. Touche {reparer} pour réparer"), Jeu.ENNEMI)
	Sons.jouer("alerte", 0.35)

## Touche H.
func basculer_reparation() -> void:
	if repare:
		repare = false
		armature.arreter_reparation()
	elif armature.a_reparer(_moyens()) == null:
		convoi.message.emit("Rien à réparer ici. Le port fera le reste" if not armature.soucis().is_empty() else "Tout marche à bord", Jeu.TEXTE_DOUX)
		Sons.jouer("refus", 0.5)
	else:
		repare = true
		Sons.jouer("ordre", 0.6)

func _moyens() -> float:
	var r := Armature.reglages()
	return r.avec_ferraille if Jeu.aventure and int(Profil.cale.get("5_ferraille", 0)) > 0 else r.sans_ferraille

func peut_reparer() -> bool:
	return vel.length() < Armature.reglages().vitesse_max or armature.en_feu()

func _soigner(delta: float) -> void:
	if armature.en_feu():
		coque = maxf(coque - armature.bruler(delta) * fiche.coque, minf(coque, fiche.coque * 0.08))
	for o in armature.organes:
		if o.feu > 0.0 and randf() < delta * 22.0 or o.etat() >= 2 and o.id in ["5_moteur", "4_coeur", "7_reservoir"] and randf() < delta * 5.0:
			convoi.effets.cube(_corps.to_global(o.centre + Vector3(0, o.demi.y, 0)), vel * 0.3 + Vector3.UP * 16.0 + Effets._hasard() * 7.0 + convoi.vent * 0.2,
				[Color("ffe795"), Color("f5ad38"), Color("d6731f")][randi() % 3] if o.feu > 0.0 else Color("433533"), 1.0, clampf(o.demi.x, 1.8, 6.0))
	if not repare or not peut_reparer():
		return
	var jusque := _moyens()
	if armature.a_reparer(jusque) == null:
		repare = false
		armature.arreter_reparation()
		convoi.message.emit("Réparations finies", Jeu.VERT)
		return
	var feu := armature.reparation != null and armature.reparation.feu > 0.0
	var o := armature.travailler(delta, jusque)
	if armature.reparation and randf() < delta * 10.0:
		convoi.effets.etincelles(_corps.to_global(armature.reparation.centre + Vector3(0, armature.reparation.demi.y, 0)), Color("ffe795"), 2, 28.0, 0.3, 1.3)
	if o:
		if not feu and jusque > Armature.reglages().sans_ferraille + 0.01:
			Profil.retirer("5_ferraille", 1)
		convoi.message.emit("Feu éteint" if feu else "%s réparé" % o.nom, Jeu.VERT)
		Sons.jouer("achat", 0.5)

func capacite_prete() -> bool:
	return false

func utiliser_capacite() -> bool:
	return false

## Lâche une salve de leurres (touches A et W).
func lacher_leurres(genre: int) -> bool:
	if not vivant or not reserve.prendre(genre):
		return false
	(convoi as Surface).tirs.leurres.lacher(self, genre, position, vel, -avant(), demi_large)
	Reseau.sol.leurres_partis(self, genre)
	return true

var _reflexe := 0.0
## Sans pilote aux commandes, l'équipage lâche les leurres lui-même.
func _se_proteger(delta: float) -> void:
	_reflexe -= delta
	if conduit or _reflexe > 0.0 or not convoi is Surface:
		return
	_reflexe = 0.5
	for t in (convoi as Surface).tirs.menaces(self):
		if t.pos.distance_to(position) < Leurres.reglages().reflexe and randf() < Leurres.reglages().adresse:
			lacher_leurres(Leurres.Genre.FUSEES if Leurres.reglages().chance_fusee[t.arme.guidage] > 0.3 else Leurres.Genre.PAILLETTES)

## Un missile l'a touché : des organes cassent. Il peut tomber en panne et se poser. Le missile seul ne l'achève pas, le sol si.
func blesser(d: float, ou: Vector3) -> void:
	if jumeau:
		super(d, ou)
		return
	if not vivant or not pilote:
		return
	armature.souffler(_corps.to_local(ou), demi_long * 0.55, d * Armature.reglages().missile_au_sol)
	coque = maxf(coque - d, minf(coque, fiche.coque * 0.08))
	_eclat = 0.6
	convoi.effets.etincelles(ou, Color("f5ad38"), 12, 60.0, 0.5, 2.2)
	if conduit:
		convoi.camera.secouer(6.0, position)

## Le souffle d'une bombe : il dérive, se couche et pique du nez, puis reprend sa route.
func bousculer(dv: Vector3) -> void:
	if conduit and not en_panne():
		_souffle += dv * 1.8 # l'air le retient aussitôt : il n'en garde qu'une part
	else:
		vel += dv
	var cote := dv.dot(Vector3(cos(cap), 0, -sin(cap)))
	_roulis -= clampf(cote * 0.009, -1.0, 1.0)
	if conduit:
		pique = clampf(pique + clampf(dv.y * 0.003, -0.35, 0.35), -1.45, 1.45)
		cap = wrapf(cap - clampf(cote * 0.002, -0.3, 0.3), -PI, PI)

## Le tir d'un autre joueur : lui peut l'achever.
func abattre(d: float, ou: Vector3) -> void:
	if not vivant or not pilote:
		return
	var reste := coque - d
	blesser(d, ou)
	if reste <= 0.0:
		_mourir()

func etat_partage() -> Jumeau.Etat:
	var e := super()
	e.vel = vel
	e.tangage = _tangage + rotation.x
	e.roulis = _roulis
	e.poussee = clampf(vel.length() / VITESSE, 0.25, 1.5) if not conduit else 0.3 + gaz + 0.9 * float(turbo_actif)
	if turbo_actif:
		e.drapeaux |= Jumeau.Drapeau.TURBO
	if not pilote:
		e.drapeaux |= Jumeau.Drapeau.INTOUCHABLE
	if is_instance_valid(escadrille):
		for i in mini(escadrille.drones.size(), 24):
			if escadrille.drones[i].vivant:
				e.drones.append([i, escadrille.drones[i].position])
	return e

func _suivre_de_loin(delta: float) -> void:
	var e := _lire_jumeau()
	if e == null:
		return
	vel = e.vel
	_tangage = e.tangage
	_roulis = e.roulis
	turbo_actif = e.drapeaux & Jumeau.Drapeau.TURBO != 0
	pilote = e.drapeaux & Jumeau.Drapeau.INTOUCHABLE == 0
	hauteur_sol = position.y - convoi.relief.hauteur(position.x, position.z)
	rotation = Vector3(0, cap, 0)
	_corps.basis = Basis(Vector3.RIGHT, _tangage) * Basis(Vector3.BACK, _roulis)
	for f in _flammes:
		f.scale = Vector3(1, 1, maxf(f.get_meta("l") * e.poussee * randf_range(0.85, 1.1), 0.01))
	if hauteur_sol < 200.0 and randf() < delta * 12.0:
		var p := position + Vector3(randf_range(-40, 40), 0, randf_range(-40, 40))
		p.y = convoi.relief.hauteur(p.x, p.z) + 3.0
		convoi.effets.cube(p, Vector3(randf() - 0.5, 0.35, randf() - 0.5) * 34.0, convoi.trajet.sol_2, 0.9, 2.2)
	_montrer_drones(e, delta)

func _montrer_drones(e: Jumeau.Etat, delta: float) -> void:
	var f := jumeau.fiche.drones
	while jumeau.drones.size() < f.size():
		var d := DroneDistant.new()
		convoi.add_child(d)
		d.installer(jumeau, jumeau.drones.size(), Escadrille.fiche(f[jumeau.drones.size()]))
		d.visible = false
		jumeau.drones.append(d)
	for d in jumeau.drones:
		var vu := false
		for x in e.drones:
			if x[0] == d.k:
				d.placer(x[1], delta)
				vu = true
		d.visible = vu

## Contact avec le sol. Les dégâts dépendent de la vitesse, de l'angle et de l'assiette (réglages : donnees/collisions.tres).
## Se poser en douceur ne casse rien. Piquer droit dans le sol détruit le vaisseau.
func _toucher_le_sol(delta: float) -> void:
	_repos_choc = maxf(_repos_choc - delta, 0.0)
	var bas := modele.taille.y * 0.5 + 3.0
	if hauteur_sol >= bas:
		return
	position.y += bas - hauteur_sol
	hauteur_sol = bas
	if not conduit:
		return
	var n := _normale_du_sol()
	var assiette := _corps.global_basis.orthonormalized().y.dot(n)
	var d := Chocs.ecrasement(vel, n, assiette)
	var droit := maxf(-vel.dot(n), 0.0)
	vitesse_choc = vel.length()
	vel += n * droit # le sol arrête la chute, et le frottement freine
	var frein := exp(-1.4 * delta) if vel.length() > 15.0 else 1.0
	if _repos_choc > 0.0 or d < 0.002:
		vel *= frein
		allure_air = minf(allure_air, maxf(vel.length(), 20.0))
		return
	_repos_choc = 0.4
	vel = (vel + n * minf(droit * Chocs.reglages().rebond, 30.0)) * (1.0 - 0.5 * d)
	allure_air = minf(allure_air, vel.length())
	pique = maxf(pique, 0.06)
	convoi.camera.secouer(clampf(2.0 + d * 16.0, 2.0, 12.0), position)
	Sons.jouer_ici("collision", position, clampf(0.35 + d * 1.5, 0.0, 0.9))
	Chocs.gerbe(convoi.effets, position + avant() * demi_long * 0.5 - n * modele.taille.y * 0.4, 0.2 + d, vel, modele.couleurs)
	_eclat = 0.6
	var l := (_corps.global_basis.orthonormalized().inverse() * -n) * modele.taille * 0.5 # le côté qui a tapé
	if assiette < 0.95 or d > 0.3:
		l += Vector3(0, 0, -demi_long * 0.35)
	armature.choquer(l, d)
	coque -= fiche.coque * d
	convoi.interface.annoncer_choc(maxf(d, 0.01), position)
	if coque <= 0.0:
		_mourir()

## Vitesse du dernier choc, pour le compte rendu.
var vitesse_choc := 0.0

## Écrasé : il n'en reste rien. La suite est dans surface.gd.
func _mourir() -> void:
	if not vivant:
		return
	vivant = false
	pilote = false
	coque = 0.0
	var fx := convoi.effets
	fx.explosion(position, maxf(demi_long, demi_large), modele.couleurs, vel * 0.3)
	for i in 5:
		var q := position + Vector3(randf_range(-1, 1) * demi_long, randf_range(0, 12), randf_range(-1, 1) * demi_long) * 0.8
		get_tree().create_timer(0.12 + i * 0.16, false).timeout.connect(fx.explosion.bind(q, demi_long * 0.45, modele.couleurs, Vector3.ZERO))
	for i in 40: # colonne de fumée
		fx.cube(position + Effets._hasard() * demi_long * 0.7, Vector3.UP * randf_range(12, 60) + convoi.vent * 0.15 + Effets._hasard() * 10.0, [Color("433533"), Color("282126"), Color("d6731f")][randi() % 3], randf_range(1.4, 2.6), randf_range(4.0, 9.0))
	Sons.jouer_ici("explosion_grosse", position, 0.9)
	convoi.camera.secouer(12.0, position)
	visible = false
	if convoi is Surface:
		(convoi as Surface).perdre_porteur()

## Direction du sol sous le vaisseau. Devant une falaise, c'est la paroi qui compte : on garde la pente la plus dure à encaisser.
func _normale_du_sol() -> Vector3:
	var r := convoi.relief
	var p := position
	var mieux := Vector3.UP
	for e: float in [12.0, 26.0]:
		var n := Vector3(r.hauteur(p.x - e, p.z) - r.hauteur(p.x + e, p.z), 2.0 * e, r.hauteur(p.x, p.z - e) - r.hauteur(p.x, p.z + e)).normalized()
		if mieux == Vector3.UP or vel.dot(n) < vel.dot(mieux):
			mieux = n
	return mieux

## Secondes avant un choc grave si rien ne change. INF = aucun danger.
var impact_dans := INF
var _guet := 0.0

func _guetter_le_sol(delta: float) -> void:
	_guet -= delta
	if _guet > 0.0:
		return
	_guet = 0.1
	impact_dans = INF
	var bas := modele.taille.y * 0.5 + 3.0
	for i in range(1, 11):
		var q: Vector3 = position + vel * i * 0.22
		if convoi.relief.hauteur(q.x, q.z) + bas > q.y:
			var ici := position
			position = q
			var d := Chocs.ecrasement(vel, _normale_du_sol(), 0.9)
			position = ici
			if d > 0.2 or d * fiche.coque >= coque:
				impact_dans = i * 0.22
				Sons.jouer("alerte_missile", 0.6)
				_guet = 0.22
			return

## Le vent : il emporte le vaisseau, tourne son nez, et ses rafales le secouent. Un petit vaisseau en souffre plus qu'un gros.
var _souffle := Vector3.ZERO    ## vitesse que le vent donne au vaisseau
var secousse_vent := 0.0        ## de 0 à 1, pour la caméra

func _subir_le_vent(delta: float, lent: float) -> void:
	var reg := CameraTactique.pilotage()
	var bas := modele.taille.y * 0.5 + 3.0
	var dir := Vector3(convoi.vent.x, 0, convoi.vent.z).normalized()
	var force := convoi.vitesse_vent() / reg.kmh
	# au fond d'un canyon on est à l'abri, posé au sol on ne bouge pas
	var prise := lerpf(lerpf(0.25, 1.0, convoi.relief.exposition(position)), 1.0, clampf(hauteur_sol / 150.0, 0.0, 1.0))
	if hauteur_sol < bas + 1.0 and allure_air < 25.0:
		prise = 0.0
	_souffle = _souffle.lerp(dir * force * prise * reg.vent_derive * minf(sqrt(convoi.trajet.densite_air), 1.1) * (1.0 - reg.vent_tenue * lent), 1.0 - exp(-1.2 * delta))
	var legerete := clampf(pow(28.0 / demi_long, 0.6), 0.3, 1.3)
	var i := clampf(sqrt(force / 150.0), 0.0, 1.0) * prise * legerete * reg.vent_rafales
	secousse_vent = i
	var t := convoi.temps
	var a := (sin(t * 1.7) + 0.6 * sin(t * 4.3 + 1.0) + 0.4 * sin(t * 9.1)) * 0.5
	var b := (sin(t * 2.3 + 2.0) + 0.6 * sin(t * 5.1) + 0.4 * sin(t * 8.3 + 1.0)) * 0.5
	var c := (sin(t * 1.3 + 4.0) + 0.6 * sin(t * 3.7 + 2.0) + 0.4 * sin(t * 7.7)) * 0.5
	var travers := dir.dot(Vector3(cos(cap), 0, -sin(cap)))
	cap = wrapf(cap + (a * 0.55 + travers * 0.22) * i * delta, -PI, PI) # comme une girouette, le nez se tourne face au vent
	pique = clampf(pique + b * 0.45 * i * (1.0 - lent * 0.7) * delta, -1.45, 1.45)
	_roulis += (c * 1.1 - travers * 0.3) * i * delta
	_souffle.y = lerpf(_souffle.y, b * 30.0 * i, 1.0 - exp(-2.5 * delta))

## Vol à la main. Le viseur montre où aller, le vaisseau s'incline et tourne à son rythme, et garde sa vitesse.
## Sans vitesse, il tient en l'air tout seul : Espace et Ctrl le montent et le descendent.
func _voler(delta: float) -> void:
	var reg := CameraTactique.pilotage()
	var rel := convoi.relief
	but = position
	gaz = move_toward(gaz, 1.0 if manette.y > 0.0 else 0.0, delta / reg.duree_gaz * absf(manette.y))
	if en_panne():
		_tomber(delta)
		return
	var force := armature.poussee()
	var veut := veut_turbo and gaz > 0.2 and turbo > (0.0 if turbo_actif else 0.15)
	if veut and not turbo_actif:
		Sons.jouer_ici("saut", position, 0.5)
		convoi.camera.secouer(2.0, position)
	turbo_actif = veut
	turbo = clampf(turbo + (-delta / reg.duree_turbo if turbo_actif else delta / reg.recharge_turbo), 0.0, 1.0)
	var part := clampf(allure_air / vitesse_air, 0.0, 1.6)
	if urgence and (manette.y > 0.0 and not _gaz_tenus or allure_air < 12.0):
		urgence = false
	if manette.y <= 0.0:
		_gaz_tenus = false
	if urgence:
		gaz = 0.0
	# cap : le nez court après le viseur
	var taux := virage_air * lerpf(1.25, 0.85, minf(part, 1.0)) * armature.agilite()
	var ecart := angle_difference(cap, visee)
	_taux = move_toward(_taux, clampf(ecart * 2.8, -taux, taux), taux * 3.0 * delta)
	cap = wrapf(cap + _taux * delta - deg_to_rad(Armature.reglages().embardee) * armature.desequilibre() * gaz * delta, -PI, PI)
	# tangage : à l'arrêt, il reste à plat
	var elan := smoothstep(reg.stationnaire * 0.5, reg.stationnaire * 2.0, allure_air)
	var veut_pique := visee_haut * elan
	var ici := rel.hauteur(position.x, position.z)
	hauteur_sol = position.y - ici
	if hauteur_sol > reg.plafond - 80.0:
		veut_pique = minf(veut_pique, clampf((reg.plafond - hauteur_sol) / 120.0, -0.5, 1.2))
	if reg.aide_sol and visee_haut > -0.22: # viser le sol, c'est vouloir y aller
		var bas := modele.taille.y * 0.5 + 16.0
		for t in [0.3, 0.6, 0.95, 1.35, 1.8]:
			var q: Vector3 = position + vel * t
			var manque: float = rel.hauteur(q.x, q.z) + bas - q.y
			if manque > 0.0:
				veut_pique = maxf(veut_pique, clampf(manque / 38.0, 0.0, 1.1) * elan * smoothstep(-0.22, -0.06, visee_haut))
	_taux_pique = move_toward(_taux_pique, clampf((veut_pique - pique) * 3.2, -taux * 0.9, taux * 0.9), taux * 4.0 * delta)
	pique = clampf(pique + _taux_pique * delta, -1.45, 1.45)
	var nez := CameraTactique._dir(cap, pique)
	# vitesse : elle monte en piqué, elle baisse en chandelle
	var ph := Physique.reglages()
	var g := Physique.pesanteur(convoi.trajet)
	var avant_v := vel
	var avant_ := allure_air
	# la poussée fait avancer, l'air résiste avec le carré de la vitesse, le poids tire vers le bas : l'équilibre donne la vitesse
	_t_charge -= delta
	if _t_charge <= 0.0:
		_t_charge = 0.5
		_charge = Physique.part_chargee(masse_vide, Profil.charge()) if Jeu.aventure else 1.0
	var moteur := poussee_air * _charge
	var turbo_ := reg.turbo * reg.turbo if turbo_actif else 1.0
	var allure_ := allure_air / vitesse_air
	var air := poussee_air * allure_ * allure_
	var freine := manette.y < 0.0 or urgence
	if freine:
		air = air * ph.aerofreins + poussee_air * 0.55
	elif gaz < 0.05:
		air += 14.0 # ses propulseurs finissent de l'arrêter
	allure_air += (moteur * force * gaz * turbo_ - sin(pique) * g) * delta
	allure_air = maxf(allure_air - air * delta, 0.0)
	_freiner(delta, ph)
	_pousse = lerpf(_pousse, clampf((allure_air - avant_) / maxf(delta, 0.001) / reg.acceleration, -1.0, 1.6), 1.0 - exp(-4.0 * delta))
	var porte := nez * allure_air
	_coup_de_gaz = move_toward(_coup_de_gaz, 0.0, delta * 1.4)
	var lent := 1.0 - elan
	var droite := Vector3(cos(cap), 0, -sin(cap))
	porte += Vector3.UP * clampf(montee + _coup_de_gaz, -1.0, 1.0) * reg.montee_stationnaire * lerpf(0.5, 1.0, lent) + droite * manette.x * 45.0
	if lent > 0.5 and porte.y < 0.0: # en stationnaire, il ralentit tout seul avant de toucher
		porte.y = maxf(porte.y, -8.0 - maxf(hauteur_sol - modele.taille.y * 0.5 - 3.0, 0.0) * 0.8)
	if _chute > 0.0:
		porte.y -= g * _chute
		_chute = maxf(_chute - delta * 0.7, 0.0)
	_subir_le_vent(delta, lent)
	vel = vel.lerp(porte + _souffle, 1.0 - exp(-reg.adherence * lerpf(0.75, 1.0, _charge) * delta))
	g_subis = lerpf(g_subis, ((vel - avant_v) / maxf(delta, 0.001) / ph.g + Vector3.UP * convoi.trajet.gravite).length(), 1.0 - exp(-6.0 * delta))
	voile_g = Physique.voiler(voile_g, g_subis, delta)
	_guetter_le_sol(delta)
	position += vel * delta
	position.x = clampf(position.x, -rel.demi.x + 60.0, rel.demi.x - 60.0)
	position.z = clampf(position.z, -rel.demi.y + 60.0, rel.demi.y - 60.0)
	hauteur_sol = position.y - rel.hauteur(position.x, position.z)
	if hauteur_sol > reg.plafond:
		position.y -= (hauteur_sol - reg.plafond) * minf(delta * 3.0, 1.0)
	altitude = clampf(hauteur_sol, ALTITUDES.x, ALTITUDES.y) # il y restera quand on rendra les commandes
	_toucher_le_sol(delta)
	if not vivant:
		return
	var penche := deg_to_rad(reg.roulis_max)
	var veut_roulis := clampf(_taux / maxf(virage_air, 0.1) * lerpf(0.25, 1.0, minf(part, 1.0)) - manette.x * 0.25, -1.0, 1.0) * penche
	_roulis = lerpf(_roulis, veut_roulis, 1.0 - exp(-4.5 * delta))
	_tangage = lerpf(_tangage, pique + (0.0 if elan > 0.5 else -0.06 * gaz), 1.0 - exp(-12.0 * delta))
	rotation = Vector3(0, cap, 0)
	_corps.basis = Basis(Vector3.RIGHT, _tangage) * Basis(Vector3.BACK, _roulis)
	if part > 0.7 and randf() < delta * 60.0: # filets d'air au bout des ailes
		for c in [-1.0, 1.0]:
			convoi.effets.cube(_corps.to_global(Vector3(c * demi_large * 0.95, 0, demi_long * 0.3)), vel * 0.1, Color(0.85, 0.95, 1.0), 0.35, 0.9)
	_effets_de_vitesse(delta)
	if turbo_actif:
		for f in _flammes:
			convoi.effets.cube(f.global_position, -nez * 40.0 + Effets._hasard() * 8.0, [Color("ffe795"), Color("f5ad38"), Color("46c8ee")][randi() % 3], 0.3, 2.6)

var _gaz_tenus := false
var _t_charge := 0.0

## Rétrofusées, si l'arrêt d'urgence est demandé : l'air les étouffe, elles freinent bien moins que dans l'espace.
func _freiner(delta: float, ph: DonneesPhysique) -> void:
	if not urgence or not a_des_retrofusees() or retro <= 0.0:
		retro = minf(retro + delta / ph.retro_recharge, 1.0)
		return
	var avant_ := allure_air
	allure_air = maxf(allure_air - frein_retro * _charge * ph.retro_dans_l_air * delta, 0.0)
	retro -= delta / ph.retro_duree
	if avant_ > CameraTactique.pilotage().stationnaire and allure_air <= CameraTactique.pilotage().stationnaire: # plus de vitesse, plus de portance
		_chute = 1.0
	convoi.camera.secouer(1.6, position)
	var u := vel.normalized()
	if randf() < delta * 16.0:
		Sons.jouer_ici("propulseur", position, 0.6)
	for i in 4:
		convoi.effets.cube(_corps.to_global(Vector3((0.7 if i % 2 else -0.7) * demi_large, 0, -demi_long * randf_range(0.2, 0.8))), vel + u * randf_range(80, 170) + Effets._hasard() * 26.0, [Color("ffffff"), Color("b4f7f5"), Color("ffe795")][randi() % 3], randf_range(0.15, 0.4), clampf(demi_large * 0.22, 1.6, 5.0))

func a_des_retrofusees() -> bool:
	return frein_retro > 0.0 and not armature.genre_mort(DonneesModule.Genre.FREIN)

## Arrêt d'urgence : aérofreins sortis, et rétrofusées s'il en a.
func freiner_d_urgence() -> bool:
	if not vivant or not conduit or en_panne():
		return false
	if urgence:
		urgence = false
		return true
	if allure_air < 40.0:
		return false
	urgence = true
	_gaz_tenus = manette.y > 0.0
	turbo_actif = false
	convoi.camera.secouer(4.0, position)
	Sons.jouer_ici("saut" if a_des_retrofusees() and retro > 0.2 else "propulseur", position, 0.6)
	return true

## Moteur qui monte dans les tours, et sillage de poussière quand il passe bas et vite.
func _effets_de_vitesse(delta: float) -> void:
	var e := CameraTactique.impression(vel.length())
	Sons.moteur(0.12 + 0.4 * e, 0.45 + 0.95 * e + 0.2 * float(turbo_actif))
	var pres := 1.0 - clampf((hauteur_sol - 20.0) / 110.0, 0.0, 1.0)
	if pres <= 0.0 or e < 0.2:
		return
	var cote := Vector3(cos(cap), 0, -sin(cap))
	for c in [-1.0, 1.0]:
		if randf() < delta * 60.0 * e * pres:
			var p: Vector3 = position + cote * c * demi_large * randf_range(0.2, 0.9) - avant() * demi_long * randf_range(0.0, 1.2)
			p.y = convoi.relief.hauteur(p.x, p.z) + 2.0
			convoi.effets.cube(p, cote * c * randf_range(20, 60) + Vector3.UP * randf_range(14, 46) * pres + vel * 0.15, convoi.trajet.sol_3 if randf() < 0.6 else convoi.trajet.sol_2, randf_range(0.6, 1.1), randf_range(2.0, 5.0))

## Sans moteur, les propulseurs de secours freinent la chute. Il se pose là où il est, et l'équipage répare.
func _tomber(delta: float) -> void:
	turbo_actif = false
	gaz = 0.0
	but = position
	allure_air = move_toward(allure_air, 0.0, 30.0 * delta)
	var sol := convoi.relief.hauteur(position.x, position.z) + modele.taille.y * 0.5 + 3.0
	var pose := position.y < sol + 1.5
	var glisse := Vector3(vel.x, 0, vel.z) * exp(-(4.0 if pose else 0.5) * delta)
	vel = Vector3(glisse.x, 0.0 if pose else move_toward(vel.y, -Armature.reglages().descente_en_panne, 40.0 * delta), glisse.z)
	position += vel * delta
	hauteur_sol = position.y - convoi.relief.hauteur(position.x, position.z)
	_toucher_le_sol(delta)
	if not vivant:
		return
	altitude = ALTITUDES.x
	pique = move_toward(pique, 0.0, delta)
	_roulis = lerpf(_roulis, 0.12 if pose else sin(convoi.temps * 1.3) * 0.2, 1.0 - exp(-2.0 * delta))
	_tangage = lerpf(_tangage, -0.05, 1.0 - exp(-2.0 * delta))
	rotation = Vector3(0, cap, 0)
	_corps.basis = Basis(Vector3.RIGHT, _tangage) * Basis(Vector3.BACK, _roulis)

## Vol automatique : il va où on l'envoie en restant à la même hauteur au-dessus du relief.
func _suivre_le_but(delta: float) -> void:
	if en_panne():
		_tomber(delta)
		return
	var d := Vector3(but.x - position.x, 0, but.z - position.z)
	var veut := Vector3.ZERO
	if d.length() > 12.0:
		var vise := atan2(-d.x, -d.z)
		var ecart := angle_difference(cap, vise)
		var tourne := clampf(ecart * 2.0, -0.9, 0.9)
		cap = wrapf(cap + tourne * delta, -PI, PI)
		_roulis = lerpf(_roulis, tourne * 0.5, 1.0 - exp(-3.0 * delta))
		veut = avant() * minf(VITESSE * armature.poussee(), d.length() * 0.7) * maxf(cos(ecart), 0.15)
	else:
		_roulis = lerpf(_roulis, 0.0, 1.0 - exp(-3.0 * delta))
	vel = Vector3(vel.x, 0, vel.z).move_toward(veut, 60.0 * delta)
	allure_air = vel.length()
	gaz = 0.0
	pique = 0.0
	turbo_actif = false
	position.x += vel.x * delta
	position.z += vel.z * delta
	# il regarde devant lui pour passer au-dessus des montagnes
	var sol := convoi.relief.hauteur(position.x, position.z)
	for k in [60.0, 130.0]:
		var q: Vector3 = position + avant() * k
		sol = maxf(sol, convoi.relief.hauteur(q.x, q.z))
	var y := sol + altitude + sin(convoi.temps * 0.9) * 2.5
	var dy := clampf((y - position.y) * 1.1, -45.0, 60.0)
	position.y += dy * delta
	hauteur_sol = position.y - convoi.relief.hauteur(position.x, position.z)
	_toucher_le_sol(delta)
	_tangage = lerpf(_tangage, clampf(dy / 160.0, -0.3, 0.3), 1.0 - exp(-3.0 * delta))
	rotation = Vector3(0, cap, 0)
	_corps.basis = Basis(Vector3.RIGHT, _tangage) * Basis(Vector3.BACK, _roulis)

func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_eclat = maxf(_eclat - delta * 3.0, 0.0)
	for m in [_matiere, _mat_tourelles]:
		m.set_shader_parameter("eclat", _eclat)
		m.set_shader_parameter("degats", clampf(1.0 - coque / fiche.coque, 0.0, 1.0) * 0.55)
	if jumeau:
		_suivre_de_loin(delta)
		return
	exposition = clampf((300.0 - altitude) / 160.0, 0.0, 1.0) # plus haut, il sort de la tempête
	var pousse := clampf(vel.length() / VITESSE, 0.25, 1.5) if not conduit else 0.3 + gaz + 0.9 * float(turbo_actif)
	for f in _flammes:
		f.scale = Vector3(1, 1, maxf(f.get_meta("l") * pousse * randf_range(0.85, 1.1) * _moteur_de(f), 0.01))
	if not pilote:
		return
	reserve.avancer(delta)
	_se_proteger(delta)
	_soigner(delta)
	_faire_feu(delta)
	if conduit:
		_voler(delta)
		if not vivant:
			return
	else:
		impact_dans = INF
		_suivre_le_but(delta)
	if convoi.blizzard > 0.5 and exposition > 0.7:
		coque = maxf(coque - fiche.coque * 0.006 * delta, fiche.coque * 0.1) # secoué, jamais détruit
		if randf() < delta * 2.0:
			_eclat = 0.3
		convoi.parler(self, "porteur_vent", {}, 25.0)
	if randf() < delta * 12.0: # neige soulevée par les réacteurs
		var p := position + Vector3(randf_range(-40, 40), 0, randf_range(-40, 40))
		p.y = convoi.relief.hauteur(p.x, p.z) + 3.0
		if hauteur_sol < 200.0:
			convoi.effets.cube(p, Vector3(randf() - 0.5, 0.35, randf() - 0.5) * 34.0, convoi.trajet.sol_2, 0.9, 2.2)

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

## Part des canons de ce type qui marchent encore.
func canons_valides(nom: String) -> float:
	var t := 0
	var n := 0.0
	for o in armature.de("a_canon"):
		if o.tourelle >= 0 and o.tourelle < armes_vaisseau.size() and armes_vaisseau[o.tourelle].nom == nom:
			t += 1
			n += o.rendement()
	return n / t if t > 0 else 1.0

## Un poste dont tous les canons sont morts ne tire plus. Les autres rechargent plus lentement.
func _faire_feu(delta: float) -> void:
	var a := arme_sol
	var part := canons_valides(a.arme.nom) if a and is_instance_valid(a) else 1.0
	if part <= 0.0:
		if gachette_tenue():
			_dit_canon -= delta
			if _dit_canon <= 0.0:
				_dit_canon = 3.0
				convoi.message.emit(Touches.texte("%s hors service : répare ({reparer})") % a.arme.nom, Jeu.ENNEMI)
		return
	super(delta * part * armature.courant())

var armes_vaisseau: Array[DonneesArme] = []
var bombes_vaisseau: Array = []
var _dit_canon := 0.0

func gachette_tenue() -> bool:
	return conduit and veut_agir
