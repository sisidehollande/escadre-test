## Fiche d'une planète où l'on peut descendre et bâtir (dossier donnees/planetes/).
## Pour en créer une : duplique un fichier et change ses valeurs, elle apparaît toute seule en orbite.
## Elle reprend tous les réglages de relief, de climat et de couleurs d'un trajet.
class_name DonneesSurface
extends DonneesTrajet

@export_multiline var description := ""

@export_group("Vue de l'espace")
## Place sur la carte spatiale, de -1 (gauche, haut) à 1 (droite, bas).
@export var place := Vector2(0, 0)
@export var profondeur := 1700.0
@export var rayon := 500.0
## Aventure : centre de la planète dans la carte (de -1 à 1), altitude de ce centre, et rayon. Un grand vaisseau fait 300 de long.
@export var place_monde := Vector2(0, 0)
@export var altitude_monde := 0.0
@export var rayon_monde := 1500.0
@export var globe_sombre := Color("16264f")
@export var globe_moyen := Color("3f86b8")
@export var globe_clair := Color("c4f4ff")
@export var globe_halo := Color("46c8ee")
## 0 = planète rocheuse, 5 = bandes de nuages.
@export var bandes := 0.0

@export_group("Limite de la zone")
## Largeur du terrain au-delà de la limite, en unités. On peut y aller, mais pas plus longtemps que « delai_limite » (donnees/pilotage.tres).
@export var bordure := 900.0

@export_group("Vie et ruines")
## 0 = respirable. De 1 à 3 : l'air ronge les filtres, l'énergie et l'oxygène des machines baissent plus vite.
@export var toxicite := 2
@export var air := "Air toxique"
## Faune : fiche de donnees/hostiles/ -> nombre de meutes sur la carte. Une seule chasse à la fois.
@export var faune := {}
## Camps de bandits. Les plus éloignés sont les mieux gardés.
@export var camps := 2
## Bases des colons, abandonnées ou non : noms de fichiers de donnees/postes/. Vide = aucune.
@export var postes: Array[String] = []

@export_group("Colonie")
## Aventure : matière tirée du minerai (nom du fichier dans donnees/ressources/).
@export var ressource := "1_fer"
## Ferraille offerte par la Compagnie à la première descente.
@export var dotation := 160
@export var gisements := 11
## Cristaux rares, en hauteur ou sur un sol trop raide : seuls les méchas les atteignent.
@export var filons := 7
@export var stock_filon := Vector2i(180, 320)
## Combien sont visibles dès l'arrivée. Les autres se trouvent au sonar.
@export var gisements_visibles := 2
## Minerai contenu dans un gisement, en ferraille (minimum, maximum).
@export var stock_gisement := Vector2i(220, 420)
## Machines au sol en même temps.
@export var machines_max := 5
## Distance autour du vaisseau où l'on peut larguer.
@export var rayon_largage := 330.0
## Au-dessus de cette altitude, le largage est impossible.
@export var altitude_largage := 190.0
@export var objectif_foreuses := 3
@export var prime_objectif := 250
