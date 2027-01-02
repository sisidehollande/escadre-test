## Réglages des obus et des blindages (fichier donnees/balistique.tres).
class_name DonneesBalistique
extends Resource

@export_group("Blindage")
## Épaisseur des flancs d'un vaisseau, en millimètres : ce nombre fois la racine carrée de sa coque.
@export var epaisseur := 1.7
## Ce que vaut chaque face, comparée aux flancs.
@export var avant := 1.3
@export var arriere := 0.6
@export var dessus := 0.75
## Ce qu'ajoute une pièce de blindage encore entière.
@export var piece := 1.3

@export_group("Impact")
## Au-delà de cet angle, l'obus glisse sur la tôle. La flèche, longue et fine, mord encore un peu plus loin.
@export var ricochet := 70.0
@export var ricochet_fleche := 79.0
## Un obus qui percerait cette épaisseur tant de fois ne ricoche plus : il l'enfonce.
@export var surcalibre := 3.0
## La perforation suit la vitesse d'impact à cette puissance.
@export var vitesse := 1.4
## Rapport perforation / épaisseur : sous le premier, rien ne passe. Au-dessus du second, tout passe.
@export var juste := 0.85
@export var large := 1.15
## Part des dégâts de coque quand il perce largement, quand il passe de justesse, quand il est arrêté, quand il ricoche.
@export var perce := 1.15
@export var limite := 0.4
@export var arrete := 0.18
@export var glisse := 0.04
## Arrêté, il abîme quand même ce qui dépasse de la coque : tourelles, moteurs, radars.
@export var dehors := 0.5
## Souffle d'un obus explosif sur un blindage qu'il ne perce pas.
@export var souffle := 0.45

@export_group("Visée")
## Le tir est parfait si le viseur est à moins de cet angle du repère d'avance, en degrés.
@export var aide_repere := 0.45

## Temps que met un canonnier de l'ordinateur à suivre un changement de course, en secondes.
@export var retard := 0.55

@export_group("Échauffement")
## Refroidissement par seconde, une fois la gâchette lâchée depuis un court instant.
@export var froid := 0.34
@export var delai := 0.35
## Surchauffé, le canon repart quand sa chaleur est redescendue là.
@export var reprise := 0.35
