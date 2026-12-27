## Fiche d'une matière que l'on récolte et que l'on vend (dossier donnees/ressources/).
class_name DonneesRessource
extends Resource

@export var nom := "Matière"
@export var couleur := Color("aebdc9")
## Prix de base. Chaque comptoir le modifie, et il change un peu à chaque escale.
@export var prix := 5
## Chance d'en trouver dans un astéroïde (0 = jamais). Plus le nombre est grand, plus c'est courant.
@export var frequence := 0.0
## Oxygène et carburant obtenus en recyclant une unité (touche R).
@export var recyclage := 0.0
## Produits de base : ils ne remplissent qu'une réserve, mais bien mieux.
@export var donne_air := 0.0
@export var donne_carburant := 0.0
