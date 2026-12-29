## Un mécha minier, avec un pilote humain à bord.
## Il obéit aux clics comme les autres machines, ou se conduit directement (touche V).
class_name Mecha
extends Machine

enum Tache { RIEN, MINER, LIVRER, REFUGE }

const CUISSE := 15.0       ## longueur des os de la jambe
const TIBIA := 17.0
const HANCHE := 24.0       ## hauteur du bassin au repos
const PORTEE_FORET := 46.0
const MARCHE_MAX := 13.0   ## hauteur franchie d'un pas

var pilote := "Pilote"
var fiche_origine: DonneesMachine
var soute := 0.0
var carburant := 1.0       ## propulseurs, de 0 à 1
var au_sol := true
var tache := Tache.RIEN
var minerai: Dictionary = {}
var fore := false          ## la foreuse mord vraiment

var _vit := Vector3.ZERO
var _vy := 0.0
var _phase := 0.0
var _torse: Node3D
var _hanche: Node3D
var soute_filon := 0.0 ## part de cristal dans la soute
var jet := 0.0         ## temps avant de pouvoir jeter le bloc suivant dans la benne
var _arrache := 0.0    ## minerai détaché, pas encore tombé
var _en_main := {}     ## bloc que le bras ramène : {noeud, n, cristal, de}
var _t_main := 0.0
var _plie := 0.0       ## 1 = le bras gauche est au sol
var _hotte: Node3D
var _tas: MeshInstance3D
var _jambes: Array[Dictionary] = []
var _foret: Node3D
var _bras: Array[Node3D] = []
var _recul_bras := 0.0
var _lampe: SpotLight3D
var _son_forage := 0.0
var _attente := 0.0
var _pas := -1

func installer(c: Convoi, f: DonneesMachine, pos: Vector3, angle: float) -> void:
	convoi = c
	fiche_origine = f
	fiche = f.duplicate() # chaque mécha porte le nom de son pilote
	var noms: Array = c._repliques.get("pilotes", ["Pilote"])
	var pris := c.machines.map(func(m: Machine) -> String: return m.fiche.ia)
	for essai in 30:
		pilote = noms[randi() % noms.size()]
		if not pilote in pris:
			break
	fiche.ia = pilote
	coque = f.coque
	energie = f.energie
	cap = angle
	visee = angle
	modele = LecteurVox.charger(f.modele)
	demi_long = 20.0
	demi_large = 17.0
	_matiere = ShaderMaterial.new()
	_matiere.shader = preload("res://shaders/voxel.gdshader")
	_corps = Node3D.new()
	add_child(_corps)
	_hanche = _piece("", _corps)
	_torse = Node3D.new()
	_hanche.add_child(_torse)
	var t := _piece(f.modele, _torse)
	t.position.y = modele.taille.y * 0.42 + 1.0
	for cote in [1, -1]:
		var b := Node3D.new()
		b.position = Vector3(cote * (modele.taille.x * 0.5 + 1.5), modele.taille.y * 0.52, -1.0)
		_torse.add_child(b)
		var chemin := f.bras_droit if cote == 1 else f.bras_gauche
		var p := _piece(chemin, b)
		p.position.z = -LecteurVox.charger(chemin).taille.z * 0.5 + 4.0
		_bras.append(b)
		if chemin.contains("foreuse"):
			_foret = _piece("res://modeles/mecha_foret.vox", b)
			_foret.position.z = p.position.z - LecteurVox.charger(chemin).taille.z * 0.5 - 9.0
		_jambes.append({"cote": cote, "cuisse": _piece("res://modeles/mecha_cuisse.vox", _corps), "tibia": _piece("res://modeles/mecha_tibia.vox", _corps), "pied": _piece("res://modeles/mecha_pied.vox", _corps), "pos": Vector3.ZERO})
	_hotte = Node3D.new() # le minerai voyage sur son dos, bien visible
	_hotte.position = Vector3(0, modele.taille.y * 0.5, modele.taille.z * 0.5 + 4.0)
	_hotte.scale = Vector3.ONE * clampf(0.55 + f.soute / 400.0, 0.6, 1.0)
	_torse.add_child(_hotte)
	_piece("res://modeles/mecha_hotte.vox", _hotte)
	_tas = MeshInstance3D.new()
	_tas.mesh = BoxMesh.new()
	_hotte.add_child(_tas)
	_lampe = SpotLight3D.new()
	_lampe.position = Vector3(0, 12, -14)
	_lampe.rotation_degrees.x = -14.0
	_lampe.spot_range = 260.0
	_lampe.spot_angle = 32.0
	_lampe.light_color = Color("ffe0a0")
	_lampe.light_energy = 26.0
	_torse.add_child(_lampe)
	_monter_bouclier()
	outil = Outil.FOREUSE
	position = Vector3(pos.x, c.relief.hauteur(pos.x, pos.z), pos.z)
	for j in _jambes:
		j.pos = position

func _piece(chemin: String, parent: Node3D) -> Node3D:
	if chemin == "":
		var v := Node3D.new()
		parent.add_child(v)
		return v
	var m := MeshInstance3D.new()
	m.mesh = LecteurVox.charger(chemin).maillage
	m.material_override = _matiere
	parent.add_child(m)
	return m

func vue() -> Vector3:
	return Vector3(92.0, 52.0, 20.0)

## Où se montent les armes, en part de la demi-taille du torse : bras gauche, épaule droite, épaule gauche.
const MONTAGES := [Vector3(-1.32, -0.02, -0.75), Vector3(0.80, 0.70, -0.15), Vector3(-0.80, 0.70, -0.15)]

func point_armement() -> Array:
	return [_torse, Vector3(0, modele.taille.y * 0.42 + 1.0 + modele.taille.y * 0.08, 0), modele.taille * 0.5]

func _montage() -> Vector3:
	return MONTAGES[mini(arsenal.size(), MONTAGES.size() - 1)]

func _toutes_visibles() -> bool:
	return true

func vitesse_reelle() -> Vector3:
	return _vit

func surface() -> Surface:
	return convoi as Surface

# ------------------------------------------------------------------ ordres
func aller(chemin: PackedVector3Array) -> void:
	super(chemin)
	tache = Tache.RIEN
	minerai = {}

func miner(g: Dictionary) -> void:
	minerai = g
	tache = Tache.MINER
	_attente = 0.0
	_aller_vers(g.pos)

func arreter() -> void:
	super()
	tache = Tache.RIEN

func _aller_vers(p: Vector3) -> void:
	route = convoi.relief.chemin_mecha(position, p)
	if route.size() > 1:
		route.remove_at(0)

# ------------------------------------------------------------------ à chaque image
func bousculer(dv: Vector3) -> void:
	_vit += Vector3(dv.x, 0, dv.z) * 0.7
	if dv.y > 14.0:
		_vy = maxf(_vy, dv.y * 0.8)
		au_sol = false

# ------------------------------------------------------------------ bouclier
const ATTENTE_BOUCLIER := 5.0  ## secondes sans coup reçu avant qu'il ne se recharge
var bouclier := 0.0
var _depuis_coup := 99.0
var _flash := 0.0
var _bulle: MeshInstance3D
var _centre_bulle := 24.0
var _mat_bulle: ShaderMaterial

func _monter_bouclier() -> void:
	if fiche.bouclier <= 0.0:
		return
	bouclier = fiche.bouclier
	_bulle = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 20
	s.rings = 10
	_bulle.mesh = s
	var haut := modele.taille.y + 48.0 # jambes comprises
	_centre_bulle = haut * 0.5
	_bulle.scale = Vector3(modele.taille.x * 0.5 + 32.0, haut * 0.5 + 10.0, modele.taille.x * 0.5 + 32.0)
	_bulle.position.y = _centre_bulle
	_mat_bulle = ShaderMaterial.new()
	_mat_bulle.shader = preload("res://shaders/bouclier.gdshader")
	_mat_bulle.set_shader_parameter("couleur", fiche.couleur.lerp(Color("46c8ee"), 0.55))
	_bulle.material_override = _mat_bulle
	_bulle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_bulle)

func _tenir_bouclier(delta: float) -> void:
	if _bulle == null:
		return
	_depuis_coup += delta
	if jumeau == null and vivant and _depuis_coup > ATTENTE_BOUCLIER:
		if bouclier <= 0.0:
			_flash = 0.8
			Sons.jouer_ici("bouclier", position, 0.4)
		bouclier = minf(bouclier + fiche.bouclier_regen * delta, fiche.bouclier)
	_flash = maxf(_flash - delta * 2.4, 0.0)
	var force := maxf(_flash, (0.13 if conduit else 0.32) * bouclier / fiche.bouclier) if vivant else 0.0 # au repos, on le devine à peine
	_bulle.visible = force > 0.01
	_mat_bulle.set_shader_parameter("force", force)

func _eclairer_bouclier(ou: Vector3) -> void:
	_flash = 1.0
	_depuis_coup = 0.0
	var d := ou - (position + Vector3.UP * _centre_bulle)
	if d.length() > 1.0:
		_mat_bulle.set_shader_parameter("impact", d.rotated(Vector3.UP, -rotation.y))

## Tirs, morsures, pierres et chocs passent d'abord par le bouclier. Le froid et le manque d'air, non (voir « _souffrir »).
func blesser(d: float, ou: Vector3) -> void:
	if jumeau or not vivant or bouclier <= 0.0:
		_depuis_coup = 0.0
		super(d, ou)
		return
	_eclairer_bouclier(ou)
	bouclier -= d
	if bouclier > 0.0:
		return
	d = -bouclier
	bouclier = 0.0
	Sons.jouer_ici("bouclier_perdu", position, 0.6)
	convoi.effets.onde(position + Vector3.UP * 24.0, 34.0, Color("b4f7f5"))
	if d > 0.5:
		super(d, ou)

func _souffrir(d: float, ou: Vector3) -> void:
	super.blesser(d, ou)

func etat_partage() -> Jumeau.Etat:
	var e := super()
	e.vel = _vit + (Vector3.UP * _vy if not au_sol else Vector3.ZERO)
	if not conduit and (arme_sol == null or not is_instance_valid(arme_sol.cible)):
		e.tir = Vector3(-sin(visee), 0, -cos(visee))
	e.bouclier = clampf(soute / fiche.soute, 0.0, 1.0)
	e.poussee = bouclier / fiche.bouclier if fiche.bouclier > 0.0 else 0.0
	if not au_sol:
		e.drapeaux |= Jumeau.Drapeau.TURBO
	if fore:
		e.drapeaux |= Jumeau.Drapeau.FORE
		e.fore = position + Vector3(-sin(visee), 0, -cos(visee)) * 32.0
	return e

func _suivre_de_loin(delta: float) -> void:
	var e := _lire_jumeau()
	if e == null:
		return
	_vit = _plat(e.vel)
	_vy = e.vel.y
	au_sol = e.drapeaux & Jumeau.Drapeau.TURBO == 0
	visee = atan2(-e.tir.x, -e.tir.z)
	visee_haut = asin(clampf(e.tir.normalized().y, -1.0, 1.0))
	fore = e.drapeaux & Jumeau.Drapeau.FORE != 0
	soute = e.bouclier * fiche.soute
	if _bulle:
		var reste := clampf(e.poussee, 0.0, 1.0) * fiche.bouclier
		if reste < bouclier - 0.5:
			_eclairer_bouclier(position + Vector3.UP * 24.0 + avant() * 20.0)
		bouclier = reste
		_tenir_bouclier(delta)
	if fore:
		_recul_bras = minf(_recul_bras + delta * 5.0, 1.0)
		if _foret:
			_foret.rotate_object_local(Vector3.FORWARD, delta * 22.0)
		_son_forage -= delta
		if _son_forage <= 0.0:
			_son_forage = 0.16
			Sons.jouer_ici("forage", position, 0.45)
		if randf() < delta * 40.0:
			convoi.effets.cube(e.fore + Vector3(randf_range(-5, 5), randf_range(4, 16), randf_range(-5, 5)), (position - e.fore).normalized() * randf_range(10, 40) + Vector3(randf_range(-18, 18), randf_range(12, 40), randf_range(-18, 18)), Color("f5ad38"), 0.7, randf_range(1.4, 3.0))
	if not au_sol and _vy > 4.0:
		convoi.effets.cube(position + Vector3.UP * 26.0 + Vector3(sin(visee), 0, cos(visee)) * 14.0 + Effets._hasard() * 3.0, Vector3(0, -70, 0) + Effets._hasard() * 10.0, [Color("b4f7f5"), Color("46c8ee"), Color("ffe795")][randi() % 3], 0.4, 2.6)
	_montrer_hotte()
	_animer(delta)
	_orienter_armes(e.tir, delta)

func _process(delta: float) -> void:
	if not vivant:
		return
	delta = minf(delta, 0.05)
	if jumeau:
		_suivre_de_loin(delta)
		return
	recharge = maxf(recharge - delta, 0.0)
	protege = maxf(protege - delta, 0.0)
	bloquee = maxf(bloquee - delta, 0.0)
	_attente -= delta
	jet = maxf(jet - delta, 0.0)
	exposition = lerpf(exposition, convoi.relief.exposition(position), 1.0 - exp(-2.0 * delta))
	fore = false
	var veut := Vector3.ZERO
	if conduit:
		var av := Vector3(-sin(visee), 0, -cos(visee))
		veut = (av * manette.y + Vector3(-av.z, 0, av.x) * manette.x).limit_length(1.0) * fiche.vitesse * (1.0 if manette.y >= 0.0 else 0.7)
		if veut_agir and outil == Outil.FOREUSE:
			_forer(_cible_devant(), delta)
	else:
		veut = _automatique(delta)
	if bloquee > 0.0:
		veut = Vector3.ZERO
	_deplacer(veut, delta)
	_respirer(delta)
	_tenir_bouclier(delta)
	_reparer_autour(delta)
	_animer(delta)
	_ramasser(delta)
	_faire_feu(delta)

func _automatique(delta: float) -> Vector3:
	var s := surface()
	match tache:
		Tache.MINER:
			if minerai.is_empty() or minerai.stock <= 0.0 or minerai.foreuse != null:
				var reste := convoi.eboulis.proche(position, 110.0)
				if not _en_main.is_empty():
					return Vector3.ZERO
				if not reste.is_empty() and soute < fiche.soute: # il ne laisse rien par terre
					var v := _plat(reste.pos - position)
					if v.length() < Recolte.reglages().mecha_portee - 8.0:
						return Vector3.ZERO
					visee = rotate_toward(visee, atan2(-v.x, -v.z), 2.5 * delta)
					return v.normalized() * fiche.vitesse * 0.7
				if soute >= fiche.soute:
					tache = Tache.LIVRER
					_attente = 0.0
					return Vector3.ZERO
				_minerai_suivant()
				return Vector3.ZERO
			var d := _plat(minerai.pos - position)
			if d.length() < PORTEE_FORET - 6.0:
				route.clear()
				visee = rotate_toward(visee, atan2(-d.x, -d.z), 2.5 * delta)
				if absf(angle_difference(visee, atan2(-d.x, -d.z))) < 0.25:
					_forer(minerai, delta)
				if soute >= fiche.soute:
					tache = Tache.LIVRER
					_attente = 0.0
					convoi.parler(self, "mecha_plein", {}, 25.0)
				return Vector3.ZERO
			if route.is_empty() and _attente <= 0.0:
				_attente = 2.0
				_aller_vers(minerai.pos)
				if route.is_empty(): # dernier bout : tout droit
					route.append(minerai.pos)
		Tache.LIVRER:
			if s and s.deposer(self, delta):
				if soute <= 0.0:
					tache = Tache.MINER if not minerai.is_empty() else Tache.RIEN
					route.clear()
					_attente = 0.0
				return Vector3.ZERO
			if _attente <= 0.0:
				_attente = 2.5
				var p: Vector3 = s.depot_proche(position) if s else Vector3.INF
				if p == Vector3.INF:
					route.clear()
					convoi.parler(self, "mecha_depot", {}, 20.0)
				elif route.is_empty() or route[-1].distance_to(p) > 60.0:
					_aller_vers(p)
		Tache.REFUGE:
			if energie > fiche.energie * 0.9:
				tache = Tache.LIVRER if soute > 0.0 else (Tache.MINER if not minerai.is_empty() else Tache.RIEN)
				route.clear()
			elif _attente <= 0.0:
				_attente = 2.5
				var p: Vector3 = s.refuge_proche(position) if s else Vector3.INF
				if p != Vector3.INF and _plat(p - position).length() > 50.0:
					_aller_vers(p)
	return _suivre_route(delta)

func _suivre_route(delta: float) -> Vector3:
	while route.size() > 1 and _plat(route[0] - position).length() < 26.0:
		route.remove_at(0)
	if route.is_empty():
		return Vector3.ZERO
	var d := _plat(route[0] - position)
	if route.size() == 1 and d.length() < 8.0:
		route.clear()
		return Vector3.ZERO
	visee = rotate_toward(visee, atan2(-d.x, -d.z), 2.2 * delta)
	# une crevasse repérée devant : un coup de propulseurs
	if au_sol and carburant > 0.55:
		for c in convoi.relief.crevasses:
			if c.vue and c.pos.distance_to(position + d.normalized() * 26.0) < c.rayon and convoi.relief.dans_crevasse(position + d.normalized() * 24.0, c):
				_vy = 34.0
				au_sol = false
	veut_sauter = not au_sol and _vy < 6.0 and carburant > 0.2 and position.y - convoi.relief.hauteur(position.x, position.z) < 14.0
	return d.normalized() * minf(fiche.vitesse, d.length() * 1.2 + 6.0)

func _minerai_suivant() -> void:
	var s := surface()
	minerai = {}
	tache = Tache.LIVRER if soute > 0.0 else Tache.RIEN
	if s:
		var dmin := 700.0
		for g in convoi.relief.gisements:
			var d: float = g.pos.distance_to(position)
			if g.vu and g.stock > 0.0 and g.foreuse == null and d < dmin and not s.convoite(g, self):
				dmin = d
				minerai = g
	if minerai.is_empty():
		convoi.parler(self, "mecha_vide", {}, 10.0)
	elif tache == Tache.RIEN:
		miner(minerai)

func _deplacer(veut: Vector3, delta: float) -> void:
	var rel := convoi.relief
	# deux méchas ne se marchent pas dessus
	for m in convoi.toutes():
		if m != self and not m.volant:
			var d := _plat(position - m.position)
			if d.length() < 38.0 and d.length() > 0.1:
				veut += d.normalized() * (38.0 - d.length()) * 1.2
	_vit = _vit.move_toward(veut, (70.0 if au_sol else 26.0) * delta)
	var pas := _vit * delta
	for axe in [Vector3(pas.x, 0, 0), Vector3(0, 0, pas.z)]: # axe par axe : il glisse le long des parois
		var q: Vector3 = position + axe
		var devant: Vector3 = q + axe.normalized() * 9.0
		var marche := maxf(rel.hauteur(devant.x, devant.z), rel.hauteur(q.x, q.z)) - position.y
		if marche < (MARCHE_MAX if au_sol else 4.0):
			position.x = q.x
			position.z = q.z
		elif axe.x != 0.0:
			_vit.x *= 0.5
		else:
			_vit.z *= 0.5
	_contourner_batiments(delta)
	position.x = clampf(position.x, -rel.demi.x + 40.0, rel.demi.x - 40.0)
	position.z = clampf(position.z, -rel.demi.y + 40.0, rel.demi.y - 40.0)
	var sol := rel.hauteur(position.x, position.z) + 1.6
	pente = 0.0
	if veut_sauter and carburant > 0.02 and bloquee <= 0.0:
		if au_sol:
			_vy = 22.0
			au_sol = false
		_vy = minf(_vy + 95.0 * fiche.propulseurs * delta, 48.0 * sqrt(fiche.propulseurs))
		carburant = maxf(carburant - delta * 0.42, 0.0)
		for i in 2:
			var dos := Vector3(sin(visee), 0, cos(visee))
			convoi.effets.cube(position + Vector3.UP * 26.0 + dos * 14.0 + Effets._hasard() * 3.0, Vector3(0, -70, 0) + dos * 20.0 + Effets._hasard() * 10.0, [Color("b4f7f5"), Color("46c8ee"), Color("ffe795")][randi() % 3], 0.4, 2.6)
		if randf() < delta * 14.0:
			Sons.jouer_ici("propulseur", position, 0.5)
	elif au_sol:
		carburant = minf(carburant + delta * 0.22, 1.0)
	if not au_sol:
		_vy -= Physique.pesanteur(convoi.trajet) * delta
		position.y += _vy * delta
		if position.y <= sol:
			position.y = sol
			au_sol = true
			if _vy < -26.0:
				_poussiere(position, 14)
				convoi.camera.secouer(2.5, position)
				Sons.jouer_ici("impact", position, 0.6)
			if _vy < -78.0:
				_souffrir((-_vy - 78.0) * 0.6, position)
				convoi.parler(self, "mecha_chute")
			_vy = 0.0
	elif position.y - sol > 10.0: # il marche dans le vide
		au_sol = false
		_vy = 0.0
	else:
		position.y = lerpf(position.y, sol, 1.0 - exp(-13.0 * delta))
	allure = _plat(_vit).length()
	if allure > 3.0:
		cap = rotate_toward(cap, atan2(-_vit.x, -_vit.z) if manette.y >= 0.0 or not conduit else atan2(_vit.x, _vit.z), 3.0 * delta)
	elif absf(angle_difference(cap, visee)) > 0.7:
		cap = rotate_toward(cap, visee, 1.8 * delta)

## Un mécha ne traverse pas un bâtiment : il glisse autour.
func _contourner_batiments(delta: float) -> void:
	if surface() == null:
		return
	for b in surface().batiments + surface().batiments_voisins:
		var d := _plat(position - b.position)
		var libre: float = b.rayon * 0.8 + 9.0
		if not b.en_service() or d.length() >= libre or d.length() < 0.1 or position.y > b.position.y + b.hauteur():
			continue
		var n := d.normalized()
		var q := position + n * minf(libre - d.length(), (fiche.vitesse + 20.0) * delta)
		if convoi.relief.hauteur(q.x, q.z) - position.y < MARCHE_MAX:
			position.x = q.x
			position.z = q.z
		_vit -= n * minf(_vit.dot(n), 0.0)

func _poussiere(p: Vector3, n: int) -> void:
	for i in n:
		var a := randf() * TAU
		convoi.effets.cube(p + Vector3(sin(a), 0.1, cos(a)) * 9.0, Vector3(sin(a), 0.5, cos(a)) * randf_range(14, 36), convoi.trajet.sol_2, 0.7, randf_range(1.6, 3.0))

# ------------------------------------------------------------------ forage
## Ce que la foreuse peut toucher devant le mécha : minerai d'abord, sinon un rocher.
func _cible_devant() -> Dictionary:
	var av := Vector3(-sin(visee), 0, -cos(visee))
	var mieux := {}
	var dmin := PORTEE_FORET + 14.0
	for g in convoi.relief.gisements:
		var d := _plat(g.pos - position)
		if g.vu and g.stock > 0.0 and g.foreuse == null and d.length() < dmin and absf(g.pos.y - position.y) < 45.0 and d.normalized().dot(av) > 0.55:
			dmin = d.length()
			mieux = g
	if not mieux.is_empty():
		return mieux
	for i in convoi.relief.rochers_pres(position):
		var r: Dictionary = convoi.relief._rochers[i]
		if r.vie <= 0.0:
			continue
		var d := _plat(r.pos - position)
		if d.length() < dmin and d.normalized().dot(av) > 0.55:
			dmin = d.length()
			mieux = r
	return mieux

func _forer(cible: Dictionary, delta: float) -> void:
	_recul_bras = minf(_recul_bras + delta * 5.0, 1.0)
	if _foret:
		_foret.rotate_object_local(Vector3.FORWARD, delta * 22.0)
	_son_forage -= delta
	if _son_forage <= 0.0:
		_son_forage = 0.16
		Sons.jouer_ici("forage", position, 0.55 if not cible.is_empty() else 0.25)
	if cible.is_empty() or soute >= fiche.soute:
		return
	if convoi.eboulis.blocs.size() > 60 and not convoi.eboulis.proche(position, Recolte.reglages().mecha_portee).is_empty():
		return # le sol est encombré : on ramasse d'abord
	fore = true
	var p: Vector3 = cible.pos + Vector3(randf_range(-5, 5), randf_range(4, 16), randf_range(-5, 5))
	var retour: Vector3 = (position - cible.pos).normalized()
	if randf() < delta * 40.0:
		var c := Color("ffe795")
		if cible.has("filon"):
			c = Color("9d78f2") if cible.filon else Color("f5ad38")
		else:
			c = convoi.trajet.roche_1
		convoi.effets.cube(p, retour * randf_range(10, 40) + Vector3(randf_range(-18, 18), randf_range(12, 40), randf_range(-18, 18)), c, 0.7, randf_range(1.4, 3.0))
	if randf() < delta * 14.0:
		convoi.effets.etincelles(p, Color("ffe795"), 2, 60.0, 0.25, 1.3)
	if cible.has("filon"): # minerai
		var q := minf(fiche.minage * delta, cible.stock)
		cible.stock -= q
		_arrache += q
		if _arrache >= maxf(Recolte.reglages().bloc_sol, fiche.minage * 0.8) or cible.stock <= 0.0: # un bloc se détache et tombe devant lui
			convoi.eboulis.lacher(p + Vector3.UP * 4.0, retour * randf_range(8, 22) + Vector3(randf_range(-14, 14), randf_range(22, 40), randf_range(-14, 14)), _arrache, cible.filon)
			_arrache = 0.0
		cible.noeud.scale = Vector3.ONE * 1.2 * lerpf(0.35, 1.0, cible.stock / cible.max)
		if cible.stock <= 0.0:
			cible.noeud.visible = false
			convoi.effets.onde(cible.pos + Vector3.UP * 5.0, 40.0, Jeu.ACCENT)
	else: # rocher : on dégage le passage, et on récupère quelques miettes
		cible.vie -= delta * fiche.minage * 0.25
		cible.noeud.position.x += randf_range(-0.25, 0.25)
		if cible.vie <= 0.0:
			var mod := LecteurVox.charger("res://modeles/%s.vox" % cible.modele)
			convoi.effets.explosion(cible.pos + Vector3.UP * 10.0, mod.taille.x * 0.45, mod.couleurs)
			cible.noeud.visible = false
			convoi.relief._boucher(cible.pos, 2, false)
			for i in 2:
				convoi.eboulis.lacher(cible.pos + Vector3(randf_range(-6, 6), 12, randf_range(-6, 6)), retour * 12.0 + Vector3(randf_range(-20, 20), 30, randf_range(-20, 20)), randf_range(2.0, 4.5), false)

## Haut de la hotte, dans le monde.
func hotte() -> Vector3:
	return _hotte.global_position + Vector3.UP * 9.0

## Le bras gauche ramasse tout seul les blocs à portée, un par un, et les jette dans la hotte.
func _ramasser(delta: float) -> void:
	var reg := Recolte.reglages()
	if _en_main.is_empty():
		_plie = maxf(_plie - delta * 3.0, 0.0)
		if soute < fiche.soute and au_sol and bloquee <= 0.0 and jet <= 0.0:
			var b := convoi.eboulis.proche(position, reg.mecha_portee)
			if not b.is_empty():
				_en_main = convoi.eboulis.prendre(b)
				_t_main = 0.0
	else: # d'abord la main descend, puis le bloc monte en arc jusqu'à la hotte
		_t_main += delta / reg.mecha_duree
		_plie = smoothstep(0.0, 0.35, _t_main) * (1.0 - smoothstep(0.5, 1.0, _t_main))
		var k := smoothstep(0.35, 1.0, _t_main)
		var a: Vector3 = _en_main.de
		var c := hotte()
		var milieu := (a + c) * 0.5 + Vector3.UP * 26.0
		_en_main.noeud.position = a.lerp(milieu, k).lerp(milieu.lerp(c, k), k)
		if _t_main > 0.35 and not _en_main.has("bruit"):
			_en_main["bruit"] = true
			Sons.jouer_ici("prise", position, 0.45)
		if _t_main >= 1.0:
			finir_prise()
			Sons.jouer_ici("chute", position, 0.35)
	_montrer_hotte()

func _montrer_hotte() -> void:
	var part := clampf(soute / fiche.soute, 0.0, 1.0)
	_tas.visible = part > 0.01
	_tas.mesh.size = Vector3(15.0, 1.0 + 12.0 * part, 6.4)
	_tas.position = Vector3(0, -4.0 + (1.0 + 12.0 * part) * 0.5, 0)
	_tas.material_override = Recolte.teinte(convoi.eboulis.matiere(soute_filon > soute * 0.5))

## Le bloc tenu par le bras tombe dans la hotte.
func finir_prise() -> void:
	if _en_main.is_empty():
		return
	soute = minf(soute + _en_main.n, fiche.soute)
	if _en_main.cristal:
		soute_filon = minf(soute_filon + _en_main.n, soute)
	_en_main.noeud.queue_free()
	_en_main = {}

func _respirer(delta: float) -> void:
	var s := surface()
	if s and s.dans_refuge(position):
		energie = minf(energie + fiche.energie * 0.12 * delta, fiche.energie)
	else:
		energie = maxf(energie - delta * (1.0 + 0.6 * convoi.blizzard * exposition), 0.0)
	if energie < fiche.energie * 0.25 and tache != Tache.REFUGE:
		convoi.parler(self, "mecha_oxygene", {}, 30.0)
		if not conduit and s and s.refuge_proche(position) != Vector3.INF:
			tache = Tache.REFUGE
			route.clear()
			_attente = 0.0
	if energie <= 0.0:
		convoi.parler(self, "mecha_asphyxie", {}, 12.0)
		_souffrir(4.0 * delta, position + Vector3.UP * 30.0)
	if convoi.blizzard > 0.3 and exposition > 0.6:
		_souffrir((exposition - 0.6) / 0.4 * convoi.trajet.degats_blizzard * 0.7 * convoi.blizzard * delta, position + Vector3(randf_range(-9, 9), randf_range(20, 44), randf_range(-9, 9)))

# ------------------------------------------------------------------ jambes et torse
func _animer(delta: float) -> void:
	var rel := convoi.relief
	rotation.y = cap
	var part := clampf(allure / fiche.vitesse, 0.0, 1.0)
	var foulee := 13.0 + 11.0 * part
	if au_sol:
		_phase += allure * delta / (foulee * 2.0)
	var balance := sin(_phase * TAU * 2.0) * 1.3 * part
	var bassin := HANCHE + balance - (4.0 if bloquee > 0.0 else 0.0)
	_hanche.position = Vector3(cos(_phase * TAU) * 1.2 * part, bassin, 0)
	_hanche.rotation.z = cos(_phase * TAU) * 0.035 * part
	_torse.rotation.y = angle_difference(cap, visee)
	_torse.rotation.x = clampf(visee_haut * 0.35, -0.25, 0.25) - 0.07 * part
	_recul_bras = maxf(_recul_bras - delta * 2.5, 0.0)
	for i in 2:
		var tremble := randf_range(-0.03, 0.03) if fore else 0.0
		_bras[i].rotation.x = lerpf(-0.38 + sin(_phase * TAU + PI * i) * 0.16 * part, -0.12 + visee_haut * 0.5, _recul_bras if i == 0 else 0.0) + tremble
	_bras[1].rotation.x = lerpf(_bras[1].rotation.x, -1.15, _plie) # la main va chercher un bloc
	var inv := global_transform.affine_inverse()
	for j in _jambes:
		var p := fposmod(_phase + (0.5 if j.cote > 0 else 0.0), 1.0)
		var z := 0.0
		var leve := 0.0
		if p < 0.55: # appui : le pied recule par rapport au corps
			z = lerpf(-foulee * 0.5, foulee * 0.5, p / 0.55)
		else:
			var k := (p - 0.55) / 0.45
			z = lerpf(foulee * 0.5, -foulee * 0.5, smoothstep(0.0, 1.0, k))
			leve = sin(k * PI) * (4.0 + 5.0 * part)
		z *= clampf(part * 1.6, 0.0, 1.0)
		leve *= clampf(part * 1.6, 0.0, 1.0)
		if j.cote > 0 and p < 0.1 and _pas != 0 or j.cote < 0 and p < 0.1 and _pas != 1: # bruit de pas
			_pas = 0 if j.cote > 0 else 1
			if part > 0.2 and au_sol:
				Sons.jouer_ici("pas", position, 0.45)
				_poussiere(position + Vector3(0, 0, 0), 3)
				if conduit:
					convoi.camera.secouer(0.9, position)
		var monde := to_global(Vector3(j.cote * 9.0, 0, z))
		var cible := Vector3(j.cote * 9.0, 0, z)
		if au_sol:
			cible.y = clampf((inv * Vector3(monde.x, rel.hauteur(monde.x, monde.z) + 1.6, monde.z)).y, -11.0, 13.0) + leve
		else:
			cible = Vector3(j.cote * 8.0, 2.0 - clampf(_vy * 0.08, -4.0, 5.0), 5.0)
		j.pos = (j.pos as Vector3).lerp(cible, 1.0 - exp(-26.0 * delta)) if (j.pos as Vector3).length() < 60.0 else cible
		_plier(j, Vector3(j.cote * 8.0, _hanche.position.y - 1.0, 0), j.pos + Vector3(0, 5.0, 1.0))
		j.pied.position = j.pos + Vector3(0, 2.5, -1.0)
		j.pied.rotation.x = -0.35 * leve / 9.0
	_eclat = maxf(_eclat - delta * 3.0, 0.0)
	_matiere.set_shader_parameter("eclat", _eclat)
	_matiere.set_shader_parameter("degats", clampf(1.0 - coque / fiche.coque, 0.0, 1.0) * 0.8)
	if coque < fiche.coque * 0.4 and randf() < delta * 9.0:
		convoi.effets.cube(position + Vector3(0, 40, 0), Vector3(0, 14, 0) + convoi.vent * 0.3, Color("433533"), 1.2, 3.0)

## Place cuisse et tibia entre la hanche a et la cheville b (genou vers l'avant).
func _plier(j: Dictionary, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var l := clampf(d.length(), 4.0, CUISSE + TIBIA - 0.2)
	d = d.normalized()
	b = a + d * l
	var x := (CUISSE * CUISSE - TIBIA * TIBIA + l * l) / (2.0 * l)
	var h := sqrt(maxf(CUISSE * CUISSE - x * x, 0.0))
	var genou := a + d * x + d.cross(Vector3.RIGHT).normalized() * -h
	for s in [[j.cuisse, a, genou], [j.tibia, genou, b]]:
		var axe: Vector3 = (s[2] - s[1]).normalized()
		var x_axe := Vector3.RIGHT
		var z_axe := -axe
		var y_axe := z_axe.cross(x_axe).normalized()
		s[0].transform = Transform3D(Basis(y_axe.cross(z_axe), y_axe, z_axe), (s[1] + s[2]) * 0.5)

func _mourir() -> void:
	if _bulle:
		_bulle.visible = false
	vivant = false
	if not _en_main.is_empty():
		_en_main.noeud.queue_free()
		_en_main = {}
	while soute > 1.0: # son chargement se répand
		var n := minf(randf_range(5.0, 12.0), soute)
		soute -= n
		var cristal := soute_filon > soute * 0.5
		if cristal:
			soute_filon -= n
		convoi.eboulis.lacher(position + Vector3.UP * 30.0, Vector3(randf_range(-40, 40), randf_range(30, 60), randf_range(-40, 40)), n, cristal)
	route.clear()
	conduit = false
	convoi.effets.explosion(position + Vector3.UP * 22.0, 30.0, modele.couleurs)
	perdue.emit(self)
	visible = false
