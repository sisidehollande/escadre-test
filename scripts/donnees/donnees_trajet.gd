## Fiche d'un trajet au sol (dossier donnees/trajets/).
class_name DonneesTrajet
extends Resource

@export var nom := "Trajet"
## Change ce nombre pour obtenir un autre relief. 0 = différent à chaque partie.
@export var graine := 0
## Affiche la centrale au départ et l'avant-poste à l'arrivée.
@export var bases_visibles := true
@export var convoi: Array[DonneesMachine] = []

@export_group("Relief")
## Taille de la carte en cases (une case = 8 unités, un camion fait environ 60 unités).
@export var longueur := 640
@export var largeur := 208
## Hauteur des montagnes et du plateau.
@export var hauteur_montagnes := 150.0
@export var hauteur_plateau := 84.0
@export var crevasses := 34
@export var caches := 5
@export var rochers := 150

@export_group("Survie")
## Durée des réserves d'oxygène du superviseur, en secondes.
@export var oxygene := 520.0
## Part d'oxygène rendue par une cache (0.35 = 35 %).
@export var oxygene_cache := 0.35

@export_group("Météo")
@export var duree_calme := Vector2(35, 55)
@export var duree_blizzard := Vector2(30, 48)
@export var duree_magnetique := Vector2(24, 34)
## Dégâts par seconde du blizzard sur une machine totalement exposée au vent.
@export var degats_blizzard := 1.5
## Temps entre deux séismes.
@export var entre_seismes := Vector2(38, 65)
@export var degats_rocher := 26.0
@export var degats_crevasse := 30.0
## Pendant un orage magnétique, les ordres ne passent plus au-delà de cette distance de la machine de tête.
@export var portee_radio_orage := 240.0

@export_group("Climat")
@export var temperature := -150
@export var nom_tempete := "Blizzard"
## Vent le plus fort, en km/h.
@export var vent_max := 210
@export var nom_orage := "Orage magnétique"
## 1 = pesanteur terrestre. Change les sauts des méchas.
@export var gravite := 1.0
## 1 = air terrestre. Plus épais, il freine les vaisseaux et le vent pousse plus fort. Plus fin, ils vont plus vite.
@export var densite_air := 1.0

@export_group("Relief particulier")
## Hauteur des paliers (0 = pentes douces). Donne des mesas.
@export var terrasses := 0.0
## Hauteur des dunes.
@export var dunes := 0.0
## Nombre de volcans, avec un cratère au sommet.
@export var volcans := 0
## Peut-on rouler sur le lac ? (oui pour de la glace, non pour de la lave)
@export var lac_praticable := true

@export_group("Plaines")
enum Sauvage { NUE, DALLES, PRAIRIE }
enum Forme { PARCELLES, CERCLES }
## Nombre de grandes étendues plates. Les premières entourent l'arrivée et les bases.
@export var plaines := 0
## Rayon, en unités (minimum, maximum).
@export var taille_plaine := Vector2(560, 1200)
## Ce qui couvre une plaine que personne n'a cultivée : rien, des dalles craquelées, ou de l'herbe.
@export var sauvage := Sauvage.NUE
@export var couleur_sauvage := Color("c0ced6")
## Part des plaines couvertes de champs, de 0 à 1. Parcelles à sillons, ou cercles d'arrosage.
@export var champs := 0.0
@export var forme_champs := Forme.PARCELLES
## Quatre cultures : la couleur des plantes, puis leur hauteur.
@export var cultures: Array[Color] = []
@export var hauteur_cultures := Vector4(6, 9, 5, 12)
@export var hauteur_herbe := 6.0
@export var chemin := Color("8c7a5f")

@export_group("Couleurs du sol")
## Sol abrité, normal, puis exposé au vent.
@export var sol_1 := Color("a3b3c0")
@export var sol_2 := Color("c0ced6")
@export var sol_3 := Color("e6eef0")
## Petite marche, marche moyenne, grande paroi.
@export var roche_1 := Color("aebdc9")
@export var roche_2 := Color("5c6b83")
@export var roche_3 := Color("3e4a61")
@export var lac := Color("3d7a85")
## Le lac brille dans le noir (lave, acide).
@export_range(0.0, 3.0) var lueur_lac := 0.0
@export var modeles_rochers: Array[String] = ["glace_1", "glace_2", "glace_3"]

@export_group("Ciel")
@export var brume := Color("22304e")
@export var brume_tempete := Color("7a8ca3")
@export var flocons := Color("b3c3d3")
@export var soleil := Color("ffbd80")
@export var force_soleil := 1.9
@export var ombre := Color("3d5cb8")
@export var nuages: Array[Color] = [Color("5d6b83"), Color("aebdc9"), Color("d8e4e6")]
