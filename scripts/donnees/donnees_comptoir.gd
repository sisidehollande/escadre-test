## Fiche d'un habitat en orbite, ou du marchand itinérant (dossier donnees/comptoirs/). Le premier fichier est le port de départ.
class_name DonneesComptoir
extends Resource

@export var nom := "Comptoir"
@export_multiline var description := ""
## Position sur la carte, de -1 à 1.
@export var place := Vector2.ZERO
## Peut-on y redessiner son vaisseau ?
@export var hangar := false
## Multiplicateur de prix par matière : nom du fichier -> nombre. 1 quand la matière n'est pas citée.
@export var prix := {}

@export_group("Habitat")
@export var population := 0
@export_file("*.vox") var modele := "res://modeles/habitat_anneau.vox"
@export var echelle := 1.6
## Tours par seconde autour de cet axe.
@export var axe := Vector3.UP
@export var rotation_par_s := 0.006
## Vrai pour le marchand : il voyage d'un habitat à l'autre.
@export var mobile := false
## Matières que ses contrats de livraison demandent.
@export var besoins: Array[String] = []
## Qui parle, et ce qu'il dit.
@export var contact := ""
@export var paroles: Array[String] = []
