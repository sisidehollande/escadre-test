## Personnalisation des armes : munition choisie et améliorations achetées, appliquées à une copie de la fiche.
class_name Armurerie
extends RefCounted

const DOSSIER := "res://donnees/armes/"
const DOSSIER_MUNITIONS := "res://donnees/munitions/"
const STANDARD := "1_standard"
const NIVEAU_MAX := 3
## Chaque piste : nom, gain par niveau.
const PISTES := {"puissance": ["Puissance", 0.18], "cadence": ["Cadence", 0.14], "portee": ["Portée", 0.15]}

static var _munitions := {}

static func fiche(id: String) -> DonneesArme:
	return Jeu.lire(DOSSIER + id + ".tres")

static func id_de(a: DonneesArme) -> String:
	return a.resource_path.get_file().get_basename()

static func munitions() -> Dictionary:
	if _munitions.is_empty():
		for f in ResourceLoader.list_directory(DOSSIER_MUNITIONS):
			if f.ends_with(".tres"):
				_munitions[f.get_basename()] = load(DOSSIER_MUNITIONS + f)
	return _munitions

## Armes pour les machines au sol, de la moins chère à la plus chère.
static func armes_sol() -> Array[String]:
	var l: Array[String] = []
	for f in ResourceLoader.list_directory(DOSSIER):
		if f.begins_with("sol_") and f.ends_with(".tres"):
			l.append(f.get_basename())
	l.sort_custom(func(a: String, b: String) -> bool: return fiche(a).prix < fiche(b).prix)
	return l

## Modules de canon : [nom du module, nom de l'arme].
static func armes_vaisseau() -> Array:
	var l := []
	for id in Plan.tous_les_modules():
		var m := Plan.module(id)
		if m.genre in [DonneesModule.Genre.CANON, DonneesModule.Genre.BOMBES]:
			l.append([id, id_de(m.arme)])
	l.sort_custom(func(a: Array, b: Array) -> bool: return Plan.module(a[0]).prix < Plan.module(b[0]).prix)
	return l

static func reglage(id: String) -> Dictionary:
	if not Profil.reglages.has(id):
		Profil.reglages[id] = {"munition": STANDARD, "puissance": 0, "cadence": 0, "portee": 0}
	return Profil.reglages[id]

## L'arme telle que le joueur l'a réglée.
static func reglee(id: String) -> DonneesArme:
	var a: DonneesArme = fiche(id).duplicate()
	var r := reglage(id)
	a.degats *= 1.0 + PISTES.puissance[1] * int(r.puissance)
	a.cadence /= 1.0 + PISTES.cadence[1] * int(r.cadence)
	a.portee *= 1.0 + PISTES.portee[1] * int(r.portee)
	var m: DonneesMunition = munitions().get(r.munition, munitions()[STANDARD])
	a.degats *= m.degats
	a.cadence /= m.cadence
	a.portee *= m.portee
	a.contre_bouclier *= m.contre_bouclier
	a.contre_coque *= m.contre_coque
	a.penetration *= m.penetration
	a.zone = maxf(a.zone, m.zone) if a.zone <= 0.0 else a.zone + m.zone * 0.6
	a.perce += m.perce
	a.brulure += m.brulure
	a.ionisation += m.ionisation
	if m.colore:
		a.couleur = m.couleur
	return a

## Dégâts par seconde, sans compter la zone ni la brûlure.
static func puissance(a: DonneesArme) -> float:
	if a.type == DonneesArme.Type.FAISCEAU:
		return a.degats * a.duree / maxf(a.charge + a.duree + a.cadence, 0.1)
	return a.degats * a.rafale * a.plombs / maxf(a.cadence, (a.rafale - 1) * 0.1 + 0.05)

static func prix_amelioration(id: String, piste: String) -> int:
	return int(90 + fiche(id).prix * 0.35) * (int(reglage(id)[piste]) + 1)

static func ameliorer(id: String, piste: String) -> bool:
	if int(reglage(id)[piste]) >= NIVEAU_MAX or not Profil.payer(prix_amelioration(id, piste)):
		return false
	Profil.reglages[id][piste] = int(Profil.reglages[id][piste]) + 1
	return true

## Choisit une munition, en l'achetant la première fois.
static func charger_munition(id: String, m: String) -> bool:
	if not Profil.munitions.has(m) and munitions()[m].prix > 0:
		if not Profil.payer(munitions()[m].prix):
			return false
		Profil.munitions[m] = true
	reglage(id).munition = m
	return true
