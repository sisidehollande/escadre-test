## Une rencontre à plusieurs : salon, manches par équipes, ou vagues en coopération. Accès : Reseau.rencontre.
## L'hôte tient le compte (manche, score, qui est encore en vie) et envoie l'état entier à tous dès qu'il change.
## Chacun simule son vaisseau et ses propres assaillants, comme dans l'aventure.
## Les modes sont des fiches : donnees/modes/.
class_name Rencontre
extends Node

## L'état a changé : le salon et l'affichage se redessinent.
signal change
## L'hôte est parti : la rencontre s'arrête là.
signal interrompue

enum Etape { SALON, DEPART, COMBAT, ENTRACTE }

const DOSSIER := "res://donnees/modes/"
## Tailles de vaisseaux que l'hôte peut imposer : nom, puissance la plus haute (coque + bouclier + 2 x dégâts par seconde).
const CLASSES := [["Légers", 600.0], ["Moyens", 1600.0], ["Lourds", 3200.0], ["Toutes tailles", INF]]
const COMPTE_A_REBOURS := 5.0
## Au départ, on attend au plus ce temps un ordinateur lent.
const PATIENCE := 30.0
const EQUIPES := ["", "le Givre", "la Moisson"]
const COULEURS: Array[Color] = [Color.WHITE, Color("58b8f0"), Color("f5a040")]

var mode: DonneesMode                ## null = aventure à plusieurs, sans rencontre
var fiche := ""                      ## son nom de fichier
var classe := 1
var etape := Etape.SALON
var manche := 0                      ## ou numéro de la vague
var scores := [0, 0, 0]
var equipes := {}                    ## numéro de réseau -> 1 ou 2
var prets := {}                      ## numéro de réseau -> nom de son vaisseau
var dedans: Array = []               ## ceux qui jouent cette rencontre
var vivants: Array = []
var arrives: Array = []              ## prêts dans l'arène, au départ d'une manche
var reste := 0.0                     ## secondes avant la suite. Négatif : on attend quelqu'un
var annonce := ""                    ## résultat de la dernière manche, ou de la rencontre
var gagnants := -1                   ## équipe gagnante de la rencontre finie. 0 = égalité, -1 = rien de fini
var graine := 0
var bilans := {}                     ## numéro de réseau -> [vaisseaux détruits, fois tombé]
var _attente := 0.0
var _envoi := 0.0
var _vagues := {}                    ## qui a fait apparaître ses ennemis de la vague en cours
var _equipe_avant := 0
var _calme := 0.0

func active() -> bool:
	return mode != null and Reseau.actif()

func par_equipes() -> bool:
	return active() and mode.genre == DonneesMode.Genre.EQUIPES

func en_vagues() -> bool:
	return active() and mode.genre == DonneesMode.Genre.VAGUES

func combat() -> bool:
	return etape == Etape.COMBAT

func en_jeu() -> bool:
	return active() and etape != Etape.SALON

func moi() -> int:
	return multiplayer.get_unique_id()

func suis_pret() -> bool:
	return prets.has(moi())

func suis_dedans() -> bool:
	return moi() in dedans

func pseudo(p: int) -> String:
	return Reseau.pseudo if p == moi() else Reseau.pseudo_de(p)

func membres(e: int) -> Array:
	var l := equipes.keys().filter(func(p: int) -> bool: return equipes[p] == e)
	l.sort()
	return l

static func modes() -> Array[String]:
	var l: Array[String] = []
	for f in DirAccess.get_files_at(DOSSIER):
		f = f.trim_suffix(".remap")
		if f.ends_with(".tres"):
			l.append(f.get_basename())
	l.sort()
	return l

static func lire_mode(id: String) -> DonneesMode:
	var c := DOSSIER + id.get_file() + ".tres"
	return load(c) if ResourceLoader.exists(c) else null

# ------------------------------------------------------------------ puissance d'un vaisseau
static func force(f: DonneesVaisseau) -> float:
	var t := f.coque + f.bouclier
	for a in f.armes:
		if a:
			t += Armurerie.puissance(a) * 2.0
	return t

static func puissance(i: int) -> float:
	return force(Profil.flotte[i].plan.fiche(Profil.cle_modele(i)))

## Pourquoi mon vaisseau ne peut pas jouer ici. Vide = c'est bon.
func refus_vaisseau(i: int) -> String:
	if puissance(i) > CLASSES[classe][1]:
		return "%s est trop gros : vaisseaux %s ici" % [Profil.flotte[i].plan.nom, str(CLASSES[classe][0]).to_lower()]
	return ""

# ------------------------------------------------------------------ ouvrir et fermer (appelé par reseau.gd)
func ouvrir(id: String, classe_: int) -> void:
	arreter()
	mode = lire_mode(id)
	if mode == null or mode.genre == DonneesMode.Genre.LIBRE:
		mode = null
		return
	fiche = id
	classe = clampi(classe_, 0, CLASSES.size() - 1)
	_equipe_avant = Reseau.equipe
	inscrire(Reseau.HOTE)

func arreter() -> void:
	if mode != null:
		Reseau.equipe = _equipe_avant
	mode = null
	fiche = ""
	etape = Etape.SALON
	manche = 0
	scores = [0, 0, 0]
	for d: Dictionary in [equipes, prets, bilans, _vagues]:
		d.clear()
	dedans = []
	vivants = []
	arrives = []
	annonce = ""
	gagnants = -1

func complet() -> bool:
	return mode != null and equipes.size() >= mode.joueurs_max

## L'hôte place un arrivant dans l'équipe la moins nombreuse.
func inscrire(p: int) -> void:
	equipes[p] = 1 if mode.genre == DonneesMode.Genre.VAGUES or membres(1).size() <= membres(2).size() else 2
	bilans[p] = [0, 0]
	_appliquer_equipes()
	envoyer()

func desinscrire(p: int) -> void:
	if mode == null:
		return
	for d: Dictionary in [equipes, prets, bilans, _vagues]:
		d.erase(p)
	for l: Array in [dedans, vivants, arrives]:
		l.erase(p)
	if Reseau.hote:
		envoyer()
	change.emit()

func _appliquer_equipes() -> void:
	for p: int in equipes:
		if p == moi():
			Reseau.equipe = equipes[p]
		elif Reseau.joueurs.has(p):
			Reseau.joueurs[p].equipe = equipes[p]

# ------------------------------------------------------------------ l'état, de l'hôte vers tous
func ecrire() -> Dictionary:
	return {"mode": fiche, "classe": classe, "etape": etape, "manche": manche, "scores": scores, "equipes": equipes, "prets": prets, "dedans": dedans, "vivants": vivants,
		"arrives": arrives, "reste": reste, "annonce": annonce, "gagnants": gagnants, "graine": graine, "bilans": bilans}

func envoyer() -> void:
	if not Reseau.hote or mode == null:
		return
	_envoi = 1.0
	_etat.rpc(ecrire())
	change.emit()

@rpc("authority", "reliable")
func _etat(d: Dictionary) -> void:
	lire(d)

func lire(d: Dictionary) -> void:
	if not Reseau.actif():
		return
	if mode == null or fiche != str(d.mode):
		if mode == null:
			_equipe_avant = Reseau.equipe
		mode = lire_mode(str(d.mode))
		fiche = str(d.mode)
		if mode == null:
			return
	var avant := [etape, manche, graine]
	classe = clampi(int(d.classe), 0, CLASSES.size() - 1)
	for k in ["manche", "scores", "equipes", "prets", "dedans", "vivants", "arrives", "annonce", "gagnants", "graine", "bilans"]:
		set(k, d[k])
	etape = int(d.etape) as Etape
	reste = float(d.reste)
	_appliquer_equipes()
	if avant != [etape, manche, graine]:
		_nouvelle_etape()
	change.emit()

# ------------------------------------------------------------------ demandes, de chacun vers l'hôte
func demander(quoi: String, valeur: Variant = null) -> void:
	if not active():
		return
	if Reseau.hote:
		_traiter(moi(), quoi, valeur)
	else:
		_demande.rpc_id(Reseau.HOTE, quoi, valeur)

@rpc("any_peer", "reliable")
func _demande(quoi: String, valeur: Variant) -> void:
	if Reseau.hote and mode and Reseau.joueurs.has(multiplayer.get_remote_sender_id()):
		_traiter(multiplayer.get_remote_sender_id(), quoi, valeur)

func _traiter(p: int, quoi: String, valeur: Variant) -> void:
	match quoi:
		"pret":
			if p in dedans and en_jeu():
				return
			if valeur is String and valeur != "":
				prets[p] = valeur.left(24)
			else:
				prets.erase(p)
		"equipe":
			var e := 3 - int(equipes.get(p, 1))
			if etape != Etape.SALON or mode.genre != DonneesMode.Genre.EQUIPES or membres(e).size() >= mode.par_equipe:
				return
			equipes[p] = e
			prets.erase(p)
			_appliquer_equipes()
		"arrive":
			if int(valeur) != manche or p in arrives:
				return
			arrives.append(p)
		"tombe":
			if int(valeur) != manche or not p in vivants:
				return
			vivants.erase(p)
			if bilans.has(p):
				bilans[p][1] += 1
		"detruit":
			if bilans.has(p):
				bilans[p][0] += 1
		"vague":
			_vagues[p] = int(valeur)
			return
		_:
			return
	envoyer()

# ------------------------------------------------------------------ l'hôte mène le jeu
func _process(delta: float) -> void:
	if not active():
		return
	if reste > 0.0:
		reste = maxf(reste - delta, 0.0)
	if not Reseau.hote:
		return
	_envoi -= delta
	match etape:
		Etape.SALON: _tenir_salon()
		Etape.DEPART: _tenir_depart(delta)
		Etape.COMBAT: _tenir_combat(delta)
		Etape.ENTRACTE:
			if reste <= 0.0:
				_lancer_manche()
	if _envoi <= 0.0 and en_jeu():
		envoyer()

## Ce qui empêche de lancer. Vide = on peut.
func empechement() -> String:
	if mode.genre == DonneesMode.Genre.EQUIPES:
		for e in [1, 2]:
			if membres(e).is_empty():
				return "Il faut quelqu'un dans chaque équipe"
	for p: int in equipes:
		if not prets.has(p):
			return "%s n'est pas prêt" % pseudo(p) if p != moi() else "Dis que tu es prêt"
	return ""

func _au_complet() -> bool:
	return mode.genre == DonneesMode.Genre.VAGUES and equipes.size() >= mode.joueurs_max \
		or mode.genre == DonneesMode.Genre.EQUIPES and membres(1).size() == mode.par_equipe and membres(2).size() == mode.par_equipe

## Tout le monde est là et prêt : la rencontre se lance seule. Sinon l'hôte décide.
func _tenir_salon() -> void:
	if empechement() == "" and _au_complet():
		lancer()

func lancer() -> void:
	if not Reseau.hote or etape != Etape.SALON or empechement() != "":
		return
	graine = randi() % 1000000 + 1
	manche = 0
	scores = [0, 0, 0]
	gagnants = -1
	annonce = ""
	dedans = []
	for p: int in equipes:
		bilans[p] = [0, 0]
	_lancer_manche()

func _lancer_manche() -> void:
	manche += 1
	for p: int in prets: # ceux qui sont arrivés entre-temps entrent maintenant
		if equipes.has(p) and not p in dedans:
			dedans.append(p)
	prets.clear()
	dedans.sort()
	vivants = dedans.duplicate()
	arrives = []
	_vagues.clear()
	_calme = 0.0
	etape = Etape.DEPART
	reste = -1.0
	_attente = PATIENCE
	envoyer()
	_nouvelle_etape()

func _tenir_depart(delta: float) -> void:
	if reste < 0.0: # quelqu'un charge encore
		_attente -= delta
		if _attente <= 0.0 or dedans.all(func(p: int) -> bool: return p in arrives):
			reste = COMPTE_A_REBOURS
			envoyer()
	elif reste <= 0.0:
		etape = Etape.COMBAT
		reste = mode.duree if mode.genre == DonneesMode.Genre.EQUIPES else 0.0
		envoyer()
		_nouvelle_etape()

func _tenir_combat(delta: float) -> void:
	if mode.genre == DonneesMode.Genre.VAGUES:
		_tenir_vague(delta)
		return
	var debout := [0, 0, 0]
	for p: int in vivants:
		debout[equipes.get(p, 0)] += 1
	if debout[1] > 0 and debout[2] > 0 and reste > 0.0:
		return
	var g := 0
	if debout[1] == 0 and debout[2] > 0:
		g = 2
	elif debout[2] == 0 and debout[1] > 0:
		g = 1
	elif debout[1] > 0: # temps écoulé : la moins abîmée
		var t := [0.0, 0.0, 0.0]
		for p: int in vivants:
			t[equipes.get(p, 0)] += _coque_de(p)
		g = 0 if absf(t[1] - t[2]) < 0.03 else (1 if t[1] > t[2] else 2)
	if g > 0:
		scores[g] += 1
	annonce = "Manche nulle" if g == 0 else "Manche pour %s" % EQUIPES[g]
	var seuls := membres(1).filter(func(p: int) -> bool: return p in dedans).is_empty() or membres(2).filter(func(p: int) -> bool: return p in dedans).is_empty()
	if seuls or scores.max() >= mode.manches or manche >= mode.manches * 2 + 1:
		_finir(g if seuls else (0 if scores[1] == scores[2] else (1 if scores[1] > scores[2] else 2)))
	else:
		_pause()

func _tenir_vague(delta: float) -> void:
	if vivants.is_empty():
		annonce = "Tombés à la vague %d" % manche
		_finir(2)
		return
	if not vivants.all(func(p: int) -> bool: return _vagues.get(p, 0) == manche): # leurs ennemis arrivent
		return
	if ennemis_restants() > 0:
		_calme = 0.0
		return
	_calme += delta
	if _calme < 1.5: # les ennemis d'un pilote tombé passent à un autre : on laisse le temps aux messages d'arriver
		return
	if manche >= mode.vagues:
		annonce = "Les %d vagues sont repoussées" % mode.vagues
		_finir(1)
	else:
		annonce = "Vague %d repoussée" % manche
		_pause()

func _pause() -> void:
	etape = Etape.ENTRACTE
	reste = mode.entracte
	envoyer()
	_nouvelle_etape()

func _finir(g: int) -> void:
	gagnants = g
	etape = Etape.SALON
	reste = 0.0
	prets.clear()
	envoyer()
	_nouvelle_etape()

func _coque_de(p: int) -> float:
	if p == moi():
		return Reseau.monde.vaisseau.coque / Reseau.monde.vaisseau.coque_max if Reseau.monde and is_instance_valid(Reseau.monde.vaisseau) else 0.0
	var mieux := 0.0
	if Reseau.joueurs.has(p):
		for t: Jumeau in Reseau.joueurs[p].navires.values():
			if not t.pnj and t.dernier():
				mieux = maxf(mieux, t.dernier().coque)
	return mieux

## Assaillants encore en vol, les nôtres et ceux des autres.
func ennemis_restants() -> int:
	var n := 0
	if Reseau.monde:
		n += Reseau.monde._bandits.filter(func(b: Variant) -> bool: return is_instance_valid(b) and b.vivant).size()
	for p: int in Reseau.joueurs:
		n += Reseau.joueurs[p].navires.values().filter(func(t: Jumeau) -> bool: return t.pnj).size()
	return n

# ------------------------------------------------------------------ chez chacun
## Un allié tombé nous confie ses assaillants.
@rpc("any_peer", "reliable")
func confier(l: Array) -> void:
	if en_vagues() and combat() and Reseau.allie(multiplayer.get_remote_sender_id()) and Reseau.monde:
		if Reseau.monde._pilote_en_vie():
			Reseau.monde.adopter(l)
## La manche ou l'étape vient de changer : on entre dans l'arène, on se prépare, on se bat.
func _nouvelle_etape() -> void:
	match etape:
		Etape.DEPART:
			if manche == 1:
				Reseau.victoires = 0
				for p: int in Reseau.joueurs:
					Reseau.joueurs[p].victoires = 0
			if suis_dedans():
				_entrer.call_deferred()
		Etape.COMBAT:
			if suis_dedans() and Reseau.monde:
				Reseau.monde.commencer_manche()
		Etape.SALON:
			if gagnants >= 0 and suis_dedans() and Reseau.monde:
				Reseau.monde.finir_rencontre()
	change.emit()

func _entrer() -> void:
	if not en_jeu():
		return
	var a: Variant = Jeu.orbite
	if is_instance_valid(a) and a is Aventure and a.is_inside_tree() and a.arene:
		a.preparer_manche()
		return
	Jeu.oublier()
	Jeu.aventure = true
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/aventure.tscn")

## Place de départ : les deux camps face à face, échangés une manche sur deux. En coop, côte à côte au centre.
func place(p: int) -> Array:
	var e: int = equipes.get(p, 1)
	var l := membres(e).filter(func(q: int) -> bool: return q in dedans)
	var rang := maxi(l.find(p), 0) - (l.size() - 1) * 0.5
	if mode.genre == DonneesMode.Genre.VAGUES:
		return [Vector3(rang * 260.0, 0, 0), 0.0]
	var cote := 1.0 if (e == 1) == (manche % 2 == 1) else -1.0
	return [Vector3(rang * 300.0 * cote, 0, mode.ecart * 0.5 * cote), 0.0 if cote > 0.0 else PI]

## Mes assaillants pour cette vague : une force à la mesure de mon vaisseau. Le hasard est le même à chaque essai.
func composer_vague(moi_force: float) -> Array[DonneesVaisseau]:
	var l: Array[DonneesVaisseau] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([graine, manche, moi()])
	var budget := moi_force * (mode.force_depart + mode.force_en_plus * (manche - 1))
	var choix := mode.ennemis.slice(0, 2 + manche)
	while l.size() < mode.ennemis_max:
		var possibles := choix.filter(func(f: DonneesVaisseau) -> bool: return force(f) <= budget and force(f) * mode.ennemis_max >= budget * 0.6)
		if possibles.is_empty(): # trop riche pour les petits : le plus gros que l'on puisse prendre
			possibles = choix.filter(func(f: DonneesVaisseau) -> bool: return force(f) <= budget)
			possibles.sort_custom(func(a: DonneesVaisseau, b: DonneesVaisseau) -> bool: return force(a) > force(b))
			possibles = possibles.slice(0, 1)
		if possibles.is_empty():
			break
		var f: DonneesVaisseau = possibles[rng.randi() % possibles.size()]
		l.append(f)
		budget -= force(f)
	if l.is_empty():
		l.append(choix[0])
	return l

## Force de tous ceux qui jouent, pour régler le chef de la dernière vague. Les autres sont supposés comme moi.
func force_commune(moi_force: float) -> float:
	return moi_force * maxi(dedans.size(), 1)
