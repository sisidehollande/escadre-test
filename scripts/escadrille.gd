## Les drones d'un vaisseau, dans l'espace. La version au sol est dans escadrille_sol.gd.
## T : tout lancer ou tout rappeler. Poste « Drones » en main, le clic gauche leur montre un ennemi ou un minerai.
class_name Escadrille
extends Node3D

const DOSSIER := "res://donnees/drones/"
## Points de coque soudés avec une ferraille.
const COQUE_PAR_FERRAILLE := 20.0

var porteur: Node3D
var drones: Array[Drone] = []
var _soude := 0.0
var _plainte := 0.0

static func fiche(id: String) -> DonneesDrone:
	return Jeu.lire(DOSSIER + id + ".tres")

func installer(p: Node3D, ids: Array[String]) -> void:
	porteur = p
	for id in ids:
		var d := Drone.new()
		add_child(d)
		d.installer(self, fiche(id))
		drones.append(d)

func _process(delta: float) -> void:
	if not is_instance_valid(porteur) or not porteur.vivant or porteur.is_queued_for_deletion():
		dissoudre()
		return
	delta = minf(delta, 0.05)
	_plainte -= delta
	for d in drones:
		d.actualiser(delta)

## Le vaisseau n'est plus là : ses drones non plus.
func dissoudre() -> void:
	for d in drones:
		if d.vivant and is_inside_tree():
			effets().explosion(d.position, 9.0, d._modele.couleurs, d.vel * 0.5)
	drones.clear()
	_retirer()
	queue_free()

# ------------------------------------------------------------------ ordres
func en_vol() -> Array[Drone]:
	return drones.filter(func(d: Drone) -> bool: return d.vivant)

## Charge moyenne des batteries, de 0 à 1.
func energie() -> float:
	var s := 0.0
	for d in drones:
		s += d.energie if d.etat != Drone.Etat.DETRUIT else 0.0
	return s / maxf(drones.size(), 1.0)

func lancer(role := -1) -> int:
	var n := 0
	if baie_en_panne():
		return 0
	for d in drones:
		if (role < 0 or d.fiche.role == role) and d.pret():
			d.decoller()
			n += 1
	if n > 0:
		_devoiler()
		Sons.jouer_ici("drone", porteur.position, 0.8)
	return n

func rappeler(role := -1) -> void:
	for d in drones:
		if role < 0 or d.fiche.role == role:
			d.rentrer()

func baie_en_panne() -> bool:
	return "armature" in porteur and porteur.armature.genre_mort(DonneesModule.Genre.DRONES)

## Avant une descente ou une escale : tout le monde à bord.
func tout_ranger() -> void:
	for d in drones:
		d.ranger()

## Touche T.
func basculer() -> void:
	if drones.any(func(d: Drone) -> bool: return d.etat == Drone.Etat.EN_VOL):
		rappeler()
		Sons.jouer("clic")
		flotter("Drones rappelés", porteur.position, Jeu.JOUEUR)
	elif baie_en_panne():
		dire(Touches.texte("Baie à drones en panne : répare ({reparer})"), Jeu.ENNEMI)
		Sons.jouer("refus", 0.6)
	elif lancer() == 0:
		dire("Drones en recharge" if not drones.any(func(d: Drone) -> bool: return d.etat == Drone.Etat.RETOUR) else "Les drones rentrent", Jeu.TEXTE_DOUX)
		Sons.jouer("refus", 0.6)
	else:
		flotter("Drones lancés", porteur.position, Jeu.JOUEUR)

## Clic gauche : attaquer cet ennemi, miner ce minerai, ou simplement sortir.
func ordonner(ennemi: Node3D, gisement: Dictionary) -> void:
	var role := DonneesDrone.Role.COMBAT if ennemi else (DonneesDrone.Role.MINAGE if not gisement.is_empty() else -1)
	if role >= 0 and not drones.any(func(d: Drone) -> bool: return d.fiche.role == role):
		dire("Aucun drone de combat à bord" if ennemi else "Aucun drone mineur à bord", Jeu.TEXTE_DOUX)
		Sons.jouer("refus", 0.6)
		return
	var n := lancer(role)
	var ou := porteur.position
	for d in drones:
		if d.etat != Drone.Etat.EN_VOL or role >= 0 and d.fiche.role != role:
			continue
		n += 1
		if ennemi:
			d.cible = ennemi
			d._reflexion = 0.0
			ou = centre(ennemi)
		elif not gisement.is_empty():
			d.mine = gisement
			ou = point_mine(gisement)
	if n == 0:
		dire("Drones en recharge", Jeu.TEXTE_DOUX)
		Sons.jouer("refus", 0.6)
		return
	Sons.jouer("ordre", 0.7)
	flotter("Attaque" if ennemi else ("Minage" if not gisement.is_empty() else "Drones lancés"), ou, Jeu.JOUEUR)

## La soudure consomme de la ferraille. Renvoie faux s'il n'y en a plus.
func souder(points: float) -> bool:
	if _soude <= 0.0:
		if Profil.retirer("5_ferraille", 1) == 0:
			if _plainte <= 0.0:
				_plainte = 25.0
				dire("Drones de secours : il faut de la ferraille pour réparer", Jeu.ACCENT)
			return false
		_soude += COQUE_PAR_FERRAILLE
	_soude -= points
	return true

# ------------------------------------------------------------------ ce qui change entre l'espace et le sol
func partie() -> Partie:
	return porteur.partie

func _retirer() -> void:
	var p := get_parent() as Partie
	if p:
		p.escadrilles.erase(self)

func _devoiler() -> void:
	porteur.se_devoiler()

func effets() -> Effets:
	return partie().effets

func dire(t: String, c: Color) -> void:
	partie().message.emit(t, c)

func flotter(t: String, ou: Vector3, c: Color) -> void:
	partie().interface.texte_flottant(t, ou, c)

## Ce que les drones accompagnent.
func maitre() -> Node3D:
	return porteur

func centre(n: Node3D) -> Vector3:
	return n.position

func rayon(n: Node3D) -> float:
	return maxf(n.demi_long, n.demi_large) * 0.8

func vitesse(n: Node3D) -> Vector3:
	return n.vel

func altitude_min(_p: Vector3) -> float:
	return -INF

## Écarte un drone des astéroïdes.
func ecarter(d: Drone) -> Vector3:
	var v := Vector3.ZERO
	for id in partie().terrain.rochers_autour(d.position, 40.0):
		var r := partie().terrain.rochers[id]
		var e: Vector3 = d.position - r.pos
		var l := e.length()
		if l < r.rayon + 16.0 and l > 0.1:
			v += e / l * (1.0 - (l - r.rayon * 0.6) / (r.rayon * 0.4 + 16.0)) * 1.6
	return v

## Ennemi à attaquer sans ordre. Camouflé, on n'attaque personne ; des bandits qui négocient non plus.
func ennemi_proche(portee: float) -> Node3D:
	if porteur.furtif:
		return null
	var mieux: Vaisseau = null
	for v: Vaisseau in partie().flottes[Vaisseau.ENNEMI]:
		var l := v.position.distance_to(maitre().position)
		if v.repere and v.vivant and not v.pacifique and Reseau.a_viser(v) and v.fiche.conduite != DonneesVaisseau.Conduite.BASE and l < portee:
			portee = l
			mieux = v
	return mieux

func tirer(d: Drone, sur: Node3D, arme: DonneesArme) -> void:
	var but := centre(sur) + vitesse(sur) * minf(d.position.distance_to(centre(sur)) / arme.vitesse_projectile, 1.0)
	var dir := (but - d.position).normalized()
	if arme.type == DonneesArme.Type.RAYON:
		effets().rayon(d.position + dir * 8.0, centre(sur), arme.couleur, arme.epaisseur, 0.12)
		if porteur is Vaisseau:
			Reseau.faisceau_parti(0, d.position + dir * 8.0, centre(sur), arme.couleur, arme.epaisseur, 0.12, arme.son)
		sur.encaisser(arme.degats, arme, centre(sur))
		Sons.jouer_ici(arme.son, d.position, 0.3)
		return
	_projectiles().tirer(arme, d.position + dir * 8.0, dir, 0, 1.0, sur, Vector3.ZERO)
	Sons.jouer_ici(arme.son, d.position, 0.3)

func _projectiles() -> Projectiles:
	return partie().projectiles

# minerai : ici un astéroïde, {id}
func mine_valide(m: Dictionary) -> bool:
	return partie().terrain.rochers[m.id].rayon > 0.0

func point_mine(m: Dictionary) -> Vector3:
	return partie().terrain.rochers[m.id].pos

func rayon_mine(m: Dictionary) -> float:
	return partie().terrain.rochers[m.id].rayon

func matiere(m: Dictionary) -> String:
	return partie().terrain.rochers[m.id].matiere

func mine_proche(portee: float) -> Dictionary:
	var mieux := {}
	if Profil.charge() >= Profil.places():
		return mieux
	for id in partie().terrain.rochers.size():
		var r := partie().terrain.rochers[id]
		if r.rayon > 0.0 and r.has("matiere"):
			var l: float = r.pos.distance_to(porteur.position) - r.rayon
			if l < portee:
				portee = l
				mieux = {"id": id}
	return mieux

func extraire(m: Dictionary, q: float) -> float:
	var r := partie().terrain.rochers[m.id]
	q = minf(q, r.stock)
	r.stock -= q
	if Reseau.actif():
		Reseau.roche_usee(m.id, r.stock)
	if r.stock <= 0.01:
		(partie() as Aventure)._epuiser(m.id)
	return q

func a_soigner(portee: float) -> Node3D:
	var mieux: Vaisseau = null
	var pire := 0.97
	for v: Vaisseau in partie().flottes[Vaisseau.JOUEUR]:
		if v.vivant and v.position.distance_to(porteur.position) < portee and v.sante() < pire:
			pire = v.sante()
			mieux = v
	return mieux

func soigner(n: Node3D, q: float) -> void:
	n.reparer(q)

# ------------------------------------------------------------------ affichage
## Une case par drone : pleine en vol, vide à bord, rouge quand il est en reconstruction. Une barre donne la batterie.
func dessiner(c: Control, o: Vector2) -> void:
	c.draw_rect(Rect2(o, Vector2(drones.size() * 11 + 3, 13)), Color(Jeu.FOND, 0.8))
	for i in drones.size():
		var d := drones[i]
		var r := Rect2(o + Vector2(3 + i * 11, 2), Vector2(8, 6))
		var perdu := d.etat == Drone.Etat.DETRUIT
		c.draw_rect(r, Color(d.fiche.couleur, 0.95 if d.vivant else 0.18) if not perdu else Color(Jeu.ENNEMI, 0.35))
		c.draw_rect(Rect2(r.position + Vector2(0.5, 0.5), r.size - Vector2.ONE), d.fiche.couleur if not perdu else Jeu.ENNEMI, false, 1.0)
		var plein := d.energie if not perdu else 1.0 - d.attente / d.fiche.reconstruction
		c.draw_rect(Rect2(r.position + Vector2(0, 8), Vector2(roundf(8.0 * plein), 1)), Color.WHITE if plein > 0.25 else Jeu.ENNEMI)
