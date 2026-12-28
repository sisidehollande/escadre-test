## Les calculs communs à tout ce qui bouge. Les chiffres sont dans donnees/physique.tres.
class_name Physique

static var _reglages: DonneesPhysique
## Le monde où l'on est, au sol.
static var monde: DonneesTrajet

static func reglages() -> DonneesPhysique:
	if _reglages == null:
		_reglages = load("res://donnees/physique.tres")
	return _reglages

## Pesanteur au sol de ce monde, en unités par seconde au carré.
static func pesanteur(t: DonneesTrajet) -> float:
	return reglages().g * (t.gravite if t else 1.0)

## Nouvelle vitesse d'un vaisseau qui veut aller à « voulu ». Le moteur principal ne pousse que vers le nez.
## Les propulseurs d'appoint font le reste, bien moins fort : « cote » contre la dérive, « frein » pour ralentir.
static func pousser(v: Vector3, voulu: Vector3, nez: Vector3, moteur: float, cote: float, frein: float, delta: float) -> Vector3:
	var dv := voulu - v
	var long := dv.dot(nez)
	var travers := (dv - nez * long).limit_length(cote * delta)
	return v + nez * clampf(long, -frein * delta, moteur * delta) + travers

## Ce que devient l'accélération d'un vaisseau de cette masse avec sa soute remplie.
static func part_chargee(masse: float, places: float) -> float:
	return masse / maxf(masse + places * reglages().masse_cargaison, 0.1)

## Vitesse d'un obus lancé vers « dir » par un tireur qui bouge : il garde l'élan du tireur, et le calculateur corrige
## le canon pour qu'il passe quand même par le point visé.
static func vitesse_obus(dir: Vector3, vitesse: float, tireur: Vector3) -> float:
	var a := dir.dot(tireur)
	var reste := vitesse * vitesse - (tireur.length_squared() - a * a)
	return maxf(a + sqrt(maxf(reste, 0.0)), vitesse * 0.4)

## Seul ce qui pèse garde l'élan du tireur. La lumière et le plasma n'ont pas de masse à emporter.
static func a_une_masse(arme: DonneesArme) -> bool:
	return arme.chargeur > 0 and arme.type == DonneesArme.Type.PROJECTILE

## Vitesse utile d'un tir, pour savoir où viser une cible qui bouge.
static func vitesse_utile(arme: DonneesArme, dir: Vector3, tireur: Vector3) -> float:
	return vitesse_obus(dir, arme.vitesse_projectile, tireur) if a_une_masse(arme) else arme.vitesse_projectile

## Là où il faut tirer pour toucher une cible qui bouge : l'endroit où elle sera quand le tir arrivera.
static func avance(arme: DonneesArme, ici: Vector3, cible: Vector3, vit_cible: Vector3, tireur: Vector3) -> Vector3:
	var p := cible
	for i in 4: # plus la cible fuit, plus le tir vole longtemps : on affine
		p = cible + vit_cible * minf(ici.distance_to(p) / maxf(vitesse_utile(arme, (p - ici).normalized(), tireur), 1.0), 3.0)
	return p

## Attraction des planètes en « p », dans l'espace.
static func attraction(p: Vector3, planetes: Array) -> Vector3:
	var r := reglages()
	var a := Vector3.ZERO
	for m in planetes:
		var d: Vector3 = m.pos - p
		var l := d.length()
		if l < m.rayon * r.portee_orbite and l > 1.0:
			a += d / l * r.g * r.g_orbite * pow(m.rayon / maxf(l, m.rayon), 2.0)
	return a

## La vue se voile quand l'équipage encaisse trop de g. Renvoie le nouveau voile, de 0 à 1.
static func voiler(voile: float, g: float, delta: float) -> float:
	var r := reglages()
	if g > r.g_tenus:
		return minf(voile + (g - r.g_tenus) * r.voile_monte * delta, 1.0)
	return maxf(voile - r.voile_descend * delta, 0.0)
