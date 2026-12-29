## Fiche d'un module à poser sur le vaisseau (dossier donnees/modules/).
## Pour en créer un : duplique une fiche, change son dessin et ses chiffres. Il apparaît tout seul en boutique.
class_name DonneesModule
extends Resource

enum Genre { MOTEUR, CANON, FOREUSE, GRAPPIN, SOUTE, BOUCLIER, RESERVOIR, OXYGENE, BAIE, SCANNER, PONT, POSTE, COQUE, AILE, CHAMBRE, TUYERE, POMPE, RADIATEUR, BLINDAGE, FURTIF, DRONES, LEURRES, PAILLETTES, FREIN, RADAR, ECOUTE, REPULSEUR, BOMBES }

@export var nom := "Module"
@export_multiline var description := ""
@export var genre := Genre.MOTEUR
## Selon le genre : poussée, puissance de forage, places de soute, bouclier, carburant, oxygène, places au sol (mécha 2, speeder 1), portée, places de pont.
## Poste : oxygène. Aile : manœuvre en %. Chambre : poussée. Tuyère : multiplicateur de poussée. Pompe : part de poussée en plus. Radiateur : chaleur évacuée. Frein : poussée des rétrofusées. Radar : portée en plus. Écoute : portée de l'écoute, en % de plus. Répulseur : portée de l'onde de choc.
@export var valeur := 100.0
@export var masse := 5.0
@export var prix := 100
## Masse minimale du vaisseau qui peut la porter. 0 : tous.
@export var masse_min := 0.0
## Pour les canons et les soutes à bombes.
@export var arme: DonneesArme
## Pour les baies à drones : une fiche de donnees/drones/.
@export var drone := ""

@export_group("Assemblage")
## Vrai pour un fuselage, une aile, un poste : d'autres pièces peuvent se poser dessus.
@export var porteuse := false
## Points de coque ajoutés.
@export var solidite := 0.0
## Manœuvre ajoutée, en %.
@export var manoeuvre := 0.0
## Chaleur produite. Au-delà de ce que le vaisseau évacue, les moteurs brident leur poussée.
@export var chaleur := 0.0
## Multiplicateur de consommation de carburant (moteurs, chambres, tuyères, pompes).
@export var conso := 1.0

@export_group("Dessin")
## Une ligne par rangée de pixels, le nez en haut. Voir la liste des lettres dans scripts/plan.gd.
@export var dessin: Array[String] = []
## Mêmes rangées : hauteur de chaque pixel au-dessus de la coque, de 0 à 9.
@export var hauteurs: Array[String] = []

## Remplis par le jeu quand la pièce est d'une marque (dossier donnees/marques/).
var marque: DonneesMarque
var teintes := {}

func taille() -> Vector2i:
	return Vector2i(dessin[0].length(), dessin.size()) if dessin.size() > 0 else Vector2i.ONE
