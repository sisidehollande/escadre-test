## Réglages communs à tous les missiles et leurres (donnees/missiles.tres). Chaque missile a en plus sa fiche dans donnees/armes/.
class_name DonneesMissiles
extends Resource

@export_group("Leurres")
## Salves de base de chaque vaisseau : leurres thermiques, puis paillettes. Les lance-leurres en ajoutent.
@export var salves_de_base := Vector2i(4, 4)
## Secondes pour refaire une salve de chaque sorte.
@export var recharge := 14.0
## Temps minimal entre deux salves.
@export var entre_salves := 0.5
@export var fusees_par_salve := 6
@export var duree_fusee := 3.2
@export var duree_paillettes := 4.2
## Un missile plus loin que cela d'un leurre ne le voit pas encore.
@export var portee_leurre := 420.0

## Chance qu'une salve trompe un missile, de 0 à 1, dans l'ordre des guidages : aucun, chaleur, infrarouge, radar, lourd, filoguidé.
@export var chance_fusee: Array[float] = [0.0, 0.7, 0.12, 0.0, 0.0, 0.0]
@export var chance_paillettes: Array[float] = [0.0, 0.0, 0.0, 0.62, 0.42, 0.0]

@export_group("Missiles")
## Points de vie d'un missile, face aux lasers de défense.
@export var solidite := 12.0
## Chance qu'un laser de défense touche un missile, à chaque tir.
@export var precision_laser := 0.6
## Au-delà de cet angle, en degrés, l'autodirecteur ne voit plus sa cible : un virage serré suffit à le semer.
@export var angle_perdu := 78.0
## Secondes sans voir la cible avant de la perdre.
@export var temps_perdu := 0.7
## Une fois la cible accrochée, le cône s'élargit d'autant : on peut bouger un peu le viseur.
@export var souplesse := 1.9

@export_group("Ennemis")
## Distance à laquelle un pilote ennemi lâche ses leurres, et chance qu'il y pense à temps.
@export var reflexe := 480.0
@export var adresse := 0.6
