## Le même appareil sur un monde. Un vaisseau garde son radar, gêné par le relief.
## Un mécha ou un speeder a un sonar : il écoute le sol trembler, et roule plus vite qu'il n'entend.
class_name RadarSol
extends Radar

static func du_porteur(p: Porteur, f: DonneesVaisseau) -> RadarSol:
	var r := RadarSol.new()
	r.hote = p
	r.portee = maxf(f.radar_portee * reglages().au_sol, 800.0)
	r.secteur = deg_to_rad(f.radar_secteur)
	r.tour = f.radar_tour
	r.ecoute = f.radar_ecoute
	return r

static func de_machine(m: Machine) -> RadarSol:
	var r := RadarSol.new()
	r.hote = m
	r.mode = Mode.SONAR
	r.portee = m.fiche.sonar
	return r

func surface() -> Surface:
	return hote.convoi as Surface

func cibles() -> Array:
	return surface().hostiles

func allies() -> Array:
	return []

func en_panne() -> bool:
	return hote is Porteur and hote.armature.hors_service("3_radar")

func _voit(p: Vector3) -> bool:
	return surface().voit(hote.position + Vector3.UP * 6.0, p)

func cap() -> float:
	return hote.cap

func portee_reelle() -> float:
	return portee * (lerpf(0.35, 1.0, hote.armature.rendement("3_radar")) if hote is Porteur else 1.0)

func echo(e: Node3D) -> float:
	return clampf(0.6 + e.rayon / 40.0, 0.65, 1.4)

func bruit_de(e: Node3D) -> float:
	var h := e as Hostile
	var b := 1.0 if h.vit.length() > 6.0 or h.alerte > 0.0 else reglages().immobile
	return b * clampf(0.7 + h.rayon / 40.0, 0.75, 1.4) * (0.55 if h.fiche.comportement == DonneesHostile.Comportement.DRONE else 1.0) # ce qui vole ne fait pas trembler le sol

func surdite() -> float:
	if hote is Porteur:
		return lerpf(1.0, reglages().assourdi, hote.gaz)
	return lerpf(1.0, reglages().assourdi, clampf(hote.vitesse_reelle().length() / maxf(hote.fiche.vitesse, 1.0), 0.0, 1.0))

func nom_de(e: Node3D) -> String:
	return e.fiche.nom

func demi(e: Node3D) -> float:
	return e.rayon

func _eclairer(_e: Node3D, _fort: bool) -> void:
	pass

func _ecouter_les_radars() -> void:
	emetteurs.clear()
	if hote is Porteur: # les batteries antiaériennes nous cherchent au radar
		for h: Hostile in surface().hostiles:
			if h.vivant and h.fiche.antiaerien and h.position.distance_to(hote.position) < h.fiche.capteurs * 2.0:
				emetteurs.append({"pos": h.position, "fort": h.cible == hote})

func _regarder() -> void:
	super()
	if mode == Mode.SONAR: # sans faisceau, le signe de vie de l'appareil est son écoute
		faisceau = wrapf(faisceau + 0.35, 0.0, TAU)

func _perce(e: Node3D) -> bool:
	return mode == Mode.SONAR or super(e) # l'onde du sonar passe par le sol, sous les collines

func _sonder(avant: float, apres: float) -> void:
	for k in surface().camps:
		var d: float = k.pos.distance_to(hote.position)
		if d >= avant and d < apres and not k.vu:
			k.vu = true
			surface().message.emit("Camp repéré à %d" % int(d / 10.0), Jeu.ENNEMI)
	for h: Hostile in surface().hostiles: # ils l'entendent aussi
		var d := h.position.distance_to(hote.position)
		if d >= avant and d < apres and d < portee * 0.6:
			h.alerte = maxf(h.alerte, 6.0)

func _tenable(e: Node3D) -> bool:
	if mode != Mode.SONAR:
		return super(e)
	return e.position.distance_to(hote.position) < maxf(portee_reelle() * bruit_de(e) * 1.3, reglages().a_vue)

func _brouille(_e: Node3D) -> bool:
	return false

func _dire(t: String) -> void:
	surface().message.emit(t, Jeu.TEXTE_DOUX)

func _onde_visible() -> void:
	surface().effets.onde(hote.position + Vector3.UP * 8.0, minf(portee_impulsion() * 0.4, 500.0), Color("46c8ee"))
