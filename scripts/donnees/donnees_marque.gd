## Fabricant de pièces (dossier donnees/marques/).
## Une marque décline toutes les pièces des genres qu'elle vend : une fiche de plus = une gamme de plus dans l'atelier.
class_name DonneesMarque
extends Resource

@export var nom := "Marque"
## Une ou deux lettres, pour le logo.
@export var logo := "M"
@export var devise := ""
@export_multiline var description := ""
## Genres de pièces vendus (voir donnees_module.gd). Vide = tous.
@export var genres: Array[int] = []

@export_group("Livrée")
## Numéros de couleur de donnees/palette.png.
@export var claire := 16
@export var sombre := 14
@export var accent := 26

@export_group("Multiplicateurs")
@export var prix := 1.0
@export var masse := 1.0
## Poussée, contenance, bouclier, manœuvre... selon la pièce.
@export var valeur := 1.0
@export var solidite := 1.0
@export var chaleur := 1.0
@export var conso := 1.0
@export var degats := 1.0
@export var cadence := 1.0

func vend(genre: int) -> bool:
	return genres.is_empty() or genre in genres
