## Ordres de la roue dans l'espace : ce que font les autres vaisseaux pendant que tu pilotes le tien.
## Chaque vaisseau garde sa consigne dans sa métadonnée « consigne » : {id, ...}. Sans consigne, il escorte.
class_name ConsignesVol
extends RefCounted

const NOMS := {"attaquer": "Attaquer", "chasser": "Attaque libre", "escorter": "M'escorter", "tenir": "Tenir ici", "miner": "Miner", "patrouiller": "Patrouiller", "rentrer": "Rentrer", "lancer": "Tout lancer"}
## Jusqu'où il cherche un ennemi en attaque libre, et en patrouille.
const PORTEE_CHASSE := 3200.0
const PORTEE_PATROUILLE := 1300.0
const RAYON_PATROUILLE := 900.0
## Un vaisseau trop loin de toi abandonne et revient.
const LAISSE := 5200.0
const PORTEE_MINE := 3200.0
## Matière extraite par seconde, pour une foreuse de puissance 1.
const FORAGE := 0.55

var a: Aventure
var _a_lancer: Array[int] = []
var _delai := 0.0

func _init(aventure: Aventure) -> void:
	a = aventure

# ------------------------------------------------------------------ ce que la roue demande
func groupes() -> Array:
	var l := []
	if a.fini or a.en_descente or not is_instance_valid(a.vaisseau):
		return l
	var autres: Array = a.en_vol.values().filter(func(v: Vaisseau) -> bool: return is_instance_valid(v) and v != a.vaisseau and v.vivant)
	if autres.is_empty() and a.a_quai().is_empty():
		return l
	l.append({"nom": "Toute l'escadre" if autres.size() != 1 else autres[0].fiche.nom, "qui": autres})
	var noms := {}
	for v: Vaisseau in autres:
		noms.get_or_add(v.fiche.nom, []).append(v)
	if noms.size() > 1:
		for n: String in noms:
			l.append({"nom": n if noms[n].size() == 1 else "%s x%d" % [n, noms[n].size()], "qui": noms[n]})
	return l

func ordres(qui: Array) -> Array:
	var e := _cible()
	var r := _roche()
	var personne := "Aucun vaisseau dehors" if qui.is_empty() else ""
	var l := []
	for id: String in NOMS:
		var o := {"id": id, "nom": NOMS[id], "detail": "", "non": personne}
		match id:
			"attaquer":
				if personne == "" and e == null:
					o.non = "Aucun ennemi en vue"
				elif e:
					o.detail = "%s, à %d" % [e.fiche.nom, int(e.position.distance_to(a.vaisseau.position) / 10.0)]
			"chasser": o.detail = "Ils cherchent l'ennemi et reviennent"
			"escorter": o.detail = "Ils te suivent et se défendent"
			"tenir": o.detail = "Là où tu vises"
			"patrouiller": o.detail = "Ils tournent autour de ce point"
			"miner":
				if personne == "":
					if not qui.any(func(v: Vaisseau) -> bool: return forage(v) > 0.0):
						o.non = "Aucune foreuse dans ce groupe"
					elif Profil.charge() >= Profil.places():
						o.non = "Soute pleine"
					elif r < 0:
						o.non = "Aucun astéroïde proche"
					else:
						o.detail = Profil.ressource(a.terrain.rochers[r].matiere).nom
			"rentrer":
				if personne == "" and not qui.any(func(v: Vaisseau) -> bool: return v != a.principal):
					o.non = "Il ne rentre nulle part"
				o.detail = "Au pont d'envol"
			"lancer":
				var n := a.a_quai().size()
				o.non = "" if n > 0 else "Le pont est vide"
				o.detail = "%d à bord" % n
		l.append(o)
	return l

func donner(id: String, qui: Array) -> void:
	if id == "lancer":
		_a_lancer = a.a_quai()
		_delai = 0.0
		_dire("Toute l'escadre décolle")
		return
	var cible := _cible()
	var roche := _roche()
	var point := _point()
	var fait := 0
	for i in qui.size():
		var v: Vaisseau = qui[i]
		if not is_instance_valid(v) or not v.vivant:
			continue
		if id == "rentrer":
			if v != a.principal:
				a.rappeler(v, false)
				fait += 1
			continue
		if id == "miner" and forage(v) <= 0.0:
			continue
		for m in ["rentre", "libre", "consigne"]:
			v.remove_meta(m)
		v.arreter()
		fait += 1
		match id:
			"attaquer":
				v.set_meta("consigne", {"id": id, "proie": cible})
			"chasser":
				v.set_meta("consigne", {"id": id})
			"tenir", "patrouiller":
				var ecart := Vector3.ZERO if qui.size() == 1 else Vector3(cos(i * 2.4), 0.15 * (i % 3 - 1), sin(i * 2.4)) * (50.0 + 34.0 * sqrt(i)) * (1.0 if id == "tenir" else 0.4)
				v.set_meta("consigne", {"id": id, "point": point + ecart, "tour": TAU * i / maxi(qui.size(), 1)})
			"miner":
				v.set_meta("consigne", {"id": id, "roche": roche if fait == 1 else -1, "panier": 0.0, "matiere": ""})
	if fait == 0:
		Sons.jouer("refus", 0.6)
		return
	if id in ["tenir", "patrouiller"]:
		a.interface.marque(point, Jeu.JOUEUR)
	elif id == "attaquer" and cible:
		a.interface.marque(cible.position, Jeu.ENNEMI)
	_dire("%s : %s" % [qui[0].fiche.nom if fait == 1 else "%d vaisseaux" % fait, (NOMS[id] as String).to_lower() if id != "attaquer" else "attaquer %s" % cible.fiche.nom])

func _dire(t: String) -> void:
	a.message.emit(t, Jeu.JOUEUR)
	Sons.jouer("radio", 0.6)

static func forage(v: Vaisseau) -> float:
	if not v.has_meta("numero") or v.armature.genre_mort(DonneesModule.Genre.FOREUSE):
		return 0.0
	return float(Profil.flotte[v.get_meta("numero")].plan.bilan().forage)

## L'ordre en cours, pour l'affichage.
static func consigne_de(v: Vaisseau) -> String:
	if v.has_meta("rentre"):
		return "rentrer"
	if v.has_meta("consigne"):
		return v.get_meta("consigne").id
	return "tenir" if v.has_meta("libre") else ("attaquer" if v.ordre == Vaisseau.Ordre.ATTAQUER else "escorter")

# ------------------------------------------------------------------ ce que le joueur montre
## L'ennemi sous le viseur, sinon le plus proche.
func _cible() -> Vaisseau:
	var v := a.ennemi_vise(a.camera.oeil_visee(), a.camera.direction_visee())
	return v if v else a.plus_proche(a.vaisseau.position, Vaisseau.ENNEMI, PORTEE_CHASSE)

func _point() -> Vector3:
	var o := a.camera.oeil_visee()
	var d := a.camera.direction_visee()
	var r := a.terrain.viser_rocher(o, d, 1500.0)
	var p: Vector3 = o + d * (o.distance_to(a.vaisseau.position) + a.vaisseau.demi_long + 700.0)
	if not r.is_empty():
		p = r.point - d * 90.0
	var h := a.secteur.taille * 0.5 - 100.0
	return p.clamp(Vector3(-h, -a.vaisseau.plafond(), -h), Vector3(h, a.vaisseau.plafond(), h))

## L'astéroïde sous le viseur, sinon le plus proche. -1 : aucun.
func _roche() -> int:
	var r := a.terrain.viser_rocher(a.camera.oeil_visee(), a.camera.direction_visee(), PORTEE_MINE)
	if not r.is_empty() and a.terrain.rochers[r.id].has("matiere"):
		return r.id
	return _roche_proche(a.vaisseau.position)

func _roche_proche(p: Vector3) -> int:
	var pris := {}
	for v in a.en_vol.values():
		if is_instance_valid(v) and v.has_meta("consigne"):
			pris[v.get_meta("consigne").get("roche", -1)] = true
	var mieux := -1
	var portee := PORTEE_MINE
	for id in a.terrain.rochers.size():
		var r := a.terrain.rochers[id]
		if r.rayon > 0.0 and r.has("matiere") and r.stock > 0.0 and not pris.has(id):
			var l: float = r.pos.distance_to(p) - r.rayon
			if l < portee:
				portee = l
				mieux = id
	return mieux

# ------------------------------------------------------------------ exécution
## Quatre fois par seconde. Rend vrai si le vaisseau est occupé ; faux : il escorte.
func conduire(v: Vaisseau) -> bool:
	if not v.has_meta("consigne"):
		return false
	var c: Dictionary = v.get_meta("consigne")
	if v.position.distance_to(a.vaisseau.position) > LAISSE and not c.id in ["tenir", "patrouiller"]:
		v.remove_meta("consigne")
		v.arreter()
		return false
	match c.id:
		"attaquer":
			var p: Variant = c.proie
			if not is_instance_valid(p) or not p.vivant:
				v.remove_meta("consigne")
				v.arreter()
				a.message.emit("%s : cible détruite" % v.fiche.nom, Jeu.VERT)
				return false
			if v.ordre != Vaisseau.Ordre.ATTAQUER or v.cible != p:
				v.attaquer(p)
			v.altitude = p.hauteur
			return true
		"chasser":
			if v.ordre == Vaisseau.Ordre.ATTAQUER:
				if is_instance_valid(v.cible):
					v.altitude = v.cible.hauteur
				return true
			var e := a.plus_proche(a.vaisseau.position, Vaisseau.ENNEMI, PORTEE_CHASSE)
			if e == null:
				return false # rien à chasser : il reste avec toi
			v.attaquer(e)
			return true
		"tenir":
			if v.ordre != Vaisseau.Ordre.ATTAQUER:
				_aller(v, c.point, 60.0)
			return true
		"patrouiller":
			if v.ordre == Vaisseau.Ordre.ATTAQUER:
				if is_instance_valid(v.cible) and v.cible.position.distance_to(c.point) > PORTEE_PATROUILLE * 1.6:
					v.arreter()
				return true
			var e := a.plus_proche(v.position, Vaisseau.ENNEMI, PORTEE_PATROUILLE)
			if e:
				v.attaquer(e)
				return true
			var but: Vector3 = c.point + Vector3(cos(c.tour), 0, sin(c.tour)) * RAYON_PATROUILLE
			if v.position.distance_to(but) < 160.0 + v.demi_long:
				c.tour += 0.9
			_aller(v, but, 20.0)
			return true
		"miner":
			return _miner(v, c)
	return false

func _aller(v: Vaisseau, p: Vector3, marge: float) -> void:
	v.altitude = p.y
	if Vector2(v.position.x - p.x, v.position.z - p.z).length() > marge and (v.ordre != Vaisseau.Ordre.ALLER or Vector2(v.destination.x - p.x, v.destination.z - p.z).length() > 25.0):
		v.aller(p)

func _miner(v: Vaisseau, c: Dictionary) -> bool:
	c.fore = false
	var place := maxf(float(Profil.flotte[v.get_meta("numero")].plan.bilan().soute), 10.0)
	var fini: bool = c.roche < 0 or a.terrain.rochers[c.roche].rayon <= 0.0
	if not fini and c.panier < place and (c.matiere == "" or c.matiere == a.terrain.rochers[c.roche].matiere):
		var r := a.terrain.rochers[c.roche]
		var d: Vector3 = v.position - r.pos
		d.y = 0.0
		var but: Vector3 = r.pos + (d.normalized() if d.length() > 1.0 else Vector3.RIGHT) * (r.rayon + v.demi_long + 45.0)
		_aller(v, but, 30.0)
		c.fore = v.position.distance_to(r.pos) < r.rayon + v.demi_long + 110.0
		if c.fore:
			v.cap_final = atan2(d.x, d.z) # le nez vers la roche
		return true
	if c.panier >= 1.0: # plein, ou roche finie : il livre
		if v == a.principal or v.position.distance_to(a.principal.position) < a.principal.demi_long + 230.0:
			var n := int(c.panier)
			var pris := Profil.ranger(c.matiere, n)
			if pris > 0:
				a.interface.texte_flottant("+%d %s" % [pris, Profil.ressource(c.matiere).nom], a.principal.position, Profil.ressource(c.matiere).couleur)
				Sons.jouer_ici("recolte", a.principal.position, 0.6)
			c.panier = 0.0
			c.matiere = ""
			if pris < n:
				v.remove_meta("consigne")
				a.message.emit("Soute pleine : %s t'escorte" % v.fiche.nom, Jeu.ACCENT)
				return false
		else:
			_aller(v, a.principal.position, a.principal.demi_long + 60.0)
		return true
	c.panier = 0.0
	c.matiere = ""
	if fini:
		c.roche = _roche_proche(a.principal.position)
		if c.roche < 0:
			v.remove_meta("consigne")
			a.message.emit("%s : plus rien à miner par ici" % v.fiche.nom, Jeu.TEXTE_DOUX)
			return false
	return true

## À chaque image : les rayons des foreuses, et les départs du pont l'un après l'autre.
func avancer(delta: float) -> void:
	if not _a_lancer.is_empty():
		_delai -= delta
		if _delai <= 0.0:
			_delai = 0.45
			var i: int = _a_lancer.pop_front()
			if i in a.a_quai() and not a.lancer(i):
				_a_lancer.clear()
	for v in a.en_vol.values():
		if not is_instance_valid(v) or v == a.vaisseau or not v.has_meta("consigne"):
			continue
		var c: Dictionary = v.get_meta("consigne")
		if c.id != "miner" or not c.get("fore", false) or c.roche < 0 or a.terrain.rochers[c.roche].rayon <= 0.0:
			continue
		var r := a.terrain.rochers[c.roche]
		var vers: Vector3 = (v.position - r.pos).normalized()
		var bout: Vector3 = r.pos + vers * r.rayon * 0.9
		a.effets.rayon(v.sur_coque(Vector3(0, 0, -v.demi_long * 0.7)), bout, Color("f5ad38"), 1.3, 0.05)
		if randf() < delta * 14.0:
			a.effets.etincelles(bout, Profil.ressource(r.matiere).couleur, 2, 40.0, 0.4, 1.8)
		c.matiere = r.matiere
		c.panier += a.extraire_roche(c.roche, forage(v) * FORAGE * delta)
