## L'écran du radar et le cadre de la cible verrouillée, les mêmes dans l'espace et au sol.
class_name HudRadar
extends RefCounted

const VERT := Color("7ee0a0")
const TEINTES := [Color("7ee0a0"), Color("46c8ee"), Color("f5ad38")] ## radar, écoute, sonar

static func _texte(d: Control, t: String, p: Vector2, c: Color) -> void:
	d.draw_string(Jeu.police_texte, p + Vector2.ONE, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Jeu.FOND)
	d.draw_string(Jeu.police_texte, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, c)

static func _large(t: String) -> float:
	return Jeu.police_texte.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x

static func _km(v: float, r: Radar) -> String:
	return "%d km/h" % roundi(v * (CameraTactique.pilotage().kmh_sol if r is RadarSol else CameraTactique.pilotage().kmh))

## « regard » : direction du haut de l'écran. « reperes » : points amis ou neutres, [position, couleur, taille].
static func ecran(d: Control, r: Radar, c: Vector2, rayon: float, regard: float, reperes: Array, temps: float) -> void:
	var teinte: Color = TEINTES[r.mode]
	d.draw_circle(c, rayon + 2.0, Color("05100d", 0.88), true, -1, false)
	if r.en_panne():
		for i in 34:
			var q := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * rayon
			d.draw_rect(Rect2((c + q).round(), Vector2(randf_range(1, 5), 1)), Color(0.5, 0.65, 0.8, randf_range(0.1, 0.5)))
		d.draw_arc(c, rayon + 1.0, 0, TAU, 40, Jeu.ENNEMI, 1.0)
		_texte(d, "En panne", c + Vector2(-_large("En panne") * 0.5, rayon + 11).round(), Jeu.ENNEMI)
		return
	# l'échelle suit ce qu'il y a à voir
	var entier := r.portee_reelle() * (Radar.reglages().ecoute * r.ecoute if r.mode == Radar.Mode.ECOUTE else 1.0)
	var loin := 0.0
	for n: Variant in r.contacts:
		if is_instance_valid(n):
			loin = maxf(loin, r.contacts[n].pos.distance_to(r.hote.position))
	var echelle := entier
	if r.onde < 0.0:
		for k: float in [0.25, 0.5]:
			if loin > 0.0 and loin < entier * k * 0.92 and entier * k > 500.0:
				echelle = entier * k
				break
		if loin > entier:
			echelle = minf(loin * 1.08, r.portee_impulsion())
	else:
		echelle = r.portee_impulsion()
	var vers := func(p: Vector3) -> Vector2: # vu de dessus, tourné dans le sens du regard
		var q := (p - r.hote.position).rotated(Vector3.UP, -regard)
		return Vector2(q.x, q.z) / echelle * rayon
	var nez := -angle_difference(regard, r.cap()) # le nez du vaisseau, par rapport au regard
	var sur := func(az: float, l: float) -> Vector2: return c + Vector2(sin(nez + az), -cos(nez + az)) * l
	d.draw_arc(c, rayon * 0.5, 0, TAU, 28, Color(teinte, 0.16), 1.0)
	d.draw_line(c - Vector2(rayon, 0), c + Vector2(rayon, 0), Color(teinte, 0.1), 1.0)
	d.draw_line(c - Vector2(0, rayon), c + Vector2(0, rayon), Color(teinte, 0.1), 1.0)
	if r.mode == Radar.Mode.VEILLE:
		if r.secteur < 6.2: # ce que le faisceau couvre
			for s in [-0.5, 0.5]:
				d.draw_line(c, sur.call(r.secteur * s, rayon), Color(teinte, 0.35), 1.0)
		if r.verrou: # il ne quitte plus la cible
			var q: Vector2 = vers.call(r.verrou.position)
			d.draw_line(c, c + q.limit_length(rayon), Color(Jeu.ENNEMI, 0.8), 1.0)
		else:
			for i in 9: # la traînée du faisceau
				var az := r.faisceau - i * 0.055 * (1.0 if r.secteur > 6.2 else r._sens)
				d.draw_line(c, sur.call(az, rayon), Color(teinte, 0.6 * pow(1.0 - i / 9.0, 2.0)), 1.0)
	else: # l'écoute n'émet rien : des ronds qui rentrent
		var k := 1.0 - fmod(temps * 0.45, 1.0)
		d.draw_arc(c, maxf(rayon * k, 1.0), 0, TAU, 28, Color(teinte, 0.28 * (1.0 - k) + 0.05), 1.0)
	if r.onde >= 0.0:
		d.draw_arc(c, minf(r.onde / echelle, 1.0) * rayon, 0, TAU, 32, Color.WHITE, 1.0)
	for p: Array in reperes:
		var q: Vector2 = vers.call(p[0])
		if q.length() > rayon - 2.0:
			if p[2] < 2:
				continue
			q = q.normalized() * (rayon - 2.0)
		d.draw_rect(Rect2((c + q).round() - Vector2.ONE * (p[2] - 1), Vector2.ONE * (p[2] * 2 - 1)), p[1])
	for n: Variant in r.contacts:
		if not is_instance_valid(n):
			continue
		var x: Radar.Contact = r.contacts[n]
		var vif := clampf(1.15 - x.age / r.memoire(x), 0.15, 1.0)
		var q: Vector2 = vers.call(x.pos)
		if x.source == Radar.Source.ECOUTE and x.flou > 40.0: # on sait d'où vient le bruit, moins bien à quelle distance
			var u := q.normalized()
			var e := x.flou / echelle * rayon
			d.draw_line(c + u * maxf(q.length() - e, 2.0), c + u * minf(q.length() + e, rayon), Color(teinte, 0.7 * vif), 1.0)
		q = q.limit_length(rayon - 2.0)
		var o := (c + q).round()
		var t := _teinte(n) if x.identifie else Color("ffe795")
		var gros := 2 if r.demi(n) > 45.0 else 1
		d.draw_rect(Rect2(o - Vector2.ONE * gros, Vector2.ONE * (gros * 2 + 1)), Color(t, vif))
		var dy: float = x.pos.y - r.hote.position.y
		if absf(dy) > maxf(120.0, q.length() / rayon * echelle * 0.25): # nettement plus haut ou plus bas
			d.draw_rect(Rect2(o + Vector2(0, -gros - 3 if dy > 0.0 else gros + 2), Vector2(1, 2)), Color(t, vif))
		if n == r.verrou:
			d.draw_rect(Rect2(o - Vector2(4, 4), Vector2(9, 9)), Color.WHITE, false, 1.0)
	d.draw_arc(c, rayon + 1.0, 0, TAU, 40, Color(teinte, 0.55), 1.0)
	for e in r.emetteurs: # détecteur : d'où viennent les radars ennemis, bien au-delà de notre portée
		var q: Vector2 = vers.call(e.pos)
		var u := q.normalized()
		var o := c + u * (rayon + 1.0)
		var v := u.orthogonal()
		var t: Color = Jeu.ENNEMI if e.fort else Jeu.ACCENT
		if not e.fort or fmod(temps, 0.3) < 0.2:
			d.draw_colored_polygon(PackedVector2Array([o - u * 4.0, o + u * 2.0 + v * 3.0, o + u * 2.0 - v * 3.0]), t)
	d.draw_rect(Rect2(c - Vector2.ONE, Vector2(3, 3)), Color.WHITE)
	# mode, portée et impulsion
	var nom: String = Radar.NOMS[r.mode]
	var port := str(roundi(echelle / 10.0))
	_texte(d, nom, Vector2(c.x - rayon - 2, c.y + rayon + 12).round(), teinte)
	_texte(d, port, Vector2(c.x + rayon + 2 - _large(port), c.y + rayon + 12).round(), Color(teinte, 0.7))
	var plein := 1.0 - r.recharge / Radar.reglages().impulsion_recharge
	d.draw_rect(Rect2(c.x - rayon - 2, c.y + rayon + 14, rayon * 2 + 4, 2), Color("05060f"))
	d.draw_rect(Rect2(c.x - rayon - 2, c.y + rayon + 14, roundf((rayon * 2 + 4) * plein), 2), Color.WHITE if plein >= 1.0 else Color(teinte, 0.6))

## Contacts lointains et cible verrouillée, dans la vue. « avance » : là où tirer, ou INF. « portee » : celle de l'arme en main.
static func marques(d: Control, cam: Camera3D, r: Radar, avance: Vector3, portee: float, temps: float) -> void:
	var zone := Rect2(Vector2(6, 26), d.size - Vector2(12, 60))
	for n: Variant in r.contacts:
		if not is_instance_valid(n) or n == r.verrou:
			continue
		var x: Radar.Contact = r.contacts[n]
		if x.pos.distance_to(r.hote.position) < 260.0 or cam.is_position_behind(x.pos):
			continue
		var e := cam.unproject_position(x.pos + x.vit * x.age).round()
		if not zone.has_point(e):
			continue
		var t := Color(_teinte(n) if x.identifie else Color("ffe795"), clampf(1.1 - x.age / r.memoire(x), 0.2, 0.9))
		for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			d.draw_rect(Rect2(e + s * 5.0 - Vector2(1.0 if s.x > 0 else 0.0, 0), Vector2(2, 1)), t)
		var loin := str(int(x.pos.distance_to(r.hote.position) / 10.0))
		_texte(d, loin if x.source != Radar.Source.ECOUTE else "~" + loin, e + Vector2(8, 3), t)
	var v := r.verrou
	if v == null or not is_instance_valid(v):
		return
	var p := Radar.centre(v)
	var tenue := r.part_verrou >= 1.0
	var c := _teinte(v) if tenue else Color("ffe795")
	if cam.is_position_behind(p):
		return
	var o := cam.unproject_position(p).round()
	var l := lerpf(26.0, 11.0, r.part_verrou) # le cadre se referme sur elle
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var k := o + s * l
		d.draw_line(k, k - Vector2(s.x * 6.0, 0), c, 1.0)
		d.draw_line(k, k - Vector2(0, s.y * 6.0), c, 1.0)
	if not tenue:
		return
	if r._perdu > 0.2 and fmod(temps, 0.3) < 0.15:
		return
	d.draw_polyline(PackedVector2Array([o + Vector2(0, -l - 3), o + Vector2(3, -l - 6), o + Vector2(0, -l - 9), o + Vector2(-3, -l - 6), o + Vector2(0, -l - 3)]), c, 1.0)
	var vers := p - r.hote.position
	var approche := (Autodirecteur.vitesse_de(r.hote) - Autodirecteur.vitesse_de(v)).dot(vers.normalized())
	var x := o.x + l + 5
	var bon := portee <= 0.0 or r.hote.position.distance_to(avance if avance != Vector3.INF else p) < portee # le tir ira jusque-là
	var lignes := [[r.nom_de(v), Color.WHITE], ["%d   %s" % [int(vers.length() / 10.0), _km(Autodirecteur.vitesse_de(v).length(), r) if bon else "Trop loin"], c if bon else Jeu.TEXTE_DOUX],
		[("%s %s" % ["Approche", _km(absf(approche), r)]) if approche > 6.0 else (("%s %s" % ["Éloigne", _km(absf(approche), r)]) if approche < -6.0 else "Même allure"), Jeu.TEXTE_DOUX]]
	if x + 78.0 > d.size.x or o.y < 90.0 and x + 78.0 > d.size.x - 180.0: # pas sous l'écran radar
		x = o.x - l - 82
	d.draw_rect(Rect2(x - 3, o.y - 15, maxf(maxf(_large(lignes[0][0]), _large(lignes[1][0])), _large(lignes[2][0])) + 6, 32), Color(Jeu.FOND, 0.7))
	for i in 3:
		_texte(d, lignes[i][0], Vector2(x, o.y - 6 + i * 10), lignes[i][1])
	var vie: float = v.coque / (v.coque_max if v is Vaisseau else v.fiche.coque)
	d.draw_rect(Rect2(o.x - l, o.y + l + 3, l * 2 + 1, 3), Color(Jeu.FOND, 0.9))
	d.draw_rect(Rect2(o.x - l, o.y + l + 3, roundf((l * 2 + 1) * clampf(vie, 0.0, 1.0)), 3), FicheVaisseau.teinte(vie))
	if avance == Vector3.INF or cam.is_position_behind(avance): # point d'avance : tirer dans le rond, l'obus et la cible s'y croisent
		return
	var a := cam.unproject_position(avance)
	var q := Jeu.VERT if bon else Color(Jeu.TEXTE_DOUX, 0.6)
	if a.distance_to(o) > 7.0:
		var u := (a - o).normalized()
		d.draw_line(o + u * 4.0, a - u * 5.0, Color(q, 0.45), 1.0)
	d.draw_arc(a.round() + Vector2(0.5, 0.5), 4.5, 0, TAU, 14, q, 1.0)
	d.draw_rect(Rect2(a.round(), Vector2.ONE), q)

## Un vaisseau d'une faction qui ne nous veut rien garde ses couleurs.
static func _teinte(n: Variant) -> Color:
	return Factions.fiche(n.faction).couleur if n is Vaisseau and n.epargne else Jeu.ENNEMI
