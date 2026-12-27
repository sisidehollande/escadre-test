## Réglages de la récolte (fichier donnees/recolte.tres). Distances en unités, durées en secondes.
class_name DonneesRecolte
extends Resource

@export_group("Dans l'espace")
## Vitesse à laquelle la foreuse arrache les blocs de l'astéroïde.
@export var ejection := 48.0
## Freinage des blocs. 0 = ils dérivent pour toujours.
@export var freinage := 0.05
## Durée de vie d'un bloc perdu.
@export var duree_blocs := 240.0
## Longueur du bras articulé d'un petit vaisseau, comptée depuis la coque. Les grands en ont de plus longs, et plusieurs.
@export var bras_portee := 75.0
## Temps d'un aller. Le retour dure autant.
@export var bras_duree := 0.42
## Au-delà de cette vitesse entre le bloc et le vaisseau, le bras ne peut pas l'attraper.
@export var bras_vitesse_max := 85.0
## Vitesse du harpon, et du treuil qui ramène le câble.
@export var harpon_vitesse := 480.0
@export var treuil_vitesse := 80.0
## Masse d'une unité de minerai et d'une épave : une grosse prise tire aussi le vaisseau vers elle.
@export var masse_unite := 40.0
@export var masse_epave := 5000.0
## Temps pour découper une épave amenée contre la coque.
@export var decoupe_epave := 2.4

@export_group("Au sol")
@export var gravite := 95.0
## Taille des blocs arrachés par un mécha (en unités de minerai brut).
@export var bloc_sol := 5.0
@export var mecha_portee := 48.0
@export var mecha_duree := 0.5
## Contenu de la benne que le vaisseau descend au bout d'un câble, et vitesse du treuil.
@export var benne_contenu := 90.0
@export var benne_vitesse := 85.0
