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

var partie: Partie
var tirs: Array[Tir] = []
var _mm := MultiMesh.new()
var _tampon := PackedFloat32Array()
var _tour := 0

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
	mi.custom_aabb = AABB(Vector3.ONE * -9000, Vector3.ONE * 18000)
	add_child(mi)

func tirer(arme: DonneesArme, pos: Vector3, dir: Vector3, camp: int, bonus: float, cible: Node3D, vit_tireur: Vector3, allonge := 1.0) -> void:
	if Reseau.actif() and partie != null and partie == Reseau.monde:
		Reseau.tir_parti(arme, pos, dir, vit_tireur, allonge, camp, cible)
	for k in arme.plombs:
		_un_tir(arme, pos, dir, camp, bonus, cible, vit_tireur, allonge)

## Le tir d'un autre joueur : il vole et il éclate, mais c'est le tireur qui dit s'il a touché.
func montrer(arme: DonneesArme, pos: Vector3, dir: Vector3, vit_tireur: Vector3, allonge: float, camp: int, cible: Node3D, peer: int) -> void:
	for k in arme.plombs:
		var n := tirs.size()
		_un_tir(arme, pos, dir, camp, 0.0, cible, vit_tireur, allonge)
		if tirs.size() > n:
			tirs[-1].fantome = peer

## Les effets de la scène. Redéfini au sol.
func _fx() -> Effets:
	return partie.effets

func _un_tir(arme: DonneesArme, pos: Vector3, dir: Vector3, camp: int, bonus: float, cible: Node3D, vit_tireur: Vector3, allonge := 1.0) -> void:
	if tirs.size() >= MAX:
		return
	var t := Tir.new()
	var ecart := deg_to_rad(arme.dispersion)
	dir = dir.rotated(Vector3.UP, randf_range(-ecart, ecart))
	if arme.plombs > 1:
		dir = (dir + Vector3.UP * randf_range(-ecart, ecart) * 0.7).normalized()
	t.pos = pos
	t.vit = dir * arme.vitesse_projectile
	if arme.type == DonneesArme.Type.MISSILE:
		t.vit = (dir + Vector3(randf() - 0.5, 0.7, randf() - 0.5)).normalized() * arme.vitesse_projectile * 0.4 + vit_tireur
	t.vie = arme.portee * 1.25 * allonge / arme.vitesse_projectile
	if arme.type == DonneesArme.Type.MISSILE:
		t.vie *= 1.7
	t.degats = arme.degats * bonus
	t.camp = camp
	t.arme = arme
	t.cible = cible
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
		var avant := t.pos
		t.vit.y -= t.arme.chute * delta
		t.pos += t.vit * delta
		if t.vie <= 0.0 or _touche(t, avant, i):
			if t.arme.zone > 0.0 and (t.vie > 0.0 or t.arme.type == DonneesArme.Type.MISSILE or t.arme.chute > 0.0):
				_souffle(t)
			elif t.vie <= 0.0 and t.arme.type == DonneesArme.Type.MISSILE:
				_fx().etincelles(t.pos, t.arme.couleur, 5)
			tirs[i] = tirs[-1]
			tirs.pop_back()
			continue
		i += 1
	_dessiner()

## Explosion en zone : les dégâts baissent avec la distance.
func _souffle(t: Tir) -> void:
	_boum(t.pos, t.arme)
	if t.fantome:
		return
	for v: Vaisseau in partie.flottes[1 - t.camp].duplicate():
		var d := t.pos.distance_to(v.position) - v.demi_large
		if d < t.arme.zone and not v in t.deja:
			v.encaisser(t.degats * lerpf(0.8, 0.3, clampf(d / t.arme.zone, 0.0, 1.0)), t.arme, t.pos, Vector3.ZERO, t.arme.zone)

func _boum(p: Vector3, arme: DonneesArme) -> void:
	var fx := _fx()
	fx.onde(p, arme.zone * 1.2, arme.couleur)
	fx.etincelles(p, arme.couleur, int(clampf(arme.zone * 0.5, 6, 24)), arme.zone * 2.4, 0.5, 2.6)
	fx.etincelles(p, Color("ffe795"), int(clampf(arme.zone * 0.25, 3, 12)), arme.zone * 1.6, 0.35, 2.0)
	if arme.zone > 24.0:
		fx.eclair(p, arme.couleur, 3.0, arme.zone * 4.0, 0.2)
	Sons.jouer_ici("explosion", p, clampf(arme.zone / 45.0, 0.25, 0.9))

func _chercher(t: Tir) -> Node3D:
	return partie.plus_proche(t.pos, 1 - t.camp, 350.0)

func _vitesse_de(n: Node3D) -> Vector3:
	return n.vel

func _guider(t: Tir, delta: float) -> void:
	if t.cible == null or not is_instance_valid(t.cible) or not t.cible.vivant:
		t.cible = _chercher(t)
	if t.cible is Vaisseau and t.cible.invisible_pour(t.pos): # le missile perd sa cible
		t.cible = null
	var vmax := t.arme.vitesse_projectile
	if t.cible and t.age > 0.25:
		var vise := t.cible.position + _vitesse_de(t.cible) * clampf(t.pos.distance_to(t.cible.position) / vmax, 0.0, 1.0)
		var dir := (vise - t.pos).normalized()
		t.vit = t.vit.move_toward(dir * vmax, vmax * 2.6 * delta)
	else:
		t.vit = t.vit.move_toward(t.vit.normalized() * vmax, vmax * delta)
	if _tour % 2 == 0:
		_fx().cube(t.pos, Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 6.0, Color("8393a8") if randf() < 0.6 else t.arme.couleur, 0.5, 1.8)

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
			v.encaisser(t.degats, t.arme, t.pos, t.vit.normalized())
			t.deja.append(v)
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
	var n := tirs.size()
	for i in n:
		var t := tirs[i]
		var z := t.vit.normalized()
		var x := Vector3(z.z, 0, -z.x).normalized()
		var y := z.cross(x)
		var e := t.arme.epaisseur
		var l := t.arme.longueur
		var o := i * 16
		_tampon[o] = x.x * e; _tampon[o + 1] = y.x * e; _tampon[o + 2] = z.x * l; _tampon[o + 3] = t.pos.x
		_tampon[o + 4] = x.y * e; _tampon[o + 5] = y.y * e; _tampon[o + 6] = z.y * l; _tampon[o + 7] = t.pos.y
		_tampon[o + 8] = x.z * e; _tampon[o + 9] = y.z * e; _tampon[o + 10] = z.z * l; _tampon[o + 11] = t.pos.z
		var c := t.arme.couleur
		_tampon[o + 12] = c.r; _tampon[o + 13] = c.g; _tampon[o + 14] = c.b; _tampon[o + 15] = 1.0
	_mm.visible_instance_count = n
	if n > 0:
		_mm.buffer = _tampon
