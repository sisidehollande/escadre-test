## Plan d'un vaisseau dessiné au pixel, vu de dessus : couleurs, relief et modules.
## Le jeu gonfle le dessin pour en faire un modèle 3D. Les bandits (donnees/plans/) utilisent le même format.
class_name Plan
extends RefCounted

## Épaisseur de la grille 3D, et niveau du milieu de la coque.
const NIVEAUX := 26
const MILIEU := 9
const RELIEF_MAX := 3
## Couleurs qui brillent dans le noir. Les autres numéros sont ceux de donnees/palette.png.
const LUMIERES := {241: Color("46c8ee"), 242: Color("1c86c4"), 243: Color("f5ad38"), 244: Color("ffe795"), 245: Color("f2564b"), 246: Color("ffa088"), 247: Color("68c258"), 248: Color("ffffff")}
## Lettres utilisées dans le dessin des modules. « # » = tuyère, « T » = tourelle, « . » = rien.
const LETTRES := {
	"k": 1, "n": 2, "0": 11, "1": 12, "2": 13, "3": 14, "4": 15, "5": 16, "6": 17, "w": 18,
	"b": 19, "B": 20, "c": 21, "C": 22, "o": 24, "O": 25, "j": 26, "J": 27, "r": 29, "R": 30,
	"p": 34, "P": 35, "v": 37, "V": 38, "g": 39, "G": 40, "x": 46, "X": 47,
	"A": 16, "a": 14, "S": 26, # couleurs de la marque : claire, sombre, accent
	"*": 241, "+": 243, "!": 245, "~": 247, "@": 248, "#": LecteurVox.IDX_REACTEUR, "T": 13,
}
const DOSSIER_MODULES := "res://donnees/modules/"
const DOSSIER_MARQUES := "res://donnees/marques/"
const DOSSIER_GABARITS := "res://donnees/gabarits/"
const DOSSIER_PLANS := "res://donnees/plans/"

var nom := "Sans nom"
## Catégorie de vaisseau : nom de fichier dans donnees/gabarits/.
var gabarit := "2_polyvalent"
var large := 40
var long := 56
var couleur := PackedByteArray()  ## large x long, 0 = vide
var relief := PackedByteArray()   ## 3 = normal, 0 = très creux, 6 = très bombé
var modules: Array[Dictionary] = [] ## {id, x, y, m} : coin haut gauche, et m si la pièce est retournée. id = « pièce » ou « pièce@marque »

static var _palette := PackedColorArray()
static var _sombre := {}
static var _modules := {}

func _init(g := "2_polyvalent") -> void:
	gabarit = g if ResourceLoader.exists(DOSSIER_GABARITS + g + ".tres") else "2_polyvalent"
	large = fiche_gabarit().largeur
	long = fiche_gabarit().longueur
	couleur.resize(large * long)
	relief.resize(large * long)
	relief.fill(RELIEF_MAX)

static var _gabarits := {}
func fiche_gabarit() -> DonneesGabarit:
	if not _gabarits.has(gabarit): # gardée en mémoire : on la demande à chaque image
		_gabarits[gabarit] = load(DOSSIER_GABARITS + gabarit + ".tres")
	return _gabarits[gabarit]

static func tous_les_gabarits() -> Array[String]:
	return _noms(DOSSIER_GABARITS)

## Plans fournis avec le jeu pour un gabarit : [chemin, nom].
static func modeles(g: String) -> Array:
	var l := []
	for f in ResourceLoader.list_directory(DOSSIER_PLANS):
		if f.ends_with(".json") and not f.begins_with("bandit"):
			var p := charger(DOSSIER_PLANS + f)
			if p.gabarit == g:
				l.append([DOSSIER_PLANS + f, p.nom])
	return l

static func _noms(dossier: String) -> Array[String]:
	var l: Array[String] = []
	for f in ResourceLoader.list_directory(dossier):
		if f.ends_with(".tres"):
			l.append(f.get_basename())
	return l

# ------------------------------------------------------------------ couleurs
## Les 256 couleurs, numérotées comme dans les fichiers .vox.
static func palette() -> PackedColorArray:
	if _palette.is_empty():
		_palette.resize(256)
		_palette.fill(Color.GRAY)
		var img: Image = (load("res://donnees/palette.png") as Texture2D).get_image()
		for i in mini(img.get_width(), 64):
			_palette[i + 1] = img.get_pixel(i, 0)
		for i in LUMIERES:
			_palette[i] = LUMIERES[i]
		_palette[LecteurVox.IDX_REACTEUR] = Color("b4f7f5")
	return _palette

static func nb_couleurs() -> int:
	return mini((load("res://donnees/palette.png") as Texture2D).get_width(), 64)

static func plus_proche(c: Color, lumieres := false) -> int:
	var pal := palette()
	var mieux := 1
	var dmin := INF
	var liste := range(1, nb_couleurs() + 1)
	if lumieres:
		liste += LUMIERES.keys()
	for i: int in liste:
		var d := absf(c.r - pal[i].r) * 0.9 + absf(c.g - pal[i].g) * 1.2 + absf(c.b - pal[i].b) * 0.8
		if d < dmin:
			dmin = d
			mieux = i
	return mieux

## Couleur de la palette un cran plus foncée, pour les flancs.
static func plus_sombre(i: int) -> int:
	if not _sombre.has(i):
		var c := palette()[i].darkened(0.34 if i < LecteurVox.IDX_LUMIERE else 0.72)
		_sombre[i] = plus_proche(c)
	return _sombre[i]

# ------------------------------------------------------------------ modules
static func module(id: String) -> DonneesModule:
	if not _modules.has(id):
		var base: DonneesModule = load(DOSSIER_MODULES + id.get_slice("@", 0) + ".tres")
		_modules[id] = base if not "@" in id else _de_marque(base, marque(id.get_slice("@", 1)))
	return _modules[id]

static func existe(id: String) -> bool:
	return ResourceLoader.exists(DOSSIER_MODULES + id.get_slice("@", 0) + ".tres") and (not "@" in id or ResourceLoader.exists(DOSSIER_MARQUES + id.get_slice("@", 1) + ".tres"))

static func marque(id: String) -> DonneesMarque:
	return Jeu.lire(DOSSIER_MARQUES + id + ".tres")

static func toutes_les_marques() -> Array[String]:
	return _noms(DOSSIER_MARQUES)

## La même pièce vue par un fabricant : ses chiffres et sa livrée.
static func _de_marque(base: DonneesModule, q: DonneesMarque) -> DonneesModule:
	var f: DonneesModule = base.duplicate()
	var g := DonneesModule.Genre
	f.marque = q
	f.nom = "%s %s" % [base.nom, q.nom]
	f.prix = maxi(roundi(base.prix * q.prix / 5.0) * 5, 5)
	f.masse = base.masse * q.masse
	f.solidite = base.solidite * q.solidite + base.masse * maxf(q.solidite - 1.0, 0.0) * 3.0
	f.manoeuvre = base.manoeuvre * q.valeur
	f.chaleur = base.chaleur * q.chaleur
	if f.genre == g.TUYERE: # c'est un multiplicateur : la marque compte à moitié
		f.valeur = base.valeur * lerpf(1.0, q.valeur, 0.4)
	elif not f.genre in [g.BAIE, g.PONT, g.CANON, g.GRAPPIN, g.DRONES, g.LEURRES, g.PAILLETTES]:
		f.valeur = base.valeur * q.valeur
	if f.genre in [g.MOTEUR, g.CHAMBRE, g.TUYERE]:
		f.conso = base.conso * (q.conso if f.genre != g.TUYERE else lerpf(1.0, q.conso, 0.4))
	f.teintes = {"A": q.claire, "a": q.sombre, "S": q.accent}
	if not base.dessin.any(func(l: String) -> bool: return "A" in l): # ancien dessin : on repeint ses gris
		f.teintes = {"5": q.claire, "4": q.sombre, "o": q.accent}
	return f

static func teinte_de(f: DonneesModule, lettre: String) -> int:
	return f.teintes.get(lettre, LETTRES.get(lettre, 14))

## Dessin et hauteurs d'une pièce posée, retournée s'il le faut.
static func dessin_de(m: Dictionary) -> Array:
	var f := module(m.id)
	if not m.get("m", false):
		return [f.dessin, f.hauteurs]
	return [f.dessin.map(func(l: String) -> String: return l.reverse()), f.hauteurs.map(func(l: String) -> String: return l.reverse())]

static func tous_les_modules() -> Array[String]:
	return _noms(DOSSIER_MODULES)

static func rect(m: Dictionary) -> Rect2i:
	return Rect2i(Vector2i(m.x, m.y), module(m.id).taille())

func module_en(x: int, y: int) -> int:
	for porteuse in [false, true]: # ce qui est posé dessus d'abord
		for i in modules.size():
			var r := rect(modules[i])
			if module(modules[i].id).porteuse == porteuse and r.has_point(Vector2i(x, y)):
				if not porteuse or dessin_de(modules[i])[0][y - r.position.y][x - r.position.x] != ".":
					return i
	return -1

func nombre(id: String) -> int:
	return modules.filter(func(m: Dictionary) -> bool: return m.id == id).size()

func pixel(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= large or y >= long:
		return 0
	return couleur[x + y * large]

## Pourquoi on ne peut pas poser ce module ici. Chaîne vide = c'est bon.
## « solide » : la carte rendue par matiere(), pour ne pas la recalculer à chaque essai.
func refus_module(id: String, x: int, y: int, sauf := -1, solide := PackedByteArray(), retourne := false) -> String:
	var f := module(id)
	var r := Rect2i(Vector2i(x, y), f.taille())
	if not Rect2i(0, 0, large, long).encloses(r):
		return "Hors du plan"
	for i in modules.size():
		if i != sauf and module(modules[i].id).porteuse == f.porteuse and rect(modules[i]).intersects(r):
			if not f.porteuse or _se_touchent({"id": id, "x": x, "y": y, "m": retourne}, modules[i]):
				return "Place déjà prise"
	if solide.is_empty():
		solide = matiere(sauf)
	if solide.count(0) < solide.size() and not _accroche(f, r, solide, retourne): # la première pièce se pose n'importe où
		return "Elle ne touche rien : colle-la au vaisseau"
	if f.masse_min > 0.0 and sauf < 0 and bilan().masse < f.masse_min:
		return "Réservé aux gros vaisseaux : %d tonnes au moins" % f.masse_min
	if f.genre in [DonneesModule.Genre.MOTEUR, DonneesModule.Genre.TUYERE] and not _tuyere_libre(r, solide):
		return "Tuyère bouchée : laisse du vide derrière"
	return ""

## Deux porteuses se gênent si elles ont un pixel en commun (leurs rectangles peuvent se croiser).
func _se_touchent(a: Dictionary, b: Dictionary) -> bool:
	var ra := rect(a)
	var rb := rect(b)
	var da: Array = dessin_de(a)[0]
	var db: Array = dessin_de(b)[0]
	var r := ra.intersection(rb)
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if da[y - ra.position.y][x - ra.position.x] != "." and db[y - rb.position.y][x - rb.position.x] != ".":
				return true
	return false

## Une pièce tient si elle est posée sur le vaisseau, ou collée à lui par deux pixels au moins.
func _accroche(f: DonneesModule, r: Rect2i, solide: PackedByteArray, retourne: bool) -> bool:
	var dessin := f.dessin
	var n := 0
	for yy in range(r.position.y, r.end.y):
		var l: String = dessin[yy - r.position.y]
		for xx in range(r.position.x, r.end.x):
			var c := xx - r.position.x
			if l[l.length() - 1 - c if retourne else c] == ".":
				continue
			var i := xx + yy * large
			if solide[i] != 0:
				n += 2
			elif xx > 0 and solide[i - 1] != 0 or xx < large - 1 and solide[i + 1] != 0 or yy > 0 and solide[i - large] != 0 or yy < long - 1 and solide[i + large] != 0:
				n += 1
			if n >= 2:
				return true
	return false

## Tout ce qui est plein : coque dessinée et pièces.
func matiere(sauf := -1) -> PackedByteArray:
	var s := couleur.duplicate()
	for i in modules.size():
		if i == sauf:
			continue
		var r := rect(modules[i])
		var d: Array = dessin_de(modules[i])[0]
		for y in range(maxi(r.position.y, 0), mini(r.end.y, long)):
			for x in range(maxi(r.position.x, 0), mini(r.end.x, large)):
				if d[y - r.position.y][x - r.position.x] != ".":
					s[x + y * large] = 1
	return s

func _tuyere_libre(r: Rect2i, solide: PackedByteArray) -> bool:
	for yy in range(r.end.y, mini(r.end.y + 4, long)):
		for xx in range(r.position.x, r.end.x):
			if solide[xx + yy * large] != 0:
				return false
	return true

# ------------------------------------------------------------------ moteurs montés
static func _colles(a: Rect2i, b: Rect2i) -> bool:
	var h := mini(a.end.x, b.end.x) - maxi(a.position.x, b.position.x)
	var v := mini(a.end.y, b.end.y) - maxi(a.position.y, b.position.y)
	return h > 0 and v >= 0 or v > 0 and h >= 0

## La tuyère b est collée derrière la chambre a, à peu près en face.
static func _sous(a: Rect2i, b: Rect2i) -> bool:
	return b.position.y == a.end.y and absf(a.position.x + a.size.x * 0.5 - b.position.x - b.size.x * 0.5) <= 1.1

## Pompes et tuyères qui ne sont collées à aucune chambre.
func pieces_perdues() -> int:
	var total := 0
	for m in modules:
		if module(m.id).genre in [DonneesModule.Genre.POMPE, DonneesModule.Genre.TUYERE]:
			total += 1
	for e in moteurs():
		total -= e.pompes + int(e.tuyere >= 0)
	return total

## Chaque chambre avec ce qui est collé à elle : tuyère, pompes, réservoir. poussee = 0 sans tuyère.
func moteurs() -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	var g := DonneesModule.Genre
	var prises := {}
	for i in modules.size():
		var f := module(modules[i].id)
		if f.genre != g.CHAMBRE:
			continue
		var r := rect(modules[i])
		var e := {"chambre": i, "tuyere": -1, "pompes": 0, "direct": false, "poussee": 0.0, "conso": f.conso, "chaleur": f.chaleur, "x": r.position.x + r.size.x * 0.5, "y": r.position.y + r.size.y * 0.5}
		var gain := 1.0
		for j in modules.size():
			var h := module(modules[j].id)
			var s := rect(modules[j])
			if h.genre == g.TUYERE and e.tuyere < 0 and not prises.has(j) and _sous(r, s):
				e.tuyere = j
				prises[j] = true
			elif h.genre == g.POMPE and e.pompes < 2 and _colles(r, s):
				e.pompes += 1
				gain += h.valeur
				e.conso *= h.conso
				e.chaleur += h.chaleur
			elif h.genre == g.RESERVOIR and _colles(r, s):
				e.direct = true
		if e.direct:
			e.conso *= 0.85
		if e.tuyere >= 0:
			var t := module(modules[e.tuyere].id)
			# une tuyère bien plus étroite que la chambre l'étrangle
			var passage := clampf(float(rect(modules[e.tuyere]).size.x) / r.size.x, 0.4, 1.0)
			e.poussee = f.valeur * gain * t.valeur * passage
			e.conso *= t.conso
			e.chaleur += t.chaleur
		l.append(e)
	return l

func nb_pixels() -> int:
	return couleur.size() - couleur.count(0)

## Ce qui empêche le vaisseau de décoller.
func problemes(pixels_max: int, stock := {}) -> Array[String]:
	var l: Array[String] = []
	var n := nb_pixels()
	var solide := matiere()
	var plein := solide.size() - solide.count(0)
	if plein < 40:
		l.append("Vaisseau trop petit (40 pixels au moins)")
	if n > pixels_max:
		l.append("Trop de pixels : %d sur %d" % [n, pixels_max])
	if plein > 0 and not _d_un_seul_bloc(solide, plein):
		l.append("Le vaisseau est en plusieurs morceaux")
	var montes := moteurs()
	for e in montes:
		if e.tuyere < 0:
			l.append("%s : colle une tuyère derrière" % module(modules[e.chambre].id).nom)
	if montes.is_empty() and modules.filter(func(m: Dictionary) -> bool: return module(m.id).genre == DonneesModule.Genre.MOTEUR).is_empty():
		l.append("Il manque un moteur")
	for i in modules.size():
		var r := refus_module(modules[i].id, modules[i].x, modules[i].y, i, PackedByteArray(), modules[i].get("m", false))
		if r != "":
			l.append("%s : %s" % [module(modules[i].id).nom, r.to_lower()])
	if not stock.is_empty():
		var vus := {}
		for m in modules:
			if not vus.has(m.id) and nombre(m.id) > int(stock.get(m.id, 0)):
				l.append("%s : tu n'en as pas assez" % module(m.id).nom)
			vus[m.id] = true
	return l

func _d_un_seul_bloc(solide: PackedByteArray, n: int) -> bool:
	var vus := {}
	var pile: Array[int] = [0]
	for i in solide.size():
		if solide[i] != 0:
			pile[0] = i
			break
	vus[pile[0]] = true
	while not pile.is_empty():
		var i: int = pile.pop_back()
		var x := i % large
		var y := i / large
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var j: int = i + d.x + d.y * large
			if x + d.x < 0 or x + d.x >= large or y + d.y < 0 or y + d.y >= long:
				continue
			if solide[j] != 0 and not vus.has(j):
				vus[j] = true
				pile.append(j)
	return vus.size() == n

# ------------------------------------------------------------------ caractéristiques
## Ce que donne le dessin : plus de pixels = plus solide mais plus lourd.
const FROID := 4.0 ## chaleur évacuée par la coque seule

## Le calcul est long et demandé plusieurs fois par image : on garde le dernier résultat tant que le plan n'a pas changé.
func bilan() -> Dictionary:
	var cle := hash([couleur, relief, modules, gabarit, large, long])
	if _bilan.is_empty() or cle != _cle_bilan:
		_cle_bilan = cle
		_bilan = _calculer_bilan()
	return _bilan.duplicate(true)

var _bilan := {}
var _cle_bilan := 0

func _calculer_bilan() -> Dictionary:
	var n := nb_pixels()
	var b := {"pixels": n, "coque": 40.0 + n * 0.55, "masse": 4.0 + n * 0.1, "poussee": 0.0, "soute": 10, "oxygene": 100.0, "carburant": 100.0,
		"bouclier": 0.0, "forage": 0.0, "grappin": 0.0, "scanner": 0.0, "onde": 0.0, "bombes": 0, "baies": 0, "canons": 0, "ponts": 0,
		"conso": 1.0, "chaleur": 0.0, "froid": FROID, "manoeuvre": 0.0, "desaxe": 0.0, "furtif": 0.0, "drones": [] as Array[String],
		"frein": 0.0, "radar": 0.0, "ecoute": 0.0, "leurres": Leurres.reglages().salves_de_base.x, "paillettes": Leurres.reglages().salves_de_base.y}
	var gm := Vector2.ZERO  # centre de masse et centre de poussée, en pixels du plan
	var gp := Vector2.ZERO
	var brule := 0.0
	for i in couleur.size():
		if couleur[i] != 0:
			gm += Vector2(i % large + 0.5, i / large + 0.5)
	gm = gm * 0.1 + (gm / n * 4.0 if n > 0 else Vector2(large, long) * 2.0)
	for m in modules:
		var f := module(m.id)
		var r := rect(m)
		var milieu := Vector2(r.position) + Vector2(r.size) * 0.5
		b.masse += f.masse
		gm += milieu * f.masse
		b.coque += f.solidite
		b.manoeuvre += f.manoeuvre
		match f.genre:
			DonneesModule.Genre.MOTEUR:
				b.poussee += f.valeur
				gp += milieu * f.valeur
				brule += f.valeur * f.conso
			DonneesModule.Genre.POSTE: b.oxygene += f.valeur
			DonneesModule.Genre.AILE: b.manoeuvre += f.valeur
			DonneesModule.Genre.RADIATEUR: b.froid += f.valeur
			DonneesModule.Genre.CANON: b.canons += 1
			DonneesModule.Genre.FOREUSE: b.forage += f.valeur
			DonneesModule.Genre.GRAPPIN: b.grappin = maxf(b.grappin, f.valeur)
			DonneesModule.Genre.SOUTE: b.soute += int(f.valeur)
			DonneesModule.Genre.BOUCLIER: b.bouclier += f.valeur
			DonneesModule.Genre.RESERVOIR: b.carburant += f.valeur
			DonneesModule.Genre.OXYGENE: b.oxygene += f.valeur
			DonneesModule.Genre.BAIE: b.baies += int(f.valeur)
			DonneesModule.Genre.PONT: b.ponts += int(f.valeur)
			DonneesModule.Genre.SCANNER: b.scanner = maxf(b.scanner, f.valeur)
			DonneesModule.Genre.FURTIF: b.furtif += f.valeur
			DonneesModule.Genre.FREIN: b.frein += f.valeur
			DonneesModule.Genre.RADAR: b.radar += f.valeur
			DonneesModule.Genre.ECOUTE: b.ecoute += f.valeur
			DonneesModule.Genre.REPULSEUR: b.onde = maxf(b.onde, f.valeur)
			DonneesModule.Genre.BOMBES: b.bombes += 1
			DonneesModule.Genre.LEURRES: b.leurres += roundi(f.valeur)
			DonneesModule.Genre.PAILLETTES: b.paillettes += roundi(f.valeur)
			DonneesModule.Genre.DRONES:
				for i in int(f.valeur):
					b.drones.append(f.drone)
	for e in moteurs():
		b.chaleur += e.chaleur if e.tuyere >= 0 else 0.0
	var bride := clampf(b.froid / b.chaleur, 0.5, 1.0) if b.chaleur > 0.0 else 1.0
	for e in moteurs():
		b.poussee += e.poussee * bride
		gp += Vector2(e.x, e.y) * e.poussee * bride
		brule += e.poussee * bride * e.conso
	b.furtif *= clampf(75.0 / b.masse, 0.25, 1.4) # plus le vaisseau est gros, plus c'est dur de le cacher
	b["bride"] = bride
	b["cm"] = gm / b.masse
	b["cp"] = gp / b.poussee if b.poussee > 0.0 else b.cm
	if b.poussee > 0.0:
		b.conso = brule / b.poussee
		b.desaxe = maxf(absf(b.cp.x - b.cm.x) - 0.6, 0.0) # un petit décalage ne se sent pas
	var c := fiche_gabarit()
	b.coque *= c.coque
	b.soute = int(b.soute * c.soute)
	b.bouclier *= c.bouclier
	b.scanner *= c.capteurs
	b.oxygene *= c.autonomie
	b.carburant *= c.autonomie
	b.furtif *= c.furtif
	var v: float = 42.0 * b.poussee / b.masse * c.vitesse
	b["vitesse"] = clampf(v if v < 200.0 else 200.0 + (v - 200.0) * 0.35, 25.0, 300.0) # au-delà de 200, chaque point coûte plus cher
	b["virage"] = clampf((165.0 - minf(b.masse, 170.0) * 0.7) * c.virage * (1.0 + minf(b.manoeuvre, 80.0) / 100.0) * (1.0 - minf(b.desaxe * 0.09, 0.6)), 20.0, 210.0)
	b["arret"] = minf(35.7 * b.frein / b.masse, 1000.0) # freinage des rétrofusées, comme la poussée : plus il est lourd, moins il freine
	var rr := Radar.reglages()
	b.radar = minf((rr.base + rr.part_masse * sqrt(b.masse)) * c.radar + b.radar + b.scanner * 0.25, rr.maximum)
	b.ecoute = c.radar_ecoute * (1.0 + b.ecoute / 100.0)
	b["degats"] = c.degats
	return b

## Fiche de vaisseau utilisable par le jeu. « cle » est le nom sous lequel le modèle 3D est rangé.
func fiche(cle: String) -> DonneesVaisseau:
	LecteurVox.ranger(cle, construire())
	var b := bilan()
	var f := DonneesVaisseau.new()
	f.nom = nom
	f.modele = cle
	f.coque = b.coque
	f.bouclier = b.bouclier
	f.regen_bouclier = b.bouclier * 0.07
	f.vitesse = b.vitesse
	f.acceleration = b.vitesse * 0.85
	f.frein = b.arret
	f.onde = b.onde
	f.masse = b.masse
	f.radar_portee = b.radar
	f.radar_ecoute = b.ecoute
	f.radar_secteur = fiche_gabarit().radar_secteur
	f.radar_tour = fiche_gabarit().radar_tour
	f.virage = b.virage
	f.capacite = DonneesVaisseau.Capacite.POSTCOMBUSTION
	f.recharge_capacite = 9.0
	f.furtivite = b.furtif
	f.drones = b.drones
	f.leurres = b.leurres
	f.paillettes = b.paillettes
	var canons := []
	for m in modules:
		var d := module(m.id)
		if d.genre == DonneesModule.Genre.BOMBES:
			f.bombes.append(_arme_de(d, cle.begins_with("plan:joueur")))
		if d.genre == DonneesModule.Genre.CANON:
			var dessin: Array = dessin_de(m)[0]
			for y in dessin.size():
				var x: int = dessin[y].find("T")
				if x >= 0:
					canons.append([m.y + y, m.x + x, _arme_de(d, cle.begins_with("plan:joueur"))])
	f.organes = organes(LecteurVox.charger(cle))
	canons.sort_custom(func(a: Array, b2: Array) -> bool: return a[1] < b2[1] if a[0] == b2[0] else a[0] < b2[0])
	for c in canons:
		f.armes.append(c[2])
	return f

## L'arme d'un canon, avec les réglages du joueur et ceux de la marque.
static func _arme_de(d: DonneesModule, joueur: bool) -> DonneesArme:
	var a: DonneesArme = Armurerie.reglee(Armurerie.id_de(d.arme)) if joueur else d.arme
	if d.marque:
		a = a.duplicate()
		a.degats *= d.marque.degats
		a.cadence /= d.marque.cadence
	return a

# ------------------------------------------------------------------ du dessin au modèle 3D
## Distance de chaque pixel au bord de la coque : c'est elle qui donne le bombé.
func _distances() -> PackedFloat32Array:
	var d := PackedFloat32Array()
	d.resize(couleur.size())
	for i in couleur.size():
		d[i] = 0.0 if couleur[i] == 0 else 99.0
	for sens in [1, -1]:
		for k in couleur.size():
			var i: int = k if sens == 1 else couleur.size() - 1 - k
			if d[i] == 0.0:
				continue
			var x := i % large
			var y := i / large
			var m := d[i]
			for v in [[-1, 0, 1.0], [0, -1, 1.0], [-1, -1, 1.4], [1, -1, 1.4]]:
				var xx: int = x + v[0] * sens
				var yy: int = y + v[1] * sens
				var vu: float = d[xx + yy * large] if xx >= 0 and yy >= 0 and xx < large and yy < long else 0.0
				m = minf(m, vu + v[2])
			d[i] = m
	return d

## Le modèle 3D du dessin. Tant que rien n'a changé, on rend celui qui est déjà fait.
func construire() -> LecteurVox.Modele:
	var cle := hash([couleur, relief, modules, gabarit])
	if _modele == null or cle != _cle_modele:
		_cle_modele = cle
		_modele = _fabriquer()
	return _modele

var _modele: LecteurVox.Modele
var _cle_modele := 0

func _fabriquer() -> LecteurVox.Modele:
	var dist := _distances()
	var plan := large * long
	var g := PackedByteArray()
	g.resize(plan * NIVEAUX)
	var haut := PackedInt32Array()
	haut.resize(plan)
	for i in plan:
		var c := couleur[i]
		if c == 0:
			continue
		var e := 1 + int(sqrt(maxf(dist[i] - 1.0, 0.0)) * 1.35)
		var dessus := MILIEU + maxi(e + relief[i] - RELIEF_MAX, 1) - 1
		var dessous := MILIEU - maxi(roundi(e * 0.75), 1)
		haut[i] = dessus
		var s := plus_sombre(c)
		var ss := plus_sombre(s)
		for z in range(dessous, dessus + 1):
			g[i + z * plan] = c if z == dessus else (s if z >= MILIEU - 1 else ss)
	for porteuse in [true, false]: # les fuselages et les ailes d'abord, l'équipement par-dessus
		for m in modules:
			if module(m.id).porteuse == porteuse:
				_estamper(g, haut, m)
	return _convertir(g)

## Pose un module en relief sur la coque.
func _estamper(g: PackedByteArray, haut: PackedInt32Array, m: Dictionary) -> void:
	var f := module(m.id)
	var plan := large * long
	var r := rect(m).intersection(Rect2i(0, 0, large, long))
	var d := dessin_de(m)
	if f.porteuse:
		_estamper_porteuse(g, haut, f, d, r, m)
		return
	var base := MILIEU
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			base = maxi(base, haut[x + y * large])
	base = mini(base, NIVEAUX - 12)
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var lettre: String = d[0][y - m.y][x - m.x]
			if lettre == ".":
				continue
			var c := teinte_de(f, lettre)
			var i := x + y * large
			var sommet: int = base + d[1][y - m.y][x - m.x].to_int()
			var bas := MILIEU - 2 if f.genre == DonneesModule.Genre.MOTEUR else maxi(haut[i] - 1, MILIEU - 1)
			if haut[i] == 0: # rien dessous : la pièce est pleine des deux côtés
				bas = maxi(2 * MILIEU - sommet, 1)
			var s := c if c == LecteurVox.IDX_REACTEUR else plus_sombre(c)
			for z in range(bas, sommet + 1):
				g[i + z * plan] = c if z == sommet else s
			if lettre == "#": # la tuyère est entourée d'une collerette sombre
				var bord := x == r.position.x or x == r.end.x - 1
				for z in range(bas, sommet + 1):
					g[i + z * plan] = LecteurVox.IDX_REACTEUR if not bord and z > bas and z < mini(sommet, bas + 5) else LETTRES["1"]
			for z in range(sommet + 1, NIVEAUX): # une baie creuse la coque
				g[i + z * plan] = 0
			if lettre == "T":
				g[i + (sommet + 1) * plan] = LecteurVox.IDX_TOURELLE

## Fuselage, aile, poste : un volume plein, sur lequel on peut poser autre chose.
func _estamper_porteuse(g: PackedByteArray, haut: PackedInt32Array, f: DonneesModule, d: Array, r: Rect2i, m: Dictionary) -> void:
	var plan := large * long
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var lettre: String = d[0][y - m.y][x - m.x]
			if lettre == ".":
				continue
			var h: int = d[1][y - m.y][x - m.x].to_int()
			var c := teinte_de(f, lettre)
			var s := plus_sombre(c)
			var i := x + y * large
			var sommet := maxi(MILIEU + h - 1, haut[i])
			for z in range(MILIEU - maxi(roundi(h * 0.75), 1), sommet + 1):
				g[i + z * plan] = c if z == sommet else (s if z >= MILIEU - 1 else plus_sombre(s))
			haut[i] = sommet

func _convertir(g: PackedByteArray) -> LecteurVox.Modele:
	var plan := large * long
	var lo := Vector3i(999, 999, 999)
	var hi := Vector3i(-1, -1, -1)
	var liste := PackedInt32Array()
	for i in g.size():
		if g[i] != 0:
			var p := Vector3i(i % large, long - 1 - (i % plan) / large, i / plan)
			lo = lo.min(p)
			hi = hi.max(p)
			liste.append(i)
	if liste.is_empty():
		return LecteurVox.assembler(PackedByteArray([0, 0, 0, 14]), 0, 1, Vector3i.ONE, palette())
	var o := PackedByteArray()
	o.resize(liste.size() * 4)
	for k in liste.size():
		var i := liste[k]
		o[k * 4] = i % large - lo.x
		o[k * 4 + 1] = long - 1 - (i % plan) / large - lo.y
		o[k * 4 + 2] = i / plan - lo.z
		o[k * 4 + 3] = g[i]
	var m := LecteurVox.assembler(o, 0, liste.size(), hi - lo + Vector3i.ONE, palette(), false, fiche_gabarit().echelle)
	m.coin = lo
	return m

static var _icones := {}

## Le vaisseau vu de dessus, nez à droite, sans fabriquer son modèle 3D : les listes du hangar s'ouvrent tout de suite.
func icone() -> ImageTexture:
	var cle := hash([couleur, modules, gabarit])
	if _icones.has(cle):
		return _icones[cle]
	var img := Image.create(long, large, false, Image.FORMAT_RGBA8)
	var pal := palette()
	for i in couleur.size():
		if couleur[i] != 0:
			img.set_pixel(long - 1 - i / large, i % large, pal[couleur[i]])
	for porteuse in [true, false]:
		for m in modules:
			var f := module(m.id)
			if f.porteuse != porteuse:
				continue
			var d: Array = dessin_de(m)[0]
			for y in d.size():
				for x: int in d[y].length():
					if d[y][x] != "." and Rect2i(0, 0, large, long).has_point(Vector2i(m.x + x, m.y + y)):
						img.set_pixel(long - 1 - m.y - y, m.x + x, pal[teinte_de(f, d[y][x])])
	var plein := img.get_used_rect()
	_icones[cle] = ImageTexture.create_from_image(img.get_region(plein) if plein.has_area() else img)
	return _icones[cle]

# ------------------------------------------------------------------ armature
## Les pièces posées qui contiennent un organe, à leur place dans le modèle 3D (voir armature.gd).
func organes(m: LecteurVox.Modele) -> Array:
	var l := []
	var montes := {}
	for e in moteurs(): # une chambre et sa tuyère ne font qu'un moteur
		montes[e.chambre] = e
	var genres := {}
	for id: String in Armature.fiches():
		for g: String in Armature.fiches()[id].genres:
			genres[DonneesModule.Genre[g]] = id
	for i in modules.size():
		var f := module(modules[i].id)
		if not genres.has(f.genre):
			continue
		var r := rect(modules[i])
		var p := {"id": genres[f.genre], "cle": "%s:%d:%d" % [modules[i].id, modules[i].x, modules[i].y], "valeur": maxf(f.valeur, 1.0), "nom": "", "genre": f.genre}
		var haut := 6.0
		match f.genre:
			DonneesModule.Genre.MOTEUR, DonneesModule.Genre.CHAMBRE:
				if montes.has(i):
					if montes[i].tuyere >= 0:
						r = r.merge(rect(modules[montes[i].tuyere]))
					p.valeur = maxf(montes[i].poussee, 1.0)
				haut = 9.0
			DonneesModule.Genre.CANON, DonneesModule.Genre.BOMBES: p.nom = f.arme.nom
			DonneesModule.Genre.FOREUSE, DonneesModule.Genre.GRAPPIN: p.nom = f.nom.get_slice(" ", 0)
			DonneesModule.Genre.AILE: haut = 3.0
		p["centre"] = _dans_le_modele(m, Vector3(r.position.x + r.size.x * 0.5, r.position.y + r.size.y * 0.5, MILIEU + (3.0 if f.genre == DonneesModule.Genre.CANON else 0.5)))
		p["demi"] = Vector3(r.size.x * 0.5, haut * 0.5, r.size.y * 0.5) * fiche_gabarit().echelle
		l.append(p)
	return l

## De la grille du plan (x, y vers l'arrière, z vers le haut) au repère du modèle.
func _dans_le_modele(m: LecteurVox.Modele, p: Vector3) -> Vector3:
	var e := fiche_gabarit().echelle
	var dim := Vector3(m.taille.x, m.taille.z, m.taille.y) / e # largeur, longueur, hauteur
	return Vector3(p.x - m.coin.x - dim.x * 0.5, p.z - m.coin.z - dim.z * 0.42, dim.y * 0.5 - (long - p.y - m.coin.y)) * e

# ------------------------------------------------------------------ copie, fichiers
func copie() -> Plan:
	var p := Plan.new(gabarit)
	p.nom = nom
	p.couleur = couleur.duplicate()
	p.relief = relief.duplicate()
	p.modules = modules.duplicate(true)
	return p

func ecrire() -> Dictionary:
	var c := []
	var r := []
	for y in long:
		var a := ""
		var b := ""
		for x in large:
			a += "%02x" % couleur[x + y * large]
			b += str(relief[x + y * large])
		c.append(a)
		r.append(b)
	return {"nom": nom, "gabarit": gabarit, "couleur": c, "relief": r, "modules": modules.duplicate(true)}

static func lire(d: Dictionary) -> Plan:
	var p := Plan.new(str(d.get("gabarit", "2_polyvalent")))
	p.nom = str(d.get("nom", "Sans nom"))
	var c: Array = d.get("couleur", [])
	var r: Array = d.get("relief", [])
	for y in mini(c.size(), p.long):
		for x in mini(str(c[y]).length() / 2, p.large):
			p.couleur[x + y * p.large] = str(c[y]).substr(x * 2, 2).hex_to_int()
			if y < r.size() and x < str(r[y]).length():
				p.relief[x + y * p.large] = clampi(str(r[y])[x].to_int(), 0, RELIEF_MAX * 2)
	for m in d.get("modules", []):
		if existe(str(m.id)):
			var n := {"id": str(m.id), "x": int(m.x), "y": int(m.y)}
			if m.get("m", false):
				n["m"] = true
			p.modules.append(n)
	return p

static func charger(chemin: String) -> Plan:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(chemin))
	if d is Dictionary:
		return lire(d)
	push_error("Plan illisible : " + chemin)
	return Plan.new()

## Reprend un dessin fait dans un autre logiciel. Le transparent devient du vide.
func importer_image(img: Image) -> void:
	img.convert(Image.FORMAT_RGBA8)
	var zone := img.get_used_rect()
	if zone.size.x < 1 or zone.size.y < 1:
		return
	img = img.get_region(zone)
	var k := minf(1.0, minf(float(large) / img.get_width(), float(long) / img.get_height()))
	if k < 1.0:
		img.resize(maxi(int(img.get_width() * k), 1), maxi(int(img.get_height() * k), 1), Image.INTERPOLATE_NEAREST)
	couleur.fill(0)
	relief.fill(RELIEF_MAX)
	modules.clear()
	var ox := (large - img.get_width()) / 2
	var oy := (long - img.get_height()) / 2
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.5:
				couleur[x + ox + (y + oy) * large] = plus_proche(c)
