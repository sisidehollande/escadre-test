## Gère tous les tirs en vol : déplacement, touches et affichage.
class_name Projectiles
extends Node3D

const MAX := 700

class Tir:
	var pos: Vector3
	var vit: Vector3
	var vie: float
	var degats: float
	var camp: int
	var arme: DonneesArme
	var cible: Node3D
	var age := 0.0
	var perce := 0
	var deja: Array[Node3D] = []
	var fantome := 0        ## numéro du joueur qui a tiré : ici, le tir n'est qu'une image
	# missiles
	var n := 0              ## son numéro, pour en parler aux autres joueurs
	var tireur: Node3D
	var leurre: Leurres.Leurre ## il a mordu : il va vers ce leurre
	var perdu := false      ## plus de cible : il file tout droit
	var hors_vue := 0.0
	var visait := false     ## il est parti avec une cible
	var essais := {}        ## salves de leurres déjà vues
	var pv := 10.0
	var moteur := INF       ## son moteur s'éteint à cet âge
	var voulu := false      ## tiré par un joueur aux commandes, pas par une défense automatique
	var frein := 0.0        ## ce que l'air lui prend à chaque unité parcourue
	var trace := true       ## balle traçante

	func missile() -> bool:
		return arme.type == DonneesArme.Type.MISSILE

var partie: Partie
var tirs: Array[Tir] = []
var _mm := MultiMesh.new()
var _tampon := PackedFloat32Array()
var _tour := 0
var leurres := Leurres.new()
var _numero := 0

func _ready() -> void:
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = cube
	_mm.instance_count = MAX
	_mm.visible_instance_count = 0
	_tampon.resize(MAX * 16)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _mm
	var m := Effets.matiere_lumineuse()
	m.albedo_color = Color(1.25, 1.25, 1.25)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3.ONE * -20000, Vector3.ONE * 40000)
	add_child(mi)
	add_child(leurres)

func tirer(arme: DonneesArme, pos: Vector3, dir: Vector3, camp: int, bonus: float, cible: Node3D, vit_tireur: Vector3, allonge := 1.0, tireur: Node3D = null) -> void:
	_numero = _numero % 60000 + 1
	if Reseau.actif() and partie != null and partie == Reseau.monde:
		Reseau.tir_parti(arme, pos, dir, vit_tireur, allonge, camp, cible, _numero, tireur)
	for k in arme.plombs:
		_un_tir(arme, pos, dir, camp, bonus, cible, vit_tireur, allonge, tireur)

## Le tir d'un autre joueur : il vole et il éclate, mais c'est le tireur qui dit s'il a touché.
func montrer(arme: DonneesArme, pos: Vector3, dir: Vector3, vit_tireur: Vector3, allonge: float, camp: int, cible: Node3D, peer: int, numero := 0, tireur: Node3D = null) -> void:
	for k in arme.plombs:
		var n := tirs.size()
		_un_tir(arme, pos, dir, camp, 0.0, cible, vit_tireur, allonge, tireur)
		if tirs.size() > n:
			tirs[-1].fantome = peer
			tirs[-1].n = numero

## Dans l'espace, un obus file tout droit et rien ne le freine. Redéfini au sol.
func _pesanteur() -> float:
	return 0.0

func _monde() -> DonneesTrajet:
	return null

## Les effets de la scène. Redéfini au sol.
func _fx() -> Effets:
	return partie.effets

func _un_tir(arme: DonneesArme, pos: Vector3, dir: Vector3, camp: int, bonus: float, cible: Node3D, vit_tireur: Vector3, allonge := 1.0, tireur: Node3D = null) -> void:
	if tirs.size() >= MAX - 60:
		return
	var t := Tir.new()
	if arme.dispersion > 0.0: # un cône autour du canon
		var cote := dir.cross(Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT).normalized()
		dir = dir.rotated(cote.rotated(dir, randf() * TAU), deg_to_rad(arme.dispersion) * sqrt(randf())).normalized()
	t.pos = pos
	t.vit = dir * Physique.vitesse_utile(arme, dir, vit_tireur)
	if arme.type == DonneesArme.Type.MISSILE:
		t.vit = (dir + Vector3(randf() - 0.5, 0.7, randf() - 0.5)).normalized() * arme.vitesse_projectile * 0.4 + vit_tireur
		if arme.agilite > 0.0: # éjecté par son tube, puis son moteur s'allume
			t.vit = dir * arme.vitesse_projectile * 0.35 + vit_tireur
		t.pv = Leurres.reglages().solidite + arme.degats * 0.05
		t.tireur = tireur
		t.n = _numero
	if arme.largage: # une bombe garde l'élan du vaisseau
		if arme.type != DonneesArme.Type.MISSILE:
			t.vit = vit_tireur + dir * arme.vitesse_projectile
		t.pv = Leurres.reglages().solidite + arme.degats * 0.12
		t.n = _numero
	if t.tireur == null and arme.obus != DonneesArme.Obus.AUCUN:
		t.tireur = tireur
	t.voulu = tireur is Machine and tireur.conduit
	t.frein = Balistique.frein(arme, _monde())
	t.trace = arme.echauffe <= 0.0 or tirs.size() % 3 == 0
	t.vie = arme.portee * (1.6 if arme.obus != DonneesArme.Obus.AUCUN else 1.25) * allonge / arme.vitesse_projectile if not arme.largage or arme.type == DonneesArme.Type.MISSILE else 25.0
	if arme.type == DonneesArme.Type.MISSILE:
		t.vie *= 1.7
	t.moteur = t.vie * Physique.reglages().missile_moteur
	t.degats = arme.degats * bonus
	t.camp = camp
	t.arme = arme
	t.cible = cible
	t.visait = cible != null
	t.perce = arme.perce
	tirs.append(t)

func _process(delta: float) -> void:
	_tour += 1
	var i := 0
	while i < tirs.size():
		var t := tirs[i]
		t.vie -= delta
		t.age += delta
		if t.arme.type == DonneesArme.Type.MISSILE:
			_guider(t, delta)
		if t.age < 0.0: # abattu
			tirs[i] = tirs[-1]
			tirs.pop_back()
			continue
		var avant := t.pos
		t.vit.y -= t.arme.chute * _pesanteur() * delta
		if t.frein > 0.0:
			t.vit /= 1.0 + t.frein * t.vit.length() * delta
		t.pos += t.vit * delta
		if t.vie <= 0.0 or t.arme.proximite > 0.0 and t.age > 0.15 and not t.fantome and _frole(t) or _touche(t, avant, i):
			if t.arme.zone > 0.0 and (t.vie > 0.0 or t.arme.proximite > 0.0 or t.arme.type == DonneesArme.Type.MISSILE or t.arme.chute > 0.0):
				_souffle(t)
			elif t.vie <= 0.0 and t.arme.type == DonneesArme.Type.MISSILE:
				_fx().etincelles(t.pos, t.arme.couleur, 5)
			tirs[i] = tirs[-1]
			tirs.pop_back()
			continue
		i += 1
	_dessiner()

## Un ennemi à portée d'une grenade : elle éclate.
func _frole(t: Tir) -> bool:
	return partie.flottes[1 - t.camp].any(func(v: Vaisseau) -> bool: return t.pos.distance_to(v.position) - v.demi_large < t.arme.proximite)

## Explosion en zone : les dégâts baissent avec la distance.
func _souffle(t: Tir) -> void:
	_boum(t.pos, t.arme)
	if t.fantome:
		return
	if t.arme.coupe == DonneesArme.Coupe.MAGNETIQUE: # elle détraque aussi les missiles qui passent
		_detraquer(t)
	for v: Vaisseau in partie.flottes[1 - t.camp].duplicate():
		var d := t.pos.distance_to(v.position) - v.demi_large
		if d < t.arme.zone and not v in t.deja:
			v.encaisser(t.degats * lerpf(0.8, 0.3, clampf(d / t.arme.zone, 0.0, 1.0)), t.arme, t.pos, Vector3.ZERO, t.arme.zone)

func _boum(p: Vector3, arme: DonneesArme) -> void:
	var fx := _fx()
	if arme.coupe != DonneesArme.Coupe.RIEN: # une impulsion, pas une boule de feu
		fx.onde(p, arme.zone * 1.3, arme.couleur)
		fx.onde(p, arme.zone * 0.8, Color.WHITE)
		for i in 5:
			fx.arc(p, p + Effets._hasard() * arme.zone * randf_range(0.5, 0.95), arme.couleur, 1.4)
		fx.eclair(p, arme.couleur, 3.5, arme.zone * 4.0, 0.25)
		Sons.jouer_ici("impulsion", p, 0.7)
		return
	fx.onde(p, arme.zone * 1.2, arme.couleur)
	fx.etincelles(p, arme.couleur, int(clampf(arme.zone * 0.5, 6, 24)), arme.zone * 2.4, 0.5, 2.6)
	fx.etincelles(p, Color("ffe795"), int(clampf(arme.zone * 0.25, 3, 12)), arme.zone * 1.6, 0.35, 2.0)
	if arme.zone > 24.0:
		fx.eclair(p, arme.couleur, 3.0, arme.zone * 4.0, 0.2)
	Sons.jouer_ici("explosion", p, clampf(arme.zone / 45.0, 0.25, 0.9))

## L'impulsion magnétique affole les missiles ennemis : ils perdent leur cible.
func _detraquer(t: Tir) -> void:
	for m in tirs:
		if m != t and m.camp != t.camp and m.arme.type == DonneesArme.Type.MISSILE and not m.fantome and m.pos.distance_to(t.pos) < t.arme.zone * 1.8:
			perdre(m)

func _chercher(t: Tir) -> Node3D:
	return partie.plus_proche(t.pos, 1 - t.camp, 350.0)

func _vitesse_de(n: Node3D) -> Vector3:
	return Autodirecteur.vitesse_de(n)

## Point visé sur une cible. Redéfini au sol.
func _place_de(n: Node3D) -> Vector3:
	return n.position

## Rien entre les deux points ?
func _voit(a: Vector3, b: Vector3) -> bool:
	return partie.voit(a, b)

# ------------------------------------------------------------------ guidage des missiles
func _guider(t: Tir, delta: float) -> void:
	if not is_instance_valid(t.cible) or not t.cible.vivant: # détruite en route
		t.cible = null
		if t.visait and t.arme.agilite > 0.0 and t.leurre == null and not t.perdu and t.arme.guidage != DonneesArme.Guidage.FIL:
			perdre(t)
	if not is_instance_valid(t.tireur):
		t.tireur = null
	if t.cible == null and t.leurre == null and not t.perdu and t.arme.agilite <= 0.0:
		t.cible = _chercher(t)
	if t.cible is Vaisseau and t.cible.invisible_pour(t.pos): # le missile perd sa cible
		if t.arme.agilite > 0.0:
			perdre(t)
		t.cible = null
	if t.cible and not leurres.actifs.is_empty() and _leurrable(t):
		var l := leurres.attirer(t)
		if l:
			tromper(t, l)
			_prevenir(t, Reseau.Missile.TROMPE)
	if t.leurre:
		if t.leurre.pos.distance_to(t.pos) < 16.0: # il explose sur le leurre
			t.vie = 0.0
		elif t.leurre.vie <= 0.0:
			t.leurre = null
			t.perdu = true
	if t.arme.agilite > 0.0:
		_piloter(t, delta)
	else:
		_suivre(t, delta)

## Est-ce à nous de dire si un leurre trompe ce missile ? Redéfini au sol.
func _leurrable(t: Tir) -> bool:
	return Reseau.simule_ici(t.cible)

## Les autres joueurs doivent savoir ce qui arrive à ce missile. Redéfini au sol.
func _prevenir(t: Tir, quoi: int) -> void:
	Reseau.missile_change(t, quoi)

## Ancienne manière, pour les petites torpilles : elles virent presque sur place.
func _suivre(t: Tir, delta: float) -> void:
	var vmax := t.arme.vitesse_projectile
	if (t.cible or t.leurre) and t.age > 0.25:
		var vise := t.leurre.pos if t.leurre else _place_de(t.cible) + _vitesse_de(t.cible) * clampf(t.pos.distance_to(t.cible.position) / vmax, 0.0, 1.0)
		t.vit = t.vit.move_toward((vise - t.pos).normalized() * vmax, vmax * 2.6 * delta)
	else:
		t.vit = t.vit.move_toward(t.vit.normalized() * vmax, vmax * delta)
	if _tour % 2 == 0:
		_fx().cube(t.pos, Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 6.0, Color("8393a8") if randf() < 0.6 else t.arme.couleur, 0.5, 1.8)

## Un vrai missile : il accélère, vire à son rythme, et peut perdre sa cible.
func _piloter(t: Tir, delta: float) -> void:
	var r := Leurres.reglages()
	var vmax := t.arme.vitesse_projectile
	var nez := t.vit.normalized()
	if t.cible and int(t.age * 5.0) != int((t.age - delta) * 5.0) and t.age > 0.5 and t.fantome == 0:
		var d := _place_de(t.cible) - t.pos
		var suit := d.length() < 40.0 or nez.angle_to(d) < deg_to_rad(r.angle_perdu)
		if suit and t.arme.guidage == DonneesArme.Guidage.LOURD:
			suit = _illumine(t)
		if suit and d.length() > 60.0 and t.arme.guidage != DonneesArme.Guidage.FIL:
			suit = _voit(t.pos, _place_de(t.cible))
		t.hors_vue = 0.0 if suit else t.hors_vue + 0.2
		if t.hors_vue >= r.temps_perdu:
			perdre(t)
			_prevenir(t, Reseau.Missile.PERDU)
	var brule := t.age < t.moteur # moteur éteint, il plane : c'est le moment de l'esquiver
	var vise := _but(t)
	if vise != Vector3.INF and t.age > 0.16:
		var veut := (vise - t.pos).normalized()
		var a := nez.angle_to(veut)
		var axe := nez.cross(veut)
		if a > 0.002 and axe.length() > 0.0001:
			nez = nez.rotated(axe.normalized(), minf(a, deg_to_rad(t.arme.agilite) * (1.0 if brule else Physique.reglages().missile_plane) * delta))
	t.vit = nez * (move_toward(t.vit.length(), vmax, vmax * 1.7 * delta) if brule else t.vit.length())
	if not brule:
		t.vit.y -= _pesanteur() * delta
	elif t.age > 0.12:
		_fx().cube(t.pos - nez * t.arme.longueur * 0.7, -nez * 40.0, Color("ffe795") if randf() < 0.5 else Color("f5ad38"), 0.12, 2.4)
		_fx().cube(t.pos - nez * t.arme.longueur, Effets._hasard() * 4.0, Color("8393a8") if randf() < 0.7 else Color("5c6b83"), randf_range(0.6, 1.0), randf_range(1.6, 2.6))

## Où il va, en visant devant une cible qui bouge. INF : tout droit.
func _but(t: Tir) -> Vector3:
	if t.leurre:
		return t.leurre.pos
	if t.perdu:
		return Vector3.INF
	if t.arme.guidage == DonneesArme.Guidage.FIL and t.tireur:
		return _point_fil(t)
	if t.cible == null:
		return Vector3.INF
	var p := _place_de(t.cible)
	return p + _vitesse_de(t.cible) * clampf(t.pos.distance_to(p) / t.arme.vitesse_projectile, 0.0, 1.6)

## Le missile filoguidé descend le long du viseur de son tireur. Redéfini au sol.
func _point_fil(t: Tir) -> Vector3:
	var v := t.tireur as Vaisseau
	if v == null:
		return Vector3.INF
	var main := v.tir_manuel and v.armes_en_main in ["", t.arme.nom]
	var c: Variant = v.cible_tir if main else t.cible
	if is_instance_valid(c) and c.vivant and not v.jumeau:
		return c.position + _vitesse_de(c) * clampf(t.pos.distance_to(c.position) / t.arme.vitesse_projectile, 0.0, 1.6)
	if not main and not v.jumeau:
		return Vector3.INF
	var dir := (v.point_tir - v.position).normalized()
	return v.position + dir * (maxf((t.pos - v.position).dot(dir), 0.0) + 140.0)

## Le tireur d'un missile lourd garde-t-il la cible sous son radar ? Redéfini au sol.
func _illumine(t: Tir) -> bool:
	var v := t.tireur as Vaisseau
	if v == null or not v.vivant or v.armature.hors_service("3_radar"):
		return false
	if v.conduit and v.tir_manuel and v.armes_en_main in ["", t.arme.nom]:
		return v.tient(t.arme, t.cible)
	return v.position.distance_to(t.cible.position) < t.arme.portee * 1.6 and _voit(v.position, t.cible.position)

func tromper(t: Tir, l: Leurres.Leurre) -> void:
	if t.cible and t.cible.get("conduit"):
		_dire(t.pos.lerp(l.pos, 0.5), "Leurré")
	t.leurre = l
	t.cible = null

func perdre(t: Tir) -> void:
	if t.cible and is_instance_valid(t.cible) and t.cible.get("conduit"):
		_dire(t.pos, "Semé")
	t.cible = null
	t.perdu = true
	t.vie = minf(t.vie, 1.6)

func _dire(p: Vector3, texte: String) -> void:
	partie.interface.texte_flottant(texte, p, Jeu.VERT)

## Un laser de défense l'a touché. Renvoie vrai s'il est détruit.
func blesser_missile(t: Tir, d: float) -> bool:
	t.pv -= d
	if t.pv > 0.0:
		return false
	abattre(t)
	_prevenir(t, Reseau.Missile.ABATTU)
	return true

func abattre(t: Tir) -> void:
	_fx().etincelles(t.pos, Color("ffe795"), 9, 70.0, 0.4, 2.2)
	_fx().onde(t.pos, 14.0, t.arme.couleur)
	Sons.jouer_ici("explosion", t.pos, 0.3)
	t.age = -1.0e9 # retiré à la prochaine image

## Missiles en route vers n, du plus proche au plus lointain.
func menaces(n: Node3D) -> Array[Tir]:
	var l: Array[Tir] = []
	for t in tirs:
		if t.missile() and t.cible == n and t.age >= 0.0:
			l.append(t)
		elif t.missile() and t.arme.guidage == DonneesArme.Guidage.FIL and t.cible == null and not t.perdu and t.age >= 0.0 and is_instance_valid(t.tireur) and t.tireur != n and _passe_pres(t, n):
			l.append(t)
	l.sort_custom(func(a: Tir, b: Tir) -> bool: return a.pos.distance_squared_to(n.position) < b.pos.distance_squared_to(n.position))
	return l

func _passe_pres(t: Tir, n: Node3D) -> bool:
	if "camp" in n and n.camp == t.camp:
		return false
	var d := n.position - t.pos
	return d.length() < 700.0 and t.vit.normalized().dot(d.normalized()) > 0.96

## Le missile ennemi le plus proche de p, pour les lasers de défense.
func missile_a_abattre(p: Vector3, camp: int, portee: float) -> Tir:
	var mieux: Tir = null
	for t in tirs:
		if t.camp != camp and t.missile() and not t.perdu and t.leurre == null and t.age >= 0.0 and t.pos.distance_to(p) < portee and (p - t.pos).dot(t.vit) > 0.0:
			portee = t.pos.distance_to(p)
			mieux = t
	return mieux

func _touche(t: Tir, avant: Vector3, i: int) -> bool:
	if t.fantome:
		return _fantome_touche(t, avant, i)
	for v: Vaisseau in partie.flottes[1 - t.camp]:
		var d := Geometry3D.get_closest_point_to_segment(v.position, avant, t.pos) - v.position # au plus près pendant l'image : un tir rapide ne saute pas sa cible
		if d.x * d.x + d.z * d.z > v.portee_choc2:
			continue
		if absf(d.y) < v.demi_haut + 10.0 and v.contient(avant, t.pos):
			if v in t.deja:
				continue
			var d_impact := (t.vit - v.vitesse()) / t.arme.vitesse_projectile if t.arme.obus != DonneesArme.Obus.AUCUN else t.vit.normalized()
			var impact := v.encaisser(t.degats, t.arme, t.pos, d_impact)
			t.deja.append(v)
			if is_instance_valid(t.tireur) and t.tireur is Vaisseau and t.tireur.conduit:
				annoncer(impact, v, t.pos)
			if impact == Balistique.Impact.RICOCHET and _ricocher(t, v):
				continue
			if t.perce > 0:
				t.perce -= 1
				continue
			return true
	if t.camp == Vaisseau.ENNEMI:
		for d in partie.drones_en_vol():
			if Geometry3D.get_closest_point_to_segment(d.position, avant, t.pos).distance_to(d.position) < Drone.RAYON:
				d.encaisser(t.degats, t.arme, t.pos)
				return true
	elif Reseau.actif() and _drone_distant(t, avant):
		return true
	# les astéroïdes arrêtent les tirs : on peut s'en servir de couvert
	if (i + _tour) % 2 == 0 and partie.terrain.dans_rocher(t.pos, 0.82):
		partie.effets.etincelles(t.pos, Color("8e7763"), 4, 30.0)
		return true
	return false

var _dit := {} ## cible -> jusqu'à quand se taire
## Ce que le blindage a fait de l'obus, près de l'impact. Pas plus d'une fois par seconde et par cible.
func annoncer(impact: int, c: Node3D, ou: Vector3) -> void:
	var texte: String = Balistique.TEXTES[impact]
	var n := Time.get_ticks_msec()
	if texte == "" or _dit.get(c.get_instance_id(), 0) > n:
		return
	if _dit.size() > 60:
		_dit.clear()
	_dit[c.get_instance_id()] = n + 1000
	_crier(ou, texte)

func _crier(ou: Vector3, texte: String) -> void:
	partie.interface.texte_flottant(texte, ou, Jeu.TEXTE_DOUX)

## Il repart de travers, affaibli.
func _ricocher(t: Tir, c: Node3D) -> bool:
	if t.arme.plombs > 1:
		return false
	var v := t.vit.length()
	var dehors := (t.pos - c.position).normalized()
	t.vit = (t.vit / v + dehors * randf_range(0.25, 0.55) + Effets._hasard() * 0.12).normalized() * v * 0.6
	t.degats *= 0.35
	t.vie = minf(t.vie, 0.6)
	t.trace = true
	return true

func _drone_distant(t: Tir, avant: Vector3) -> bool:
	for v: Vaisseau in partie.flottes[1]:
		if v.jumeau:
			for d in v.jumeau.drones:
				if Geometry3D.get_closest_point_to_segment(d.position, avant, t.pos).distance_to(d.position) < Drone.RAYON:
					_fx().etincelles(d.position, Color("f5ad38"), 3, 50.0)
					Reseau.toucher_drone(v.jumeau, d.k, t.degats)
					return true
	return false

## L'image d'un tir s'arrête sur ce qu'elle rencontre, sans rien abîmer.
func _fantome_touche(t: Tir, avant: Vector3, i: int) -> bool:
	for v: Vaisseau in partie.flottes[0] + partie.flottes[1] + partie.amis:
		if v.jumeau and v.jumeau.peer == t.fantome or t.age < 0.05:
			continue
		var d := Geometry3D.get_closest_point_to_segment(v.position, avant, t.pos) - v.position
		if d.x * d.x + d.z * d.z < v.portee_choc2 and absf(d.y) < v.demi_haut + 10.0 and v.contient(avant, t.pos):
			_fx().etincelles(t.pos, t.arme.couleur, 3, 45.0)
			return true
	return (i + _tour) % 2 == 0 and partie.terrain.dans_rocher(t.pos, 0.82)

func _dessiner() -> void:
	var n := 0
	for t in tirs:
		var z := t.vit.normalized()
		var x := Vector3(z.z, 0, -z.x).normalized()
		if x == Vector3.ZERO: # tout droit vers le haut
			x = Vector3.RIGHT
		var y := z.cross(x)
		var e := t.arme.epaisseur
		var l := t.arme.longueur
		if t.missile() and t.arme.agilite > 0.0 and n < MAX - 5: # corps, tête, et ailettes en croix
			_poser(n, x * e, y * e, z * l, t.pos, Color("d8e4e6"))
			_poser(n + 1, x * e * 1.08, y * e * 1.08, z * l * 0.24, t.pos + z * l * 0.42, t.arme.couleur)
			_poser(n + 2, x * e * 3.0, y * e * 0.3, z * l * 0.22, t.pos - z * l * 0.38, Color("8393a8"))
			_poser(n + 3, x * e * 0.3, y * e * 3.0, z * l * 0.22, t.pos - z * l * 0.38, Color("8393a8"))
			n += 4
			continue
		if n >= MAX:
			break
		if not t.trace:
			e *= 0.6
			l *= 0.45
		_poser(n, x * e, y * e, z * l, t.pos, t.arme.couleur if t.trace else t.arme.couleur.darkened(0.35))
		n += 1
	_mm.visible_instance_count = n
	if n > 0:
		_mm.buffer = _tampon

func _poser(i: int, x: Vector3, y: Vector3, z: Vector3, p: Vector3, c: Color) -> void:
	var o := i * 16
	_tampon[o] = x.x; _tampon[o + 1] = y.x; _tampon[o + 2] = z.x; _tampon[o + 3] = p.x
	_tampon[o + 4] = x.y; _tampon[o + 5] = y.y; _tampon[o + 6] = z.y; _tampon[o + 7] = p.y
	_tampon[o + 8] = x.z; _tampon[o + 9] = y.z; _tampon[o + 10] = z.z; _tampon[o + 11] = p.z
	_tampon[o + 12] = c.r; _tampon[o + 13] = c.g; _tampon[o + 14] = c.b; _tampon[o + 15] = 1.0
