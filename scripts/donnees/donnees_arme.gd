## Fiche d'une arme. Pour en créer une : duplique un fichier de donnees/armes/ et change ses valeurs.
class_name DonneesArme
extends Resource

## ARC : éclair qui saute d'une cible à l'autre.
enum Type { PROJECTILE, RAYON, MISSILE, ARC }
## Ce que suit un missile. CHALEUR : les moteurs. INFRAROUGE : l'image de la coque. RADAR : son propre radar.
## LOURD : le radar du tireur, qui doit garder la cible en vue. FIL : le viseur du tireur, au bout d'un fil.
enum Guidage { AUCUN, CHALEUR, INFRAROUGE, RADAR, LOURD, FIL }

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
@export var degats := 10.0
## Temps entre deux tirs, en secondes.
@export var cadence := 1.0
## Nombre de coups tirés d'affilée à chaque tir.
@export var rafale := 1
@export var portee := 300.0
## Multiplicateur de dégâts contre les boucliers (1 = normal).
@export var contre_bouclier := 1.0
## Multiplicateur de dégâts contre la coque.
@export var contre_coque := 1.0

## Projectiles tirés en même temps (chevrotine).
@export var plombs := 1
## Rayon de l'explosion à l'impact. 0 = pas d'explosion.
@export var zone := 0.0
## Nombre de cibles traversées. Pour un arc : nombre de rebonds.
@export var perce := 0
## Dégâts par seconde du feu laissé sur la cible, pendant 3 secondes.
@export var brulure := 0.0
## Secondes pendant lesquelles la cible est ralentie, moteurs et tourelles.
@export var ionisation := 0.0

## Munitions emportées par chaque canon de ce type. 0 = arme à énergie, elle ne s'épuise jamais.
@export var chargeur := 0

@export_group("Achat")
@export_multiline var description := ""
@export var prix := 0

@export_group("Comportement")
## Poids du projectile (lance-grenades) : 1 = il tombe avec la pesanteur du monde. 0 = tout droit.
@export var chute := 0.0
## Vitesse du projectile (inutile pour un rayon).
@export var vitesse_projectile := 420.0
## Imprécision en degrés.
@export var dispersion := 1.5
## Vitesse de rotation de la tourelle, en degrés par seconde.
@export var vitesse_rotation := 150.0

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
