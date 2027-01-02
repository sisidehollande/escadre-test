## Obus et blindages. Dans le vide, un obus file droit et garde toute sa force. Dans l'air, il ralentit, tombe, et perce moins.
## Tout se joue à l'impact : épaisseur de la tôle, angle, et vitesse de l'un par rapport à l'autre.
## Les chiffres sont dans donnees/balistique.tres, et « penetration », « obus », « trainee » dans la fiche de chaque arme.
class_name Balistique

enum Impact { RIEN, RICOCHET, ARRETE, LIMITE, PERCE }
const TEXTES := ["", "Ricochet", "Non pénétré", "", ""]
const FICHIER := "user://visee.cfg"

static var _reglages: DonneesBalistique
static var _lu := false
static var _assistee := false

static func reglages() -> DonneesBalistique:
	if _reglages == null:
		_reglages = load("res://donnees/balistique.tres")
	return _reglages

## Visée assistée : le calculateur tire devant la cible tout seul. Sinon l'obus part là où l'on vise, et un repère montre où viser.
static func assistee() -> bool:
	if not _lu:
		_lu = true
		var f := ConfigFile.new()
		if f.load(FICHIER) == OK:
			_assistee = bool(f.get_value("visee", "assistee", false))
	return _assistee

static func assister(oui: bool) -> void:
	_lu = true
	_assistee = oui
	var f := ConfigFile.new()
	f.set_value("visee", "assistee", oui)
	f.save(FICHIER)

# ------------------------------------------------------------------ vol
## Ce que l'air de ce monde retient de l'obus à chaque unité parcourue. 0 dans l'espace.
static func frein(arme: DonneesArme, monde: DonneesTrajet) -> float:
	if monde == null or arme.trainee <= 0.0:
		return 0.0
	return -log(1.0 - minf(arme.trainee, 0.95)) / 1000.0 * monde.densite_air

## Temps pour parcourir « d », parti à « v ».
static func duree(d: float, v: float, k: float) -> float:
	v = maxf(v, 1.0)
	return d / v if k * d < 0.0001 else (exp(minf(k * d, 6.0)) - 1.0) / (k * v)

## De combien il est tombé au bout de « t » secondes.
static func chute(arme: DonneesArme, monde: DonneesTrajet, t: float, v: float, k: float) -> float:
	if monde == null or arme.chute <= 0.0:
		return 0.0
	var g := Physique.pesanteur(monde) * arme.chute
	var a := k * v
	if a * t < 0.001:
		return 0.5 * g * t * t
	return g / (2.0 * a) * (t + a * t * t * 0.5 - log(1.0 + a * t) / a)

## Là où pointer le canon pour toucher une cible qui bouge. « avec_chute » : faux pour savoir seulement où elle sera.
static func solution(arme: DonneesArme, ici: Vector3, cible: Vector3, vit_cible: Vector3, tireur: Vector3, monde: DonneesTrajet = null, avec_chute := true) -> Vector3:
	var k := frein(arme, monde)
	var p := cible
	var leve := Vector3.ZERO
	for i in 5: # plus la cible fuit, plus l'obus vole longtemps, et plus il tombe : on affine
		var d := p + leve - ici
		var v := Physique.vitesse_utile(arme, d.normalized(), tireur)
		var t := minf(duree(d.length(), v, k), 4.0)
		p = cible + vit_cible * t
		leve = Vector3.UP * chute(arme, monde, t, v, k)
	return p + leve if avec_chute else p

## Part de sa vitesse de sortie que l'obus a encore à cette distance, vue par une cible qui bouge.
static func force(arme: DonneesArme, ici: Vector3, cible: Vector3, vit_cible: Vector3, tireur: Vector3, monde: DonneesTrajet = null) -> float:
	var d := cible - ici
	var dir := d.normalized()
	var v := Physique.vitesse_utile(arme, dir, tireur) * exp(-frein(arme, monde) * d.length())
	return (dir * v - vit_cible).length() / maxf(arme.vitesse_projectile, 1.0)

# ------------------------------------------------------------------ blindage
static func blindage_vaisseau(v: Vaisseau) -> float:
	var r := reglages()
	return r.epaisseur * sqrt(maxf(v.coque_max, 1.0)) * (r.piece if v.armature and v.armature.blinde() else 1.0)

## Ce blindage, face par face, pour les fiches techniques : avant, flancs, arrière.
static func faces(blindage: float) -> String:
	var r := reglages()
	return "%d / %d / %d mm" % [roundi(blindage * r.avant), roundi(blindage), roundi(blindage * r.arriere)]

## Rapport entre ce que l'obus perce et la tôle qu'il rencontre, et l'angle de l'impact : [rapport, angle, rapport de face].
## « p » et « dir » dans le repère de la cible (nez vers -Z), « demi » sa demi-taille.
static func rapport(arme: DonneesArme, blindage: float, p: Vector3, dir: Vector3, demi: Vector3, part_vitesse: float) -> Array:
	var r := reglages()
	dir = dir.normalized()
	p = p.clamp(-demi * 0.95, demi * 0.95)
	var a := p + dir * Armature._boite(p, dir, Vector3.ZERO, demi).x # on recule jusqu'à la tôle
	var n := (a / demi).abs()
	var normale := Vector3(signf(a.x), 0, 0)
	var tole := blindage
	if n.y > n.x and n.y > n.z:
		normale = Vector3(0, signf(a.y), 0)
		tole *= r.dessus
	elif n.z > n.x:
		normale = Vector3(0, 0, signf(a.z))
		tole *= r.avant if a.z < 0.0 else r.arriere
	var c := clampf(-dir.dot(normale), 0.05, 1.0)
	var perce := arme.penetration * (pow(clampf(part_vitesse, 0.2, 3.0), r.vitesse) if arme.obus != DonneesArme.Obus.EXPLOSIF else 1.0)
	var face := perce / maxf(tole, 1.0)
	return [face * c, rad_to_deg(acos(c)), face]

## L'impact : [Impact, part des dégâts qui passe]. « zone » : il a éclaté à côté, c'est le souffle qui compte.
static func frapper(arme: DonneesArme, blindage: float, p: Vector3, dir: Vector3, demi: Vector3, zone := 0.0) -> Array:
	if arme == null or arme.obus == DonneesArme.Obus.AUCUN or blindage <= 0.0:
		return [Impact.RIEN, 1.0]
	var r := reglages()
	if arme.obus == DonneesArme.Obus.EXPLOSIF or zone > 0.0 or dir.length() < 0.01:
		return [Impact.RIEN, lerpf(r.souffle, 1.0, clampf(arme.penetration / maxf(blindage, 1.0), 0.0, 1.0))]
	var q := rapport(arme, blindage, p, dir, demi, dir.length())
	if q[1] > (r.ricochet_fleche if arme.obus == DonneesArme.Obus.FLECHE else r.ricochet) and q[2] < r.surcalibre:
		return [Impact.RICOCHET, r.glisse]
	var x: float = q[0] * randf_range(0.93, 1.07)
	if x < r.juste:
		return [Impact.ARRETE, r.arrete]
	if x < r.large:
		return [Impact.LIMITE, remap(x, r.juste, r.large, r.limite, r.perce)]
	return [Impact.PERCE, r.perce]

## Couleur du viseur : vert, l'obus percera ; jaune, peut-être ; rouge, non.
static func teinte(q: Array, arme: DonneesArme) -> Color:
	var r := reglages()
	if q[1] > (r.ricochet_fleche if arme.obus == DonneesArme.Obus.FLECHE else r.ricochet) and q[2] < r.surcalibre or q[0] < r.juste:
		return Jeu.ENNEMI
	return Jeu.VERT if q[0] >= r.large else Jeu.ACCENT

static func perforant(arme: DonneesArme) -> bool:
	return arme != null and arme.obus in [DonneesArme.Obus.PERFORANT, DonneesArme.Obus.FLECHE]

## Ce qu'il adviendrait d'un tir au centre de ce vaisseau. Blanc : rien à en dire.
static func pronostic(arme: DonneesArme, ici: Vector3, v: Vaisseau, tireur: Vector3) -> Color:
	if not perforant(arme) or v.bouclier > 0.0:
		return Color.WHITE
	var dir := v._corps.global_basis.orthonormalized().inverse() * (v.position - ici)
	return teinte(rapport(arme, blindage_vaisseau(v), Vector3.ZERO, dir, v.armature.demi, force(arme, ici, v.position, v.vitesse(), tireur)), arme)

# ------------------------------------------------------------------ au sol
static func blindage_sol(c: Node3D) -> float:
	if c is Mecha and c.bouclier > 0.0 or c is Porteur:
		return 0.0
	return c.fiche.blindage if c is Machine or c is Hostile else 0.0

static func _repere(c: Node3D) -> Basis:
	if c is Hostile and c.fixe(): # sa tôle la plus épaisse est du côté du canon
		return c._canon.global_basis.orthonormalized()
	return Basis(Vector3.UP, c.cap if c is Machine else c.global_rotation.y)

static func _demi(c: Node3D) -> Vector3:
	return Vector3(c.demi_large, 12.0, c.demi_long) if c is Machine else Vector3.ONE * maxf(c.rayon, 4.0)

static func frapper_sol(arme: DonneesArme, c: Node3D, ou: Vector3, dir: Vector3) -> Array:
	var b := blindage_sol(c)
	if b <= 0.0:
		return [Impact.RIEN, 1.0]
	var base := _repere(c).inverse()
	return frapper(arme, b, base * (ou - TirsSol.centre_de(c)), base * dir, _demi(c))

static func pronostic_sol(arme: DonneesArme, ici: Vector3, c: Node3D, tireur: Vector3, monde: DonneesTrajet) -> Color:
	var b := blindage_sol(c)
	if b <= 0.0 or not perforant(arme):
		return Color.WHITE
	var but := TirsSol.centre_de(c)
	return teinte(rapport(arme, b, Vector3.ZERO, _repere(c).inverse() * (but - ici), _demi(c), force(arme, ici, but, c.vitesse_reelle(), tireur, monde)), arme)
