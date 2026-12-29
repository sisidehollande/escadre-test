## Ce qui donne la vitesse à l'œil quand on conduit au sol : cailloux qui défilent et traînées d'air.
## Tout se passe dans la carte graphique : les objets se replacent seuls autour de la caméra.
class_name Defilement
extends Node3D

const CAILLOUX := 2600
const TRAINEES := 130

var _sol := ShaderMaterial.new()
var _air := ShaderMaterial.new()
var _trainees: MultiMeshInstance3D
var _cailloux: MultiMeshInstance3D
var _vit := Vector3.ZERO
## Plantes autour de la caméra : autant de rangs que de colonnes.
const COTE := 104
var _pousses := ShaderMaterial.new()
var _cultures: MultiMeshInstance3D

var _relief: Relief
var _t_trous := 0.0

## Ni cailloux ni plantes dans un cratère.
func _voir_les_trous(oeil: Vector3) -> void:
	var l := _relief.trous_pres(oeil, 32)
	var n := l.size()
	l.resize(32)
	for m in [_sol, _pousses]:
		if m.shader:
			m.set_shader_parameter("trous", l)
			m.set_shader_parameter("nb_trous", n)

func installer(r: Relief) -> void:
	_relief = r
	var haut := ImageTexture.create_from_image(Image.create_from_data(r.nz, r.nx, false, Image.FORMAT_RF, r._h.to_byte_array()))
	_sol.shader = preload("res://shaders/cailloux.gdshader")
	_sol.set_shader_parameter("hauteurs", haut)
	_sol.set_shader_parameter("demi", r.demi)
	_sol.set_shader_parameter("pas_grille", Relief.CASE)
	_sol.set_shader_parameter("teinte_1", r.trajet.roche_1)
	_sol.set_shader_parameter("teinte_2", r.trajet.sol_3.lightened(0.25))
	_sol.set_shader_parameter("teinte_3", r.trajet.roche_3)
	_cailloux = _semer(CAILLOUX, _sol)
	_air.shader = preload("res://shaders/trainees.gdshader")
	_air.set_shader_parameter("teinte", r.trajet.flocons)
	_trainees = _semer(TRAINEES, _air)
	if not r.plaines.is_empty() and (r.trajet.champs > 0.0 or r.trajet.sauvage == DonneesTrajet.Sauvage.PRAIRIE):
		_planter(r, haut)
	Video.change.connect(_regler)
	_regler()

func _regler() -> void:
	_cailloux.multimesh.visible_instance_count = int(CAILLOUX * Video.niveau().decor)
	_trainees.multimesh.visible_instance_count = int(TRAINEES * maxf(Video.niveau().decor, 0.4))
	if _cultures: # moins de décor : la même densité, moins loin
		var n := int(COTE * sqrt(maxf(Video.niveau().decor, 0.12)))
		if _cultures.multimesh.instance_count != n * n:
			_cultures.multimesh.instance_count = n * n
			for i in n * n:
				_cultures.multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		_pousses.set_shader_parameter("cote", n)

## Blés, lichens, herbes : deux feuilles croisées par plante, posées par la carte graphique là où le terrain dit qu'il y a un champ.
func _planter(r: Relief, haut: Texture2D) -> void:
	_pousses.shader = preload("res://shaders/cultures.gdshader")
	_pousses.set_shader_parameter("hauteurs", haut)
	_pousses.set_shader_parameter("champs", ImageTexture.create_from_image(Image.create_from_data(r.nz, r.nx, false, Image.FORMAT_R8, r._champs)))
	_pousses.set_shader_parameter("demi", r.demi)
	_pousses.set_shader_parameter("pas_grille", Relief.CASE)
	_pousses.set_shader_parameter("marche", Relief.PAS)
	var t := r.trajet
	var c := PackedColorArray()
	for i in 4:
		c.append(t.cultures[i] if i < t.cultures.size() else t.chemin)
	c.append(t.couleur_sauvage.lightened(0.12))
	_pousses.set_shader_parameter("couleurs", c)
	_pousses.set_shader_parameter("tailles", PackedFloat32Array([t.hauteur_cultures.x, t.hauteur_cultures.y, t.hauteur_cultures.z, t.hauteur_cultures.w, t.hauteur_herbe]))
	var m := ArrayMesh.new()
	var som := PackedVector3Array()
	var ind := PackedInt32Array()
	for k in 2:
		var d := Vector3(0.2, 0, 0) if k == 0 else Vector3(0, 0, 0.2)
		var n := som.size()
		som.append_array([-d * 0.8, d * 0.8, d * 0.45 + Vector3.UP, -d * 0.45 + Vector3.UP])
		ind.append_array([n, n + 1, n + 2, n, n + 2, n + 3])
	var tab := []
	tab.resize(Mesh.ARRAY_MAX)
	tab[Mesh.ARRAY_VERTEX] = som
	tab[Mesh.ARRAY_INDEX] = ind
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tab)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = m
	_cultures = MultiMeshInstance3D.new()
	_cultures.multimesh = mm
	_cultures.material_override = _pousses
	_cultures.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cultures.custom_aabb = AABB(Vector3.ONE * -20000, Vector3.ONE * 40000)
	_cultures.visible = false
	add_child(_cultures)

func _semer(n: int, mat: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var b := BoxMesh.new()
	b.size = Vector3.ONE
	mm.mesh = b
	mm.instance_count = n
	for i in n:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(randf(), randf(), randf(), randf()))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3.ONE * -20000, Vector3.ONE * 40000)
	mi.visible = false
	add_child(mi)
	return mi

## À appeler à chaque image. « vit » est la vitesse de la machine conduite.
func suivre(oeil: Vector3, vit: Vector3, actif: bool, delta: float, haut := 0.0, passant := Vector3.INF, vent := Vector3.ZERO) -> void:
	if _cultures:
		_cultures.visible = haut < 260.0
		_pousses.set_shader_parameter("centre", oeil)
		_pousses.set_shader_parameter("passant", passant if passant != Vector3.INF else Vector3.ONE * 99999.0)
		_pousses.set_shader_parameter("souffle", clampf(vent.length() / 110.0, 0.06, 1.0))
		_pousses.set_shader_parameter("sens_vent", Vector2(vent.x, vent.z).normalized())
	_t_trous -= delta
	if _t_trous <= 0.0:
		_t_trous = 0.3
		_voir_les_trous(oeil)
	_vit = _vit.lerp(vit, 1.0 - exp(-7.0 * delta))
	var v := _vit.length()
	_cailloux.visible = actif
	_trainees.visible = actif and v > 70.0
	_sol.set_shader_parameter("centre", oeil)
	_sol.set_shader_parameter("rayon", 300.0 + haut * 2.4) # vu de plus haut, il en faut plus loin, et de plus gros
	_sol.set_shader_parameter("grossir", 1.0 + haut / 70.0)
	_air.set_shader_parameter("echelle", 1.0 + clampf(haut / 90.0, 0.0, 1.3))
	_air.set_shader_parameter("centre", oeil + _vit * 0.12)
	_air.set_shader_parameter("sens", _vit / maxf(v, 0.1))
	_air.set_shader_parameter("force", clampf((v - 70.0) / 330.0, 0.0, 1.0))
