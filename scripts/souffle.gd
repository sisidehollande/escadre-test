## Le souffle d'une bombe au sol : un front qui s'étend, pousse ce qu'il rencontre et abîme ce qui est trop près.
## Portée et force : « souffle » et « poussee » dans la fiche de l'arme. Chacun ne bouge que ses propres machines.
class_name Souffle
extends Node3D

const VITESSE := 400.0        ## du front, en unités par seconde
const DEBUT_DEGATS := 0.35    ## plus loin que cette part de la portée, il pousse sans rien casser
const DEGATS := 0.9           ## part des dégâts de la bombe, tout contre elle
const BULLES_MAX := 8

static var _bulles := 0
static var _sphere: SphereMesh

var surface: Surface
var arme: DonneesArme
var de := 0                   ## joueur qui a lâché la bombe. 0 = nous
var front := 0.0
var _t := 0.0
var _touches := {}
var _bulle: MeshInstance3D
var _matiere: StandardMaterial3D
var _terre: Array[Color] = []

static func lancer(s: Surface, ou: Vector3, a: DonneesArme, joueur: int) -> void:
	var o := Souffle.new()
	o.surface = s
	o.arme = a
	o.de = joueur
	s.add_child(o)
	o.position = ou

func _ready() -> void:
	var t := surface.trajet
	_terre = [t.sol_1, t.sol_2, t.roche_2, t.roche_3, Color("17120f")]
	var fx := surface.effets
	surface.camera.secouer(clampf(arme.poussee * 0.09, 1.0, 16.0), position)
	if arme.cratere >= 60.0:
		fx.eclair(position + Vector3.UP * 30.0, Color("ffe795"), 9.0, arme.souffle * 1.4, 0.7)
		fx.onde(position + Vector3.UP * 6.0, arme.souffle, Color("ffe795"))
		Sons.jouer_ici("explosion_grosse", position, 1.0)
	for i in int(clampf(arme.cratere * 0.55, 8.0, 70.0)): # la terre projetée
		var d := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * (0.5 + arme.cratere / 90.0)
		fx.cube(position + d * arme.cratere * 0.3 + Vector3.UP * 3.0, d * randf_range(30, 90) + Vector3.UP * randf_range(50, 110 + arme.cratere * 1.2), _terre[randi() % 5], randf_range(1.0, 2.4), randf_range(1.8, 3.0 + arme.cratere * 0.07), 1.0)
	if _bulles < BULLES_MAX and arme.souffle > 0.0:
		_bulles += 1
		if _sphere == null:
			_sphere = SphereMesh.new()
			_sphere.radius = 1.0
			_sphere.height = 2.0
			_sphere.radial_segments = 24
			_sphere.rings = 10
		_bulle = MeshInstance3D.new()
		_bulle.mesh = _sphere
		_bulle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_matiere = Effets.matiere_lumineuse(true)
		_matiere.vertex_color_use_as_albedo = false
		_bulle.material_override = _matiere
		_bulle.visible = false
		add_child(_bulle)

func _exit_tree() -> void:
	if _bulle:
		_bulles -= 1
		_bulle = null

func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_t += delta
	var fini := front >= arme.souffle
	if not fini:
		front = minf(front + VITESSE * delta, arme.souffle)
		_montrer_le_front()
		_pousser()
	elif _bulle:
		_bulle.visible = false
	if arme.cratere >= 60.0 and _t < 3.2:
		_champignon(delta)
	elif fini:
		queue_free()

func _montrer_le_front() -> void:
	var part := front / arme.souffle
	if _bulle:
		_bulle.visible = true
		_bulle.scale = Vector3(front, front * 0.7, front)
		_matiere.albedo_color = Color(1.0, 0.86, 0.66, 0.20 * (1.0 - part))
	for i in int(clampf(arme.souffle * 0.035, 3.0, 13.0)): # la poussière court au ras du sol
		var a := randf() * TAU
		var d := Vector3(sin(a), 0, cos(a))
		var p := position + d * front
		p.y = surface.relief.hauteur(p.x, p.z) + 2.0
		if absf(p.y - position.y) < 160.0:
			surface.effets.cube(p, d * randf_range(60, 150) * (1.1 - part) + Vector3.UP * randf_range(10, 44), _terre[randi() % 3], randf_range(0.5, 1.2), randf_range(2.0, 4.6))

## Une colonne de fumée, puis un chapeau qui roule sur lui-même.
func _champignon(delta: float) -> void:
	var haut := minf(_t * 95.0, 190.0)
	for i in int(ceil(delta * 230.0)):
		var a := randf() * TAU
		var d := Vector3(sin(a), 0, cos(a))
		if randf() < 0.4:
			surface.effets.cube(position + d * randf_range(4, 20) + Vector3.UP * randf() * haut, d * 6.0 + Vector3.UP * randf_range(20, 60), _terre[randi() % 5] if randf() < 0.7 else Color("d6731f"), randf_range(1.2, 2.2), randf_range(5.0, 11.0))
		else:
			surface.effets.cube(position + d * randf_range(18, 84) * minf(_t * 0.8, 1.0) + Vector3.UP * (haut + randf_range(-12, 14)), d * randf_range(10, 34) + Vector3.UP * randf_range(4, 26), [Color("433533"), Color("67534b"), Color("d6731f"), Color("f5ad38"), Color("282126")][randi() % 5 if _t < 1.4 else (randi() % 2) * 4], randf_range(1.2, 2.6), randf_range(6.0, 13.0))

# ------------------------------------------------------------------ ce qu'il touche
func _pousser() -> void:
	var ami := de == 0 or Reseau.allie(de)
	if de != 0 and not ami and not Reseau.reglages().pvp:
		return
	for m: Machine in surface.machines.duplicate():
		if _touches.has(m) or not m.vivant or m is Porteur and not m.pilote:
			continue
		var c := TirsSol.centre_de(m)
		var dist := maxf(c.distance_to(position) - m.demi_large, 0.0)
		if dist > front:
			continue
		_touches[m] = true
		if surface.a_couvert(c, position, 0, de) or surface.poste_habite(c):
			continue
		var f := 1.0 - dist / arme.souffle
		var n := (c - position).normalized()
		if not m is Porteur and not (m is Giravion and m.en_vol()): # au sol, il est surtout soulevé
			n = (Vector3(n.x, 0.0, n.z).normalized() + Vector3.UP * 0.45).normalized()
		m.bousculer(n * arme.poussee * f * legerete(m))
		if m.conduit:
			surface.camera.secouer(clampf(arme.poussee * f * 0.12, 1.0, 14.0), m.position)
		# les nôtres : seulement ce qui vole trop bas au-dessus de sa propre bombe
		var d := arme.degats * DEGATS * pow(clampf((f - DEBUT_DEGATS) / (1.0 - DEBUT_DEGATS), 0.0, 1.0), 1.5)
		if d < 1.0 or de != 0 and ami or de == 0 and not (m is Porteur or m is Giravion):
			continue
		if de != 0:
			Reseau.rendre_hostile(de)
			m.set_meta("tireur", [de, Reseau.horloge()])
			d *= Reseau.reglages().degats_joueurs
		if m is Porteur:
			m.abattre(d, c - n * m.demi_large * 0.6)
		else:
			m.blesser(d, c)
	for h in surface.hostiles: # les légers sont projetés, leur maître s'en occupe
		if not _touches.has(h) and not h.distant and not h.fixe() and h.position.distance_to(position) < front:
			_touches[h] = true
			h.vit += Machine._plat(h.position - position).normalized() * arme.poussee * (1.0 - front / arme.souffle) * 1.4
	for d in surface.drones_en_vol():
		if not _touches.has(d) and d.position.distance_to(position) < front:
			_touches[d] = true
			d.vel += (d.position - position).normalized() * arme.poussee * (1.0 - front / arme.souffle) * 1.6

## Un petit vaisseau s'envole, un géant bouge à peine.
static func legerete(m: Machine) -> float:
	if m is Porteur:
		return clampf(pow(150.0 / maxf(m.masse_vide, 1.0), 0.35), 0.3, 1.6)
	return clampf(pow(3.0 / maxf(m.fiche.masse, 0.1), 0.4), 0.45, 1.6)
