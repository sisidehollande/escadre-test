## État complet d'un vaisseau ou d'une machine : organes, armes et munitions, soute, masse et performances (touche « fiche »).
## Le même écran dans l'espace et au sol. Tout ce qu'il montre vient de releve(), un simple dictionnaire.
class_name FicheVaisseau
extends Control

const CADRE := Rect2(14, 8, 612, 344)
const COL := [24.0, 216.0, 424.0]
const LARGE := [180.0, 196.0, 192.0]
const PAS := 11.0

## Fonction qui relève l'état à montrer. Elle est rappelée à chaque image quand le jeu tourne derrière (à plusieurs).
var releve: Callable
var fermer: Callable
var reparer: Callable        ## vide : rien à réparer d'ici
var _d := {}
var _defile := 0
var _survol := -1
var _temps := 0.0
var _b_reparer: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	add_child(h)
	if reparer.is_valid():
		_b_reparer = _bouton("Réparer", reparer)
		h.add_child(_b_reparer)
	h.add_child(_bouton("Fermer", fermer))
	h.position = Vector2(CADRE.end.x - (174.0 if reparer.is_valid() else 90.0), CADRE.position.y + 6)
	_d = releve.call()

func _bouton(t: String, f: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(78, 16)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func() -> void:
		Sons.jouer("clic")
		f.call())
	return b

func _process(delta: float) -> void:
	_temps += delta
	var d: Dictionary = releve.call()
	if d.is_empty(): # il n'est plus là
		fermer.call()
		return
	_d = d
	if _b_reparer:
		_b_reparer.text = "Arrêter" if d.get("repare", false) else "Réparer"
		_b_reparer.disabled = not d.get("reparable", false)
	queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_defile = maxi(_defile + (1 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1), 0)
	accept_event()

# ------------------------------------------------------------------ dessin
func _ecrire(t: String, x: float, y: float, c: Color, large := -1.0) -> void:
	draw_string(Jeu.police_texte, Vector2(x, y), t, HORIZONTAL_ALIGNMENT_LEFT, large, 8, c)

func _large(t: String) -> float:
	return Jeu.police_texte.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x

func _a_droite(t: String, x: float, y: float, c: Color) -> void:
	_ecrire(t, x - _large(t), y, c)

func _titre(t: String, col: int, y: float) -> void:
	_ecrire(t, COL[col], y, Jeu.ACCENT)
	draw_rect(Rect2(COL[col], y + 3, LARGE[col], 1), Jeu.BORD)

func _barre(x: float, y: float, w: float, part: float, c: Color) -> void:
	draw_rect(Rect2(x, y, w, 4), Color("05060f"))
	draw_rect(Rect2(x, y, roundf(w * clampf(part, 0.0, 1.0)), 4), c)

static func teinte(part: float) -> Color:
	return Jeu.VERT if part >= 0.7 else (Jeu.ACCENT if part >= 0.35 else Jeu.ENNEMI)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("05060f", 0.72))
	draw_rect(CADRE, Color(Jeu.FOND, 0.97))
	draw_rect(Rect2(CADRE.position + Vector2(0.5, 0.5), CADRE.size - Vector2.ONE), Jeu.JOUEUR.darkened(0.2), false, 1.0)
	if _d.is_empty():
		return
	draw_string(Jeu.police_titre, Vector2(COL[0], 28), _d.nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
	_ecrire(_d.classe, COL[0] + Jeu.police_titre.get_string_size(_d.nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 8, 27, Jeu.TEXTE_DOUX)
	_colonne_vaisseau()
	_colonne_organes()
	_colonne_charge()

func _colonne_vaisseau() -> void:
	var x: float = COL[0]
	var r := Rect2(x, 38, LARGE[0], 142)
	draw_rect(r, Color("05060f", 0.6))
	for i in 9: # quadrillage de plan
		draw_rect(Rect2(x + i * 22.5, 38, 1, 142), Color(Jeu.BORD, 0.25))
	for i in 7:
		draw_rect(Rect2(x, 38 + i * 23.6, LARGE[0], 1), Color(Jeu.BORD, 0.25))
	if _d.armature:
		Schema.silhouette(self, r.grow(-6), _d.armature, _d.modele, _temps)
		var l := _lignes_organes()
		if _survol >= 0 and _survol < l.size() and fmod(_temps, 0.4) < 0.28: # l'organe montré du doigt dans la liste
			var a: Armature = _d.armature
			var q := r.grow(-6)
			var k := minf(q.size.x / (a.demi.x * 2.0), q.size.y / (a.demi.z * 2.0))
			for o: Armature.Organe in l[_survol].organes:
				var t := (Vector2(o.demi.x, o.demi.z) * 2.0 * k).max(Vector2(3, 3)) + Vector2(4, 4)
				draw_rect(Rect2((q.get_center() + Vector2(o.centre.x, o.centre.z) * k - t * 0.5).round() + Vector2(0.5, 0.5), t.round()), Color.WHITE, false, 1.0)
	elif _d.modele and _d.modele.icone:
		var t: Vector2 = _d.modele.icone.get_size()
		t *= minf(r.size.x * 0.8 / t.x, r.size.y * 0.8 / t.y)
		draw_texture_rect(_d.modele.icone, Rect2((r.get_center() - t * 0.5).round(), t), false)
	var y := 192.0
	for b: Array in _d.barres: # nom, texte, part, couleur
		_ecrire(b[0], x, y, Jeu.TEXTE_DOUX)
		_a_droite(b[1], x + LARGE[0], y, Jeu.TEXTE)
		_barre(x, y + 2, LARGE[0], b[2], b[3])
		y += 15.0
	y += 1.0
	for i in _d.chiffres.size(): # deux colonnes
		var c: Array = _d.chiffres[i]
		var k: float = x + 94.0 * (i % 2)
		_ecrire(c[0], k, y + PAS * (i / 2), Jeu.TEXTE_DOUX)
		_a_droite(c[1], k + 86.0, y + PAS * (i / 2), c[2] if c.size() > 2 else Jeu.TEXTE)

## Les organes identiques tiennent sur une ligne. Les plus abîmés d'abord.
func _lignes_organes() -> Array:
	var l := {}
	for o: Armature.Organe in _d.armature.organes:
		var nom := o.nom
		for fin in [" à gauche", " à droite", " au centre", " à l'avant", " à l'arrière"]:
			nom = nom.trim_suffix(fin)
		var g: Dictionary = l.get_or_add(nom, {"nom": nom, "organes": [], "part": 0.0, "pire": 1.0, "morts": 0, "feu": false, "urgence": o.fiche.urgence})
		g.organes.append(o)
		g.part += o.part()
		g.pire = minf(g.pire, o.part())
		g.morts += int(o.pv <= 0.0)
		g.feu = g.feu or o.feu > 0.0
	var t := l.values()
	for g: Dictionary in t:
		g.part /= g.organes.size()
	t.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.feu != b.feu:
			return a.feu
		return a.pire < b.pire if absf(a.pire - b.pire) > 0.005 else a.urgence < b.urgence)
	return t

func _colonne_organes() -> void:
	var x: float = COL[1]
	_titre("Composants" if _d.armature else "Description", 1, 46)
	_survol = -1
	if _d.armature == null:
		var y0 := 62.0
		for l in _couper(_d.get("texte", ""), LARGE[1]):
			_ecrire(l, x, y0, Jeu.TEXTE_DOUX)
			y0 += PAS
		return
	var l := _lignes_organes()
	const VISIBLES := 20
	_defile = clampi(_defile, 0, maxi(l.size() - VISIBLES, 0))
	var souris := get_local_mouse_position()
	var y := 60.0
	for i in range(_defile, mini(_defile + VISIBLES, l.size())):
		var g: Dictionary = l[i]
		if Rect2(x - 3, y - 9, LARGE[1] + 6, PAS).has_point(souris):
			_survol = i
			draw_rect(Rect2(x - 3, y - 8, LARGE[1] + 6, PAS), Color(Jeu.FOND_CLAIR, 0.9))
		var c := teinte(g.pire) if g.morts < g.organes.size() else Jeu.ENNEMI
		if g.feu and fmod(_temps, 0.4) < 0.2:
			c = Color("ffe795")
		draw_rect(Rect2(x, y - 6, 4, 6), c)
		var n := "" if g.organes.size() == 1 else " x%d" % g.organes.size()
		_ecrire(g.nom + n, x + 8, y, Jeu.TEXTE if g.pire >= 0.7 else c, 122)
		_barre(x + 132, y - 5, 34, g.part, c)
		var e := "FEU" if g.feu else ("mort" if g.morts == g.organes.size() else ("%d mort%s" % [g.morts, "s" if g.morts > 1 else ""] if g.morts > 0 else "%d %%" % roundi(g.part * 100.0)))
		_a_droite(e, x + LARGE[1], y, c)
		y += PAS
	if l.size() > VISIBLES:
		_a_droite("molette : %d/%d" % [_defile + VISIBLES, l.size()], x + LARGE[1], 45, Jeu.TEXTE_DOUX)
	# ce que change la ligne montrée, ou le pire souci à bord
	var g: Dictionary = l[_survol] if _survol >= 0 else l[0]
	var o: Armature.Organe = g.organes[0]
	draw_rect(Rect2(x, 286, LARGE[1], 1), Jeu.BORD)
	if _survol < 0 and g.pire >= 0.7 and not g.feu:
		_ecrire("Tous les organes marchent", x, 299, Jeu.VERT)
	else:
		_ecrire(g.nom, x, 299, Color.WHITE)
		var y1 := 310.0
		for t in _couper(("S'il casse : " if g.pire > 0.0 else "") + (o.fiche.panne if o.fiche.panne != "" else "rien de grave."), LARGE[1]).slice(0, 3):
			_ecrire(t, x, y1, Jeu.TEXTE_DOUX if g.pire > 0.0 else Jeu.ENNEMI)
			y1 += 10.0

func _couper(texte: String, large: float) -> Array[String]:
	var l: Array[String] = [""]
	for mot in texte.split(" "):
		var essai: String = (l[-1] + " " + mot).strip_edges()
		if _large(essai) > large and l[-1] != "":
			l.append(mot)
		else:
			l[-1] = essai
	return l

func _colonne_charge() -> void:
	var x: float = COL[2]
	var w: float = LARGE[2]
	_titre("Armes et munitions", 2, 46)
	var y := 60.0
	if _d.armes.is_empty():
		_ecrire("Aucune arme", x, y, Jeu.TEXTE_DOUX)
		y += PAS
	for a: Dictionary in _d.armes.slice(0, 11):
		var mort: bool = a.get("marche", a.nombre) <= 0
		draw_rect(Rect2(x, y - 6, 3, 6), a.couleur)
		_ecrire(a.nom + (" x%d" % a.nombre if a.nombre > 1 else ""), x + 7, y, Jeu.ENNEMI if mort else Jeu.TEXTE, 98)
		if mort:
			_a_droite("hors service", x + w, y, Jeu.ENNEMI)
		elif a.reste < 0:
			_a_droite("énergie", x + w, y, Jeu.JOUEUR)
		else:
			var part: float = float(a.reste) / maxf(a.plein, 1.0)
			_a_droite("%d/%d" % [a.reste, a.plein], x + w, y, Jeu.TEXTE if part > 0.25 else Jeu.ENNEMI)
			_barre(x + 106, y - 5, 32, part, teinte(part))
		y += PAS
	if _d.armes.size() > 11:
		_ecrire("et %d autres" % (_d.armes.size() - 11), x + 7, y, Jeu.TEXTE_DOUX)
		y += PAS
	y += 9.0
	if _d.has("soute"):
		_titre("Soute", 2, y)
		var s: Dictionary = _d.soute
		_a_droite("%d/%d" % [s.charge, s.places], x + w, y, Jeu.ENNEMI if s.charge >= s.places else Jeu.TEXTE)
		y += 8.0
		_barre(x, y, w, float(s.charge) / maxf(s.places, 1.0), Color("1c2338"))
		var k := x
		for m: Array in s.lignes: # nom, couleur, quantité
			var t: float = minf(w * m[2] / maxf(s.places, 1.0), x + w - k)
			draw_rect(Rect2(k, y, t, 4), m[1])
			k += t
		y += 14.0
		if s.lignes.is_empty():
			_ecrire("Vide", x, y, Jeu.TEXTE_DOUX)
			y += PAS
		for i in mini(s.lignes.size(), 12): # deux colonnes
			var m: Array = s.lignes[i]
			var c: float = x + 98.0 * (i % 2)
			draw_rect(Rect2(c, y - 5, 4, 4), m[1])
			_ecrire(m[0], c + 7, y, Jeu.TEXTE, 66)
			_a_droite(str(m[2]), c + 92.0, y, Jeu.TEXTE)
			if i % 2 == 1 or i == mini(s.lignes.size(), 12) - 1:
				y += PAS
		y += 9.0
	if not _d.a_bord.is_empty() and y < 330.0:
		_titre("À bord", 2, y)
		y += 14.0
		for i in _d.a_bord.size():
			if y > 344.0:
				break
			var m: Array = _d.a_bord[i] # nom, texte, couleur
			_ecrire(m[0], x, y, Jeu.TEXTE, 120)
			_a_droite(m[1], x + w, y, m[2])
			y += PAS

# ------------------------------------------------------------------ relevés
static func _kmh(v: float, sol := false) -> String:
	return "%d km/h" % roundi(v * (CameraTactique.pilotage().kmh_sol if sol else CameraTactique.pilotage().kmh))

static func _g(a: float) -> String:
	return ("%.1f g" % (a / Physique.reglages().g)).replace(".", ",")

static func _la_soute(places: int) -> Dictionary:
	var l := []
	for id: String in Profil.cale:
		l.append([Profil.ressource(id).nom, Profil.ressource(id).couleur, int(Profil.cale[id])])
	if Contrats.passagers() > 0:
		l.append(["Passagers", Color("ffe795"), Contrats.passagers()])
	return {"places": places, "charge": Profil.charge(), "lignes": l}

## « marche » : nombre de canons encore en état, par nom d'arme.
static func _les_armes(armes: Array, c: Chargeurs, reserve: Leurres.Reserve, marche: Callable) -> Array:
	var l := []
	var vues := {}
	for a: DonneesArme in armes:
		if vues.has(a.nom):
			vues[a.nom].nombre += 1
			continue
		vues[a.nom] = {"nom": a.nom, "nombre": 1, "couleur": a.couleur, "reste": c.compte(a.nom) if c else (-1 if a.chargeur <= 0 else a.chargeur), "plein": int(c.plein.get(a.nom, 1)) if c else maxi(a.chargeur, 1)}
		l.append(vues[a.nom])
	for d: Dictionary in l:
		d["marche"] = marche.call(d.nom, d.nombre)
	if reserve:
		for g in 2:
			if reserve.plein[g] > 0:
				l.append({"nom": ["Leurres", "Paillettes"][g], "nombre": 1, "couleur": [Color("f5ad38"), Color("d8e4e6")][g], "reste": int(reserve.stock[g]), "plein": int(reserve.plein[g])})
	return l

static func _canons_vivants(a: Armature, armes: Array, nom: String, nombre: int) -> int:
	var n := nombre
	for o in a.de("a_canon"):
		if o.pv <= 0.0 and o.tourelle >= 0 and o.tourelle < armes.size() and armes[o.tourelle].nom == nom:
			n -= 1
	for o in a.de("l_bombes"):
		if o.pv <= 0.0 and o.nom.begins_with(nom):
			n -= 1
	return n

## Un vaisseau dans l'espace. « plan » : son dessin. « commun » : il porte la soute et les réserves de tous.
static func d_un_vaisseau(v: Vaisseau, plan: Plan, commun: bool) -> Dictionary:
	var b := plan.bilan() if plan else {}
	var masse := v.fiche.masse
	var cargaison: float = masse / v.charge - masse
	var d := {"nom": v.fiche.nom, "classe": plan.fiche_gabarit().nom if plan else "", "armature": v.armature, "modele": v.modele, "repare": v.repare,
		"reparable": v.repare or not v.armature.soucis().is_empty(), "a_bord": []}
	d["barres"] = [["Coque", "%d/%d" % [maxi(ceili(v.coque), 0), v.coque_max], v.coque / v.coque_max, teinte(v.coque / v.coque_max)]]
	if v.bouclier_max > 0.0:
		d.barres.append(["Bouclier", "%d/%d" % [v.bouclier, v.bouclier_max], v.bouclier / v.bouclier_max, Jeu.JOUEUR])
	if commun and not b.is_empty():
		d.barres.append(["Carburant", "%d/%d" % [Profil.carburant, b.carburant], Profil.carburant / b.carburant, Jeu.ACCENT])
		d.barres.append(["Oxygène", "%d/%d" % [Profil.oxygene, b.oxygene], Profil.oxygene / b.oxygene, Color("b4f7f5")])
	var acc := v.fiche.acceleration * v.bonus_moteur * v.armature.poussee() * v.charge
	var abime := v.armature.poussee() < 0.98
	d["chiffres"] = [["Vitesse", _kmh(v.fiche.vitesse * v.bonus_moteur * v.armature.poussee()), Jeu.ENNEMI if abime else Jeu.TEXTE], ["Poussée", _g(acc), Jeu.ENNEMI if abime else Jeu.TEXTE],
		["Virage", "%d °/s" % roundi(v.fiche.virage * v.armature.agilite())], ["Frein", _g(v.fiche.frein * v.charge) if v.a_des_retrofusees() else "demi-tour"],
		["Masse", "%d t" % roundi(masse)], ["Cargaison", "+%d t" % roundi(cargaison), Jeu.ACCENT if cargaison > masse * 0.1 else Jeu.TEXTE]]
	d.chiffres.append(_du_radar(v.fiche.radar_portee, v.armature))
	d.chiffres.append(["Balaie", "%d°" % roundi(v.fiche.radar_secteur)])
	d.chiffres.append(["Blindage", "%d mm" % roundi(Balistique.blindage_vaisseau(v))])
	if v.fiche.furtivite > 0.0:
		d.chiffres.append(["Furtif", "%d %%" % roundi(v.camouflage * 100.0)])
	if v.fiche.onde > 0.0:
		d.chiffres.append(["Onde", ("%d %%" % roundi(v.onde * 100.0)) if v.a_une_onde() else "hors service", teinte(v.onde if v.a_une_onde() else 0.0)])
	if v.a_des_retrofusees():
		d.chiffres.append(["Rétros", "%d %%" % roundi(v.retro * 100.0), teinte(v.retro)])
	d["armes"] = _les_armes(v.fiche.armes + v.fiche.bombes, v.chargeurs, v.reserve, func(nom: String, n: int) -> int: return _canons_vivants(v.armature, v.fiche.armes, nom, n))
	if commun and Jeu.aventure and not b.is_empty():
		d["soute"] = _la_soute(int(b.soute))
	return d

static func d_un_porteur(p: Porteur, plan: Plan) -> Dictionary:
	var b := plan.bilan()
	var masse := p.masse_vide
	var charge := Physique.part_chargee(masse, Profil.charge())
	var part := p.coque / p.fiche.coque
	var d := {"nom": p.fiche.nom, "classe": plan.fiche_gabarit().nom, "armature": p.armature, "modele": p.modele, "repare": p.repare, "reparable": p.repare or not p.armature.soucis().is_empty(), "a_bord": []}
	d["barres"] = [["Coque", "%d/%d" % [maxi(ceili(p.coque), 0), p.fiche.coque], part, teinte(part)],
		["Carburant", "%d/%d" % [Profil.carburant, b.carburant], Profil.carburant / b.carburant, Jeu.ACCENT], ["Oxygène", "%d/%d" % [Profil.oxygene, b.oxygene], Profil.oxygene / b.oxygene, Color("b4f7f5")],
		["Turbo", "%d %%" % roundi(p.turbo * 100.0), p.turbo, Jeu.JOUEUR]]
	var pousse := p.armature.poussee()
	d["chiffres"] = [["Vitesse", _kmh(p.vitesse_air * sqrt(pousse), true), Jeu.ENNEMI if pousse < 0.98 else Jeu.TEXTE], ["Poussée", _g(p.poussee_air * pousse * charge), Jeu.ENNEMI if pousse < 0.98 else Jeu.TEXTE],
		["Virage", "%d °/s" % roundi(rad_to_deg(p.virage_air) * p.armature.agilite())], ["Frein", _g(p.frein_retro * charge * Physique.reglages().retro_dans_l_air) if p.a_des_retrofusees() else "aérofreins"],
		["Masse", "%d t" % roundi(masse)], ["Cargaison", "+%d t" % roundi(masse / charge - masse)],
		["Pesanteur", _g(Physique.pesanteur(p.convoi.trajet))], ["Air", "x%s" % str(snappedf(p.convoi.trajet.densite_air, 0.01)).replace(".", ",")]]
	if p.radar:
		d.chiffres.append(_du_radar(p.radar.portee, p.armature))
	d["armes"] = _les_armes(p.armes_vaisseau + p.bombes_vaisseau, p.chargeurs, p.reserve, func(nom: String, n: int) -> int: return _canons_vivants(p.armature, p.armes_vaisseau, nom, n))
	d["soute"] = _la_soute(int(b.soute))
	for id: String in Profil.mechas:
		if int(Profil.mechas[id]) > 0:
			var f: DonneesMachine = load("res://donnees/machines/%s.tres" % id)
			if f:
				d.a_bord.append([f.nom, "x%d" % int(Profil.mechas[id]), Jeu.TEXTE])
	return d

static func _du_radar(portee: float, a: Armature) -> Array:
	var part := lerpf(0.35, 1.0, a.rendement("3_radar"))
	return ["Radar", "en panne" if a.hors_service("3_radar") else str(roundi(portee * part / 10.0)), teinte(a.rendement("3_radar"))]

## Un mécha, un speeder, un camion : pas d'organes, mais ses réserves et ses armes.
static func d_une_machine(m: Machine) -> Dictionary:
	var part := m.coque / m.fiche.coque
	var d := {"nom": m.fiche.nom, "classe": m.fiche.ia, "armature": null, "modele": m.modele, "a_bord": [], "texte": m.fiche.description}
	d["barres"] = [["Coque", "%d/%d" % [maxi(ceili(m.coque), 0), m.fiche.coque], part, teinte(part)], ["Énergie, oxygène", "%d %%" % roundi(100.0 * m.energie / m.fiche.energie), m.energie / m.fiche.energie, Jeu.JOUEUR]]
	if m is Mecha and m.fiche.bouclier > 0.0:
		d.barres.append(["Bouclier", "%d/%d" % [m.bouclier, m.fiche.bouclier], m.bouclier / m.fiche.bouclier, Jeu.JOUEUR])
	if m is Mecha:
		d.barres.append(["Propulseurs", "%d %%" % roundi(m.carburant * 100.0), m.carburant, Color.WHITE])
		d["soute"] = {"places": int(m.fiche.soute), "charge": roundi(m.soute), "lignes": [["Minerai", Jeu.ACCENT, roundi(m.soute)]] if m.soute >= 0.5 else []}
	if m is Speeder:
		d.barres.append(["Turbo", "%d %%" % roundi(m.turbo * 100.0), m.turbo, Jeu.ACCENT])
	d["chiffres"] = [["Vitesse", _kmh(m.fiche.vitesse, true)], ["Masse", "%d t" % roundi(m.fiche.masse)], ["Pesanteur", _g(Physique.pesanteur(m.convoi.trajet))], ["Tenue", "x%s" % str(snappedf(1.0 / maxf(m.fiche.fragilite, 0.1), 0.1)).replace(".", ",")]]
	d.chiffres.append(["Sonar", str(roundi(m.fiche.sonar / 10.0))])
	if m.fiche.blindage > 0.0:
		d.chiffres.append(["Blindage", "%d mm" % roundi(m.fiche.blindage)])
	d["armes"] = _les_armes(m.arsenal.map(func(a: ArmeSol) -> DonneesArme: return a.arme), m.chargeurs, null, func(_nom: String, n: int) -> int: return n)
	return d
