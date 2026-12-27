## Roue d'ordres : on garde la touche enfoncée, on pousse la souris vers un ordre, on relâche.
## La molette choisit à qui l'on parle. La même roue sert dans l'espace (consignes_vol.gd) et au sol (consignes_sol.gd).
class_name RoueOrdres
extends Control

const RAYON := 74.0
const CREUX := 30.0
## Hors multijoueur, le temps ralentit pendant qu'on choisit.
const RALENTI := 0.35

## Dessins de 7 x 7 pixels. Pour un nouvel ordre : une ligne ici, et une dans ORDRES du fichier de consignes.
const ICONES := {
	"attaquer": ["...#...", ".#####.", ".#...#.", "##.#.##", ".#...#.", ".#####.", "...#..."],
	"chasser": ["#.....#", "##...##", ".##.##.", "..###..", ".##.##.", "##...##", "#.....#"],
	"escorter": ["...#...", "..###..", ".##.##.", "...#...", "..###..", ".##.##.", "##...##"],
	"tenir": [".#####.", ".#...#.", ".#.#.#.", ".#.#.#.", ".#...#.", "..#.#..", "...#..."],
	"miner": ["..###..", "....##.", "...#.##", "..#...#", ".#....#", "#......", "......."],
	"patrouiller": ["..###..", ".#...#.", "#....##", "#...###", "#....#.", ".#...#.", "..###.."],
	"rentrer": ["...#...", "...#...", "#..#..#", ".#.#.#.", "..###..", "...#...", "#######"],
	"lancer": ["...#...", "..###..", ".#.#.#.", "#..#..#", "...#...", ".......", "#######"],
	"explorer": [".......", "..###..", ".#...#.", "#..#..#", ".#...#.", "..###..", "......."],
	"danger": ["...#...", "..#.#..", "..#.#..", ".#.#.#.", ".#.#.#.", "#.....#", "###.###"],
	"ici": ["..###..", ".#...#.", ".#.#.#.", ".#...#.", "..#.#..", "..#.#..", "...#..."],
	"arrive": ["#...#..", ".#...#.", "..#...#", "...#...", "..#...#", ".#...#.", "#...#.."],
	"aide": ["..###..", "..#.#..", "###.###", "#.....#", "###.###", "..#.#..", "..###.."],
	"appeler": ["#.....#", ".#...#.", "..#.#..", "...#...", "..###..", ".#####.", "#######"],
}

## Celui qui connaît les ordres : ordres() -> [{id, nom, detail, non}], groupes() -> [{nom, qui}], donner(id, qui).
## « non » : pourquoi c'est impossible, vide si c'est possible.
var consignes: Object
var ouverte := false
var _doigt := Vector2.ZERO
var _groupe := 0
var _choix := -1
var _liste: Array = []
var _groupes: Array = []
var _t := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 5
	visible = false

func _exit_tree() -> void:
	if ouverte:
		fermer()

func ouvrir() -> bool:
	_groupes = consignes.groupes()
	if _groupes.is_empty():
		return false
	ouverte = true
	visible = true
	_groupe = mini(_groupe, _groupes.size() - 1)
	_doigt = Vector2.ZERO
	_choix = -1
	_t = 0.0
	_relire()
	if not Reseau.actif():
		Engine.time_scale = RALENTI
	Sons.jouer("clic", 0.6)
	return true

func fermer() -> void:
	ouverte = false
	visible = false
	Engine.time_scale = 1.0

## On relâche la touche : l'ordre montré part. Au centre, rien ne se passe.
func valider() -> void:
	if not ouverte:
		return
	var o: Dictionary = _liste[_choix] if _choix >= 0 else {}
	var qui: Array = _groupes[_groupe].qui
	fermer()
	if o.is_empty():
		return
	if o.non != "":
		Sons.jouer("refus", 0.6)
		return
	consignes.donner(o.id, qui)

func _relire() -> void:
	_liste = consignes.ordres(_groupes[_groupe].qui)

func _process(delta: float) -> void:
	if not ouverte:
		return
	_t += delta / maxf(Engine.time_scale, 0.01)
	_groupes = consignes.groupes()
	if _groupes.is_empty(): # plus personne à qui parler
		fermer()
		return
	_groupe = mini(_groupe, _groupes.size() - 1)
	_relire()
	queue_redraw()

## Tout ce que fait le joueur pendant que la roue est ouverte passe par ici.
func entree(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_doigt = (_doigt + e.relative * 0.6).limit_length(RAYON)
		if _doigt.length() > CREUX * 0.7:
			_choix = posmod(roundi((_doigt.angle() + PI * 0.5) / TAU * _liste.size()), _liste.size())
		return
	if e is InputEventMouseButton and e.pressed:
		match e.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				_groupe = posmod(_groupe + (1 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1), _groupes.size())
				_relire()
				Sons.jouer("clic", 0.5)
			MOUSE_BUTTON_RIGHT:
				fermer()
	elif Touches.chiffre(e) > 0 and Touches.chiffre(e) <= _liste.size():
		_choix = Touches.chiffre(e) - 1
		valider()

# ------------------------------------------------------------------ dessin
static func icone(d: CanvasItem, id: String, p: Vector2, c: Color, taille := 1.0) -> void:
	var l: Array = ICONES.get(id, [])
	for y in l.size():
		for x in l[y].length():
			if l[y][x] == "#":
				d.draw_rect(Rect2(p + Vector2(x, y) * taille, Vector2.ONE * taille), c)

func _ecrire(t: String, p: Vector2, c: Color) -> void:
	draw_string(Jeu.police_texte, (p + Vector2.ONE).round(), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Jeu.FOND)
	draw_string(Jeu.police_texte, p.round(), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, c)

static func _largeur(t: String) -> float:
	return Jeu.police_texte.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x

func _part(a: float, demi: float, r0: float, r1: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 7:
		pts.append(Vector2.from_angle(a - demi + demi * 2.0 * k / 6.0) * r1)
	for k in 7:
		pts.append(Vector2.from_angle(a + demi - demi * 2.0 * k / 6.0) * r0)
	return pts

func _draw() -> void:
	if not ouverte:
		return
	var c := (size * 0.5).round()
	var n := _liste.size()
	var ouvre := clampf(_t / 0.09, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.42 * ouvre)) # le décor s'efface
	draw_set_transform(c, 0.0, Vector2.ONE * lerpf(0.7, 1.0, ouvre))
	for i in n:
		var o: Dictionary = _liste[i]
		var a := TAU * i / n - PI * 0.5
		var pris := i == _choix
		var possible: bool = o.non == ""
		var teinte := (Jeu.ACCENT if possible else Jeu.ENNEMI) if pris else (Jeu.TEXTE if possible else Color("5c6b83"))
		draw_colored_polygon(_part(a, PI / n - 0.035, CREUX, RAYON + (5.0 if pris else 0.0)), Color(Jeu.ACCENT.darkened(0.55) if pris and possible else Jeu.FOND, 0.9))
		var m := Vector2.from_angle(a) * (CREUX + RAYON) * 0.5
		icone(self, o.id, (m - Vector2(7, 7)).round(), teinte, 2.0)
		var bout := Vector2.from_angle(a) * (RAYON + 12.0)
		var w := _largeur(o.nom)
		var x := bout.x - w * 0.5 if absf(bout.x) < 20.0 else (bout.x if bout.x > 0.0 else bout.x - w)
		var pos := Vector2(x, bout.y + 3.0 + (4.0 if bout.y > 20.0 and absf(bout.x) < 20.0 else 0.0)).round()
		draw_rect(Rect2(pos + Vector2(-3, -8), Vector2(w + 6, 11)), Color(Jeu.FOND, 0.85))
		_ecrire(o.nom, pos, teinte)
	draw_circle(Vector2.ZERO, CREUX - 2.0, Color(Jeu.FOND, 0.92))
	draw_arc(Vector2.ZERO, CREUX - 2.0, 0, TAU, 32, Jeu.BORD, 1.0)
	if _doigt.length() > 4.0:
		draw_line(Vector2.ZERO, _doigt.limit_length(CREUX - 4.0), Jeu.ACCENT, 2.0)
	draw_set_transform(Vector2.ZERO)
	# à qui l'on parle, au-dessus. La molette change.
	var g: Dictionary = _groupes[_groupe]
	var titre: String = g.nom
	var y := c.y - RAYON - 34.0
	var w := _largeur(titre)
	draw_rect(Rect2(c.x - w * 0.5 - 16, y - 10, w + 32, 14), Color(Jeu.FOND, 0.9))
	draw_rect(Rect2(c.x - w * 0.5 - 15.5, y - 9.5, w + 31, 13), Jeu.JOUEUR, false, 1.0)
	_ecrire(titre, Vector2(c.x - w * 0.5, y), Jeu.JOUEUR)
	if _groupes.size() > 1:
		for s: float in [-1.0, 1.0]:
			var p := Vector2(c.x + s * (w * 0.5 + 9.0), y - 3.0)
			draw_colored_polygon(PackedVector2Array([p + Vector2(s * 3, 0), p + Vector2(-s * 2, -3), p + Vector2(-s * 2, 3)]), Jeu.JOUEUR)
		var m := "Molette : à qui"
		_ecrire(m, Vector2(c.x - _largeur(m) * 0.5, y - 14), Jeu.TEXTE_DOUX)
	if _choix >= 0: # sur quoi, ou pourquoi pas
		var o: Dictionary = _liste[_choix]
		var t: String = o.non if o.non != "" else o.detail
		if t != "":
			draw_rect(Rect2(c.x - _largeur(t) * 0.5 - 4, c.y + RAYON + 26.0, _largeur(t) + 8, 11), Color(Jeu.FOND, 0.85))
			_ecrire(t, Vector2(c.x - _largeur(t) * 0.5, c.y + RAYON + 34.0), Jeu.ENNEMI if o.non != "" else Jeu.TEXTE)

## Liste des équipiers et de ce qu'ils font. lignes : [{nom, part, id, couleur}]
static func liste(d: CanvasItem, coin: Vector2, titre: String, lignes: Array) -> void:
	d.draw_rect(Rect2(coin, Vector2(102, 15 + lignes.size() * 10)), Color(Jeu.FOND, 0.85))
	d.draw_rect(Rect2(coin + Vector2(0.5, 0.5), Vector2(101, 14 + lignes.size() * 10)), Jeu.BORD, false, 1.0)
	d.draw_string(Jeu.police_texte, coin + Vector2(5, 10), titre, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Jeu.TEXTE_DOUX)
	for i in lignes.size():
		var l: Dictionary = lignes[i]
		var o := coin + Vector2(0, 21 + i * 10)
		d.draw_string(Jeu.police_texte, o + Vector2(5, 0), l.nom, HORIZONTAL_ALIGNMENT_LEFT, 58, 8, l.couleur)
		etat(d, o + Vector2(65, 0), l.id, l.part)

## Le dessin de l'ordre en cours, puis la coque.
static func etat(d: CanvasItem, o: Vector2, id: String, part: float) -> void:
	icone(d, id, o + Vector2(0, -7), Jeu.ACCENT if id in ["attaquer", "chasser"] else Jeu.TEXTE)
	d.draw_rect(Rect2(o + Vector2(10, -5), Vector2(23, 4)), Color("05060f"))
	d.draw_rect(Rect2(o + Vector2(10, -5), Vector2(roundf(23.0 * clampf(part, 0.0, 1.0)), 4)), Jeu.VERT if part > 0.4 else Jeu.ENNEMI)
