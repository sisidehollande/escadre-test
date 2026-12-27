## Fiche d'un secteur, c'est-à-dire d'une carte (dossier donnees/secteurs/).
class_name DonneesSecteur
extends Resource

@export var nom := "Secteur"
## Longueur d'un côté de la carte. Le vaisseau amiral fait 112 de long.
@export var taille := 5200.0
## On peut monter et descendre jusque-là, de part et d'autre du plan des habitats.
@export var hauteur := 600.0
## Espace au-delà de la limite, sur les côtés puis en haut et en bas. On peut y aller, mais il faut revenir vite. 0 = mur.
@export var bordure := 0.0
@export var bordure_haute := 0.0
## Étire les champs d'astéroïdes en hauteur. 1 = presque plats.
@export var epaisseur := 1.0
## Change ce nombre pour obtenir une autre carte. 0 = différente à chaque partie.
@export var graine := 0
## Vrai : les planètes sont de vrais mondes, à leur taille et à leur place dans la carte. On y entre en volant.
## Faux : elles restent un décor sous le plan de jeu (missions de stratégie).
@export var mondes := false

@export_group("Décor")
@export var champs_asteroides := 9
@export var asteroides_par_champ := 13
## Taille des champs : 1 = serrés, 2 = deux fois plus étalés.
@export var etalement := 1.0
## Rochers isolés, loin au-dessous du plan.
@export var rochers_fond := 70
@export var nebuleuses := 4
@export var epaves := 6
@export var couleur_nebuleuse_1 := Color("38307a")
@export var couleur_nebuleuse_2 := Color("125560")

@export_group("Joueur")
@export var ferraille_depart := 60
@export var taille_max_flotte := 12
@export var flotte_solo: Array[DonneesVaisseau] = []
@export var flotte_flottille: Array[DonneesVaisseau] = []
## En mode « vaisseau seul », coque, bouclier et dégâts sont multipliés par ce nombre.
@export var bonus_solo := 1.8

@export_group("Ennemis")
@export var nid: DonneesVaisseau
@export var nombre_nids := 3
## Vaisseaux qui gardent chaque nid.
@export var garnison: Array[DonneesVaisseau] = []
## Composition d'un assaut. Les assauts suivants piochent plus loin dans la liste, en boucle.
@export var assaut: Array[DonneesVaisseau] = []
@export var taille_premier_assaut := 4
## Vaisseaux en plus à chaque nouvel assaut.
@export var croissance_assaut := 1.5
@export var delai_premier_assaut := 75.0
@export var delai_entre_assauts := 80.0
## Apparaît quand tous les nids sont détruits.
@export var boss: DonneesVaisseau
