## L'armature d'un vaisseau : ses organes, à leur vraie place dans la coque. Chacun s'abîme et casse séparément.
## Les tirs percent ce qu'ils traversent, les chocs écrasent ce qui est près de l'impact.
## Fiches des organes : donnees/organes/. Réglages : donnees/armature.tres
class_name Armature
extends RefCounted

const DOSSIER := "res://donnees/organes/"
const NOMS_ETATS := ["intact", "fragile", "critique", "hors service"]
const COULEURS := [Color("5c7f9c"), Color("ffe795"), Color("f58a38"), Color("f2564b")]

class Organe:
	var cle := ""        ## toujours la même pour un vaisseau donné : sert aux sauvegardes
	var id := ""         ## nom de sa fiche
	var fiche: DonneesOrgane
	var nom := ""
	var centre := Vector3.ZERO
	var demi := Vector3.ONE
	var pv := 1.0
	var pv_max := 1.0
	var valeur := 1.0    ## ce qu'il pèse parmi ses semblables : la poussée d'un moteur, par exemple
	var feu := 0.0       ## temps pendant lequel il brûle encore
	var tourelle := -1
	var genre := -1      ## genre de la pièce posée (DonneesModule.Genre), -1 si aucune

	func part() -> float:
		return clampf(pv / pv_max, 0.0, 1.0)

	func etat() -> int:
		var p := part()
		return 3 if p <= 0.0 else (2 if p < 0.35 else (1 if p < 0.7 else 0))

	## Ce qu'il fournit encore, de 0 à 1. Peu abîmé, il marche normalement.
	func rendement() -> float:
		var p := part()
		return 0.0 if p <= 0.0 else (1.0 if p >= 0.7 else lerpf(0.4, 1.0, p / 0.7))

## Un organe change d'état : (organe, état d'avant, vrai si c'est un choc).
signal change(o: Organe, avant: int, choc: bool)

var organes: Array[Organe] = []
var demi := Vector3.ONE ## demi-taille du vaisseau : largeur, hauteur, longueur
var reparation: Organe  ## organe en cours de réparation, ou null
var avancement := 0.0
var _rendements := {}

static var _reglages: DonneesArmature
static var _fiches := {}
static var _generiques := {}

static func reglages() -> DonneesArmature:
	if _reglages == null:
		_reglages = load("res://donnees/armature.tres")
	return _reglages

static func fiches() -> Dictionary:
	if _fiches.is_empty():
		for f in ResourceLoader.list_directory(DOSSIER):
			if f.ends_with(".tres"):
				_fiches[f.get_basename()] = load(DOSSIER + f)
	return _fiches

# ------------------------------------------------------------------ montage
## « pieces » : ce que le plan sait déjà placer, [{id, cle, nom, centre, demi, valeur}].
static func monter(f: DonneesVaisseau, m: LecteurVox.Modele, coque: float) -> Armature:
	var a := Armature.new()
	a.demi = m.taille * 0.5
	var pieces: Array = f.organes
	if pieces.is_empty():
		if not _generiques.has(f.modele):
			_generiques[f.modele] = Plan.charger(f.modele).organes(m) if f.modele.ends_with(".json") else _d_apres_modele(m)
		pieces = _generiques[f.modele]
	for p in pieces:
		a._ajouter(p.id, p.cle, p.get("nom", ""), p.centre, p.demi, p.get("valeur", 1.0))
		a.organes[-1].genre = p.get("genre", -1)
	for id: String in fiches(): # ce que tout vaisseau a, même si le plan n'en parle pas
		var g: DonneesOrgane = fiches()[id]
		if (g.essentiel or id == "9_munitions" and not f.armes.is_empty()) and a.de(id).is_empty():
			a._ajouter(id, "s:" + id, "", g.place * a.demi, (g.taille * a.demi).max(Vector3.ONE * 2.0), 1.0)
	a._nommer()
	var nb := {}
	for o in a.organes:
		nb[o.id] = int(nb.get(o.id, 0)) + 1
	for o in a.organes: # à plusieurs, ils sont plus petits, donc plus fragiles
		o.pv_max = maxf(coque * o.fiche.solidite / pow(nb[o.id], 0.4), 6.0)
		o.pv = o.pv_max
	var pris := {}
	for o in a.de("a_canon"): # chaque canon retrouve sa tourelle
		var dmin := INF
		for i in mini(m.tourelles.size(), f.armes.size()):
			var d := Vector2(m.tourelles[i].x - o.centre.x, m.tourelles[i].z - o.centre.z).length()
			if d < dmin and not pris.has(i):
				dmin = d
				o.tourelle = i
		pris[o.tourelle] = true
	return a

## Vaisseau fait dans MagicaVoxel : les moteurs sont aux réacteurs, les canons aux tourelles.
static func _d_apres_modele(m: LecteurVox.Modele) -> Array:
	var l := []
	for i in m.reacteurs.size():
		var r: Dictionary = m.reacteurs[i]
		var e := Vector3(r.rayon + 1.5, r.rayon + 1.5, r.rayon * 2.0 + 2.0)
		l.append({"id": "5_moteur", "cle": "r%d" % i, "centre": r.pos - Vector3(0, 0, e.z), "demi": e, "valeur": r.rayon * r.rayon})
	for i in m.tourelles.size():
		l.append({"id": "a_canon", "cle": "t%d" % i, "centre": m.tourelles[i], "demi": Vector3(4, 3.5, 4)})
	return l

func _ajouter(id: String, cle: String, nom: String, centre: Vector3, e: Vector3, valeur: float) -> void:
	var o := Organe.new()
	o.id = id
	o.cle = cle
	o.fiche = fiches()[id]
	o.nom = nom if nom != "" else o.fiche.nom
	o.centre = centre
	o.demi = e
	o.valeur = maxf(valeur, 0.01)
	organes.append(o)

## Quand deux organes portent le même nom, on dit de quel côté ils sont.
func _nommer() -> void:
	var noms := {}
	for o in organes:
		noms[o.nom] = int(noms.get(o.nom, 0)) + 1
	for o in organes:
		if noms[o.nom] < 2:
			continue
		var x := o.centre.x / demi.x
		var z := o.centre.z / demi.z
		o.nom += (" à gauche" if x < -0.12 else (" à droite" if x > 0.12 else " au centre")) if o.id == "5_moteur" or absf(x) >= absf(z) * 0.5 else (" à l'avant" if z < 0.0 else " à l'arrière")

# ------------------------------------------------------------------ lecture
func de(id: String) -> Array[Organe]:
	return organes.filter(func(o: Organe) -> bool: return o.id == id)

## Rendement moyen d'un type d'organe. 1 si le vaisseau n'en a pas : il ne peut rien perdre.
func rendement(id: String) -> float:
	if not _rendements.has(id):
		var t := 0.0
		var r := 0.0
		for o in organes:
			if o.id == id:
				t += o.valeur
				r += o.valeur * o.rendement()
		_rendements[id] = r / t if t > 0.0 else 1.0
	return _rendements[id]

## Toutes les pièces de ce genre sont mortes (DonneesModule.Genre). Faux si le vaisseau n'en a pas.
func genre_mort(genre: int) -> bool:
	var l := organes.filter(func(o: Organe) -> bool: return o.genre == genre)
	return not l.is_empty() and l.all(func(o: Organe) -> bool: return o.pv <= 0.0)

func hors_service(id: String) -> bool:
	return rendement(id) <= 0.0

func poussee() -> float:
	return lerpf(reglages().poussee_secours, 1.0, rendement("5_moteur") * lerpf(0.55, 1.0, rendement("4_coeur")) * lerpf(0.75, 1.0, rendement("f_radiateur")))

func agilite() -> float:
	return lerpf(0.35, 1.0, rendement("6_commandes")) * lerpf(0.55, 1.0, rendement("d_aile")) * lerpf(0.5, 1.0, rendement("1_poste"))

func courant() -> float:
	return lerpf(0.5, 1.0, rendement("4_coeur"))

func bouclier() -> float:
	return rendement("b_bouclier") * (0.0 if hors_service("4_coeur") else lerpf(0.4, 1.0, rendement("4_coeur")))

## De quel côté il manque de la poussée : 1 = tout à droite, -1 = tout à gauche.
func desequilibre() -> float:
	if not _rendements.has("cote"):
		var t := 0.0
		var x := 0.0
		for o in organes:
			if o.id == "5_moteur":
				t += o.valeur
				x += o.valeur * (1.0 - o.rendement()) * o.centre.x / maxf(demi.x, 1.0)
		_rendements["cote"] = clampf(x / t * 2.0, -1.0, 1.0) if t > 0.0 else 0.0
	return _rendements["cote"]

func en_feu() -> bool:
	return organes.any(func(o: Organe) -> bool: return o.feu > 0.0)

## Les organes abîmés, les pires d'abord.
func soucis() -> Array[Organe]:
	var l: Array[Organe] = organes.filter(func(o: Organe) -> bool: return o.etat() > 0 or o.feu > 0.0)
	l.sort_custom(func(a: Organe, b: Organe) -> bool:
		if (a.feu > 0.0) != (b.feu > 0.0):
			return a.feu > 0.0
		return a.etat() > b.etat() if a.etat() != b.etat() else a.fiche.urgence < b.fiche.urgence)
	return l

## Une pièce de blindage est-elle encore debout ?
func blinde() -> bool:
	return organes.any(func(o: Organe) -> bool: return o.id == "g_blindage" and o.pv > 0.0)

# ------------------------------------------------------------------ dégâts
## Ce qui dépasse de la coque : même un obus arrêté par la tôle peut l'abîmer.
const DEHORS := ["a_canon", "3_radar", "5_moteur", "d_aile", "e_outil", "f_radiateur"]
func effleurer(p: Vector3, dir: Vector3, d: float) -> bool:
	p = p.clamp(-demi * 0.95, demi * 0.95)
	dir = dir.normalized()
	var a := p + dir * _boite(p, dir, Vector3.ZERO, demi).x
	var o: Organe = null
	var mieux := maxf(demi.x * 0.5, 6.0)
	for x in organes:
		if x.pv > 0.0 and x.id in DEHORS:
			var t := _boite(a, dir, x.centre, x.demi)
			if t.y >= maxf(t.x, 0.0) and t.x < mieux:
				mieux = t.x
				o = x
	if o:
		_toucher(o, d, false)
	return o != null

func _toucher(o: Organe, d: float, choc: bool) -> void:
	if o.pv <= 0.0 or d <= 0.0:
		return
	var avant := o.etat()
	o.pv = maxf(o.pv - d, 0.0)
	_rendements.clear()
	if o.etat() >= 2 and o.feu <= 0.0 and avant != o.etat() and randf() < o.fiche.feu:
		o.feu = reglages().feu_duree * randf_range(0.7, 1.2)
	if o.etat() != avant:
		change.emit(o, avant, choc)

## Un tir entre en « p » dans la direction « dir » (repère de la coque). Renvoie la part des dégâts laissée à la coque.
func traverser(p: Vector3, dir: Vector3, d: float) -> float:
	var reg := reglages()
	p = p.clamp(-demi * 0.95, demi * 0.95)
	if dir.length() < 0.01:
		dir = -p
	dir = dir.normalized() if dir.length() > 0.01 else Vector3.DOWN
	var entree := _boite(p, dir, Vector3.ZERO, demi)
	var a := p + dir * entree.x # on recule jusqu'à la peau de la coque
	var fond := reg.penetration + d * reg.penetration_par_degat
	var l := []
	for o in organes:
		if o.pv > 0.0:
			var t := _boite(a, dir, o.centre, o.demi)
			if t.y >= maxf(t.x, 0.0) and t.x < fond:
				l.append([t.x, o])
	l.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var reste := d
	var coque := reg.tir_coque
	for e in l:
		var o: Organe = e[1]
		if o.id == "g_blindage":
			coque *= 0.45
		_toucher(o, reste * lerpf(0.75, 1.0, o.fiche.arret), false)
		reste *= 1.0 - o.fiche.arret
		if reste < d * 0.12:
			break
	return coque

## Entrée et sortie d'une droite dans une boîte. Sortie avant l'entrée : elle passe à côté.
static func _boite(p: Vector3, dir: Vector3, c: Vector3, e: Vector3) -> Vector2:
	var t := Vector2(-INF, INF)
	for i in 3:
		if absf(dir[i]) < 0.0001:
			if absf(p[i] - c[i]) > e[i]:
				return Vector2(1.0, -1.0)
			continue
		var a := (c[i] - e[i] - p[i]) / dir[i]
		var b := (c[i] + e[i] - p[i]) / dir[i]
		t = Vector2(maxf(t.x, minf(a, b)), minf(t.y, maxf(a, b)))
	return t

func _ecart(o: Organe, p: Vector3) -> float:
	return ((p - o.centre).abs() - o.demi).max(Vector3.ZERO).length()

## Explosion en « p » : tout ce qui est à moins de « rayon » en prend une part.
func souffler(p: Vector3, rayon: float, d: float) -> float:
	for o in organes:
		var e := _ecart(o, p)
		if e < rayon:
			_toucher(o, d * 0.6 * (1.0 - e / rayon), false)
	return reglages().tir_coque

## Choc en « p ». « part » : gravité, de 0 à 1 (voir Chocs.part).
func choquer(p: Vector3, part: float) -> void:
	var reg := reglages()
	var rayon := maxf(demi.z * 2.0 * reg.choc_rayon, 6.0)
	for o in organes:
		var e := _ecart(o, p)
		if e < rayon:
			_toucher(o, o.pv_max * part * reg.choc_organes * pow(1.0 - e / rayon, 1.3) * (0.6 if o.id == "g_blindage" else 1.0), true)

## Le feu : il ronge l'organe, puis s'éteint. Renvoie la part de coque brûlée.
func bruler(delta: float) -> float:
	var reg := reglages()
	var c := 0.0
	for o in organes:
		if o.feu <= 0.0:
			continue
		o.feu -= delta
		c += reg.feu_coque * delta
		if o.pv > 0.0:
			var reste := o.feu
			_toucher(o, o.pv_max * reg.feu_organe * delta, false)
			o.feu = minf(o.feu, reste)
	return c

# ------------------------------------------------------------------ réparation
## Rend une part de vie à tous les organes (drones soudeurs, station).
func soigner(part: float) -> void:
	for o in organes:
		if o.pv < o.pv_max:
			var avant := o.etat()
			o.pv = minf(o.pv + o.pv_max * part, o.pv_max)
			if o.etat() != avant:
				change.emit(o, avant, false)
	_rendements.clear()

## Ce qu'il faut réparer d'abord. « jusque » : au-dessus de cette part, l'équipage ne peut rien faire de mieux.
func a_reparer(jusque: float) -> Organe:
	var mieux: Organe = null
	for o in organes:
		if o.feu > 0.0:
			return o
		if o.part() < jusque - 0.02 and (mieux == null or _urgence(o) < _urgence(mieux)):
			mieux = o
	return mieux

func _urgence(o: Organe) -> float:
	return o.fiche.urgence + (0.0 if o.pv <= 0.0 else 20.0 * (0.5 + o.part()))

func duree(o: Organe) -> float:
	return reglages().duree_extincteur if o.feu > 0.0 else o.fiche.duree * (1.0 if o.pv <= 0.0 else 0.7)

## Avance la réparation. Renvoie l'organe fini, ou null.
func travailler(delta: float, jusque: float) -> Organe:
	if reparation == null or reparation.part() >= jusque and reparation.feu <= 0.0:
		reparation = a_reparer(jusque)
		avancement = 0.0
		if reparation == null:
			return null
	avancement += delta / duree(reparation)
	if avancement < 1.0:
		return null
	var o := reparation
	var avant := o.etat()
	if o.feu > 0.0:
		o.feu = 0.0
	else:
		o.pv = maxf(o.pv, o.pv_max * jusque)
	_rendements.clear()
	reparation = null
	avancement = 0.0
	change.emit(o, avant, false)
	return o

func arreter_reparation() -> void:
	reparation = null
	avancement = 0.0

# ------------------------------------------------------------------ sauvegarde
## Seulement ce qui est abîmé : {clé: part de vie}.
func ecrire() -> Dictionary:
	var d := {}
	for o in organes:
		if o.part() < 0.995:
			d[o.cle] = snappedf(o.part(), 0.001)
	return d

func lire(d: Dictionary) -> void:
	for o in organes:
		o.pv = o.pv_max * clampf(float(d.get(o.cle, 1.0)), 0.0, 1.0)
		o.feu = 0.0
	_rendements.clear()

## Prix au port pour tout remettre à neuf.
func prix() -> float:
	var t := 0.0
	for o in organes:
		t += o.fiche.prix * (1.0 - o.part())
	return t

# ------------------------------------------------------------------ apparence
const PLAIES := 24

## Dit au shader où la coque est noircie ou trouée.
func marquer(m: ShaderMaterial) -> void:
	var l: Array[Organe] = organes.filter(func(o: Organe) -> bool: return o.etat() > 0)
	l.sort_custom(func(a: Organe, b: Organe) -> bool: return a.part() < b.part())
	var ou := PackedVector4Array()
	var force := PackedFloat32Array()
	ou.resize(PLAIES)
	force.resize(PLAIES)
	for i in mini(l.size(), PLAIES):
		var o := l[i]
		ou[i] = Vector4(o.centre.x, o.centre.y, o.centre.z, maxf(maxf(o.demi.x, o.demi.z), 3.0) * 1.2 + 1.5)
		force[i] = 1.0 - o.part()
	m.set_shader_parameter("plaies", ou)
	m.set_shader_parameter("force_plaies", force)
	m.set_shader_parameter("nb_plaies", mini(l.size(), PLAIES))
