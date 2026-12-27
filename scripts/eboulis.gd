## Récolte au sol. Les blocs arrachés par les méchas tombent, rebondissent et roulent dans la pente ;
## un bras les ramasse un par un et les jette dans la hotte. Le vaisseau descend une benne au bout d'un câble
## pour les remonter. Réglages : donnees/recolte.tres
class_name Eboulis
extends Node3D

enum Benne { RANGEE, DESCEND, AU_SOL, MONTE }

const BLOCS_MAX := 120

var convoi: Convoi
var blocs: Array[Dictionary] = [] ## {noeud, pos, vit, n, cristal, rayon, pose, pris}
var vols: Array[Dictionary] = []  ## blocs jetés vers la benne ou un dépôt : {noeud, de, vers, t}
var benne := Benne.RANGEE
var contenu := 0.0
var contenu_cristal := 0.0
var _noeud: Node3D
var _cable: MeshInstance3D
var _tas: MeshInstance3D
var _pos := Vector3.ZERO
var _derniere := 0.0
var _son := 0.0

func installer(c: Convoi) -> void:
	convoi = c

func matiere(cristal: bool) -> String:
	if cristal:
		return "9_cristal"
	var s := convoi as Surface
	return s.planete.ressource if s and s.planete else "1_fer"

# ------------------------------------------------------------------ blocs
func lacher(p: Vector3, vit: Vector3, n: float, cristal: bool) -> void:
	if n <= 0.01:
		return
	if blocs.size() >= BLOCS_MAX:
		for b in blocs:
			if not b.pris:
				_oter(b)
				break
	var noeud := Recolte.bloc(matiere(cristal), n)
	noeud.scale *= 0.85
	noeud.position = p
	add_child(noeud)
	blocs.append({"noeud": noeud, "pos": p, "vit": vit, "n": n, "cristal": cristal, "rayon": 4.0 * noeud.scale.x, "pose": false, "pris": false, "rebonds": 0})

func _oter(b: Dictionary) -> void:
	b.noeud.queue_free()
	b.n = 0.0
	for i in blocs.size():
		if is_same(blocs[i], b):
			blocs.remove_at(i)
			return

## Bloc libre le plus proche de p, ou dictionnaire vide.
func proche(p: Vector3, portee: float) -> Dictionary:
	var mieux := {}
	for b in blocs:
		var d := Machine._plat(b.pos - p).length()
		if not b.pris and d < portee and absf(b.pos.y - p.y) < 45.0 and (b.pose or b.vit.length() < 40.0):
			portee = d
			mieux = b
	return mieux

## Le bras du mécha a pris le bloc : il n'existe plus au sol.
func prendre(b: Dictionary) -> Dictionary:
	blocs = blocs.filter(func(x: Dictionary) -> bool: return not is_same(x, b))
	return {"noeud": b.noeud, "n": b.n, "cristal": b.cristal, "de": b.pos}

func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	var reg := Recolte.reglages()
	var rel := convoi.relief
	_son -= delta
	for b in blocs:
		if b.pris or b.pose:
			continue
		b.vit.y -= reg.gravite * convoi.trajet.gravite * delta
		b.pos += b.vit * delta
		var sol: float = rel.hauteur(b.pos.x, b.pos.z) + b.rayon * 0.7
		if b.pos.y < sol:
			b.pos.y = sol
			var pente := Vector3(rel.hauteur(b.pos.x - 6.0, b.pos.z) - rel.hauteur(b.pos.x + 6.0, b.pos.z), 0, rel.hauteur(b.pos.x, b.pos.z - 6.0) - rel.hauteur(b.pos.x, b.pos.z + 6.0)) / 12.0
			if b.vit.y < -22.0 and b.rebonds < 3: # il rebondit
				b.rebonds += 1
				if _son <= 0.0:
					_son = 0.09
					Sons.jouer_ici("chute", b.pos, clampf(-b.vit.y / 90.0, 0.2, 0.7))
				convoi.effets.cube(b.pos, Vector3(randf_range(-9, 9), 10, randf_range(-9, 9)), convoi.trajet.sol_2, 0.5, 1.8)
				b.vit = Vector3(b.vit.x * 0.65, -b.vit.y * 0.32, b.vit.z * 0.65) + pente * 22.0
			else: # puis il roule dans la pente, jusqu'à s'arrêter
				b.vit.y = 0.0
				b.vit += pente * 70.0 * delta if pente.length() > 0.35 else Vector3.ZERO
				b.vit *= exp(-3.2 * delta)
				b.pose = b.vit.length() < 3.0
		var plat := Machine._plat(b.vit)
		if plat.length() > 1.0:
			b.noeud.global_rotate(plat.cross(Vector3.UP).normalized() * -1.0, plat.length() / maxf(b.rayon, 1.0) * delta)
		b.noeud.position = b.pos
	for i in range(vols.size() - 1, -1, -1):
		var o := vols[i]
		o.t += delta / 0.55
		o.noeud.position = o.de.lerp(o.vers, o.t) + Vector3.UP * sin(minf(o.t, 1.0) * PI) * 16.0
		o.noeud.rotate_x(delta * 5.0)
		if o.t >= 1.0:
			o.noeud.queue_free()
			vols.remove_at(i)
			Sons.jouer_ici("chute", o.vers, 0.35)
	_faire_benne(delta)

## Un bloc jeté en cloche, pour l'œil. Le compte est tenu par la surface.
func jeter(de: Vector3, vers: Vector3, n: float, cristal: bool) -> void:
	var noeud := Recolte.bloc(matiere(cristal), n)
	noeud.scale *= 0.85
	noeud.position = de
	add_child(noeud)
	vols.append({"noeud": noeud, "de": de, "vers": vers, "t": 0.0})

# ------------------------------------------------------------------ benne au bout du câble
func _creer_benne() -> void:
	_noeud = Node3D.new()
	add_child(_noeud)
	var b := Bras.piece("benne")
	b.position.y = 6.3
	_noeud.add_child(b)
	_tas = MeshInstance3D.new()
	_tas.mesh = BoxMesh.new()
	_noeud.add_child(_tas)
	_cable = MeshInstance3D.new()
	_cable.mesh = BoxMesh.new()
	_cable.mesh.size = Vector3.ONE
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("8393a8")
	_cable.material_override = mat
	add_child(_cable)

## Un mécha attend sous le vaisseau : on descend la benne près de lui. Renvoie vrai quand elle est prête à recevoir.
func appeler(m: Vector3) -> bool:
	_derniere = 1.2
	if benne == Benne.RANGEE:
		var v := (convoi as Surface).porteur
		if v == null:
			return false
		if _noeud == null:
			_creer_benne()
		var d := Machine._plat(m - v.position)
		_pos = v.position + (d.normalized() * minf(d.length() - 46.0, v.demi_large + 30.0) if d.length() > 50.0 else Vector3(sin(v.cap + PI / 2), 0, cos(v.cap + PI / 2)) * 46.0)
		_pos.y = v.position.y - 6.0
		benne = Benne.DESCEND
		_noeud.visible = true
		_cable.visible = true
	return benne == Benne.AU_SOL and contenu < limite()

## Ce que la benne peut prendre : pas plus que la place qui reste en soute (quatre unités brutes en donnent une).
func limite() -> float:
	var l := Recolte.reglages().benne_contenu
	return minf(l, (Profil.places() - Profil.charge()) * 4.0) if Jeu.aventure else l

func fond() -> Vector3:
	return _pos + Vector3.UP * 5.0

func remplir(q: float, cristal: float) -> void:
	contenu += q
	contenu_cristal += cristal

func _faire_benne(delta: float) -> void:
	if benne == Benne.RANGEE:
		return
	var s := convoi as Surface
	var v := s.porteur
	if v == null or s.en_transit:
		vider_benne()
		return
	_derniere -= delta
	var reg := Recolte.reglages()
	var sol := convoi.relief.hauteur(_pos.x, _pos.z)
	match benne:
		Benne.DESCEND:
			_pos.y = move_toward(_pos.y, sol, reg.benne_vitesse * delta)
			_grincer()
			if _pos.y <= sol + 0.5:
				benne = Benne.AU_SOL
				Sons.jouer_ici("chute", _pos, 0.7)
				for i in 8:
					convoi.effets.cube(_pos + Vector3(randf_range(-14, 14), 1, randf_range(-10, 10)), Vector3(randf_range(-20, 20), 9, randf_range(-20, 20)), convoi.trajet.sol_2, 0.6, 2.4)
		Benne.AU_SOL:
			_pos.y = sol
			if contenu >= limite() - 0.01 or _derniere <= 0.0 or Machine._plat(v.position - _pos).length() > v.demi_long + 130.0:
				benne = Benne.MONTE
		Benne.MONTE:
			_pos.y += reg.benne_vitesse * delta * (0.75 if contenu > 1.0 else 1.3)
			var but := v.position
			_pos.x = lerpf(_pos.x, but.x, 1.0 - exp(-1.2 * delta))
			_pos.z = lerpf(_pos.z, but.z, 1.0 - exp(-1.2 * delta))
			_grincer()
			if _pos.y >= v.position.y - 6.0:
				vider_benne()
				return
	_noeud.position = _pos + (Vector3(sin(convoi.temps * 2.1), 0, cos(convoi.temps * 1.7)) * 1.4 if benne != Benne.AU_SOL else Vector3.ZERO)
	var haut := v.position + Vector3.DOWN * 4.0
	var bas := _noeud.position + Vector3.UP * 15.0
	var d := haut - bas
	_cable.visible = d.length() > 1.0
	if _cable.visible:
		_cable.global_transform = Transform3D(Bras._regarder(d.normalized()).scaled_local(Vector3(1.0, 1.0, d.length())), (haut + bas) * 0.5)
	var part := clampf(contenu / reg.benne_contenu, 0.0, 1.0)
	_tas.visible = part > 0.02
	_tas.mesh.size = Vector3(25.0, 1.0 + 11.0 * part, 17.0)
	_tas.position.y = 2.0 + (1.0 + 11.0 * part) * 0.5
	_tas.material_override = Recolte.teinte(matiere(contenu_cristal > contenu * 0.5))

func _grincer() -> void:
	if _son <= 0.0:
		_son = 0.42
		Sons.jouer_ici("treuil", _pos, 0.6)

## La benne est à bord : le minerai entre en soute.
func vider_benne() -> void:
	if contenu > 0.0:
		(convoi as Surface).encaisser_benne(contenu, contenu_cristal, _pos)
	contenu = 0.0
	contenu_cristal = 0.0
	benne = Benne.RANGEE
	if _noeud:
		_noeud.visible = false
		_cable.visible = false
