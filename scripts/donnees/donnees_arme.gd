## Fiche d'une arme. Pour en créer une : duplique un fichier de donnees/armes/ et change ses valeurs.
class_name DonneesArme
extends Resource

## ARC : éclair qui saute d'une cible à l'autre. FAISCEAU : gros laser qui se charge, puis tient un rayon continu.
enum Type { PROJECTILE, RAYON, MISSILE, ARC, FAISCEAU }
## Ce que suit un missile. CHALEUR : les moteurs. INFRAROUGE : l'image de la coque. RADAR : son propre radar.
## LOURD : le radar du tireur, qui doit garder la cible en vue. FIL : le viseur du tireur, au bout d'un fil.
enum Guidage { AUCUN, CHALEUR, INFRAROUGE, RADAR, LOURD, FIL }

## Ce qu'une arme fait taire chez l'ennemi. IONIQUE : les armes à énergie. MAGNETIQUE : les canons et les lance-missiles.
enum Coupe { RIEN, IONIQUE, MAGNETIQUE }

## Ce que tire un canon. PERFORANT : il doit percer la tôle, et glisse dessus de biais. FLECHE : pareil, mais bien plus perçant, et il ralentit peu.
## EXPLOSIF : son souffle fait tout, l'angle et la vitesse n'y changent rien. AUCUN : énergie, bombes et missiles ignorent le blindage.
enum Obus { AUCUN, PERFORANT, EXPLOSIF, FLECHE }

@export var nom := "Arme"
@export var type := Type.PROJECTILE
## Modèle voxel de la tourelle.
@export_file("*.vox") var modele := "res://modeles/tourelle_canon.vox"
## Taille de l'arme montée sur un vaisseau.
@export var taille := 1.0
## Distance du centre de la tourelle au bout du canon, et écart entre les canons d'une tourelle double ou triple.
@export var bouche := 8.0
@export var ecart_canons := 0.0

@export_group("Puissance")
## Pour un faisceau : dégâts par seconde de rayon.
@export var degats := 10.0
## Temps entre deux tirs, en secondes. Pour un faisceau : refroidissement après le rayon.
@export var cadence := 1.0
## Nombre de coups tirés d'affilée à chaque tir.
@export var rafale := 1
@export var portee := 300.0
## Multiplicateur de dégâts contre les boucliers (1 = normal).
@export var contre_bouclier := 1.0
## Multiplicateur de dégâts contre la coque.
@export var contre_coque := 1.0

## Multiplicateur de dégâts contre un bâtiment ou une tourelle fixe.
@export var contre_batiment := 1.0

## Projectiles tirés en même temps (chevrotine).
@export var plombs := 1
## Rayon de l'explosion à l'impact. 0 = pas d'explosion.
@export var zone := 0.0
## Trou laissé au sol par l'explosion : son rayon. 0 = aucun.
@export var cratere := 0.0
## Onde de choc au sol : sa portée, et la vitesse qu'elle donne à un vaisseau moyen tout près. 0 = aucune.
@export var souffle := 0.0
@export var poussee := 0.0
## Nombre de cibles traversées. Pour un arc : nombre de rebonds.
@export var perce := 0
## Dégâts par seconde du feu laissé sur la cible, pendant 3 secondes.
@export var brulure := 0.0
## Secondes pendant lesquelles la cible est ralentie, moteurs et tourelles.
@export var ionisation := 0.0
## Armes coupées à l'impact, et pendant combien de secondes. Moitié moins si un bouclier est levé.
@export var coupe := Coupe.RIEN
@export var coupure := 0.0
## Distance à laquelle le projectile éclate tout seul près d'un ennemi. 0 = seulement au contact.
@export var proximite := 0.0
## Arme à énergie même si elle consomme des munitions (plasma).
@export var energie := false

## Faisceau : secondes de charge avant le rayon, puis secondes pendant lesquelles il tient.
@export var charge := 0.0
@export var duree := 0.0

## Munitions emportées par chaque canon de ce type. 0 = arme à énergie, elle ne s'épuise jamais.
@export var chargeur := 0

@export_group("Obus")
@export var obus := Obus.AUCUN
## Épaisseur de blindage percée de face à la sortie du canon, en millimètres.
@export var penetration := 0.0
## Part de la vitesse perdue tous les 1000 mètres dans l'air de la Terre. Ne sert à rien dans l'espace.
@export var trainee := 0.0
## Chaleur prise à chaque coup. À 1, le canon surchauffe et s'arrête. 0 = il ne chauffe pas.
@export var echauffe := 0.0

@export_group("Achat")
@export_multiline var description := ""
@export var prix := 0

@export_group("Comportement")
## Poids du projectile : 1 = il tombe avec la pesanteur du monde. 0 = tout droit. Dans l'espace, rien ne tombe.
@export var chute := 0.0
## Vitesse du projectile (inutile pour un rayon).
@export var vitesse_projectile := 420.0
## Imprécision en degrés.
@export var dispersion := 1.5
## Vitesse de rotation de la tourelle, en degrés par seconde.
@export var vitesse_rotation := 150.0

## Bombe : elle tombe du ventre du vaisseau avec son élan. Ne sert qu'au-dessus d'une planète, et ne verrouille que les bâtiments et les tourelles.
@export var largage := false

@export_group("Missile")
@export var guidage := Guidage.AUCUN
## Secondes à garder la cible dans le viseur avant de pouvoir tirer. 0 = il part tout de suite.
@export var verrouillage := 0.0
## Angle autour du viseur, en degrés, où l'on peut accrocher une cible.
@export var cone := 12.0
## Vitesse de virage du missile, en degrés par seconde. 0 = il vire presque sur place.
@export var agilite := 0.0
## Une arme qui tire toute seule sur les missiles ennemis.
@export var antimissile := false

@export_group("Apparence")
@export var couleur := Color("46c8ee")
## Longueur et épaisseur du tir à l'écran.
@export var longueur := 9.0
@export var epaisseur := 1.4
## Nom du son (fichier du dossier sons/, sans .wav).
@export var son := "canon"

## Laser, arc, plasma : ce que coupe une charge ionique. Le reste est en métal, et craint le magnétisme.
func a_energie() -> bool:
	return energie or chargeur <= 0 and type in [Type.RAYON, Type.ARC, Type.FAISCEAU]

func craint(c: Coupe) -> bool:
	return c == Coupe.IONIQUE and a_energie() or c == Coupe.MAGNETIQUE and not a_energie()
