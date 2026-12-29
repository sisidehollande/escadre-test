## Réglages du pilotage et de la visée (fichier donnees/pilotage.tres). Angles en degrés, durées en secondes.
class_name DonneesPilotage
extends Resource

@export_group("Souris")
@export var sensibilite := 1.0
@export var inverser_vertical := false
## Jusqu'où on peut lever ou baisser le viseur en vol (90 = à la verticale).
@export var angle_max := 82.0

@export_group("Visée")
## Un ennemi à moins de cet angle du viseur est pris pour cible, et les canons anticipent sa course. 0 = aucune aide.
@export var aide_visee := 1.6
## La même aide pour les machines au sol, où tout bouge plus près et plus vite.
@export var aide_visee_sol := 8.0
## Les tourelles tenues à la main tournent plus vite que les tourelles automatiques.
@export var vitesse_tourelles := 2.2
## Croisière dans l'espace : vitesse multipliée quand on file droit loin de tout, et temps avant qu'elle s'enclenche.
@export var croisiere := 2.6
@export var croisiere_delai := 1.6
## Une tourelle ne tire que si son canon est à moins de cet angle du point visé.
@export var tolerance_tir := 6.0

## Les tirs commandés à la main portent plus loin que ceux des tourelles automatiques.
@export var portee_manuelle := 1.7

@export_group("Limite de la zone")
## Temps, en secondes, pour revenir quand on sort de la zone. Ensuite, le véhicule est perdu.
@export var delai_limite := 15.0

@export_group("Dans l'espace")
## Vitesse des propulseurs verticaux (Espace, Ctrl), en part de la vitesse du vaisseau, et au moins...
@export var montee := 0.7
@export var montee_min := 55.0

@export_group("Dans l'air")
## Vitesse au sol = base + part x vitesse du vaisseau dans l'espace.
@export var vitesse_base := 95.0
@export var vitesse_part := 1.0
@export var vitesse_max := 300.0
@export var turbo := 1.6
@export var duree_turbo := 6.0
@export var recharge_turbo := 14.0
@export var acceleration := 75.0
## Montée ou descente du régime quand on tient avancer ou reculer.
@export var duree_gaz := 1.1
## Taux de virage = base + part x maniabilité du vaisseau, en degrés par seconde.
@export var virage_base := 22.0
@export var virage_part := 0.45
@export var virage_max := 80.0
## Inclinaison dans les virages.
@export var roulis_max := 68.0
## À quel point la trajectoire colle au nez. Petit = le vaisseau glisse dans les virages.
@export var adherence := 3.2
## Sous cette vitesse, il passe en vol stationnaire.
@export var stationnaire := 34.0
@export var montee_stationnaire := 60.0
@export var plafond := 620.0
## Suit le relief quand on vole droit. Si on pointe vers le sol, il n'aide plus.
@export var aide_sol := true

@export_group("Vent")
## Dérive : 1 = le vent emporte le vaisseau à sa vraie vitesse, 0 = il ne le pousse pas.
@export var vent_derive := 1.0
## Rafales : elles secouent le nez, l'aile et l'altitude. 0 = aucune.
@export var vent_rafales := 1.0
## En vol stationnaire, les propulseurs annulent cette part de la dérive.
@export var vent_tenue := 0.55

@export_group("Impression de vitesse")
## Km/h affichés pour une unité par seconde. Dans l'espace.
@export var kmh := 1.6
## La même chose au-dessus d'une planète, pour les vaisseaux comme pour les machines : 100 km/h, c'est 100 unités par seconde.
@export var kmh_sol := 1.0
## Vitesse, en unités par seconde, où les effets sont au maximum.
@export var vitesse_pleine := 440.0
