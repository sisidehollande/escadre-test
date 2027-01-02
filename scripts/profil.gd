## Tout ce qui appartient au joueur en mode Aventure, et la sauvegarde (accessible partout sous le nom « Profil »).
## Rangé à part du reste : en multijoueur, il y en aura un par joueur.
extends Node

signal change

const FICHIER := "user://aventure.json"
## Change quand la carte change : une vieille sauvegarde est alors adaptée (voir _adapter).
const VERSION := 11
## Navires ajoutés en version 16 : offerts en partie libre, même dans une sauvegarde plus ancienne.
const NOUVEAUX := ["e_harpie", "f_requin", "g_vagabond", "h_estafette", "i_crabe", "j_sextant", "k_murene", "l_enclume", "m_albatros", "n_bastion"]
## Navire et pièces de la version 17 : missiles et leurres.
const NOUVEAUX_17 := ["o_sagaie"]
const PIECES_17 := ["2b_missile_chaleur", "2c_missile_infrarouge", "2d_missile_radar", "2e_missile_lourd", "2f_missile_filoguide", "2g_lance_leurres", "2h_lance_paillettes"]
## Version 32 : le bombardier, ses soutes à bombes et les armes antiaériennes.
const NOUVEAUX_32 := ["u_raie"]
## Version 33 : la bombe lourde, montée sur la Raie.
const LOURDE := "2t_bombe_lourde"
const PIECES_32 := ["2r_soute_bombes", "2s_bombe_planante"]
const FICHIER_LIBRE := "user://partie_libre.json"
const DOSSIER_RESSOURCES := "res://donnees/ressources/"
const DOSSIER_COMPTOIRS := "res://donnees/comptoirs/"
## Agrandissements du chantier : multiplicateur de pixels autorisés, prix.
const CHANTIERS := [[1.0, 0], [1.5, 250], [2.1, 600], [2.9, 1300], [9.0, 2600]]
const PRIX_ASTROPORT := 1500
## Un mécha acheté au port coûte son prix de fiche multiplié par ce nombre.
const PRIX_MECHA := 5
## Le marchand itinérant vend à ce prix, par rapport au neuf.
const REMISE_MARCHAND := 0.7

## Tous les vaisseaux du joueur : {plan, coque (de 0 à 1), a_bord (transporté par l'amiral), id, mere (id du géant dont il est l'escadre, 0 sinon)}.
var flotte: Array[Dictionary] = []
## Celui que l'on sort du hangar.
var actif := 0
## Dessin du vaisseau actif.
var plan: Plan:
	get:
		return flotte[actif].plan
## Dessin du vaisseau posé sur une planète : pas forcément l'actif, quand un amiral en transporte d'autres.
var plan_sol: Plan
## Ce que le joueur peut dépenser. En mode essai (donnees/essai.tres), la somme ne baisse jamais.
var credits: int:
	get:
		return ILLIMITE if illimites else _credits
	set(v):
		if illimites:
			_credits += maxi(v - ILLIMITE, 0) # les gains comptent quand même, pas les dépenses
		else:
			_credits = v
var _credits := 0
var illimites: bool = load("res://donnees/essai.tres").credits_illimites
## Essai : au sol, tout se construit et se débarque librement (donnees/essai.tres).
var sol_libre: bool = load("res://donnees/essai.tres").construction_libre
const ILLIMITE := 999999999
var stock := {}      ## module -> nombre possédé, posé ou non
var mechas := {}     ## fiche de machine (nom de fichier) -> nombre possédé
var cale := {}       ## matière -> quantité à bord
var chantier := 0
var coque: float:    ## part de coque restante du vaisseau actif, de 0 à 1
	get:
		return flotte[actif].coque
	set(v):
		flotte[actif].coque = v
var astroports := {} ## planète (nom de fichier) -> vrai quand un grand vaisseau peut s'y poser
var oxygene := 100.0
var carburant := 100.0
var comptoir := "1_port_brumaire"
var escales := 0
var graine := 1
var crateres := {}   ## planète -> [x, z, rayon...] : les trous de bombes (voir relief.gd)
var epuises := {}    ## astéroïdes déjà vidés -> escale où on les a vidés
var armes_sol := {}   ## armes au sol achetées (les armes gratuites sont toujours disponibles)
var equipement := {}  ## machine -> arme montée
var munitions := {}   ## munitions achetées
var reglages := {}    ## arme -> {munition, puissance, cadence, portee}
var camps := {}       ## camps de bandits rasés -> escale où on les a rasés
var colonies := {}   ## planète -> Colonie : bases du joueur
var contrats: Array[Dictionary] = []
var nouvelles := []    ## à annoncer au prochain accostage
var contrats_vus := {} ## offres déjà prises -> escale
var reputation := {}   ## habitat -> points
var factions := {}     ## faction -> points, de -100 à 100
var engagement := ""   ## faction que l'on a rejointe
var fouilles := {}     ## cachettes vidées dans les ruines -> escale
var caravane := 0.0    ## chemin parcouru par le marchand
var marchand_pris := {} ## articles déjà achetés au marchand
var remises := {}      ## pièces achetées en solde : elles se revendent moins cher
var amarre := -1      ## vaisseau amarré au comptoir quand le principal attend au large, ou -1
var au_large := []    ## place du principal pendant ce temps : x, y, z, cap
var primes := {}     ## ce qui n'arrive qu'une fois (nid détruit, conseils lus...)

var _ressources := {}
var _comptoirs := {}

func existe() -> bool:
	return FileAccess.file_exists(fichier())

## Partie libre : tout est débloqué, et la sauvegarde est à part.
var libre := false
## Jeu à plusieurs : encore une sauvegarde à part, pour que les parties en solo n'y gagnent ni n'y perdent rien.
var multi := false

func fichier() -> String:
	if multi:
		return "user://multi_libre.json" if libre else "user://multi_aventure.json"
	return FICHIER_LIBRE if libre else FICHIER

## Prépare le profil du joueur pour une partie à plusieurs : le sien, repris là où il l'a laissé.
func ouvrir_multi(tout_debloque: bool) -> void:
	multi = true
	libre = tout_debloque
	if charger():
		au_large = []
		amarre = -1
	elif libre:
		partie_libre()
	else:
		nouvelle_partie()

func nouvelle_partie() -> void:
	flotte = [{"plan": Plan.charger("res://donnees/plans/1_luciole.json"), "coque": 1.0, "a_bord": true}]
	actif = 0
	astroports = {}
	_credits = 120
	stock = {}
	for m in plan.modules:
		stock[m.id] = int(stock.get(m.id, 0)) + 1
	mechas = {}
	cale = {}
	chantier = 0
	comptoir = "1_port_brumaire"
	escales = 0
	graine = randi_range(1, 999999)
	epuises = {}
	crateres = {}
	primes = {}
	armes_sol = {}
	equipement = {}
	munitions = {}
	reglages = {}
	camps = {}
	colonies = {}
	contrats = []
	contrats_vus = {}
	reputation = {}
	factions = {}
	engagement = ""
	fouilles = {}
	caravane = 0.0
	marchand_pris = {}
	remises = {}
	origine = {}
	amarre = -1
	au_large = []
	var b := plan.bilan()
	oxygene = b.oxygene
	carburant = b.carburant
	plan_sol = plan
	sauver()

## La somme, telle qu'on l'affiche.
func texte_credits() -> String:
	return "Crédits illimités" if illimites else "%d crédits" % credits

func _offrir(f: String) -> void:
	var p := Plan.charger(Plan.DOSSIER_PLANS + f + ".json")
	for m in p.modules:
		stock[m.id] = int(stock.get(m.id, 8)) + 1
	flotte.append({"plan": p, "coque": 1.0, "a_bord": true})

## Chaque géant a sa propre escadre, livrée avec lui (« escadre » de son gabarit). À appeler quand la flotte change.
func completer_escadres() -> void:
	var haut := 0
	for v in flotte:
		haut = maxi(haut, int(v.get("id", 0)))
	for v in flotte.duplicate():
		if int(v.get("id", 0)) == 0:
			haut += 1
			v["id"] = haut
		if v.get("garni", false):
			continue
		v["garni"] = true
		for f: String in v.plan.fiche_gabarit().escadre if int(v.get("mere", 0)) == 0 else []:
			var p := Plan.charger(Plan.DOSSIER_PLANS + f + ".json")
			for m in p.modules:
				stock[m.id] = int(stock.get(m.id, 0)) + 1
				origine[m.id] = int(origine.get(m.id, 0)) + 1
			haut += 1
			flotte.append({"plan": p, "coque": 1.0, "a_bord": true, "id": haut, "mere": v.id, "garni": true})

func partie_libre() -> void:
	nouvelle_partie()
	_credits = 250000
	chantier = CHANTIERS.size() - 1
	for id in Plan.tous_les_modules():
		stock[id] = 12
	flotte.clear()
	for f: String in ["c_colosse", "a_spectre", "9_guepe", "8_cyclone", "b_ruche", "1_luciole", "d_percheron"] + NOUVEAUX_17 + NOUVEAUX + NOUVEAUX_32: # le premier est le vaisseau de sortie
		_offrir(f)
	completer_escadres()
	for id in Jeu.charger_fiches(Jeu.DOSSIER_MACHINES):
		if id.genre != DonneesMachine.Genre.ROUES:
			mechas[id_mecha(id)] = 2
	primes = {"bienvenue": true}
	for id in Armurerie.armes_sol():
		armes_sol[id] = true
	for f in Jeu.planetes():
		astroports[planete_id(f)] = true
	var b := plan.bilan()
	oxygene = b.oxygene
	carburant = b.carburant
	sauver()

## Pour lancer directement une scène de l'aventure depuis Godot (F6), sans passer par le menu.
func assurer() -> void:
	Jeu.aventure = true
	if flotte.is_empty() and not charger():
		nouvelle_partie()

func sauver() -> void:
	var f := FileAccess.open(fichier(), FileAccess.WRITE)
	if f == null:
		push_error("Sauvegarde impossible")
		return
	f.store_string(JSON.stringify({"version": VERSION, "flotte": flotte.map(func(v: Dictionary) -> Dictionary: return {"plan": v.plan.ecrire(), "coque": v.coque, "a_bord": v.a_bord, "organes": v.get("organes", {}), "id": int(v.get("id", 0)), "mere": int(v.get("mere", 0)), "garni": bool(v.get("garni", false)), "munitions": v.get("munitions", {})}),
		"actif": actif, "astroports": astroports, "credits": _credits, "stock": stock, "mechas": mechas, "cale": cale, "chantier": chantier,
		"oxygene": oxygene, "carburant": carburant, "comptoir": comptoir, "escales": escales, "graine": graine, "epuises": epuises, "crateres": crateres, "primes": primes,
		"armes_sol": armes_sol, "equipement": equipement, "munitions": munitions, "reglages": reglages, "camps": camps,
		"colonies": _colonies_ecrites(), "contrats": contrats, "contrats_vus": contrats_vus, "reputation": reputation, "factions": factions, "engagement": engagement, "fouilles": fouilles,
		"caravane": caravane, "marchand_pris": marchand_pris, "remises": remises, "origine": origine, "amarre": amarre, "au_large": au_large}, "\t"))

func charger() -> bool:
	if not existe():
		return false
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(fichier()))
	if not d is Dictionary or not d.has("flotte") or d.flotte.is_empty():
		return false
	flotte.clear()
	for v in d.flotte:
		flotte.append({"plan": Plan.lire(v.plan), "coque": float(v.coque), "a_bord": bool(v.get("a_bord", true)), "organes": v.get("organes", {}), "id": int(v.get("id", 0)), "mere": int(v.get("mere", 0)), "garni": bool(v.get("garni", false)), "munitions": v.get("munitions", {})})
	actif = clampi(int(d.get("actif", 0)), 0, flotte.size() - 1)
	astroports = d.get("astroports", {})
	_credits = int(d.get("credits", 0))
	stock = _entiers(d.get("stock", {}))
	mechas = _entiers(d.get("mechas", {}))
	cale = _entiers(d.get("cale", {}))
	chantier = clampi(int(d.get("chantier", 0)), 0, CHANTIERS.size() - 1)
	oxygene = float(d.get("oxygene", 100.0))
	carburant = float(d.get("carburant", 100.0))
	comptoir = str(d.get("comptoir", "1_port_brumaire"))
	escales = int(d.get("escales", 0))
	graine = int(d.get("graine", 1))
	epuises = _entiers(d.get("epuises", {}))
	crateres = d.get("crateres", {}) if d.get("crateres", {}) is Dictionary else {}
	primes = d.get("primes", {})
	armes_sol = d.get("armes_sol", {})
	equipement = d.get("equipement", {})
	munitions = d.get("munitions", {})
	reglages = d.get("reglages", {})
	camps = _entiers(d.get("camps", {}))
	contrats.clear()
	for c in d.get("contrats", []):
		if Contrats.fiches().has(c.get("fiche", "")) and comptoirs().has(c.get("habitat", "")):
			for k in ["n", "fait", "prime"]:
				c[k] = int(c[k])
			contrats.append(c)
	contrats_vus = _entiers(d.get("contrats_vus", {}))
	reputation = _entiers(d.get("reputation", {}))
	factions = _entiers(d.get("factions", {}))
	engagement = str(d.get("engagement", ""))
	if engagement != "" and Factions.fiche(engagement) == null:
		engagement = ""
	fouilles = _entiers(d.get("fouilles", {}))
	caravane = float(d.get("caravane", 0.0))
	marchand_pris = d.get("marchand_pris", {})
	remises = _entiers(d.get("remises", {}))
	origine = _entiers(d.get("origine", {}))
	amarre = int(d.get("amarre", -1))
	au_large = d.get("au_large", [])
	if not comptoirs().has(comptoir):
		comptoir = "1_port_brumaire"
	colonies = {}
	for k in d.get("colonies", {}):
		colonies[k] = Colonie.lire(k, d.colonies[k])
	if int(d.get("version", 1)) < 6:
		_adapter()
	elif int(d.get("version", 1)) < 7: # le relief des mondes a gagné ses plaines : les bases cherchent une nouvelle place
		_replacer_les_bases()
	if libre and int(d.get("version", 1)) < 3 and not flotte.any(func(v: Dictionary) -> bool: return v.plan.nom == "Percheron"):
		_offrir("d_percheron")
	if libre and int(d.get("version", 1)) < 4:
		for f: String in NOUVEAUX:
			_offrir(f)
	if libre and int(d.get("version", 1)) < 5:
		for f: String in NOUVEAUX_17:
			_offrir(f)
		for id: String in PIECES_17:
			stock[id] = maxi(int(stock.get(id, 0)), 12)
		for id: String in Armurerie.armes_sol():
			armes_sol[id] = true
	if libre and int(d.get("version", 1)) < 7:
		_monter_les_retros()
	if libre and int(d.get("version", 1)) < 8:
		_monter_les_ondes()
	if libre and int(d.get("version", 1)) < 9:
		for f: String in NOUVEAUX_32:
			_offrir(f)
		for id: String in PIECES_32:
			stock[id] = maxi(int(stock.get(id, 0)), 12)
		for id: String in Armurerie.armes_sol():
			armes_sol[id] = true
		for f in Jeu.charger_fiches(Jeu.DOSSIER_MACHINES):
			if f.genre in [DonneesMachine.Genre.CHAR, DonneesMachine.Genre.GIRAVION] and not mechas.has(id_mecha(f)):
				mechas[id_mecha(f)] = 2
	if libre and int(d.get("version", 1)) < 10:
		stock[LOURDE] = maxi(int(stock.get(LOURDE, 0)), 12)
		for v: Dictionary in flotte:
			if v.plan.nom == "Raie" and not v.plan.modules.any(func(m: Dictionary) -> bool: return m.id == LOURDE):
				var e := Garage.essayer(v.plan, LOURDE)
				if e.refus == "" and e.retire < 0:
					v.plan.modules.append(e.pose.duplicate())
	if int(d.get("version", 1)) < 11:
		_armer_la_raie_et_la_fouine()
	completer_escadres()
	return true

## Version 35 : la Raie et la Fouine d'origine reçoivent de quoi se battre. Un dessin modifié par le joueur n'est pas touché.
func _armer_la_raie_et_la_fouine() -> void:
	for v: Dictionary in flotte:
		var canons: Array = v.plan.modules.filter(func(m: Dictionary) -> bool: return Plan.module(m.id).genre == DonneesModule.Genre.CANON)
		if v.plan.nom == "Raie" and canons.is_empty() or v.plan.nom == "Fouine" and canons.size() == 2 and canons.all(func(m: Dictionary) -> bool: return m.id == "05_laser@3_plume"):
			var neuf := Plan.charger(Plan.DOSSIER_PLANS + ("u_raie" if v.plan.nom == "Raie" else "s_fouine") + ".json")
			if v.plan.couleur == neuf.couleur:
				v.plan.modules = neuf.modules
				v.organes = {}

## Versions 14 et 19 : la carte de l'espace et celles des planètes ont grandi. On garde tout, sauf ce qui dépendait des anciennes places.
func _adapter() -> void:
	epuises = {}
	au_large = []
	amarre = -1
	camps = {}
	equipement = {}
	_replacer_les_bases()
	oxygene = plan.bilan().oxygene
	carburant = plan.bilan().carburant

func _replacer_les_bases() -> void:
	camps = {}
	for c: Colonie in colonies.values():
		c.a_replacer = c.active()
		c.gisements = {}
		c.vus = {}

## Version 25 : les rétrofusées se montent toutes seules sur les vaisseaux d'origine qui en ont maintenant.
const RETROS := {"2i_retrofusees": ["Guêpe", "Cyclone", "Harpie", "Requin", "Lynx", "Fouine", "Luciole", "Faucon"], "2j_retrofusees_lourdes": ["Sagaie", "Estafette", "Murène", "Enclume", "Sextant"]}

## Version 29 : les plus gros vaisseaux d'origine reçoivent leur générateur d'onde.
const ONDES := ["Colosse", "Bastion", "Albatros", "Souverain", "Enclume"]

func _monter_les_ondes() -> void:
	var id := "2q_generateur_onde"
	stock[id] = maxi(int(stock.get(id, 0)), 12)
	for v: Dictionary in flotte:
		if v.plan.nom in ONDES and v.plan.bilan().onde <= 0.0:
			var e := Garage.essayer(v.plan, id)
			if e.refus == "" and e.retire < 0:
				v.plan.modules.append(e.pose.duplicate())

func _monter_les_retros() -> void:
	for id: String in RETROS:
		stock[id] = maxi(int(stock.get(id, 0)), 12)
		for v: Dictionary in flotte:
			if v.plan.nom in RETROS[id] and v.plan.bilan().frein <= 0.0:
				var e := Garage.essayer(v.plan, id)
				if e.refus == "" and e.retire < 0:
					v.plan.modules.append(e.pose.duplicate())

func crateres_de(f: DonneesSurface) -> PackedFloat32Array:
	var l: Variant = crateres.get(planete_id(f), [])
	return PackedFloat32Array(l) if l is Array else PackedFloat32Array()

## Quand on quitte un monde, ou qu'on sauvegarde : ses cratères sont gardés, arrondis à l'unité.
func garder_crateres(f: DonneesSurface, l: PackedFloat32Array) -> void:
	if l.is_empty():
		crateres.erase(planete_id(f))
	else:
		crateres[planete_id(f)] = Array(l).map(func(x: float) -> int: return roundi(x))

func _colonies_ecrites() -> Dictionary:
	var r := {}
	for k in colonies:
		if colonies[k].active() or not colonies[k].stock.is_empty():
			r[k] = colonies[k].ecrire()
	return r

## La base du joueur sur cette planète (vide tant qu'il n'a rien construit).
func colonie(id: String) -> Colonie:
	if not colonies.has(id):
		colonies[id] = Colonie.new(id)
	return colonies[id]

func avancer_colonies(delta: float) -> Array:
	var l := []
	for c: Colonie in colonies.values():
		l.append_array(c.avancer(delta))
	return l

## Le format JSON rend tous les nombres à virgule : on les remet en entiers.
func _entiers(d: Dictionary) -> Dictionary:
	var r := {}
	for k in d:
		r[k] = int(d[k])
	return r

# ------------------------------------------------------------------ fiches
func _lister(dossier: String, cache: Dictionary) -> Dictionary:
	if cache.is_empty():
		for f in ResourceLoader.list_directory(dossier):
			if f.ends_with(".tres"):
				cache[f.get_basename()] = load(dossier + f)
	return cache

func ressources() -> Dictionary:
	return _lister(DOSSIER_RESSOURCES, _ressources)

func ressource(id: String) -> DonneesRessource:
	return ressources()[id]

func comptoirs() -> Dictionary:
	return _lister(DOSSIER_COMPTOIRS, _comptoirs)

func fiche_mecha(id: String) -> DonneesMachine:
	return Jeu.lire(Jeu.DOSSIER_MACHINES + id + ".tres")

func id_mecha(f: DonneesMachine) -> String:
	return f.resource_path.get_file().get_basename()

# ------------------------------------------------------------------ soute
func places() -> int:
	return int(plan.bilan().soute)

func charge() -> int:
	var n := 0
	for k in cale:
		n += int(cale[k])
	return n + Contrats.passagers() # les passagers aussi prennent de la place

## Range une matière dans la soute. Renvoie la quantité qui a pu entrer.
func ranger(id: String, n: int) -> int:
	n = mini(n, places() - charge())
	if n <= 0:
		return 0
	cale[id] = int(cale.get(id, 0)) + n
	change.emit()
	return n

func retirer(id: String, n: int) -> int:
	n = mini(n, int(cale.get(id, 0)))
	cale[id] = int(cale.get(id, 0)) - n
	if cale[id] <= 0:
		cale.erase(id)
	change.emit()
	return n

# ------------------------------------------------------------------ commerce
## Prix d'une matière dans un comptoir. Il varie de 15 % en plus ou en moins à chaque escale.
func prix_matiere(id: String, ou := "") -> int:
	var lieu := ou if ou != "" else comptoir
	var c: DonneesComptoir = comptoirs()[lieu]
	var humeur := 0.85 + 0.3 * float(absi(hash("%s %s %d" % [id, lieu, escales])) % 1000) / 1000.0
	return maxi(1, roundi(ressource(id).prix * float(c.prix.get(id, 1.0)) * humeur * (1.0 + 0.05 * Contrats.rang(lieu)) * Factions.faveur(lieu)))

func vendre(id: String, n: int) -> int:
	var gain := retirer(id, n) * prix_matiere(id)
	credits += gain
	change.emit()
	return gain

func payer(prix: int) -> bool:
	if credits < prix:
		return false
	credits -= prix
	change.emit()
	return true

func acheter_module(id: String) -> bool:
	if not payer(Plan.module(id).prix):
		return false
	stock[id] = int(stock.get(id, 0)) + 1
	return true

## Exemplaires d'une pièce, toutes marques confondues.
func possedes(piece: String) -> int:
	var n := 0
	for id: String in stock:
		if id.get_slice("@", 0) == piece:
			n += int(stock[id])
	return n

## Une pièce livrée avec une coque neuve se revend mal : sinon, on démonterait des vaisseaux pour s'enrichir.
const REVENTE_ORIGINE := 0.3
var origine := {}      ## pièces livrées avec une coque

## Une pièce libre se revend au prix d'achat : on peut essayer sans rien perdre.
func vendre_module(id: String) -> bool:
	if disponibles(id) - plan.nombre(id) <= 0:
		return false
	if int(stock[id]) <= int(origine.get(id, 0)): # il ne reste que celles d'origine
		stock[id] = int(stock[id]) - 1
		origine[id] = int(origine[id]) - 1
		credits += roundi(Plan.module(id).prix * REVENTE_ORIGINE)
		return true
	stock[id] = int(stock[id]) - 1
	var solde := int(remises.get(id, 0)) > 0
	if solde:
		remises[id] = int(remises[id]) - 1
	credits += roundi(Plan.module(id).prix * (REMISE_MARCHAND if solde else 1.0))
	return true

func acheter_mecha(id: String) -> bool:
	if not payer(fiche_mecha(id).cout * PRIX_MECHA):
		return false
	mechas[id] = int(mechas.get(id, 0)) + 1
	return true

# ------------------------------------------------------------------ armes au sol
func possede_arme(id: String) -> bool:
	return armes_sol.has(id) or Armurerie.fiche(id).prix == 0

func acheter_arme(id: String) -> bool:
	if possede_arme(id) or not payer(Armurerie.fiche(id).prix):
		return false
	gagner_arme(id)
	return true

## Une nouvelle arme se monte toute seule là où il reste de la place.
func gagner_arme(id: String) -> void:
	armes_sol[id] = true
	for m: String in mechas:
		var l := armes_montees(m)
		if not id in l and "" in l:
			l[l.find("")] = id
			equipement[m] = l

## Une machine peut porter les armes achetées, et celles livrées avec elle.
func montable(machine: String, id: String) -> bool:
	return possede_arme(id) or id in fiche_mecha(machine).armes_serie

## Armes montées sur un type de machine, une par emplacement (vide = rien).
func armes_montees(machine: String) -> Array[String]:
	var n := fiche_mecha(machine).emplacements
	var l: Array[String] = []
	var choix: Variant = equipement.get(machine, null)
	if choix is String: # sauvegarde d'une ancienne version : une seule arme
		choix = [choix]
	if choix == null:
		choix = fiche_mecha(machine).armes_serie.duplicate() if not fiche_mecha(machine).armes_serie.is_empty() else [fiche_mecha(machine).arme] # les armes de série d'abord
		choix.append_array(Armurerie.armes_sol().filter(possede_arme))
	for id in choix:
		if l.size() < n and (str(id) == "" or montable(machine, str(id)) and not str(id) in l):
			l.append(str(id))
	while l.size() < n:
		l.append("")
	return l

## Passe à l'arme suivante sur un emplacement. Une arme déjà montée ailleurs sur la machine est sautée.
func changer_arme(machine: String, place: int) -> void:
	var l := armes_montees(machine)
	var libres: Array = Armurerie.armes_sol().filter(func(id: String) -> bool: return montable(machine, id) and (id == l[place] or not id in l))
	libres.append("")
	l[place] = libres[(libres.find(l[place]) + 1) % libres.size()]
	if l.all(func(id: String) -> bool: return id == ""):
		l[0] = fiche_mecha(machine).arme
	equipement[machine] = l

func pixels_max(p: Plan = null) -> int:
	p = p if p else plan
	return mini(int(p.fiche_gabarit().pixels * CHANTIERS[chantier][0]), p.large * p.long)

## Modules que le vaisseau actif peut utiliser : ceux que les autres vaisseaux n'ont pas pris.
func disponibles(id: String) -> int:
	var n := int(stock.get(id, 0))
	for i in flotte.size():
		if i != actif:
			n -= flotte[i].plan.nombre(id)
	return n

func stock_pour_actif() -> Dictionary:
	var d := {}
	for id in stock:
		d[id] = disponibles(id)
	return d

# ------------------------------------------------------------------ flotte
func fiche_gabarit(id: String) -> DonneesGabarit:
	return Jeu.lire(Plan.DOSSIER_GABARITS + id + ".tres")

## Un vaisseau neuf arrive avec son plan de départ et les modules de ce plan.
func acheter_vaisseau(id: String) -> bool:
	var g := fiche_gabarit(id)
	if not payer(g.prix):
		return false
	var p := Plan.charger(g.plan)
	for m in p.modules:
		stock[m.id] = int(stock.get(m.id, 0)) + 1
		origine[m.id] = int(origine.get(m.id, 0)) + 1
	flotte.append({"plan": p, "coque": 1.0, "a_bord": true})
	completer_escadres()
	return true

func pont() -> int:
	return int(plan.bilan().ponts)

## Le vaisseau qui est vraiment à quai : l'actif, sauf si on est venu avec un petit vaisseau de l'escadre.
func vaisseau_amarre() -> int:
	return amarre if amarre in embarques() and au_large.size() == 4 else actif

## Numéros des vaisseaux transportés par l'actif, dans la limite de ses ponts : son escadre d'abord, puis les autres.
func embarques() -> Array[int]:
	var l: Array[int] = []
	var place := pont()
	for escadre in [true, false]:
		for i in flotte.size():
			var e: int = flotte[i].plan.fiche_gabarit().encombrement
			if i != actif and est_de_l_escadre(i) == escadre and int(flotte[i].get("mere", 0)) in [0, int(flotte[actif].get("id", 0))] \
					and flotte[i].a_bord and e > 0 and e <= place and flotte[i].coque > 0.0:
				place -= e
				l.append(i)
	return l

## Ce vaisseau a-t-il été livré avec un géant ?
func est_de_l_escadre(i: int) -> bool:
	return int(flotte[i].get("mere", 0)) > 0

func cle_modele(i: int) -> String:
	return "plan:joueur%d" % i

func planete_id(f: DonneesSurface) -> String:
	return f.resource_path.get_file().get_basename()

func acheter_astroport(id: String) -> bool:
	if astroports.has(id) or not payer(PRIX_ASTROPORT):
		return false
	astroports[id] = true
	return true

func agrandir_chantier() -> bool:
	if chantier + 1 >= CHANTIERS.size() or not payer(CHANTIERS[chantier + 1][1]):
		return false
	chantier += 1
	return true

func prix_reparation() -> int:
	var t := 0.0
	for v in flotte:
		t += (1.0 - v.coque) * v.plan.bilan().coque * 0.25
		var abimes: Dictionary = v.get("organes", {})
		for cle: String in abimes:
			t += (1.0 - float(abimes[cle])) * prix_organe(cle)
	return ceili(t - 0.01)

## Prix d'un organe à remplacer, d'après sa clé (« s:7_reservoir », ou « pièce:x:y » pour une pièce du plan).
func prix_organe(cle: String) -> float:
	if cle.begins_with("s:"):
		return Armature.fiches()[cle.substr(2)].prix if Armature.fiches().has(cle.substr(2)) else 25.0
	var id := cle.get_slice(":", 0)
	return Plan.module(id).prix * 0.2 if Plan.existe(id) else 25.0

func reparer(part := 1.0) -> void:
	for v in flotte:
		v.coque += (1.0 - v.coque) * part
		var o: Dictionary = v.get("organes", {})
		for cle in o.keys():
			o[cle] = float(o[cle]) + (1.0 - float(o[cle])) * part
			if o[cle] > 0.995:
				o.erase(cle)

func prix_plein() -> int:
	var b := plan.bilan()
	var t := (maxf(b.oxygene - oxygene, 0.0) + maxf(b.carburant - carburant, 0.0)) * 0.15
	for v in flotte:
		if not v.get("munitions", {}).is_empty():
			t += Chargeurs.du_plan(v.plan, v.munitions).prix()
	return ceili(t - 0.01)

## Munitions de toute la flotte. « part » : au moins cette part du plein.
func recharger_munitions(part := 1.0) -> void:
	for v in flotte:
		if part >= 1.0:
			v["munitions"] = {}
		elif not v.get("munitions", {}).is_empty():
			var c := Chargeurs.du_plan(v.plan, v.munitions)
			c.remplir(part)
			v["munitions"] = c.ecrire()

## Remplit les réserves avec une unité de matière : glace, propergol ou air comprimé. Renvoie son nom, ou rien.
## « source » : la soute, ou le stock d'une base.
func recycler(source: Dictionary = cale) -> String:
	var b := plan.bilan()
	var choix := ""
	var mieux := 0.0
	for id: String in source: # la matière qui comble le mieux ce qui manque
		var f := ressource(id)
		var air := minf(f.recyclage + f.donne_air, b.oxygene - oxygene)
		var brut := minf(f.recyclage + f.donne_carburant, b.carburant - carburant)
		if (air + brut) > mieux + 0.01 and int(source[id]) > 0:
			mieux = air + brut
			choix = id
	if choix == "" or mieux < 1.0:
		return ""
	source[choix] = int(source[choix]) - 1
	if source[choix] <= 0:
		source.erase(choix)
	var r := ressource(choix)
	oxygene = minf(oxygene + r.recyclage + r.donne_air, b.oxygene)
	carburant = minf(carburant + r.recyclage + r.donne_carburant, b.carburant)
	change.emit()
	return r.nom

## Vaisseau perdu : la capsule rentre au port, sans la cargaison.
func naufrage() -> void:
	amarre = -1
	au_large = []
	cale = {}
	contrats = contrats.filter(func(c: Dictionary) -> bool: return Contrats.fiche(c).type != DonneesContrat.Type.PASSAGERS) # les passagers prennent une autre navette
	if not multi: # entre joueurs, on perd déjà la cargaison
		credits = int(credits * 0.8)
	for v in flotte: # l'actif est reconstruit, les autres restent à réparer
		v.coque = maxf(v.coque, 0.05)
	coque = 1.0
	flotte[actif].organes = {}
	recharger_munitions()
	comptoir = "1_port_brumaire"
	var b := plan.bilan()
	oxygene = b.oxygene
	carburant = b.carburant
	escales += 1
	sauver()
	change.emit()

## Arrivée dans un comptoir. Il offre la moitié du plein : on ne reste jamais bloqué.
func faire_escale(id: String) -> void:
	comptoir = id
	escales += 1
	for v in flotte: # une épave remorquée jusqu'ici attend d'être réparée
		v.coque = maxf(v.coque, 0.05)
	var b := plan.bilan()
	recharger_munitions(0.5)
	oxygene = maxf(oxygene, b.oxygene * 0.5)
	carburant = maxf(carburant, b.carburant * 0.5)
	for k in epuises.keys() if not Reseau.actif() else []: # les astéroïdes se renouvellent au bout de quelques escales
		if escales - int(epuises[k]) > 6:
			epuises.erase(k)
	sauver()
