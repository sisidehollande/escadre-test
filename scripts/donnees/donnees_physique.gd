## Les lois du jeu, les mêmes pour tout ce qui bouge (fichier donnees/physique.tres).
## Dans l'espace, rien ne freine : pour s'arrêter, il faut pousser dans l'autre sens. Sur un monde, l'air freine et le sol attire.
class_name DonneesPhysique
extends Resource

@export_group("Pesanteur")
## Accélération d'un « g », en unités par seconde au carré. Les vaisseaux, les tirs, les méchas et les éboulis tombent tous avec elle.
@export var g := 48.0
## Attraction d'une planète vue de l'espace, en g à sa surface. Elle faiblit avec le carré de la distance. 0 = aucune.
@export var g_orbite := 0.35
## Jusqu'où elle se sent, en rayons de la planète.
@export var portee_orbite := 2.6

@export_group("Propulseurs d'appoint")
## Part de la poussée du moteur principal. Sur les côtés, ils corrigent la dérive. Vers l'avant, ils freinent.
@export var appoint_cote := 0.6
@export var appoint_frein := 0.33
## Au moins cette accélération, pour les gros.
@export var appoint_min := 14.0
## Translation (monter, descendre, glisser de côté).
@export var translation := 0.95
@export var translation_min := 45.0
## Sous cette vitesse, sans les gaz, ils tiennent le vaisseau sur place.
@export var maintien := 9.0

@export_group("Rétrofusées")
## Secondes de poussée avec les réservoirs pleins, puis temps pour les remplir.
@export var retro_duree := 2.2
@export var retro_recharge := 14.0
## Ce qu'il en reste sur un monde : l'air épais les étouffe.
@export var retro_dans_l_air := 0.35

@export_group("Équipage")
## Au-delà, la vue se voile.
@export var g_tenus := 6.0
@export var voile_monte := 0.11
@export var voile_descend := 0.55

@export_group("Masse")
## Masse d'une place de soute remplie. Un cargo chargé accélère, tourne et freine moins bien.
@export var masse_cargaison := 0.12
## Recul des canons à obus sur le vaisseau qui tire.
@export var recul := 40.0

@export_group("Missiles")
## Part du vol pendant laquelle leur moteur brûle. Ensuite, ils planent et ne virent presque plus.
@export var missile_moteur := 0.62
@export var missile_plane := 0.18

@export_group("Dans l'air")
## Poussée au sol : base + part x accélération du vaisseau dans l'espace.
@export var poussee_base := 62.0
@export var poussee_part := 0.36
## Les aérofreins multiplient la résistance de l'air.
@export var aerofreins := 2.4

@export_group("Dans le vide")
## Les bruits n'y arrivent que par la coque : ils sont plus sourds. Fréquence de coupure, en hertz.
@export var son_vide := 2300.0
@export var son_air := 5200.0

@export_group("Onde de choc")
## Vitesse donnée à un vaisseau de même masse, tout près, moteurs à l'arrêt.
@export var onde_force := 100.0
## Vitesse du front de l'onde.
@export var onde_vitesse := 620.0
## Secondes de charge, puis de recharge.
@export var onde_charge := 0.7
@export var onde_recharge := 16.0
## Part de la pleine puissance des moteurs au-delà de laquelle elle ne marche plus.
@export var onde_gaz_max := 0.85
## Part de force qui reste juste sous cette limite. À l'arrêt : 1.
@export var onde_en_marche := 0.45
