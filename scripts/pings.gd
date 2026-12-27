## Repères envoyés aux alliés pendant une partie à plusieurs. Accès : Reseau.pings.
## Appui court : « Attaquez ça » sur un ennemi visé, sinon « Par ici ». Appui long : la roue (roue_ordres.gd) propose les autres.
class_name Pings
extends Node

## Pour ajouter un message : une ligne ici et, si besoin, un dessin dans RoueOrdres.ICONES. [nom, message, couleur, où]
## Où : « vise » = là où l'on regarde, « moi » = sur notre vaisseau.
const MESSAGES := {
	"attaquer": ["Attaquez", "Attaquez %s", Color("f2564b"), "vise"],
	"danger": ["Danger", "Danger ici", Color("f5ad38"), "vise"],
	"ici": ["Par ici", "Par ici", Color("46c8ee"), "vise"],
	"arrive": ["J'arrive", "J'arrive", Color("68c258"), "moi"],
	"aide": ["À l'aide", "À l'aide", Color("ffe795"), "moi"],
	"rentrer": ["Repli", "Repli sur moi", Color("9d78f2"), "moi"],
}
const DUREE := 9.0
const PORTEE := 1100.0
## On peut en envoyer trois de suite, puis un toutes les deux secondes.
const RESERVE := 3.0
const RYTHME := 0.5
## Au-delà de ce temps, un appui ouvre la roue.
const APPUI_LONG := 0.22

class Repere:
	var peer := 0
	var nom := ""
	var id := ""
	var pos := Vector3.ZERO
	var navire := [0, 0]   ## [joueur, numéro] du vaisseau montré, ou [0, 0]
	var reste := DUREE

var actifs: Array[Repere] = []
var _jetons := RESERVE
var _depuis := {}          ## anti-abus : joueur -> jetons

func vider() -> void:
	actifs.clear()

func _process(delta: float) -> void:
	_jetons = minf(_jetons + delta * RYTHME, RESERVE)
	for p: int in _depuis:
		_depuis[p] = minf(_depuis[p] + delta * RYTHME, RESERVE + 1.0)
	for r in actifs:
		r.reste -= delta
		var v := vaisseau_de(r)
		if v and _visible(v):
			r.pos = v.position
		elif r.navire != [0, 0] and v == null and Reseau.monde:
			r.reste = minf(r.reste, 0.4) # le vaisseau montré n'est plus là
	actifs = actifs.filter(func(r: Repere) -> bool: return r.reste > 0.0)

## On peut montrer tout ce qui se voit à l'écran : un joueur dont le nom s'affiche, ou un ennemi repéré. Jamais un vaisseau camouflé.
func _visible(v: Vaisseau) -> bool:
	return not v.furtif and v.visible and (v.repere or v.jumeau != null and not v.jumeau.pnj)

func vaisseau_de(r: Repere) -> Vaisseau:
	if r.navire == [0, 0] or Reseau.monde == null:
		return null
	if r.navire[0] == multiplayer.get_unique_id():
		var a: Variant = Reseau._a_nous.get(r.navire[1])
		return a.v if a and is_instance_valid(a.v) else null
	var t := Reseau.double_de(r.navire[0], r.navire[1])
	return t.noeud if t and is_instance_valid(t.noeud) else null

func allies() -> Array:
	return Reseau.joueurs.keys().filter(func(p: int) -> bool: return Reseau.allie(p))

# ------------------------------------------------------------------ viser et envoyer
## Ce que montre le viseur : {pos, navire, nom, ennemi}.
func vise() -> Dictionary:
	var a := Reseau.monde
	if a == null or not is_instance_valid(a.vaisseau):
		return {}
	var oeil := a.camera.oeil_visee()
	var dir := a.camera.direction_visee()
	if a.commandes.conduite == null: # vue d'ensemble : sous la souris
		oeil = a.camera.global_position
		dir = a.camera.project_ray_normal(a.commandes.souris())
	var mieux := 0.075
	var pris: Vaisseau = null
	for l in [a.flottes[1], a.amis]:
		for v: Vaisseau in l:
			if is_instance_valid(v) and v.vivant and _visible(v):
				var d := v.position - oeil
				var ecart := dir.angle_to(d) - atan2(v.demi_long * 0.7, d.length())
				if ecart < mieux:
					mieux = ecart
					pris = v
	if pris:
		var qui := [pris.jumeau.peer, pris.jumeau.n] if pris.jumeau else [multiplayer.get_unique_id(), Reseau.numero_de(pris)]
		var nom := Reseau.pseudo_de(pris.jumeau.peer) if pris.jumeau and not pris.jumeau.pnj else pris.fiche.nom
		return {"pos": pris.position, "navire": qui if qui[1] > 0 else [0, 0], "nom": nom, "ennemi": pris.camp == Vaisseau.ENNEMI}
	if a.commandes.conduite == null:
		return {"pos": a.commandes.sol_souris(), "navire": [0, 0], "nom": "", "ennemi": false}
	var loin := PORTEE + a.vaisseau.demi_long
	var r := a.terrain.viser_rocher(a.vaisseau.position, dir, loin)
	return {"pos": r.point if not r.is_empty() and r.has("point") else a.vaisseau.position + dir * loin, "navire": [0, 0], "nom": "", "ennemi": false}

## Appui court.
func envoyer_vise() -> void:
	var v := vise()
	if not v.is_empty():
		envoyer("attaquer" if v.ennemi else "ici", v)

func envoyer(id: String, v := {}) -> void:
	var a := Reseau.monde
	if a == null or not is_instance_valid(a.vaisseau):
		return
	if allies().is_empty():
		a.message.emit("Aucun allié : choisis la même équipe qu'un autre joueur", Jeu.TEXTE_DOUX)
		Sons.jouer("refus", 0.5)
		return
	if _jetons < 1.0:
		Sons.jouer("refus", 0.4)
		return
	_jetons -= 1.0
	if v.is_empty():
		v = vise()
	if MESSAGES[id][3] == "moi":
		v = {"pos": a.vaisseau.position, "navire": [multiplayer.get_unique_id(), Reseau.numero_de(a.vaisseau)], "nom": "", "ennemi": false}
		if v.navire[1] == 0:
			v.navire = [0, 0]
	for p: int in allies():
		_repere.rpc_id(p, id, v.pos, v.navire, str(v.nom))
	_montrer(multiplayer.get_unique_id(), id, v.pos, v.navire, str(v.nom))

@rpc("any_peer", "reliable")
func _repere(id: String, pos: Vector3, navire: Array, quoi: String) -> void:
	var p := multiplayer.get_remote_sender_id()
	if not Reseau.allie(p) or not MESSAGES.has(id) or not pos.is_finite() or navire.size() != 2 or not (navire[0] is int and navire[1] is int):
		return
	_depuis[p] = _depuis.get(p, RESERVE + 1.0)
	if _depuis[p] < 1.0:
		return
	_depuis[p] -= 1.0
	_montrer(p, id, pos, navire, quoi.left(24))

func _montrer(p: int, id: String, pos: Vector3, navire: Array, quoi: String) -> void:
	actifs = actifs.filter(func(r: Repere) -> bool: return r.peer != p) # un seul par joueur : le dernier compte
	var r := Repere.new()
	r.peer = p
	r.nom = Reseau.pseudo if p == multiplayer.get_unique_id() else Reseau.pseudo_de(p)
	r.id = id
	r.pos = pos
	r.navire = navire
	actifs.append(r)
	if Reseau.monde == null:
		return
	Sons.jouer("sonar" if p != multiplayer.get_unique_id() else "clic", 0.7)
	if p != multiplayer.get_unique_id():
		var t: String = MESSAGES[id][1]
		Reseau.nouvelle.emit("%s : %s" % [r.nom, t % (quoi if quoi != "" else "ici") if t.contains("%s") else t], MESSAGES[id][2])

# ------------------------------------------------------------------ la roue
func groupes() -> Array:
	return [{"nom": "Aux alliés", "qui": []}] if not allies().is_empty() else []

func ordres(_qui: Array) -> Array:
	var v := vise()
	var l := []
	for id: String in MESSAGES:
		var o := {"id": id, "nom": MESSAGES[id][0], "detail": "", "non": ""}
		if id == "attaquer":
			o.detail = str(v.get("nom", ""))
			if not v.get("ennemi", false):
				o.non = "Aucun ennemi sous le viseur"
		l.append(o)
	return l

func donner(id: String, _qui: Array) -> void:
	envoyer(id)

# ------------------------------------------------------------------ dessin
## Sur l'écran : l'icône, le nom de l'allié et la distance. Hors de l'image, une flèche au bord (« indicateur »).
func dessiner(d: Control, a: Aventure, indicateur: Callable) -> void:
	var cam := a.camera
	for r in actifs:
		if r.peer == multiplayer.get_unique_id() and MESSAGES[r.id][3] == "moi": # notre propre vaisseau : inutile de nous le montrer
			continue
		var c: Color = MESSAGES[r.id][2]
		c.a = clampf(r.reste, 0.0, 1.0)
		var e := cam.unproject_position(r.pos).round()
		if cam.is_position_behind(r.pos) or not Rect2(Vector2(12, 24), d.size - Vector2(24, 60)).has_point(e):
			indicateur.call(r.pos, c, "%s : %s" % [r.nom, MESSAGES[r.id][0]])
			continue
		var t := DUREE - r.reste
		if t < 0.6: # il apparaît dans un anneau
			d.draw_arc(e, lerpf(46.0, 10.0, t / 0.6), 0, TAU, 32, c, 1.0)
		var haut := e - Vector2(0, 16)
		d.draw_colored_polygon(PackedVector2Array([e, haut + Vector2(-6, 0), haut + Vector2(6, 0)]), Color(Jeu.FOND, 0.85 * c.a))
		d.draw_polyline(PackedVector2Array([haut + Vector2(-6, 0), e, haut + Vector2(6, 0)]), c, 1.0)
		d.draw_rect(Rect2(haut + Vector2(-8, -13), Vector2(17, 14)), Color(Jeu.FOND, 0.85 * c.a))
		d.draw_rect(Rect2(haut + Vector2(-7.5, -12.5), Vector2(16, 13)), c, false, 1.0)
		RoueOrdres.icone(d, r.id, haut + Vector2(-3, -9), c)
		var s := "%s  %d" % [r.nom, int(r.pos.distance_to(a.vaisseau.position if is_instance_valid(a.vaisseau) else cam.global_position) / 10.0)]
		var w := Jeu.police_texte.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		d.draw_string(Jeu.police_texte, haut + Vector2(-roundf(w * 0.5) + 1, -15), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(Jeu.FOND, c.a))
		d.draw_string(Jeu.police_texte, haut + Vector2(-roundf(w * 0.5), -16), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, c)
