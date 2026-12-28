## Onde de choc d'un gros vaisseau : un front qui s'étend et pousse tout ce qu'il rencontre.
class_name OndeDeChoc
extends Node3D

var partie: Partie
var source: Vaisseau      ## celui qui l'émet : il ne bouge pas
var rayon := 0.0
var portee := 460.0
var force := 100.0
var masse := 1000.0
var peer := 0             ## onde d'un autre joueur : elle ne pousse que nos vaisseaux
var _touches := {}
var _bulle: MeshInstance3D
var _matiere: StandardMaterial3D

static func lancer(p: Partie, v: Vaisseau, ou: Vector3, r: float, f: float, m: float, de := 0) -> void:
	var o := OndeDeChoc.new()
	o.partie = p
	o.source = v
	o.portee = r
	o.force = f
	o.masse = m
	o.peer = de
	o.rayon = v.demi_long * 0.5 if is_instance_valid(v) else 20.0
	p.add_child(o)
	o.position = ou
	for i in 3:
		p.effets.onde(ou + Vector3.UP * (i - 1) * 9.0, r * [0.75, 1.0, 0.75][i], Color("b4f7f5"))
	p.effets.eclair(ou, Color("b4f7f5"), 6.0, r, 0.4)
	p.camera.secouer(9.0, ou)
	Sons.jouer_ici("onde", ou, 1.0)

func _ready() -> void:
	_bulle = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 20
	s.rings = 8
	_bulle.mesh = s
	_bulle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_matiere = Effets.matiere_lumineuse(true)
	_matiere.vertex_color_use_as_albedo = false
	_bulle.material_override = _matiere
	add_child(_bulle)

func _process(delta: float) -> void:
	rayon += Physique.reglages().onde_vitesse * delta
	var part := rayon / portee
	if part >= 1.0:
		queue_free()
		return
	_bulle.scale = Vector3(rayon, rayon * 0.45, rayon)
	_matiere.albedo_color = Color(0.42, 0.85, 1.0, 0.3 * (1.0 - part))
	for i in 5: # la crête du front
		var d := Effets._hasard()
		d.y *= 0.25
		partie.effets.cube(position + d.normalized() * rayon, d * 160.0, Color("b4f7f5") if i % 2 else Color.WHITE, 0.25, 2.2)
	_pousser_les_vaisseaux()
	if peer == 0:
		_pousser_le_reste()

## Force à cette distance, et poids de ce qu'elle rencontre.
func _elan(dist: float, m: float) -> float:
	return force * lerpf(1.0, 0.3, clampf(dist / portee, 0.0, 1.0)) * clampf(pow(masse / maxf(m, 1.0), 0.25), 0.4, 2.6)

func _pousser_les_vaisseaux() -> void:
	for camp in 2:
		for v: Vaisseau in partie.flottes[camp]:
			if v == source or v.jumeau or not v.vivant or _touches.has(v) or v.fiche.conduite == DonneesVaisseau.Conduite.BASE:
				continue
			var d := v.position - position
			if d.length() - v.demi_large > rayon:
				continue
			_touches[v] = true
			if peer != 0 and Reseau.protege(v.position):
				continue
			var n := d.normalized() if d.length() > 1.0 else Vector3.RIGHT
			v.bousculer(n * _elan(d.length(), v.masse()))

func _pousser_le_reste() -> void:
	for t in partie.projectiles.tirs: # les obus sont balayés, les missiles perdent leur cible
		if t.camp == (source.camp if is_instance_valid(source) else 0) or _touches.has(t):
			continue
		var d := t.pos - position
		if d.length() > rayon:
			continue
		_touches[t] = true
		if t.arme.type == DonneesArme.Type.MISSILE and not t.perdu:
			partie.projectiles.perdre(t)
			Reseau.missile_change(t, Reseau.Missile.PERDU)
		t.vit = d.normalized() * maxf(t.vit.length(), 300.0)
		t.vie = minf(t.vie, 1.2)
	for d in partie.drones_en_vol():
		if not _touches.has(d) and d.position.distance_to(position) < rayon and not (is_instance_valid(source) and source.escadrille and d in source.escadrille.en_vol()):
			_touches[d] = true
			d.vel += (d.position - position).normalized() * force * 2.0
	partie.souffler_les_debris(position, rayon, force, _touches)
