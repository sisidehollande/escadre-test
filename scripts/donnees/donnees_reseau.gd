## Réglages du jeu à plusieurs (donnees/reseau.tres).
class_name DonneesReseau
extends Resource

@export_group("Connexion")
## Port UDP de l'hôte. C'est lui qu'il faut ouvrir sur sa box si l'ouverture automatique échoue.
@export var port := 24567
@export var joueurs_max := 8
## Mises à jour envoyées par seconde.
@export var cadence := 20.0
## On montre les autres avec ce retard, en secondes : le temps de recevoir la suite de leur trajet. Plus = plus fluide, moins = plus frais.
@export var retard := 0.12
## Sans nouvelle d'un vaisseau, on prolonge sa course pendant ce temps.
@export var prolonger := 0.35

@export_group("Combat entre joueurs")
@export var pvp := true
## Autour de chaque habitat, personne ne peut blesser un autre joueur.
@export var rayon_protege := 900.0
## Après un coup donné ou reçu, les tourelles automatiques visent ce joueur pendant ce temps.
@export var duree_hostilite := 20.0
## Équipes proposées. La première : chacun pour soi.
@export var equipes: Array[String] = ["Chacun pour soi", "Équipe bleue", "Équipe orange", "Équipe verte"]
## Dégâts entre joueurs, multipliés par ce nombre.
@export var degats_joueurs := 1.0

@export_group("Butin")
## Part de la cargaison qui dérive quand un vaisseau est détruit. Le reste brûle.
@export var part_pillage := 0.8
@export var blocs_pillage := 14

@export_group("Météo commune")
## Une éruption ou un orage par période, le même pour tous, en secondes.
@export var periode_meteo := 230.0
