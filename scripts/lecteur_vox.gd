## Lit les fichiers .vox (MagicaVoxel) et les transforme en modèle 3D.
## Couleurs spéciales de la palette : 255 = tourelle, 254 = réacteur, 253 = roue, 252 = phare, 241 à 248 = lumières.
class_name LecteurVox

const IDX_TOURELLE := 255
const IDX_REACTEUR := 254
const IDX_ROUE := 253
const IDX_PHARE := 252
const IDX_LUMIERE := 241

class Modele:
	var maillage: ArrayMesh
	var taille := Vector3.ZERO            ## largeur, hauteur, longueur
	var tourelles: Array[Vector3] = []    ## du nez vers l'arrière
	var reacteurs: Array[Dictionary] = [] ## {pos, rayon}
	var roues: Array[Vector3] = []
	var phares: Array[Vector3] = []
	var couleurs: PackedColorArray = []   ## échantillon, pour les débris
	var coin := Vector3i.ZERO             ## premier voxel plein, dans la grille du plan
	var icone: ImageTexture               ## vue de dessus, nez à droite

static var _cache := {}

## base = true pour les tourelles : le pivot est placé sous la pièce plutôt qu'au centre.
static func charger(chemin: String, base := false) -> Modele:
	if not _cache.has(chemin):
		_cache[chemin] = Plan.charger(chemin).construire() if chemin.ends_with(".json") else _lire(chemin, base)
	return _cache[chemin]

static func _lire(chemin: String, base: bool) -> Modele:
	var m := Modele.new()
	var o := FileAccess.get_file_as_bytes(chemin)
	if o.is_empty():
		push_error("Modèle introuvable : " + chemin)
		m.maillage = ArrayMesh.new()
		m.taille = Vector3(10, 10, 10)
		return m
	var dim := Vector3i.ONE
	var debut := 0
	var nb := 0
	var pal := PackedColorArray()
	pal.resize(256)
	pal.fill(Color.GRAY)
	var i := 20 # après l'en-tête et le bloc MAIN
	while i + 12 <= o.size():
		var id := o.slice(i, i + 4).get_string_from_ascii()
		var long := o.decode_u32(i + 4)
		var c := i + 12
		if id == "SIZE" and nb == 0:
			dim = Vector3i(o.decode_u32(c), o.decode_u32(c + 4), o.decode_u32(c + 8))
		elif id == "XYZI" and nb == 0:
			nb = o.decode_u32(c)
			debut = c + 4
		elif id == "RGBA":
			for k in 255:
				pal[k + 1] = Color8(o[c + k * 4], o[c + k * 4 + 1], o[c + k * 4 + 2])
		i = c + long + o.decode_u32(i + 8)
	return assembler(o, debut, nb, dim, pal, base)

## Range un modèle fabriqué pendant le jeu (vaisseau dessiné dans le hangar) sous un nom.
static func ranger(nom: String, m: Modele) -> void:
	_cache[nom] = m

## Fabrique le modèle à partir d'une liste de voxels : 4 octets chacun (x, y, z, couleur), à partir de « debut ».
static func assembler(o: PackedByteArray, debut: int, nb: int, dim: Vector3i, pal: PackedColorArray, base := false, echelle := 1.0) -> Modele:
	var m := Modele.new()
	m.taille = Vector3(dim.x, dim.z, dim.y)

	# grille avec une bordure vide, pour éviter de tester les limites
	var sx := dim.x + 2
	var sy := dim.y + 2
	var pas_z := sx * sy
	var g := PackedByteArray()
	g.resize(pas_z * (dim.z + 2))
	var bouches: Array[Vector3i] = []
	for k in nb:
		var p := debut + k * 4
		var idx := o[p + 3]
		if idx == IDX_TOURELLE:
			m.tourelles.append(Vector3(o[p], o[p + 1], o[p + 2]))
			continue
		if idx == IDX_ROUE:
			m.roues.append(Vector3(o[p], o[p + 1], o[p + 2]))
			continue
		if idx == IDX_PHARE:
			m.phares.append(Vector3(o[p], o[p + 1], o[p + 2]))
		if idx == IDX_REACTEUR:
			bouches.append(Vector3i(o[p], o[p + 1], o[p + 2]))
		g[(o[p] + 1) + (o[p + 1] + 1) * sx + (o[p + 2] + 1) * pas_z] = idx

	var pivot := Vector3(dim.x * 0.5, dim.y * 0.5, dim.z * 0.42)
	if base:
		pivot = Vector3(dim.x * 0.5, dim.x * 0.5 + 0.5, 0.0)

	# une face par côté visible de voxel : voisin, les 4 cases qui font de l'ombre, coins, normale
	var faces := [
		[1, [sx, -sx, pas_z, -pas_z], [Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(1, 1, 1), Vector3(1, 0, 1)], Vector3.RIGHT],
		[-1, [sx, -sx, pas_z, -pas_z], [Vector3(0, 1, 0), Vector3(0, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 1)], Vector3.LEFT],
		[sx, [1, -1, pas_z, -pas_z], [Vector3(1, 1, 0), Vector3(0, 1, 0), Vector3(0, 1, 1), Vector3(1, 1, 1)], Vector3.FORWARD],
		[-sx, [1, -1, pas_z, -pas_z], [Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 0, 1), Vector3(0, 0, 1)], Vector3.BACK],
		[pas_z, [1, -1, sx, -sx], [Vector3(0, 0, 1), Vector3(1, 0, 1), Vector3(1, 1, 1), Vector3(0, 1, 1)], Vector3.UP],
		[-pas_z, [1, -1, sx, -sx], [Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, 0)], Vector3.DOWN],
	]
	var som := PackedVector3Array()
	var nor := PackedVector3Array()
	var cou := PackedColorArray()
	var uvs := PackedVector2Array()
	var ind := PackedInt32Array()
	var peau := PackedInt32Array() # voxels qui ont au moins une face visible
	for k in nb:
		var p := debut + k * 4
		var idx := o[p + 3]
		if idx == IDX_TOURELLE or idx == IDX_ROUE:
			continue
		var avant := ind.size()
		var x := o[p]
		var y := o[p + 1]
		var z := o[p + 2]
		var ici := (x + 1) + (y + 1) * sx + (z + 1) * pas_z
		var teinte := pal[idx]
		var lumiere := 1.0 if idx >= IDX_LUMIERE else 0.0
		var uv := Vector2(lumiere, 1.0 if idx == IDX_REACTEUR else 0.0)
		for f in faces:
			var v: int = ici + f[0]
			if g[v] != 0:
				continue
			var ombre := 0
			if lumiere == 0.0:
				for d in f[1]:
					if g[v + d] != 0:
						ombre += 1
			var t := teinte.darkened(ombre * 0.13)
			var n := som.size()
			for coin in f[2]:
				som.append(Vector3(x + coin.x - pivot.x, z + coin.z - pivot.z, pivot.y - y - coin.y))
				nor.append(f[3])
				cou.append(t)
				uvs.append(uv)
			ind.append_array([n, n + 2, n + 1, n, n + 3, n + 2])
		if ind.size() > avant:
			peau.append(p)
	var niveaux := {}
	if ind.size() > TRIANGLES_ALLEGES * 3:
		for pas in [2, 4]:
			niveaux[(pas - 0.8) * echelle] = _alleger(pas, o, debut, nb, dim, pal, peau, pivot, som, nor, cou, uvs)
	if echelle != 1.0:
		for k in som.size():
			som[k] *= echelle
	var tab := []
	tab.resize(Mesh.ARRAY_MAX)
	tab[Mesh.ARRAY_VERTEX] = som
	tab[Mesh.ARRAY_NORMAL] = nor
	tab[Mesh.ARRAY_COLOR] = cou
	tab[Mesh.ARRAY_TEX_UV] = uvs
	tab[Mesh.ARRAY_INDEX] = ind
	m.maillage = ArrayMesh.new()
	if som.size() > 0:
		m.maillage.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tab, [], niveaux)

	m.tourelles.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x if a.y == b.y else a.y > b.y)
	for k in m.tourelles.size():
		var t := m.tourelles[k]
		m.tourelles[k] = Vector3(t.x + 0.5 - pivot.x, t.z - pivot.z, pivot.y - t.y - 0.5)
	for liste in [m.roues, m.phares]:
		for k in liste.size():
			var t: Vector3 = liste[k]
			liste[k] = Vector3(t.x + 0.5 - pivot.x, t.z + 0.5 - pivot.z, pivot.y - t.y - 0.5)
	_grouper_reacteurs(m, bouches, pivot)
	for k in 24:
		if nb > 0:
			m.couleurs.append(pal[o[debut + (k * 7919 % nb) * 4 + 3]])
	if echelle != 1.0:
		m.taille *= echelle
		for k in m.tourelles.size():
			m.tourelles[k] *= echelle
		for r in m.reacteurs:
			r.pos *= echelle
			r.rayon *= echelle
	m.icone = _dessiner_icone(o, debut, nb, dim, pal)
	return m

## Au-delà de ce nombre de triangles, un modèle reçoit des versions allégées, que Godot choisit quand il est loin.
const TRIANGLES_ALLEGES := 1500

## Le même modèle en cubes « pas » fois plus gros. Vu de loin, un cube fait moins d'un pixel : on ne voit pas la différence.
## Les nouveaux sommets s'ajoutent à la suite des autres. Renvoie les triangles.
static func _alleger(pas: int, o: PackedByteArray, debut: int, nb: int, dim: Vector3i, pal: PackedColorArray, peau: PackedInt32Array, pivot: Vector3, som: PackedVector3Array, nor: PackedVector3Array, cou: PackedColorArray, uvs: PackedVector2Array) -> PackedInt32Array:
	var sx := ceili(float(dim.x) / pas) + 2
	var pas_z := sx * (ceili(float(dim.y) / pas) + 2)
	var g := PackedByteArray()
	g.resize(pas_z * (ceili(float(dim.z) / pas) + 2))
	for k in nb:
		var p := debut + k * 4
		if o[p + 3] != IDX_TOURELLE and o[p + 3] != IDX_ROUE:
			g[(o[p] / pas + 1) + (o[p + 1] / pas + 1) * sx + (o[p + 2] / pas + 1) * pas_z] = o[p + 3]
	var cubes := {}
	for p in peau: # la couleur vient d'un voxel qu'on voit, pas de l'intérieur
		var c := (o[p] / pas + 1) + (o[p + 1] / pas + 1) * sx + (o[p + 2] / pas + 1) * pas_z
		g[c] = o[p + 3]
		cubes[c] = p
	var tri := PackedInt32Array()
	var voisins := [1, -1, sx, -sx, pas_z, -pas_z]
	var normales := [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK, Vector3.UP, Vector3.DOWN]
	var aretes := [[sx, -sx, pas_z, -pas_z], [sx, -sx, pas_z, -pas_z], [1, -1, pas_z, -pas_z], [1, -1, pas_z, -pas_z], [1, -1, sx, -sx], [1, -1, sx, -sx]]
	for c: int in cubes:
		var p: int = cubes[c]
		var idx := g[c]
		var x0 := float(o[p] / pas * pas)
		var y0 := float(o[p + 1] / pas * pas)
		var z0 := float(o[p + 2] / pas * pas)
		var x1 := minf(x0 + pas, dim.x) - pivot.x
		var y1 := pivot.y - minf(y0 + pas, dim.y)
		var z1 := minf(z0 + pas, dim.z) - pivot.z
		x0 -= pivot.x
		y0 = pivot.y - y0
		z0 -= pivot.z
		var uv := Vector2(1.0 if idx >= IDX_LUMIERE else 0.0, 1.0 if idx == IDX_REACTEUR else 0.0)
		for f in 6:
			var v: int = c + voisins[f]
			if g[v] != 0:
				continue
			var ombre := 0
			if uv.x == 0.0:
				for d: int in aretes[f]:
					if g[v + d] != 0:
						ombre += 1
			var t := pal[idx].darkened(ombre * 0.13)
			var n := som.size()
			match f:
				0: som.append_array([Vector3(x1, z0, y0), Vector3(x1, z0, y1), Vector3(x1, z1, y1), Vector3(x1, z1, y0)])
				1: som.append_array([Vector3(x0, z0, y1), Vector3(x0, z0, y0), Vector3(x0, z1, y0), Vector3(x0, z1, y1)])
				2: som.append_array([Vector3(x1, z0, y1), Vector3(x0, z0, y1), Vector3(x0, z1, y1), Vector3(x1, z1, y1)])
				3: som.append_array([Vector3(x0, z0, y0), Vector3(x1, z0, y0), Vector3(x1, z1, y0), Vector3(x0, z1, y0)])
				4: som.append_array([Vector3(x0, z1, y0), Vector3(x1, z1, y0), Vector3(x1, z1, y1), Vector3(x0, z1, y1)])
				5: som.append_array([Vector3(x0, z0, y1), Vector3(x1, z0, y1), Vector3(x1, z0, y0), Vector3(x0, z0, y0)])
			for j in 4:
				nor.append(normales[f])
				cou.append(t)
				uvs.append(uv)
			tri.append_array([n, n + 2, n + 1, n, n + 3, n + 2])
	return tri

## Rassemble les voxels de réacteur qui se touchent pour ne faire qu'une flamme par tuyère.
static func _grouper_reacteurs(m: Modele, bouches: Array[Vector3i], pivot: Vector3) -> void:
	var reste := {}
	for b in bouches:
		reste[b] = true
	while not reste.is_empty():
		var pile: Array[Vector3i] = [reste.keys()[0]]
		reste.erase(pile[0])
		var somme := Vector3.ZERO
		var n := 0
		while not pile.is_empty():
			var b: Vector3i = pile.pop_back()
			somme += Vector3(b)
			n += 1
			for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
				if reste.has(b + d):
					reste.erase(b + d)
					pile.append(b + d)
		var c := somme / n + Vector3(0.5, 0.0, 0.5)
		m.reacteurs.append({"pos": Vector3(c.x - pivot.x, c.z - pivot.z, pivot.y - c.y), "rayon": sqrt(n / PI)})

static func _dessiner_icone(o: PackedByteArray, debut: int, nb: int, dim: Vector3i, pal: PackedColorArray) -> ImageTexture:
	var img := Image.create_empty(dim.y, dim.x, false, Image.FORMAT_RGBA8)
	var haut := PackedInt32Array()
	haut.resize(dim.x * dim.y)
	haut.fill(-1)
	for k in nb:
		var p := debut + k * 4
		var c := o[p] + o[p + 1] * dim.x
		if o[p + 3] != IDX_TOURELLE and o[p + 3] != IDX_ROUE and o[p + 2] > haut[c]:
			haut[c] = o[p + 2]
			img.set_pixel(o[p + 1], o[p], pal[o[p + 3]].darkened(0.35 * (1.0 - float(o[p + 2]) / dim.z)))
	return ImageTexture.create_from_image(img)
