## Dessins du vol, partagés entre l'espace et le sol : la touche à presser, l'élan du vaisseau et le voile des g.
class_name HudVol
extends RefCounted

## « Appuie sur [A] : leurres ». « action » : une action de touches.gd. Vide : seulement le texte, il n'y a pas de touche pour ça.
static func consigne(d: Control, y: float, action: String, texte: String, temps: float, teinte := Color("f5ad38")) -> void:
	var f := Jeu.police_texte
	var large := func(t: String) -> float: return f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	var avant := "Appuie sur" if action != "" else ""
	var nom := Touches.nom(action) if action != "" else ""
	var cadre: float = large.call(nom) + 8.0 if nom != "" else 0.0
	var w: float = (large.call(avant) + 5.0 + cadre + 5.0 if action != "" else 0.0) + large.call(texte)
	var x := roundf((d.size.x - w) * 0.5)
	d.draw_rect(Rect2(x - 6, y - 11, w + 12, 16), Color(Jeu.FOND, 0.8))
	if action != "":
		d.draw_string(f, Vector2(x, y), avant, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)
		x += large.call(avant) + 5.0
		var enfonce := fmod(temps, 0.5) < 0.2 # la touche s'enfonce, comme sous un doigt
		var o := Vector2(x, y - 10 + (1.0 if enfonce else 0.0))
		if not enfonce:
			d.draw_rect(Rect2(o + Vector2(0, 2), Vector2(cadre, 12)), teinte.darkened(0.55))
		d.draw_rect(Rect2(o, Vector2(cadre, 12)), teinte)
		d.draw_string(f, o + Vector2(4, 9), nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Jeu.FOND)
		x += cadre + 5.0
	d.draw_string(f, Vector2(x, y), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, teinte if action == "" else Color.WHITE)

## Un titre qui clignote, puis sa consigne.
static func danger(d: Control, titre: String, y: float, action: String, texte: String, temps: float) -> void:
	var rouge := Jeu.ENNEMI if fmod(temps, 0.24) < 0.16 else Color("ffa088")
	var w := Jeu.police_titre.get_string_size(titre, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var x := roundf((d.size.x - w) * 0.5)
	d.draw_string(Jeu.police_titre, Vector2(x + 1, y + 1), titre, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Jeu.FOND)
	d.draw_string(Jeu.police_titre, Vector2(x, y), titre, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, rouge)
	consigne(d, y + 17, action, texte, temps)

## Où l'élan emporte vraiment le vaisseau : un rond devant, une croix derrière. Rien s'il va là où il regarde.
static func elan(d: Control, cam: Camera3D, oeil: Vector3, vit: Vector3, nez: Vector3) -> void:
	if vit.length() < 45.0 or vit.angle_to(nez) < 0.09:
		return
	var arriere := cam.is_position_behind(oeil + vit * 100.0)
	var p := oeil + vit.normalized() * (-3000.0 if arriere else 3000.0)
	if cam.is_position_behind(p):
		return
	var e := cam.unproject_position(p).round()
	if not Rect2(Vector2(8, 8), d.size - Vector2(16, 16)).has_point(e):
		return
	var c := Color("ffa088", 0.85) if arriere else Color(Jeu.VERT, 0.85)
	d.draw_arc(e + Vector2(0.5, 0.5), 5.0, 0, TAU, 14, c, 1.0)
	if arriere:
		d.draw_line(e + Vector2(-3, -3), e + Vector2(4, 4), c, 1.0)
		d.draw_line(e + Vector2(3, -3), e + Vector2(-4, 4), c, 1.0)
	else:
		d.draw_rect(Rect2(e, Vector2.ONE), c)
		for q in [Rect2(-10, 0, 4, 1), Rect2(7, 0, 4, 1), Rect2(0, -10, 1, 4)]:
			d.draw_rect(Rect2(e + q.position, q.size), c)

static var _rond: GradientTexture2D

## Trop de g : la vue se ferme par les bords.
static func voile(d: Control, part: float) -> void:
	if part < 0.03:
		return
	if _rond == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.35, 0.8, 1.0])
		g.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0.15), Color(0, 0, 0, 0.9), Color.BLACK])
		_rond = GradientTexture2D.new()
		_rond.gradient = g
		_rond.fill = GradientTexture2D.FILL_RADIAL
		_rond.fill_from = Vector2(0.5, 0.5)
		_rond.fill_to = Vector2(1.0, 0.5)
		_rond.width = 80
		_rond.height = 45
	var k := lerpf(2.6, 1.0, part) # l'anneau noir se resserre
	var t := d.size * k
	d.draw_texture_rect(_rond, Rect2((d.size - t) * 0.5, t), false, Color(1, 1, 1, minf(part * 1.4, 1.0)))
	if part > 0.7:
		d.draw_rect(Rect2(Vector2.ZERO, d.size), Color(0, 0, 0, (part - 0.7) * 1.1))

## g ressentis, seulement quand ils comptent. Rouge : la vue va se voiler.
static func texte_g(g: float) -> String:
	return ("%.1f g" % g).replace(".", ",") if g >= 1.8 else ""

static func teinte_g(g: float) -> Color:
	return Jeu.ENNEMI if g > Physique.reglages().g_tenus else (Jeu.ACCENT if g > Physique.reglages().g_tenus * 0.6 else Jeu.TEXTE_DOUX)

## Autour du viseur : le gros laser se charge (son anneau se remplit), tire (il se vide), puis refroidit (gris).
static func jauge_laser(d: Control, c: Vector2, arme: DonneesArme, charge: float, tient: float, froid: float, en_main: bool) -> void:
	var part := charge
	var t := arme.couleur
	if tient > 0.0:
		part = tient / arme.duree
		t = Color.WHITE
	elif froid < 1.0:
		part = froid
		t = Jeu.TEXTE_DOUX
	elif charge <= 0.0:
		if not en_main:
			return
		part = 0.0
	var o := c + Vector2(0.5, 0.5)
	d.draw_arc(o, 16.0, 0, TAU, 32, Color(t, 0.25), 1.0)
	if part > 0.0:
		d.draw_arc(o, 16.0, -PI * 0.5, -PI * 0.5 + TAU * part, 32, t, 2.0 if tient > 0.0 or charge > 0.0 else 1.0)

## Rond d'avance : viser là pour toucher une cible qui bouge. Un trait le relie à elle.
static func repere_d_avance(d: Control, cible: Vector2, ou: Vector2, t: Color) -> void:
	ou = ou.round()
	if cible.distance_to(ou) > 12.0:
		var v := (ou - cible).normalized()
		d.draw_line(cible + v * 6.0, ou - v * 6.0, Color(t, 0.35), 1.0)
	d.draw_arc(ou + Vector2(0.5, 0.5), 5.0, 0, TAU, 14, Color(Jeu.FOND, 0.7), 2.0)
	d.draw_arc(ou + Vector2(0.5, 0.5), 5.0, 0, TAU, 14, t, 1.0)
	d.draw_rect(Rect2(ou, Vector2(1, 1)), t)
