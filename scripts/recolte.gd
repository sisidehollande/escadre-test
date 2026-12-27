## Récolte dans l'espace. Rien n'est aspiré : les blocs arrachés dérivent, tournent et rebondissent.
## Le bras articulé du vaisseau les attrape un par un s'ils passent assez près et pas trop vite ;
## le harpon va chercher les plus loin et les ramène au treuil. Réglages : donnees/recolte.tres
class_name Recolte
extends Node3D

enum Etape { REPOS, VA, RAMENE, DECOUPE }
enum Harpon { RANGE, VOL, ACCROCHE, RETOUR }

const BLOCS_MAX := 110
const MORCEAUX_CABLE := 8

static var _reglages: DonneesRecolte
var partie: Aventure
var blocs: Array[Dictionary] = []   ## {noeud, pos, vit, id, n, age, axe, rayon, pris}
var bras: Array[Dictionary] = []    ## {noeud, etape, t, cible, base}
var harpon := Harpon.RANGE
var prise := {}                     ## bloc ou épave au bout du câble
var longueur := 0.0                 ## câble déroulé
var _pointe: MeshInstance3D
var _pos_harpon := Vector3.ZERO
var _vit_harpon := Vector3.ZERO
var _cable: Array[MeshInstance3D] = []
var _porteur: Vaisseau
var _pleine := 0.0
var _trop_vite := 0.0
var _son := 0.0
var _tour := 0
static var _teintes := {}

static func reglages() -> DonneesRecolte:
	if _reglages == null:
		_reglages = load("res://donnees/recolte.tres")
	return _reglages

func installer(p: Aventure) -> void:
	partie = p
	_pointe = Bras.piece("harpon")
	_pointe.visible = false
	add_child(_pointe)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("aebdc9")
	for i in MORCEAUX_CABLE:
		var m := MeshInstance3D.new()
		m.mesh = BoxMesh.new()
		m.mesh.size = Vector3.ONE
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visible = false
		add_child(m)
		_cable.append(m)

# ------------------------------------------------------------------ blocs
static func teinte(id: String) -> ShaderMaterial:
	if not _teintes.has(id):
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/voxel.gdshader")
		mat.set_shader_parameter("teinte", (Profil.ressource(id).couleur as Color).lightened(0.25))
		_teintes[id] = mat
	return _teintes[id]

## Un bloc teinté de la couleur de sa matière. Sert aussi au sol.
static func bloc(id: String, n: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = LecteurVox.charger("res://modeles/bloc_%d.vox" % (randi() % 3 + 1)).maillage
	m.material_override = teinte(id)
	m.scale = Vector3.ONE * clampf(0.62 * pow(maxf(n, 0.5), 1.0 / 3.0), 0.5, 2.6)
	m.rotation = Vector3(randf(), randf(), randf()) * TAU
	return m

func semer(p: Vector3, id: String, n: int, vit: Vector3) -> void:
	poser(p, id, n, vit, Reseau.semer(p, id, n, vit) if Reseau.actif() else "")

## « uid » : nom du bloc, le même chez tous les joueurs.
func poser(p: Vector3, id: String, n: int, vit: Vector3, uid := "") -> void:
	if blocs.size() >= BLOCS_MAX:
		for b in blocs:
			if not b.pris and not is_same(b, prise):
				_oter(b)
				break
	var noeud := bloc(id, n)
	noeud.position = p
	noeud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(noeud)
	blocs.append({"noeud": noeud, "pos": p, "vit": vit, "id": id, "n": n, "age": 0.0, "axe": Effets._hasard().normalized(), "tour": randf_range(0.4, 2.2),
		"rayon": 4.5 * noeud.scale.x, "pris": false})
	if uid != "":
		blocs[-1]["uid"] = uid

## L'hôte a donné ce bloc à quelqu'un. À nous : on le range. À un autre : il nous file sous le nez.
func recevoir(uid: String, a_nous: bool) -> void:
	for b in blocs:
		if b.get("uid", "") == uid:
			if a_nous and b.has("demande"):
				b.erase("uid")
				_engranger(b)
			elif not a_nous:
				if b.pris or b.has("demande"):
					partie.interface.texte_flottant("Pris par un autre", b.pos, Jeu.TEXTE_DOUX)
				_oter(b)
			return

func deplacer(uid: String, p: Vector3, vit: Vector3) -> void:
	for b in blocs:
		if b.get("uid", "") == uid and not b.pris:
			b.pos = p
			b.vit = vit
			return

func oublier_epave(i: int) -> void:
	for e in partie.terrain.epaves:
		if e.num == i:
			if is_same(prise, e):
				lacher()
			partie.terrain.epaves.erase(e)
			e.temps = -1.0
			partie.effets.etincelles(e.pos, Jeu.ACCENT, 26, 80.0, 0.9, 2.4)
			e.noeud.queue_free()
			return

func _oter(b: Dictionary) -> void:
	b.noeud.queue_free()
	b.n = 0
	for i in blocs.size():
		if is_same(blocs[i], b):
			blocs.remove_at(i)
			return

## Repère du vaisseau : [point de la coque le plus proche de p, dans son repère ; distance à la coque].
static func coque_proche(v: Vaisseau, p: Vector3) -> Array:
	var l := (p - v.position).rotated(Vector3.UP, -v.cap)
	var large := v.demi_large * (0.75 if l.z > 0.0 else 0.75 * clampf(1.0 + l.z / v.demi_long * 0.7, 0.25, 1.0)) # l'avant est plus étroit
	var q := Vector3(clampf(l.x, -large, large), clampf(l.y, -v.demi_haut * 0.5, v.demi_haut * 0.6), clampf(l.z, -v.demi_long * 0.9, v.demi_long * 0.8))
	return [q, l.distance_to(q)]

static func vers_monde(v: Vaisseau, q: Vector3) -> Vector3:
	return v.position + q.rotated(Vector3.UP, v.cap)

func vitesse_vaisseau() -> Vector3:
	return _porteur.vel + Vector3.UP * _porteur._vit_y

func portee_bras() -> float:
	return reglages().bras_portee * clampf(_porteur.demi_long / 60.0, 1.0, 1.7)

func avancer(delta: float, v: Vaisseau) -> void:
	if v != _porteur:
		_changer_de_vaisseau(v)
	_pleine -= delta
	_trop_vite -= delta
	_son -= delta
	_tour += 1
	for i in range(blocs.size() - 1, -1, -1):
		var b := blocs[i]
		b.age += delta
		if not b.pris:
			b.vit *= exp(-reglages().freinage * delta)
			b.pos += b.vit * delta
			if (i + _tour) % 5 == 0:
				_rebondir(b, b.rayon)
			_pousser(b, b.rayon)
		b.noeud.position = b.pos
		b.noeud.rotate(b.axe, b.tour * delta * (0.2 if b.pris else 1.0))
		if b.age > reglages().duree_blocs and not b.pris and not is_same(b, prise):
			_oter(b)
	for e in partie.terrain.epaves:
		if e.has("vit"):
			e.vit *= exp(-0.12 * delta)
			e.pos += e.vit * delta
			_rebondir(e, 24.0)
			_pousser(e, 16.0)
			e.noeud.position = e.pos
			e.noeud.rotate_y(delta * 0.05 * minf(e.vit.length() * 0.1, 3.0))
	_faire_harpon(delta)
	_faire_bras(delta)

func _rebondir(o: Dictionary, r: float) -> void:
	for id in partie.terrain._voisins(o.pos):
		var a := partie.terrain.rochers[id]
		var d: Vector3 = o.pos - a.pos
		if a.rayon > 0.0 and d.length() < a.rayon * 0.9 + r:
			var n := d.normalized()
			o.pos = a.pos + n * (a.rayon * 0.9 + r)
			var vn: float = o.vit.dot(n)
			if vn < 0.0:
				o.vit -= n * vn * 1.45

## Un bloc ne traverse pas la coque : il roule dessus.
func _pousser(o: Dictionary, r: float) -> void:
	var c := coque_proche(_porteur, o.pos)
	if c[1] < r:
		var n: Vector3 = (o.pos - vers_monde(_porteur, c[0]))
		n = n.normalized() if n.length() > 0.1 else (o.pos - _porteur.position + Vector3.UP * 0.1).normalized()
		o.pos += n * (r - c[1])
		var vn: float = (o.vit - vitesse_vaisseau()).dot(n)
		if vn < 0.0:
			o.vit -= n * vn * 1.3

# ------------------------------------------------------------------ bras articulés
func _changer_de_vaisseau(v: Vaisseau) -> void:
	lacher()
	for b in bras:
		if b.etape == Etape.RAMENE and b.cible.n > 0:
			b.cible.pris = false
		b.noeud.queue_free()
	bras.clear()
	_porteur = v
	for i in 1 + int(v.demi_long / 45.0):
		var n := Bras.new()
		add_child(n)
		n.installer(clampf(v.demi_long / 45.0, 0.7, 2.2))
		bras.append({"noeud": n, "etape": Etape.REPOS, "t": 0.0, "cible": {}, "base": Vector3.ZERO})

func _faire_bras(delta: float) -> void:
	var portee := portee_bras()
	for b in bras:
		if b.etape == Etape.REPOS:
			_chercher(b, portee)
			continue
		var base := vers_monde(_porteur, b.base)
		var haut := (Vector3.UP * 0.8 + (base - _porteur.position).normalized()).normalized()
		match b.etape:
			Etape.VA:
				b.t += delta / reglages().bras_duree
				if b.cible.n <= 0 or b.cible.pos.distance_to(base) > portee * 1.3:
					_replier(b)
					continue
				b.noeud.tendre(base, base.lerp(b.cible.pos, smoothstep(0.0, 1.0, b.t)), haut, 1.0)
				if b.t >= 1.0:
					b.etape = Etape.RAMENE
					b.t = 1.0
					b.cible.pris = true
					b.depart = (b.cible.pos - _porteur.position).rotated(Vector3.UP, -_porteur.cap)
					if is_same(prise, b.cible):
						lacher()
					Sons.jouer("prise", 0.5, 0.1)
					partie.effets.etincelles(b.cible.pos, Color("ffe795"), 3, 30.0, 0.25, 1.4)
			Etape.RAMENE:
				b.t -= delta / reglages().bras_duree
				b.cible.pos = base.lerp(vers_monde(_porteur, b.depart), smoothstep(0.0, 1.0, b.t))
				b.noeud.tendre(base, b.cible.pos, haut, 0.35)
				if b.t <= 0.0:
					_engranger(b.cible)
					_replier(b)
			Etape.DECOUPE:
				var e: Dictionary = b.cible
				var c := coque_proche(_porteur, e.pos)
				if e.temps < 0.0 or c[1] > portee or (e.vit - vitesse_vaisseau()).length() > reglages().bras_vitesse_max:
					_replier(b)
					continue
				b.t = minf(b.t + delta * 2.0, 1.0)
				e.temps += delta
				e.vit = e.vit.lerp(vitesse_vaisseau(), 1.0 - exp(-1.5 * delta)) # le bras la tient contre la coque
				var bout: Vector3 = e.pos + Vector3(sin(e.temps * 5.0) * 12.0, cos(e.temps * 7.0) * 5.0, cos(e.temps * 4.0) * 12.0)
				b.noeud.tendre(base, base.lerp(bout, smoothstep(0.0, 1.0, b.t)), haut, 0.2)
				if b.t >= 1.0:
					partie.effets.etincelles(bout, [Color("ffe795"), Color("b4f7f5"), Color("f5ad38")][randi() % 3], 2, 55.0, 0.35, 1.6)
					if _son <= 0.0:
						_son = 0.22
						Sons.jouer("forage", 0.35, 0.1)
				if e.temps > reglages().decoupe_epave:
					_demonter(e)
					_replier(b)

func _replier(b: Dictionary) -> void:
	b.etape = Etape.REPOS
	b.cible = {}
	b.t = 0.0
	b.noeud.visible = false

## Le bloc libre le plus proche, à portée du bras et presque immobile par rapport au vaisseau. Sinon, une épave à découper.
func _chercher(b: Dictionary, portee: float) -> void:
	var mieux := {}
	var dmin := portee
	if Profil.charge() < Profil.places():
		for m in blocs:
			if m.pris or bras.any(func(x: Dictionary) -> bool: return is_same(x.cible, m)):
				continue
			if m.pos.distance_squared_to(_porteur.position) > pow(_porteur.demi_long + portee + 20.0, 2):
				continue
			var c := coque_proche(_porteur, m.pos)
			if c[1] < dmin:
				if (m.vit - vitesse_vaisseau()).length() > reglages().bras_vitesse_max:
					if _trop_vite <= 0.0 and c[1] < portee * 0.6:
						_trop_vite = 14.0
						partie.message.emit("Trop vite pour le bras : ralentis près des blocs", Jeu.TEXTE_DOUX)
					continue
				dmin = c[1]
				mieux = m
				b.base = c[0]
	elif _pleine <= 0.0 and blocs.any(func(m: Dictionary) -> bool: return coque_proche(_porteur, m.pos)[1] < portee):
		_pleine = 9.0
		partie.message.emit("Soute pleine : va vendre à un habitat", Jeu.ACCENT)
		Sons.jouer("refus", 0.6)
	if not mieux.is_empty():
		b.cible = mieux
		b.etape = Etape.VA
		b.t = 0.0
		return
	for e in partie.terrain.epaves:
		var c := coque_proche(_porteur, e.pos)
		if c[1] < portee * 0.75 and not bras.any(func(x: Dictionary) -> bool: return is_same(x.cible, e)):
			if not e.has("vit"):
				e["vit"] = Vector3.ZERO
			if (e.vit - vitesse_vaisseau()).length() < reglages().bras_vitesse_max * 0.6:
				b.cible = e
				b.base = c[0]
				b.etape = Etape.DECOUPE
				b.t = 0.0
				return

func _engranger(m: Dictionary) -> void:
	if m.has("uid"): # à plusieurs, l'hôte dit d'abord à qui il est
		if not m.has("demande"):
			m["demande"] = true
			Reseau.demander_bloc(m.uid)
		return
	m.pris = false
	var pris := Profil.ranger(m.id, m.n)
	if pris > 0:
		partie.interface.texte_flottant("+%d %s" % [pris, Profil.ressource(m.id).nom], m.pos, Profil.ressource(m.id).couleur)
		Sons.jouer("recolte", 0.45, 0.1)
		if m.id == "2_glace":
			partie.conseil("glace", "La glace se recycle en oxygène et en carburant : touche {recycler}")
	if pris >= m.n:
		_oter(m)
	else: # la soute déborde : le reste repart dériver
		m.n -= pris
		m.erase("demande")
		if Reseau.actif(): # il redevient à tout le monde, sous un autre nom
			m["uid"] = Reseau.semer(m.pos, m.id, m.n, vitesse_vaisseau() + (m.pos - _porteur.position).normalized() * 25.0)
		m.vit = vitesse_vaisseau() + (m.pos - _porteur.position).normalized() * 25.0

func _demonter(e: Dictionary) -> void:
	if is_same(prise, e):
		lacher()
	partie.terrain.epaves.erase(e)
	if Reseau.actif():
		Reseau.epave_finie(e.num)
	e.temps = -1.0
	partie.effets.etincelles(e.pos, Jeu.ACCENT, 26, 80.0, 0.9, 2.4)
	e.noeud.queue_free()
	for k in 6:
		semer(e.pos + Effets._hasard() * 14.0, "5_ferraille", [4, 3, 3, 2, 2, 1][k], e.vit + Effets._hasard() * 26.0)
	partie.message.emit("Épave découpée : les morceaux dérivent", Jeu.ACCENT)
	Sons.jouer("collision", 0.4)

# ------------------------------------------------------------------ harpon et treuil
func masse(o: Dictionary) -> float:
	return reglages().masse_unite * o.n if o.has("n") else reglages().masse_epave

func ancre() -> Vector3:
	return _porteur.position + _porteur.avant() * _porteur.demi_long * 0.6 - Vector3.UP * _porteur.demi_haut * 0.3

## Ce que le harpon toucherait en partant dans cette direction : un bloc ou une épave, ou un dictionnaire vide.
func viser(oeil: Vector3, dir: Vector3, portee: float) -> Dictionary:
	var mieux := {}
	var ecart := 0.965
	for liste in [blocs, partie.terrain.epaves]:
		for o in liste:
			if o.get("pris", false):
				continue
			var d: Vector3 = o.pos - oeil
			if o.pos.distance_to(_porteur.position) < portee and d.normalized().dot(dir) > ecart:
				ecart = d.normalized().dot(dir)
				mieux = o
	return mieux

func tirer(oeil: Vector3, dir: Vector3, portee: float) -> void:
	var o := viser(oeil, dir, portee)
	var a := ancre()
	var but: Vector3 = oeil + dir * portee
	if not o.is_empty(): # on vise là où la cible sera
		but = o.pos + (o.get("vit", Vector3.ZERO) - vitesse_vaisseau()) * a.distance_to(o.pos) / reglages().harpon_vitesse
	harpon = Harpon.VOL
	_pos_harpon = a
	_vit_harpon = (but - a).normalized() * reglages().harpon_vitesse + vitesse_vaisseau()
	longueur = portee
	Sons.jouer("lance", 0.4)

func lacher() -> void:
	prise = {}
	if harpon == Harpon.ACCROCHE or harpon == Harpon.VOL:
		harpon = Harpon.RETOUR

## Appelé par le poste Grappin : clic pour lancer, clic maintenu pour enrouler.
var _tient := false
func commander(gachette: bool, oeil: Vector3, dir: Vector3, portee: float) -> void:
	if gachette and not _tient and harpon == Harpon.RANGE:
		tirer(oeil, dir, portee)
	_tient = gachette

func _faire_harpon(delta: float) -> void:
	if harpon == Harpon.RANGE:
		return
	var a := ancre()
	match harpon:
		Harpon.VOL:
			var avant := _pos_harpon
			_pos_harpon += _vit_harpon * delta
			for liste in [blocs, partie.terrain.epaves]:
				for o in liste:
					var p := Geometry3D.get_closest_point_to_segment(o.pos, avant, _pos_harpon)
					if not o.get("pris", false) and p.distance_to(o.pos) < (o.rayon + 7.0 if o.has("n") else 26.0):
						_accrocher(o)
						break
				if harpon != Harpon.VOL:
					break
			if harpon == Harpon.VOL:
				for id in partie.terrain._voisins(_pos_harpon):
					var r := partie.terrain.rochers[id]
					if r.rayon > 0.0 and _pos_harpon.distance_to(r.pos) < r.rayon * 0.85: # la pointe ricoche sur la roche
						partie.effets.etincelles(_pos_harpon, Color("ffe795"), 8, 60.0, 0.4, 1.8)
						Sons.jouer("impact", 0.4)
						harpon = Harpon.RETOUR
						break
				if _pos_harpon.distance_to(a) > longueur:
					harpon = Harpon.RETOUR
		Harpon.ACCROCHE:
			_pos_harpon = prise.pos
			if Reseau.actif():
				Reseau.bloc_deplace(prise)
			_tirer_le_cable(delta, a)
		Harpon.RETOUR:
			var d := a - _pos_harpon
			var pas := 520.0 * delta + vitesse_vaisseau().length() * delta
			if d.length() <= pas + 4.0:
				harpon = Harpon.RANGE
			else:
				_pos_harpon += d.normalized() * pas
	_dessiner_cable(a)

func _accrocher(o: Dictionary) -> void:
	prise = o
	if not o.has("vit"):
		o["vit"] = Vector3.ZERO
	harpon = Harpon.ACCROCHE
	longueur = o.pos.distance_to(ancre())
	o.vit += _vit_harpon.normalized() * 260.0 / maxf(masse(o), 60.0) * 8.0
	partie.effets.etincelles(o.pos, Color("ffe795"), 9, 60.0, 0.4, 1.8)
	Sons.jouer("prise", 0.8)
	partie.conseil("treuil", "Accroché ! Tiens le clic pour enrouler le câble. Change de poste pour décrocher")

## Le câble ne pousse jamais, il tire : la prise et le vaisseau se rapprochent, le plus lourd bouge le moins.
func _tirer_le_cable(delta: float, a: Vector3) -> void:
	var d: Vector3 = prise.pos - a
	var l := d.length()
	var mini_cable := 14.0 if prise.has("n") else 30.0
	if _tient and longueur > mini_cable:
		longueur = maxf(minf(longueur, l + 6.0) - reglages().treuil_vitesse * delta, mini_cable)
		if _son <= 0.0:
			_son = 0.42
			Sons.jouer("treuil", 0.45, 0.06)
	if l <= longueur or l < 0.1:
		return
	var n := d / l
	var vise := -minf((l - longueur) * 3.0, reglages().treuil_vitesse * 1.2)
	var dv: float = (prise.vit - vitesse_vaisseau()).dot(n) - vise
	if dv <= 0.0:
		return
	dv *= 1.0 - exp(-6.0 * delta)
	var mo := masse(prise)
	var mv := _porteur.masse()
	prise.vit -= n * dv * mv / (mo + mv)
	# de travers, la prise se calme : elle ne tourne pas autour du vaisseau pour toujours
	var travers: Vector3 = prise.vit - vitesse_vaisseau()
	travers -= n * travers.dot(n)
	prise.vit -= travers * (1.0 - exp(-0.8 * delta))
	_porteur.vel += Vector3(n.x, 0, n.z) * dv * mo / (mo + mv)

func _dessiner_cable(a: Vector3) -> void:
	var visible_ := harpon != Harpon.RANGE
	_pointe.visible = visible_
	for c in _cable:
		c.visible = visible_
	if not visible_:
		return
	var d := _pos_harpon - a
	var l := maxf(d.length(), 0.5)
	_pointe.global_transform = Transform3D(Bras._regarder(d / l), _pos_harpon - d / l * 4.0)
	var mou := sqrt(maxf(longueur - l, 0.0)) * 1.6 if harpon == Harpon.ACCROCHE else 0.0 # câble détendu : il ondule
	var cote := d.cross(Vector3.UP).normalized()
	var avant := a
	for i in MORCEAUX_CABLE:
		var k := (i + 1.0) / MORCEAUX_CABLE
		var p := a + d * k + (cote * sin(k * TAU + partie.temps * 1.5) + Vector3.DOWN * 0.6) * sin(k * PI) * mou
		var s := p - avant
		var n := maxf(s.length(), 0.1)
		_cable[i].global_transform = Transform3D(Bras._regarder(s / n).scaled_local(Vector3(1.1, 1.1, n + 0.4)), (avant + p) * 0.5)
		avant = p
