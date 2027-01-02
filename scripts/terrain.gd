## Fabrique la carte : astéroïdes, nébuleuses, épaves, station et planètes.
class_name Terrain
extends Node3D

const CASE := 256.0

## Aucun astéroïde à moins de cette distance du bord de la zone.
const MARGE_BORD := 700.0

var secteur: DonneesSecteur
var station_pos := Vector3.ZERO
var positions_nids: Array[Vector3] = []
var rochers: Array[Dictionary] = []     ## {pos, rayon, noeud, vitesse}
var nebuleuses: Array[Dictionary] = []  ## {pos, rayon}
var epaves: Array[Dictionary] = []      ## {pos, noeud, temps}
## Planètes où l'on peut descendre : {pos, rayon, zone, fiche}. Une par fichier de donnees/planetes/.
var planetes: Array[Dictionary] = []
var _grille := {}
var _matiere := ShaderMaterial.new()
var _poussiere: ShaderMaterial
var _station: Node3D

func generer(s: DonneesSecteur) -> void:
	secteur = s
	var rng := RandomNumberGenerator.new()
	rng.seed = s.graine if s.graine != 0 else randi()
	_matiere.shader = preload("res://shaders/voxel.gdshader")
	_matiere.set_shader_parameter("couleur_reacteur", Color("283044"))
	var m := s.taille * 0.5

	# le joueur commence dans un coin, les nids sont répartis en éventail à l'opposé
	station_pos = Vector3(-m * 0.72, 0, m * 0.72)
	for i in s.nombre_nids:
		var a := lerpf(0.06, 0.94, (i + 0.5) / s.nombre_nids) * PI * 0.5
		var r := s.taille * rng.randf_range(0.62, 0.76)
		if s.nombre_nids > 1 and i == s.nombre_nids / 2:
			r = s.taille * 0.95
		var p := station_pos + Vector3(sin(a), 0, -cos(a)) * r
		p = p.clamp(Vector3.ONE * -m * 0.86, Vector3.ONE * m * 0.86)
		p.y = [0.0, 200.0, -200.0][i % 3] # chaque nid est à une altitude différente
		positions_nids.append(p)
	_placer_modele("station", station_pos + Vector3(0, -26, 0), 0.4)
	_station = get_child(-1)

	if s.mondes: # les vraies planètes d'abord : rien ne doit naître dedans
		_mondes(rng, m)
	for c in s.champs_asteroides:
		var ou := _point_libre(rng, m * 0.9, 620.0)
		if s.mondes and c == 0: # un champ près du port, pour les premiers pas
			ou = station_pos + Vector3(rng.randf_range(1000, 1300), 0, -rng.randf_range(350, 700))
		_champ_asteroides(rng, ou, s.asteroides_par_champ, s.etalement)
	for i in s.rochers_fond: # rochers lointains, au-dessous du plan : ils donnent la profondeur
		var p := Vector3(rng.randf_range(-m, m) * 1.2, rng.randf_range(-900, -260), rng.randf_range(-m, m) * 1.2)
		_rocher(rng, p, rng.randf_range(0.8, 2.6), false)
	for i in s.nebuleuses:
		_nebuleuse(rng, _point_libre(rng, m * 0.8, 750.0), rng.randf_range(330.0, 560.0))
	for i in s.epaves:
		var p := _point_libre(rng, m * 0.85, 450.0)
		_placer_modele("epave", p, rng.randf() * TAU)
		var n: Node3D = get_child(-1)
		n.rotation.z = rng.randf_range(-0.5, 0.5)
		epaves.append({"pos": p, "noeud": n, "temps": 0.0, "num": i})
	if not s.mondes:
		_planetes(rng, m)
	_creer_poussiere()

func _point_libre(rng: RandomNumberGenerator, m: float, ecart: float) -> Vector3:
	var p := Vector3.ZERO
	for essai in 40:
		p = Vector3(rng.randf_range(-m, m), 0, rng.randf_range(-m, m))
		var ok := p.distance_to(station_pos) > ecart + 150.0
		for n in positions_nids:
			ok = ok and p.distance_to(n) > ecart * 0.8
		for a in planetes if secteur.mondes else []:
			ok = ok and p.distance_to(a.pos) > a.rayon + ecart + 300.0
		if ok:
			break
	return p

func _placer_modele(nom: String, p: Vector3, angle: float) -> void:
	var n := MeshInstance3D.new()
	n.mesh = LecteurVox.charger("res://modeles/%s.vox" % nom).maillage
	n.material_override = _matiere
	n.position = p
	n.rotation.y = angle
	add_child(n)

func _champ_asteroides(rng: RandomNumberGenerator, centre: Vector3, nb: int, etale := 1.0) -> void:
	var axe := Vector3(1, 0, 0).rotated(Vector3.UP, rng.randf() * TAU)
	var travers := axe.rotated(Vector3.UP, PI / 2)
	for i in nb:
		for essai in 8:
			var p := centre + axe * rng.randfn(0.0, 260.0) * etale + travers * rng.randfn(0.0, 110.0) * etale
			p.y = clampf(rng.randfn(0.0, 110.0), -260.0, 260.0)
			var e := 0.7 + pow(rng.randf(), 2.5) * 2.0
			var libre := true
			for r in rochers:
				if p.distance_to(r.pos) < r.rayon + 24.0 * e + 26.0:
					libre = false
					break
			if libre:
				_rocher(rng, p, e, true)
				break

func _rocher(rng: RandomNumberGenerator, p: Vector3, echelle: float, solide: bool) -> void:
	if secteur.mondes and altitude_sur(monde_proche(p), p) < 420.0: # pas de rocher dans l'air d'une planète
		return
	if secteur.mondes: # ni hors de la zone : on ne doit pas mourir pour l'avoir miné
		var bord := secteur.taille * 0.5 - MARGE_BORD
		if maxf(absf(p.x), absf(p.z)) > bord:
			return
	var num := 1 + (rng.randi() % 2 if rng.randf() < 0.75 else 2 + rng.randi() % 2)
	var mod := LecteurVox.charger("res://modeles/asteroide_%d.vox" % num)
	if num > 2:
		echelle = minf(echelle, 1.5)
	var n := MeshInstance3D.new()
	n.mesh = mod.maillage
	n.material_override = _matiere
	n.scale = Vector3.ONE * echelle
	n.position = p + Vector3(0, rng.randf_range(-6, 6) if solide else 0.0, 0)
	n.rotation = Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4))
	if not solide:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	var rayon := (mod.taille.x + mod.taille.z) * 0.25 * echelle
	var id := rochers.size()
	rochers.append({"pos": n.position, "rayon": rayon if solide else 0.0, "noeud": n, "vitesse": rng.randf_range(-0.09, 0.09)})
	if solide:
		var a := Vector2i(floori((p.x - rayon) / CASE), floori((p.z - rayon) / CASE))
		var b := Vector2i(floori((p.x + rayon) / CASE), floori((p.z + rayon) / CASE))
		for x in range(a.x, b.x + 1):
			for z in range(a.y, b.y + 1):
				var c := Vector2i(x, z)
				if not _grille.has(c):
					_grille[c] = PackedInt32Array()
				_grille[c].append(id)

func _nebuleuse(rng: RandomNumberGenerator, p: Vector3, rayon: float) -> void:
	var coul := [Color("7c3277"), Color("125560"), Color("38307a")][rng.randi() % 3] as Color
	for i in 3: # trois nappes superposées pour donner du volume
		var n := MeshInstance3D.new()
		var q := PlaneMesh.new()
		q.size = Vector2.ONE * rayon * 2.5
		n.mesh = q
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/nuee.gdshader")
		m.set_shader_parameter("couleur", coul.lightened(0.12 * i))
		n.material_override = m
		n.position = p + Vector3(0, -130 + i * 50, 0)
		n.rotation.y = rng.randf() * TAU
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
	nebuleuses.append({"pos": p, "rayon": rayon})

func _planetes(rng: RandomNumberGenerator, m: float) -> void:
	for f: DonneesSurface in Jeu.planetes():
		var pos := Vector3(f.place.x * m, -f.profondeur, f.place.y * m)
		_globe(rng, pos, f.rayon, [f.globe_sombre, f.globe_moyen, f.globe_clair, f.globe_halo], f.bandes, 0.72)
		planetes.append({"pos": pos, "rayon": f.rayon, "zone": maxf(f.rayon * 1.15, 480.0), "fiche": f})
	# une géante gazeuse au loin, pour le décor
	_globe(rng, Vector3(m * 0.16, -3300, -m * 0.12), 1150.0, [Color("22255a"), Color("7c3277"), Color("b8a283"), Color("9d78f2")], 5.0, 0.30)

## Les planètes de l'aventure, à l'échelle : chacune a sa taille, et on peut en faire le tour.
func _mondes(rng: RandomNumberGenerator, m: float) -> void:
	for f: DonneesSurface in Jeu.planetes():
		var pos := Vector3(f.place_monde.x * m, f.altitude_monde, f.place_monde.y * m)
		var r := f.rayon_monde
		_globe(rng, pos, r, [f.globe_sombre, f.globe_moyen, f.globe_clair, f.globe_halo], f.bandes, 0.72, 5.0 + r / 700.0)
		_atmosphere(pos, r, f)
		planetes.append({"pos": pos, "rayon": r, "zone": r + ORBITE, "fiche": f})
	_globe(rng, Vector3(m * 1.3, -m * 0.56, -m * 2.7), m * 0.69, [Color("22255a"), Color("7c3277"), Color("b8a283"), Color("9d78f2")], 5.0, 0.30)

## Hauteur au-dessus du sol où l'on est « autour » d'une planète, et où l'air commence à chauffer la coque.
const ORBITE := 700.0
const AIR := 330.0
## Plus bas, on descend pour de bon. Un vaisseau qui ne peut pas se poser glisse à cette altitude.
const ENTREE := 170.0

## Couche de nuages et liseré d'air autour d'un monde.
func _atmosphere(pos: Vector3, r: float, f: DonneesSurface) -> void:
	var n := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radial_segments = 96
	s.rings = 48
	n.mesh = s
	n.scale = Vector3.ONE * (r + 45.0) * 2.0
	n.position = pos
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/nuages.gdshader")
	mat.set_shader_parameter("teinte", f.nuages[-1])
	mat.set_shader_parameter("halo", f.globe_halo)
	mat.set_shader_parameter("rayon", r)
	mat.set_shader_parameter("graine", float(f.graine % 97))
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)

## Une planète cache-t-elle ce point ?
func cache_par_monde(oeil: Vector3, p: Vector3) -> bool:
	var d := p - oeil
	var l := d.length()
	for a in planetes if secteur.mondes else []:
		var t := clampf((a.pos - oeil).dot(d / l), 0.0, l)
		if (oeil + d / l * t).distance_to(a.pos) < a.rayon * 0.995 and p.distance_to(a.pos) > a.rayon * 1.2:
			return true
	return false

## Altitude au-dessus d'une planète.
static func altitude_sur(a: Dictionary, p: Vector3) -> float:
	return p.distance_to(a.pos) - a.rayon

## Planète la plus proche d'un point : {pos, rayon, zone, fiche}. Vide si les planètes ne sont qu'un décor.
func monde_proche(p: Vector3) -> Dictionary:
	var mieux := {}
	for a in planetes if secteur.mondes else []:
		if mieux.is_empty() or altitude_sur(a, p) < altitude_sur(mieux, p):
			mieux = a
	return mieux

func _globe(rng: RandomNumberGenerator, pos: Vector3, r: float, couleurs: Array, bandes: float, lumiere: float, grain := 0.0) -> void:
	var n := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radial_segments = 48 if r < 700.0 else 128
	s.rings = 24 if r < 700.0 else 64
	n.mesh = s
	n.scale = Vector3.ONE * r * 2.0
	n.position = pos
	n.rotation = Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.5, 0.5))
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/planete.gdshader")
	for k in 4:
		mat.set_shader_parameter(["sombre", "moyen", "clair", "halo"][k], couleurs[k])
	mat.set_shader_parameter("bandes", bandes)
	mat.set_shader_parameter("luminosite", lumiere)
	mat.set_shader_parameter("pixels", r / grain if grain > 0.0 else 0.0)
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)

## Planète au-dessus de laquelle se trouve un point, ou dictionnaire vide.
func planete_sous(p: Vector3) -> Dictionary:
	for a in planetes:
		if (p.distance_to(a.pos) if secteur.mondes else Vector2(p.x - a.pos.x, p.z - a.pos.z).length()) < a.zone:
			return a
	return {}

## Petites poussières autour de la caméra : elles font sentir la vitesse.
func _creer_poussiere() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var c := BoxMesh.new()
	c.size = Vector3.ONE * 1.5
	mm.mesh = c
	mm.instance_count = 420
	for i in 420:
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(randf() * 1800.0, randf_range(-260, 60), randf() * 1800.0)))
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform vec3 centre;
void vertex() {
	vec3 p = MODEL_MATRIX[3].xyz;
	vec2 q = mod(p.xz - centre.xz, 1800.0) - 900.0 + centre.xz;
	VERTEX = (VIEW_MATRIX * vec4(VERTEX + vec3(q.x, p.y, q.y), 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}
void fragment() { ALBEDO = vec3(0.10, 0.14, 0.22); }"""
	_poussiere = ShaderMaterial.new()
	_poussiere.shader = sh
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = _poussiere
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3.ONE * -20000, Vector3.ONE * 40000)
	add_child(n)
	var regler := func() -> void:
		mm.visible_instance_count = int(420 * maxf(Video.niveau().decor, 0.4))
		var part: float = Video.niveau().distance
		for r in rochers: # au loin, un astéroïde ne fait plus que quelques pixels
			if is_instance_valid(r.noeud):
				r.noeud.visibility_range_end = 0.0 if part >= 1.0 else 11000.0 * part
	Video.change.connect(regler)
	tree_exited.connect(func() -> void:
		if is_queued_for_deletion() and Video.change.is_connected(regler):
			Video.change.disconnect(regler))
	regler.call()

func suivre_camera(centre: Vector3) -> void:
	_poussiere.set_shader_parameter("centre", centre)

func _process(delta: float) -> void:
	for r in rochers:
		if absf(r.vitesse) > 0.03:
			r.noeud.rotate_y(r.vitesse * delta)
	if _station:
		_station.rotate_y(0.03 * delta)

# ------------------------------------------------------------------ questions posées par le reste du jeu
func _voisins(p: Vector3) -> PackedInt32Array:
	return _grille.get(Vector2i(floori(p.x / CASE), floori(p.z / CASE)), PackedInt32Array())

## Étire les champs en hauteur, et rend solides les rochers du fond : on peut maintenant y aller.
func etirer(k: float) -> void:
	for id in rochers.size():
		var r := rochers[id]
		if r.rayon > 0.0:
			r.pos.y *= k
			r.noeud.position.y = r.pos.y
		elif r.noeud.visible:
			var t: Vector3 = r.noeud.mesh.get_aabb().size * r.noeud.scale.x
			r.rayon = (t.x + t.z) * 0.25
			for x in range(floori((r.pos.x - r.rayon) / CASE), floori((r.pos.x + r.rayon) / CASE) + 1):
				for z in range(floori((r.pos.z - r.rayon) / CASE), floori((r.pos.z + r.rayon) / CASE) + 1):
					var c := Vector2i(x, z)
					if not _grille.has(c):
						_grille[c] = PackedInt32Array()
					_grille[c].append(id)

## Efface un astéroïde vidé de son minerai.
func retirer_rocher(id: int) -> void:
	var r := rochers[id]
	r.rayon = 0.0
	r.vitesse = 0.0
	r.noeud.visible = false
	for c: Vector2i in _grille:
		var liste: PackedInt32Array = _grille[c]
		var k := liste.find(id)
		if k >= 0:
			liste.remove_at(k)
			_grille[c] = liste

## Premier astéroïde touché par un rayon : {id, point}, ou dictionnaire vide.
func viser_rocher(a: Vector3, dir: Vector3, portee: float, marge := 0.0) -> Dictionary:
	var mieux := {}
	var tmin := portee
	for id in rochers.size():
		var r := rochers[id]
		if r.rayon <= 0.0:
			continue
		var d: Vector3 = r.pos - a
		var t := d.dot(dir)
		if t < 0.0 or t - r.rayon > tmin:
			continue
		var ecart2 := d.length_squared() - t * t
		var ray2: float = (r.rayon + marge) * (r.rayon + marge)
		if ecart2 > ray2:
			continue
		var touche := t - sqrt(ray2 - ecart2)
		if touche < tmin:
			tmin = touche
			mieux = {"id": id, "point": a + dir * touche}
	return mieux

## Astéroïdes à portée d'un vaisseau, même à cheval sur plusieurs cases.
func rochers_autour(p: Vector3, r: float) -> Array[int]:
	var l: Array[int] = []
	for x in [-r, 0.0, r]:
		for z in [-r, 0.0, r]:
			for id in _voisins(p + Vector3(x, 0, z)):
				if not id in l and rochers[id].rayon > 0.0:
					l.append(id)
	return l

func dans_rocher(p: Vector3, facteur := 1.0) -> bool:
	for id in _voisins(p):
		var r := rochers[id]
		var dx: float = p.x - r.pos.x
		var dz: float = p.z - r.pos.z
		var ray: float = r.rayon * facteur
		var dy: float = p.y - r.pos.y
		if dx * dx + dy * dy + dz * dz < ray * ray:
			return true
	return false

func dans_nebuleuse(p: Vector3) -> bool:
	for n in nebuleuses:
		if Vector2(p.x - n.pos.x, p.z - n.pos.z).length() < n.rayon * 0.85 and absf(p.y) < 140.0: # on peut passer au-dessus ou au-dessous
			return true
	return false

## Direction à suivre pour contourner le rocher qui se trouve devant.
func evitement(v: Vaisseau, voulu: Vector3) -> Vector3:
	if voulu.length() < 1.0:
		return Vector3.ZERO
	var dir := voulu.normalized()
	var regard := v.demi_long + 70.0 + v.vel.length() * 1.3
	var pousse := Vector3.ZERO
	var vus := {}
	for k in 3:
		for id in _voisins(v.position + dir * regard * k * 0.5):
			if vus.has(id):
				continue
			vus[id] = true
			var r := rochers[id]
			var d: Vector3 = r.pos - v.position
			if absf(d.y) > r.rayon + v.demi_haut + 6.0: # il passe au-dessus ou au-dessous
				continue
			d.y = 0
			var devant := d.dot(dir)
			var marge: float = r.rayon + v.demi_large + 12.0
			if devant < -marge * 0.3 or devant > regard + r.rayon:
				continue
			var cote := d - dir * devant
			var ecart := cote.length()
			if ecart < marge:
				var fuite := -cote / ecart if ecart > 1.0 else dir.rotated(Vector3.UP, PI / 2)
				pousse += fuite * (1.0 - ecart / marge) * 1.6
	if secteur.mondes and not v.conduit: # une planète sur la route : on la contourne
		for a in planetes:
			var d: Vector3 = a.pos - v.position
			var marge: float = a.rayon + ENTREE + 200.0
			var devant := d.dot(dir)
			if absf(d.y) > marge or devant < 0.0 or devant > marge + 900.0:
				continue
			d.y = 0.0
			var cote := d - dir * d.dot(dir)
			var ecart := cote.length()
			if ecart < marge:
				pousse += (-cote / ecart if ecart > 1.0 else dir.rotated(Vector3.UP, PI / 2)) * (1.2 - ecart / marge) * 1.6
	return pousse

## Empêche un vaisseau d'entrer dans un rocher ou de sortir de la carte.
func repousser(v: Vaisseau) -> void:
	for id in _voisins(v.position) if not v.conduit else PackedInt32Array(): # celui du joueur se cogne pour de vrai (partie.gd)
		var r := rochers[id]
		var d: Vector3 = v.position - r.pos
		if absf(d.y) > r.rayon + v.demi_haut:
			continue
		d.y = 0
		var mini_d: float = r.rayon + v.demi_large * 0.7
		var l := d.length()
		if l < mini_d and l > 0.1:
			v.position += d / l * (mini_d - l) * 0.2
			v.vel *= 0.96
	for a in planetes if secteur.mondes else []: # l'air porte : on glisse autour du monde au lieu de s'y cogner
		var d: Vector3 = Vector3(v.position.x, v.hauteur, v.position.z) - a.pos
		var bas: float = a.rayon + ENTREE * 0.8 + v.demi_long * 0.5
		var l := d.length()
		if l >= bas or l < 1.0:
			continue
		var n := d / l
		v.position += n * (bas - l)
		v.hauteur += n.y * (bas - l)
		var vit := v.vel + Vector3.UP * v._vit_y
		var chute := minf(vit.dot(n), 0.0)
		vit -= n * chute
		v.vel = Vector3(vit.x, 0, vit.z)
		v._vit_y = vit.y
	var m := secteur.taille * 0.5 + secteur.bordure
	v.position.x = clampf(v.position.x, -m, m)
	v.position.z = clampf(v.position.z, -m, m)
