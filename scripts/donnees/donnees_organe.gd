## Fiche d'un organe de l'armature (dossier donnees/organes/). Un organe a une place à bord, il s'abîme et il casse.
## Le nom du fichier est son identifiant : le jeu s'en sert pour savoir ce que sa panne provoque.
class_name DonneesOrgane
extends Resource

@export var nom := "Organe"
## Nom court, pour le schéma en vol.
@export var court := "Organe"
## Ce qui arrive quand il casse.
@export_multiline var panne := ""
@export var couleur := Color("8393a8")

@export_group("Place à bord")
## Pièces de l'atelier qui contiennent cet organe (noms du type « Genre » de donnees_module.gd).
@export var genres: Array[String] = []
## Vrai : le vaisseau en a toujours un, même sans pièce dédiée. Il est alors placé dans la coque.
@export var essentiel := false
## Place dans la coque sans pièce dédiée, de -1 à 1 : droite, haut, arrière.
@export var place := Vector3.ZERO
## Demi-taille, en part de celle du vaisseau.
@export var taille := Vector3(0.14, 0.3, 0.09)

@export_group("Résistance")
## Points de vie, en part de la coque du vaisseau.
@export var solidite := 0.2
## Part des dégâts qu'il garde pour lui : ce qui est derrière prend le reste.
@export var arret := 0.45
## Chance de prendre feu quand il est touché à mort ou presque.
@export var feu := 0.0
## Part de coque emportée s'il explose en cassant. 0 = il n'explose pas.
@export var explosion := 0.0

@export_group("Réparation")
## Ordre de réparation : les plus petits d'abord.
@export var urgence := 5
@export var duree := 5.0
## Prix au port quand il est détruit.
@export var prix := 25
