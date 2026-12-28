## Une base laissée par les colons : bâtiments posés selon un plan, cachettes à fouiller, et ceux qui y vivent.
class_name Poste
extends Node3D

const TEMPS_FOUILLE := 2.4
const PORTEE_FOUILLE := 52.0
## Une cachette vidée se regarnit au bout de N escales.
const REPOUSSE := 14
const PRIX_PIECE := 380
## Taille d'une case du plan.
const CASE := 88.0
## Lettres du plan : modèle posé sur la case. X = cachette, B = brasero.
const LETTRES := {"G": "generateur", "C": "centrale_cristal", "F": "foreuse", "R": "relais", "A": "abri", "E": "entrepot", "U": "raffinerie",
	"H": "garage", "T": "tourelle_base", "M": "poste_module", "O": "poste_carcasse", "D": "poste_barricade"}
## Une base habitée protège, répare et recharge jusqu'à cette distance de son centre.
const ACCUEIL := 210.0
const PRIME_PARIAS := 120

var surface: Surface
var fiche: DonneesPoste
var centre := Vector3.ZERO
var cachettes: Array[Dictionary] = [] ## {pos, noeud, cle, t, vide, numero}
var vu := false
var attend := false            ## à plusieurs : on ne sait pas encore qui l'occupe
var libere := false          ## les parias ont été chassés

var _rng := RandomNumberGenerator.new()
var _matiere := ShaderMaterial.new()
var _libres: Array[Vector3] = []
var _gens: Array[Dictionary] = []
var _parias: Array[Hostile] = []
var _bruit := 0.0
var _garde := 0.0

func installer(s: Surface, f: DonneesPoste, p: Vector3) -> void:
	surface = s
	fiche = f
	centre = Vector3(p.x, s.relief.hauteur(p.x, p.z), p.z)
	_rng.seed = hash(f.nom) + Profil.graine
	_matiere.shader = preload("res://shaders/voxel.gdshader")
	_matiere.set_shader_parameter("degats", [0.8, 0.45, 0.0][f.etat]) # plus c'est vide, plus c'est abîmé
	_matiere.set_shader_parameter("lueur", [0.05, 0.9, 1.5][f.etat])
	var murs := []
	var haut := f.plan.size()
	for y in haut:
		for x in f.plan[y].length():
			var lettre := f.plan[y][x]
			var q := centre + Vector3(x - (f.plan[y].length() - 1) * 0.5, 0, y - (haut - 1) * 0.5) * CASE
			if lettre == "X":
				_cacher(q)
			elif lettre == "B":
				_brasero(q)
			elif LETTRES.has(lettre):
				murs.append(_batir(LETTRES[lettre], q))
			else:
				_libres.append(q)
	for m in murs: # les murs après tout le reste : ils changent la hauteur du sol
		if m[3] > 16.0:
			s.relief.murer(m[0], m[1], m[2], m[3])
	_peupler()

## Pose un bâtiment. Renvoie son emprise : [position, largeur, longueur, hauteur].
func _batir(nom: String, p: Vector3) -> Array:
	var quart := _rng.randi() % 4
	var n := surface.relief._poser(nom, p, quart * PI / 2, 1.0)
	n.material_override = _matiere
	var t := LecteurVox.charger("res://modeles/%s.vox" % nom).taille
	if fiche.etat == DonneesPoste.Etat.ABANDONNE: # affaissé, de travers
		n.rotation += Vector3(_rng.randf_range(-0.09, 0.09), _rng.randf_range(-0.2, 0.2), _rng.randf_range(-0.09, 0.09))
		n.position.y -= t.y * _rng.randf_range(0.03, 0.2)
	if quart % 2 == 1:
		t = Vector3(t.z, t.y, t.x)
	return [p, t.x * 0.78, t.z * 0.78, minf(t.y * 0.8, 70.0)]

func _cacher(p: Vector3) -> void:
	var i := cachettes.size()
	var cle := "%s:%d" % [fiche.nom, i]
	var vide: bool = Profil.fouilles.has(cle) and Profil.escales - int(Profil.fouilles[cle]) < REPOUSSE
	p.y = surface.relief.hauteur(p.x, p.z)
	var c := {"pos": p, "noeud": surface.relief._poser("poste_coffre", p, _rng.randf() * TAU, 1.1), "cle": cle, "t": 0.0, "vide": vide, "numero": i}
	c.noeud.visible = not vide
	cachettes.append(c)

func _brasero(p: Vector3) -> void:
	var b := surface.relief._poser("poste_brasero", p, 0.0, 1.2)
	if fiche.etat == DonneesPoste.Etat.ABANDONNE: # éteint depuis longtemps
		b.material_override = _matiere
		return
	var o := OmniLight3D.new()
	o.position.y = 16.0
	o.light_color = Color("f5ad38")
	o.light_energy = 7.0
	o.omni_range = 110.0
	b.add_child(o)

func _point_libre() -> Vector3:
	var p := _libres[_rng.randi() % _libres.size()] if not _libres.is_empty() else centre
	return p + Vector3(_rng.randf_range(-24, 24), 0, _rng.randf_range(-24, 24))

func _peupler() -> void:
	match fiche.etat:
		DonneesPoste.Etat.PARIAS:
			for i in fiche.nb_parias:
				_parias.append(surface._ajouter_hostile("paria", _point_libre(), Hostile.PARIAS))
				_parias[-1].lieu = surface.postes.find(self)
		DonneesPoste.Etat.ABANDONNE:
			if fiche.tanniere != "":
				surface.creer_meute(fiche.tanniere, _point_libre(), fiche.nb_tanniere)
		DonneesPoste.Etat.HABITE:
			var o := OmniLight3D.new()
			o.position = centre + Vector3.UP * 40.0
			o.light_color = Color("ffe0a0")
			o.light_energy = 9.0
			o.omni_range = 230.0
			add_child(o)
			for i in 4:
				_ajouter_habitant(_point_libre())

func _ajouter_habitant(p: Vector3) -> void:
	var n := Node3D.new()
	var corps := MeshInstance3D.new()
	corps.mesh = LecteurVox.charger("res://modeles/survivant.vox").maillage
	corps.material_override = _matiere
	corps.position.y = 21.0
	n.add_child(corps)
	var jambes := []
	for c in [-1.0, 1.0]:
		var h := Node3D.new()
		h.position = Vector3(c * 2.6, 12.0, 0)
		var j := MeshInstance3D.new()
		j.mesh = LecteurVox.charger("res://modeles/paria_jambe.vox").maillage
		j.material_override = _matiere
		j.position.y = -6.5
		h.add_child(j)
		n.add_child(h)
		jambes.append(h)
	n.position = Vector3(p.x, surface.relief.hauteur(p.x, p.z), p.z)
	add_child(n)
	_gens.append({"n": n, "but": n.position, "attente": randf() * 6.0, "jambes": jambes, "t": 0.0})

## À plusieurs : ceux qui l'occupent chez le maître du monde.
func reprendre_parias(l: Array) -> void:
	attend = false
	_parias.assign(l)
	if fiche.etat == DonneesPoste.Etat.PARIAS and l.is_empty():
		libere = true

## Un autre joueur a vidé cette cachette.
func coffre_vide(i: int) -> void:
	for c in cachettes:
		if c.numero == i and not c.vide:
			c.vide = true
			c.noeud.visible = false
			Profil.fouilles[c.cle] = Profil.escales

func habite() -> bool:
	return fiche.etat == DonneesPoste.Etat.HABITE

func couleur() -> Color:
	return [Color("aebdc9"), Jeu.ENNEMI if not libere else Color("aebdc9"), Jeu.VERT][fiche.etat]

## Reste-t-il quelque chose à y faire ?
func interessant() -> bool:
	return habite() or cachettes.any(func(c: Dictionary) -> bool: return not c.vide)

func accueille(p: Vector3) -> bool:
	return habite() and Machine._plat(p - centre).length() < ACCUEIL

func _process(delta: float) -> void:
	if surface.en_transit:
		return
	if habite():
		_vivre(delta)
	var proches := surface.vivantes().filter(func(m: Machine) -> bool: return not m.volant and m.position.distance_to(centre) < fiche.rayon + 240.0)
	if proches.is_empty():
		return
	if not vu:
		vu = true
		surface.message.emit("%s. %s" % [fiche.nom, fiche.histoire], couleur())
	if fiche.etat == DonneesPoste.Etat.PARIAS and not libere and not attend and _parias.all(func(h: Variant) -> bool: return not is_instance_valid(h) or not h.vivant):
		libere = true
		Profil.credits += PRIME_PARIAS
		surface.message.emit("%s est à toi : +%d cr. Fouille tranquillement" % [fiche.nom, PRIME_PARIAS], Jeu.VERT)
		Sons.jouer("victoire")
	_fouiller(proches, delta)

func _fouiller(proches: Array, delta: float) -> void:
	_bruit -= delta
	for c in cachettes:
		if c.vide:
			continue
		if not proches.any(func(m: Machine) -> bool: return Machine._plat(m.position - c.pos).length() < PORTEE_FOUILLE and m.vitesse_reelle().length() < 45.0):
			c.t = maxf(c.t - delta, 0.0)
			continue
		c.t += delta
		if randf() < delta * 14.0:
			surface.effets.cube(c.pos + Vector3.UP * 8.0, Vector3(randf_range(-30, 30), randf_range(20, 50), randf_range(-30, 30)), [Color("d6731f"), Color("8393a8"), Color("ffe795")][randi() % 3], 0.6, 2.0)
		if _bruit <= 0.0:
			_bruit = 0.5
			Sons.jouer_ici("fouille", c.pos, 0.5)
		if c.t >= TEMPS_FOUILLE:
			_ouvrir(c)

func _ouvrir(c: Dictionary) -> void:
	var trouve := []
	for k in 2:
		var g := _tirer()
		if g != "" and not g in trouve:
			trouve.append(g)
	c.vide = true
	c.noeud.visible = false
	Profil.fouilles[c.cle] = Profil.escales
	Sons.jouer("recolte")
	surface.effets.onde(c.pos + Vector3.UP * 6.0, 60.0, Jeu.ACCENT)
	surface.message.emit("Trouvé : " + ", ".join(trouve) if not trouve.is_empty() else "Soute pleine : le reste est perdu", Jeu.VERT)
	if c.numero < fiche.journaux.size():
		surface.message.emit("Journal : « %s »" % fiche.journaux[c.numero], Jeu.TEXTE_DOUX)
	if not habite():
		surface.annoncer(Contrats.signaler(DonneesContrat.Type.FOUILLE, Profil.planete_id(surface.planete)))

func _tirer() -> String:
	var total := 0
	for k in fiche.butin:
		total += int(fiche.butin[k])
	var t := randi() % maxi(total, 1)
	for k: String in fiche.butin:
		t -= int(fiche.butin[k])
		if t >= 0:
			continue
		if k == "credits":
			var n := randi_range(40, 130)
			Profil.credits += n
			return "%d crédits" % n
		if k == "piece":
			var id := piece_au_hasard(PRIX_PIECE)
			Profil.stock[id] = int(Profil.stock.get(id, 0)) + 1
			return Plan.module(id).nom
		var f := Profil.ressource(k)
		var n := Profil.ranger(k, 1 if f.prix > 100 else clampi(randi_range(60, 140) / f.prix, 1, 14))
		return "%d %s" % [n, f.nom] if n > 0 else ""
	return ""

## Une pièce de vaisseau de marque, sous un certain prix.
static func piece_au_hasard(prix: int, rng: RandomNumberGenerator = null) -> String:
	var l := []
	for q in Plan.toutes_les_marques():
		for id in Plan.tous_les_modules():
			if Plan.marque(q).vend(Plan.module(id).genre) and Plan.module(id).prix * Plan.marque(q).prix <= prix:
				l.append(id + "@" + q)
	return l[(rng.randi() if rng else randi()) % l.size()]

# ------------------------------------------------------------------ base habitée
func _vivre(delta: float) -> void:
	for g in _gens: # ils vaquent à leurs occupations
		g.attente -= delta
		var n: Node3D = g.n
		var d := Machine._plat(g.but - n.position)
		if d.length() > 2.0:
			var q := n.position + d.normalized() * 14.0 * delta
			var h := surface.relief.hauteur(q.x, q.z)
			if absf(h - n.position.y) > 6.0: # un mur
				g.but = n.position
			else:
				n.position = Vector3(q.x, h, q.z)
				n.rotation.y = lerp_angle(n.rotation.y, atan2(-d.x, -d.z), 1.0 - exp(-6.0 * delta))
			g.t += delta * 7.0
		elif g.attente <= 0.0:
			g.attente = randf_range(4.0, 12.0)
			g.but = _point_libre()
		for i in 2:
			g.jambes[i].rotation.x = sin(g.t + i * PI) * (0.6 if d.length() > 2.0 else 0.0)
	for m in surface.vivantes():
		if not m.volant and accueille(m.position):
			m.coque = minf(m.coque + m.fiche.coque * 0.03 * delta, m.fiche.coque)
	_garde -= delta
	if _garde <= 0.0: # leur tourelle tient les bêtes et les bandits à distance
		_garde = 0.5
		var h := surface.hostile_proche(centre, ACCUEIL)
		if h:
			surface.effets.rayon(centre + Vector3.UP * 60.0, h.position, Color("68c258"), 1.6, 0.16)
			if Reseau.sol.suis_maitre():
				h.encaisser(8.0, Armurerie.fiche("laser"), h.position)
			Sons.jouer_ici("laser", centre, 0.4)
