## Dessins par-dessus l'espace en mode Aventure : viseur, faille, jauges, soute et repères.
class_name SurcoucheAventure
extends Surcouche

func aventure() -> Aventure:
	return partie as Aventure

func _draw() -> void:
	super()
	var a := aventure()
	if a and a.arene:
		_bandeau(a)
	if a and Reseau.actif():
		Reseau.pings.dessiner(self, a, _indicateur if a._pilote_en_vie() else func(_p: Vector3, _c: Color, _n: String) -> void: pass)
	if a == null or a.fini or not is_instance_valid(a.vaisseau):
		return
	Schema.parasites(self, size, 1.0 - minf(a.vaisseau.armature.rendement("2_optique"), lerpf(0.5, 1.0, a.vaisseau.armature.rendement("1_poste"))))
	_jauges(a)
	_soute(a)
	_etat(a)
	if not a.arene:
		_bases()
	_allies(a)
	_pont(a)
	if a.commandes.conduite:
		_machines(a)
		a.limite.dessiner(self, a.camera, a.temps)

func _panneau(r: Rect2, bord: Color) -> void:
	draw_rect(r, Color(Jeu.FOND, 0.85))
	draw_rect(Rect2(r.position + Vector2(0.5, 0.5), r.size - Vector2.ONE), bord, false, 1.0)

func _largeur(t: String) -> float:
	return Jeu.police_texte.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x

# ------------------------------------------------------------------ rencontres et alliés
func _centrer(t: String, y: float, c: Color, taille := 18) -> void:
	var p := Jeu.police_titre if taille > 8 else Jeu.police_texte
	var x := roundf((size.x - p.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x) * 0.5)
	draw_string(p, Vector2(x + 1, y + 1), t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, Jeu.FOND)
	draw_string(p, Vector2(x, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, c)

## En haut : le score et le temps, ou la vague. Au milieu : le compte à rebours, et le résultat de la manche.
func _bandeau(a: Aventure) -> void:
	var r := Reseau.rencontre
	if not r.active():
		return
	var c := roundf(size.x * 0.5)
	if r.par_equipes():
		_panneau(Rect2(c - 92, 3, 184, 20), Jeu.BORD)
		_centrer("%d:%02d" % [int(r.reste) / 60, int(r.reste) % 60] if r.combat() else "Manche %d" % r.manche, 18, Jeu.ENNEMI if r.combat() and r.reste < 20.0 else Color.WHITE)
		for e in [1, 2]:
			var s := -1.0 if e == 1 else 1.0
			var teinte := Rencontre.COULEURS[e]
			var t := str(r.scores[e])
			draw_string(Jeu.police_titre, Vector2(c + s * 78.0 - (0.0 if e == 1 else Jeu.police_titre.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x), 18), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, teinte)
			var k := 0
			for p: int in r.membres(e): # un carré par pilote : plein tant qu'il vole
				if p in r.dedans:
					var o := Vector2(c + s * (58.0 - k * 7.0) - 2.0, 10)
					draw_rect(Rect2(o, Vector2(5, 6)), teinte if p in r.vivants else Color("2a3350"))
					k += 1
	else:
		_panneau(Rect2(c - 92, 3, 184, 20), Jeu.BORD)
		_centrer("Vague %d/%d" % [r.manche, r.mode.vagues] + ("   %d ennemis" % r.ennemis_restants() if r.combat() else ""), 18, Color.WHITE)
	if r.etape == Rencontre.Etape.DEPART:
		if r.reste < 0.0:
			var l := r.dedans.filter(func(p: int) -> bool: return not p in r.arrives)
			_centrer("On attend %s" % r.pseudo(l[0]) if not l.is_empty() else "Prêts", size.y * 0.32, Jeu.TEXTE)
		else:
			_centrer(str(ceili(r.reste)), size.y * 0.34, Jeu.ACCENT, 36)
			if r.par_equipes():
				_centrer("Tu es avec %s" % Rencontre.EQUIPES[r.equipes.get(r.moi(), 1)], size.y * 0.34 + 14, Rencontre.COULEURS[r.equipes.get(r.moi(), 1)], 8)
	elif r.etape == Rencontre.Etape.ENTRACTE:
		_centrer(r.annonce, size.y * 0.32, Jeu.VERT if r.en_vagues() else Color.WHITE)
		_centrer("Suite dans %d s" % ceili(r.reste), size.y * 0.32 + 14, Jeu.TEXTE_DOUX, 8)

## Les alliés et l'état de leur coque.
func _allies(a: Aventure) -> void:
	var l := []
	for p: int in Reseau.pings.allies() if Reseau.actif() else []:
		var v: Vaisseau = null
		for x in a.amis:
			if is_instance_valid(x) and x.vivant and x.jumeau and x.jumeau.peer == p and (v == null or x.demi_long > v.demi_long):
				v = x
		if v:
			l.append({"nom": Reseau.pseudo_de(p), "part": v.coque / v.coque_max, "id": "", "couleur": Jeu.JOUEUR})
		elif a.arene and p in Reseau.rencontre.dedans:
			l.append({"nom": Reseau.pseudo_de(p), "part": 0.0, "id": "", "couleur": Color("5c6b83")})
	if not l.is_empty():
		RoueOrdres.liste(self, Vector2(6, 30 + (0 if a.arene else 15 * Profil.colonies.values().filter(func(c: Colonie) -> bool: return c.active()).size())), "Alliés", l)

## L'air ne se montre que s'il manque : tant que le support de vie marche, il n'y a rien à surveiller.
func _air_visible(a: Aventure) -> bool:
	return Profil.oxygene < a.reserves.oxygene * 0.995 or a.vaisseau.armature.rendement("8_oxygene") < 0.7

func _haut_jauges(a: Aventure) -> float:
	return 69.0 + (10.0 if a.vaisseau.fiche.furtivite > 0.0 else 0.0) + (10.0 if _air_visible(a) else 0.0) + (10.0 if _retros_visibles(a.vaisseau) else 0.0) + (10.0 if a.vaisseau.fiche.onde > 0.0 else 0.0)

## Les rétrofusées ne se montrent que le temps de se remplir.
func _retros_visibles(v: Vaisseau) -> bool:
	return v.retro < 0.98 and v.a_des_retrofusees()

## L'escadre du pont : qui est à bord, qui est dehors. Le triangle montre celui que la touche L lance ou rappelle.
func _pont(a: Aventure) -> void:
	var l := a.escadre()
	if l.is_empty():
		return
	var x := size.x - 108.0
	var y := 104.0
	_panneau(Rect2(x, y, 102, 15 + l.size() * 10), Jeu.BORD)
	_ecrire("Pont d'envol", Vector2(x + 5, y + 10), Jeu.TEXTE_DOUX)
	var choix := a.choix_du_pont()
	for i in l.size():
		var o := y + 21 + i * 10
		var dehors: bool = a.en_vol.has(l[i])
		var nom: String = Profil.flotte[l[i]].plan.nom
		var t := Jeu.JOUEUR if dehors else Jeu.TEXTE
		if l[i] == choix:
			draw_colored_polygon(PackedVector2Array([Vector2(x + 4, o - 6), Vector2(x + 8, o - 3), Vector2(x + 4, o)]), Jeu.ACCENT)
		_ecrire(nom, Vector2(x + 11, o), t)
		if dehors: # sa coque
			var v: Vaisseau = a.en_vol[l[i]]
			var part := clampf(v.coque / v.coque_max, 0.0, 1.0)
			RoueOrdres.etat(self, Vector2(x + 66, o), ConsignesVol.consigne_de(v) if v != a.vaisseau else "", part)

func _jauges(a: Aventure) -> void:
	var v := a.vaisseau
	var haut := _haut_jauges(a) - 58.0
	var y := size.y - 64.0 - haut
	_panneau(Rect2(6, y, 150, 58 + haut), Jeu.JOUEUR.darkened(0.3))
	_ecrire(v.fiche.nom, Vector2(11, y + 10), Jeu.JOUEUR)
	var alt := "%+d m" % int(v.hauteur)
	_ecrire(alt, Vector2(150 - _largeur(alt), y + 10), Jeu.TEXTE if absf(v.hauteur) < v.plafond() else Jeu.ENNEMI)
	var l := [["Coque", v.coque / v.coque_max, Jeu.VERT], ["Bouclier", v.bouclier / maxf(v.bouclier_max, 1.0), Jeu.JOUEUR],
		["Carburant", Profil.carburant / a.reserves.carburant, Jeu.ACCENT]]
	if _air_visible(a):
		l.insert(2, ["Air", Profil.oxygene / a.reserves.oxygene, Color("b4f7f5")])
	HudMissiles.reserve(self, v.reserve, Vector2(11, y + 64 + haut - 11))
	if v.fiche.furtivite > 0.0:
		l.append(["Furtif", v.camouflage, Color("9d78f2") if not v.furtif else Color.WHITE])
	if _retros_visibles(v):
		l.append(["Rétrofusées", v.retro, Color("b4f7f5")])
	if v.fiche.onde > 0.0: # pâle quand les moteurs prennent toute l'énergie
		l.append(["Onde", v.onde if v.a_une_onde() else 0.0, Color.WHITE if v.onde_charge > 0.0 else (Color("6fe0e8") if v.refus_onde() == "" else Color("3a6a78"))])
	var vit := kmh(v)
	_ecrire(HudVol.texte_g(v.g_subis), Vector2(66, y + 21), HudVol.teinte_g(v.g_subis))
	_ecrire("Vitesse", Vector2(11, y + 21), Jeu.TEXTE_DOUX)
	_ecrire(vit, Vector2(150 - _largeur(vit), y + 21), Color.WHITE)
	for i in l.size():
		var o := y + 31 + i * 10
		var bas: bool = l[i][1] < 0.25 and not l[i][0] in ["Bouclier", "Furtif", "Rétrofusées", "Onde"]
		_ecrire(l[i][0], Vector2(11, o), Jeu.ENNEMI if bas and fmod(a.temps, 0.7) < 0.4 else Jeu.TEXTE_DOUX)
		draw_rect(Rect2(72, o - 5, 78, 4), Color("05060f"))
		draw_rect(Rect2(72, o - 5, roundf(78 * clampf(l[i][1], 0, 1)), 4), Jeu.ENNEMI if bas else l[i][2])

## Alertes de l'espace, puis les bandits qui réclament.
func _alerter(v: Vaisseau) -> void:
	super(v)
	var a := aventure()
	if a.raid_menace > 0.0 and Profil.charge() >= 6 and a.projectiles.menaces(v).is_empty() and v.choc_dans == INF and not v.armature.en_feu():
		HudVol.consigne(self, 42, "payer", "payer les bandits (%d s)" % ceili(a.raid_menace), a.temps)
	elif a.patrouilles.consigne() != "":
		HudVol.consigne(self, 100, "payer", a.patrouilles.consigne(), a.temps, Color.WHITE)

## Schéma des organes, au-dessus de la soute.
func _etat(a: Aventure) -> void:
	var v := a.vaisseau
	var h := 24.0 + Profil.cale.size() * 9.0
	Schema.dessiner(self, Vector2(size.x - 116.0, size.y - 10.0 - h - Schema.TAILLE.y), v.armature, v.modele, v.repare, a.peut_reparer(), a.temps)

## Les bases du joueur : stock, et compte à rebours quand des pillards arrivent.
func _bases() -> void:
	var y := 30.0
	for id: String in Profil.colonies:
		var c: Colonie = Profil.colonies[id]
		if not c.active():
			continue
		var alerte := c.menace > 0.0
		var t := "%s  %d/%d" % [c.fiche().nom, c.charge(), c.places()]
		if alerte:
			t = "%s : %d pillards dans %d s" % [c.fiche().nom, c.assaillants, ceili(c.menace)]
		var w := _largeur(t) + 14.0
		_panneau(Rect2(6, y, w + 4, 13), Jeu.ENNEMI if alerte else Jeu.BORD)
		draw_rect(Rect2(10, y + 5, 4, 4), Jeu.ENNEMI if alerte else (Jeu.ACCENT if c.charge() >= c.places() else Jeu.VERT))
		_ecrire(t, Vector2(17, y + 10), Jeu.ENNEMI if alerte else Jeu.TEXTE)
		y += 15.0
	# contrats en cours, au-dessus des jauges
	y = size.y - 12.0 - _haut_jauges(partie as Aventure)
	for i in range(Profil.contrats.size() - 1, -1, -1):
		var t := Contrats.suivi(Profil.contrats[i])
		draw_rect(Rect2(6, y - 9, _largeur(t) + 14, 11), Color(Jeu.FOND, 0.75))
		draw_rect(Rect2(9, y - 5, 3, 3), Jeu.ACCENT)
		_ecrire(t, Vector2(16, y - 1), Jeu.TEXTE)
		y -= 12.0

func _soute(a: Aventure) -> void:
	var lignes: Array = Profil.cale.keys()
	var h := 24.0 + lignes.size() * 9.0
	var x := size.x - 116.0
	var y := size.y - 6.0 - h
	_panneau(Rect2(x, y, 110, h), Jeu.BORD)
	var n := Profil.charge()
	var plein := n >= int(a.reserves.soute)
	_ecrire("Soute", Vector2(x + 5, y + 10), Jeu.TEXTE_DOUX)
	var t := "%d/%d" % [n, a.reserves.soute]
	_ecrire(t, Vector2(x + 105 - _largeur(t), y + 10), Jeu.ENNEMI if plein else Jeu.TEXTE)
	draw_rect(Rect2(x + 5, y + 14, 100, 4), Color("05060f"))
	var k := x + 5.0
	for id: String in lignes: # une bande de couleur par matière
		var w := 100.0 * int(Profil.cale[id]) / float(a.reserves.soute)
		draw_rect(Rect2(k, y + 14, w, 4), Profil.ressource(id).couleur)
		k += w
	for i in lignes.size():
		var f := Profil.ressource(lignes[i])
		var o := y + 27 + i * 9
		draw_rect(Rect2(x + 5, o - 5, 4, 4), f.couleur)
		_ecrire(f.nom, Vector2(x + 13, o), Jeu.TEXTE)
		var q := str(int(Profil.cale[lignes[i]]))
		_ecrire(q, Vector2(x + 105 - _largeur(q), o), Jeu.TEXTE)

func _machines(a: Aventure) -> void:
	if Reseau.actif() and not a.arene and Reseau.protege(a.vaisseau.position):
		var z := "Zone protégée"
		_ecrire(z, Vector2(roundf((size.x - _largeur(z)) * 0.5), size.y - 36), Color(Jeu.VERT, 0.85))
	var l := a.postes()
	var gauche := 162.0
	var zone := size.x - gauche - 122.0
	var restes := l.map(func(p: Dictionary) -> int: return a.vaisseau.chargeurs.compte(p.groupe if p.groupe != "" else p.nom) if p.outil == Aventure.Outil.CANONS else -1)
	var noms := []
	for k in l.size():
		noms.append(l[k].nom + (" %d" % restes[k] if restes[k] >= 0 else ""))
	var besoin: float = noms.reduce(func(t: float, n: String) -> float: return t + _largeur(n) + 22.0, 0.0)
	var rangs := [noms] if besoin <= zone + 20.0 else [noms.slice(0, noms.size() / 2), noms.slice(noms.size() / 2)] # un géant a deux rangées de postes
	var i := 0
	for k in rangs.size():
		var places := Jeu.ranger_postes(rangs[k], gauche, zone)
		for q in places:
			var foreuse: bool = l[i].outil == Aventure.Outil.FOREUSE
			var chaud := a.vaisseau.chaleur_de(l[i].groupe if l[i].groupe != "" else l[i].nom) if l[i].outil == Aventure.Outil.CANONS and l[i].nom != "Tout" else [0.0, false]
			Jeu.dessiner_poste(self, Rect2(q[0], size.y - 24 - (rangs.size() - 1 - k) * 20, q[1], 18), i + 1, l[i].nom, i == a.poste_actuel(),
				a.chaleur if foreuse else 1.0 - chaud[0], Jeu.ENNEMI if foreuse and (a.surchauffe > 0.0 or a.chaleur > 0.75) or chaud[1] or chaud[0] > 0.75 else Jeu.ACCENT, restes[i])
			var muette := a.vaisseau.coupure_de(l[i].nom if l[i].groupe != "" or l[i].nom != "Tout" else "") if l[i].outil == Aventure.Outil.CANONS and l[i].nom != "Tout" else 0.0
			if muette > 0.0: # une charge ionique ou magnétique l'a fait taire
				var r := Rect2(q[0], size.y - 24 - (rangs.size() - 1 - k) * 20, q[1], 18)
				draw_rect(r, Color(Jeu.FOND, 0.72))
				draw_line(r.position + Vector2(3, r.size.y - 4), r.end - Vector2(3, r.size.y - 4), Color(Jeu.ENNEMI, 0.6), 1.0)
				var quand := "%d s" % ceili(muette)
				_ecrire(quand, (r.get_center() + Vector2(-_largeur(quand) * 0.5, 4)).round(), Jeu.ENNEMI)
			i += 1
	if a.vaisseau.escadrille:
		a.vaisseau.escadrille.dessiner(self, Vector2(gauche, size.y - 20 - rangs.size() * 20))

func _croix(c: Vector2, t: Color, e := 5) -> void:
	for q in [Vector2(-e - 3, 0), Vector2(e, 0), Vector2(0, -e - 3), Vector2(0, e)]:
		draw_rect(Rect2(c + q, Vector2(4, 1) if q.y == 0 else Vector2(1, 4)), t)

## Viseur, et ce que la machine choisie peut faire.
func _cockpit(_v: Vaisseau) -> void:
	var a := aventure()
	var c := _viseur()
	HudVol.voile(self, a.vaisseau.voile_g)
	_nez(a.vaisseau)
	_alerter(a.vaisseau)
	match a.outil:
		Aventure.Outil.FOREUSE:
			_croix(c, Jeu.VERT if a.sur_faille else (Jeu.ACCENT if not a.vise.is_empty() else Jeu.TEXTE), 3 if a.sur_faille else 5)
			if not a.vise.is_empty():
				_roche(a)
		Aventure.Outil.CANONS:
			_canons(a.vaisseau, c)
		Aventure.Outil.DRONES:
			var e := a.ennemi_vise(a.camera.oeil_visee(), a.camera.direction_visee())
			_croix(c, Jeu.ENNEMI if e else (Jeu.ACCENT if not a.vise.is_empty() else Jeu.JOUEUR), 6)
			if e:
				draw_rect(Rect2(_ecran(e.position) - Vector2(9, 9), Vector2(19, 19)), Jeu.JOUEUR, false, 1.0)
			var quoi := "Attaquer" if e else ("Miner" if not a.vise.is_empty() else "")
			_ecrire(quoi, c + Vector2(-_largeur(quoi) * 0.5, 26).round(), Jeu.JOUEUR)
		_:
			_croix(c, Color("9d78f2"))
			draw_arc(c, 34, 0, TAU, 32, Color("9d78f2", 0.35), 1.0)
			_harpon(a, c)
	_missiles(a.vaisseau, c)
	_radar(a)
	if a.bilan.scanner > 0.0 or a.vaisseau.radar and a.vaisseau.radar.t_sonde > 0.0:
		_scanner(a)
	_furtif(a.vaisseau, c)

## Camouflé : cadre discret, et alerte quand un ennemi est assez près pour voir le vaisseau.
func _furtif(v: Vaisseau, c: Vector2) -> void:
	if not v.furtif:
		return
	var vu := false
	var proche := false
	for e: Vaisseau in partie.flottes[1]:
		var l := e.position.distance_to(v.position) - v.demi_long
		vu = vu or l < Vaisseau.DISTANCE_REPERAGE
		proche = proche or l < Vaisseau.DISTANCE_REPERAGE * 1.8
	var t := Jeu.ENNEMI if vu else (Jeu.ACCENT if proche else Color("46c8ee"))
	for s in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var p: Vector2 = c + s * Vector2(46, 30)
		draw_rect(Rect2(p - Vector2(9 if s.x > 0 else 0, 0), Vector2(10, 1)), t)
		draw_rect(Rect2(p - Vector2(0, 9 if s.y > 0 else 0), Vector2(1, 10)), t)
	var texte := "Repéré !" if vu else ("Trop près" if proche else "Furtif")
	_ecrire(texte, c + Vector2(-_largeur(texte) * 0.5, -36).round(), t)

## Ce que le harpon peut accrocher, et la longueur du câble quand il tient quelque chose.
func _harpon(a: Aventure, c: Vector2) -> void:
	var r := a.recolte
	var o := r.prise
	if o.is_empty() and r.harpon == Recolte.Harpon.RANGE:
		o = r.viser(a.camera.oeil_visee(), a.camera.direction_visee(), a.bilan.grappin)
	var texte := "Lancer le harpon" if r.harpon == Recolte.Harpon.RANGE else ""
	if not o.is_empty():
		var nom: String = "%s x%d" % [Profil.ressource(o.id).nom, o.n] if o.has("n") else "Épave"
		texte = nom if r.prise.is_empty() else "%s  câble %d" % [nom, int(r.longueur)]
		if not a.camera.is_position_behind(o.pos):
			var e := _ecran(o.pos)
			for s in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				draw_rect(Rect2(e + s * 8.0 - Vector2(3 if s.x > 0 else 0, 0), Vector2(4, 1)), Color("9d78f2"))
				draw_rect(Rect2(e + s * 8.0 - Vector2(0, 3 if s.y > 0 else 0), Vector2(1, 4)), Color("9d78f2"))
	_ecrire(texte, c + Vector2(-_largeur(texte) * 0.5, -42).round(), Color("c9b4ff"))

func _roche(a: Aventure) -> void:
	var r := a.terrain.rochers[a.vise.id]
	var f := Profil.ressource(r.matiere)
	var p: Vector3 = r.pos + r.faille * r.rayon * 0.97
	var e := _ecran(p)
	if a.vise.a_portee:
		var t := 6.0 + sin(a.temps * 9.0) * 1.5
		var c := Color("ffe795") if not a.sur_faille else Jeu.VERT
		draw_colored_polygon(PackedVector2Array([e + Vector2(0, -t), e + Vector2(t, 0), e + Vector2(0, t), e + Vector2(-t, 0)]), Color(c, 0.45))
		draw_polyline(PackedVector2Array([e + Vector2(0, -t - 2), e + Vector2(t + 2, 0), e + Vector2(0, t + 2), e + Vector2(-t - 2, 0), e + Vector2(0, -t - 2)]), c, 1.0)
	var c2 := (size * 0.5).round()
	var texte := "%s %d" % [f.nom, ceili(r.stock)]
	if not a.vise.a_portee:
		texte += "  trop loin"
	_ecrire(texte, c2 + Vector2(-_largeur(texte) * 0.5, 26).round(), f.couleur if f.couleur.get_luminance() > 0.15 else f.couleur.lightened(0.4))

## Écran du radar, à côté de la carte, et contacts dans la vue.
func _radar(a: Aventure) -> void:
	var r := a.vaisseau.radar
	if r == null:
		return
	var points := []
	for c in a.comptoirs:
		points.append([c.pos, Jeu.VERT, 1])
	for v in a.amis:
		points.append([v.position, Jeu.JOUEUR, 1])
	for v: Vaisseau in a.en_vol.values():
		if v != a.vaisseau:
			points.append([v.position, Jeu.JOUEUR, 1])
	for q in a.terrain.rochers: # les roches font de l'ombre au radar : autant les voir
		if q.rayon > 22.0 and absf(q.pos.x - a.vaisseau.position.x) < 900.0 and absf(q.pos.z - a.vaisseau.position.z) < 900.0:
			points.append([q.pos, Color("67534b"), 1])
	HudRadar.ecran(self, r, Vector2(size.x - 142, 42), 34.0, a.vaisseau.visee + a.camera.regard.x, points, a.temps)
	var cible := a.vaisseau.cible_radar()
	var canon := Commandes.canon_d_avance(a.vaisseau)
	var ou := Commandes.point_d_avance(a.vaisseau, cible) if cible else Vector3.INF
	var portee := Commandes.portee_reelle(a.vaisseau, canon, ou) if canon and cible else 0.0
	if canon == null: # rayons, missiles : pas de point d'avance, mais une portée
		for t in a.vaisseau.tourelles:
			if a.vaisseau.armes_en_main in ["", t.arme.nom]:
				portee = maxf(portee, t.portee_manuelle())
	var arme := a.outil == Aventure.Outil.CANONS
	HudRadar.marques(self, a.camera, r, ou if arme else Vector3.INF, portee if arme else 0.0, a.temps)

## Le scanner nomme le minerai des astéroïdes proches.
func _scanner(a: Aventure) -> void:
	var portee := float(a.bilan.scanner)
	if a.vaisseau.radar and a.vaisseau.radar.t_sonde > 0.0: # l'impulsion sonde aussi la roche
		portee = maxf(portee, a.vaisseau.radar.sonde)
	for r in a.terrain.rochers:
		if r.rayon > 0.0 and r.has("matiere") and r.pos.distance_to(a.vaisseau.position) < portee and not a.camera.is_position_behind(r.pos):
			var e := _ecran(r.pos)
			if Rect2(Vector2(6, 40), size - Vector2(12, 120)).has_point(e):
				var f := Profil.ressource(r.matiere)
				draw_rect(Rect2(e - Vector2(2, 2), Vector2(4, 4)), f.couleur)
				if f.prix >= 10:
					_ecrire(f.nom, e + Vector2(5, 3), f.couleur.lightened(0.2))

func _indicateurs() -> void:
	_etiquettes.clear()
	_noms.clear()
	var a := aventure()
	if not a.arene: # dans l'arène, les planètes ne sont qu'un décor
		_zone_descente()
	if a.evenement == Aventure.Evenement.IONIQUE: # le radar ne voit plus rien
		return
	for c in a.comptoirs:
		var camp := Factions.du_comptoir(c.id)
		var teinte := Factions.fiche(camp).couleur if camp != "" else Jeu.VERT
		_indicateur(c.pos, teinte, c.fiche.nom)
		var e := _ecran(c.pos + Vector3.UP * 60.0)
		if not a.camera.is_position_behind(c.pos) and Rect2(Vector2(20, 40), size - Vector2(40, 130)).has_point(e):
			_nommer(c.fiche.nom, e, Color(teinte, 0.4) if a.terrain.cache_par_monde(a.camera.global_position, c.pos) else teinte) # pâle : il est derrière une planète
	for id: String in a.balises: # nos bases, sur leur planète
		var b: Node3D = a.balises[id]
		var nom := "Base de %s" % Profil.colonies[id].fiche().nom
		var tete := b.position + Vector3.UP * 300.0
		var alerte: bool = Profil.colonies[id].menace > 0.0
		var teinte := Jeu.ENNEMI if alerte else Balise.COULEUR
		_indicateur(tete, teinte, nom)
		if not a.camera.is_position_behind(b.position) and not a.terrain.cache_par_monde(a.camera.global_position, tete):
			for p in [b.position, tete]:
				var e := _ecran(p)
				if Rect2(Vector2(20, 30), size - Vector2(40, 120)).has_point(e):
					Balise.icone(self, e + Vector2(0, -8), teinte)
					_nommer(nom, e - Vector2(0, 14), teinte)
					break
	for v in a.amis:
		_indicateur(v.position, Jeu.JOUEUR, Reseau.pseudo_de(v.jumeau.peer))
	for v: Vaisseau in a.flottes[1]:
		if v.jumeau and not v.jumeau.pnj and v.repere and a.connu(v):
			_indicateur(v.position, Jeu.ENNEMI, Reseau.pseudo_de(v.jumeau.peer))
	if a.arene and Reseau.rencontre.en_vagues(): # les quatre plus proches suffisent, et toujours le chef
		var ici := a.vaisseau.position if a._pilote_en_vie() else a.camera.centre
		var l: Array = a.flottes[1].filter(func(v: Variant) -> bool: return is_instance_valid(v) and v.vivant and (a.connu(v) or v.fiche == Reseau.rencontre.mode.boss))
		l.sort_custom(func(x: Vaisseau, y: Vaisseau) -> bool: return x.position.distance_squared_to(ici) < y.position.distance_squared_to(ici))
		for i in l.size():
			var chef: bool = l[i].fiche == Reseau.rencontre.mode.boss
			if i < 4 or chef:
				_indicateur(l[i].position, Jeu.ENNEMI, l[i].fiche.nom.to_upper() if chef else "ENNEMI")
	for n in a.nids:
		if n.repere and a.connu(n):
			_indicateur(n.position, Jeu.ENNEMI, "NID")
	for d in a.drones_en_vol():
		var e := _ecran(d.position)
		if not a.camera.is_position_behind(d.position) and Rect2(Vector2.ZERO, size).has_point(e):
			draw_rect(Rect2(e + Vector2(-1, -9), Vector2(3, 1)), d.fiche.couleur)
			draw_rect(Rect2(e + Vector2(0, -8), Vector2(1, 1)), d.fiche.couleur)
	for b in a._bandits if not a.arene else []:
		if is_instance_valid(b) and a.connu(b):
			_indicateur(b.position, Jeu.ENNEMI, "BANDIT" if b.faction == "" else Factions.fiche(b.faction).nom.get_slice(" ", 1).to_upper())

## Au volant, les lieux hors de vue s'affichent sur les côtés : du côté où il faut tourner.
func _indicateur(p: Vector3, c: Color, nom: String) -> void:
	var a := aventure()
	if a.commandes.conduite == null:
		super(p, c, nom)
		return
	if not a.camera.is_position_behind(p) and Rect2(Vector2.ZERO, size).has_point(a.camera.unproject_position(p)):
		return
	if a.vaisseau.armature.hors_service("3_radar"): # sans radar, plus de repères au bord de l'écran
		return
	var d := p - a.vaisseau.position
	var tour := angle_difference(a.vaisseau.visee, atan2(-d.x, -d.z))
	var droite := tour < 0.0
	var vertical := 0 if absf(d.y) < maxf(90.0, Vector2(d.x, d.z).length() * 0.18) else int(signf(d.y)) # il faudra aussi monter ou descendre
	if absf(tour) < 0.6: # en face, mais au-dessus ou au-dessous de l'image
		var haut := d.normalized().y > a.camera.direction_visee().y
		var o := Vector2(clampf(size.x * 0.5 - tour * size.x * 0.6, 150.0, size.x - 150.0), 30.0 if haut else size.y - 92.0).round()
		if haut:
			o.x = clampf(o.x, 210.0, size.x - 250.0) # entre les bases et la carte
		elif absf(o.x - size.x * 0.5) < 130.0: # le vaisseau est là
			o.x = size.x * 0.5 + (130.0 if tour <= 0.0 else -130.0)
		while _etiquettes.any(func(r: Rect2) -> bool: return r.has_point(o)):
			o.y += 11.0 if haut else -11.0
		_etiquettes.append(Rect2(o - Vector2(60, 5), Vector2(120, 10)))
		var t2 := "%s %d" % [nom, int(d.length() / 10.0)]
		_ecrire(t2, o + Vector2(-roundf(_largeur(t2) * 0.5), 0), c)
		_pointe(o + Vector2(_largeur(t2) * 0.5 + 7, -3), 1 if haut else -1, c)
		return
	var y := 118.0
	while _etiquettes.any(func(r: Rect2) -> bool: return r.has_point(Vector2(1.0 if droite else 0.0, y))):
		y += 12.0
	_etiquettes.append(Rect2(0.5 if droite else -0.5, y - 5, 1.0, 10))
	var t := "%s %d" % [nom, int(d.length() / 10.0)]
	var x := size.x - (14.0 if a.escadre().is_empty() else 122.0) if droite else 8.0 # à côté de la liste du pont
	var s := 1.0 if droite else -1.0
	draw_colored_polygon(PackedVector2Array([Vector2(x + 3 + s * 4, y - 3), Vector2(x + 3 - s * 2, y - 7), Vector2(x + 3 - s * 2, y + 1)]), c)
	_ecrire(t, Vector2(x - 6 - _largeur(t) if droite else x + 12, y), c)
	if vertical != 0:
		_pointe(Vector2(x - 14 - _largeur(t) if droite else x + 18 + _largeur(t), y - 3), vertical, c)

## Petit triangle : 1 = plus haut, -1 = plus bas.
func _pointe(p: Vector2, sens: int, c: Color) -> void:
	p = p.round()
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, -3 * sens), p + Vector2(3, 2 * sens), p + Vector2(-3, 2 * sens)]), c)
