## Ordres de la roue au sol : ce que font les autres machines, et le vaisseau, pendant que tu en conduis une.
## Chaque machine garde sa consigne dans sa métadonnée « consigne » : {id, ...}. Sans consigne, elle fait ce qu'elle faisait.
class_name ConsignesSol
extends RefCounted

const NOMS := {"attaquer": "Attaquer", "chasser": "Attaque libre", "escorter": "Me suivre", "tenir": "Tenir ici", "miner": "Miner", "explorer": "Explorer", "rentrer": "Au vaisseau", "appeler": "Appeler le vaisseau"}
const PORTEE_CHASSE := 1100.0
const RAYON_EXPLORATION := 800.0
## Sous cette part d'énergie, une machine abandonne et va se recharger au vaisseau.
const ENERGIE_MINI := 0.2

var s: Surface
var _t := 0.0

func _init(surface: Surface) -> void:
	s = surface

# ------------------------------------------------------------------ ce que la roue demande
func _moi() -> Machine:
	return s.commandes.conduite

func groupes() -> Array:
	var l := []
	var moi := _moi()
	if s.en_transit or s.fini or moi == null:
		return l
	var autres: Array = s.machines.filter(func(m: Machine) -> bool: return m != moi and m.vivant and m != s.porteur)
	if not autres.is_empty():
		l.append({"nom": "Toutes les machines" if autres.size() > 1 else nom(autres[0]), "qui": autres})
	if autres.size() > 1:
		for m: Machine in autres:
			l.append({"nom": nom(m), "qui": [m]})
	if s.porteur and s.porteur != moi and s.porteur.pilote:
		l.append({"nom": s.porteur.fiche.nom, "qui": [s.porteur]})
	return l

static func nom(m: Machine) -> String:
	return m.fiche.nom if m is Porteur or not m is Mecha else "%s (%s)" % [m.fiche.nom, m.pilote]

func ordres(qui: Array) -> Array:
	var h := _cible()
	var g := _gisement()
	var vaisseau: bool = qui.size() == 1 and qui[0] == s.porteur
	var l := []
	for id: String in NOMS:
		var o := {"id": id, "nom": NOMS[id], "detail": "", "non": ""}
		match id:
			"attaquer":
				if h == null:
					o.non = "Aucun ennemi en vue"
				else:
					o.detail = "%s, à %d" % [h.fiche.nom, int(h.position.distance_to(_moi().position) / 10.0)]
			"chasser": o.detail = "Elles cherchent l'ennemi et reviennent" if not vaisseau else "Il couvre la zone avec ses lasers"
			"tenir": o.detail = "Là où tu vises"
			"miner":
				if not qui.any(func(m: Machine) -> bool: return m is Mecha and m.fiche.minage > 0.0):
					o.non = "Aucun mécha dans ce groupe"
				elif g.is_empty():
					o.non = "Aucun minerai repéré : cherche au sonar"
				else:
					o.detail = "Filon" if g.filon else "Gisement"
			"explorer":
				if not qui.any(_sonar):
					o.non = "Il faut un sonar"
				else:
					o.detail = "Elles sondent les environs"
			"rentrer":
				if vaisseau or s.porteur == null:
					o.non = "C'est lui, le vaisseau" if vaisseau else "Pas de vaisseau"
				else:
					o.detail = "Recharger et attendre là"
			"appeler":
				if s.porteur == null or s.porteur == _moi():
					o.non = "Tu es déjà dedans"
				elif s.porteur.en_panne():
					o.non = "Ses moteurs sont en panne"
				else:
					o.detail = "Il vient au-dessus de toi"
		l.append(o)
	return l

func donner(id: String, qui: Array) -> void:
	var h := _cible()
	var g := _gisement()
	var point := _point()
	if id == "appeler":
		qui = [s.porteur]
	var fait := []
	for i in qui.size():
		var m: Machine = qui[i]
		if not is_instance_valid(m) or not m.vivant or id == "miner" and not (m is Mecha and m.fiche.minage > 0.0) or id == "explorer" and not _sonar(m):
			continue
		if not m.a_portee_radio:
			s.message.emit("Orage magnétique : %s n'entend pas" % nom(m), Jeu.ENNEMI)
			continue
		m.remove_meta("consigne")
		m.proie = null
		m.arreter()
		var c := {"id": id, "attente": 0.0, "rang": fait.size()}
		match id:
			"attaquer": c["proie"] = h
			"tenir":
				c["point"] = point + (Vector3.ZERO if fait.is_empty() else Vector3(cos(fait.size() * 2.4), 0, sin(fait.size() * 2.4)) * (46.0 + 20.0 * sqrt(fait.size())))
			"explorer":
				c["centre"] = m.position
				c["point"] = m.position
			"miner":
				var mien := g if fait.is_empty() else _gisement_libre(m)
				if mien.is_empty():
					continue
				(m as Mecha).miner(mien)
		m.set_meta("consigne", c)
		fait.append(m)
	if fait.is_empty():
		Sons.jouer("refus", 0.6)
		return
	if id == "tenir":
		s.interface.marque(point, Jeu.JOUEUR)
	elif id == "attaquer" and h:
		s.interface.marque(h.position, Jeu.ENNEMI)
	s.message.emit("%s : %s" % [nom(fait[0]) if fait.size() == 1 else "%d machines" % fait.size(), {"appeler": "il arrive", "attaquer": "attaquer %s" % (h.fiche.nom if h else "")}.get(id, (NOMS[id] as String).to_lower())], Jeu.JOUEUR)
	Sons.jouer("radio", 0.6)

static func _sonar(m: Machine) -> bool:
	return m.fiche.capacite == DonneesMachine.Capacite.SONAR and not m is Porteur

static func consigne_de(m: Machine) -> String:
	if m.has_meta("consigne"):
		return m.get_meta("consigne").id
	if m is Mecha and m.tache in [Mecha.Tache.MINER, Mecha.Tache.LIVRER]:
		return "miner"
	return "tenir"

# ------------------------------------------------------------------ ce que le joueur montre
func _cible() -> Hostile:
	var h := s.hostile_vise(1200.0)
	return h if h else s.hostile_proche(_moi().position, PORTEE_CHASSE)

func _point() -> Vector3:
	var cam := s.camera
	var o := cam.oeil_visee()
	var p := s.relief.impact(o, cam.direction_visee())
	var moi := _moi().position
	var d := Machine._plat(p - moi)
	if d.length() > 1400.0: # on visait l'horizon
		p = moi + d.normalized() * 1400.0
	p.x = clampf(p.x, -s.relief.zone.x + 60.0, s.relief.zone.x - 60.0)
	p.z = clampf(p.z, -s.relief.zone.y + 60.0, s.relief.zone.y - 60.0)
	p.y = s.relief.hauteur(p.x, p.z)
	return p

## Le minerai sous le viseur, sinon le plus proche déjà repéré.
func _gisement() -> Dictionary:
	var v := s.gisement_vise()
	return v.g if not v.is_empty() else _gisement_libre(_moi())

func _gisement_libre(m: Machine) -> Dictionary:
	var mieux := {}
	var portee := 2500.0
	for g in s.relief.gisements:
		if g.vu and g.stock > 0.0 and g.foreuse == null and g.pos.distance_to(m.position) < portee \
				and not s.machines.any(func(a: Machine) -> bool: return a is Mecha and a != m and is_same(a.minerai, g)):
			portee = g.pos.distance_to(m.position)
			mieux = g
	return mieux

# ------------------------------------------------------------------ exécution
func avancer(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or s.en_transit:
		return
	_t = 0.3
	for m in s.machines:
		if m.has_meta("consigne"):
			if m.conduit or not m.vivant:
				m.remove_meta("consigne")
			else:
				_suivre_consigne(m, m.get_meta("consigne"))

func _suivre_consigne(m: Machine, c: Dictionary) -> void:
	c.attente -= 0.3
	if m is Mecha and m.tache == Mecha.Tache.REFUGE: # il manque d'air : ça passe avant tout
		return
	if not m.volant and c.id != "rentrer" and m.energie < m.fiche.energie * ENERGIE_MINI and s.porteur and m is Speeder:
		s.message.emit("%s : énergie basse, je rentre" % nom(m), Jeu.ACCENT)
		m.set_meta("consigne", {"id": "rentrer", "attente": 0.0, "rang": c.rang})
		return
	if c.id in ["attaquer", "chasser"] and m.chargeurs and m.chargeurs.a_sec() and not m is Porteur:
		s.message.emit("%s : plus de munitions, je rentre" % nom(m), Jeu.ACCENT)
		m.set_meta("consigne", {"id": "rentrer", "attente": 0.0, "rang": c.rang})
		return
	match c.id:
		"attaquer":
			var h: Variant = c.proie
			if not is_instance_valid(h) or not h.vivant:
				s.message.emit("%s : cible détruite" % nom(m), Jeu.VERT)
				m.set_meta("consigne", {"id": "escorter", "attente": 0.0, "rang": c.rang})
				return
			_engager(m, c, h)
		"chasser":
			var h := s.hostile_proche(m.position, PORTEE_CHASSE)
			if h and h.position.distance_to(_chef(m)) < PORTEE_CHASSE * 1.6:
				_engager(m, c, h)
			else:
				_accompagner(m, c)
		"escorter", "appeler":
			_accompagner(m, c)
			if c.id == "appeler" and Machine._plat(m.position - _chef(m)).length() < 90.0:
				m.remove_meta("consigne")
		"tenir":
			_aller(m, c, c.point, 26.0)
		"rentrer":
			var p: Vector3 = s.refuge_proche(m.position)
			if p != Vector3.INF:
				_aller(m, c, p + Vector3(cos(c.rang * 1.9), 0, sin(c.rang * 1.9)) * 75.0, 40.0)
		"miner":
			if m is Mecha and m.tache == Mecha.Tache.RIEN: # plus rien à prendre : il revient vers toi
				m.set_meta("consigne", {"id": "escorter", "attente": 0.0, "rang": c.rang})
		"explorer":
			_explorer(m, c)

## Celui que l'on suit : la machine conduite, sinon le vaisseau.
func _chef(m: Machine) -> Vector3:
	var moi := _moi()
	if moi and is_instance_valid(moi) and moi != m:
		return moi.position
	return s.porteur.position if s.porteur and s.porteur != m else m.position

func _accompagner(m: Machine, c: Dictionary) -> void:
	var chef := _chef(m)
	# derrière lui, de chaque côté : devant, il boucherait la vue
	var moi := _moi()
	var dos: float = moi.cap if moi and is_instance_valid(moi) and moi != m else 0.0
	var a: float = dos + (0.75 if int(c.rang) % 2 == 0 else -0.75) * (1.0 - 0.12 * (int(c.rang) / 2))
	var place: Vector3 = chef + Vector3(sin(a), 0, cos(a)) * (95.0 + 34.0 * (int(c.rang) / 2))
	_aller(m, c, place if not m is Porteur else chef, 45.0 if not m is Porteur else 40.0)

func _engager(m: Machine, c: Dictionary, h: Hostile) -> void:
	m.proie = h
	var portee := (m.arme_sol.arme.portee * 0.62) if m.arme_sol and not m is Porteur else 60.0
	var d := Machine._plat(h.position - m.position)
	if d.length() > portee or not m is Porteur and not s.voit(m.position + Vector3.UP * 14.0, TirsSol.centre_de(h)):
		_aller(m, c, h.position - d.normalized() * portee * 0.6, 24.0)
	elif not m is Porteur:
		m.route.clear()
		if m is Mecha:
			m.visee = rotate_toward(m.visee, atan2(-d.x, -d.z), 0.9)

func _aller(m: Machine, c: Dictionary, p: Vector3, marge: float) -> void:
	if m is Porteur:
		m.but = Vector3(p.x, 0, p.z)
		return
	var reste := Machine._plat(p - m.position).length()
	if reste < marge:
		m.route.clear()
		return
	var fin := m.destination()
	if m.route.size() > 0 and Machine._plat(fin - p).length() < 45.0 + reste * 0.12 or c.attente > 0.0:
		return
	if m is Giravion: # il vole : tout droit
		c.attente = 0.4
		m.route = PackedVector3Array([Vector3(p.x, 0, p.z)])
		return
	c.attente = 0.6 if reste < 900.0 else 2.0 # plus c'est loin, moins on recalcule
	var r := s.relief.chemin_mecha(m.position, p) if m is Mecha else s.relief.chemin(m.position, p)
	if r.is_empty() and m is Speeder: # il passe là où des roues ne passent pas
		r = s.relief.chemin_mecha(m.position, p)
	if r.size() > 1:
		r.remove_at(0)
	m.route = r

func _explorer(m: Machine, c: Dictionary) -> void:
	if Machine._plat(c.point - m.position).length() < 60.0 or m.route.is_empty() and c.attente <= 0.0:
		if m.capacite_prete() and Machine._plat(c.point - m.position).length() < 90.0 or c.get("premier", true) and m.capacite_prete():
			c["premier"] = false
			m.utiliser_capacite()
		for essai in 12:
			var a := randf() * TAU
			var p: Vector3 = c.centre + Vector3(sin(a), 0, cos(a)) * randf_range(0.2, 1.0) * RAYON_EXPLORATION
			if absf(p.x) < s.relief.zone.x - 100.0 and absf(p.z) < s.relief.zone.y - 100.0 and s.relief.praticable(p, 2):
				c.point = p
				break
		c.attente = 0.0
	_aller(m, c, c.point, 50.0)
	c.attente = maxf(c.attente, 0.6)
