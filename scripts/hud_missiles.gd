## Dessins des missiles, partagés entre l'espace et le sol : alerte, accrochage et leurres restants.
class_name HudMissiles
extends RefCounted

static var _bip := 0.0

static func _ecrire(d: Control, s: String, p: Vector2, c: Color) -> void:
	d.draw_string(Jeu.police_texte, p + Vector2(1, 1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Jeu.FOND)
	d.draw_string(Jeu.police_texte, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, c)

static func _largeur(s: String) -> float:
	return Jeu.police_texte.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x

static func _au_centre(d: Control, s: String, y: float, c: Color) -> void:
	_ecrire(d, s, Vector2(roundf((d.size.x - _largeur(s)) * 0.5), y), c)

## D'où vient un missile, vu du vaisseau. Son avant est « avant ».
static func _cote(vers: Vector3, avant: Vector3) -> String:
	if absf(vers.y) > Vector2(vers.x, vers.z).length() * 1.3:
		return "par le dessus" if vers.y > 0.0 else "par le dessous"
	var a := rad_to_deg(angle_difference(atan2(avant.x, avant.z), atan2(vers.x, vers.z)))
	if absf(a) < 45.0:
		return "de face"
	if absf(a) > 135.0:
		return "par l'arrière"
	return "par la gauche" if a > 0.0 else "par la droite"

## Alerte du radar : missiles qui arrivent sur « moi », d'où ils viennent, dans combien de temps, et comment s'en défaire.
## « panne » : le radar est détruit, il ne prévient plus de rien.
static func alerte(d: Control, cam: Camera3D, moi: Node3D, menaces: Array[Projectiles.Tir], radar: bool, temps: float, panne := false) -> void:
	if panne:
		return
	var c := (d.size * 0.5).round()
	if menaces.is_empty():
		if radar: # un radar ennemi nous accroche, rien n'est encore parti
			_au_centre(d, "Radar ennemi", c.y - 84, Color(Jeu.ACCENT, 1.0 if fmod(temps, 0.6) < 0.4 else 0.4))
			_biper(temps, 0.6, 0.35)
		return
	var proche := menaces[0]
	var loin := proche.pos.distance_to(moi.global_position)
	var rouge := Jeu.ENNEMI if fmod(temps, 0.24) < 0.16 else Color("ffa088")
	var genre := proche.arme.guidage
	var titre := "MISSILE EN APPROCHE" if menaces.size() == 1 else "%d MISSILES EN APPROCHE" % menaces.size()
	var w := Jeu.police_titre.get_string_size(titre, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var o0 := Vector2(roundf((d.size.x - w) * 0.5), c.y - 96)
	d.draw_rect(Rect2(o0.x - 8, o0.y - 16, w + 16, 21), Color(Jeu.FOND, 0.7))
	d.draw_rect(Rect2(o0.x - 7.5, o0.y - 15.5, w + 15, 20), rouge, false, 1.0)
	d.draw_string(Jeu.police_titre, o0, titre, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, rouge)
	var vers := proche.pos - moi.global_position
	var approche := (proche.vit - Autodirecteur.vitesse_de(moi)).dot(-vers.normalized())
	var dans := ", impact dans %d s" % maxi(ceili(loin / approche), 1) if approche > 40.0 else ""
	_au_centre(d, "%s %s%s" % [Autodirecteur.NOMS[genre], _cote(vers, moi.avant()), dans], c.y - 82, Color.WHITE)
	_parer(d, moi, proche, c.y - 66, temps)
	_biper(temps, clampf(loin / 1400.0, 0.11, 0.5), 0.55)
	for t in menaces.slice(0, 6):
		var v: Vector3 = cam.global_basis.inverse() * (t.pos - moi.global_position)
		var a := atan2(v.x, -v.z) # vu de dessus : en haut, devant nous
		var dir := Vector2(sin(a), -cos(a))
		var o := c + dir * 58.0
		var cote := dir.orthogonal()
		d.draw_colored_polygon(PackedVector2Array([o - dir * 6.0, o + dir * 3.0 + cote * 4.0, o + dir * 3.0 - cote * 4.0]), rouge)
		if absf(v.y) > Vector2(v.x, v.z).length() * 0.5: # il vient d'en haut ou d'en bas
			var s := -signf(v.y)
			d.draw_line(o + dir * 8.0 + Vector2(-3, 0), o + dir * 8.0 + Vector2(0, 3 * s), rouge, 1.0)
			d.draw_line(o + dir * 8.0 + Vector2(3, 0), o + dir * 8.0 + Vector2(0, 3 * s), rouge, 1.0)
		if not cam.is_position_behind(t.pos):
			var e := cam.unproject_position(t.pos).round()
			if Rect2(Vector2.ZERO, d.size).has_point(e):
				d.draw_polyline(PackedVector2Array([e + Vector2(0, -5), e + Vector2(5, 0), e + Vector2(0, 5), e + Vector2(-5, 0), e + Vector2(0, -5)]), Autodirecteur.COULEURS[t.arme.guidage], 1.0)

## La touche à presser : les bons leurres s'il en reste, sinon virer. Moteur éteint, le missile ne suit presque plus.
static func _parer(d: Control, moi: Node3D, t: Projectiles.Tir, y: float, temps: float) -> void:
	var p: Array = Autodirecteur.PARADES[t.arme.guidage]
	var r: Leurres.Reserve = moi.reserve if "reserve" in moi else null
	var g := ["leurres", "paillettes"].find(p[0])
	if t.age > t.moteur:
		HudVol.consigne(d, y, "", "Son moteur est éteint : vire", temps)
	elif g >= 0 and (r == null or r.stock[g] <= 0):
		HudVol.consigne(d, y, "", "Vire !" if r == null or r.plein[g] <= 0 else "Plus de %s : vire" % p[0], temps)
	else:
		HudVol.consigne(d, y, p[0], p[1], temps)

static func _biper(temps: float, pas: float, force: float) -> void:
	if temps < _bip and _bip - temps < 1.0:
		return
	_bip = temps + pas
	Sons.jouer("alerte_missile", force)

## Accrochage : un losange qui se referme sur la cible, plein quand on peut tirer. « voit » : faux si un rocher la cache.
static func accrochage(d: Control, cam: Camera3D, arme: DonneesArme, cible: Vector3, part: float, voit: bool, temps: float) -> void:
	if cam.is_position_behind(cible):
		return
	var e := cam.unproject_position(cible).round()
	var pret := part >= 1.0
	var c := Jeu.VERT if pret else arme.couleur
	var r := roundf(lerpf(26.0, 11.0, part))
	var pts := PackedVector2Array([e + Vector2(0, -r), e + Vector2(r, 0), e + Vector2(0, r), e + Vector2(-r, 0), e + Vector2(0, -r)])
	d.draw_polyline(pts, c if voit else Jeu.TEXTE_DOUX, 1.0)
	if pret:
		for q in [Vector2(0, -r - 3), Vector2(r + 3, 0), Vector2(0, r + 3), Vector2(-r - 3, 0)]:
			d.draw_rect(Rect2(e + q - Vector2.ONE, Vector2(3, 3)), c)
	var t := "Verrouillé" if pret else ("Caché" if not voit else ("Accroche" if fmod(temps, 0.4) < 0.28 else ""))
	_ecrire(d, t, e + Vector2(-roundf(_largeur(t) * 0.5), r + 14), c if voit else Jeu.TEXTE_DOUX)

## Cercle du cône où le missile peut trouver une cible.
static func cone(d: Control, cam: Camera3D, c: Vector2, arme: DonneesArme) -> void:
	var r := d.size.y * 0.5 * tan(deg_to_rad(arme.cone)) / tan(deg_to_rad(cam.fov) * 0.5)
	d.draw_arc(c + Vector2(0.5, 0.5), clampf(r, 14.0, 120.0), 0, TAU, 40, Color(arme.couleur, 0.35), 1.0)

## Salves restantes : [A] orange pour la chaleur, [W] blanc pour les radars.
static func reserve(d: Control, r: Leurres.Reserve, o: Vector2) -> void:
	for g in 2:
		var x := o.x + g * 74.0
		var c := Color("f5ad38") if g == 0 else Color("d8e4e6")
		var nom := Touches.nom("leurres" if g == 0 else "paillettes")
		_ecrire(d, nom, Vector2(x, o.y), c if r.stock[g] > 0 else Jeu.ENNEMI)
		var w := maxf(_largeur(nom) + 4.0, 9.0)
		if r.plein[g] > 10 or w > 20.0: # trop de cases : un nombre suffit
			_ecrire(d, "x%d" % r.stock[g], Vector2(x + w, o.y), Jeu.TEXTE if r.stock[g] > 0 else Jeu.ENNEMI)
			continue
		for i in r.plein[g]:
			d.draw_rect(Rect2(x + w + i * 6, o.y - 5, 4, 5), c if i < r.stock[g] else Color("1c2338"))
