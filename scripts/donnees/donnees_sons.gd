## Mixage du jeu (fichier donnees/sons.tres). Le joueur a en plus ses propres curseurs, bouton « Son » de la pause.
class_name DonneesSons
extends Resource

## Volume de chaque famille, de 0 à 1.
@export_range(0.0, 1.0) var bruitages := 0.55
@export_range(0.0, 1.0) var interface := 0.45
@export_range(0.0, 1.0) var musique := 0.45
## Niveau propre à un son : nom du fichier -> multiplicateur. 1 = tel quel. Un son absent vaut 1.
@export var niveaux: Dictionary[String, float] = {}
## Sons rangés dans la famille « interface ».
@export var sons_interface: Array[String] = []
## Un même son répété s'atténue : 0 = jamais, 1 = beaucoup.
@export_range(0.0, 1.0) var fatigue := 0.7
## Au-dessus de ce niveau (en décibels), tous les bruitages ensemble sont retenus.
@export var plafond := -14.0
