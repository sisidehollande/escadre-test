## Explosions, étincelles, fumée, rayons et éclairs. Tout est fait de petits cubes.
class_name Effets
extends Node3D

const MAX := 1400
const NB_LAMPES := 5

var camera: CameraTactique

var _n := 0
var _pos := PackedVector3Array()
var _vit := PackedVector3Array()
var _cou := PackedColorArray()
var _vie := PackedFloat32Array()
var _duree := PackedFloat32Array()
var _taille := PackedFloat32Array()
var _poids := PackedFloat32Array()
var _mm := MultiMesh.new()
var _tampon := PackedFloat32Array()

var _lampes: Array[OmniLight3D] = []
var _prochaine_lampe := 0
var _rayons: Array[Dictionary] = []
var _reserve_rayons: Array[MeshInstance3D] = []
var _tenus := {}              ## rayons continus : clé -> {n : ses trois barres, vie, age, jet}
var _ondes: Array[Dictionary] = []

func _ready() -> void:
	Video.change.connect(_regler)
	_regler()
	for t in [_pos, _vit]:
		t.resize(MAX)
	_pos.resize(MAX); _vit.resize(MAX); _cou.resize(MAX)
	_vie.resize(MAX); _duree.resize(MAX); _taille.resize(MAX); _poids.resize(MAX)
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
	mi.material_override = matiere_lumineuse()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3.ONE * -20000, Vector3.ONE * 40000)
	add_child(mi)
	for i in NB_LAMPES:
		var l := OmniLight3D.new()
		l.visible = false
		l.omni_attenuation = 1.2
		add_child(l)
		_lampes.append(l)

static func matiere_lumineuse(ajout := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	if ajout:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

var _part := 1.0 ## réglages vidéo : part des cubes que l'on montre
var _nb_lampes := NB_LAMPES

func _regler() -> void:
	_part = Video.niveau().effets
	_nb_lampes = Video.niveau().lampes

## Pesanteur du lieu, et freinage de l'air. Dans le vide, rien ne retombe et les débris filent.
var pesanteur := 0.0
var air := 0.45

## « poids » : 0 pour la fumée et les flammes, 1 pour un débris qui retombe.
func cube(pos: Vector3, vit: Vector3, couleur: Color, duree: float, taille: float, poids := 0.0) -> void:
	if _part < 1.0 and randf() > _part:
		return
	var i := _n
	if _n < MAX:
		_n += 1
	else:
		i = randi() % MAX
	_pos[i] = pos
	_vit[i] = vit
	_cou[i] = couleur
	_vie[i] = duree
	_duree[i] = duree
	_taille[i] = taille
	_poids[i] = poids

func etincelles(pos: Vector3, couleur: Color, nombre := 5, vitesse := 45.0, duree := 0.35, taille := 1.6) -> void:
	for i in nombre:
		cube(pos, _hasard() * vitesse * randf_range(0.4, 1.0), couleur, duree * randf_range(0.6, 1.2), taille, 0.6)

static func _hasard() -> Vector3:
	return Vector3(randf() * 2.0 - 1.0, randf() * 2.0 - 1.0, randf() * 2.0 - 1.0).normalized()

## rayon = taille du vaisseau détruit ; couleurs = couleurs de sa coque, pour les débris.
func explosion(pos: Vector3, rayon: float, couleurs: PackedColorArray, vitesse := Vector3.ZERO) -> void:
	var feu := [Color("ffffff"), Color("ffe795"), Color("f5ad38"), Color("d9731f"), Color("bd2839"), Color("5c6b83")]
	var n := int(clampf(rayon * 2.2, 10, 130))
	for i in n:
		var d := _hasard()
		var k := randf()
		cube(pos + d * rayon * 0.25, vitesse * 0.5 + d * rayon * lerpf(0.5, 2.4, k), feu[mini(int(k * 3.0 + randf() * 3.0), 5)], randf_range(0.35, 1.1), clampf(rayon * 0.16, 1.5, 8.0) * randf_range(0.5, 1.2))
	for i in int(clampf(rayon * 1.3, 6, 90)):
		var c := couleurs[randi() % couleurs.size()] if couleurs.size() > 0 else Color.GRAY
		cube(pos + _hasard() * rayon * 0.5, vitesse * 0.8 + _hasard() * rayon * randf_range(0.2, 1.1), c, randf_range(1.0, 2.6), randf_range(1.2, 3.6), 1.0)
	eclair(pos, Color("ffc46b"), 5.0, rayon * 5.0, 0.5)
	onde(pos, rayon * 2.6, Color("f5ad38"))
	if camera:
		camera.secouer(rayon * 0.13, pos)
	Sons.jouer_ici("explosion_grosse" if rayon > 28.0 else "explosion", pos, 1.0)

func eclair(pos: Vector3, couleur: Color, energie: float, portee: float, duree := 0.15) -> void:
	var l := _lampes[_prochaine_lampe % _nb_lampes]
	_prochaine_lampe = (_prochaine_lampe + 1) % _nb_lampes
	l.position = pos + Vector3.UP * 12.0
	l.light_color = couleur
	l.omni_range = portee
	l.set_meta("e", energie)
	l.set_meta("d", duree)
	l.set_meta("t", duree)
	l.light_energy = energie
	l.visible = true

func rayon(a: Vector3, b: Vector3, couleur: Color, largeur := 1.4, duree := 0.12) -> void:
	var mi: MeshInstance3D
	if _reserve_rayons.is_empty():
		mi = MeshInstance3D.new()
		mi.mesh = BoxMesh.new()
		mi.mesh.size = Vector3.ONE
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := matiere_lumineuse(true)
		m.vertex_color_use_as_albedo = false
		mi.material_override = m
		add_child(mi)
	else:
		mi = _reserve_rayons.pop_back()
	var l := a.distance_to(b)
	if l < 0.5:
		_reserve_rayons.append(mi)
		return
	mi.visible = true
	mi.transform = Transform3D(Basis.looking_at((b - a) / l, Vector3.UP if absf((b - a).y / l) < 0.98 else Vector3.RIGHT), (a + b) * 0.5)
	mi.scale = Vector3(largeur, largeur, l)
	mi.material_override.albedo_color = couleur
	_rayons.append({"n": mi, "t": duree, "d": duree, "l": largeur, "c": couleur})

## Rayon qui dure : à rappeler à chaque image avec la même clé, il s'éteint tout seul sinon.
func tenir_rayon(cle: String, a: Vector3, b: Vector3, couleur: Color, largeur: float, force := 1.0) -> void:
	var l := a.distance_to(b)
	if l < 0.5:
		return
	var r: Dictionary = _tenus.get(cle, {})
	if r.is_empty():
		if _tenus.size() > 60:
			return
		r = {"n": [], "vie": 0.0, "age": 0.0, "jet": 0.0}
		for i in 3: # le cœur blanc, le rayon, son halo
			var mi := MeshInstance3D.new()
			mi.mesh = BoxMesh.new()
			mi.mesh.size = Vector3.ONE
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.material_override = matiere_lumineuse(i > 0)
			mi.material_override.vertex_color_use_as_albedo = false
			add_child(mi)
			r.n.append(mi)
		_tenus[cle] = r
	r.vie = 0.2
	var dir := (b - a) / l
	var base := Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)
	var bat := 1.0 + 0.12 * sin(r.age * 55.0) + 0.08 * sin(r.age * 23.0)
	for i in 3:
		var e: float = largeur * force * [0.42, 1.0 * bat, 2.0 * bat][i]
		r.n[i].transform = Transform3D(base * Basis(Vector3.BACK, r.age * [0.0, 5.0, -3.0][i]) * Basis.from_scale(Vector3(e, e, l)), (a + b) * 0.5)
		r.n[i].material_override.albedo_color = [couleur.lerp(Color.WHITE, 0.75), Color(couleur, 0.95), Color(couleur, 0.28)][i]
	var delta := get_process_delta_time()
	r.age += delta
	r.jet += delta
	Sons.rayon(a, force, 1.0, largeur)
	if r.jet >= 0.05: # des cubes filent le long du rayon, d'autres jaillissent là où il frappe
		r.jet = 0.0
		var g := clampf(largeur * 0.28, 1.2, 4.0)
		for i in 3:
			cube(a + dir * randf() * minf(l, 500.0) + _hasard() * largeur * 0.7, dir * 260.0 + _hasard() * 20.0, couleur, 0.3, g)
		etincelles(b, couleur, 3, 60.0 + largeur * 5.0, 0.35, g)
		etincelles(b, Color.WHITE, 2, 40.0 + largeur * 3.0, 0.2, g * 1.3)
		eclair(b, couleur, 3.0, 40.0 + largeur * 9.0, 0.12)

## Canon qui se charge : la lumière est aspirée vers la bouche et grossit.
func charger_rayon(p: Vector3, couleur: Color, largeur: float, part: float) -> void:
	Sons.rayon(p, 0.35 + 0.4 * part, 0.45 + 0.75 * part, largeur)
	var g := largeur * (0.3 + 0.9 * part)
	cube(p, Vector3.ZERO, couleur.lerp(Color.WHITE, part * 0.8), 0.07, g)
	if randf() < 0.35 + part * 0.5:
		var d := _hasard() * largeur * (2.0 + part * 1.5)
		cube(p + d, -d * 3.2, couleur, 0.3, clampf(largeur * 0.22, 0.9, 3.0))
	if randf() < 0.12:
		eclair(p, couleur, 1.0 + 3.0 * part, 25.0 + largeur * 5.0, 0.12)

func _eteindre_rayons(delta: float) -> void:
	for cle: String in _tenus.keys():
		var r: Dictionary = _tenus[cle]
		r.vie -= delta
		if r.vie <= 0.0:
			for n: Node in r.n:
				n.queue_free()
			_tenus.erase(cle)
		elif r.vie < 0.12: # il s'amincit en s'éteignant
			for n: Node3D in r.n:
				n.scale = Vector3(n.scale.x * 0.8, n.scale.y * 0.8, n.scale.z)

## Éclair en zigzag entre deux points.
func arc(a: Vector3, b: Vector3, couleur: Color, largeur := 1.4) -> void:
	var n := maxi(int(a.distance_to(b) / 22.0), 2)
	var p := a
	for i in n:
		var q := a.lerp(b, float(i + 1) / n) + (_hasard() * 7.0 if i < n - 1 else Vector3.ZERO)
		rayon(p, q, couleur if i % 2 == 0 else Color.WHITE, largeur, 0.13)
		p = q
	etincelles(b, couleur, 4, 50.0, 0.25, 1.6)

func onde(pos: Vector3, taille: float, couleur: Color) -> void:
	if _ondes.size() > 14:
		return
	var mi := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.93
	t.outer_radius = 1.0
	t.rings = 28
	t.ring_segments = 4
	mi.mesh = t
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := matiere_lumineuse(true)
	m.vertex_color_use_as_albedo = false
	mi.material_override = m
	mi.position = pos
	add_child(mi)
	_ondes.append({"n": mi, "t": 0.0, "r": taille, "c": couleur})

func _process(delta: float) -> void:
	_eteindre_rayons(delta)
	var i := 0
	var frein := exp(-air * delta)
	var tombe := pesanteur * delta
	while i < _n:
		_vie[i] -= delta
		if _vie[i] <= 0.0:
			_n -= 1
			_pos[i] = _pos[_n]; _vit[i] = _vit[_n]; _cou[i] = _cou[_n]
			_vie[i] = _vie[_n]; _duree[i] = _duree[_n]; _taille[i] = _taille[_n]; _poids[i] = _poids[_n]
			continue
		var v := _vit[i] * frein
		v.y -= tombe * _poids[i]
		_vit[i] = v
		var p := _pos[i] + v * delta
		_pos[i] = p
		var s := _taille[i] * minf(1.0, 1.6 * _vie[i] / _duree[i])
		var c := _cou[i]
		var o := i * 16
		_tampon[o] = s; _tampon[o + 3] = p.x
		_tampon[o + 5] = s; _tampon[o + 7] = p.y
		_tampon[o + 10] = s; _tampon[o + 11] = p.z
		_tampon[o + 12] = c.r; _tampon[o + 13] = c.g; _tampon[o + 14] = c.b; _tampon[o + 15] = 1.0
		i += 1
	_mm.visible_instance_count = _n
	if _n > 0:
		_mm.buffer = _tampon

	for l in _lampes:
		if l.visible:
			var t: float = l.get_meta("t") - delta
			l.set_meta("t", t)
			l.light_energy = l.get_meta("e") * maxf(t / l.get_meta("d"), 0.0)
			l.visible = t > 0.0
	for k in range(_rayons.size() - 1, -1, -1):
		var r := _rayons[k]
		r.t -= delta
		if r.t <= 0.0:
			r.n.visible = false
			_reserve_rayons.append(r.n)
			_rayons.remove_at(k)
		else:
			var f: float = r.t / r.d
			r.n.scale = Vector3(r.l * f, r.l * f, r.n.scale.z)
			r.n.material_override.albedo_color = Color(r.c, 0.4 + 0.6 * f)
	for k in range(_ondes.size() - 1, -1, -1):
		var o := _ondes[k]
		o.t += delta * 1.7
		if o.t >= 1.0:
			o.n.queue_free()
			_ondes.remove_at(k)
		else:
			var e: float = 1.0 - pow(1.0 - o.t, 3.0)
			o.n.scale = Vector3(o.r * e, 1.0 + o.r * 0.3 * (1.0 - e), o.r * e) + Vector3.ONE * 0.01
			o.n.material_override.albedo_color = Color(o.c, 0.8 * (1.0 - o.t))
