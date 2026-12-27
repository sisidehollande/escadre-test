## Un genre de contrat (dossier donnees/contrats/). Duplique une fiche pour en créer un autre.
class_name DonneesContrat
extends Resource

## LIVRER : apporter une matière. CAMP : raser un camp de bandits. CHASSE : tuer des bêtes. FOUILLE : ouvrir des cachettes en ville.
## BANDITS : abattre des vaisseaux. PASSAGERS : conduire des gens dans un autre habitat (ils prennent de la place en soute).
enum Type { LIVRER, CAMP, CHASSE, FOUILLE, BANDITS, PASSAGERS }

@export var type := Type.LIVRER
## {n} = quantité, {cible} = matière, planète ou habitat visé.
@export var titre := ""
@export_multiline var texte := ""
@export var quantite := Vector2i(1, 1)
@export var prime := 60
@export var prime_unite := 20.0
@export var reputation := 1
## Escales passées avant que ce contrat apparaisse.
@export var escales_min := 0
@export var poids := 10
