## Mode de jeu à plusieurs (dossier donnees/modes/). Pour en créer un, duplique une fiche : il apparaît tout seul dans le menu.
class_name DonneesMode
extends Resource

## Libre : l'aventure à plusieurs. Équipes : deux camps, en manches. Vagues : tous ensemble contre les bandits.
enum Genre { LIBRE, EQUIPES, VAGUES }

@export var nom := "Mode"
@export var description := ""
@export var genre := Genre.LIBRE
## Tous les vaisseaux et toutes les pièces tout de suite.
@export var tout_debloque := true
@export var joueurs_max := 8

@export_group("Équipes")
@export var par_equipe := 2
## Manches à gagner.
@export var manches := 2
## Durée d'une manche, en secondes. À la fin, l'équipe la moins abîmée gagne.
@export var duree := 240.0

@export_group("Vagues")
@export var vagues := 10
## Ennemis, du plus faible au plus fort. Chaque vague en ouvre de nouveaux.
@export var ennemis: Array[DonneesVaisseau] = []
## Chef de la dernière vague.
@export var boss: DonneesVaisseau
## Force ennemie par joueur, en part de celle de son vaisseau : à la première vague, puis en plus à chaque vague.
@export var force_depart := 0.4
@export var force_en_plus := 0.16
## Vaisseaux ennemis par joueur, au plus.
@export var ennemis_max := 6

@export_group("Arène")
@export_file("*.tres") var secteur := "res://donnees/secteurs/arene_01.tres"
## Distance entre les deux camps au départ.
@export var ecart := 2600.0
## Pause entre deux manches ou deux vagues.
@export var entracte := 7.0
