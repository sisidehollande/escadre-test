## Fiche d'un vaisseau. Pour en créer un : duplique un fichier de donnees/vaisseaux/ et change ses valeurs.
class_name DonneesVaisseau
extends Resource

## CHASSEUR : fonce et passe au-dessus de sa cible. ESCORTE : tourne autour. LOURD : garde ses distances. BASE : ne bouge pas.
enum Conduite { CHASSEUR, ESCORTE, LOURD, BASE }
enum Capacite { AUCUNE, LANCE, BOUCLIER, POSTCOMBUSTION, SALVE }

@export var nom := "Vaisseau"
@export_multiline var description := ""
## Modèle voxel, modifiable avec MagicaVoxel.
@export_file("*.vox") var modele := "res://modeles/fregate.vox"
@export var conduite := Conduite.ESCORTE

## Rempli par le jeu : les organes que le plan place à bord (voir armature.gd).
var organes: Array = []

@export_group("Résistance")
@export var coque := 400.0
@export var bouclier := 200.0
## Points de bouclier rendus par seconde (après 4 secondes sans dégâts).
@export var regen_bouclier := 12.0

@export_group("Mouvement")
@export var vitesse := 75.0
@export var acceleration := 45.0
## Freinage des rétrofusées, en unités par seconde au carré. 0 = aucune : l'arrêt d'urgence se fait en se retournant.
@export var frein := 0.0
## Portée de l'onde de choc. 0 : pas de générateur.
@export var onde := 0.0
## Masse à vide.
@export var masse := 100.0
## Vitesse de virage en degrés par seconde.
@export var virage := 60.0

@export_group("Combat")
## Distance à laquelle le vaisseau voit les ennemis.
@export var capteurs := 750.0
## Radar du bord : portée (0 = d'après les capteurs), largeur balayée en degrés, secondes par balayage, finesse de l'écoute.
@export var radar_portee := 0.0
@export var radar_secteur := 360.0
@export var radar_tour := 3.0
@export var radar_ecoute := 1.0
## Faux : il ne cherche pas au radar, on ne l'entend donc pas de loin (les bêtes vorash).
@export var radar_allume := true
## Armes montées sur les voxels magenta du modèle, du nez vers l'arrière.
@export var armes: Array[DonneesArme] = []
## Soutes à bombes : elles ne servent qu'au-dessus d'une planète.
@export var bombes: Array[DonneesArme] = []
@export var capacite := Capacite.AUCUNE
@export var recharge_capacite := 20.0
## Pour la capacité LANCE : dégâts du rayon et temps de charge avant le tir.
@export var degats_lance := 380.0
@export var charge_lance := 0.6

@export_group("Équipement")
## Secondes de camouflage avec la réserve pleine. 0 = pas de mode furtif.
@export var furtivite := 0.0
## Salves de leurres thermiques (contre les missiles à chaleur) et de paillettes (contre les radars).
@export var leurres := 0
@export var paillettes := 0
## Drones transportés, un nom par drone (fiches du dossier donnees/drones/). Mode Aventure.
@export var drones: Array[String] = []

@export_group("Économie")
## Prix en ferraille. 0 = pas proposé en renfort.
@export var cout := 0
## Ferraille gagnée quand il est détruit.
@export var butin := 0
