## Le double, chez nous, d'une machine (ou du vaisseau) qu'un autre joueur a posée sur la même planète. Voir sol_partage.gd.
class_name JumeauSol
extends Jumeau

var machine: Machine

func pilotee() -> bool:
	return dernier() != null and dernier().drapeaux & Drapeau.CONDUIT != 0

## Ce qu'il fait à l'instant que l'on montre.
func maintenant() -> Etat:
	return lire(Reseau.sol.instant(peer))
