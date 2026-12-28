## Le garage : trouve tout seul où une pièce peut se monter sur un vaisseau, ou dit pourquoi elle ne va pas.
## La page qui s'en sert est dans hangar.gd. Pour choisir l'emplacement au pixel près, il y a l'atelier.
class_name Garage
extends RefCounted

const G := DonneesModule.Genre
## Une arme ou un équipement doit reposer au moins pour cette part sur le vaisseau.
const APPUI := 0.5
## Place qu'une arme (ou une autre pièce) peut prendre, en part de la surface du vaisseau. Une petite arme va toujours.
const PART_ARME := 0.08
const PART_PIECE := 0.25
const TOUJOURS := 25

static var _vus := {}
static var _plan_vu := ""

## Où monter cette pièce : {"pose": la pièce placée, "retire": n° de la pièce remplacée ou -1, "refus": pourquoi c'est impossible}.
## Toutes les marques d'une pièce ont la même forme : un seul calcul sert pour toutes.
static func essayer(plan: Plan, id: String) -> Dictionary:
	_oublier_si_change(plan)
	var piece := id.get_slice("@", 0)
	if not _vus.has(piece):
		_vus[piece] = _essayer(plan, piece)
	var e: Dictionary = _vus[piece]
	if e.pose.is_empty() or piece == id:
		return e
	var r := e.duplicate()
	r.pose = e.pose.duplicate()
	r.pose.id = id
	return r

## Déjà calculé ? La page du garage ne calcule qu'une pièce par image, pour ne jamais figer l'écran.
static func connu(plan: Plan, id: String) -> bool:
	_oublier_si_change(plan)
	return _vus.has(id.get_slice("@", 0))

static func _oublier_si_change(plan: Plan) -> void:
	var cle := "%d %d" % [plan.get_instance_id(), hash([plan.modules, plan.couleur])]
	if cle != _plan_vu:
		_vus.clear()
		_releve.clear()
		_plan_vu = cle

## Ce que l'on relève sur le plan une fois pour toutes les pièces : matière, places prises, tuyères, chambres.
static var _releve := {}

static func _relever(plan: Plan) -> Dictionary:
	var w := plan.large
	var solide := plan.matiere()
	var prises := PackedByteArray()
	prises.resize(w * plan.long)
	var r := {"solide": solide, "surface": solide.size() - solide.count(0), "bouches": [] as Array[Rect2i], "chambres": [], "genres": {}, "miroirs": {}}
	for m in plan.modules:
		var g := Plan.module(m.id)
		var q := Plan.rect(m)
		if not g.porteuse:
			for y in range(maxi(q.position.y, 0), mini(q.end.y, plan.long)):
				for x in range(maxi(q.position.x, 0), mini(q.end.x, w)):
					prises[x + y * w] = 1
		if g.genre in [G.MOTEUR, G.TUYERE]:
			r.bouches.append(Rect2i(q.position.x, q.end.y, q.size.x, 4))
		if g.genre == G.CHAMBRE:
			r.chambres.append(q)
		r.genres.get_or_add(g.genre, []).append(q)
		r.miroirs.get_or_add(str(m.id).get_slice("@", 0), {})[Vector2i(w - q.end.x, q.position.y)] = true
	r["plein"] = _somme(solide, w, plan.long)
	r["occupe"] = _somme(prises, w, plan.long)
	return r

static func _du_plan(plan: Plan) -> Dictionary:
	_oublier_si_change(plan)
	if _releve.is_empty():
		_releve = _relever(plan)
	return _releve

## Vrai si le vaisseau est trop petit pour cette pièce.
static func trop_grosse(plan: Plan, id: String) -> bool:
	var f := Plan.module(id)
	var t := f.taille()
	if f.porteuse or t.x * t.y <= TOUJOURS or f.genre in [G.TUYERE, G.POMPE, G.CHAMBRE]:
		return false
	return t.x * t.y > _du_plan(plan).surface * (PART_ARME if f.genre == G.CANON else PART_PIECE)

static func _essayer(plan: Plan, id: String) -> Dictionary:
	var f := Plan.module(id)
	if trop_grosse(plan, id):
		return {"pose": {}, "retire": -1, "refus": "trop grosse"}
	if f.masse_min > 0.0 and plan.bilan().masse < f.masse_min:
		return {"pose": {}, "retire": -1, "refus": "réservé aux gros vaisseaux"}
	if f.genre == G.FREIN and not Vaisseau.frein_utile(35.7 * f.valeur / plan.bilan().masse, plan.bilan().vitesse * 0.85):
		return {"pose": {}, "retire": -1, "refus": "trop faible pour lui"}
	var p := _place(plan, id, Rect2i(), _du_plan(plan))
	if not p.is_empty():
		return {"pose": p, "retire": -1, "refus": ""}
	# plus de place libre : à la place d'une pièce du même genre, la moins chère d'abord
	var l := range(plan.modules.size()).filter(func(i: int) -> bool: return Plan.module(plan.modules[i].id).genre == f.genre and str(plan.modules[i].id).get_slice("@", 0) != id)
	l.sort_custom(func(a: int, b: int) -> bool: return Plan.module(plan.modules[a].id).prix < Plan.module(plan.modules[b].id).prix)
	var deja := {}
	for i: int in l:
		var sorte := str(plan.modules[i].id).get_slice("@", 0)
		if deja.get(sorte, 0) >= 2 or Plan.rect(plan.modules[i]).get_area() * 3 < f.taille().x * f.taille().y: # la même ailleurs donnera le même résultat ; une bien plus petite ne libère pas assez
			continue
		deja[sorte] = deja.get(sorte, 0) + 1
		var essai := _sans(plan, i)
		p = _place(essai, id, Plan.rect(plan.modules[i]), _relever(essai))
		if not p.is_empty():
			return {"pose": p, "retire": i, "refus": ""}
	var pourquoi := "plus de place"
	if f.genre in [G.TUYERE, G.POMPE]:
		pourquoi = "aucune chambre de moteur libre"
	return {"pose": {}, "retire": -1, "refus": pourquoi}

static func _sans(plan: Plan, i: int) -> Plan:
	var p := Plan.new(plan.gabarit)
	p.large = plan.large
	p.long = plan.long
	p.couleur = plan.couleur
	p.relief = plan.relief
	p.modules = plan.modules.duplicate()
	if i >= 0:
		p.modules.remove_at(i)
	return p

## Meilleur emplacement libre. « pres » : seulement là où était la pièce que l'on remplace. « r » : le relevé du plan.
static func _place(plan: Plan, id: String, pres: Rect2i, r: Dictionary, fin := false) -> Dictionary:
	var f := Plan.module(id)
	var t := f.taille()
	var w := plan.large
	if t.x > w or t.y > plan.long:
		return {}
	var solide: PackedByteArray = r.solide
	var plein: PackedInt32Array = r.plein
	var occupe: PackedInt32Array = r.occupe
	var pareilles: Array = r.genres.get(f.genre, [])
	var miroirs: Dictionary = r.miroirs.get(id, {})
	var milieu := (w - t.x) * 0.5
	var genre := f.genre
	var chaude := genre in [G.MOTEUR, G.CHAMBRE]
	var suite := genre in [G.TUYERE, G.POMPE]
	var porteur := genre in [G.AILE, G.COQUE, G.POSTE]
	var aire := float(t.x * t.y)
	var pas := 1
	if not fin and w * plan.long > 6000 and not suite and pres.size == Vector2i.ZERO: # une grande grille se parcourt une case sur deux, ou sur quatre
		pas = 4 if pareilles.size() > 8 else 2
	var x0 := 0
	var x1 := w - t.x
	var y0 := 0
	var y1 := plan.long - t.y
	if pres.size != Vector2i.ZERO:
		x0 = maxi(pres.position.x - t.x + 1, 0)
		x1 = mini(pres.end.x - 1, x1)
		y0 = maxi(pres.position.y - t.y + 1, 0)
		y1 = mini(pres.end.y - 1, y1)
	var k := w + 1
	var centre := floori(milieu)
	var notes := PackedInt64Array() # note et place dans un seul nombre : le tri est alors immédiat
	for y in range(y0, y1 + 1, pas):
		var haut := y * k
		var bas := (y + t.y) * k
		var x := x0
		while x <= x1:
			var ici := x
			x += pas
			if ici < centre and x > centre: # sans jamais sauter l'axe du vaisseau
				x = centre
			if not f.porteuse and occupe[bas + ici + t.x] - occupe[haut + ici + t.x] - occupe[bas + ici] + occupe[haut + ici] > 0:
				continue
			var part := (plein[bas + ici + t.x] - plein[haut + ici + t.x] - plein[bas + ici] + plein[haut + ici]) / aire
			var note := 0.0
			var ecart := absf(ici - milieu)
			if suite:
				var q := Rect2i(ici, y, t.x, t.y)
				if not r.chambres.any(func(c: Rect2i) -> bool: return Plan._sous(c, q) if genre == G.TUYERE else Plan._colles(c, q)):
					continue
			elif chaude:
				if part < 0.15 or not plan._tuyere_libre(Rect2i(ici, y, t.x, t.y), solide):
					continue
				note = y * 4.0 + part * 8.0 - ecart * 0.5
			elif porteur:
				if part <= 0.0 or part > 0.6:
					continue
				note = ecart if genre == G.AILE else -ecart * 3.0
			else:
				if part < APPUI:
					continue
				var loin := 14.0
				var cx := ici + t.x * 0.5
				var cy := y + t.y * 0.5
				for q: Rect2i in pareilles:
					loin = minf(loin, maxf(absf(q.position.x + q.size.x * 0.5 - cx), absf(q.position.y + q.size.y * 0.5 - cy)))
				note = part * 40.0 + loin - y * 0.12
			if ecart < 0.6:
				note += 5.0
			if not miroirs.is_empty() and miroirs.has(Vector2i(ici, y)): # en face de sa jumelle
				note += 60.0
			notes.append((int((note + 4000.0) * 64.0) << 24) | (y << 12) | ici)
	for m: Vector2i in miroirs: # la place d'en face, même si le parcours l'a sautée
		if pas > 1 and m.x >= x0 and m.x <= x1 and m.y >= y0 and m.y <= y1:
			notes.append((int(4100.0 * 64.0) << 24) | (m.y << 12) | m.x)
	notes.sort()
	var avant := -1
	var essais := 0
	for n in range(notes.size() - 1, maxi(notes.size() - 81, -1), -1):
		var x := notes[n] & 4095
		var y := (notes[n] >> 12) & 4095
		var q := Rect2i(x, y, t.x, t.y)
		var retourne := x + t.x * 0.5 > w * 0.5 and not _symetrique(f)
		if not suite and r.bouches.any(func(b: Rect2i) -> bool: return b.intersects(q)):
			continue
		if plan.refus_module(id, x, y, -1, solide, retourne) != "":
			continue
		var m := {"id": id, "x": x, "y": y}
		if retourne:
			m["m"] = true
		if pres.size == Vector2i.ZERO: # posée sur une place libre, elle ne peut rien gêner
			return m
		if avant < 0:
			avant = plan.problemes(99999).size()
		var essai := _sans(plan, -1)
		essai.modules.append(m)
		if essai.problemes(99999).size() <= avant or genre == G.CHAMBRE: # une chambre attend sa tuyère
			return m
		essais += 1
		if essais > 2:
			break
	return _place(plan, id, pres, r, true) if pas > 1 else {} # rien en parcourant large : on regarde partout

static func _symetrique(f: DonneesModule) -> bool:
	return f.dessin.all(func(l: String) -> bool: return l == l.reverse())

## Tableau des sommes : la quantité dans n'importe quel rectangle se lit en quatre cases.
static func _somme(t: PackedByteArray, w: int, h: int) -> PackedInt32Array:
	var s := PackedInt32Array()
	s.resize((w + 1) * (h + 1))
	for y in h:
		var n := 0
		for x in w:
			n += int(t[x + y * w] != 0)
			s[(y + 1) * (w + 1) + x + 1] = s[y * (w + 1) + x + 1] + n
	return s

static func _dans(s: PackedInt32Array, w: int, r: Rect2i) -> int:
	var k := w + 1
	return s[r.end.y * k + r.end.x] - s[r.position.y * k + r.end.x] - s[r.end.y * k + r.position.x] + s[r.position.y * k + r.position.x]

# ------------------------------------------------------------------ monter et démonter
## Exemplaires rangés en stockage : ceux qu'aucun vaisseau ne porte.
static func en_stock(id: String) -> int:
	var n := int(Profil.stock.get(id, 0))
	for v in Profil.flotte:
		n -= v.plan.nombre(id)
	return n

static func monter(plan: Plan, id: String) -> bool:
	var e := essayer(plan, id)
	if e.refus != "" or en_stock(id) <= 0:
		return false
	if e.retire >= 0:
		plan.modules.remove_at(e.retire)
	plan.modules.append(e.pose.duplicate())
	return true

## Retire une pièce et la range. Renvoie pourquoi c'est impossible, ou une chaîne vide.
static func demonter(plan: Plan, id: String) -> String:
	var avant := plan.problemes(99999)
	for i in range(plan.modules.size() - 1, -1, -1):
		if plan.modules[i].id == id:
			var nouveaux := _sans(plan, i).problemes(99999).filter(func(p: String) -> bool: return not p in avant)
			if not nouveaux.is_empty():
				return nouveaux[0]
			plan.modules.remove_at(i)
			return ""
	return "Pièce introuvable"
