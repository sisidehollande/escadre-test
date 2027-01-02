## Le jeu à plusieurs (accessible partout sous le nom « Reseau »).
##
## Un joueur héberge, les autres le rejoignent. Chacun simule SES vaisseaux (et les bandits qui l'attaquent, lui) et envoie
## leur position aux autres, qui en montrent un double (voir jumeau.gd). Pour tout ce qui se dispute, l'hôte tranche :
## - une touche : le tireur la signale, l'hôte la vérifie, et le propriétaire du vaisseau encaisse ;
## - un bloc de minerai : le premier qui le demande à l'hôte l'obtient.
## Le monde (astéroïdes, météo, caravane) se calcule partout pareil, à partir de la graine et de l'horloge de l'hôte.
## Réglages : donnees/reseau.tres
extends Node

## Quelqu'un arrive, part ou change de lieu.
signal change
## Nouvelle à montrer au joueur : texte, couleur.
signal nouvelle(texte: String, couleur: Color)
## Connexion : accepté, ou refusé avec la raison.
signal accepte
signal refuse(raison: String)

## À changer quand les messages échangés changent : deux versions différentes refusent de jouer ensemble.
const VERSION := "35" ## à changer quand deux versions ne peuvent plus jouer ensemble
const FICHIER := "user://reseau.cfg"
const DOSSIER_ARMES := "res://donnees/armes/"
const HOTE := 1

enum Phase { HORS, APPEL, EN_JEU }
enum Fin { DISPARU, DETRUIT }

class Joueur:
	var pseudo := "Pilote"
	var equipe := 0
	var lieu := "au port"
	var navires := {}        ## numéro -> Jumeau
	var armes := {}          ## numéro -> DonneesArme
	var decalage := INF      ## écart entre son horloge et la nôtre, trajet compris
	var hostile := -99.0     ## jusqu'à quand nos tourelles le visent
	var victoires := 0
	var place := 0           ## son terrain de départ sur chaque planète

var phase := Phase.HORS
var hote := false
var pseudo := "Pilote"
var equipe := 0
var place := 0                ## notre terrain de départ sur chaque planète : le même tant que personne d'autre ne l'a pris
var adresse := ""             ## dernière partie rejointe
var dernier_mode := "1_aventure"
var derniere_classe := 1
var joueurs := {}             ## les autres : numéro de réseau -> Joueur
var victoires := 0
var adresse_publique := ""    ## trouvée en interrogeant la box
var port_ouvert := false
var monde: Aventure           ## l'espace, quand on y est
var rencontre: Rencontre      ## modes en équipe et en coopération (rencontre.gd)
var pings: Pings              ## repères envoyés aux alliés (pings.gd)
var sol := SolPartage.new()   ## les joueurs posés sur la même planète (sol_partage.gd)
var causerie := Causerie.new()   ## discussion (causerie.gd)
var echanges := Echanges.new()   ## échanges entre joueurs (echanges.gd)

static var _reglages: DonneesReseau

static func reglages() -> DonneesReseau:
	if _reglages == null:
		_reglages = load("res://donnees/reseau.tres")
	return _reglages

func actif() -> bool:
	return phase == Phase.EN_JEU

## Temps de jeu simulé ici : il date nos envois. Il avance comme nos vaisseaux, image par image.
var _simule := 0.0
## Temps des images affichées : il sert à rejouer les autres sans à-coup.
var _image := 0.0

func horloge() -> float:
	return Time.get_ticks_usec() / 1e6

## Horloge commune : celle de l'hôte.
func temps_monde() -> float:
	if hote or not actif():
		return horloge()
	return horloge() - _ecart_hote

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100 # après tout le monde : on envoie les positions de cette image
	var c := ConfigFile.new()
	if c.load(FICHIER) == OK:
		pseudo = _propre(c.get_value("joueur", "pseudo", pseudo))
		equipe = clampi(int(c.get_value("joueur", "equipe", 0)), 0, reglages().equipes.size() - 1)
		adresse = str(c.get_value("joueur", "adresse", ""))
		dernier_mode = str(c.get_value("joueur", "mode", dernier_mode))
		place = clampi(int(c.get_value("joueur", "place", 0)), 0, Relief.NB_SITES - 1)
		derniere_classe = clampi(int(c.get_value("joueur", "classe", 1)), 0, Rencontre.CLASSES.size() - 1)
	rencontre = Rencontre.new()
	rencontre.name = "Rencontre"
	add_child(rencontre)
	pings = Pings.new()
	pings.name = "Pings"
	add_child(pings)
	sol.name = "Sol"
	add_child(sol)
	echanges.name = "Echanges"
	add_child(echanges)
	causerie.name = "Causerie"
	add_child(causerie)
	multiplayer.connected_to_server.connect(_sur_connexion)
	multiplayer.connection_failed.connect(func() -> void: _echouer(_sans_reponse()))
	multiplayer.server_disconnected.connect(_sur_perte_hote)
	multiplayer.peer_disconnected.connect(_sur_depart)

func retenir() -> void:
	var c := ConfigFile.new()
	c.set_value("joueur", "pseudo", pseudo)
	c.set_value("joueur", "equipe", equipe)
	c.set_value("joueur", "adresse", adresse)
	c.set_value("joueur", "mode", dernier_mode)
	c.set_value("joueur", "classe", derniere_classe)
	c.set_value("joueur", "place", place)
	c.save(FICHIER)

static func _propre(t: Variant) -> String:
	var r := ""
	for l in str(t).strip_edges().left(16):
		if l.unicode_at(0) >= 32:
			r += l
	return r if r != "" else "Pilote"

# ------------------------------------------------------------------ se connecter
var _fil_box: Thread
var _attente := 0.0
var trouve := false ## l'hôte a décroché, on attend qu'il nous accueille
var _ecart_hote := 0.0

## Ouvre une partie. « mode » : une fiche de donnees/modes/ pour jouer en équipes ou en coopération, avec la taille des vaisseaux.
## Renvoie pourquoi c'est impossible, ou une chaîne vide.
func heberger(libre: bool, mode := "", classe := 1) -> String:
	quitter()
	var p := ENetMultiplayerPeer.new()
	if p.create_server(reglages().port, maxi(reglages().joueurs_max - 1, 1), 4) != OK:
		return "Le port %d est déjà pris : une autre partie est ouverte sur cet ordinateur" % reglages().port
	p.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	multiplayer.multiplayer_peer = p
	hote = true
	phase = Phase.EN_JEU
	victoires = 0
	Profil.ouvrir_multi(libre)
	Profil.epuises = {} # chaque partie repart avec des astéroïdes neufs
	_caravane_depart = Profil.caravane - Aventure.VITESSE_CARAVANE * horloge()
	retenir()
	rencontre.ouvrir(mode, classe)
	_fil_box = Thread.new()
	_fil_box.start(_ouvrir_box.bind(UPNP.new()))
	return ""

## Demande à la box d'ouvrir le port toute seule (UPnP). Beaucoup de box savent le faire, pas toutes.
func _ouvrir_box(u: UPNP) -> void:
	var ok := false
	var publique := ""
	if u.discover(2500, 2, "InternetGatewayDevice") == UPNP.UPNP_RESULT_SUCCESS and u.get_gateway() and u.get_gateway().is_valid_gateway():
		ok = u.add_port_mapping(reglages().port, reglages().port, "Escadre", "UDP", 0) == UPNP.UPNP_RESULT_SUCCESS
		publique = u.query_external_address()
	_box_repondu.call_deferred(ok, publique, u)

var _box: UPNP
func _box_repondu(ok: bool, publique: String, u: UPNP) -> void:
	if _fil_box:
		_fil_box.wait_to_finish()
		_fil_box = null
	port_ouvert = ok
	adresse_publique = publique
	_box = u if ok else null
	change.emit()

## Adresses de cet ordinateur sur le réseau de la maison.
static func adresses_locales() -> Array[String]:
	var l: Array[String] = []
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."):
			l.append(a)
	l.sort_custom(func(a: String, b: String) -> bool: return a.begins_with("192.168.") and not b.begins_with("192.168."))
	return l

## Rejoint une partie : « 192.168.1.12 », ou « 82.64.10.3:24567 ».
func rejoindre(ou: String) -> String:
	quitter()
	ou = ou.strip_edges()
	if ou == "":
		return "Écris l'adresse que l'hôte t'a donnée"
	var port := reglages().port
	var nom := ou
	if ou.count(":") == 1:
		nom = ou.get_slice(":", 0)
		port = ou.get_slice(":", 1).to_int()
	var p := ENetMultiplayerPeer.new()
	if port < 1 or port > 65535 or p.create_client(nom, port, 4) != OK:
		return "Adresse impossible à lire"
	p.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	multiplayer.multiplayer_peer = p
	hote = false
	phase = Phase.APPEL
	trouve = false
	_attente = 10.0
	adresse = ou
	retenir()
	return ""

## Règle la ligne vers un joueur. Un chargement fige le jeu une seconde et ENet croit alors la ligne très lente :
## on la mesure plus souvent pour qu'un message perdu soit vite renvoyé, et on interdit de sauter des positions.
func _regler_ligne(p: int) -> void:
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer and (hote or p == HOTE):
		var l: ENetPacketPeer = multiplayer.multiplayer_peer.get_peer(p)
		if l:
			l.ping_interval(100)
			l.set_timeout(32, 25000, 45000) # un ordinateur lent peut se figer plusieurs secondes en chargeant une planète
			l.throttle_configure(5000, ENetPacketPeer.PACKET_THROTTLE_SCALE, 0)

func _sur_connexion() -> void:
	trouve = true
	_attente = 25.0 # l'hôte peut être en plein chargement
	change.emit()
	_regler_ligne(HOTE)
	_bonjour.rpc_id(HOTE, {"version": VERSION, "pseudo": pseudo, "equipe": equipe, "place": place})

## Pourquoi personne n'a répondu. Une adresse de maison ne marche pas par internet : c'est l'erreur la plus courante.
func _sans_reponse() -> String:
	if trouve:
		return "L'hôte est trouvé mais ne répond pas : son jeu est peut-être figé. Réessaie"
	var a := adresse.get_slice(":", 0)
	if a.begins_with("192.168.") or a.begins_with("10.") or (a.begins_with("172.") and a.get_slice(".", 1).to_int() in range(16, 32)):
		return "Personne ne répond. Cette adresse ne marche que dans la maison de l'hôte : demande-lui celle marquée « Par internet »"
	return "Personne ne répond à cette adresse. L'hôte a-t-il ouvert sa partie, et sa box le port %d ?" % reglages().port

func _echouer(raison: String) -> void:
	if phase != Phase.APPEL:
		return
	quitter()
	refuse.emit(raison)

func quitter() -> void:
	if phase == Phase.HORS and not multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		return
	echanges.tout_oublier()
	causerie.vider()
	sol.fermer()
	_oublier_tous()
	phase = Phase.HORS
	rencontre.arreter()
	pings.vider()
	hote = false
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if _box:
		_box.delete_port_mapping(reglages().port, "UDP")
		_box = null
	port_ouvert = false
	adresse_publique = ""
	_a_nous.clear()
	_blocs_pris.clear()
	_vider_envois()
	change.emit()

func _exit_tree() -> void:
	if _fil_box:
		_fil_box.wait_to_finish()
	quitter()

func _oublier_tous() -> void:
	for p: int in joueurs.keys():
		for j: Jumeau in joueurs[p].navires.values():
			_effacer(j, Fin.DISPARU)
	joueurs.clear()

## L'hôte est parti : on garde son vaisseau, sa soute et son argent, et on finit seul.
func _sur_perte_hote() -> void:
	if phase == Phase.APPEL:
		_echouer("L'hôte a répondu, puis a coupé. Vous n'avez sûrement pas la même version du jeu : la tienne est la %s" % VERSION)
		return
	var y_etait := rencontre.active()
	quitter()
	if y_etait:
		rencontre.interrompue.emit()
		return
	nouvelle.emit("L'hôte a quitté : tu continues seul", Jeu.ACCENT)

func _sur_depart(p: int) -> void:
	if not joueurs.has(p):
		return
	var j: Joueur = joueurs[p]
	for n: Jumeau in j.navires.values():
		_effacer(n, Fin.DISPARU)
	echanges.oublier(p)
	joueurs.erase(p)
	sol.oublier(p)
	rencontre.desinscrire(p)
	nouvelle.emit("%s est parti" % j.pseudo, Jeu.TEXTE_DOUX)
	change.emit()

# ------------------------------------------------------------------ accueil d'un joueur
@rpc("any_peer", "reliable")
func _bonjour(infos: Dictionary) -> void:
	var p := multiplayer.get_remote_sender_id()
	if not hote or joueurs.has(p):
		return
	if str(infos.get("version", "")) != VERSION:
		nouvelle.emit("%s n'a pas pu entrer : son jeu est en version %s, le tien en %s" % [_propre(infos.get("pseudo", "Pilote")), str(infos.get("version", "?")).left(8), VERSION], Jeu.ENNEMI)
		_non.rpc_id(p, "Vos deux jeux n'ont pas la même version : l'hôte a la %s, toi la %s" % [VERSION, str(infos.get("version", "?")).left(8)])
		get_tree().create_timer(0.5).timeout.connect(func() -> void:
			if multiplayer.multiplayer_peer is ENetMultiplayerPeer and p in multiplayer.get_peers():
				multiplayer.multiplayer_peer.disconnect_peer(p))
		return
	if rencontre.complet():
		_non.rpc_id(p, "La partie est complète")
		get_tree().create_timer(0.5).timeout.connect(func() -> void:
			if multiplayer.multiplayer_peer is ENetMultiplayerPeer and p in multiplayer.get_peers():
				multiplayer.multiplayer_peer.disconnect_peer(p))
		return
	_regler_ligne(p)
	infos = infos.duplicate()
	infos["place"] = _place_libre(int(infos.get("place", -1)))
	var j := _inscrire(p, infos)
	var autres := {HOTE: _carte_de_visite()}
	for q: int in joueurs:
		if q != p:
			autres[q] = {"pseudo": joueurs[q].pseudo, "equipe": joueurs[q].equipe, "lieu": joueurs[q].lieu, "victoires": joueurs[q].victoires, "place": joueurs[q].place}
	_bienvenue.rpc_id(p, {"graine": Profil.graine, "libre": Profil.libre, "epuises": Profil.epuises, "stocks": _stocks, "caravane": _caravane_depart, "heure": horloge(), "place": j.place, "joueurs": autres, "rencontre": rencontre.ecrire() if rencontre.mode else {}})
	for q: int in joueurs:
		if q != p:
			_arrivant.rpc_id(q, p, infos)
	_se_presenter(p)
	if rencontre.mode:
		rencontre.inscrire(p)
	nouvelle.emit("%s a rejoint la partie" % j.pseudo, Jeu.VERT)
	change.emit()

func _carte_de_visite() -> Dictionary:
	return {"pseudo": pseudo, "equipe": equipe, "lieu": _lieu, "victoires": victoires, "place": place}

## Un terrain de départ libre : celui qu'il avait la dernière fois si personne ne l'a pris.
func _place_libre(voulue: int) -> int:
	var prises := [place]
	for q: int in joueurs:
		prises.append(joueurs[q].place)
	if voulue >= 0 and voulue < Relief.NB_SITES and not voulue in prises:
		return voulue
	var mieux := 0
	var loin := -1.0
	for i in Relief.NB_SITES: # sinon, le plus loin de tous les autres
		var d := INF
		for q: int in prises:
			d = minf(d, 0.0 if q == i else absf(angle_difference(deg_to_rad(Relief.ANGLES_SITES[i]), deg_to_rad(Relief.ANGLES_SITES[q]))))
		if d > loin + 0.01:
			loin = d
			mieux = i
	return mieux

func _inscrire(p: int, infos: Dictionary) -> Joueur:
	var j := Joueur.new()
	j.pseudo = _propre(infos.get("pseudo", "Pilote"))
	j.equipe = clampi(int(infos.get("equipe", 0)), 0, reglages().equipes.size() - 1)
	j.lieu = str(infos.get("lieu", "au port")).left(40)
	j.victoires = int(infos.get("victoires", 0))
	j.place = clampi(int(infos.get("place", 0)), 0, Relief.NB_SITES - 1)
	joueurs[p] = j
	return j

@rpc("authority", "reliable")
func _non(raison: String) -> void:
	_echouer(raison.left(160))

@rpc("authority", "reliable")
func _bienvenue(m: Dictionary) -> void:
	if phase != Phase.APPEL:
		return
	phase = Phase.EN_JEU
	victoires = 0
	_ecart_hote = horloge() - float(m.heure)
	_caravane_depart = float(m.caravane)
	for p: int in m.joueurs:
		_inscrire(p, m.joueurs[p])
	Profil.ouvrir_multi(bool(m.libre))
	place = clampi(int(m.get("place", 1)), 0, Relief.NB_SITES - 1)
	retenir()
	Profil.graine = int(m.graine)
	Profil.epuises = m.epuises
	_stocks = m.stocks
	if not m.rencontre.is_empty():
		rencontre.lire(m.rencontre)
	accepte.emit()
	causerie.accueillir()
	change.emit()

@rpc("authority", "reliable")
func _arrivant(p: int, infos: Dictionary) -> void:
	if not actif() or joueurs.has(p):
		return
	var j := _inscrire(p, infos)
	_se_presenter(p)
	nouvelle.emit("%s a rejoint la partie" % j.pseudo, Jeu.VERT)
	change.emit()

## Montre nos vaisseaux à quelqu'un qui vient d'arriver.
func _se_presenter(p: int) -> void:
	causerie.accueillir()
	sol.se_presenter(p)
	_ou.rpc_id(p, _lieu)
	for i in _mes_armes.size():
		_arme.rpc_id(p, i, _mes_armes[i])
	for n: int in _a_nous:
		_naitre.rpc_id(p, n, _a_nous[n].desc)
		if not _a_nous[n].organes.is_empty():
			_organes.rpc_id(p, n, _a_nous[n].organes, _a_nous[n].feux)

## Celui qui parle, s'il fait partie de la partie.
func _qui() -> Joueur:
	return joueurs.get(multiplayer.get_remote_sender_id())

# ------------------------------------------------------------------ battement
var _prochain := 0.0
var _lent := 0
var _lieu := "au port"

func _process(delta: float) -> void:
	_simule += minf(delta, 0.05)
	_image += delta
	_ecouter_annonces(delta)
	if phase == Phase.APPEL:
		_attente -= delta
		if _attente <= 0.0:
			_echouer(_sans_reponse())
		return
	if not actif():
		return
	_annoncer(delta)
	var o: Variant = Jeu.orbite
	monde = o as Aventure if is_instance_valid(o) and o is Aventure and o.is_inside_tree() and o.ouverte else null
	_jouer_tirs()
	sol.battre(delta)
	_prochain -= delta
	if _prochain > 0.0:
		return
	_prochain = maxf(_prochain + 1.0 / reglages().cadence, 0.0)
	_lent += 1
	_suivre_mes_navires()
	_suivre_lieu()
	_construire_doubles()
	_envoyer_etats()
	sol.envoyer()
	_envoyer_le_reste()

func _suivre_lieu() -> void:
	var l := "au port"
	if monde:
		l = "dans l'espace"
	else:
		for f: DonneesSurface in Jeu.surfaces:
			if is_instance_valid(Jeu.surfaces[f]) and Jeu.surfaces[f].is_inside_tree():
				l = "sur %s" % f.nom
	if l != _lieu:
		_lieu = l
		_ou.rpc(l)
		change.emit()

@rpc("any_peer", "reliable")
func _ou(l: String) -> void:
	var j := _qui()
	if j:
		j.lieu = l.left(40)
		change.emit()

# ------------------------------------------------------------------ nos vaisseaux, vus par les autres
class ANous:
	var v: Vaisseau
	var desc := {}
	var organes := {}
	var feux := []
	var mort := false
	var tueur := 0

var _a_nous := {}     ## numéro -> ANous
var _suivant := 1

func numero_de(v: Vaisseau) -> int:
	for n: int in _a_nous:
		if is_same(_a_nous[n].v, v):
			return n
	return 0

## Compare ce qui vole chez nous à ce que les autres savent : on annonce les nouveaux, on retire les disparus.
func _suivre_mes_navires() -> void:
	var vus := {}
	if monde:
		for camp in 2:
			for v: Vaisseau in monde.flottes[camp]:
				if v.jumeau == null and v.vivant:
					var n := numero_de(v)
					if n == 0:
						n = _suivant
						_suivant = _suivant % 60000 + 1
						var a := ANous.new()
						a.v = v
						a.desc = _decrire(v)
						_a_nous[n] = a
						_naitre.rpc(n, a.desc)
					vus[n] = true
	for n: int in _a_nous.keys():
		if not vus.has(n):
			var a: ANous = _a_nous[n]
			_partir.rpc(n, Fin.DETRUIT if a.mort else Fin.DISPARU, a.tueur)
			_a_nous.erase(n)

func _decrire(v: Vaisseau) -> Dictionary:
	if v.camp == Vaisseau.JOUEUR and v.has_meta("numero"):
		var plan: Plan = Profil.flotte[v.get_meta("numero")].plan
		return {"plan": var_to_bytes(plan.ecrire()).compress(FileAccess.COMPRESSION_DEFLATE), "b": v._boucliers}
	return {"fiche": v.fiche.resource_path.get_file().get_basename()}

## Un de nos vaisseaux vient d'exploser (appelé par vaisseau.gd).
func noter_mort(v: Vaisseau) -> void:
	var n := numero_de(v)
	if n == 0:
		return
	var a: ANous = _a_nous[n]
	a.mort = true
	a.tueur = v.dernier_tireur if v.temps_tireur > horloge() - 15.0 else 0
	if joueurs.has(a.tueur):
		if v.camp == Vaisseau.JOUEUR:
			joueurs[a.tueur].victoires += 1
			nouvelle.emit("%s t'a détruit" % joueurs[a.tueur].pseudo if monde == null or v == monde.vaisseau else "%s a détruit ton %s" % [joueurs[a.tueur].pseudo, v.fiche.nom], Jeu.ENNEMI)
		else:
			_recompense.rpc_id(a.tueur, v.fiche.butin)
	change.emit()

## Un autre joueur a abattu un bandit qui nous attaquait : la prime est pour lui.
@rpc("any_peer", "reliable")
func _recompense(butin: int) -> void:
	if _qui() and monde:
		rencontre.demander("detruit")
		monde.toucher_prime(clampi(butin, 0, 500))

@rpc("any_peer", "reliable")
func _naitre(n: int, desc: Dictionary) -> void:
	var j := _qui()
	if j == null or j.navires.size() > 60 or j.navires.has(n):
		return
	var t := Jumeau.new()
	t.peer = multiplayer.get_remote_sender_id()
	t.n = n
	t.desc = desc
	t.pnj = desc.has("fiche")
	j.navires[n] = t

@rpc("any_peer", "reliable")
func _partir(n: int, fin: int, tueur: int) -> void:
	var j := _qui()
	if j == null or not j.navires.has(n):
		return
	var t: Jumeau = j.navires[n]
	j.navires.erase(n)
	if fin == Fin.DETRUIT and not t.pnj:
		var qui := "Tu as" if tueur == multiplayer.get_unique_id() else ("%s a" % joueurs[tueur].pseudo if joueurs.has(tueur) else "")
		if tueur == multiplayer.get_unique_id():
			victoires += 1
			rencontre.demander("detruit")
		elif joueurs.has(tueur):
			joueurs[tueur].victoires += 1
		nouvelle.emit("%s détruit %s" % [qui, j.pseudo] if qui != "" else "%s a perdu son vaisseau" % j.pseudo, Jeu.ACCENT)
		change.emit()
	_effacer(t, fin)

func _effacer(t: Jumeau, fin: int) -> void:
	for d in t.drones:
		if is_instance_valid(d):
			d.queue_free()
	t.drones.clear()
	if is_instance_valid(t.noeud):
		t.noeud.finir_double(fin == Fin.DETRUIT)
	t.noeud = null

# ------------------------------------------------------------------ les doubles des autres
static var _fiches := {}

func _construire_doubles() -> void:
	if monde == null:
		return
	for p: int in joueurs:
		for t: Jumeau in joueurs[p].navires.values():
			if is_instance_valid(t.noeud) and t.noeud.partie == monde or t.dernier() == null:
				continue
			if t.fiche == null:
				t.fiche = _fiche_de(t.desc)
			if t.fiche == null:
				continue
			t.noeud = monde.ajouter_double(t)
			_poser_organes(t)
			return # un seul par battement : fabriquer un géant prend du temps

## La fiche d'un vaisseau à partir de sa description. Le dessin d'un joueur arrive tel qu'il l'a fait dans son hangar.
static func _fiche_de(d: Dictionary) -> DonneesVaisseau:
	if d.has("fiche"):
		var ici := Jeu.DOSSIER_VAISSEAUX + str(d.fiche).get_file() + ".tres"
		return load(ici) if ResourceLoader.exists(ici) else null
	if not d.get("plan") is PackedByteArray:
		return null
	var cle := hash([d.plan, d.get("b", 0.0)])
	if _fiches.has(cle):
		return _fiches[cle]
	var o: PackedByteArray = (d.plan as PackedByteArray).decompress_dynamic(2000000, FileAccess.COMPRESSION_DEFLATE)
	var brut: Variant = bytes_to_var(o) if not o.is_empty() else null
	if not brut is Dictionary or not ResourceLoader.exists(Plan.DOSSIER_GABARITS + str(brut.get("gabarit", "")).get_file() + ".tres"):
		return null
	var plan := Plan.lire(brut)
	plan.nom = plan.nom.left(24)
	var f := plan.fiche("plan:distant%d" % cle)
	f.bouclier = clampf(float(d.get("b", f.bouclier)), 0.0, 20000.0)
	_fiches[cle] = f
	return f

func double_de(p: int, n: int) -> Jumeau:
	return joueurs[p].navires.get(n) if joueurs.has(p) else null

## Même équipe : on ne se blesse pas, et on se voit sur la carte.
func allie(p: int) -> bool:
	return equipe > 0 and joueurs.has(p) and joueurs[p].equipe == equipe

func pseudo_de(p: int) -> String:
	return joueurs[p].pseudo if joueurs.has(p) else "?"

## Nos tourelles automatiques visent-elles ce vaisseau ? Un joueur, seulement s'il s'est battu avec nous.
func a_viser(v: Vaisseau) -> bool:
	if v.jumeau == null:
		return true
	if v.jumeau.pnj:
		return not v.pacifique
	if rencontre.par_equipes():
		return rencontre.combat()
	return joueurs.has(v.jumeau.peer) and joueurs[v.jumeau.peer].hostile > horloge() and not protege(v.position)

func rendre_hostile(p: int) -> void:
	if joueurs.has(p) and not allie(p):
		joueurs[p].hostile = horloge() + reglages().duree_hostilite

# ------------------------------------------------------------------ positions
func _envoyer_etats() -> void:
	if joueurs.is_empty() or _a_nous.is_empty() or monde == null:
		return
	var f := StreamPeerBuffer.new()
	f.put_double(_simule)
	var nb := 0
	for n: int in _a_nous:
		var v: Vaisseau = _a_nous[n].v
		if not is_instance_valid(v):
			continue
		Jumeau.ecrire(f, n, _etat_de(v))
		nb += 1
		if f.get_size() > 1100: # un paquet reste sous la taille que toutes les box laissent passer
			_etats.rpc(f.data_array)
			f = StreamPeerBuffer.new()
			f.put_double(_simule)
			nb = 0
	if nb > 0:
		_etats.rpc(f.data_array)

func _etat_de(v: Vaisseau) -> Jumeau.Etat:
	var e := Jumeau.Etat.new()
	e.pos = v.position
	e.vel = v.vel + Vector3.UP * v._vit_y
	e.cap = v.cap
	e.tangage = v._tangage
	e.roulis = v._roulis
	e.poussee = v._poussee
	e.coque = v.coque / v.coque_max
	e.bouclier = v.bouclier / maxf(v._boucliers, 1.0)
	e.tir = v.point_tir if v.tir_manuel else v.position + v.avant() * 600.0
	if not v.tir_manuel and not v.tourelles.is_empty():
		var t := v.tourelles[0]
		e.tir = t.global_position + t.direction() * 600.0
	for x in [[v.furtif, Jumeau.Drapeau.FURTIF], [v.boost > 0.0 or v.croisiere > 1.3, Jumeau.Drapeau.TURBO], [v.pacifique, Jumeau.Drapeau.PACIFIQUE], [v._arrivee < 0.6 or v.process_mode == Node.PROCESS_MODE_DISABLED, Jumeau.Drapeau.INTOUCHABLE], [v.ionise > 0.0, Jumeau.Drapeau.IONISE], [v.emet_radar(), Jumeau.Drapeau.RADAR]]:
		if x[0]:
			e.drapeaux |= x[1]
	if monde and v == monde.vaisseau and monde.rayon_foreuse != Vector3.ZERO:
		e.drapeaux |= Jumeau.Drapeau.FORE
		e.fore = monde.rayon_foreuse
	if v.escadrille:
		for i in mini(v.escadrille.drones.size(), 24):
			if v.escadrille.drones[i].vivant:
				e.drones.append([i, v.escadrille.drones[i].position])
	return e

@rpc("any_peer", "unreliable_ordered", "call_remote", 1)
func _etats(o: PackedByteArray) -> void:
	var j := _qui()
	if j == null or o.size() < 58:
		return
	var f := StreamPeerBuffer.new()
	f.data_array = o
	var t := f.get_double()
	var ecart := _image - t
	# l'écart le plus court vu est le bon ; il remonte doucement, au cas où les horloges dérivent
	j.decalage = ecart if ecart < j.decalage else lerpf(j.decalage, ecart, 0.02)
	while f.get_available_bytes() > 0:
		var r := Jumeau.dechiffrer(f, t)
		if r.is_empty():
			return
		if j.navires.has(r[0]):
			j.navires[r[0]].recevoir(r[1])

## Instant de la vie de ce joueur que l'on montre maintenant.
func instant(p: int) -> float:
	return _image - joueurs[p].decalage - reglages().retard if joueurs.has(p) else 0.0

# ------------------------------------------------------------------ armes et tirs
var _mes_armes: Array[Dictionary] = []
var _empreintes := {}           ## arme -> son numéro
var _tirs: Array = []           ## à envoyer au prochain battement
var _faisceaux: Array = []
var _a_jouer: Array[Dictionary] = []  ## tirs reçus, à montrer au bon moment

const PROPRIETES := ["nom", "type", "modele", "bouche", "degats", "cadence", "rafale", "portee", "contre_bouclier", "contre_coque", "plombs", "zone", "perce", "brulure", "ionisation", "chute", "vitesse_projectile", "dispersion", "couleur", "longueur", "epaisseur", "son", "guidage", "verrouillage", "cone", "agilite", "charge", "duree", "coupe", "coupure", "proximite", "energie", "largage", "contre_batiment", "cratere", "souffle", "poussee", "obus", "penetration", "trainee", "echauffe"]

## Numéro sous lequel les autres connaissent cette arme. Elle peut être améliorée ou de marque : on envoie toute sa fiche une fois.
func _numero_arme(a: DonneesArme) -> int:
	if _empreintes.has(a):
		return _empreintes[a]
	var d := {}
	for c in PROPRIETES:
		d[c] = a.get(c)
	var i := _mes_armes.find(d)
	if i < 0:
		i = _mes_armes.size()
		_mes_armes.append(d)
		_arme.rpc(i, d)
	_empreintes[a] = i
	return i

@rpc("any_peer", "reliable")
func _arme(i: int, d: Dictionary) -> void:
	var j := _qui()
	if j == null or i < 0 or i > 400:
		return
	var a := DonneesArme.new()
	for c in PROPRIETES:
		if d.has(c) and typeof(d[c]) == typeof(a.get(c)):
			a.set(c, d[c])
	if not a.modele.begins_with("res://modeles/") or not FileAccess.file_exists(a.modele):
		a.modele = "res://modeles/tourelle_canon.vox"
	a.plombs = clampi(a.plombs, 1, 40)
	a.vitesse_projectile = clampf(a.vitesse_projectile, 5.0 if a.largage else 40.0, 4000.0)
	a.contre_batiment = clampf(a.contre_batiment, 0.0, 5.0)
	a.cratere = clampf(a.cratere, 0.0, 160.0)
	a.souffle = clampf(a.souffle, 0.0, 700.0)
	a.poussee = clampf(a.poussee, 0.0, 400.0)
	a.degats = clampf(a.degats, 0.0, 5000.0)
	a.penetration = clampf(a.penetration, 0.0, 800.0)
	a.trainee = clampf(a.trainee, 0.0, 0.95)
	a.zone = clampf(a.zone, 0.0, 300.0)
	a.epaisseur = clampf(a.epaisseur, 0.2, 20.0)
	j.armes[i] = a

func _reference(v: Variant) -> Array:
	return [v.jumeau.peer, v.jumeau.n] if is_instance_valid(v) and v is Vaisseau and v.jumeau else []

## Un de nos canons (ou un drone, ou un bandit qui nous attaque) vient de tirer.
func tir_parti(a: DonneesArme, pos: Vector3, dir: Vector3, vit: Vector3, allonge: float, camp: int, cible: Variant, numero := 0, tireur: Variant = null) -> void:
	if not joueurs.is_empty() and _tirs.size() < 120:
		_tirs.append([_numero_arme(a), pos, dir, vit, allonge, camp, _reference(cible), numero, numero_de(tireur) if a.type == DonneesArme.Type.MISSILE and is_instance_valid(tireur) and tireur is Vaisseau else 0])

## Rayon ou éclair, seulement pour l'image.
func faisceau_parti(genre: int, a: Vector3, b: Vector3, couleur: Color, epaisseur: float, duree: float, son: String) -> void:
	if sol.surface: # au sol, seuls ceux de la même planète le voient
		sol.faisceau_parti(genre, a, b, couleur, epaisseur, duree, son)
		return
	if actif() and not joueurs.is_empty() and _faisceaux.size() < 80:
		_faisceaux.append([genre, a, b, couleur, epaisseur, duree, son])

## Onde de choc : chacun pousse ses propres vaisseaux.
func onde_partie(v: Vaisseau, ou: Vector3, rayon: float, force: float, masse: float) -> void:
	if actif() and not joueurs.is_empty() and v.partie == monde:
		_onde.rpc(ou, rayon, force, masse)

@rpc("any_peer", "reliable")
func _onde(ou: Vector3, rayon: float, force: float, masse: float) -> void:
	var de := multiplayer.get_remote_sender_id()
	if _qui() == null or monde == null or not ou.is_finite() or not _tireur_pres(de, ou, 400.0):
		return
	var pousse: bool = reglages().pvp and not allie(de) and not protege(ou)
	OndeDeChoc.lancer(monde, null, ou, clampf(rayon, 50.0, 900.0), clampf(force, 0.0, 400.0) if pousse else 0.0, clampf(masse, 1.0, 1e7), de)

## Gros laser : 2 = il brûle, 3 = il se charge. Une seule image par envoi suffit, la dernière.
func rayon_tenu(genre: int, cle: String, a: Vector3, b: Vector3, couleur: Color, epaisseur: float, force: float) -> void:
	if not actif() or joueurs.is_empty():
		return
	for i in _faisceaux.size():
		if _faisceaux[i][0] >= 2 and _faisceaux[i][6] == cle:
			_faisceaux[i] = [genre, a, b, couleur, epaisseur, force, cle]
			return
	faisceau_parti(genre, a, b, couleur, epaisseur, force, cle)

## Celui d'un autre joueur, à notre écran. S'il se charge en nous visant, on est prévenu.
func _montrer_rayon(peer: int, x: Array) -> void:
	if x[0] == 2:
		monde.effets.tenir_rayon("%d:%s" % [peer, x[6]], x[1], x[2], x[3], clampf(x[4], 0.2, 30.0), clampf(x[5], 0.05, 1.0))
		return
	monde.effets.charger_rayon(x[1], x[3], clampf(x[4], 0.2, 30.0), clampf(x[5], 0.0, 1.0))
	var v: Vaisseau = monde.vaisseau
	if is_instance_valid(v) and not allie(peer):
		var vers := v.position - x[1] as Vector3
		if vers.normalized().dot((x[2] - x[1]).normalized()) > cos(0.09 + v.demi_long / maxf(vers.length(), 1.0)):
			v.rayon_sur_nous = 0.3

@rpc("any_peer", "unreliable", "call_remote", 2)
func _salve(t: float, tirs: Array, faisceaux: Array) -> void:
	var j := _qui()
	if j == null or monde == null or _a_jouer.size() > 200 or tirs.size() > 130 or faisceaux.size() > 90:
		return
	_a_jouer.append({"peer": multiplayer.get_remote_sender_id(), "t": t, "tirs": tirs, "faisceaux": faisceaux})

## Montre les tirs des autres au même instant que leurs vaisseaux : ils sortent bien des canons.
func _jouer_tirs() -> void:
	if _a_jouer.is_empty():
		return
	for i in range(_a_jouer.size() - 1, -1, -1):
		var s := _a_jouer[i]
		if joueurs.has(s.peer) and instant(s.peer) < s.t:
			continue
		_a_jouer.remove_at(i)
		if monde == null or not joueurs.has(s.peer):
			continue
		var j: Joueur = joueurs[s.peer]
		for x in s.tirs:
			if x is Array and x.size() == 9 and j.armes.has(x[0]) and x[7] is int and x[1] is Vector3 and x[2] is Vector3 and x[3] is Vector3 and x[1].is_finite() and x[2].is_normalized():
				var cible: Node3D = null
				if x[6] is Array and x[6].size() == 2:
					cible = _designe(x[6][0], x[6][1])
				var camp := Vaisseau.JOUEUR if allie(s.peer) and x[5] == Vaisseau.JOUEUR else Vaisseau.ENNEMI
				monde.projectiles.montrer(j.armes[x[0]], x[1], x[2], x[3], clampf(float(x[4]), 0.1, 4.0), camp, cible, s.peer, x[7], _designe(s.peer, x[8]) if x[8] is int and x[8] > 0 else null)
				Sons.jouer_ici(j.armes[x[0]].son, x[1], 0.45)
		for x in s.faisceaux:
			if x is Array and x.size() == 7 and x[1] is Vector3 and x[2] is Vector3 and x[1].is_finite() and x[2].is_finite():
				if x[0] is int and x[0] >= 2:
					if x[6] is String and x[6].length() < 30:
						_montrer_rayon(s.peer, x)
					continue
				if x[0] == 1:
					monde.effets.arc(x[1], x[2], x[3], clampf(x[4], 0.2, 20.0))
				else:
					monde.effets.rayon(x[1], x[2], x[3], clampf(x[4], 0.2, 20.0), clampf(x[5], 0.03, 1.0))
				if x[6] is String and x[6] != "":
					Sons.jouer_ici(x[6], x[1], 0.45)

## Retrouve chez nous le vaisseau désigné par un autre joueur : l'un des nôtres, ou le double d'un troisième.
func _designe(p: Variant, n: Variant) -> Vaisseau:
	if not p is int or not n is int:
		return null
	if p == multiplayer.get_unique_id():
		return _a_nous[n].v if _a_nous.has(n) and is_instance_valid(_a_nous[n].v) else null
	var t := double_de(p, n)
	return t.noeud if t and is_instance_valid(t.noeud) else null

# ------------------------------------------------------------------ missiles et leurres
## Le tireur décide si son missile perd sa cible. Celui qui est visé décide si ses leurres le trompent, ou si ses lasers l'abattent.
enum Missile { PERDU, TROMPE, ABATTU }

## Ce vaisseau est-il simulé sur cet ordinateur ?
func simule_ici(n: Node3D) -> bool:
	return not ((n is Vaisseau or n is Machine) and n.jumeau)

func missile_change(t: Projectiles.Tir, quoi: int) -> void:
	if actif() and not joueurs.is_empty() and t.n > 0 and monde:
		_missile.rpc(t.fantome if t.fantome else multiplayer.get_unique_id(), t.n, quoi)

@rpc("any_peer", "reliable")
func _missile(tireur: int, n: int, quoi: int) -> void:
	if _qui() == null or monde == null:
		return
	var de := multiplayer.get_remote_sender_id()
	var moi := tireur == multiplayer.get_unique_id()
	for t in monde.projectiles.tirs:
		if t.n != n or not t.missile() or t.fantome != (0 if moi else tireur):
			continue
		if quoi == Missile.PERDU and de == tireur:
			monde.projectiles.perdre(t)
		elif quoi == Missile.ABATTU:
			monde.projectiles.abattre(t)
		elif quoi == Missile.TROMPE and is_instance_valid(t.cible) and t.cible is Vaisseau and t.cible.jumeau and t.cible.jumeau.peer == de:
			var mieux: Leurres.Leurre = null
			for l in monde.projectiles.leurres.actifs:
				if l.porteur == t.cible and (mieux == null or l.pos.distance_to(t.pos) < mieux.pos.distance_to(t.pos)):
					mieux = l
			if mieux:
				monde.projectiles.tromper(t, mieux)
			else:
				monde.projectiles.perdre(t)

func leurres_partis(v: Vaisseau, genre: int) -> void:
	if actif() and not joueurs.is_empty() and numero_de(v) > 0:
		_leurres.rpc(numero_de(v), genre)

@rpc("any_peer", "reliable")
func _leurres(n: int, genre: int) -> void:
	if _qui() == null or monde == null or not genre in [0, 1] or monde.projectiles.leurres.actifs.size() > 200:
		return
	var v := _designe(multiplayer.get_remote_sender_id(), n)
	if v and v.vivant:
		v.montrer_leurres(genre)

## Notre radar tient le vaisseau d'un autre joueur : on le prévient, trois fois par seconde au plus.
var _eclaires := {}
## « fort » : il le tient. Sinon, le faisceau ne fait que passer.
func eclairer(v: Vaisseau, fort := true) -> void:
	var cle := v.jumeau.peer * 2 + int(fort)
	if actif() and not v.jumeau.pnj and _eclaires.get(cle, -1.0) < horloge() - 0.3:
		_eclaires[cle] = horloge()
		_eclaire.rpc_id(v.jumeau.peer, v.jumeau.n, fort)

@rpc("any_peer", "unreliable")
func _eclaire(n: int, fort: bool) -> void:
	if _qui() and _a_nous.has(n) and is_instance_valid(_a_nous[n].v):
		var v: Vaisseau = _a_nous[n].v
		var p := multiplayer.get_remote_sender_id()
		if fort:
			v.radar_sur_nous = 0.6
		elif v.veilles.has(p) and v.veilles[p][1] and v.veilles[p][0] > v.partie.temps - 0.8: # il nous tient déjà
			return
		v.veilles[p] = [v.partie.temps, fort]

# ------------------------------------------------------------------ touches
var _touches: Array = []
var _dit_protege := 0.0

## Un de nos tirs a touché le double d'un autre : on le signale à l'hôte. Appelé par Vaisseau.encaisser.
func toucher(v: Vaisseau, d: float, a: DonneesArme, ou: Vector3, dir: Vector3, zone: float) -> void:
	var t := v.jumeau
	if t == null or not actif() or d <= 0.0 or _touches.size() > 400:
		return
	if not t.pnj:
		if not reglages().pvp or allie(t.peer):
			return
		if protege(v.position) or monde and is_instance_valid(monde.vaisseau) and protege(monde.vaisseau.position):
			if _dit_protege < horloge() and not rencontre.active():
				_dit_protege = horloge() + 6.0
				nouvelle.emit("Zone protégée : aucun dégât entre joueurs ici", Jeu.VERT)
			return
		rendre_hostile(t.peer)
	var c := v._corps
	_touches.append([t.peer, t.n, d, _numero_arme(a) if a else -1, c.to_local(ou), (c.global_basis.orthonormalized().inverse() * dir) if dir.length() > 0.01 else Vector3.ZERO, zone])

func toucher_drone(t: Jumeau, k: int, d: float) -> void:
	if actif() and not allie(t.peer) and not protege(t.noeud.position) and _touches.size() < 400:
		rendre_hostile(t.peer)
		_touches.append([t.peer, t.n, d, -2, Vector3(k, 0, 0), Vector3.ZERO, 0.0])

@rpc("any_peer", "reliable")
func _signaler(l: Array) -> void:
	if hote and _qui():
		_arbitrer(multiplayer.get_remote_sender_id(), l)

## L'hôte vérifie : le tireur a-t-il un vaisseau assez près, le coup est-il possible pour son arme, est-ce permis ici ?
func _arbitrer(tireur: int, l: Array) -> void:
	var par_cible := {}
	for x in l.slice(0, 420):
		if not (x is Array and x.size() == 7 and x[0] is int and x[1] is int and x[2] is float and x[3] is int and x[4] is Vector3 and x[5] is Vector3 and x[6] is float):
			continue
		var cible: int = x[0]
		var ou := _place(cible, x[1])
		if cible == tireur or ou == Vector3.INF or not is_finite(x[2]) or x[2] <= 0.0:
			continue
		var pnj := _est_pnj(cible, x[1])
		var arme: DonneesArme = _arme_de(tireur, x[3])
		var portee := (arme.portee if arme else 900.0) * 2.4 + 700.0
		if arme and x[2] > arme.degats * 8.0 + 1.0 or not _tireur_pres(tireur, ou, portee):
			continue
		if not pnj:
			var e1 := _equipe_de(tireur)
			if not reglages().pvp or e1 > 0 and e1 == _equipe_de(cible) or protege(ou):
				continue
			x[2] *= reglages().degats_joueurs
		if not par_cible.has(cible):
			par_cible[cible] = []
		par_cible[cible].append(x.slice(1))
	for p: int in par_cible:
		if p == multiplayer.get_unique_id():
			_encaisser(tireur, par_cible[p])
		else:
			_subir.rpc_id(p, tireur, par_cible[p])

func _place(p: int, n: int) -> Vector3:
	if p == multiplayer.get_unique_id():
		return _a_nous[n].v.position if _a_nous.has(n) and is_instance_valid(_a_nous[n].v) else Vector3.INF
	var t := double_de(p, n)
	return t.dernier().pos if t and t.dernier() else Vector3.INF

func _est_pnj(p: int, n: int) -> bool:
	if p == multiplayer.get_unique_id():
		return _a_nous.has(n) and _a_nous[n].desc.has("fiche")
	var t := double_de(p, n)
	return t != null and t.pnj

func _equipe_de(p: int) -> int:
	return equipe if p == multiplayer.get_unique_id() else (joueurs[p].equipe if joueurs.has(p) else 0)

func _arme_de(p: int, i: int) -> DonneesArme:
	if i < 0:
		return null
	if p == multiplayer.get_unique_id():
		for a: DonneesArme in _empreintes:
			if _empreintes[a] == i:
				return a
		return null
	return joueurs[p].armes.get(i) if joueurs.has(p) else null

func _tireur_pres(p: int, ou: Vector3, portee: float) -> bool:
	if p == multiplayer.get_unique_id():
		return true
	if not joueurs.has(p):
		return false
	return joueurs[p].navires.values().any(func(t: Jumeau) -> bool: return not t.pnj and t.dernier() != null and t.dernier().pos.distance_to(ou) < portee)

@rpc("authority", "reliable")
func _subir(tireur: int, l: Array) -> void:
	_encaisser(tireur, l)

## Nos vaisseaux encaissent, organe par organe, comme face à un ennemi du jeu.
func _encaisser(tireur: int, l: Array) -> void:
	for x in l:
		if not _a_nous.has(x[0]) or not is_instance_valid(_a_nous[x[0]].v):
			continue
		var v: Vaisseau = _a_nous[x[0]].v
		if not v.vivant or v.process_mode == Node.PROCESS_MODE_DISABLED:
			continue
		if x[2] == -2: # un de nos drones
			var k := int(x[3].x)
			if v.escadrille and k >= 0 and k < v.escadrille.drones.size():
				v.escadrille.drones[k].blesser(x[1], v.escadrille.drones[k].position)
			continue
		v.dernier_tireur = tireur
		v.temps_tireur = horloge()
		if v.camp == Vaisseau.JOUEUR:
			rendre_hostile(tireur)
		v.encaisser(x[1], _arme_de(tireur, x[2]), v._corps.to_global(x[3]), v._corps.global_basis.orthonormalized() * x[4].limit_length(3.0), x[5])

# ------------------------------------------------------------------ pannes visibles
func _envoyer_organes() -> void:
	for n: int in _a_nous:
		var a: ANous = _a_nous[n]
		if not is_instance_valid(a.v):
			continue
		var d := a.v.armature.ecrire()
		var f: Array = []
		for o in a.v.armature.organes:
			if o.feu > 0.0:
				f.append(o.cle)
		if d != a.organes or f != a.feux:
			a.organes = d
			a.feux = f
			_organes.rpc(n, d, f)

@rpc("any_peer", "reliable")
func _organes(n: int, d: Dictionary, feux: Array) -> void:
	var j := _qui()
	if j == null or not j.navires.has(n):
		return
	var t: Jumeau = j.navires[n]
	t.organes = d
	t.feux = feux
	if is_instance_valid(t.noeud):
		_poser_organes(t)

func _poser_organes(t: Jumeau) -> void:
	t.noeud.montrer_organes(t.organes, t.feux)

# ------------------------------------------------------------------ minerai et butin
var _blocs: Array = []            ## blocs que l'on vient de semer
var _suivant_bloc := 1
var _blocs_pris := {}             ## chez l'hôte : déjà attribués
var _stocks := {}                 ## astéroïde -> minerai restant, s'il a baissé
var _roches := {}                 ## à envoyer
var _deplaces := {}               ## blocs tirés au harpon

func semer(pos: Vector3, id: String, n: int, vit: Vector3) -> String:
	var u := "%d:%d" % [multiplayer.get_unique_id(), _suivant_bloc]
	_suivant_bloc += 1
	_blocs.append([u, pos, vit, id, n])
	return u

@rpc("any_peer", "reliable")
func _blocs_semes(l: Array) -> void:
	if _qui() == null or monde == null:
		return
	for b in l.slice(0, 80):
		if b is Array and b.size() == 5 and b[0] is String and b[1] is Vector3 and b[2] is Vector3 and b[1].is_finite() and b[2].is_finite() and Profil.ressources().has(b[3]) and b[4] is int:
			monde.recolte.poser(b[1], b[3], clampi(b[4], 1, 200), b[2], b[0])

## Notre bras tient ce bloc : est-il encore à prendre ?
func demander_bloc(u: String) -> void:
	if not actif(): # la partie est finie, on joue seul : il est à nous
		if monde:
			monde.recolte.recevoir(u, true)
	elif hote:
		_attribuer(u, multiplayer.get_unique_id())
	else:
		_demande_bloc.rpc_id(HOTE, u)

@rpc("any_peer", "reliable")
func _demande_bloc(u: String) -> void:
	if hote and _qui():
		_attribuer(u, multiplayer.get_remote_sender_id())

func _attribuer(u: String, p: int) -> void:
	if not _blocs_pris.has(u):
		_blocs_pris[u] = p
		if _blocs_pris.size() > 4000:
			_blocs_pris.erase(_blocs_pris.keys()[0])
	_bloc_donne.rpc(u, _blocs_pris[u])
	_donner(u, _blocs_pris[u])

@rpc("authority", "reliable")
func _bloc_donne(u: String, p: int) -> void:
	_donner(u, p)

func _donner(u: String, p: int) -> void:
	if monde:
		monde.recolte.recevoir(u, p == multiplayer.get_unique_id())

func bloc_deplace(b: Dictionary) -> void:
	if b.has("uid"):
		_deplaces[b.uid] = [b.uid, b.pos, b.vit]

@rpc("any_peer", "unreliable", "call_remote", 2)
func _blocs_bouges(l: Array) -> void:
	if _qui() and monde:
		for b in l.slice(0, 40):
			if b is Array and b.size() == 3 and b[1] is Vector3 and b[2] is Vector3 and b[1].is_finite() and b[2].is_finite():
				monde.recolte.deplacer(str(b[0]), b[1], b[2])

## Un astéroïde s'use : les autres le voient baisser aussi.
func roche_usee(id: int, reste: float) -> void:
	_stocks[id] = reste
	_roches[id] = reste

@rpc("any_peer", "reliable")
func _roches_usees(d: Dictionary) -> void:
	if _qui() == null:
		return
	for id in d:
		if id is int and d[id] is float:
			_stocks[id] = minf(float(_stocks.get(id, INF)), d[id])
			if monde and id >= 0 and id < monde.terrain.rochers.size():
				monde.terrain.rochers[id]["stock"] = _stocks[id]

func roche_vide(id: int) -> void:
	_stocks.erase(id)
	_roches.erase(id)
	_roche_finie.rpc(id)

@rpc("any_peer", "reliable")
func _roche_finie(id: int) -> void:
	if _qui() == null:
		return
	_stocks.erase(id)
	Profil.epuises[str(id)] = Profil.escales
	var o: Variant = Jeu.orbite
	if is_instance_valid(o) and o is Aventure and o.ouverte and id >= 0 and id < o.terrain.rochers.size():
		o.voir_roche_finie(id)

func epave_finie(i: int) -> void:
	_epave_decoupee.rpc(i)

@rpc("any_peer", "reliable")
func _epave_decoupee(i: int) -> void:
	var o: Variant = Jeu.orbite
	if _qui() and is_instance_valid(o) and o is Aventure and o.ouverte:
		o.recolte.oublier_epave(i)

func _vider_envois() -> void:
	_tirs = []
	_faisceaux = []
	_touches = []
	_blocs = []
	_roches = {}
	_deplaces = {}
	_a_jouer.clear()
	_stocks = {}
	_mes_armes.clear()
	_empreintes.clear()

func _envoyer_le_reste() -> void:
	if not joueurs.is_empty():
		if not _tirs.is_empty() or not _faisceaux.is_empty():
			_salve.rpc(_simule, _tirs, _faisceaux)
		if not _blocs.is_empty():
			_blocs_semes.rpc(_blocs)
		if not _touches.is_empty():
			if hote:
				_arbitrer(multiplayer.get_unique_id(), _touches)
			else:
				_signaler.rpc_id(HOTE, _touches)
		if _lent % 4 == 0:
			_envoyer_organes()
			if not _roches.is_empty():
				_roches_usees.rpc(_roches)
				_roches = {}
			if not _deplaces.is_empty():
				_blocs_bouges.rpc(_deplaces.values())
				_deplaces = {}
	else:
		_roches = {}
		_deplaces = {}
	_tirs = []
	_faisceaux = []
	_touches = []
	_blocs = []

# ------------------------------------------------------------------ monde commun
var _caravane_depart := 0.0

## Avancée du marchand, la même pour tout le monde.
func caravane() -> float:
	return _caravane_depart + Aventure.VITESSE_CARAVANE * temps_monde()

## Près d'un habitat, les joueurs ne peuvent pas se blesser.
func protege(p: Vector3) -> bool:
	if not actif():
		return false
	if rencontre.en_jeu():
		return not rencontre.combat()
	var r := reglages().rayon_protege
	if monde:
		return monde.comptoirs.any(func(c: Dictionary) -> bool: return c.pos.distance_to(p) < r)
	return _habitats().any(func(c: Vector3) -> bool: return c.distance_to(p) < r)

## Place des habitats fixes, même quand l'hôte n'est pas dans l'espace.
var _places: Array[Vector3] = []
func _habitats() -> Array[Vector3]:
	if _places.is_empty():
		var m: float = load(Aventure.SECTEUR).taille * 0.5
		for id: String in Profil.comptoirs():
			var f: DonneesComptoir = Profil.comptoirs()[id]
			if not f.mobile:
				_places.append(Vector3(f.place.x * m, 0, f.place.y * m))
	return _places

## Météo de l'instant : {genre (« eruption », « ionique » ou vide), alerte, reste}. Tirée de la graine et de l'horloge : rien à envoyer.
func meteo() -> Dictionary:
	var duree := reglages().periode_meteo
	var t := temps_monde()
	var i := floori(t / duree)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Profil.graine, i])
	var debut := i * duree + rng.randf_range(0.35, 0.75) * duree
	var eruption := rng.randf() < Aventure.PART_ERUPTION
	var r := {"genre": "", "alerte": 0.0, "reste": 0.0}
	if eruption and t >= debut and t < debut + 22.0:
		r.genre = "eruption"
		r.alerte = maxf(debut + 13.0 - t, 0.0)
		r.reste = debut + 22.0 - t
	elif not eruption and t >= debut and t < debut + 24.0:
		r.genre = "ionique"
		r.reste = debut + 24.0 - t
	return r

# ------------------------------------------------------------------ parties de la maison
## L'hôte se signale sur le réseau local ; le salon montre les parties entendues.
var trouvees := {}             ## adresse -> {pseudo, joueurs, places, vu}
var _ecoute: PacketPeerUDP
var _voix: PacketPeerUDP
var _prochaine_annonce := 0.0

func _annoncer(delta: float) -> void:
	if not hote:
		return
	_prochaine_annonce -= delta
	if _prochaine_annonce > 0.0:
		return
	_prochaine_annonce = 1.5
	if _voix == null:
		_voix = PacketPeerUDP.new()
		_voix.set_broadcast_enabled(true)
	var m := "ESCADRE|%s|%s|%d|%d|%s" % [VERSION, pseudo.replace("|", " "), joueurs.size() + 1, rencontre.mode.joueurs_max if rencontre.mode else reglages().joueurs_max, rencontre.mode.nom if rencontre.mode else ("Partie libre" if Profil.libre else "Aventure")]
	for a in ["255.255.255.255", "127.0.0.1"]:
		if _voix.set_dest_address(a, reglages().port + 1) == OK:
			_voix.put_packet(m.to_utf8_buffer())

func ecouter(oui: bool) -> void:
	trouvees.clear()
	if _ecoute:
		_ecoute.close()
		_ecoute = null
	if oui:
		_ecoute = PacketPeerUDP.new()
		if _ecoute.bind(reglages().port + 1) != OK:
			_ecoute = null

func _ecouter_annonces(_delta: float) -> void:
	if _ecoute == null:
		return
	while _ecoute.get_available_packet_count() > 0:
		var m := _ecoute.get_packet().get_string_from_utf8().split("|")
		if m.size() >= 5 and m[0] == "ESCADRE":
			var neuf := not trouvees.has(_ecoute.get_packet_ip())
			trouvees[_ecoute.get_packet_ip()] = {"version": m[1], "pseudo": _propre(m[2]), "joueurs": m[3].to_int(), "places": m[4].to_int(), "mode": m[5].left(32) if m.size() > 5 else "", "vu": horloge()}
			if neuf:
				change.emit()
	for a: String in trouvees.keys():
		if horloge() - trouvees[a].vu > 5.0:
			trouvees.erase(a)
			change.emit()
