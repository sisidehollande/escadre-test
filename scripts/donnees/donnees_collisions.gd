## Réglages des chocs (fichier donnees/collisions.tres). Les vitesses sont en unités par seconde.
class_name DonneesCollisions
extends Resource

## En dessous de cette vitesse, on rebondit sans mal.
@export var seuil_sol := 100.0
@export var seuil_espace := 60.0
## À cette vitesse, un choc de face contre un mur retire toute la coque (voir « plafond »).
@export var mortel_sol := 520.0
@export var mortel_espace := 560.0
## 1 = les dégâts montent tout droit avec la vitesse. Plus grand = doux au début, brutal à la fin.
@export var exposant := 1.6
## Part de coque qu'un seul choc peut retirer au plus.
@export var plafond := 0.9
## Secondes de répit après un choc.
@export var repos := 0.5
## Vitesse rendue par un rebond.
@export var rebond := 0.3
## Frotter une pente trop raide fait moins mal que taper un mur.
@export var raclage := 0.25

@export_group("Vaisseau contre le sol")
## Choc sans mal : se poser doucement. En unités par seconde vers le sol (1 = 1,6 km/h).
@export var ecrasement_seuil := 14.0
## Choc qui détruit un vaisseau intact.
@export var ecrasement_mortel := 150.0
## 1 = les dégâts montent tout droit. Plus grand = doux au début, brutal à la fin.
@export var ecrasement_exposant := 1.5
## Part de la vitesse le long du sol qui compte aussi : glisser sur le ventre à toute allure arrache des morceaux.
@export var ecrasement_glisse := 0.12
## Toucher à plat, ou du nez et de l'aile : le choc est multiplié par ces nombres.
@export var ecrasement_a_plat := 0.85
@export var ecrasement_de_travers := 1.35

@export_group("Ce qu'on percute")
## Dégâts multipliés contre un ennemi au sol percuté.
@export var percuter := 3.0
## Part des dégâts que ta machine subit en percutant un ennemi mobile.
@export var contre_ennemi := 0.5
## Part des dégâts subie par un bâtiment percuté.
@export var batiment := 0.35
## Un vaisseau écrase les astéroïdes tant de fois plus légers que lui.
@export var broyer := 6.0
## Dans l'espace : aide qui écarte ton vaisseau des rochers. 0 = aucune, 1 = comme les autres vaisseaux.
@export var aide_pilotage := 0.35
