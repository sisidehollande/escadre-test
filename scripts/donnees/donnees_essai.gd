## Aides pour essayer le jeu (fichier donnees/essai.tres). Tout mettre à faux pour jouer normalement.
class_name DonneesEssai
extends Resource

## Tout s'achète sans payer, dans toutes les parties. Les vrais crédits de la sauvegarde ne bougent pas, sauf les gains.
@export var credits_illimites := false
## Sur une planète : tout se construit et tout se débarque sans matières, sans achat et sans limite de place à bord.
@export var construction_libre := false
