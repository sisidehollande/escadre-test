## Les contrats proposés par les habitats, et leur avancement.
class_name Contrats

const DOSSIER := "res://donnees/contrats/"
const ACTIFS_MAX := 4
const OFFRES := 4
## Les offres changent toutes les N escales.
const DUREE_OFFRES := 3
## Réputation : seuil, titre. Chaque rang rapporte 5 % de plus à la vente et 8 % sur les primes.
const RANGS := [[0, "Inconnu"], [3, "Connu"], [8, "Apprécié"], [16, "Ami"], [28, "Pilier"]]

static var _fiches := {}

static func fiches() -> Dictionary:
	if _fiches.is_empty():
		for f in ResourceLoader.list_directory(DOSSIER):
			if f.ends_with(".tres"):
				_fiches[f.get_basename()] = load(DOSSIER + f)
	return _fiches

static func fiche(c: Dictionary) -> DonneesContrat:
	return fiches()[c.fiche]

# ------------------------------------------------------------------ réputation
static func rang(habitat: String) -> int:
	var r := 0
	for i in RANGS.size():
		if int(Profil.reputation.get(habitat, 0)) >= RANGS[i][0]:
			r = i
	return r

static func nom_rang(habitat: String) -> String:
	return RANGS[rang(habitat)][1]

# ------------------------------------------------------------------ offres
## Offres d'un habitat, toujours les mêmes jusqu'au prochain renouvellement.
static func offres(habitat: String) -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	var periode := Profil.escales / DUREE_OFFRES
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s %d %d" % [habitat, Profil.graine, periode])
	var choix := fiches().keys().filter(func(id: String) -> bool: return fiches()[id].escales_min <= Profil.escales)
	for k in OFFRES:
		if choix.is_empty():
			break
		var total := 0
		for id: String in choix:
			total += fiches()[id].poids
		var t := rng.randi() % total
		for id: String in choix:
			t -= fiches()[id].poids
			if t < 0:
				var c := _composer(id, habitat, rng, "%s:%d:%d" % [habitat, periode, k])
				choix.erase(id)
				if not c.is_empty() and not Profil.contrats_vus.has(c.cle):
					l.append(c)
				break
	return l

static func _composer(id: String, habitat: String, rng: RandomNumberGenerator, cle: String) -> Dictionary:
	var f: DonneesContrat = fiches()[id]
	var cible := ""
	var nom := ""
	var unite := f.prime_unite
	match f.type:
		DonneesContrat.Type.LIVRER:
			var h: DonneesComptoir = Profil.comptoirs()[habitat]
			if h.besoins.is_empty():
				return {}
			cible = h.besoins[rng.randi() % h.besoins.size()]
			nom = Profil.ressource(cible).nom.to_lower()
			unite *= Profil.ressource(cible).prix * float(h.prix.get(cible, 1.0))
		DonneesContrat.Type.PASSAGERS:
			var l := Profil.comptoirs().keys().filter(func(c: String) -> bool: return c != habitat and not Profil.comptoirs()[c].mobile)
			cible = l[rng.randi() % l.size()]
			nom = Profil.comptoirs()[cible].nom
		DonneesContrat.Type.BANDITS:
			nom = "bandits"
		_:
			var l := Jeu.planetes().filter(func(p: DonneesSurface) -> bool:
				return p.postes.any(func(q: String) -> bool: return load("res://donnees/postes/%s.tres" % q).etat != DonneesPoste.Etat.HABITE) if f.type == DonneesContrat.Type.FOUILLE else (not p.faune.is_empty() or f.type == DonneesContrat.Type.CAMP))
			if l.is_empty():
				return {}
			var p: DonneesSurface = l[rng.randi() % l.size()]
			cible = Profil.planete_id(p)
			nom = p.nom
	var n := rng.randi_range(f.quantite.x, f.quantite.y)
	if f.type == DonneesContrat.Type.LIVRER: # les matières chères se livrent en petites quantités
		n = maxi(roundi(n * 10.0 / maxf(Profil.ressource(cible).prix, 10.0)), 2)
	var ecrire := func(t: String) -> String: return t.replace("{n}", str(n)).replace("{cible}", nom)
	return {"cle": cle, "fiche": id, "habitat": habitat, "cible": cible, "n": n, "fait": 0, "titre": ecrire.call(f.titre), "texte": ecrire.call(f.texte),
		"prime": roundi((f.prime + n * unite) * (1.0 + 0.08 * rang(habitat)) * Factions.faveur(habitat) / 5.0) * 5}

## Pourquoi on ne peut pas accepter. Chaîne vide = c'est bon.
static func refus(c: Dictionary) -> String:
	if Profil.contrats.size() >= ACTIFS_MAX:
		return "Déjà %d contrats en cours" % ACTIFS_MAX
	if fiche(c).type == DonneesContrat.Type.PASSAGERS and Profil.charge() + int(c.n) > Profil.places():
		return "Il faut %d places libres en soute" % c.n
	return ""

static func accepter(c: Dictionary) -> bool:
	if refus(c) != "":
		return false
	Profil.contrats_vus[c.cle] = Profil.escales
	Profil.contrats.append(c)
	Profil.change.emit()
	return true

static func abandonner(c: Dictionary) -> void:
	Profil.contrats.erase(c)
	Profil.reputation[c.habitat] = maxi(int(Profil.reputation.get(c.habitat, 0)) - 1, 0)
	Factions.bouger(Factions.du_comptoir(c.habitat), -2)
	Profil.change.emit()

static func passagers() -> int:
	var n := 0
	for c in Profil.contrats:
		if fiche(c).type == DonneesContrat.Type.PASSAGERS:
			n += int(c.n)
	return n

# ------------------------------------------------------------------ avancement
## Quelque chose s'est passé : tous les contrats concernés avancent. Renvoie les nouvelles : [texte, couleur].
static func signaler(type: DonneesContrat.Type, cible := "", n := 1) -> Array:
	var nouvelles := []
	for c in Profil.contrats.duplicate():
		if fiche(c).type != type or c.cible != cible:
			continue
		c.fait = mini(int(c.fait) + n, int(c.n))
		if c.fait >= c.n:
			nouvelles.append([_payer(c), Jeu.VERT])
			Sons.jouer("victoire", 0.8)
	return nouvelles

static func livrable(c: Dictionary, habitat: String) -> int:
	if fiche(c).type != DonneesContrat.Type.LIVRER or c.habitat != habitat:
		return 0
	return mini(int(c.n) - int(c.fait), int(Profil.cale.get(c.cible, 0)))

static func livrer(c: Dictionary) -> String:
	var q := Profil.retirer(c.cible, livrable(c, c.habitat))
	c.fait = int(c.fait) + q
	return _payer(c) if c.fait >= c.n else "Livré : %d sur %d" % [c.fait, c.n]

## À l'accostage : les passagers arrivés descendent et paient.
static func accoster(habitat: String) -> Array:
	return signaler(DonneesContrat.Type.PASSAGERS, habitat, 9999)

static func _payer(c: Dictionary) -> String:
	Profil.contrats.erase(c)
	Profil.credits += int(c.prime)
	var avant := rang(c.habitat)
	Profil.reputation[c.habitat] = int(Profil.reputation.get(c.habitat, 0)) + fiche(c).reputation
	var camp := Factions.servir(Factions.du_comptoir(c.habitat), 3 * fiche(c).reputation) if Factions.du_comptoir(c.habitat) != "" else ""
	Profil.change.emit()
	var t := "Contrat rempli : %s, +%d cr" % [c.titre, c.prime]
	if rang(c.habitat) > avant:
		t += ". %s te tient pour : %s" % [Profil.comptoirs()[c.habitat].nom, nom_rang(c.habitat).to_lower()]
	return t + (". " + camp if camp != "" else "")

## Une ligne courte pour le suivi à l'écran.
static func suivi(c: Dictionary) -> String:
	if fiche(c).type == DonneesContrat.Type.PASSAGERS:
		return c.titre
	return "%s  %d/%d" % [c.titre, c.fait, c.n]
