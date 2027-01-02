## Une base du joueur sur une planète : bâtiments, stock, production, livraisons et attaques.
## Elle vit à part de l'affichage : elle produit aussi quand on est ailleurs, et se sauvegarde avec la partie.
class_name Colonie
extends RefCounted

const DOSSIER_RECETTES := "res://donnees/recettes/"
const DOSSIER_BATIMENTS := "res://donnees/batiments/"
## Places de stock sans entrepôt.
const STOCK_BASE := 40
## Matière vendable par unité de minerai qu'une foreuse sort du sol.
const PART_FOREUSE := 0.11
## Un gisement épuisé donne encore un peu.
const PART_EPUISE := 0.3
## Une foreuse ménage son gisement : il baisse moins vite qu'avec un mécha.
const USURE := 0.35
## Part du rendement d'un mécha laissé seul au garage.
const PART_GARAGE := 0.035
const PART_CRISTAL := 0.12
## La navette part toutes les N secondes, avec N places, et vend un peu moins cher qu'au comptoir.
const NAVETTE_PERIODE := 75.0
const NAVETTE_PLACES := 30
const NAVETTE_PRIX := 0.8
## Attaques : délai entre deux, puis temps laissé pour revenir défendre.
const DELAI_ATTAQUE := Vector2(400, 700)
const PREAVIS := 100.0
## En notre absence : combien de pillards arrête chaque défense, et secondes d'arrêt de la production par pillard qui passe.
const ARRET_TOURELLE := 1.5
const ARRET_DOME := 1.5
const ARRET_ANTIAERIEN := 0.5
const PANNE_PILLAGE := 75.0
const BATIMENTS_MIN := 3

var planete := ""
var batiments: Array[Dictionary] = [] ## {id, x, z, angle, coque (0 à 1), alimente, gisement, recette, t}
var stock := {}
var garder := {}        ## matières que la navette ne doit pas vendre
var gisements := {}     ## numéro du gisement -> minerai restant (seulement s'il a changé)
var vus := {}           ## gisements découverts
var machines := {}      ## machines laissées au garage : fiche -> nombre
var gains := 0          ## crédits rapportés par la navette
var menace := 0.0       ## secondes avant l'arrivée des pillards, 0 = calme
var assaillants := 0
var panne := 0.0        ## secondes avant que la base reprenne, après un pillage
var a_replacer := false ## la carte a changé depuis la construction : la base sera reposée sur le terrain plat de l'arrivée
var place := -1         ## à plusieurs : le terrain de départ où elle est bâtie
var presente := false   ## le joueur est sur place

var _fractions := {}
var _prochaine := 0.0
var _debits := {}       ## matière -> unités par minute, lissé

static var _recettes := {}

func _init(id := "") -> void:
	planete = id
	_prochaine = randf_range(DELAI_ATTAQUE.x, DELAI_ATTAQUE.y)

func fiche() -> DonneesSurface:
	return Jeu.lire(Jeu.DOSSIER_PLANETES + planete + ".tres")

static func recettes() -> Dictionary:
	if _recettes.is_empty():
		for f in ResourceLoader.list_directory(DOSSIER_RECETTES):
			if f.ends_with(".tres"):
				_recettes[f.get_basename()] = load(DOSSIER_RECETTES + f)
	return _recettes

static func fiche_batiment(id: String) -> DonneesBatiment:
	return Jeu.lire(DOSSIER_BATIMENTS + id + ".tres")

## Cœur de la base : son générateur, ou son premier bâtiment.
func centre() -> Vector3:
	for b in batiments:
		if fiche_batiment(b.id).role == DonneesBatiment.Role.GENERATEUR:
			return Vector3(b.x, 0, b.z)
	return Vector3(batiments[0].x, 0, batiments[0].z) if active() else Vector3.INF

func active() -> bool:
	return not batiments.is_empty()

# ------------------------------------------------------------------ stock
func places() -> int:
	var n := STOCK_BASE if active() else 0
	for b in batiments:
		n += fiche_batiment(b.id).stockage
	return n

func charge() -> int:
	var n := 0
	for k in stock:
		n += int(stock[k])
	return n

func contient(id: String) -> int:
	return int(stock.get(id, 0))

func ranger(id: String, n: int) -> int:
	n = clampi(n, 0, maxi(places() - charge(), 0))
	if n > 0:
		stock[id] = contient(id) + n
	return n

func retirer(id: String, n: int) -> int:
	n = mini(n, contient(id))
	stock[id] = contient(id) - n
	if stock[id] <= 0:
		stock.erase(id)
	return n

## Ajoute une quantité à virgule : le reste attend le prochain passage. Renvoie les unités entières rangées.
func verser(id: String, q: float) -> int:
	_fractions[id] = float(_fractions.get(id, 0.0)) + q
	var n := int(_fractions[id])
	if n <= 0:
		return 0
	_fractions[id] -= n
	return ranger(id, n)

# ------------------------------------------------------------------ construction, payée en matières
## Ce qui manque pour payer (soute du vaisseau et stock de la base réunis). Chaîne vide = c'est bon.
func manque(f: DonneesBatiment) -> String:
	if Profil.sol_libre:
		return ""
	var l := []
	for id: String in f.materiaux:
		var n := int(f.materiaux[id]) - contient(id) - int(Profil.cale.get(id, 0))
		if n > 0:
			l.append("%d %s" % [n, Profil.ressource(id).nom])
	return "" if l.is_empty() else "Il manque " + ", ".join(l)

func payer(f: DonneesBatiment) -> void:
	if Profil.sol_libre:
		return
	for id: String in f.materiaux:
		var n := int(f.materiaux[id])
		n -= retirer(id, n)
		Profil.retirer(id, n)

# ------------------------------------------------------------------ production
## Fait tourner la base. Renvoie les nouvelles à annoncer : [texte, couleur].
func avancer(delta: float) -> Array:
	var nouvelles := []
	if not active():
		return nouvelles
	var f := fiche()
	var garages := 0
	panne = maxf(panne - delta, 0.0)
	for b in batiments:
		if not b.alimente or panne > 0.0 and not presente:
			continue
		var d := fiche_batiment(b.id)
		match d.role:
			DonneesBatiment.Role.FOREUSE:
				_forer(b, d, f.ressource, delta)
			DonneesBatiment.Role.ATELIER:
				_transformer(b, delta)
			DonneesBatiment.Role.PLATEFORME:
				b.t += delta
				if b.t >= NAVETTE_PERIODE:
					var g := _expedier()
					if g > 0:
						b.t = 0.0
						nouvelles.append(["Navette de %s : +%d cr" % [f.nom, g], Jeu.VERT])
			DonneesBatiment.Role.GARAGE:
				garages += 1
	if garages > 0 and not presente and panne <= 0.0: # sur place, les machines sortent vraiment
		for id: String in machines:
			var q: float = Profil.fiche_mecha(id).minage * PART_GARAGE * int(machines[id]) * delta
			verser(f.ressource, q * (1.0 - PART_CRISTAL))
			verser("9_cristal", q * PART_CRISTAL)
	if not presente:
		_menacer(delta, f, nouvelles)
	return nouvelles

func _forer(b: Dictionary, d: DonneesBatiment, matiere: String, delta: float) -> void:
	var cle := str(b.gisement)
	var reste := float(gisements.get(cle, 0.0))
	var q := d.production / 60.0 * delta
	if reste > 0.0:
		gisements[cle] = maxf(reste - q * USURE, 0.0)
	else:
		q *= PART_EPUISE
	verser(matiere, q * PART_FOREUSE)

func _transformer(b: Dictionary, delta: float) -> void:
	var r: DonneesRecette = recettes().get(b.recette)
	if r == null:
		return
	if b.t < r.duree:
		b.t += delta
		return
	for id: String in r.entree: # il attend ce qui manque
		if contient(id) < int(r.entree[id]):
			return
	for id: String in r.entree:
		retirer(id, int(r.entree[id]))
	ranger(r.sortie, r.quantite)
	b.t = 0.0

func prix_navette(id: String) -> float:
	return Profil.ressource(id).prix * NAVETTE_PRIX

## Le plus cher part d'abord. Ce qui sert à une raffinerie reste si on l'a marqué « garder ».
func _expedier() -> int:
	var ids := stock.keys().filter(func(id: String) -> bool: return not garder.has(id))
	ids.sort_custom(func(a: String, b: String) -> bool: return prix_navette(a) > prix_navette(b))
	var place := NAVETTE_PLACES
	var g := 0.0
	for id: String in ids:
		var n := retirer(id, place)
		place -= n
		g += n * prix_navette(id)
	var t := roundi(g)
	Profil.credits += t
	gains += t
	return t

## Crédits par minute que la base peut espérer, au prix de la navette.
func rendement() -> float:
	var f := fiche()
	var t := 0.0
	for b in batiments:
		var d := fiche_batiment(b.id)
		if b.alimente and d.role == DonneesBatiment.Role.FOREUSE:
			t += d.production * PART_FOREUSE * (1.0 if float(gisements.get(str(b.gisement), 0.0)) > 0.0 else PART_EPUISE)
	return t * Profil.ressource(f.ressource).prix

func compter(role: int) -> int:
	return batiments.filter(func(b: Dictionary) -> bool: return b.alimente and fiche_batiment(b.id).role == role).size()

# ------------------------------------------------------------------ attaques en notre absence
func valeur() -> float:
	var v := batiments.size() * 60.0
	for id: String in stock:
		v += contient(id) * Profil.ressource(id).prix
	return v

func _menacer(delta: float, f: DonneesSurface, nouvelles: Array) -> void:
	if batiments.size() < BATIMENTS_MIN:
		return
	if menace > 0.0:
		menace -= delta
		if menace <= 0.0:
			nouvelles.append(_subir(f))
		return
	_prochaine -= delta
	if _prochaine <= 0.0:
		menacer()
		nouvelles.append(["%s : %d pillards approchent de ta base. Tu as %d s" % [f.nom, assaillants, int(PREAVIS)], Jeu.ENNEMI])

func menacer() -> void:
	menace = PREAVIS
	assaillants = clampi(1 + int(valeur() / 1100.0) + randi_range(0, 2), 2, 9)
	_prochaine = randf_range(DELAI_ATTAQUE.x, DELAI_ATTAQUE.y)

## Personne n'est venu : les tourelles font ce qu'elles peuvent.
func _subir(f: DonneesSurface) -> Array:
	menace = 0.0
	var force := defense()
	var usure := clampf(assaillants / maxf(force, 0.1) - 0.5, 0.0, 1.0) * 0.16 # un assaut serré abîme les défenses : il faut revenir les réparer
	for b in batiments:
		if usure > 0.0 and _arret_de(b) > 0.0:
			b.coque = maxf(b.coque - usure, 0.1)
	var reste := ceili(assaillants - force)
	if reste <= 0:
		return ["%s : tes défenses ont repoussé %d pillards%s" % [f.nom, assaillants, ", mais elles sont abîmées" if usure > 0.05 else ""], Jeu.VERT]
	var part := clampf(0.2 * reste, 0.2, 0.7)
	panne = maxf(panne, PANNE_PILLAGE * reste)
	var perdu := 0
	for id: String in stock.keys():
		perdu += retirer(id, ceili(contient(id) * part))
	for i in mini(reste, 3):
		var b: Dictionary = batiments.pick_random()
		b.coque = maxf(b.coque - 0.2 * reste, 0.1)
	return ["%s : base pillée, %d unités volées, production arrêtée %d s. Renforce tes défenses" % [f.nom, perdu, int(panne)], Jeu.ENNEMI]

## Pillards qu'une défense arrête toute seule. Abîmée, elle en arrête moins.
func _arret_de(b: Dictionary) -> float:
	if not b.alimente:
		return 0.0
	match fiche_batiment(b.id).role:
		DonneesBatiment.Role.TOURELLE: return ARRET_TOURELLE * b.coque
		DonneesBatiment.Role.DOME: return ARRET_DOME * b.coque
		DonneesBatiment.Role.ANTIAERIEN: return ARRET_ANTIAERIEN * b.coque
	return 0.0

func defense() -> float:
	var t := 0.0
	for b in batiments:
		t += _arret_de(b)
	return t

# ------------------------------------------------------------------ sauvegarde
func ecrire() -> Dictionary:
	return {"batiments": batiments.duplicate(true), "stock": stock, "garder": garder, "gisements": gisements, "vus": vus, "machines": machines, "gains": gains, "menace": menace, "assaillants": assaillants, "prochaine": _prochaine, "a_replacer": a_replacer, "panne": panne, "place": place}

static func lire(id: String, d: Dictionary) -> Colonie:
	var c := Colonie.new(id)
	for b in d.get("batiments", []):
		if ResourceLoader.exists(DOSSIER_BATIMENTS + str(b.id) + ".tres"):
			c.batiments.append({"id": str(b.id), "x": float(b.x), "z": float(b.z), "angle": float(b.angle), "coque": float(b.coque), "alimente": bool(b.alimente), "gisement": int(b.gisement), "recette": str(b.recette), "t": float(b.t)})
	for k in d.get("stock", {}):
		if Profil.ressources().has(k):
			c.stock[k] = int(d.stock[k])
	for k in d.get("machines", {}):
		c.machines[k] = int(d.machines[k])
	c.a_replacer = bool(d.get("a_replacer", false))
	c.place = int(d.get("place", -1))
	c.panne = clampf(float(d.get("panne", 0.0)), 0.0, 3600.0)
	c.garder = d.get("garder", {})
	c.gisements = d.get("gisements", {})
	c.vus = d.get("vus", {})
	c.gains = int(d.get("gains", 0))
	c.menace = float(d.get("menace", 0.0))
	c.assaillants = int(d.get("assaillants", 0))
	c._prochaine = float(d.get("prochaine", c._prochaine))
	return c
