## Réglages des dégâts par organe (fichier donnees/armature.tres).
class_name DonneesArmature
extends Resource

@export_group("Tirs")
## Un tir pénètre dans la coque sur cette longueur, plus un peu par point de dégât.
@export var penetration := 9.0
@export var penetration_par_degat := 0.9
## Part des dégâts d'un tir qui use la coque. Le reste s'arrête dans les organes.
@export var tir_coque := 0.8

@export_group("Chocs")
## Un choc casse ce qui est près du point d'impact. Rayon en part de la longueur du vaisseau.
@export var choc_rayon := 0.55
## Un choc qui retirait toute la coque abîme les organes d'autant de fois leurs points de vie.
@export var choc_organes := 3.4
## Part de ce choc qui use la coque : la tienne, et celle des ennemis.
@export var choc_coque := 0.3
@export var choc_coque_ennemi := 0.95
## Un choc seul ne détruit jamais ton vaisseau : il laisse au moins cette part de coque...
@export var choc_laisse := 0.08
## ... sauf si la coque était déjà sous ce seuil dans l'espace.
@export var choc_mortel_sous := 0.0

@export_group("Pannes")
## Poussée qui reste sans aucun moteur : les propulseurs de secours.
@export var poussee_secours := 0.2
## Un moteur mort d'un seul côté fait dévier le vaisseau, en degrés par seconde.
@export var embardee := 26.0
## Au sol, sans moteur, le vaisseau descend à cette vitesse et se pose.
@export var descente_en_panne := 26.0
## Fuites, en unités par seconde quand le réservoir est détruit.
@export var fuite_carburant := 1.1
## Support de vie : air fabriqué par seconde quand il marche, et air perdu par seconde quand il est mort.
@export var air_neuf := 3.0
@export var air_en_panne := 0.9

@export_group("Feu")
@export var feu_duree := 9.0
## Par seconde : part de l'organe et de la coque qui brûle.
@export var feu_organe := 0.07
@export var feu_coque := 0.008

@export_group("Réparation en vol (touche H)")
## Il faut aller moins vite que cela pour réparer, dans l'espace et dans l'air.
@export var vitesse_max := 35.0
## Remet l'organe à cette part, avec les moyens du bord...
@export var sans_ferraille := 0.5
## ... ou à celle-ci avec une ferraille prise en soute.
@export var avec_ferraille := 0.85
@export var duree_extincteur := 1.0

## Au-dessus du sol : force d'un missile sur les organes du vaisseau.
@export var missile_au_sol := 1.0
