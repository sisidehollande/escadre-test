## Fiche d'une machine au sol. Pour en créer une : duplique un fichier de donnees/machines/ et change ses valeurs.
class_name DonneesMachine
extends Resource

## SONAR : révèle les crevasses. TRANSFERT : donne de l'énergie aux autres. ATELIER : répare autour de lui.
## Genres : CHAR a une tourelle qui tourne sans lui (char.gd). GIRAVION vole (giravion.gd).
enum Genre { ROUES, MECHA, SPEEDER, CHAR, GIRAVION }

enum Capacite { AUCUNE, SONAR, TRANSFERT, ATELIER }

@export var nom := "Camion"
## Prénom de l'intelligence artificielle qui conduit cette machine.
@export var ia := "IA"
@export var genre := Genre.ROUES
@export_multiline var description := ""
@export_file("*.vox") var modele := "res://modeles/cargo.vox"
## Couleur de l'IA dans les messages radio.
@export var couleur := Color("46c8ee")
## Le superviseur humain est à bord : si cette machine est perdue, la partie s'arrête.
@export var habitee := false
## Prix en ferraille pour la larguer depuis un vaisseau. 0 = pas proposée.
@export var cout := 0
## Aventure : place prise à bord (rampe = 1, baie = 2).
@export var encombrement := 2
## Les méchas peuvent y déposer leur minerai, qui rejoint la soute du vaisseau.
@export var depot_mobile := false

@export_group("Armement")
## Arme montée tant que le joueur n'en choisit pas une autre. Vide = pas d'arme possible.
@export var arme := ""
## Armes livrées avec la machine, dans l'ordre des emplacements. Elle peut toujours les monter, même sans les avoir achetées.
@export var armes_serie: Array[String] = []
## Char : modèle de la tourelle. Emplacement de l'arme : alors en part de la demi-taille de la tourelle.
@export_file("*.vox") var tourelle := ""
## Vise d'abord ce qui vole quand il se défend seul.
@export var antiaerien := false
## Salves de leurres contre la chaleur et de paillettes (giravion).
@export var leurres := 0
@export var paillettes := 0
## Emplacement de l'arme sur le modèle, en part de sa demi-taille (x droite, y haut, z arrière).
@export var montage := Vector3(0, 0.8, -0.5)

@export_group("Mécha")
## Bras droit et bras gauche.
@export_file("*.vox") var bras_droit := "res://modeles/mecha_bras_foreuse.vox"
@export_file("*.vox") var bras_gauche := "res://modeles/mecha_bras_pince.vox"
## Minerai extrait par seconde.
@export var minage := 4.0
## Minerai transportable.
@export var soute := 60.0
## Bouclier autour du mécha, comme ceux des vaisseaux mais plus faible. 0 = aucun. Puis ce qu'il regagne par seconde.
@export var bouclier := 0.0
@export var bouclier_regen := 7.0
## Force des propulseurs dorsaux.
@export var propulseurs := 1.0

@export_group("Mécanique")
@export var coque := 100.0
## Épaisseur de ses flancs, en millimètres. L'avant est plus épais, l'arrière plus mince (voir donnees/balistique.tres). 0 = aucune tôle.
@export var blindage := 0.0
@export var vitesse := 34.0
@export var acceleration := 12.0
## Vitesse de virage en degrés par seconde.
@export var virage := 42.0
## Poids, comparé à une moto (1). Dans un choc, le plus lourd s'en sort mieux.
@export var masse := 6.0
## Dégâts de choc multipliés : 0,5 = pare-chocs, 2 = fragile.
@export var fragilite := 1.0

@export_group("Énergie")
## Pour un mécha, c'est l'oxygène du pilote, en secondes.
@export var energie := 100.0
## Énergie par seconde pour rouler à plat, puis pour garder la machine au chaud.
@export var conso_moteur := 0.20
@export var conso_chauffage := 0.10

@export_group("Armement")
## Nombre d'armes montées en même temps. On passe de l'une à l'autre avec les chiffres.
@export var emplacements := 2

@export_group("Capacité spéciale")
@export var capacite := Capacite.AUCUNE
@export var recharge_capacite := 15.0
@export var rayon_capacite := 150.0

@export_group("Sonar")
## Jusqu'où elle entend le sol trembler. Rouler vite l'assourdit.
@export var sonar := 650.0
