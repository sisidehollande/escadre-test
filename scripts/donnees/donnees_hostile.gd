## Ennemi au sol (dossier donnees/hostiles/).
class_name DonneesHostile
extends Resource

## MOTARD : poursuit et tourne autour. TOURELLE : fixe. DRONE : vole au-dessus du relief.
## BETE : court sur sa proie et mord. MARCHEUR : à pied, tire de loin.
enum Comportement { MOTARD, TOURELLE, DRONE, BETE, MARCHEUR }

@export var nom := "Hostile"
@export var comportement := Comportement.MOTARD
@export_file("*.vox") var modele := "res://modeles/hostile_motard.vox"
@export var coque := 50.0
## Épaisseur de sa tôle ou de sa carapace, en millimètres. 0 = aucune.
@export var blindage := 0.0
@export var vitesse := 150.0
## Poids, comparé à une moto (1), quand on le percute.
@export var masse := 1.0
## Distance à laquelle il repère tes machines.
@export var capteurs := 480.0
## Distance qu'il essaie de garder avec sa cible.
@export var distance := 110.0
@export var arme: DonneesArme
## Il tire sur ton vaisseau en vol, pas sur les machines au sol.
@export var antiaerien := false
## Crédits gagnés en le détruisant.
@export var butin := 20

@export_group("Bêtes et marcheurs")
@export var pattes := 4
@export_file("*.vox") var modele_patte := ""
@export var echelle := 1.0
@export var morsure := 6.0
@export var cadence_morsure := 0.9
## Taille d'une meute.
@export var meute := 3
## Vrai : il s'enfuit quand il est très blessé.
@export var peureux := false
@export var cri := "grogne"
## Matière laissée, et combien.
@export var depouille := ""
@export var nb_depouille := 1
