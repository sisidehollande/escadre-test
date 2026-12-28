## Une des deux factions (dossier donnees/factions/). Les habitats et les planètes portent les noms du calendrier :
## les mois froids d'un côté, les mois chauds de l'autre.
class_name DonneesFaction
extends Resource

## « Le Givre », « du Givre ».
@export var nom := "La faction"
@export var de := "de la faction"
@export var devise := ""
@export_multiline var description := ""
@export var couleur := Color.WHITE
## Emblème, une ligne par rangée de pixels. « # » : allumé.
@export var embleme: Array[String] = []
## Fichiers de donnees/comptoirs/ et de donnees/planetes/, sans .tres.
@export var habitats: Array[String] = []
@export var planetes: Array[String] = []

@export_group("Patrouilles")
## Fiches de donnees/plans/, de la plus légère à la plus lourde.
@export var vaisseaux: Array[String] = []
## Arme montée sur chacun de ses vaisseaux, à la place d'une autre.
@export var arme: DonneesArme
## Numéros de donnees/palette.png pour les parties colorées de ses vaisseaux : sombre, moyen, clair.
@export var livree: Array[int] = [18, 19, 20]
