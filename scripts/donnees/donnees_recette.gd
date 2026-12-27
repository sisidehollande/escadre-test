## Une recette d'atelier (dossier donnees/recettes/). Duplique une fiche pour en créer une : elle apparaît dans les raffineries.
class_name DonneesRecette
extends Resource

@export var nom := "Recette"
## Matière -> quantité consommée.
@export var entree := {}
@export var sortie := "a_alliage"
@export var quantite := 1
## Secondes pour un cycle.
@export var duree := 12.0
