## Les deux factions : à qui est ce lieu, ce qu'elles pensent du joueur, et leurs vaisseaux.
class_name Factions

const DOSSIER := "res://donnees/factions/"
## Points à partir desquels une faction te voit ainsi.
const RELATIONS := [[-100, "ennemi"], [-24, "mal vu"], [-7, "neutre"], [10, "bien vu"], [30, "allié"], [60, "héros"]]
const HOSTILE := -25

static var _fiches := {}
static var _navires := {}

static func fiches() -> Dictionary:
	if _fiches.is_empty():
		for f in ResourceLoader.list_directory(DOSSIER):
			if f.ends_with(".tres"):
				_fiches[f.get_basename()] = load(DOSSIER + f)
	return _fiches

static func fiche(id: String) -> DonneesFaction:
	return fiches().get(id)

## « le Givre », au milieu d'une phrase.
static func le(id: String) -> String:
	var n := fiche(id).nom
	return n[0].to_lower() + n.substr(1)

static func rivale(id: String) -> String:
	for f: String in fiches():
		if f != id:
			return f
	return ""

## Faction d'un habitat, ou chaîne vide : le marchand n'est à personne.
static func du_comptoir(id: String) -> String:
	for f: String in fiches():
		if id in fiches()[f].habitats:
			return f
	return ""

static func de_la_planete(id: String) -> String:
	for f: String in fiches():
		if id in fiches()[f].planetes:
			return f
	return ""

# ------------------------------------------------------------------ relations
static func points(id: String) -> int:
	return int(Profil.factions.get(id, 0))

static func relation(id: String) -> String:
	var r := ""
	for x in RELATIONS:
		if points(id) >= x[0]:
			r = x[1]
	return r

## Ses patrouilles attaquent-elles à vue ?
static func hostile(id: String) -> bool:
	return id != "" and (points(id) <= HOSTILE or Profil.engagement != "" and Profil.engagement != id)

## Gagne ou perd des points. Renvoie la nouvelle à annoncer, ou une chaîne vide si rien ne change vraiment.
static func bouger(id: String, n: int) -> String:
	if id == "" or n == 0:
		return ""
	var avant := relation(id)
	Profil.factions[id] = clampi(points(id) + n, -100, 100)
	return "%s te tient pour : %s" % [fiche(id).nom, relation(id)] if relation(id) != avant else ""

## Un service rendu à l'une se sait chez l'autre.
static func servir(id: String, n: int) -> String:
	bouger(rivale(id), -ceili(n * 0.34))
	return bouger(id, n)

static func refus_engagement(id: String) -> String:
	if Profil.engagement == id:
		return "Tu en fais partie"
	if Profil.engagement != "":
		return "Quitte d'abord %s" % fiche(Profil.engagement).nom
	if points(id) < -7:
		return "On ne veut pas de toi ici"
	return ""

static func s_engager(id: String) -> void:
	if refus_engagement(id) != "":
		return
	Profil.engagement = id
	bouger(id, 15)
	bouger(rivale(id), -15)
	Profil.sauver()

static func quitter() -> void:
	bouger(Profil.engagement, -20)
	Profil.engagement = ""
	Profil.sauver()

## Multiplicateur de prix à la vente et sur les primes, dans cet habitat.
static func faveur(comptoir: String) -> float:
	var f := du_comptoir(comptoir)
	if f == "":
		return 1.0
	return 1.0 + clampf(points(f) / 100.0, -1.0, 1.0) * 0.15 + (0.1 if Profil.engagement == f else 0.0)

# ------------------------------------------------------------------ vaisseaux
## Un de ses vaisseaux, à ses couleurs et avec son arme. Fabriqué une fois, puis gardé.
static func navire(id: String, plan: String) -> DonneesVaisseau:
	var cle := id + ":" + plan
	if not _navires.has(cle):
		var p := Plan.charger("res://donnees/plans/%s.json" % plan)
		_repeindre(p, fiche(id).livree)
		var f := p.fiche("plan:faction_" + cle)
		var l := f.armes.duplicate()
		if not l.is_empty():
			l[l.size() - 1] = fiche(id).arme
		f.armes = l
		f.butin = 45
		f.capteurs = 1200.0
		_navires[cle] = f
	return _navires[cle]

static func prete(id: String, plan: String) -> bool:
	return _navires.has(id + ":" + plan)

const SOMBRES := [4, 5, 18, 22, 23, 27, 28, 34, 36, 45]
const MOYENNES := [6, 19, 24, 29, 35, 37, 46]
const CLAIRES := [20, 21, 25, 26, 30, 31, 38, 39]

static func _repeindre(p: Plan, livree: Array[int]) -> void:
	for i in p.couleur.size():
		var c := p.couleur[i]
		if c in SOMBRES:
			p.couleur[i] = livree[0]
		elif c in MOYENNES:
			p.couleur[i] = livree[1]
		elif c in CLAIRES:
			p.couleur[i] = livree[2]

# ------------------------------------------------------------------ dessin
static func embleme(d: CanvasItem, id: String, o: Vector2, c := Color.TRANSPARENT, pas := 1.0) -> void:
	var f := fiche(id)
	if f == null:
		return
	for y in f.embleme.size():
		for x in f.embleme[y].length():
			if f.embleme[y][x] == "#":
				d.draw_rect(Rect2(o + Vector2(x, y) * pas, Vector2.ONE * pas), c if c.a > 0.0 else f.couleur)
