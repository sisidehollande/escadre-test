## Balise d'une base du joueur : un mât lumineux et une colonne de lumière, visibles de loin.
## Sert sur les planètes vues de l'espace, et au sol.
class_name Balise
extends Node3D

const COULEUR := Color("b4f7f5")

var _colonne: MeshInstance3D
var _lampe: MeshInstance3D
var _mat: StandardMaterial3D
var _t := 0.0
var _large := 1.0

## haut : longueur de la colonne de lumière. taille : grosseur de la lampe.
func installer(haut: float, taille: float, couleur := COULEUR) -> void:
	_large = taille
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.albedo_color = Color(couleur, 0.35)
	_colonne = _boite(Vector3(taille * 0.35, haut, taille * 0.35), _mat)
	_colonne.position.y = haut * 0.5
	var plein := StandardMaterial3D.new()
	plein.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	plein.albedo_color = couleur
	_lampe = _boite(Vector3.ONE * taille, plein)
	_lampe.rotation = Vector3(PI / 4.0, 0, PI / 4.0)

func _boite(t: Vector3, m: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = BoxMesh.new()
	n.mesh.size = t
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n

func _process(delta: float) -> void:
	_t += delta
	var k := 0.5 + 0.5 * sin(_t * 2.4)
	_mat.albedo_color.a = 0.16 + 0.26 * k
	_lampe.rotate_y(delta * 1.2)
	_lampe.scale = Vector3.ONE * (0.85 + 0.35 * k)

## Petite maison dessinée à la main : l'icône des bases, partout la même.
static func icone(d: CanvasItem, p: Vector2, c := COULEUR) -> void:
	d.draw_rect(Rect2(p + Vector2(-1, -4), Vector2(2, 1)), c)
	d.draw_rect(Rect2(p + Vector2(-2, -3), Vector2(4, 1)), c)
	d.draw_rect(Rect2(p + Vector2(-3, -2), Vector2(6, 1)), c)
	d.draw_rect(Rect2(p + Vector2(-2, -1), Vector2(4, 3)), c)
