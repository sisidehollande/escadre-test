## Un bâtiment de la colonie : il tombe du vaisseau, se déploie, puis travaille s'il a du courant.
class_name Batiment
extends Node3D

enum Etape { CHUTE, DEPLOIEMENT, EN_SERVICE }

var surface: Surface
var fiche: DonneesBatiment
var etape := Etape.CHUTE
var coque := 100.0
var alimente := false
var relie := false
var rayon := 24.0
var gisement: Dictionary = {}
var voisin := 0            ## joueur à qui il appartient. 0 = à nous
var n_voisin := 0
var dossier := {}          ## Aventure : ses données dans la base (voir colonie.gd)
var vivant: bool:
	get:
		return coque > 0.0
var volant := false
var _canon: Node3D
var _tir := 0.0

var _corps: MeshInstance3D
var _matiere: ShaderMaterial
var _depart := Vector3.ZERO
var _sol := Vector3.ZERO
var _t := 0.0
var _eclat := 0.0
var _travail := 0.0

func installer(s: Surface, f: DonneesBatiment, sol: Vector3, depuis: Vector3) -> void:
	surface = s
	fiche = f
	coque = f.coque
	var mod := LecteurVox.charger(f.modele)
	rayon = maxf(mod.taille.x, mod.taille.z) * 0.5
	_sol = sol
	_depart = depuis
	position = depuis
	_matiere = ShaderMaterial.new()
	_matiere.shader = preload("res://shaders/voxel.gdshader")
	_corps = MeshInstance3D.new()
	_corps.mesh = mod.maillage
	_corps.material_override = _matiere
	_corps.position.y = mod.taille.y * 0.42
	add_child(_corps)
	var socle := MeshInstance3D.new() # comble le vide sous le bâtiment quand le sol penche
	var b := BoxMesh.new()
	b.size = Vector3(mod.taille.x * 0.86, 16.0, mod.taille.z * 0.86)
	socle.mesh = b
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("283044")
	m.roughness = 1.0
	socle.material_override = m
	socle.position.y = -7.9
	add_child(socle)
	if f.arme:
		_canon = Node3D.new()
		var a := MeshInstance3D.new()
		a.mesh = LecteurVox.charger(f.arme.modele, true).maillage
		a.material_override = _matiere
		a.scale = Vector3.ONE * 1.3
		_canon.add_child(a)
		_canon.position.y = mod.taille.y + 2.0
		add_child(_canon)
	rotation.y = snappedf(randf() * TAU, PI / 2)
	scale = Vector3(0.55, 0.55, 0.55)

## Déjà construit lors d'une visite précédente : il est là tout de suite.
func reprendre(d: Dictionary) -> void:
	dossier = d
	etape = Etape.EN_SERVICE
	position = _sol
	scale = Vector3.ONE
	rotation.y = d.angle
	coque = d.coque * fiche.coque
	alimente = d.alimente

func vitesse_reelle() -> Vector3:
	return Vector3.ZERO

## Hauteur au-dessus de laquelle on passe par-dessus.
func hauteur() -> float:
	return LecteurVox.charger(fiche.modele).taille.y * 0.8

func en_service() -> bool:
	return etape == Etape.EN_SERVICE

func blesser(d: float) -> void:
	if voisin != 0:
		Reseau.sol.blesser_voisin(voisin, n_voisin, SolPartage.Quoi.BATIMENT, d, position)
		return
	coque -= d
	_eclat = 0.6
	surface.effets.etincelles(position + Vector3.UP * 18.0, Color("f5ad38"), 8, 50.0, 0.5, 2.0)
	if coque <= 0.0:
		surface.effets.explosion(position + Vector3.UP * 14.0, rayon, LecteurVox.charger(fiche.modele).couleurs)
		surface.perdre_batiment(self)

func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_t += delta
	match etape:
		Etape.CHUTE:
			var k := minf(_t / 1.5, 1.0)
			position = _depart.lerp(_sol, k * k)
			position.x = lerpf(_depart.x, _sol.x, k)
			position.z = lerpf(_depart.z, _sol.z, k)
			if k > 0.55: # rétrofusées
				for i in 2:
					surface.effets.cube(position + Vector3(randf_range(-8, 8), -4, randf_range(-8, 8)), Vector3(randf_range(-10, 10), -60, randf_range(-10, 10)), [Color("ffe795"), Color("f5ad38")][randi() % 2], 0.35, 2.6)
			if k >= 1.0:
				etape = Etape.DEPLOIEMENT
				_t = 0.0
				position = _sol
				for i in 24:
					var a := TAU * i / 24.0
					surface.effets.cube(_sol + Vector3(sin(a), 0.1, cos(a)) * rayon * 0.7, Vector3(sin(a), 0.4, cos(a)) * randf_range(35, 70), surface.trajet.sol_2, 0.9, 3.4)
				surface.camera.secouer(3.0, _sol)
				Sons.jouer_ici("impact", _sol, 0.9)
		Etape.DEPLOIEMENT:
			var k := minf(_t / 1.3, 1.0)
			var e := 1.0 - pow(1.0 - k, 3.0)
			scale = Vector3(lerpf(0.55, 1.0, e), lerpf(0.12, 1.0, k), lerpf(0.55, 1.0, e))
			if k >= 1.0:
				etape = Etape.EN_SERVICE
				scale = Vector3.ONE
				if voisin == 0:
					surface.batiment_pret(self)
		Etape.EN_SERVICE:
			_travailler(delta)
	_eclat = maxf(_eclat - delta * 3.0, 0.0)
	_matiere.set_shader_parameter("eclat", _eclat)
	_matiere.set_shader_parameter("degats", clampf(1.0 - coque / fiche.coque, 0.0, 1.0) * 0.8)
	_matiere.set_shader_parameter("lueur", 1.5 if alimente or etape != Etape.EN_SERVICE else 0.15)

func _travailler(delta: float) -> void:
	if voisin != 0: # il travaille chez son propriétaire : ici, on le voit faire
		if alimente and fiche.role == DonneesBatiment.Role.FOREUSE:
			_corps.position.y += sin(surface.temps * 30.0) * 0.06
			if randf() < delta * 9.0:
				surface.effets.cube(position + Vector3(randf_range(-5, 5), 3, randf_range(-5, 5)), Vector3(randf_range(-14, 14), randf_range(15, 34), randf_range(-14, 14)), [Color("67534b"), Color("f5ad38"), Color("8e7763")][randi() % 3], 0.8, 2.2)
		elif alimente and fiche.role == DonneesBatiment.Role.TOURELLE:
			_defendre(delta)
		return
	if surface.blizzard > 0.5:
		var e := surface.relief.exposition(position)
		if e > 0.6:
			coque -= (e - 0.6) * 3.0 * surface.blizzard * delta
			if coque <= 0.0:
				blesser(1.0)
				return
	if not alimente:
		return
	_travail += delta
	match fiche.role:
		DonneesBatiment.Role.FOREUSE:
			if gisement.is_empty() or gisement.stock <= 0.0 and dossier.is_empty():
				return
			_corps.position.y += sin(surface.temps * 30.0) * 0.06
			if randf() < delta * 9.0:
				surface.effets.cube(position + Vector3(randf_range(-5, 5), 3, randf_range(-5, 5)), Vector3(randf_range(-14, 14), randf_range(15, 34), randf_range(-14, 14)), [Color("67534b"), Color("f5ad38"), Color("8e7763")][randi() % 3], 0.8, 2.2)
			if not dossier.is_empty(): # en Aventure, c'est la base qui compte le minerai
				return
			var periode := 5.0
			if _travail >= periode:
				_travail -= periode
				var q := minf(fiche.production / 60.0 * periode, gisement.stock)
				gisement.stock -= q
				surface.extraire(q, position + Vector3.UP * 40.0)
				if gisement.stock <= 0.0:
					surface.message.emit("Gisement épuisé", Jeu.ACCENT)
		DonneesBatiment.Role.ATELIER:
			if randf() < delta * 7.0 and float(dossier.get("t", 0.0)) > 0.0:
				surface.effets.cube(position + Vector3(12, 66, 11).rotated(Vector3.UP, rotation.y), Vector3(randf_range(-5, 5), randf_range(16, 30), randf_range(-5, 5)), [Color("5c6b83"), Color("8393a8"), Color("f5ad38")][randi() % 3], 1.6, randf_range(2.0, 4.0))
		DonneesBatiment.Role.TOURELLE:
			_defendre(delta)
		DonneesBatiment.Role.ABRI:
			for m in surface.vivantes():
				if not m.volant and m.position.distance_to(position) < fiche.rayon_effet:
					m.energie = minf(m.energie + m.fiche.energie * 0.05 * delta, m.fiche.energie)
					m.coque = minf(m.coque + m.fiche.coque * 0.02 * delta, m.fiche.coque)
			for b in surface.batiments:
				if b.en_service() and b.position.distance_to(position) < fiche.rayon_effet:
					b.coque = minf(b.coque + b.fiche.coque * 0.012 * delta, b.fiche.coque)

func _defendre(delta: float) -> void:
	_tir -= delta
	if surface.tirs == null or fiche.arme == null:
		return
	var bouche := position + Vector3.UP * (_canon.position.y + 1.0)
	var h := surface.hostile_proche(position, fiche.rayon_effet)
	if h == null or not surface.voit(bouche, TirsSol.centre_de(h)):
		return
	var dir := (Surface.anticiper(bouche, TirsSol.centre_de(h), h.vit, fiche.arme) - bouche).normalized()
	_canon.global_basis = _canon.global_basis.orthonormalized().slerp(Basis.looking_at(dir, Vector3.UP), 1.0 - exp(-8.0 * delta))
	if _tir <= 0.0 and voisin == 0:
		_tir = fiche.arme.cadence
		surface.tirs.tirer(fiche.arme, bouche + dir * 18.0, dir, 0, 1.0, h, Vector3.ZERO)
		surface.effets.etincelles(bouche + dir * 20.0, fiche.arme.couleur, 3, 30.0, 0.14, 1.8)
		Sons.jouer_ici(fiche.arme.son, bouche, 0.5)
