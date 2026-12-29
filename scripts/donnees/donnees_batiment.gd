## Fiche d'un bâtiment à larguer. Pour en créer un : duplique un fichier de donnees/batiments/ et change ses valeurs.
class_name DonneesBatiment
extends Resource

## FOREUSE : extrait le minerai. RELAIS : sonde le sol autour. ABRI : recharge et répare. PLATEFORME : expédie le minerai en orbite.
## ENTREPOT : agrandit le stock. ATELIER : transforme (donnees/recettes/). GARAGE : garde des machines qui travaillent sans toi. TOURELLE : tire sur les bandits.
## DOME : arrête les tirs et les bombes venus de dehors. ANTIAERIEN : tire sur ce qui vole, missiles et bombes compris.
enum Role { GENERATEUR, FOREUSE, RELAIS, ABRI, PLATEFORME, ENTREPOT, ATELIER, GARAGE, TOURELLE, DOME, ANTIAERIEN }

@export var nom := "Bâtiment"
@export var description := ""
@export var role := Role.GENERATEUR
@export_file("*.vox") var modele := "res://modeles/generateur.vox"
@export var cout := 40
## En Aventure, un bâtiment se paie en matières : matière -> quantité.
@export var materiaux := {}
## Vrai s'il n'existe qu'en mode Aventure.
@export var aventure_seule := false
@export var coque := 200.0

@export_group("Énergie")
## Positif = produit, négatif = consomme.
@export var energie := 10
## Portée du réseau électrique autour de lui.
@export var rayon_reseau := 220.0

@export_group("Effet")
## Portée de l'effet (sonde du relais, soins de l'abri).
@export var rayon_effet := 0.0
## Ferraille extraite par minute (foreuse).
@export var production := 0.0
## Places de stockage ajoutées à la base.
@export var stockage := 0
## Machines que le garage peut garder.
@export var places := 0
## Dôme : points de bouclier, points regagnés par seconde, et secondes d'attente quand il est tombé.
@export var bouclier := 0.0
@export var bouclier_regen := 30.0
@export var bouclier_attente := 20.0
## Arme d'une tourelle.
@export var arme: DonneesArme
