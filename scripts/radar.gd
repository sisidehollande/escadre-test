## Le radar d'un vaisseau. Un faisceau balaie l'espace : un contact n'est rafraîchi que quand il passe dessus.
## Trois façons de chercher : la veille (radar allumé, tout le monde l'entend), l'écoute (silencieuse, elle suit la chaleur des moteurs)
## et l'impulsion (un grand coup de sonar). Puis on verrouille une cible, et le faisceau ne la quitte plus.
## Au sol, voir radar_sol.gd.
class_name Radar
extends RefCounted

enum Mode { VEILLE, ECOUTE, SONAR }
enum Source { RADAR, ECOUTE, VUE, LIAISON }
const NOMS := ["Radar", "Écoute", "Sonar"]

class Contact:
	var noeud: Node3D
	var pos := Vector3.ZERO     ## là où il a été vu pour la dernière fois
	var vit := Vector3.ZERO
	var age := 0.0              ## depuis combien de secondes
	var source := Source.RADAR
	var flou := 0.0             ## erreur sur la distance, en unités
	var identifie := false

static var _reglages: DonneesRadar

var hote: Node3D
var mode := Mode.VEILLE
var portee := 1500.0
var secteur := TAU           ## largeur balayée, en radians
var tour := 2.0              ## secondes par balayage
var ecoute := 1.0
var faisceau := 0.0          ## angle du faisceau par rapport au nez, positif à droite
var contacts := {}           ## nœud -> Contact
var verrou: Node3D
var part_verrou := 0.0       ## 1 = verrouillé
var onde := -1.0             ## rayon du front de l'impulsion, -1 = aucune
var recharge := 0.0          ## secondes avant la prochaine
var trahi := 0.0             ## secondes pendant lesquelles on reste très visible
var sonde := 0.0             ## rayon exploré par la dernière impulsion
var t_sonde := 0.0
var emetteurs: Array[Dictionary] = [] ## radars ennemis entendus : {pos, fort}
var _sens := 1.0
var _pas := 0.0
var _perdu := 0.0
var _t_vue := 0.0
var _voit_cible := true

static func reglages() -> DonneesRadar:
	if _reglages == null:
		_reglages = load("res://donnees/radar.tres")
	return _reglages

static func de(v: Vaisseau) -> Radar:
	var r := Radar.new()
	r.hote = v
	r.portee = v.fiche.radar_portee
	r.secteur = deg_to_rad(v.fiche.radar_secteur)
	r.tour = v.fiche.radar_tour
	r.ecoute = v.fiche.radar_ecoute
	r.faisceau = -r.secteur * 0.5
	return r

# ------------------------------------------------------------------ ce que le lieu change (redéfini au sol)
func _partie() -> Partie:
	return hote.partie

func cibles() -> Array:
	return _partie().flottes[1]

## Ceux qui partagent leur radar avec nous.
func allies() -> Array:
	return _partie().amis + _partie().flottes[0].filter(func(v: Vaisseau) -> bool: return v != hote)

func en_panne() -> bool:
	return hote.armature.hors_service("3_radar") or _partie().radars_brouilles()

func _voit(p: Vector3) -> bool:
	return _partie().voit(hote.position, p)

func cap() -> float:
	return hote.cap

func portee_reelle() -> float:
	return portee * lerpf(0.35, 1.0, hote.armature.rendement("3_radar")) * (0.6 if hote.dans_nebuleuse else 1.0)

## Ce que cette cible renvoie : sa taille, et son flanc bien plus que son nez.
func echo(e: Node3D) -> float:
	var v := e as Vaisseau
	var d := (v.position - hote.position).normalized()
	var flanc := absf(v.avant().cross(d).length())
	return clampf(0.55 + v.demi_long / 70.0, 0.6, 1.7) * lerpf(0.75, 1.15, flanc) * (0.15 if v.furtif else 1.0) * (0.55 if v.dans_nebuleuse else 1.0)

## Ce que l'écoute entend : ses moteurs, et son radar.
func bruit_de(e: Node3D) -> float:
	var v := e as Vaisseau
	var b := 0.25 + 0.75 * clampf(v._poussee, 0.0, 2.0)
	if v.emet_radar():
		b = maxf(b, reglages().emission)
	return b * clampf(0.7 + v.demi_long / 110.0, 0.75, 1.5) * (0.3 if v.furtif else 1.0)

func surdite() -> float:
	return lerpf(1.0, reglages().assourdi, clampf(hote.effort, 0.0, 1.0))

static func centre(e: Node3D) -> Vector3:
	return TirsSol.centre_de(e) if e is Hostile else e.position

func nom_de(e: Node3D) -> String:
	var v := e as Vaisseau
	return Reseau.pseudo_de(v.jumeau.peer) if v.jumeau and not v.jumeau.pnj else v.fiche.nom

func demi(e: Node3D) -> float:
	return (e as Vaisseau).demi_long

func _eclairer(e: Node3D, fort: bool) -> void:
	var v := e as Vaisseau
	if fort:
		v.eclairer()
	elif v.jumeau and not v.jumeau.pnj:
		Reseau.eclairer(v, false)

func _ecouter_les_radars() -> void:
	emetteurs.clear()
	for e: Vaisseau in _partie().flottes[1]:
		if not e.vivant:
			continue
		var d := e.position.distance_to(hote.position)
		if e.jumeau and not e.jumeau.pnj:
			var t: Array = hote.veilles.get(e.jumeau.peer, [0.0, false]) # il nous a prévenus lui-même
			if t[0] > _partie().temps - 1.6:
				emetteurs.append({"pos": e.position, "fort": t[1]})
		elif e.emet_radar() and not e.pacifique and d < e.fiche.capteurs * 2.2:
			emetteurs.append({"pos": e.position, "fort": e.cible == hote})

func _sonder(_avant: float, _apres: float) -> void:
	pass # les minerais des astéroïdes : voir SurcoucheAventure._scanner

# ------------------------------------------------------------------ boucle
func avancer(delta: float) -> void:
	recharge = maxf(recharge - delta, 0.0)
	trahi = maxf(trahi - delta, 0.0)
	t_sonde = maxf(t_sonde - delta, 0.0)
	for n: Variant in contacts.keys():
		if not is_instance_valid(n) or not n.vivant:
			contacts.erase(n)
			continue
		var c: Contact = contacts[n]
		c.age += delta
		if c.age > memoire(c):
			contacts.erase(n)
	if verrou and (not is_instance_valid(verrou) or not verrou.vivant):
		_lacher("")
	if en_panne():
		emetteurs.clear()
		contacts.clear()
		_lacher("Radar en panne")
		return
	if mode == Mode.VEILLE:
		_balayer(delta)
	_propager(delta)
	_pas -= delta
	if _pas <= 0.0:
		_pas = 0.35
		_regarder()
		_ecouter_les_radars()
	_suivre(delta)

func memoire(c: Contact) -> float:
	return 1.2 if c.source == Source.VUE else maxf(tour * 2.4, 3.2)

func azimut(p: Vector3) -> float:
	var d := p - hote.position
	return -angle_difference(cap(), atan2(-d.x, -d.z))

func _balayer(delta: float) -> void:
	var avant := faisceau
	var pas := secteur / maxf(tour, 0.2) * delta
	if secteur > 6.2:
		faisceau = wrapf(faisceau + pas, -PI, PI)
	else:
		faisceau += pas * _sens
		if absf(faisceau) > secteur * 0.5:
			faisceau = clampf(faisceau, -secteur * 0.5, secteur * 0.5)
			_sens = -_sens
	var loin := portee_reelle()
	for e: Node3D in cibles():
		if not is_instance_valid(e) or not e.vivant:
			continue
		var az := azimut(e.position)
		var dessus := wrapf(az - avant, 0.0, TAU) <= pas + 0.001 if secteur > 6.2 else az >= minf(avant, faisceau) - 0.01 and az <= maxf(avant, faisceau) + 0.01
		if dessus and e.position.distance_to(hote.position) < loin * echo(e) and _voit(centre(e)):
			_noter(e, Source.RADAR, 0.0)
			_eclairer(e, false)

func _noter(e: Node3D, source: int, flou: float) -> Contact:
	var c: Contact = contacts.get(e)
	if c == null:
		c = Contact.new()
		c.noeud = e
		contacts[e] = c
		if source != Source.VUE and hote.conduit:
			Sons.jouer("verrou", 0.22)
	elif c.age < 0.5 and c.flou < flou: # on vient d'avoir mieux
		return c
	var d := e.position - hote.position
	c.pos = centre(e) + d.normalized() * randf_range(-flou, flou)
	c.vit = Autodirecteur.vitesse_de(e)
	c.age = 0.0
	c.source = source as Source
	c.flou = flou
	c.identifie = c.identifie or source in [Source.VUE, Source.LIAISON] or d.length() < portee_reelle() * 0.6 and source == Source.RADAR
	return c

## Les yeux, l'écoute et les alliés, trois fois par seconde.
func _regarder() -> void:
	var r := reglages()
	var entend := portee_reelle() * r.ecoute * ecoute * surdite() if mode != Mode.VEILLE else 0.0
	var amis := allies()
	for e: Node3D in cibles():
		if not is_instance_valid(e) or not e.vivant:
			continue
		var d := e.position.distance_to(hote.position) - demi(e)
		if d < r.a_vue * (0.35 if e.get("furtif") else 1.0) and _voit(centre(e)):
			_noter(e, Source.VUE, 0.0)
		elif d < entend * bruit_de(e): # le bruit ne traverse pas les roches, mais il les contourne
			_noter(e, Source.ECOUTE, d * r.erreur * (1.0 if _voit(centre(e)) else 2.0))
		else:
			for a: Node3D in amis:
				if is_instance_valid(a) and a.vivant and a.position.distance_to(e.position) < a.fiche.radar_portee * 0.8 * echo(e):
					_noter(e, Source.LIAISON, 0.0)
					break

func _propager(delta: float) -> void:
	if onde < 0.0:
		return
	var r := reglages()
	var avant := onde
	onde += r.impulsion_vitesse * delta
	sonde = onde
	for e: Node3D in cibles():
		if is_instance_valid(e) and e.vivant:
			var d := e.position.distance_to(hote.position)
			if d >= avant and d < onde and d < portee_impulsion() * minf(echo(e) * 1.6, 1.0) and _perce(e):
				_noter(e, Source.RADAR, 0.0).identifie = true
				Sons.jouer("sonar", 0.35 * (1.0 - 0.6 * d / portee_impulsion()))
	_sonder(avant, onde)
	if onde > portee_impulsion():
		onde = -1.0

func _perce(e: Node3D) -> bool:
	return _voit(centre(e))

func portee_impulsion() -> float:
	return portee_reelle() * reglages().impulsion_portee

# ------------------------------------------------------------------ verrouillage
## Renvoie la cible tenue par le radar, ou null.
func tenue() -> Node3D:
	return verrou if verrou and is_instance_valid(verrou) and part_verrou >= 1.0 else null

func _suivre(delta: float) -> void:
	if verrou == null:
		return
	_t_vue -= delta
	if _t_vue <= 0.0:
		_t_vue = 0.15
		_voit_cible = _tenable(verrou)
	if _voit_cible:
		_perdu = maxf(_perdu - delta * 2.0, 0.0)
		var avant := part_verrou
		part_verrou = minf(part_verrou + delta / reglages().temps, 1.0)
		_noter(verrou, Source.RADAR, 0.0).identifie = true
		if part_verrou >= 1.0:
			_eclairer(verrou, true)
			if avant < 1.0 and hote.conduit:
				Sons.jouer("verrou", 0.9)
	else:
		_perdu += delta
		if _perdu > reglages().perte or part_verrou < 1.0 and _perdu > 0.6:
			_lacher("Cible perdue")

func _tenable(e: Node3D) -> bool:
	var d := e.position.distance_to(hote.position)
	if d > portee_reelle() * echo(e) * 1.2 or secteur < 6.2 and absf(azimut(e.position)) > secteur * 0.5 + 0.35:
		return false
	return _voit(centre(e)) and not _brouille(e)

## Des paillettes tout près d'elle noient son écho.
func _brouille(e: Node3D) -> bool:
	return _partie().projectiles.leurres.actifs.any(func(l: Leurres.Leurre) -> bool: return l.genre == Leurres.Genre.PAILLETTES and l.porteur != hote and l.pos.distance_to(e.position) < 110.0)

func _lacher(pourquoi: String) -> void:
	if verrou == null:
		return
	verrou = null
	part_verrou = 0.0
	_perdu = 0.0
	if pourquoi != "" and hote.conduit:
		_dire(pourquoi)
		Sons.jouer("refus", 0.4)

func _dire(t: String) -> void:
	_partie().message.emit(t, Jeu.TEXTE_DOUX)

## Prend le contact le plus près du viseur. Sur la cible déjà tenue : la lâche. Renvoie faux s'il n'y a rien à prendre.
func cibler(oeil: Vector3, dir: Vector3) -> bool:
	if en_panne():
		return false
	var mieux: Node3D = null
	var ecart := deg_to_rad(reglages().cone)
	for n: Node3D in contacts:
		var x: Contact = contacts[n]
		var vu: bool = centre(n).distance_to(hote.position) < reglages().a_vue # de près, on vise le vaisseau que l'on voit ; de loin, sa marque
		var vers: Vector3 = (centre(n) if vu else x.pos + x.vit * x.age) - oeil
		var a := maxf(dir.angle_to(vers) - atan2(demi(n), vers.length()), 0.0)
		if a < ecart:
			ecart = a
			mieux = n
	if verrou and (mieux == verrou or mieux == null):
		_lacher("")
		return true
	if mieux == null: # rien sous le viseur : le plus proche
		for n: Node3D in contacts:
			if secteur > 6.2 or absf(azimut(n.position)) < secteur * 0.5:
				if mieux == null or n.position.distance_to(hote.position) < mieux.position.distance_to(hote.position):
					mieux = n
	if mieux == null:
		return false
	if mode == Mode.ECOUTE: # l'écoute ne suffit pas pour tenir une cible
		mode = Mode.VEILLE
	verrou = mieux
	part_verrou = 0.0
	_perdu = 0.0
	_t_vue = 0.0
	return true

## Radar allumé, ou écoute silencieuse.
func changer_de_mode() -> bool:
	if en_panne() or mode == Mode.SONAR:
		return false
	mode = Mode.ECOUTE if mode == Mode.VEILLE else Mode.VEILLE
	if mode == Mode.ECOUTE:
		_lacher("")
	return true

func emettre() -> bool:
	if en_panne() or recharge > 0.0:
		return false
	onde = 0.0
	recharge = reglages().impulsion_recharge
	trahi = reglages().impulsion_trahit
	t_sonde = reglages().impulsion_marque
	Sons.jouer("sonar", 1.0)
	_onde_visible()
	return true

func _onde_visible() -> void:
	_partie().effets.onde(hote.position, portee_impulsion() * 0.35, Color("46c8ee"))

# ------------------------------------------------------------------ pour les autres
func connait(e: Node3D) -> bool:
	return contacts.has(e)

## De combien ce vaisseau se fait remarquer : 1 = normal.
static func signature(v: Vaisseau) -> float:
	var r := reglages()
	var s := r.discret + r.moteur * clampf(v._poussee, 0.0, 1.8)
	if v.radar:
		s += r.radar if v.radar.mode == Mode.VEILLE else 0.0
		s += r.impulsion if v.radar.trahi > 0.0 else 0.0
	return s
