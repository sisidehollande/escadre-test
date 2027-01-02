## Munition montée sur n'importe quelle arme du joueur (dossier donnees/munitions/).
class_name DonneesMunition
extends Resource

@export var nom := "Munition"
@export_multiline var description := ""
## Prix à payer une seule fois : elle sert ensuite sur toutes les armes. 0 = offerte.
@export var prix := 0
@export var couleur := Color("b4f7f5")
## Faux : l'arme garde la couleur de sa fiche.
@export var colore := true

@export_group("Multiplicateurs")
@export var degats := 1.0
@export var cadence := 1.0
@export var portee := 1.0
@export var contre_bouclier := 1.0
@export var contre_coque := 1.0
@export var penetration := 1.0

@export_group("Effets ajoutés")
@export var zone := 0.0
@export var perce := 0
@export var brulure := 0.0
@export var ionisation := 0.0
