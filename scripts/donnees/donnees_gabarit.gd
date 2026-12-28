## Gabarit de vaisseau : taille de la grille de dessin, et ce que cette catégorie change (dossier donnees/gabarits/).
class_name DonneesGabarit
extends Resource

@export var nom := "Gabarit"
@export_multiline var description := ""
## Taille du dessin, en pixels. L'éditeur affiche au plus 200 x 280 points.
@export var largeur := 40
@export var longueur := 56
## Taille d'un pixel dans le jeu. 1,5 = tout est moitié plus grand.
@export var echelle := 1.0
## Pixels autorisés au départ. Le chantier naval augmente ce nombre.
@export var pixels := 480
## Prix, plan de départ et modules de ce plan compris.
@export var prix := 0
@export_file("*.json") var plan := "res://donnees/plans/1_luciole.json"

@export_group("Caractéristiques")
@export var coque := 1.0
@export var vitesse := 1.0
@export var virage := 1.0
@export var degats := 1.0
@export var soute := 1.0
@export var bouclier := 1.0
## Portée des scanners installés.
@export var capteurs := 1.0
## Radar : portée, largeur balayée en degrés (360 = tout autour), secondes par balayage, et finesse de l'écoute.
@export var radar := 1.0
@export_range(60, 360) var radar_secteur := 360.0
@export var radar_tour := 3.0
@export var radar_ecoute := 1.0
## Réserves d'oxygène et de carburant.
@export var autonomie := 1.0
## Efficacité des modules de camouflage.
@export var furtif := 1.0

@export_group("Taille")
## Faux : trop grand, il lui faut un astroport pour descendre sur une planète.
@export var se_pose := true
## Vrai : bien trop grand pour une atmosphère, même avec un astroport. On descend avec un vaisseau du pont.
@export var orbite_seulement := false
## Place prise sur un pont d'envol. 0 = ne peut pas être transporté.
@export var encombrement := 1
## Vaisseaux livrés avec celui-ci, sur ses ponts : noms de fichiers de donnees/plans/. Il ne les prête à personne.
@export var escadre: Array[String] = []
