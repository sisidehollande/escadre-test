## Échanges entre joueurs (accès : Reseau.echanges) : matières, pièces, machines et crédits. La fenêtre est dans panneau_echange.gd.
##
## Chacun remplit son offre et la voit chez l'autre. Quand les deux acceptent exactement les mêmes offres, l'échange se fait.
## Pour que rien ne se perde ni ne se copie, un seul des deux ordinateurs décide (celui au plus petit numéro) : l'autre met son offre
## de côté dès qu'il accepte, et ne la reprend que si le premier confirme que l'échange n'a pas eu lieu.
class_name Echanges
extends Node

signal change

## Distance maximale entre les deux vaisseaux, dans l'espace.
const PORTEE := 1500.0
const LIGNES_MAX := 60

var invites := {}         ## joueurs qui nous proposent un échange -> heure
var demande := 0          ## joueur à qui on l'a proposé
var avec := 0             ## joueur avec qui on échange, 0 = personne
var a_moi := {}           ## notre offre : « m:1_fer » -> quantité
var a_lui := {}
var rev_moi := 0          ## numéro de version de chaque offre
var rev_lui := 0
var ok_moi := false
var ok_lui := false
var de_cote := {}         ## retiré de nos réserves en attendant la décision
var _essai := 0           ## numéro de notre accord : une réponse ne vaut que pour celui-là
var _essai_lui := 0
var _annule_demande := false
var _ferme_apres := false

func ouvert() -> bool:
	return avec != 0

func decide() -> bool:
	return multiplayer.get_unique_id() < avec

func _dire(t: String, c: Color) -> void:
	Reseau.causerie.noter(t, c)

func _est(p: int) -> bool:
	return Reseau.joueurs.has(p)

# ------------------------------------------------------------------ qui, et où
## Pourquoi on ne peut pas échanger avec ce joueur. Chaîne vide = c'est bon.
func refus(p: int) -> String:
	if not Reseau.actif() or not _est(p):
		return "Il n'est plus là"
	if Reseau.rencontre.active():
		return "Pas pendant une rencontre"
	var ici: String = Reseau._lieu
	var la: String = Reseau.joueurs[p].lieu
	if ici != la:
		return "%s est %s, toi %s" % [Reseau.pseudo_de(p), la, ici]
	if ici == "dans l'espace":
		var d := distance(p)
		if d > PORTEE:
			return "Trop loin : %s" % (int(d) if d < INF else "?") if d < INF else "Trop loin"
	return ""

func distance(p: int) -> float:
	var mieux := INF
	if Reseau.monde and is_instance_valid(Reseau.monde.vaisseau):
		for t: Jumeau in Reseau.joueurs[p].navires.values():
			if not t.pnj and t.dernier():
				mieux = minf(mieux, t.dernier().pos.distance_to(Reseau.monde.vaisseau.position))
	return mieux

# ------------------------------------------------------------------ ce qu'on possède
## Toutes les lignes qu'on peut mettre dans une offre, par genre : « m » matières, « p » pièces, « v » machines.
func lignes(genre: String) -> Array[String]:
	var l: Array[String] = []
	var source: Dictionary = {"m": Profil.cale, "p": Profil.stock, "v": Profil.mechas}[genre]
	for id: String in source:
		if possede(genre + ":" + id) > 0:
			l.append(genre + ":" + id)
	l.sort_custom(func(a: String, b: String) -> bool: return nom(a).naturalnocasecmp_to(nom(b)) < 0)
	return l

func possede(cle: String) -> int:
	if cle == "c":
		return Profil.credits
	var id := cle.substr(2)
	match cle.left(2):
		"m:":
			return int(Profil.cale.get(id, 0))
		"p:": # ce qui est monté sur un vaisseau n'est pas libre
			return maxi(int(Profil.stock.get(id, 0)) - int(_montees().get(id, 0)), 0)
		"v:": # une machine posée au sol non plus
			var n := int(Profil.mechas.get(id, 0))
			var s := Reseau.sol.surface
			if s:
				n -= s.machines.filter(func(m: Machine) -> bool: return m.has_meta("fiche") and Profil.id_mecha(m.get_meta("fiche")) == id).size()
			return maxi(n, 0)
	return 0

## Pièces montées sur nos vaisseaux, comptées une fois par image.
var _compte := {}
var _compte_image := -1

func _montees() -> Dictionary:
	if _compte_image != Engine.get_process_frames():
		_compte_image = Engine.get_process_frames()
		_compte = {}
		for v in Profil.flotte:
			for m in v.plan.modules:
				_compte[m.id] = int(_compte.get(m.id, 0)) + 1
	return _compte

func nom(cle: String) -> String:
	if cle == "c":
		return "Crédits"
	var id := cle.substr(2)
	match cle.left(2):
		"m:": return Profil.ressource(id).nom
		"p:": return Plan.module(id).nom
		"v:": return Profil.fiche_mecha(id).nom
	return "?"

## Prix habituel d'une unité, pour comparer les deux offres.
func prix(cle: String) -> int:
	if cle == "c":
		return 1
	var id := cle.substr(2)
	match cle.left(2):
		"m:": return Profil.ressource(id).prix
		"p:": return Plan.module(id).prix
		"v:": return Profil.fiche_mecha(id).cout * Profil.PRIX_MECHA
	return 0

func valeur(offre: Dictionary) -> int:
	var t := 0
	for k: String in offre:
		t += prix(k) * int(offre[k])
	return t

static func _valide(cle: String) -> bool:
	if cle == "c":
		return true
	var id := cle.substr(2)
	if id != id.get_file() or id == "":
		return false
	match cle.left(2):
		"m:": return Profil.ressources().has(id)
		"p:": return Plan.existe(id)
		"v:": return ResourceLoader.exists(Jeu.DOSSIER_MACHINES + id + ".tres")
	return false

static func _lire(d: Dictionary) -> Dictionary:
	var r := {}
	for k in d:
		if r.size() < LIGNES_MAX and k is String and d[k] is int and d[k] > 0 and d[k] < 1000000000 and _valide(k):
			r[k] = d[k]
	return r

static func _matieres(offre: Dictionary) -> int:
	var n := 0
	for k: String in offre:
		if k.begins_with("m:"):
			n += int(offre[k])
	return n

## Unités de trop pour notre soute si l'échange se faisait.
func trop_plein() -> int:
	return maxi(Profil.charge() - _matieres(a_moi) * int(de_cote.is_empty()) + _matieres(a_lui) - Profil.places(), 0) if _matieres(a_lui) > 0 else 0

func _retirer(offre: Dictionary) -> bool:
	for k: String in offre:
		if possede(k) < int(offre[k]):
			return false
	for k: String in offre:
		_ajouter(k, -int(offre[k]))
	return true

func _donner(offre: Dictionary) -> void:
	for k: String in offre:
		_ajouter(k, int(offre[k]))

func _ajouter(cle: String, n: int) -> void:
	if cle == "c":
		if not Profil.illimites: # en mode essai, la vraie caisse ne bouge pas
			Profil.credits += n
	else:
		var d: Dictionary = {"m": Profil.cale, "p": Profil.stock, "v": Profil.mechas}[cle.left(1)]
		var id := cle.substr(2)
		d[id] = int(d.get(id, 0)) + n
		if d[id] <= 0:
			d.erase(id)
	Profil.change.emit()

# ------------------------------------------------------------------ inviter
func proposer(p: int) -> void:
	if invites.has(p):
		accepter_invitation(p)
		return
	var r := refus(p)
	if r != "" or ouvert():
		_dire(r if r != "" else "Finis d'abord ton échange", Jeu.ENNEMI)
		Sons.jouer("refus", 0.5)
		return
	demande = p
	_inviter.rpc_id(p)
	_dire("Tu proposes un échange à %s" % Reseau.pseudo_de(p), Jeu.ACCENT)
	change.emit()

@rpc("any_peer", "reliable")
func _inviter() -> void:
	var p := multiplayer.get_remote_sender_id()
	if not _est(p):
		return
	if demande == p: # on s'est invités en même temps
		_ouvrir(p)
		return
	invites[p] = Reseau.horloge()
	_dire(Touches.texte("%s te propose un échange   [{echanger}]") % Reseau.pseudo_de(p), Jeu.ACCENT)
	Sons.jouer("sonar", 0.6)
	change.emit()

func accepter_invitation(p: int) -> void:
	var r := refus(p)
	if r != "" or ouvert():
		_dire(r if r != "" else "Finis d'abord ton échange", Jeu.ENNEMI)
		Sons.jouer("refus", 0.5)
		return
	invites.erase(p)
	_reponse.rpc_id(p, true)
	_ouvrir(p)

func refuser_invitation(p: int) -> void:
	invites.erase(p)
	_reponse.rpc_id(p, false)
	change.emit()

@rpc("any_peer", "reliable")
func _reponse(oui: bool) -> void:
	var p := multiplayer.get_remote_sender_id()
	if demande != p: # on n'attend plus rien de lui
		if oui and avec != p:
			_fermer.rpc_id(p, "")
		return
	demande = 0
	if not oui:
		_dire("%s ne veut pas échanger maintenant" % Reseau.pseudo_de(p), Jeu.TEXTE_DOUX)
		change.emit()
	elif ouvert():
		_fermer.rpc_id(p, "occupé")
	else:
		_ouvrir(p)

func _ouvrir(p: int) -> void:
	demande = 0
	invites.erase(p)
	if avec == p: # déjà ouvert, on s'est croisés
		return
	avec = p
	_vider()
	rev_moi += 1 # jamais remis à zéro : un vieux message ne peut pas passer pour un neuf
	rev_lui = -1
	_offre.rpc_id(p, rev_moi, {})
	Sons.jouer("achat", 0.6)
	Reseau.causerie.ouvrir_panneau()
	change.emit()

func _vider() -> void:
	a_moi = {}
	a_lui = {}
	ok_moi = false
	ok_lui = false
	de_cote = {}
	_annule_demande = false
	_ferme_apres = false

# ------------------------------------------------------------------ les offres
## Ajoute ou retire « n » unités de notre offre.
func offrir(cle: String, n: int) -> void:
	if not ouvert() or ok_moi or not _valide(cle):
		return
	var q := clampi(int(a_moi.get(cle, 0)) + n, 0, possede(cle))
	if q == int(a_moi.get(cle, 0)) or q > 0 and not a_moi.has(cle) and a_moi.size() >= LIGNES_MAX:
		return
	if q > 0:
		a_moi[cle] = q
	else:
		a_moi.erase(cle)
	rev_moi += 1
	ok_lui = false
	_offre.rpc_id(avec, rev_moi, a_moi)
	change.emit()

@rpc("any_peer", "reliable")
func _offre(rev: int, d: Dictionary) -> void:
	if multiplayer.get_remote_sender_id() != avec or avec == 0:
		return
	rev_lui = rev
	a_lui = _lire(d)
	ok_lui = false
	if ok_moi: # notre accord portait sur l'ancienne offre
		if decide():
			ok_moi = false
			_accord.rpc_id(avec, rev_moi, rev_lui, false, 0)
		else:
			_reprendre()
		_dire("%s a changé son offre" % Reseau.pseudo_de(avec), Jeu.ACCENT)
		Sons.jouer("alerte", 0.3)
	change.emit()

## Pourquoi on ne peut pas accepter. Chaîne vide = c'est bon.
func refus_accord() -> String:
	if a_moi.is_empty() and a_lui.is_empty():
		return "Rien à échanger"
	var r := refus(avec)
	if r != "":
		return r
	for k: String in a_moi:
		if possede(k) < int(a_moi[k]):
			return "Tu n'as plus assez : %s" % nom(k)
	if trop_plein() > 0:
		return "Ta soute est trop petite : %d de trop" % trop_plein()
	return ""

func accepter() -> void:
	if not ouvert() or ok_moi:
		return
	var r := refus_accord()
	if r != "":
		_dire(r, Jeu.ENNEMI)
		Sons.jouer("refus", 0.5)
		return
	if decide():
		ok_moi = true
		_accord.rpc_id(avec, rev_moi, rev_lui, true, 0)
		if ok_lui:
			_faire()
	else:
		if not _retirer(a_moi):
			return
		de_cote = a_moi.duplicate()
		ok_moi = true
		_essai += 1
		_accord.rpc_id(avec, rev_moi, rev_lui, true, _essai)
	Sons.jouer("ordre", 0.6)
	change.emit()

## Revenir sur son accord. Celui qui ne décide pas doit attendre la réponse : l'échange est peut-être déjà fait.
func se_raviser() -> void:
	if not ok_moi or _annule_demande:
		return
	_accord.rpc_id(avec, rev_moi, rev_lui, false, _essai)
	if decide():
		ok_moi = false
	else:
		_annule_demande = true
	change.emit()

@rpc("any_peer", "reliable")
func _accord(rev_a_lui: int, rev_a_moi: int, oui: bool, essai: int) -> void:
	var p := multiplayer.get_remote_sender_id()
	if p != avec or avec == 0:
		_fermer.rpc_id(p, "") # il croit encore échanger avec nous : qu'il reprenne ses affaires
		return
	if not oui:
		if not decide() or essai == _essai_lui:
			ok_lui = false
		if decide():
			_annule.rpc_id(p, essai)
		change.emit()
		return
	if rev_a_lui != rev_lui or rev_a_moi != rev_moi: # une offre a changé entre-temps
		if decide():
			_annule.rpc_id(p, essai)
		return
	ok_lui = true
	_essai_lui = essai
	if decide() and ok_moi:
		_faire()
	change.emit()

## Celui qui décide confirme que l'échange n'a pas eu lieu : l'autre reprend ce qu'il avait mis de côté.
@rpc("any_peer", "reliable")
func _annule(essai: int) -> void:
	if multiplayer.get_remote_sender_id() == avec and ok_moi and essai == _essai:
		_reprendre()
		change.emit()

func _reprendre() -> void:
	_donner(de_cote)
	de_cote = {}
	ok_moi = false
	_annule_demande = false
	if _ferme_apres:
		_fermer.rpc_id(avec, "")
		_finir("")
		Reseau.causerie.fermer_panneau()

## Les deux sont d'accord, et c'est nous qui décidons.
func _faire() -> void:
	if refus(avec) != "" or not _retirer(a_moi):
		ok_moi = false
		ok_lui = false
		_accord.rpc_id(avec, rev_moi, rev_lui, false, 0)
		_annule.rpc_id(avec, _essai_lui)
		_dire(refus(avec) if refus(avec) != "" else "Tu n'as plus de quoi payer", Jeu.ENNEMI)
		return
	_conclure.rpc_id(avec, _essai_lui)
	_recevoir()

@rpc("any_peer", "reliable")
func _conclure(essai: int) -> void:
	if multiplayer.get_remote_sender_id() != avec or not ok_moi or essai != _essai:
		return
	_recevoir()

func _recevoir() -> void:
	_donner(a_lui)
	var recu := ", ".join(a_lui.keys().slice(0, 3).map(func(k: String) -> String: return "%s %s" % [milliers(a_lui[k]), nom(k)]))
	_dire("Échange fait avec %s%s" % [Reseau.pseudo_de(avec), " : tu reçois " + recu + ("..." if a_lui.size() > 3 else "") if recu != "" else ""], Jeu.VERT)
	Sons.jouer("achat")
	var finir := _ferme_apres
	_vider()
	rev_moi += 1
	rev_lui += 1
	if Reseau._lieu == "au port": # ailleurs, la partie s'enregistre à la prochaine escale
		Profil.sauver()
	if finir:
		_fermer.rpc_id(avec, "")
		_finir("")
		Reseau.causerie.fermer_panneau()
	change.emit()

# ------------------------------------------------------------------ fermer
func fermer() -> void:
	if not ouvert():
		return
	if not de_cote.is_empty() or ok_moi and not decide(): # on attend de savoir si l'échange s'est fait
		_ferme_apres = true
		se_raviser()
		return
	_fermer.rpc_id(avec, "")
	_finir("")

@rpc("any_peer", "reliable")
func _fermer(raison: String) -> void:
	var p := multiplayer.get_remote_sender_id()
	invites.erase(p)
	if demande == p:
		demande = 0
	if p == avec and avec != 0:
		_finir("%s a fermé l'échange" % Reseau.pseudo_de(p) if raison == "" else "%s est déjà en train d'échanger" % Reseau.pseudo_de(p))
	change.emit()

func _finir(texte: String) -> void:
	if not de_cote.is_empty():
		_donner(de_cote)
	_vider()
	avec = 0
	if texte != "":
		_dire(texte, Jeu.TEXTE_DOUX)
	change.emit()

## Ce joueur est parti.
func oublier(p: int) -> void:
	invites.erase(p)
	if demande == p:
		demande = 0
	if avec == p:
		_finir("Échange interrompu : tu gardes tout")

func tout_oublier() -> void:
	invites.clear()
	demande = 0
	if ouvert():
		_finir("")

static func milliers(n: int) -> String:
	var t := str(n)
	var r := ""
	while t.length() > 3:
		r = " " + t.right(3) + r
		t = t.left(-3)
	return t + r
