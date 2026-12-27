## Schéma du vaisseau vu de dessus, avec ses organes colorés selon leur état. Le même partout : espace, sol et hangar.
class_name Schema

const TAILLE := Vector2(110, 74)

## Dessine le panneau en « o ». « repare » : l'équipage travaille. « peut » : le vaisseau est assez lent pour ça.
static func dessiner(d: CanvasItem, o: Vector2, a: Armature, m: LecteurVox.Modele, repare: bool, peut: bool, t: float) -> void:
	var l := a.soucis()
	var feu := a.en_feu()
	d.draw_rect(Rect2(o, TAILLE), Color(Jeu.FOND, 0.85))
	d.draw_rect(Rect2(o + Vector2(0.5, 0.5), TAILLE - Vector2.ONE), Jeu.ENNEMI if feu and fmod(t, 0.5) < 0.3 else Jeu.BORD, false, 1.0)
	silhouette(d, Rect2(o + Vector2(3, 4), Vector2(42, 66)), a, m, t)
	var x := o.x + 48.0
	if l.is_empty():
		_ecrire(d, "Intact", Vector2(x, o.y + 12), Jeu.TEXTE_DOUX)
		return
	for i in mini(l.size(), 5): # le plus grave en premier
		var g: Armature.Organe = l[i]
		var c: Color = Armature.COULEURS[g.etat()]
		if g.feu > 0.0:
			c = Jeu.ACCENT if fmod(t, 0.4) < 0.2 else Jeu.ENNEMI
		d.draw_rect(Rect2(x, o.y + 6 + i * 9, 3, 5), c)
		_ecrire(d, "Feu !" if g.feu > 0.0 and fmod(t, 1.6) < 0.8 else g.fiche.court, Vector2(x + 6, o.y + 12 + i * 9), c)
	var y := o.y + 68.0
	if repare:
		var p := a.avancement if peut else 0.0
		d.draw_rect(Rect2(x, y - 14, 52, 3), Color("05060f"))
		d.draw_rect(Rect2(x, y - 14, roundf(52 * p), 3), Jeu.VERT)
		_ecrire(d, "Réparation" if peut else "Ralentis", Vector2(x, y - 1), Jeu.VERT if peut else (Jeu.ACCENT if fmod(t, 0.6) < 0.4 else Jeu.TEXTE_DOUX))
	elif a.a_reparer(Armature.reglages().sans_ferraille) != null:
		_ecrire(d, Touches.texte("{reparer} réparer"), Vector2(x, y - 1), Jeu.TEXTE)

static func silhouette(d: CanvasItem, r: Rect2, a: Armature, m: LecteurVox.Modele, t: float) -> void:
	var k := minf(r.size.x / (a.demi.x * 2.0), r.size.y / (a.demi.z * 2.0))
	var c := (r.position + r.size * 0.5).round()
	if m.icone: # l'icône a le nez à droite : on la tourne vers le haut
		d.draw_set_transform(c, -PI / 2.0)
		d.draw_texture_rect(m.icone, Rect2(Vector2(-a.demi.z, -a.demi.x) * k, Vector2(a.demi.z, a.demi.x) * 2.0 * k), false, Color(0.30, 0.38, 0.52, 0.75))
		d.draw_set_transform(Vector2.ZERO)
	var l := a.organes.duplicate()
	l.sort_custom(func(x: Armature.Organe, y: Armature.Organe) -> bool: return x.etat() < y.etat())
	for o: Armature.Organe in l:
		var q := Vector2(o.demi.x, o.demi.z) * 2.0 * k
		q = q.round().max(Vector2(2, 2))
		var p := (c + Vector2(o.centre.x, o.centre.z) * k - q * 0.5).round()
		var e := o.etat()
		var teinte: Color = Armature.COULEURS[e]
		if o.feu > 0.0 and fmod(t, 0.4) < 0.2:
			teinte = Color("ffe795")
		elif a.reparation == o and fmod(t, 0.5) < 0.25:
			teinte = Jeu.VERT
		d.draw_rect(Rect2(p, q), Color(teinte, 0.38 if e == 0 and o.feu <= 0.0 else 0.95))

static func _ecrire(d: CanvasItem, t: String, p: Vector2, c: Color) -> void:
	d.draw_string(Jeu.police_texte, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, c)

## Image brouillée quand l'optique ou le poste de pilotage sont touchés. « flou » : de 0 à 1.
static func parasites(d: CanvasItem, taille: Vector2, flou: float) -> void:
	if flou <= 0.02:
		return
	for i in int(flou * 46.0):
		var p := (Vector2(randf(), randf()) * taille).round()
		d.draw_rect(Rect2(p, Vector2(randi_range(4, 70), 1)), Color(0.75, 0.85, 1.0, randf_range(0.08, 0.35)) if randf() < 0.6 else Color(0, 0, 0, 0.5))
	if flou > 0.6 and randf() < 0.25: # l'image saute
		d.draw_rect(Rect2(0, randf() * taille.y, taille.x, randf_range(3, 14)), Color(0.02, 0.03, 0.06, 0.65))
