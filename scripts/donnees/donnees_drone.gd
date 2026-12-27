## Fiche d'un drone embarqué (dossier donnees/drones/). Un module « Drones » dit lequel il transporte, et combien.
class_name DonneesDrone
extends Resource

## COMBAT : attaque. MINAGE : rapporte du minerai. SECOURS : répare la coque.
enum Role { COMBAT, MINAGE, SECOURS }

@export var nom := "Drone"
@export_multiline var description := ""
@export var role := Role.COMBAT
@export_file("*.vox") var modele := "res://modeles/drone_combat.vox"
@export var couleur := Color("46c8ee")

@export_group("Vol")
@export var coque := 30.0
@export var vitesse := 190.0
@export var acceleration := 320.0
## Secondes de vol avec la batterie pleine, puis secondes de recharge à bord.
@export var autonomie := 45.0
@export var recharge := 16.0
## Secondes pour en reconstruire un perdu.
@export var reconstruction := 40.0
## Distance maximale à laquelle il travaille autour du vaisseau.
@export var rayon_action := 620.0

@export_group("Travail")
## Combat : nom d'une arme de donnees/armes/, et distance qu'il garde avec sa cible.
@export var arme := ""
@export var distance := 85.0
## Minage : unités de minerai par seconde. Secours : points de coque par seconde.
@export var valeur := 0.8
## Minage : unités portées avant de rentrer vider son panier.
@export var panier := 4
