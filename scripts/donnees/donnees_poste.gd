## Une base laissée par les colons (dossier donnees/postes/). La planète la cite dans sa liste « postes ».
class_name DonneesPoste
extends Resource

## ABANDONNE : vide et silencieuse, à fouiller. PARIAS : occupée, ils tirent. HABITE : une poignée de survivants qui aident et commercent.
enum Etat { ABANDONNE, PARIAS, HABITE }

@export var nom := "Base"
@export var etat := Etat.ABANDONNE
@export_multiline var histoire := ""
## Place sur la carte de la planète, de -1 à 1. Le vaisseau arrive en (-0.25, 0.1).
@export var place := Vector2(0.5, 0.0)
@export var rayon := 165.0
## Plan vu de dessus, une lettre par case (voir LETTRES dans scripts/poste.gd). « . » = vide.
@export var plan: Array[String] = []
## Bêtes installées là : fiche de donnees/hostiles/, et combien.
@export var tanniere := ""
@export var nb_tanniere := 2
@export var nb_parias := 5
## Ce qu'on trouve dans les cachettes : matière (ou « credits », « piece ») -> poids au tirage.
@export var butin := {"credits": 5, "5_ferraille": 5, "a_alliage": 3, "e_verre": 2, "f_composants": 1, "h_relique": 1, "piece": 2}
@export var journaux: Array[String] = []

@export_group("Base habitée")
@export var contact := ""
@export var paroles: Array[String] = []
## Matières vendues sur place.
@export var ventes: Array[String] = []
