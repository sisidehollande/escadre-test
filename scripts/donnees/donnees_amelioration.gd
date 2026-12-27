## Fiche d'une amélioration de flotte (dossier donnees/ameliorations/).
class_name DonneesAmelioration
extends Resource

enum Effet { DEGATS, COQUE, BOUCLIER, VITESSE, PORTEE, REPARATION }

@export var nom := "Amélioration"
@export var description := ""
@export var effet := Effet.DEGATS
## 0.15 = +15 % par niveau. Pour REPARATION : part de la coque rendue tout de suite.
@export var valeur := 0.15
@export var cout := 60
## Le prix est multiplié par ce nombre à chaque achat.
@export var hausse_prix := 1.5
