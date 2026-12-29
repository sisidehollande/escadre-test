## Un speeder : il file au ras du sol, dérape dans les virages, saute sur les bosses et passe sur les lacs.
## Les constantes ci-dessous règlent toute la sensation de conduite.
class_name Speeder
extends Machine

const GARDE := 7.0            ## hauteur au-dessus du sol
const MARCHE := 24.0          ## plus haute marche franchie d'un coup
const MARCHE_BASE := 11.0
const ADHERENCE := 3.4        ## plus c'est petit, plus il glisse dans les virages
const ADHERENCE_TURBO := 1.7
const PLAQUAGE := 160.0        ## ses propulseurs le collent au sol, en plus de la pesanteur du monde
const TURBO := 1.65           ## vitesse multipliée pendant le turbo
const DUREE_TURBO := 3.6      ## secondes de turbo avec la jauge pleine
const RECHARGE_TURBO := 7.0
const VITESSE_IA := 0.42      ## part de la vitesse utilisée quand il se déplace seul

var vit := Vector3.ZERO       ## vitesse réelle : elle peut différer de la direction du nez
var vy := 0.0
var en_lair := false
var turbo := 1.0              ## jauge, de 0 à 1
var turbo_actif := false
var derape := 0.0             ## glissade, de 0 à 1

var _phase := randf() * TAU
var _roulis := 0.0
var _tangage := 0.0
var _ecrase := 0.0            ## tassement à l'atterrissage
var _sol_avant := 0.0
var _vsol := 0.0
var _pousse := 0.0
var _poussiere := 0.0
var _froles := {}
var _repos_choc := 0.0

# un char et un giravion changent ces réglages
var garde := GARDE
var force_turbo := TURBO
var pas_de_cote := 0.6        ## part de l'accélération sur le côté
var pilotage_souris := true   ## faux : la caisse se dirige à part, la souris ne tourne que la tourelle

func vitesse_max() -> float:
	return fiche.vitesse * (1.0 if conduit else VITESSE_IA)

func vitesse_reelle() -> Vector3:
	return vit

## Vitesse de 0 (arrêt) à 1 (turbo à fond).
func elan() -> float:
	return clampf(vit.length() / (fiche.vitesse * force_turbo), 0.0, 1.0)

## Réglages de la caméra pendant la conduite (voir camera_tactique.gd).
func cadrage() -> Dictionary:
	var e := elan()
	var champ := lerpf(CameraTactique.impression(vit.length() * 1.15), e, 0.3) # surtout la vraie vitesse : une moto lente ne doit pas paraître rapide
	return {
		"recul": demi_long * 1.5 + 25.0 - 9.0 * e + _pousse * 7.0,
		"hauteur": 25.0 - 7.0 * e, # la moto reste sous le viseur
		"garde": 4.5,
		"champ": 60.0 + 42.0 * pow(champ, 1.15),
		"roulis": _roulis * 0.42,
		"tremble": (0.10 + 0.32 * float(turbo_actif)) * e * e * float(not en_lair),
	}

func _passe(p: Vector3) -> bool:
	return convoi.relief.hauteur(p.x, p.z) - (position.y - garde) < _marche(p) and absf(p.x) < convoi.relief.demi.x - 30.0 and absf(p.z) < convoi.relief.demi.y - 30.0

## Hauteur franchie d'un coup. Dans une base, les façades sont de vrais murs, même basses.
func _marche(p: Vector3) -> float:
	return MARCHE_BASE if convoi.relief.dans_un_poste(p) else MARCHE

# ------------------------------------------------------------------ propulsion
func _rouler(delta: float) -> void:
	if not conduit:
		turbo_actif = false
		super(delta)
		vit = avant() * allure
		derape = 0.0
		turbo = minf(turbo + delta / RECHARGE_TURBO, 1.0)
		return
	if bloquee > 0.0:
		bloquee -= delta
		vit *= exp(-6.0 * delta)
	var vmax := fiche.vitesse * (1.0 - 0.2 * convoi.blizzard * exposition)
	if energie <= 0.0:
		vmax *= 0.25
	# turbo : clic molette ou Espace
	var veut_turbo := veut_sauter and manette.y > 0.0 and energie > 0.0 and turbo > (0.0 if turbo_actif else 0.12)
	if veut_turbo and not turbo_actif:
		Sons.jouer("turbo", 0.9)
		convoi.camera.secouer(2.5, position)
		vit += avant() * 0.2 * fiche.vitesse
		convoi.effets.onde(position + Vector3.DOWN * 3.0, 34.0, fiche.couleur)
	turbo_actif = veut_turbo
	turbo = clampf(turbo + (-delta / DUREE_TURBO if turbo_actif else delta / RECHARGE_TURBO), 0.0, 1.0)
	if turbo_actif:
		vmax *= force_turbo
	# direction : le nez suit la souris, la trajectoire suit le nez avec du retard
	var taux := deg_to_rad(fiche.virage) * lerpf(1.25, 0.8, elan())
	_virage = move_toward(_virage, clampf(angle_difference(cap, visee) * 5.0, -taux, taux) if pilotage_souris else -manette.x * taux, taux * 7.0 * delta)
	cap = wrapf(cap + _virage * delta, -PI, PI)
	var av := avant()
	var droite := Vector3(-av.z, 0, av.x)
	var long := vit.dot(av)
	var cote := vit.dot(droite)
	var adh := (ADHERENCE_TURBO if turbo_actif else ADHERENCE) * (0.35 if en_lair else 1.0)
	var reste := cote * exp(-adh * delta)
	long += (absf(cote) - absf(reste)) * 0.55 * signf(long + 0.01) # un virage bien pris garde l'élan
	cote = reste + manette.x * fiche.acceleration * pas_de_cote * delta
	derape = clampf(absf(cote) / 90.0, 0.0, 1.0)
	var but := vmax * manette.y if manette.y >= 0.0 else -vmax * 0.25
	var force := fiche.acceleration * (1.7 if turbo_actif else 1.0)
	if manette.y == 0.0:
		force *= 0.45
	elif long > but:
		force *= 0.8 if manette.y > 0.0 else 2.2
	if en_lair:
		force *= 0.4
	var avant_long := long
	if urgence: # ancres au sol : elles accrochent, mais pas en l'air
		urgence = absf(long) > 12.0 and manette.y <= 0.0
		if not en_lair:
			but = 0.0
			force = fiche.acceleration * 5.0
			cote *= exp(-4.0 * delta)
			convoi.camera.secouer(1.4, position)
			for i in 3:
				convoi.effets.cube(position + droite * randf_range(-1, 1) * demi_large + Vector3.DOWN * 4.0, vit * 0.6 + Vector3.UP * randf_range(10, 50) + Effets._hasard() * 20.0, [Color("ffe795"), Color("f5ad38"), convoi.trajet.sol_3][randi() % 3], randf_range(0.25, 0.6), randf_range(1.4, 3.0))
	long = move_toward(long, but, force * delta)
	_pousse = lerpf(_pousse, clampf((long - avant_long) / maxf(delta, 0.001) / fiche.acceleration, -1.0, 1.7), 1.0 - exp(-5.0 * delta))
	vit = av * long + droite * cote
	_avancer(delta)
	allure = vit.length() * (1.0 if vit.dot(av) >= 0.0 else -1.0)

var urgence := false

func bousculer(dv: Vector3) -> void:
	vit += Vector3(dv.x, 0, dv.z)
	if dv.y > 12.0:
		vy = maxf(vy, dv.y)
		en_lair = true
	_roulis += clampf(dv.dot(Vector3(cos(cap), 0, -sin(cap))) * -0.008, -0.7, 0.7)

## Arrêt d'urgence : il plante ses ancres.
func freiner_d_urgence() -> bool:
	if not vivant or not conduit or vit.length() < 50.0:
		return false
	urgence = not urgence
	Sons.jouer_ici("propulseur", position, 0.8)
	return true

## Avance par petits pas : à cette vitesse, un seul grand pas traverserait les parois.
func _avancer(delta: float) -> void:
	_repos_choc = maxf(_repos_choc - delta, 0.0)
	var pas := vit * delta
	var n := maxi(ceili(pas.length() / 7.0), 1)
	pas /= n
	for i in n:
		var nez := pas.normalized() * demi_long * 0.7
		if _passe(position + pas + nez):
			position += pas
			var avant_choc := vit
			_heurter_rochers()
			_heurter_objets()
			if vit != avant_choc: # dévié : le reste du trajet suit la nouvelle direction
				pas = vit * delta / n
			continue
		# mur ou pente ? Une vraie paroi monte d'un coup, une pente raide ne fait que racler
		var devant := position + pas + nez
		var mur := convoi.relief.hauteur(devant.x, devant.z) - convoi.relief.hauteur(position.x, position.z) > _marche(devant)
		var x := Vector3(pas.x, 0, 0)
		var z := Vector3(0, 0, pas.z)
		var choc := vit.length()
		if absf(pas.x) > 0.001 and _passe(position + x + x.normalized() * demi_long * 0.7):
			choc = absf(vit.z) # seule la vitesse dirigée vers la paroi compte
			vit.z *= -0.15
			position += x
		elif absf(pas.z) > 0.001 and _passe(position + z + z.normalized() * demi_long * 0.7):
			choc = absf(vit.x)
			vit.x *= -0.15
			position += z
		else:
			vit *= -Chocs.reglages().rebond
			_choc(choc, position + pas.normalized() * demi_long, 1.0 if mur else Chocs.reglages().raclage)
			break
		_choc(choc, position + pas.normalized() * demi_long, 1.0 if mur else Chocs.reglages().raclage)
		pas = vit * delta / n

## Encaisse un choc. « force » : vitesse vers l'obstacle. « poids » : 1 contre un mur, moins contre plus léger que soi.
func _choc(force: float, ou: Vector3, poids := 1.0) -> void:
	if _repos_choc > 0.0 or force < 45.0:
		return
	_repos_choc = Chocs.reglages().repos
	var d := Chocs.part(force) * poids * fiche.fragilite
	if conduit:
		convoi.camera.secouer(clampf(force * 0.03 * poids, 1.0, 12.0), position)
	if d < 0.01:
		Sons.jouer_ici("impact", position, 0.7)
		return
	Sons.jouer_ici("collision", position, clampf(0.45 + d, 0.0, 1.0))
	Chocs.gerbe(convoi.effets, ou + Vector3.UP * 3.0, d, vit, modele.couleurs)
	if conduit:
		convoi.interface.annoncer_choc(d, position)
	blesser(d * fiche.coque, ou)

## Se décale, sauf si cela le ferait entrer dans une paroi.
func _pousser(de: Vector3) -> void:
	if _passe(position + de):
		position += de

## Les gros rochers dévient le speeder ; ceux qu'il frôle sifflent aux oreilles.
func _heurter_rochers() -> void:
	if _froles.size() > 24:
		_froles.clear()
	for i in convoi.relief.rochers_pres(position):
		var r: Dictionary = convoi.relief._rochers[i]
		if r.vie <= 0.0:
			continue
		var d := _plat(position - r.pos)
		var l := d.length_squared()
		if l > 3600.0:
			_froles.erase(i)
			continue
		var rayon: float = 13.0 * r.echelle + demi_large * 0.6
		l = sqrt(l)
		if l < rayon and position.y - r.pos.y < 34.0 * r.echelle:
			d = d / maxf(l, 0.1)
			var v := vit.dot(d)
			_pousser(d * (rayon - l))
			if v < 0.0:
				vit -= d * v * (1.0 + Chocs.reglages().rebond)
				_choc(-v, position - d * demi_large)
		elif not _froles.has(i) and vit.length() > 150.0:
			_froles[i] = true
			Sons.jouer("frole", clampf(1.3 - l / 60.0, 0.2, 1.0) * elan(), 0.15)

## Bâtiments, autres machines et ennemis : on les percute, et chacun prend sa part selon son poids.
func _heurter_objets() -> void:
	for o in convoi.obstacles(self):
		var d := _plat(position - o.pos)
		var l := d.length()
		var libre: float = o.rayon + demi_large * 0.7
		if l >= libre:
			continue
		d = d / l if l > 0.1 else -avant()
		var fixe: bool = is_inf(o.masse)
		var leger: bool = o.masse < fiche.masse * 1.5 and not fixe
		if leger: # c'est lui qui est projeté
			o.n.position -= d * (libre - l)
		else:
			_pousser(d * (libre - l))
		var v := -vit.dot(d)
		var rapproche: float = v + (o.vit as Vector3).dot(d)
		var poids := Chocs.partage(fiche.masse, o.masse)
		if v > 0.0:
			vit += d * v * (1.0 + Chocs.reglages().rebond) * poids
		if rapproche > Chocs.reglages().seuil_sol and convoi.temps - float(o.n.get_meta("percute", -9.0)) > Chocs.reglages().repos:
			o.n.set_meta("percute", convoi.temps)
			convoi.percuter(o, Chocs.part(rapproche) * Chocs.partage(o.masse if not fixe else fiche.masse, fiche.masse), position - d * demi_large, -d * rapproche)
		_choc(v, position - d * demi_large, poids * (Chocs.reglages().contre_ennemi if o.n is Hostile and not fixe else 1.0))

# ------------------------------------------------------------------ hauteur, sauts, inclinaison
func _suivre_sol(delta: float) -> void:
	_phase += delta
	var rel := convoi.relief
	var sens := vit.normalized() if vit.length() > 1.0 else avant()
	var v := vit.length()
	var ici := rel.hauteur(position.x, position.z)
	var portee := demi_long + v * 0.10
	var devant := rel.hauteur(position.x + sens.x * portee, position.z + sens.z * portee)
	pente = lerpf(pente, clampf((devant - ici) / portee, -0.9, 0.9), 1.0 - exp(-8.0 * delta))
	var sol := maxf(ici, lerpf(ici, devant, 0.55))
	var y := sol + garde + sin(_phase * 2.3) * 0.5
	_vsol = lerpf(_vsol, clampf((sol - _sol_avant) / maxf(delta, 0.001), -260.0, 190.0), 1.0 - exp(-14.0 * delta))
	_sol_avant = sol
	if not en_lair and v > 85.0 and position.y - y > 5.0 and _vsol < 10.0:
		en_lair = true # le sol se dérobe : il décolle
		vy = clampf(vy, 0.0, 95.0)
	if en_lair:
		vy -= (Physique.pesanteur(convoi.trajet) + (PLAQUAGE if energie > 0.0 else 0.0)) * delta
		position.y += vy * delta
		if position.y <= y:
			en_lair = false
			position.y = y
			if vy < -30.0:
				_atterrir(-vy, ici)
			vy = 0.0
	else:
		var k := 1.0 - exp(-(16.0 if y > position.y else 9.0) * delta)
		position.y = maxf(lerpf(position.y, y, k), ici + 2.5)
		vy = lerpf(vy, maxf(_vsol, 0.0), 1.0 - exp(-12.0 * delta)) # la bosse donne l'élan du saut
	_ecrase = lerpf(_ecrase, 0.0, 1.0 - exp(-9.0 * delta))
	_roulis = lerpf(_roulis, clampf(_virage * 0.62, -0.85, 0.85), 1.0 - exp(-8.0 * delta))
	var nez := clampf(pente * 0.75, -0.45, 0.45) if not en_lair else clampf(vy / maxf(v, 60.0) * 0.6, -0.5, 0.5)
	_tangage = lerpf(_tangage, nez + _pousse * 0.09, 1.0 - exp(-7.0 * delta))
	_poser(delta, ici, v, sens)
	if conduit:
		Sons.moteur(0.35 + 0.65 * elan(), 0.65 + 1.25 * elan() + 0.25 * float(turbo_actif))

func etat_partage() -> Jumeau.Etat:
	var e := super()
	e.vel = vit + Vector3.UP * vy
	e.tangage = _tangage
	e.roulis = _roulis
	if turbo_actif:
		e.drapeaux |= Jumeau.Drapeau.TURBO
	return e

func _suivre_de_loin(delta: float) -> void:
	var e := _lire_jumeau()
	if e == null:
		return
	vit = _plat(e.vel)
	_tangage = e.tangage
	_roulis = e.roulis
	turbo_actif = e.drapeaux & Jumeau.Drapeau.TURBO != 0
	_poser(delta, convoi.relief.hauteur(position.x, position.z), vit.length(), vit.normalized() if vit.length() > 1.0 else avant())
	_orienter_armes(e.tir, delta)

## Incline la moto, règle ses lueurs et soulève sa poussière.
func _poser(delta: float, ici: float, v: float, sens: Vector3) -> void:
	rotation = Vector3(0, cap, 0)
	_corps.rotation = Vector3(_tangage, 0, _roulis)
	_corps.position = Vector3(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3), 0) * float(turbo_actif) + Vector3.DOWN * _ecrase
	_panache(delta, ici, v, sens)
	_matiere.set_shader_parameter("poussee", clampf(v / fiche.vitesse, 0.2, 1.0) + 0.7 * float(turbo_actif))
	_eclat = maxf(_eclat - delta * 3.0, 0.0)
	_matiere.set_shader_parameter("eclat", _eclat)
	_matiere.set_shader_parameter("degats", clampf(1.0 - coque / fiche.coque, 0.0, 1.0) * 0.8)
	_matiere.set_shader_parameter("lueur", 1.5 if energie > 0.0 else 0.4)
	for p in _phares:
		p.light_energy = 40.0 if energie > 0.0 else 5.0

func _atterrir(force: float, sol: float) -> void:
	_ecrase = minf(force * 0.035, 4.5)
	convoi.camera.secouer(minf(force * 0.045, 7.0), position)
	Sons.jouer_ici("impact", position, clampf(force / 120.0, 0.2, 0.9))
	for i in int(clampf(force * 0.22, 6, 34)):
		var a := randf() * TAU
		convoi.effets.cube(Vector3(position.x, sol + 2.0, position.z) + Vector3(sin(a), 0, cos(a)) * 9.0, Vector3(sin(a), 0.45, cos(a)) * randf_range(25, 80) + vit * 0.5, convoi.trajet.sol_3, 0.7, randf_range(1.6, 3.6))
	if force > 210.0: # tombé de haut
		_choc(force * 0.75, position)

## Le sillage : deux gerbes de poussière, ou d'embruns sur un lac, et la flamme des réacteurs.
func _panache(delta: float, sol: float, v: float, sens: Vector3) -> void:
	var cote := sens.rotated(Vector3.UP, PI / 2)
	var bas := position.y - sol
	if v > 12.0 and bas < 22.0:
		_poussiere += delta * clampf(v * 0.55, 10.0, 170.0)
		var lac := convoi.relief.sur_glace(position)
		while _poussiere > 1.0:
			_poussiere -= 1.0
			var s := 1.0 if randf() < 0.5 else -1.0
			var c := (convoi.trajet.lac.lightened(0.45) if randf() < 0.6 else Color.WHITE) if lac else (convoi.trajet.sol_3 if randf() < 0.65 else convoi.trajet.sol_2)
			var p := Vector3(position.x, sol + 1.5, position.z) - sens * (demi_long * randf_range(0.2, 1.1) + v * delta * randf()) + cote * s * randf_range(2, demi_large + 2.0)
			convoi.effets.cube(p, cote * s * randf_range(8, 26 + v * 0.10) + Vector3.UP * randf_range(6, 14 + v * 0.11) + vit * randf_range(0.1, 0.35), c, randf_range(0.5, 1.1), randf_range(1.4, 2.2 + v * 0.008))
	for r in modele.reacteurs:
		var o: Vector3 = _corps.to_global(r.pos)
		if turbo_actif:
			convoi.effets.rayon(o + vit * delta, o + vit * delta - sens * randf_range(7, 13), Color("ffe795") if randf() < 0.5 else fiche.couleur, 2.6, 0.05)
		if v > 4.0 and randf() < delta * (90.0 if turbo_actif else 35.0):
			convoi.effets.cube(o - sens * 2.0, vit * 0.86 + Effets._hasard() * 5.0, fiche.couleur if not turbo_actif else Color("ffe795"), 0.16, 1.7)
