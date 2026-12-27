## Les drones du vaisseau au-dessus du sol. Ils couvrent la machine que tu conduis, ou le vaisseau.
class_name EscadrilleSol
extends Escadrille

## Quatre unités extraites donnent une unité vendable, comme pour les méchas.
const RENDEMENT := 0.25

func surface() -> Surface:
	return porteur.convoi

func _retirer() -> void:
	pass # c'est le vaisseau qui la porte : elle part avec lui

func _devoiler() -> void:
	pass

func effets() -> Effets:
	return surface().effets

func dire(t: String, c: Color) -> void:
	surface().message.emit(t, c)

func flotter(t: String, ou: Vector3, c: Color) -> void:
	surface().interface.texte_flottant(t, ou, c)

func maitre() -> Node3D:
	var m := surface().commandes.conduite
	if m and is_instance_valid(m) and m.vivant and m.position.distance_to(porteur.position) < 1400.0:
		return m
	return porteur

func centre(n: Node3D) -> Vector3:
	return TirsSol.centre_de(n)

func rayon(n: Node3D) -> float:
	if n is Machine:
		return maxf(n.demi_long, n.demi_large) * 0.8
	return TirsSol.rayon_de(n)

func vitesse(n: Node3D) -> Vector3:
	return n.vel if n is Porteur else n.vitesse_reelle()

func altitude_min(p: Vector3) -> float:
	return surface().relief.hauteur(p.x, p.z) + 24.0

func ecarter(_d: Drone) -> Vector3:
	return Vector3.ZERO

func ennemi_proche(portee: float) -> Node3D:
	var mieux: Hostile = null
	for h in surface().hostiles:
		var l := h.position.distance_to(maitre().position)
		# ils ne vont pas réveiller les bêtes ni les parias tranquilles
		if h.vivant and l < portee * 0.75 and (h.camp >= -1 or h.cible != null or h.alerte > 0.0):
			portee = l / 0.75
			mieux = h
	return mieux

func _projectiles() -> Projectiles:
	return surface().tirs

# minerai : ici un gisement, {g}
func mine_valide(m: Dictionary) -> bool:
	return m.g.stock > 0.0 and m.g.foreuse == null

func point_mine(m: Dictionary) -> Vector3:
	return m.g.pos + Vector3.UP * 10.0

func rayon_mine(_m: Dictionary) -> float:
	return 16.0

func matiere(_m: Dictionary) -> String:
	return surface().planete.ressource

func mine_proche(portee: float) -> Dictionary:
	var mieux := {}
	if Profil.charge() >= Profil.places():
		return mieux
	for g in surface().relief.gisements:
		if g.vu and not g.filon and g.foreuse == null and g.stock > 0.0 and g.pos.distance_to(porteur.position) < portee:
			portee = g.pos.distance_to(porteur.position)
			mieux = {"g": g}
	return mieux

func extraire(m: Dictionary, q: float) -> float:
	var g: Dictionary = m.g
	var brut := minf(q / RENDEMENT, g.stock)
	g.stock -= brut
	g.noeud.scale = Vector3.ONE * 1.2 * lerpf(0.35, 1.0, g.stock / g.max)
	if g.stock <= 0.0:
		g.noeud.visible = false
		effets().onde(g.pos + Vector3.UP * 5.0, 40.0, Jeu.ACCENT)
	return brut * RENDEMENT

func a_soigner(portee: float) -> Node3D:
	var mieux: Node3D = null
	var pire := 0.97
	var l: Array = [porteur]
	l.append_array(surface().machines)
	l.append_array(surface().batiments)
	for n: Node3D in l:
		var part: float = n.sante() if n is Porteur else n.coque / n.fiche.coque
		if n.vivant and part < pire and n.position.distance_to(maitre().position) < portee and (not n is Batiment or n.en_service()):
			pire = part
			mieux = n
	return mieux

func soigner(n: Node3D, q: float) -> void:
	n.coque = minf(n.coque + q, n.fiche.coque)
	if n is Porteur:
		n.armature.soigner(q / n.fiche.coque)
