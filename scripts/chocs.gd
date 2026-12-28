## Calcul des chocs, au sol et dans l'espace. Les chiffres sont dans donnees/collisions.tres.
class_name Chocs

static var _reglages: DonneesCollisions

static func reglages() -> DonneesCollisions:
	if _reglages == null:
		_reglages = load("res://donnees/collisions.tres")
	return _reglages

## Part de la coque retirée par un choc à cette vitesse, de 0 à « plafond ».
static func part(vitesse: float, espace := false) -> float:
	var r := reglages()
	var bas := r.seuil_espace if espace else r.seuil_sol
	var haut := r.mortel_espace if espace else r.mortel_sol
	return minf(pow(clampf((vitesse - bas) / maxf(haut - bas, 1.0), 0.0, 1.0), r.exposant), r.plafond)

## Vaisseau contre le sol : part de la coque retirée, 1 = détruit. « assiette » : 1 = à plat sur le ventre, 0 = sur la tranche.
static func ecrasement(vit: Vector3, normale: Vector3, assiette: float) -> float:
	var r := reglages()
	var droit := maxf(-vit.dot(normale), 0.0)
	var glisse := (vit - normale * vit.dot(normale)).length()
	var force := (droit + glisse * r.ecrasement_glisse) * lerpf(r.ecrasement_de_travers, r.ecrasement_a_plat, smoothstep(0.55, 0.97, assiette))
	return minf(pow(maxf(force - r.ecrasement_seuil, 0.0) / (r.ecrasement_mortel - r.ecrasement_seuil), r.ecrasement_exposant), 1.0)

## Le plus lourd s'en sort mieux. 1 contre plus lourd que soi, ou contre un mur (masse INF).
static func partage(ma_masse: float, autre: float) -> float:
	return 1.0 if is_inf(autre) else minf(2.0 * autre / maxf(ma_masse + autre, 0.01), 1.0)

## Rayon d'un corps allongé, vu dans une direction. « l », « w », « h » : moitié de sa longueur, largeur, hauteur.
static func rayon(dir: Vector3, l: float, w: float, h: float, cap: float) -> float:
	var av := Vector3(-sin(cap), 0, -cos(cap))
	var z := dir.dot(av) / l
	var x := (dir.x * av.z - dir.z * av.x) / w
	var y := dir.y / h
	return 1.0 / maxf(sqrt(x * x + y * y + z * z), 0.0001)

## Gerbe d'étincelles et de tôle froissée.
static func gerbe(fx: Effets, ou: Vector3, force: float, vit: Vector3, couleurs: PackedColorArray) -> void:
	fx.etincelles(ou, Color("ffe795"), int(clampf(force * 26.0, 5, 26)), 60.0 + 90.0 * force, 0.5, 2.0)
	for i in int(clampf(force * 22.0, 3, 20)):
		fx.cube(ou, vit * 0.25 + Effets._hasard() * (30.0 + 70.0 * force) + Vector3.UP * 20.0, couleurs[randi() % couleurs.size()] if couleurs.size() > 0 else Color("8393a8"), randf_range(0.6, 1.2), randf_range(1.4, 3.4), 1.0)
