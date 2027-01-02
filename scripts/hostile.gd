## Un ennemi au sol : motard, drone ou tourelle. Ses chiffres sont dans donnees/hostiles/.
class_name Hostile
extends Node3D

## Camps particuliers : -1 est un groupe d'attaque, les camps de bandits commencent à 0.
const FAUNE := -2
const PARIAS := -3
## Temps minimal entre deux morsures sur la même machine, même au milieu d'une meute.
const ENTRE_MORSURES := 0.4

var surface: Surface
var fiche: DonneesHostile
var vivant := true
var coque := 50.0
var rayon := 12.0
var poste := Vector3.ZERO     ## il patrouille autour
var camp := -1                ## numéro du camp, -1 pour un groupe d'attaque
var vit := Vector3.ZERO
var cap := 0.0
var cible: Node3D
var assaut := false          ## il attaque la base, pas seulement les machines
var alerte := 0.0             ## secondes pendant lesquelles il voit plus loin
var ionise := 0.0
var feu := 0.0

# à plusieurs (voir sol_partage.gd)
var distant := false          ## il vit chez un autre joueur, ici on en montre une copie
var n := 0                    ## son numéro, le même pour tous
var lieu := -1                ## base de parias qu'il occupe
var dernier := 0              ## qui l'a touché en dernier. 0 = nous
var _vers := Vector3.ZERO     ## dernière place reçue, avec sa vitesse et son âge
var _vers_vit := Vector3.ZERO
var _vers_cap := 0.0
var _age := 0.0

var _feu_dps := 0.0
var _recharge := 0.0
var coupee := 0.0 ## secondes : une charge ionique ou magnétique a fait taire son arme
var _coups := 0
var _entre := 0.0
var _reflexion := 0.0
var _verrou := 0.0            ## missile : cible accrochée à 1
var _tour := randf() * TAU
var _sens := 1.0
var _roulis := 0.0
var _eclat := 0.0
var _corps: MeshInstance3D
var _canon: Node3D
var _matiere := ShaderMaterial.new()
var _modele: LecteurVox.Modele
var meute := 0                ## numéro de la meute, 0 = aucune
var _pattes: Array[Node3D] = []
var _hanche := 0.0            ## hauteur du corps au-dessus du sol
var _pas := randf() * TAU
var _bond := 0.0              ## élan d'une morsure, de 1 à 0
var _route := PackedVector3Array() ## détour, quand un relief le bloque
var _depuis_progres := 0.0         ## secondes sans se rapprocher de sa cible
var _plus_pres := INF
var _desoeuvre := 0.0              ## secondes sans rien à attaquer
var _dort := false            ## trop loin de tout : il ne bouge plus

func installer(s: Surface, f: DonneesHostile, p: Vector3) -> void:
	surface = s
	fiche = f
	coque = f.coque
	poste = p
	cap = randf() * TAU
	_sens = 1.0 if randf() < 0.5 else -1.0
	_modele = LecteurVox.charger(f.modele)
	rayon = maxf(_modele.taille.x, _modele.taille.y) * 0.5 + 3.0
	_matiere.shader = preload("res://shaders/voxel.gdshader")
	_corps = MeshInstance3D.new()
	_corps.mesh = _modele.maillage
	_corps.material_override = _matiere
	_corps.position.y = _modele.taille.y * 0.42 if fixe() else 0.0
	add_child(_corps)
	if a_pattes():
		_monter_pattes()
	if fixe():
		_canon = Node3D.new()
		var c := MeshInstance3D.new()
		c.mesh = LecteurVox.charger(f.arme.modele, true).maillage
		c.material_override = _matiere
		c.scale = Vector3.ONE * 1.25
		_canon.add_child(c)
		_canon.position.y = _modele.taille.y
		add_child(_canon)
	position = Vector3(p.x, s.relief.hauteur(p.x, p.z) + _garde(), p.z)

func a_pattes() -> bool:
	return fiche.comportement in [DonneesHostile.Comportement.BETE, DonneesHostile.Comportement.MARCHEUR]

func est_bete() -> bool:
	return fiche.comportement == DonneesHostile.Comportement.BETE

func _monter_pattes() -> void:
	var e := fiche.echelle
	var p := LecteurVox.charger(fiche.modele_patte)
	_corps.scale = Vector3.ONE * e
	_hanche = (p.taille.y * 0.9 + _modele.taille.y * 0.42) * e
	rayon = maxf(maxf(_modele.taille.x, _modele.taille.y), _modele.taille.z * 0.6) * 0.5 * e + 3.0
	var paires := maxi(fiche.pattes / 2, 1)
	for i in paires * 2:
		var cote := 1.0 if i % 2 == 0 else -1.0
		var h := Node3D.new() # l'articulation, en haut de la patte
		var z := 0.0 if paires == 1 else lerpf(-0.30, 0.26, float(i / 2) / (paires - 1)) * _modele.taille.z
		h.position = Vector3(cote * (_modele.taille.x * (0.34 if paires < 3 else 0.42) if paires > 1 else 2.6), -_modele.taille.y * 0.24, z)
		var m := MeshInstance3D.new()
		m.mesh = p.maillage
		m.material_override = _matiere
		m.position.y = -p.taille.y * 0.52
		if paires >= 3: # araignée, scorpion : pattes écartées
			h.rotation.z = cote * 0.5
			h.scale = Vector3(1.0, 1.25, 1.0)
		h.add_child(m)
		_corps.add_child(h)
		_pattes.append(h)

func fixe() -> bool:
	return fiche.comportement == DonneesHostile.Comportement.TOURELLE

func _garde() -> float:
	match fiche.comportement:
		DonneesHostile.Comportement.TOURELLE: return 0.0
		DonneesHostile.Comportement.DRONE: return 44.0
		DonneesHostile.Comportement.BETE, DonneesHostile.Comportement.MARCHEUR: return _hanche
	return 9.0

func vitesse_reelle() -> Vector3:
	return vit

## L'ionique grille l'électronique : tourelles et drones. Le magnétique bloque les armes à feu. Une bête s'en moque.
func craint(c: DonneesArme.Coupe) -> bool:
	if fiche.arme == null:
		return false
	return fiche.comportement in ([DonneesHostile.Comportement.TOURELLE, DonneesHostile.Comportement.DRONE] if c == DonneesArme.Coupe.IONIQUE else [DonneesHostile.Comportement.MOTARD, DonneesHostile.Comportement.MARCHEUR, DonneesHostile.Comportement.TOURELLE])

func encaisser(d: float, arme: DonneesArme, ou: Vector3) -> void:
	if not vivant:
		return
	if distant: # c'est son maître qui compte
		Reseau.sol.frapper_hostile(self, d, arme, ou)
		_eclat = minf(_eclat + 0.25 + d / fiche.coque, 1.0)
		surface.effets.etincelles(ou, Color("f5ad38"), 3, 50.0)
		surface.touche_confirmee = 0.18
		return
	dernier = Reseau.sol.frappeur
	alerte = 12.0
	surface.alerter(self)
	coque -= d * arme.contre_coque
	_eclat = minf(_eclat + 0.25 + d / fiche.coque, 1.0)
	if arme.ionisation > 0.0:
		ionise = maxf(ionise, arme.ionisation)
	if arme.coupure > 0.0 and craint(arme.coupe):
		coupee = maxf(coupee, arme.coupure)
		surface.effets.arc(ou, position + Effets._hasard() * rayon, arme.couleur, 1.4)
	if arme.brulure > 0.0:
		feu = 3.0
		_feu_dps = maxf(_feu_dps, arme.brulure)
	surface.effets.etincelles(ou, Color("f5ad38"), 3, 50.0)
	if dernier == 0:
		surface.touche_confirmee = 0.18
	if coque <= 0.0:
		_mourir()

func _mourir() -> void:
	vivant = false
	if a_pattes(): # pas d'explosion pour un être vivant : il se défait en morceaux
		for i in 16:
			surface.effets.cube(position + Effets._hasard() * rayon * 0.5, vit * 0.3 + Effets._hasard() * 34.0 + Vector3.UP * 30.0, _modele.couleurs[randi() % _modele.couleurs.size()], 0.9, randf_range(1.6, 3.4))
		Sons.jouer_ici("morsure", position, 0.7)
	else:
		surface.effets.explosion(position + Vector3.UP * 5.0, rayon * 1.3, _modele.couleurs, vit * 0.6)
	surface.hostile_detruit(self)
	queue_free()

## Octets qui décrivent un ennemi à chaque battement.
const OCTETS := 24

func ecrire(f: StreamPeerBuffer) -> void:
	f.put_u16(n)
	for x in [position.x, position.y, position.z]:
		f.put_float(x)
	for x in [vit.x, vit.y, vit.z, cap]:
		f.put_half(x)
	f.put_u8(ceili(clampf(coque / fiche.coque, 0.0, 1.0) * 255.0))
	f.put_u8(int(cible != null) | int(ionise > 0.0) << 1 | int(feu > 0.0) << 2 | int(coupee > 0.0) << 3 | int(_bond > 0.5) << 4 | int(alerte > 0.0) << 5)

func lire_etat(e: int) -> void:
	alerte = 1.0 if e & 33 else 0.0
	ionise = 0.6 if e & 2 else 0.0
	feu = 0.6 if e & 4 else 0.0
	coupee = 0.6 if e & 8 else 0.0
	if e & 16 and _bond <= 0.0:
		_bond = 1.0

func rejoindre(p: Vector3, v: Vector3, c: float) -> void:
	if p.distance_to(_vers) > 400.0:
		position = p
	_vers = p
	_vers_vit = v
	_vers_cap = c
	_age = 0.0

## Son maître est parti : il vit maintenant ici, là où il en était.
func prendre_la_main() -> void:
	distant = false
	dernier = 0
	vit = _vers_vit
	cap = _vers_cap
	_reflexion = randf() * 0.4

## La copie glisse vers la dernière place connue, et vise comme le ferait l'original.
func _suivre_de_loin(delta: float) -> void:
	_age += delta
	var but := _vers + _vers_vit * minf(_age, 0.4)
	position = position.lerp(but, 1.0 - exp(-14.0 * delta))
	vit = _vers_vit if _age < 0.6 else Vector3.ZERO
	var ecart := angle_difference(cap, _vers_cap)
	cap = wrapf(cap + ecart * (1.0 - exp(-10.0 * delta)), -PI, PI)
	visible = surface.camera.global_position.distance_to(position) < 2600.0
	if not fixe():
		rotation = Vector3(0, cap, 0)
		var vole := fiche.comportement == DonneesHostile.Comportement.DRONE
		_roulis = lerpf(_roulis, clampf(ecart * 0.9, -0.7, 0.7), 1.0 - exp(-6.0 * delta))
		_corps.rotation = Vector3(-0.18 if vole and vit.length() > 30.0 else 0.0, 0, _roulis)
		_matiere.set_shader_parameter("poussee", clampf(vit.length() / fiche.vitesse, 0.3, 1.2))
		if not vole and visible and randf() < delta * vit.length() * 0.22:
			surface.effets.cube(Vector3(position.x, surface.relief.hauteur(position.x, position.z) + 2.0, position.z) - vit.normalized() * 14.0, Vector3(randf() - 0.5, 0.7, randf() - 0.5) * 30.0, surface.trajet.sol_3, 0.8, randf_range(1.4, 3.2))
	elif alerte > 0.0:
		var c: Node3D = surface.cible_en_vol(position, fiche.capteurs * 1.4) if fiche.antiaerien else surface.cible_proche(position, fiche.capteurs * 2.2, false)
		if c:
			var d := (TirsSol.centre_de(c) - _canon.global_position).normalized()
			_canon.global_basis = _canon.global_basis.orthonormalized().slerp(Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.98 else Vector3.RIGHT), 1.0 - exp(-3.0 * delta)).orthonormalized()
	if feu > 0.0 and randf() < delta * 30.0:
		surface.effets.cube(position + Effets._hasard() * rayon * 0.6, vit * 0.4 + Vector3.UP * 20.0, [Color("ffe795"), Color("f5ad38"), Color("d9731f")][randi() % 3], 0.6, 2.8)
	if a_pattes():
		_bond = maxf(_bond - delta * 3.5, 0.0)
		_animer(delta)
	_eclat = maxf(_eclat - delta * 4.0, 0.0)
	_matiere.set_shader_parameter("eclat", _eclat)
	_matiere.set_shader_parameter("degats", clampf(1.0 - coque / fiche.coque, 0.0, 1.0) * 0.8)

func _process(delta: float) -> void:
	if not vivant or surface.en_transit and not Reseau.sol.partage():
		return
	delta = minf(delta, 0.05)
	if distant:
		_suivre_de_loin(delta)
		return
	_etats(delta)
	if not vivant:
		return
	if ionise > 0.0:
		delta *= 0.4
	alerte = maxf(alerte - delta, 0.0)
	_reflexion -= delta
	if _reflexion <= 0.0:
		_reflexion = 0.4
		_dort = camp < -1 and surface.machine_proche(position, 1500.0) == null and alerte <= 0.0 and not fiche.antiaerien
		if _dort:
			_reflexion = 1.5
			visible = surface.camera.global_position.distance_to(position) < 2600.0
			return
		visible = true
		var avant := cible
		if fiche.antiaerien:
			cible = surface.cible_en_vol(position, fiche.capteurs * (1.4 if alerte > 0.0 else 1.0))
		else:
			cible = surface.cible_proche(position, fiche.capteurs * (2.2 if alerte > 0.0 else 1.0), camp == -1)
		if cible and camp == PARIAS and alerte <= 0.0 and not surface.voit(position + Vector3.UP * 12.0, TirsSol.centre_de(cible)): # un mur suffit à se cacher
			cible = null
		if camp == -1:
			_mener_l_assaut()
			if not vivant:
				return
		if cible is Giravion and cible.en_vol() and est_bete(): # hors de portée
			cible = null
		if cible and est_bete() and not surface.peut_chasser(self):
			cible = null
		if cible and avant == null and fiche.cri != "" and a_pattes():
			Sons.jouer_ici(fiche.cri, position, 0.7)
		if randf() < 0.08:
			_sens = -_sens
	if _dort:
		return
	if not fixe():
		_se_deplacer(delta)
	if est_bete():
		_mordre(delta)
	else:
		_combattre(delta)
	if a_pattes():
		_animer(delta)
	_eclat = maxf(_eclat - delta * 4.0, 0.0)
	_matiere.set_shader_parameter("eclat", _eclat)
	_matiere.set_shader_parameter("degats", clampf(1.0 - coque / fiche.coque, 0.0, 1.0) * 0.8)

## Un groupe d'attaque a un but : atteindre sa cible, même s'il faut contourner une falaise, et repartir quand il n'y a plus rien.
const SANS_BUT := 25.0
const SANS_PROGRES := 5.0
func _mener_l_assaut() -> void:
	if cible == null and assaut: # la base est plus loin que ce qu'il voit : il sait où elle est
		var b := surface.batiment_proche(position)
		if b:
			cible = b
	if cible == null:
		_route.clear()
		_desoeuvre += 0.4
		if _desoeuvre > SANS_BUT:
			_repartir()
		return
	_desoeuvre = 0.0
	var loin := Machine._plat(cible.position - position).length()
	if loin < fiche.distance + 90.0 or loin < _plus_pres - 15.0:
		_plus_pres = loin
		_depuis_progres = 0.0
		if loin < fiche.distance + 90.0:
			_plus_pres = INF
			_route.clear()
		return
	_depuis_progres += 0.4
	if _depuis_progres < SANS_PROGRES or fiche.comportement == DonneesHostile.Comportement.DRONE:
		return
	_depuis_progres = 0.0
	_plus_pres = INF
	if _route.is_empty():
		_route = surface.relief.chemin(position, cible.position)
		if _route.size() > 2:
			return
	# même en contournant, il n'y arrive pas : il reprend son élan ailleurs, hors de vue
	_route.clear()
	if surface.camera.global_position.distance_to(position) > 260.0 or not surface.camera.is_position_in_frustum(position):
		var p := surface.place_d_assaut(cible.position)
		if p != Vector3.INF:
			position = Vector3(p.x, surface.relief.hauteur(p.x, p.z) + _garde(), p.z)
			vit = Vector3.ZERO

## Il s'en va, et disparaît une fois hors de vue.
func _repartir() -> void:
	poste = position + Machine._plat(position - surface.camera.global_position).normalized() * 400.0
	if surface.camera.global_position.distance_to(position) > 900.0 or _desoeuvre > SANS_BUT * 2.5:
		vivant = false
		surface.hostile_reparti(self)
		queue_free()

func _etats(delta: float) -> void:
	if ionise > 0.0:
		ionise -= delta
		if randf() < delta * 10.0:
			surface.effets.arc(position + Effets._hasard() * rayon, position + Effets._hasard() * rayon, Color("9d78f2"), 0.7)
	if feu > 0.0:
		feu -= delta
		coque -= _feu_dps * delta
		if randf() < delta * 30.0:
			surface.effets.cube(position + Effets._hasard() * rayon * 0.6, vit * 0.4 + Vector3.UP * 20.0, [Color("ffe795"), Color("f5ad38"), Color("d9731f")][randi() % 3], 0.6, 2.8)
		if feu <= 0.0:
			_feu_dps = 0.0
		if coque <= 0.0:
			_mourir()

func _se_deplacer(delta: float) -> void:
	var vise: Vector3
	var vmax := fiche.vitesse
	if cible:
		# il tourne autour de sa cible, en visant là où elle sera
		_tour += _sens * delta * (0.9 if vit.length() > 40.0 else 0.5)
		var future: Vector3 = cible.position + cible.vitesse_reelle() * 0.7
		vise = future + Vector3(sin(_tour), 0, cos(_tour)) * fiche.distance
		if est_bete(): # la meute arrive de plusieurs côtés, puis se jette dessus
			var loin := Machine._plat(cible.position - position).length()
			vise = cible.position + cible.vitesse_reelle() * 0.35 + Vector3(sin(_tour), 0, cos(_tour)) * clampf(loin * 0.4 - 20.0, 0.0, 70.0)
		if fiche.peureux and coque < fiche.coque * 0.35:
			vise = position + Machine._plat(position - cible.position).normalized() * 200.0
	else:
		_tour += delta * 0.35 * _sens
		vise = poste + Vector3(sin(_tour), 0, cos(_tour)) * 95.0
		vmax *= 0.3
	if not _route.is_empty(): # il suit son détour, d'un point à l'autre
		while _route.size() > 1 and Machine._plat(_route[0] - position).length() < 45.0:
			_route.remove_at(0)
		if _route.size() <= 1:
			_route.clear()
		else:
			vise = _route[0]
			vmax *= 0.7
	var d := Machine._plat(vise - position)
	var veut := d.normalized() * minf(vmax, d.length() * 1.6 + 8.0)
	if not _route.is_empty():
		veut = d.normalized() * vmax
	for h in surface.hostiles: # ils ne se rentrent pas dedans
		if h != self:
			var e := Machine._plat(position - h.position)
			if e.length() < 34.0 and e.length() > 0.1:
				veut += e.normalized() * (34.0 - e.length()) * 5.0
	var rel := surface.relief
	var vole := fiche.comportement == DonneesHostile.Comportement.DRONE
	if not vole and vit.length() > 5.0: # une falaise devant : il la longe
		var q := position + vit.normalized() * (18.0 + vit.length() * 0.25)
		if rel.hauteur(q.x, q.z) - rel.hauteur(position.x, position.z) > 34.0:
			veut = vit.rotated(Vector3.UP, 1.2 * _sens).normalized() * vmax * 0.6
	vit = vit.move_toward(veut, (170.0 if not vole else 90.0) * delta)
	var ancienne := position
	position += vit * delta
	var nez := position + vit.normalized() * (9.0 + rayon * 0.4)
	var monte := rel.hauteur(position.x, position.z) - rel.hauteur(ancienne.x, ancienne.z)
	var facade := monte > ancienne.distance_to(position) * 1.5 + 0.3 and rel.dans_un_poste(position)
	if not vole and (facade or rel.hauteur(nez.x, nez.z) - rel.hauteur(ancienne.x, ancienne.z) > 34.0): # un mur
		position = ancienne
		vit = vit.rotated(Vector3.UP, 1.9 * _sens) * 0.6
		if randf() < 0.1:
			_sens = -_sens
	position.x = clampf(position.x, -rel.zone.x + 40.0, rel.zone.x - 40.0)
	position.z = clampf(position.z, -rel.zone.y + 40.0, rel.zone.y - 40.0)
	var ici := rel.hauteur(position.x, position.z)
	var av := position + vit * 0.14
	var y := maxf(ici, rel.hauteur(av.x, av.z)) + _garde()
	position.y = maxf(lerpf(position.y, y, 1.0 - exp(-(13.0 if y > position.y else 5.0) * delta)), ici + 3.0)
	var voulu := atan2(-vit.x, -vit.z) if vit.length() > 25.0 or cible == null else atan2(position.x - cible.position.x, position.z - cible.position.z)
	if vole and cible:
		voulu = atan2(position.x - cible.position.x, position.z - cible.position.z)
	var ecart := angle_difference(cap, voulu)
	cap = wrapf(cap + clampf(ecart * 5.0, -3.4, 3.4) * delta, -PI, PI)
	_roulis = lerpf(_roulis, clampf(ecart * 0.9, -0.7, 0.7), 1.0 - exp(-6.0 * delta))
	rotation = Vector3(0, cap, 0)
	_corps.rotation = Vector3(-0.18 if vole and vit.length() > 30.0 else 0.0, 0, _roulis)
	_matiere.set_shader_parameter("poussee", clampf(vit.length() / fiche.vitesse, 0.3, 1.2))
	if not vole and randf() < delta * vit.length() * 0.22:
		surface.effets.cube(Vector3(position.x, ici + 2.0, position.z) - vit.normalized() * 14.0, Vector3(randf() - 0.5, 0.7, randf() - 0.5) * 30.0, surface.trajet.sol_3, 0.8, randf_range(1.4, 3.2))

func _mordre(delta: float) -> void:
	_recharge -= delta
	_bond = maxf(_bond - delta * 3.5, 0.0)
	if cible == null or not is_instance_valid(cible) or not cible.vivant or _recharge > 0.0:
		return
	var d := Machine._plat(cible.position - position)
	if d.length() > TirsSol.rayon_de(cible) + rayon + 10.0 or absf(TirsSol.centre_de(cible).y - position.y) > (32.0 if cible is Giravion else 60.0):
		return
	if surface.temps - float(cible.get_meta("mordue", -9.0)) < ENTRE_MORSURES: # une seule bête à la fois : les autres attendent leur tour
		return
	cible.set_meta("mordue", surface.temps)
	_recharge = fiche.cadence_morsure * randf_range(0.85, 1.2)
	_bond = 1.0
	if cible is Batiment:
		cible.blesser(fiche.morsure)
	else:
		cible.blesser(fiche.morsure, cible.position + Vector3.UP * 12.0)
	surface.effets.etincelles(cible.position + Vector3.UP * 14.0 - d.normalized() * 8.0, Color("ffe795"), 5, 60.0, 0.3, 1.8)
	Sons.jouer_ici("morsure", position, 0.8)

func _animer(delta: float) -> void:
	var v := vit.length()
	_pas += delta * (2.0 + v * 0.16 / fiche.echelle)
	var amp := clampf(v / 70.0, 0.0, 1.0) * (0.75 if fiche.pattes < 6 else 0.45)
	for i in _pattes.size():
		_pattes[i].rotation.x = sin(_pas + (0.0 if (i / 2 + i) % 2 == 0 else PI) + (i / 2) * 0.35) * amp
	_corps.position = Vector3(0, absf(sin(_pas)) * amp * 1.6 + sin(_bond * PI) * 7.0, -sin(_bond * PI) * 12.0)
	_corps.rotation.x = sin(_bond * PI) * 0.35

var _vu: Node3D
var _vit_vue := Vector3.ZERO ## sa course, vue avec un temps de retard : un virage serré le trompe
func _combattre(delta: float) -> void:
	_recharge -= delta
	if coupee > 0.0:
		coupee -= delta
		_coups = 0
		_verrou = 0.0
		if randf() < delta * 8.0:
			surface.effets.etincelles(position + Vector3.UP * 8.0, Color("b4f7f5"), 1, 26.0, 0.25, 1.4)
		return
	if cible == null or not is_instance_valid(cible) or not cible.vivant:
		_coups = 0
		_verrou = 0.0
		return
	var arme := fiche.arme
	var bouche := position + Vector3.UP * (_modele.taille.y + 5.0 if fixe() else 3.0)
	if fiche.peureux and coque < fiche.coque * 0.35:
		return
	var but := TirsSol.centre_de(cible)
	var dist := bouche.distance_to(but)
	_vit_vue = cible.vitesse_reelle() if not is_same(_vu, cible) else _vit_vue.lerp(cible.vitesse_reelle(), 1.0 - exp(-delta / Balistique.reglages().retard))
	_vu = cible
	var point := Surface.anticiper(bouche, but, _vit_vue, arme)
	var dir := (point - bouche).normalized()
	if fixe():
		var base := Basis.looking_at(dir, Vector3.UP)
		_canon.global_basis = _canon.global_basis.slerp(base, 1.0 - exp(-3.0 * delta)).orthonormalized()
		if -_canon.global_basis.z.dot(dir) < 0.97:
			return
	if dist > arme.portee:
		_verrou = 0.0
		return
	if arme.verrouillage > 0.0: # il doit garder sa cible en vue le temps d'accrocher
		if _recharge <= 0.0:
			_verrou = clampf(_verrou + (delta / arme.verrouillage if surface.voit(bouche, but) else -delta), 0.0, 1.0)
		if _verrou < 1.0 and _coups <= 0:
			return
	if _coups > 0:
		_entre -= delta
		if _entre > 0.0:
			return
	elif _recharge > 0.0 or not surface.voit(bouche, but):
		return
	else:
		_recharge = arme.cadence * randf_range(0.9, 1.3)
		_coups = arme.rafale
	_coups -= 1
	_verrou = 0.0
	_entre = 0.11
	surface.tirs.tirer(arme, bouche + dir * 12.0, dir, 1, 1.0, cible, Vector3.ZERO, 1.0, self)
	surface.effets.etincelles(bouche + dir * 14.0, arme.couleur, 2, 26.0, 0.12, 1.6)
	Sons.jouer_ici(arme.son, bouche, 0.45)
