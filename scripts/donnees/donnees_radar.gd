## Réglages du radar, de l'écoute et de l'impulsion (fichier donnees/radar.tres).
## La force de chaque vaisseau vient de sa taille, de son gabarit (groupe Radar) et de ses antennes.
class_name DonneesRadar
extends Resource

@export_group("Portée")
## Portée d'un vaisseau : base + part x racine de sa masse. Un gros a plus d'énergie et une plus grande antenne.
@export var base := 1100.0
@export var part_masse := 90.0
@export var maximum := 7000.0
## Sur un monde, le relief et l'air brouillent les échos.
@export var au_sol := 0.5
## À cette distance, l'œil suffit.
@export var a_vue := 700.0

@export_group("Écoute")
## Portée de l'écoute, en part de celle du radar. Radar éteint, on n'est plus trahi par ses propres ondes.
@export var ecoute := 0.8
## Son propre moteur assourdit : ce qui reste de la portée, poussée à fond.
@export var assourdi := 0.5
## Un radar allumé s'entend de loin.
@export var emission := 1.7
@export var erreur := 0.16
## Le sonar d'une machine entend mal une bête qui ne bouge pas.
@export var immobile := 0.35

@export_group("Impulsion")
## Elle va plus loin que le radar et montre tout d'un coup, mais tout le monde l'entend.
@export var impulsion_portee := 1.7
@export var impulsion_vitesse := 2600.0
@export var impulsion_recharge := 12.0
## Secondes pendant lesquelles on reste très visible, et pendant lesquelles les minerais sondés restent marqués.
@export var impulsion_trahit := 6.0
@export var impulsion_marque := 14.0

@export_group("Verrouillage")
## Angle autour du viseur où l'on prend une cible, en degrés.
@export var cone := 14.0
## Secondes pour verrouiller, puis secondes avant de perdre une cible cachée.
@export var temps := 0.7
@export var perte := 2.5
## Un missile radar accroche d'autant plus vite une cible verrouillée.
@export var aide_missile := 3.0
## Viser le point d'avance ou la cible verrouillée, à cet angle près, suffit aux canons. En degrés.
@export var aide_canon := 3.2

@export_group("Se faire voir")
## Un ennemi nous repère de plus ou moins loin : moteur coupé et radar éteint, moteur à fond, radar allumé, impulsion.
@export var discret := 0.55
@export var moteur := 0.45
@export var radar := 0.25
@export var impulsion := 1.2
