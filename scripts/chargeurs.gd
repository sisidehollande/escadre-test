## Les munitions d'un vaisseau ou d'une machine : combien il en reste pour chaque arme, par son nom.
## Une arme à énergie (laser, arc...) n'est pas dans la liste : elle fabrique ses tirs et ne s'épuise jamais.
## La contenance se règle dans la fiche de l'arme (« chargeur », donnees/armes/).
class_name Chargeurs
extends RefCounted

## Prix d'un coup, par point de dégât : les missiles coûtent plus cher que les obus. Prix d'une salve de leurres.
const PRIX_OBUS := 0.01
const PRIX_MISSILE := 0.15
const PRIX_LEURRE := 3.0

var reste := {}
var plein := {}
var _prix := {}
var _energie := false ## il a au moins une arme qui ne s'épuise pas

func ajouter(a: DonneesArme, nombre := 1) -> void:
	if a.chargeur <= 0:
		_energie = true
		return
	plein[a.nom] = int(plein.get(a.nom, 0)) + a.chargeur * nombre
	reste[a.nom] = plein[a.nom]
	_prix[a.nom] = maxf(a.degats * a.plombs * (PRIX_MISSILE if a.type == DonneesArme.Type.MISSILE else PRIX_OBUS), 0.02)

## Tout ce qu'emporte un vaisseau dessiné, leurres compris, dans l'état où « etat » l'a laissé.
static func du_plan(plan: Plan, etat := {}) -> Chargeurs:
	var c := Chargeurs.new()
	for m in plan.modules:
		var f := Plan.module(m.id)
		if f.genre in [DonneesModule.Genre.CANON, DonneesModule.Genre.BOMBES]:
			c.ajouter(f.arme)
	var b := plan.bilan()
	for l in [["leurres", b.leurres], ["paillettes", b.paillettes]]:
		c.plein[l[0]] = int(l[1])
		c.reste[l[0]] = int(l[1])
		c._prix[l[0]] = PRIX_LEURRE
	c.lire(etat)
	return c

func lire(d: Dictionary) -> void:
	for n: String in plein:
		if d.has(n):
			reste[n] = clampi(int(d[n]), 0, plein[n])

func ecrire() -> Dictionary:
	return reste.duplicate()

## Combien il en reste. -1 : cette arme ne s'épuise pas.
func compte(nom: String) -> int:
	return int(reste[nom]) if plein.has(nom) else -1

func pret(nom: String) -> bool:
	return not plein.has(nom) or reste[nom] > 0

func prendre(nom: String, n := 1) -> bool:
	if not plein.has(nom):
		return true
	if reste[nom] <= 0:
		return false
	reste[nom] = maxi(reste[nom] - n, 0)
	_attente = ATTENTE
	return true

## Plus rien à tirer : ni munitions, ni arme à énergie.
func a_sec() -> bool:
	if _energie:
		return false
	var armes := plein.keys().filter(func(n: String) -> bool: return not n in ["leurres", "paillettes"])
	return not armes.is_empty() and armes.all(func(n: String) -> bool: return reste[n] <= 0)

func remplir(part := 1.0) -> void:
	for n: String in plein:
		reste[n] = maxi(reste[n], ceili(plein[n] * part))

## Secondes sans tirer avant que la recharge commence.
const ATTENTE := 3.0
var _attente := 0.0
var _avance := {}
## Se recharge peu à peu, près du vaisseau ou d'une base. « vitesse » : part du plein gagnée par seconde.
func recharger(vitesse: float, delta: float) -> void:
	_attente = maxf(_attente - delta, 0.0)
	if _attente > 0.0:
		return
	var part := vitesse * delta
	for n: String in plein:
		if reste[n] < plein[n]:
			_avance[n] = float(_avance.get(n, 0.0)) + plein[n] * part
			var k := int(_avance[n])
			_avance[n] -= k
			reste[n] = mini(reste[n] + k, plein[n])

## Prix du plein.
func prix() -> float:
	var t := 0.0
	for n: String in plein:
		t += (plein[n] - reste[n]) * _prix[n]
	return t
