## Les yeux d'un missile : ce qu'il peut accrocher, et à quelle vitesse. Sert au joueur, aux ennemis, dans l'espace et au sol.
class_name Autodirecteur
extends RefCounted

const G := DonneesArme.Guidage
## Nom affiché dans l'alerte, et ce qu'il faut faire, dans l'ordre des guidages.
const NOMS := ["Missile", "Missile à chaleur", "Missile infrarouge", "Missile radar", "Missile lourd", "Missile filoguidé"]
## Pour chaque guidage : la touche qui sauve (vide = aucune), et quoi faire.
const PARADES := [["", "Vire !"], ["leurres", "leurres"], ["", "Cache-toi derrière un obstacle"], ["paillettes", "paillettes"], ["paillettes", "paillettes"], ["", "Vire !"]]
const COULEURS := [Color("ffa088"), Color("f5ad38"), Color("f2564b"), Color("46c8ee"), Color("9d78f2"), Color("68c258")]

static func vitesse_de(n: Node3D) -> Vector3:
	if n is Vaisseau:
		return n.vel + Vector3.UP * n._vit_y
	if n is Machine or n is Hostile:
		return n.vitesse_reelle()
	return n.vel if "vel" in n else Vector3.ZERO

## Chaleur des moteurs, de 0 (éteints) à 1,5 (turbo).
static func chaleur(n: Node3D) -> float:
	if n is Vaisseau:
		return clampf(0.2 + 0.7 * n._poussee, 0.2, 1.0) + (0.5 if n.boost > 0.0 else 0.0)
	if n is Porteur:
		return clampf(0.25 + 0.7 * n.gaz, 0.25, 1.0) + (0.5 if n.turbo_actif else 0.0)
	return 0.8

## Vitesse à laquelle ce missile accroche cette cible : 1 = normale, 0 = impossible.
static func accroche(arme: DonneesArme, de: Vector3, cible: Node3D) -> float:
	var k := 1.0
	if arme.guidage == G.CHALEUR: # derrière lui, on voit ses tuyères
		k = clampf(chaleur(cible), 0.35, 1.3)
		var v := vitesse_de(cible)
		if v.length() > 20.0:
			k *= lerpf(0.7, 1.35, v.normalized().dot((cible.position - de).normalized()) * 0.5 + 0.5)
	if cible is Vaisseau:
		if cible.invisible_pour(de):
			return 0.0
		if cible.dans_nebuleuse:
			k *= 0.5
		if arme.guidage in [G.RADAR, G.LOURD] and cible.partie.radars_brouilles():
			return 0.0
	return k
