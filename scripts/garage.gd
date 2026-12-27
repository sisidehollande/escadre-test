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

## {"poses": [pièce à monter], "retire": n° de la pièce remplacée ou -1, "refus": ""}
static func essayer(plan: Plan, id: String) -> Dictionary:
	var cle := "%s %d %d" % [plan.nom, plan.get_instance_id(), hash([plan.modules, plan.couleur])]
	if cle != _plan_vu:
		_vus.clear()
		_plan_vu = cle
	if not _vus.has(id):
		_vus[id] = _essayer(plan, id)
	return _vus[id]

## Vrai si le vaisseau est trop petit pour cette pièce.
static func trop_grosse(plan: Plan, id: String) -> bool:
	var f := Plan.module(id)
	var t := f.taille()
	if f.porteuse or t.x * t.y <= TOUJOURS or f.genre in [G.TUYERE, G.POMPE, G.CHAMBRE]:
		return false
	var m := plan.matiere()
	return t.x * t.y > (m.size() - m.count(0)) * (PART_ARME if f.genre == G.CANON else PART_PIECE)

static func _essayer(plan: Plan, id: String) -> Dictionary:
	var f := Plan.module(id)
	if trop_grosse(plan, id):
		return {"pose": {}, "retire": -1, "refus": "trop grosse"}
	var p := _place(plan, id, Rect2i())
	if not p.is_empty():
		return {"pose": p, "retire": -1, "refus": ""}
	# plus de place libre : à la place d'une pièce du même genre, la moins chère d'abord
	var l := range(plan.modules.size()).filter(func(i: int) -> bool: return Plan.module(plan.modules[i].id).genre == f.genre and plan.modules[i].id != id)
	l.sort_custom(func(a: int, b: int) -> bool: return Plan.module(plan.modules[a].id).prix < Plan.module(plan.modules[b].id).prix)
	var deja := {}
	for i: int in l:
		if deja.get(plan.modules[i].id, 0) >= 2: # la même pièce ailleurs donnera le même résultat
			continue
		deja[plan.modules[i].id] = deja.get(plan.modules[i].id, 0) + 1
		var essai := _sans(plan, i)
		p = _place(essai, id, Plan.rect(plan.modules[i]))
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

## Meilleur emplacement libre. « pres » : seulement là où était la pièce que l'on remplace.
static func _place(plan: Plan, id: String, pres: Rect2i) -> Dictionary:
	var f := Plan.module(id)
	var t := f.taille()
	var w := plan.large
	if t.x > w or t.y > plan.long:
		return {}
	var solide := plan.matiere()
	var plein := _somme(solide, w, plan.long)
	var prises := PackedByteArray()
	prises.resize(w * plan.long)
	var bouches: Array[Rect2i] = []
	var chambres := []
	var pareilles: Array[Rect2i] = []
	var miroirs := {}
	for m in plan.modules:
		var g := Plan.module(m.id)
		var r := Plan.rect(m)
		if not g.porteuse:
			for y in range(maxi(r.position.y, 0), mini(r.end.y, plan.long)):
				for x in range(maxi(r.position.x, 0), mini(r.end.x, w)):
					prises[x + y * w] = 1
		if g.genre in [G.MOTEUR, G.TUYERE]:
			bouches.append(Rect2i(r.position.x, r.end.y, r.size.x, 4))
		if g.genre == G.CHAMBRE:
			chambres.append(r)
		if g.genre == f.genre:
			pareilles.append(r)
			if m.id == id:
				miroirs[Vector2i(w - r.end.x, r.position.y)] = true
	var occupe := _somme(prises, w, plan.long)
	var milieu := (w - t.x) * 0.5
	var l := []
	for y in range(0, plan.long - t.y + 1):
		for x in range(0, w - t.x + 1):
			var r := Rect2i(x, y, t.x, t.y)
			if pres.size != Vector2i.ZERO and not r.intersects(pres):
				continue
			if not f.porteuse and _dans(occupe, w, r) > 0:
				continue
			var part := _dans(plein, w, r) / float(t.x * t.y)
			var au_milieu := absf(x - milieu) < 0.6
			var note := 0.0
			match f.genre:
				G.TUYERE, G.POMPE:
					if not chambres.any(func(c: Rect2i) -> bool: return Plan._sous(c, r) if f.genre == G.TUYERE else Plan._colles(c, r)):
						continue
				G.MOTEUR, G.CHAMBRE:
					if part < 0.15 or not plan._tuyere_libre(r, solide):
						continue
					note = y * 4.0 + part * 8.0 - absf(x - milieu) * 0.5
				G.AILE, G.COQUE, G.POSTE:
					if part <= 0.0 or part > 0.6:
						continue
					note = absf(x - milieu) if f.genre == G.AILE else -absf(x - milieu) * 3.0
				_:
					if part < APPUI:
						continue
					var loin := 14.0
					for q in pareilles:
						loin = minf(loin, Vector2(q.get_center() - r.get_center()).length())
					note = part * 40.0 + loin - y * 0.12
			if au_milieu:
				note += 5.0
			if miroirs.has(Vector2i(x, y)): # en face de sa jumelle
				note += 60.0
			l.append([note, x, y])
	l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var avant := -1
	var essais := 0
	for c in l.slice(0, 60):
		var r := Rect2i(c[1], c[2], t.x, t.y)
		var retourne := r.position.x + t.x * 0.5 > w * 0.5 and not _symetrique(f)
		if bouches.any(func(b: Rect2i) -> bool: return b.intersects(r)) and not f.genre in [G.TUYERE, G.POMPE]:
			continue
		if plan.refus_module(id, c[1], c[2], -1, solide, retourne) != "":
			continue
		var m := {"id": id, "x": c[1], "y": c[2]}
		if retourne:
			m["m"] = true
		if avant < 0:
			avant = plan.problemes(99999).size()
		var essai := _sans(plan, -1)
		essai.modules.append(m)
		if essai.problemes(99999).size() <= avant or f.genre == G.CHAMBRE: # une chambre attend sa tuyère
			return m
		essais += 1
		if essais > 4:
			break
	return {}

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
