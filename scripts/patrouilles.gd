## Ce que font les factions dans l'espace : patrouilles amies, patrouilles hostiles, et escarmouches entre les deux.
## Seulement en solo : à plusieurs, les factions sont les équipes.
class_name Patrouilles
extends RefCounted

const PAUSE := Vector2(75, 130)
const TERRITOIRE := 4300.0
const TROP_LOIN := 5200.0

var a: Aventure
var amie: Array[Vaisseau] = []     ## patrouille ou camp qui combat à nos côtés
var adverse: Array[Vaisseau] = []  ## l'autre camp d'une escarmouche, ou une patrouille hostile
var combat := false                ## une escarmouche est en cours
var participe := false             ## le joueur a choisi son côté
var lieu := ""                     ## faction dont on traverse le territoire
var _prochaine := 45.0
var _ordres := 0.0
var _reste := 0.0                  ## avant que les survivants repartent
var _vise := 0.0
var _dit_lieu := 0.0
var _prepare := 3.0

func _init(aventure: Aventure) -> void:
	a = aventure

func en_cours() -> bool:
	return not amie.is_empty() or not adverse.is_empty()

func avancer(delta: float) -> void:
	_dit_lieu -= delta
	_territoire()
	if Reseau.actif():
		return
	_preparer(delta)
	amie = _vivants(amie)
	adverse = _vivants(adverse)
	if en_cours():
		_mener(delta)
		return
	if not a._bandits.is_empty() or a.raid_menace > 0.0 or a.evenement != Aventure.Evenement.CALME or a.alerte_eruption > 0.0 or a.flotte_invisible():
		return
	_prochaine -= delta
	if _prochaine <= 0.0:
		_prochaine = randf_range(PAUSE.x, PAUSE.y)
		if a.comptoir_proche().is_empty():
			_choisir()

static func _vivants(l: Array[Vaisseau]) -> Array[Vaisseau]:
	return l.filter(func(v: Variant) -> bool: return is_instance_valid(v) and v.vivant)

## Les vaisseaux des factions se fabriquent un par un, pendant le vol : jamais d'à-coup au moment où ils arrivent.
func _preparer(delta: float) -> void:
	_prepare -= delta
	if _prepare > 0.0:
		return
	_prepare = 1.2
	for id: String in Factions.fiches():
		for p in Factions.fiche(id).vaisseaux:
			if not Factions.prete(id, p):
				Factions.navire(id, p)
				return
	_prepare = INF

# ------------------------------------------------------------------ territoires
func _territoire() -> void:
	var v := a.vaisseau
	var mieux := TERRITOIRE
	var ici := ""
	for c in a.comptoirs:
		var f := Factions.du_comptoir(c.id)
		if f != "" and c.pos.distance_to(v.position) < mieux:
			mieux = c.pos.distance_to(v.position)
			ici = f
	for p in a.terrain.planetes:
		var d: float = p.pos.distance_to(v.position) - p.rayon
		if d < mieux:
			mieux = d
			ici = Factions.de_la_planete(Profil.planete_id(p.fiche))
	if ici != lieu:
		lieu = ici
		if lieu != "" and _dit_lieu <= 0.0:
			_dit_lieu = 40.0
			var f := Factions.fiche(lieu)
			a.message.emit("Territoire %s%s" % [f.de, " : ses patrouilles te cherchent" if Factions.hostile(lieu) else ""], f.couleur)

# ------------------------------------------------------------------ arrivées
func _choisir() -> void:
	if lieu != "" and Factions.hostile(lieu):
		patrouille_hostile(lieu)
	elif lieu != "" and randf() < 0.45:
		patrouille_amie(lieu)
	elif lieu != "" or randf() < 0.5:
		escarmouche()

func _nombre() -> int:
	return clampi(2 + Profil.escales / 7, 2, 4)

func _envoyer(id: String, n: int, camp: int, centre: Vector3, vers: Vector3) -> Array[Vaisseau]:
	var l: Array[Vaisseau] = []
	var f := Factions.fiche(id)
	var lourds := mini(Profil.escales / 4, f.vaisseaux.size() - 2)
	var m := a.secteur.taille * 0.47
	for i in n:
		var dir := (vers - centre).normalized()
		var cote := dir.cross(Vector3.UP).normalized()
		var p := (centre + cote * (i - (n - 1) * 0.5) * 95.0 - dir * absf(i - (n - 1) * 0.5) * 40.0 + Vector3.UP * randf_range(-35, 35)).clamp(Vector3(-m, -900, -m), Vector3(m, 900, m))
		var v := a.ajouter(Factions.navire(id, f.vaisseaux[(i + lourds) % f.vaisseaux.size()]), camp, p, atan2(-dir.x, -dir.z))
		v.faction = id
		v.hauteur = p.y
		v.altitude = p.y
		v.repere = true
		v.arriver_en_saut()
		l.append(v)
	return l

## Une place dégagée devant le vaisseau du joueur.
func _devant(loin: float) -> Vector3:
	var v := a.vaisseau
	for i in 8:
		var p := v.position + v.avant().rotated(Vector3.UP, [0.0, 0.4, -0.4, 0.8, -0.8, 1.3, -1.3, PI][i]) * loin
		if a.terrain.monde_proche(p).is_empty() or Terrain.altitude_sur(a.terrain.monde_proche(p), p) > 450.0:
			if a.comptoirs.all(func(c: Dictionary) -> bool: return c.pos.distance_to(p) > 600.0):
				return p
	return v.position - v.avant() * loin

func patrouille_amie(id: String) -> void:
	var p := _devant(620.0)
	amie = _envoyer(id, _nombre(), Vaisseau.JOUEUR, p, a.vaisseau.position)
	_reste = 90.0
	combat = false
	a.message.emit("Patrouille %s : on t'accompagne un moment" % Factions.fiche(id).de, Factions.fiche(id).couleur)
	Sons.jouer("radio", 0.7)

func patrouille_hostile(id: String) -> void:
	adverse = _envoyer(id, _nombre(), Vaisseau.ENNEMI, _devant(720.0), a.vaisseau.position)
	combat = false
	participe = true
	_devenir_hostiles()
	a.message.emit("Patrouille %s : elle t'a reconnu !" % Factions.fiche(id).de, Jeu.ENNEMI)
	Sons.jouer("alerte")

func escarmouche() -> void:
	var ids := Factions.fiches().keys()
	var notre: String = Profil.engagement
	if notre == "": # sans engagement, on voit d'abord le camp qui nous apprécie, ou celui du lieu
		notre = lieu if lieu != "" else ids[randi() % ids.size()]
		if Factions.points(Factions.rivale(notre)) > Factions.points(notre) + 5:
			notre = Factions.rivale(notre)
	var autre := Factions.rivale(notre)
	var c := _devant(900.0)
	var cote := (c - a.vaisseau.position).normalized().cross(Vector3.UP).normalized()
	var n := _nombre() + 1
	amie = _envoyer(notre, n, Vaisseau.JOUEUR, c - cote * 380.0, c)
	adverse = _envoyer(autre, n, Vaisseau.ENNEMI, c + cote * 380.0, c)
	combat = true
	participe = false
	_vise = 0.0
	_reste = 14.0
	if Factions.hostile(autre):
		participe = true
		_devenir_hostiles()
		a.message.emit("%s se bat contre %s : à toi de jouer" % [Factions.fiche(notre).nom, Factions.le(autre)], Factions.fiche(notre).couleur)
	else:
		for v in adverse:
			v.epargne = true
		a.message.emit("Escarmouche : %s contre %s" % [Factions.le(notre), Factions.le(autre)], Color.WHITE)
	Sons.jouer("radio", 0.8)

func _devenir_hostiles() -> void:
	for v in adverse:
		v.epargne = false
		if not v in a._bandits:
			a._bandits.append(v)

# ------------------------------------------------------------------ pendant le combat
## Ce que le joueur peut faire. Vide quand son choix est fait.
func consigne() -> String:
	if not combat or participe or amie.is_empty() or adverse.is_empty():
		return ""
	return "pour aider %s. Tirer dessus aide %s" % [Factions.le(adverse[0].faction), Factions.le(amie[0].faction)]

## Touche P : l'autre camp devient celui que l'on soutient.
func changer_de_camp() -> void:
	if consigne() == "":
		return
	for v in amie + adverse:
		a.flottes[v.camp].erase(v)
		v.camp = 1 - v.camp
		a.flottes[v.camp].append(v)
		v.epargne = v.camp == Vaisseau.ENNEMI
		v.repere = true
		v.ordre = Vaisseau.Ordre.AUCUN
		v.cible = null
	var l := amie
	amie = adverse
	adverse = l
	_ordres = 0.0
	a.message.emit("Tu soutiens %s" % Factions.le(amie[0].faction), Factions.fiche(amie[0].faction).couleur)

func _mener(delta: float) -> void:
	var ici := a.vaisseau.position
	if (amie + adverse).all(func(v: Vaisseau) -> bool: return v.position.distance_to(ici) > TROP_LOIN):
		_partir(false)
		return
	if combat and not participe and not adverse.is_empty(): # ouvrir le feu sur eux, c'est choisir son camp
		var v := a.vaisseau
		var c: Variant = v.cible_tir
		_vise = _vise + delta if v.gachette and a.outil == Aventure.Outil.CANONS and is_instance_valid(c) and c in adverse else maxf(_vise - delta * 0.3, 0.0)
		if _vise > 0.4:
			participe = true
			_devenir_hostiles()
			a.message.emit("%s te prend pour cible" % Factions.fiche(adverse[0].faction).nom, Jeu.ENNEMI)
			var t := Factions.bouger(adverse[0].faction, -4)
			if t != "":
				a.message.emit(t, Jeu.ACCENT)
	if combat and (amie.is_empty() or adverse.is_empty()):
		_conclure()
	if not combat or amie.is_empty() or adverse.is_empty():
		_reste -= delta
		if _reste <= 0.0 and adverse.is_empty():
			_partir()
			return
	_ordres -= delta
	if _ordres <= 0.0:
		_ordres = 0.5
		_donner_les_ordres()

func _donner_les_ordres() -> void:
	var face := adverse.duplicate()
	if face.is_empty(): # une patrouille amie chasse aussi les bandits
		face = a._bandits.filter(func(b: Variant) -> bool: return is_instance_valid(b) and b.vivant and not b.pacifique)
	for i in amie.size():
		var v := amie[i]
		if face.is_empty():
			var place := a.vaisseau.position + a.vaisseau.avant().rotated(Vector3.UP, 1.2 if i % 2 else -1.2) * (170.0 + 60.0 * i)
			if v.position.distance_to(place) > 130.0:
				v.aller(place)
			v.altitude = a.vaisseau.hauteur + 20.0
		else:
			_attaquer(v, face)
	var cibles: Array = amie.duplicate()
	if participe:
		cibles.append_array(a.en_vol.values().filter(func(v: Variant) -> bool: return is_instance_valid(v) and v.vivant and not v.furtif))
	for v in adverse:
		_attaquer(v, cibles)

func _attaquer(v: Vaisseau, l: Array) -> void:
	if l.is_empty() or v.ordre == Vaisseau.Ordre.ATTAQUER and is_instance_valid(v.cible) and v.cible.vivant and v.cible in l and randf() > 0.06:
		return
	var mieux: Vaisseau = null
	var d := INF
	for c: Vaisseau in l:
		var x := c.position.distance_to(v.position) * randf_range(0.75, 1.25)
		if x < d:
			d = x
			mieux = c
	v.role = Vaisseau.Role.ASSAUT if v.camp == Vaisseau.ENNEMI else Vaisseau.Role.AUCUN
	v.attaquer(mieux)

## Un camp est vaincu.
func _conclure() -> void:
	combat = false
	_reste = 12.0
	if amie.is_empty() and not adverse.is_empty():
		var f := Factions.fiche(adverse[0].faction)
		a.message.emit("%s a gagné l'escarmouche" % f.nom, f.couleur)
		if participe:
			Factions.bouger(Factions.rivale(adverse[0].faction), 3) # on s'est battu quand même
		else:
			_partir()
		return
	if amie.is_empty():
		return
	var f := Factions.fiche(amie[0].faction)
	if not participe:
		a.message.emit("%s a gagné l'escarmouche" % f.nom, f.couleur)
		return
	var prime := 120 + 40 * mini(Profil.escales, 12)
	Profil.credits += prime
	var t := Factions.servir(amie[0].faction, 9)
	a.message.emit("%s te remercie : +%d cr" % [f.nom, prime], Jeu.VERT)
	if t != "":
		a.message.emit(t, f.couleur)
	Sons.jouer("victoire", 0.8)

## Un de leurs vaisseaux est détruit. La casse va à qui passe.
func detruit(v: Vaisseau) -> void:
	for i in 3:
		a.recolte.semer(v.position + Effets._hasard() * 12.0, "5_ferraille", randi_range(1, 2), v.vel * 0.5 + Effets._hasard() * 34.0)
	a._bandits.erase(v)
	if v.camp == Vaisseau.ENNEMI and participe:
		Profil.credits += v.fiche.butin
		a.interface.texte_flottant("Prime +%d cr" % v.fiche.butin, v.position, Jeu.ACCENT)
		var t := Factions.bouger(v.faction, -3)
		if t != "":
			a.message.emit(t, Jeu.ACCENT)
		if Factions.bouger(Factions.rivale(v.faction), 1) != "":
			a.message.emit("%s : %s" % [Factions.fiche(Factions.rivale(v.faction)).nom, Factions.relation(Factions.rivale(v.faction))], Factions.fiche(Factions.rivale(v.faction)).couleur)
		if not combat and _vivants(adverse).size() == 0:
			a.message.emit("Patrouille %s repoussée" % Factions.fiche(v.faction).de, Jeu.VERT)

## Ils repartent en saut.
func _partir(montrer := true) -> void:
	for v in amie + adverse:
		if not is_instance_valid(v):
			continue
		if montrer:
			a.effets.rayon(v.position, v.position + v.avant() * 900.0, Factions.fiche(v.faction).couleur, 5.0, 0.5)
		a._bandits.erase(v)
		a.flottes[v.camp].erase(v)
		v.queue_free()
	if montrer and en_cours():
		Sons.jouer("saut", 0.6)
	amie.clear()
	adverse.clear()
	combat = false
	participe = false
