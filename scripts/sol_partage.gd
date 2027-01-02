## Le sol à plusieurs : les joueurs posés sur la même planète se voient et partagent le même monde (accessible par Reseau.sol).
##
## - Chacun simule SES machines, SON vaisseau et SES bâtiments, et les autres en montrent un double.
## - Les ennemis vivent chez le premier arrivé, le « maître » du monde. Les autres en montrent une copie et lui signalent leurs coups.
##   Quand il s'en va, le suivant prend la main avec les ennemis tels qu'ils sont.
## - Une balle ennemie blesse chez celui qui la reçoit, pour qu'on puisse l'esquiver à son écran.
## - Le minerai, les rochers cassés, les coffres et la météo sont les mêmes pour tous.
class_name SolPartage
extends Node

class Voisin:
	var planete := ""
	var depuis := INF            ## heure de son arrivée : le premier est le maître
	var machines := {}           ## numéro -> JumeauSol
	var batiments := {}          ## numéro -> Batiment
	var decalage := INF          ## écart entre son horloge et la nôtre, trajet compris

class ANous:
	var m: Machine
	var desc := {}

enum Quoi { MACHINE, BATIMENT }
const JOUEURS_ECART := 210.0     ## on n'arrive pas les uns dans les autres

var voisins := {}                ## numéro de réseau -> Voisin
var surface: Surface             ## le monde où l'on est, ou null
var planete := ""
var depuis := INF
var accueilli := true            ## faux en attendant que le maître décrive son monde
var frappeur := 0                ## qui donne le coup en cours. 0 = nous

var _nos := {}                   ## numéro -> ANous
var _nos_batiments := {}         ## numéro -> [Batiment, vie, courant]
var _suivant := 1
var _suivant_hostile := 1
var _battement := 0
var _tirs: Array = []
var _faisceaux: Array = []
var _coups: Array = []           ## coups portés aux ennemis du maître
var _a_jouer: Array[Dictionary] = []
var _attente := 0.0
var _instantane := {}            ## ce que les autres savent déjà du terrain

# ------------------------------------------------------------------ qui est là
func moi() -> int:
	return multiplayer.get_unique_id()

func ici() -> Array:
	return voisins.keys().filter(func(p: int) -> bool: return surface != null and voisins[p].planete == planete)

## Quelqu'un d'autre est-il sur la même planète ?
func partage() -> bool:
	if surface == null:
		return false
	for p: int in voisins:
		if voisins[p].planete == planete:
			return true
	return false

func maitre() -> int:
	var qui := moi()
	var tot := depuis
	for p: int in voisins:
		var v: Voisin = voisins[p]
		if v.planete == planete and (v.depuis < tot or v.depuis == tot and p < qui):
			tot = v.depuis
			qui = p
	return qui

## Les ennemis de ce monde vivent-ils sur cet ordinateur ?
func suis_maitre() -> bool:
	return not partage() or maitre() == moi()

## Où apparaître pour ne pas arriver dans un autre joueur.
func decalage_arrivee() -> Vector3:
	if not Reseau.actif() or Profil.multi: # chacun a son propre terrain de départ
		return Vector3.ZERO
	var rang := 0
	for p: int in Reseau.joueurs:
		if p < moi():
			rang += 1
	return Vector3(sin(rang * 2.1), 0, cos(rang * 2.1)) * JOUEURS_ECART if rang > 0 else Vector3.ZERO

func _voisin(p: int) -> Voisin:
	if not voisins.has(p):
		voisins[p] = Voisin.new()
	return voisins[p]

func _celui_qui_parle() -> Voisin:
	var p := multiplayer.get_remote_sender_id()
	return _voisin(p) if Reseau.joueurs.has(p) else null

## Pareil, seulement s'il est sur notre planète.
func _voisin_ici() -> Voisin:
	var v := _celui_qui_parle()
	return v if v and surface and v.planete == planete else null

func instant(p: int) -> float:
	return Reseau._image - voisins[p].decalage - Reseau.reglages().retard if voisins.has(p) else 0.0

## Un joueur vient d'entrer dans la partie : on lui dit où l'on est.
func se_presenter(p: int) -> void:
	_presence.rpc_id(p, planete, depuis)

@rpc("any_peer", "reliable")
func _presence(id: String, quand: float) -> void:
	var v := _celui_qui_parle()
	if v == null:
		return
	var p := multiplayer.get_remote_sender_id()
	var etait_ici := surface != null and v.planete == planete
	if v.planete != id:
		_effacer_voisin(p)
	v.planete = id.left(40)
	v.depuis = quand if is_finite(quand) or id == "" else 0.0
	v.decalage = INF
	if surface == null:
		return
	if id != planete:
		if etait_ici:
			Reseau.nouvelle.emit("%s a quitté la planète" % Reseau.pseudo_de(p), Jeu.TEXTE_DOUX)
			_verifier_maitre()
		return
	if etait_ici:
		return
	Reseau.nouvelle.emit("%s est aussi sur %s" % [Reseau.pseudo_de(p), surface.planete.nom], Jeu.VERT)
	_montrer_tout_a(p)
	if maitre() == moi():
		if accueilli:
			_accueillir(p)
	elif _nos_hostiles():
		_attendre_le_maitre()

func _changer_de_monde(s: Surface) -> void:
	for p: int in voisins:
		_effacer_voisin(p)
	if is_instance_valid(surface):
		_liberer_hostiles(surface)
	surface = s
	planete = Profil.planete_id(s.planete) if s else ""
	depuis = Reseau.temps_monde() if s else INF
	_nos.clear()
	_nos_batiments.clear()
	_vider_envois()
	accueilli = true
	_presence.rpc(planete, depuis)
	if s == null:
		return
	for h in s.hostiles:
		h.n = 0
	_retenir_le_terrain()
	var autres := ici()
	if not autres.is_empty():
		Reseau.nouvelle.emit("Tu retrouves %s sur %s" % [", ".join(autres.map(Reseau.pseudo_de)), s.planete.nom], Jeu.VERT)
	if maitre() != moi():
		_attendre_le_maitre()

func _attendre_le_maitre() -> void:
	accueilli = false
	_attente = 3.0
	surface.vider_hostiles()

func _nos_hostiles() -> bool:
	return surface.hostiles.any(func(h: Hostile) -> bool: return not h.distant)

## Le maître est parti : le premier arrivé parmi ceux qui restent prend la suite.
func _verifier_maitre() -> void:
	if surface and maitre() == moi():
		_liberer_hostiles(surface)
		accueilli = true

func _liberer_hostiles(s: Surface) -> void:
	for h in s.hostiles:
		if h.distant:
			h.prendre_la_main()
		_suivant_hostile = maxi(_suivant_hostile, h.n + 1)

func oublier(p: int) -> void:
	if voisins.has(p):
		_effacer_voisin(p)
		voisins.erase(p)
		_verifier_maitre()

## La partie à plusieurs est finie : on garde le monde pour soi.
func fermer() -> void:
	for p: int in voisins:
		_effacer_voisin(p)
	voisins.clear()
	if is_instance_valid(surface):
		_liberer_hostiles(surface)
	surface = null
	planete = ""
	depuis = INF
	accueilli = true
	_nos.clear()
	_nos_batiments.clear()
	_vider_envois()

func _vider_envois() -> void:
	_tirs = []
	_faisceaux = []
	_coups = []
	_a_jouer.clear()

func _effacer_voisin(p: int) -> void:
	var v: Voisin = voisins[p]
	for t: JumeauSol in v.machines.values():
		_effacer_machine(t, false)
	for b: Variant in v.batiments.values():
		if is_instance_valid(b) and is_instance_valid(b.surface):
			b.surface.retirer_batiment_voisin(b, false)
	v.machines.clear()
	v.batiments.clear()

# ------------------------------------------------------------------ battement
func _surface_courante() -> Surface:
	if not Jeu.aventure:
		return null
	for f: DonneesSurface in Jeu.surfaces:
		var s: Variant = Jeu.surfaces[f]
		if is_instance_valid(s) and s.is_inside_tree() and s.tirs != null:
			return s
	return null

## À chaque image.
func battre(delta: float) -> void:
	var s := _surface_courante()
	if s != surface or surface != null and not is_instance_valid(surface):
		_changer_de_monde(s)
	if surface == null or not partage():
		return
	_jouer_tirs()
	if not accueilli:
		_attente -= delta
		if _attente <= 0.0:
			_attente = 3.0
			if maitre() == moi():
				accueilli = true
			else:
				_demander_accueil.rpc_id(maitre())

## Vingt fois par seconde.
func envoyer() -> void:
	if surface == null:
		return
	if not partage():
		_vider_envois()
		return
	_battement += 1
	var a := ici()
	_suivre_machines(a)
	_suivre_batiments(a)
	_construire_doubles()
	_envoyer_etats(a)
	var salve := not _tirs.is_empty() or not _faisceaux.is_empty()
	var qui := maitre()
	if salve:
		for p: int in a:
			_salve.rpc_id(p, Reseau._simule, _tirs, _faisceaux)
	if not _coups.is_empty() and qui != moi():
		_frapper_hostiles.rpc_id(qui, _coups)
	_tirs = []
	_faisceaux = []
	_coups = []
	if qui == moi():
		_suivre_hostiles(a)
		if _battement % 20 == 0:
			for p: int in a:
				_meteo.rpc_id(p, surface.ecrire_meteo())
	if _battement % 10 == 0 and accueilli:
		_comparer_le_terrain(a)

# ------------------------------------------------------------------ nos machines et notre vaisseau
func _suivre_machines(a: Array) -> void:
	var vus := {}
	for m in surface.machines:
		if not m.vivant:
			continue
		var n := numero_de(m)
		if n == 0:
			n = _suivant
			_suivant = _suivant % 60000 + 1
			var x := ANous.new()
			x.m = m
			x.desc = _decrire(m)
			_nos[n] = x
			for p: int in a:
				_machine_nee.rpc_id(p, n, x.desc)
		vus[n] = true
	for n: int in _nos.keys():
		if vus.has(n):
			continue
		var m: Variant = _nos[n].m
		var detruite: bool = is_instance_valid(m) and not m.vivant
		_nos.erase(n)
		for p: int in a:
			_machine_partie.rpc_id(p, n, detruite, dernier_tireur(m) if detruite else 0)

func numero_de(m: Machine) -> int:
	for n: int in _nos:
		if is_same(_nos[n].m, m):
			return n
	return 0

func _decrire(m: Machine) -> Dictionary:
	for x in m.arsenal: # les autres connaissent l'arme avant le premier tir
		Reseau._numero_arme(x.arme)
	if m is Porteur:
		return {"plan": var_to_bytes(Profil.plan_sol.ecrire()).compress(FileAccess.COMPRESSION_DEFLATE)}
	return {"machine": Profil.id_mecha(m.get_meta("fiche")), "armes": m.arsenal.map(func(x: ArmeSol) -> int: return Reseau._numero_arme(x.arme))}

## Cette machine a changé d'armes : les autres la refont.
func redire(m: Machine) -> void:
	var n := numero_de(m)
	if n > 0:
		_nos.erase(n)
		for p: int in ici():
			_machine_partie.rpc_id(p, n, false, 0)

func _montrer_tout_a(p: int) -> void:
	for n: int in _nos:
		_machine_nee.rpc_id(p, n, _nos[n].desc)
	for n: int in _nos_batiments:
		if is_instance_valid(_nos_batiments[n][0]):
			_batiment_ne.rpc_id(p, n, _decrire_batiment(_nos_batiments[n][0]))

@rpc("any_peer", "reliable")
func _machine_nee(n: int, desc: Dictionary) -> void:
	var v := _voisin_ici()
	if v == null or v.machines.has(n) or v.machines.size() > 40:
		return
	var t := JumeauSol.new()
	t.peer = multiplayer.get_remote_sender_id()
	t.n = n
	t.desc = desc
	v.machines[n] = t

@rpc("any_peer", "reliable")
func _machine_partie(n: int, detruite: bool, tueur: int) -> void:
	var v := _voisin_ici()
	if v == null or not v.machines.has(n):
		return
	var t: JumeauSol = v.machines[n]
	v.machines.erase(n)
	if detruite:
		var nom: String = "son vaisseau" if t.desc.has("plan") else "une machine"
		var qui := "Tu as" if tueur == moi() else ("%s a" % Reseau.pseudo_de(tueur) if Reseau.joueurs.has(tueur) else "")
		if tueur == moi() and t.desc.has("plan"):
			Reseau.victoires += 1
		Reseau.nouvelle.emit("%s a perdu %s" % [Reseau.pseudo_de(t.peer), nom] if qui == "" else "%s détruit %s de %s" % [qui, "le vaisseau" if t.desc.has("plan") else "une machine", Reseau.pseudo_de(t.peer)], Jeu.ACCENT)
	_effacer_machine(t, detruite)

func _effacer_machine(t: JumeauSol, detruite: bool) -> void:
	for d in t.drones:
		if is_instance_valid(d):
			d.queue_free()
	t.drones.clear()
	if is_instance_valid(t.machine) and is_instance_valid(t.machine.convoi):
		(t.machine.convoi as Surface).retirer_visiteur(t.machine, detruite)
	t.machine = null

func _construire_doubles() -> void:
	for p: int in voisins:
		if voisins[p].planete != planete:
			continue
		for t: JumeauSol in voisins[p].machines.values():
			if is_instance_valid(t.machine) or t.dernier() == null:
				continue
			if t.desc.has("plan"):
				if t.fiche == null:
					t.fiche = Reseau._fiche_de(t.desc)
				if t.fiche == null:
					continue
			surface.ajouter_visiteur(t)
			return # un seul par battement : fabriquer un géant prend du temps

func _envoyer_etats(a: Array) -> void:
	var f := StreamPeerBuffer.new()
	f.put_double(Reseau._simule)
	var nb := 0
	for n: int in _nos:
		var m: Variant = _nos[n].m
		if not is_instance_valid(m):
			continue
		Jumeau.ecrire(f, n, m.etat_partage())
		nb += 1
		if f.get_size() > 1050: # un paquet reste sous la taille que toutes les box laissent passer
			for p: int in a:
				_etats.rpc_id(p, f.data_array)
			f = StreamPeerBuffer.new()
			f.put_double(Reseau._simule)
			nb = 0
	if nb > 0:
		for p: int in a:
			_etats.rpc_id(p, f.data_array)

@rpc("any_peer", "unreliable_ordered", "call_remote", 1)
func _etats(o: PackedByteArray) -> void:
	var v := _voisin_ici()
	if v == null or o.size() < 58:
		return
	var f := StreamPeerBuffer.new()
	f.data_array = o
	var t := f.get_double()
	_regler_horloge(v, t)
	while f.get_available_bytes() > 0:
		var r := Jumeau.dechiffrer(f, t)
		if r.is_empty():
			return
		if v.machines.has(r[0]):
			v.machines[r[0]].recevoir(r[1])

func _regler_horloge(v: Voisin, t: float) -> void:
	var ecart := Reseau._image - t
	v.decalage = ecart if ecart < v.decalage else lerpf(v.decalage, ecart, 0.02)

# ------------------------------------------------------------------ bâtiments
func _decrire_batiment(b: Batiment) -> Dictionary:
	if b.fiche.arme:
		Reseau._numero_arme(b.fiche.arme)
	return {"id": b.fiche.resource_path.get_file().get_basename(), "pos": b._sol, "angle": b.rotation.y, "vie": b.coque / b.fiche.coque, "dome": _part_du_dome(b), "courant": b.alimente,
		"g": surface.relief.gisements.find(b.gisement) if not b.gisement.is_empty() else -1, "neuf": not b.en_service()}

## Ce qui reste du bouclier d'un dôme, de 0 (tombé) à 1.
static func _part_du_dome(b: Batiment) -> float:
	return b.bouclier / b.fiche.bouclier if b.dome_leve() else 0.0

func _suivre_batiments(a: Array) -> void:
	var vus := {}
	for b in surface.batiments:
		var n := 0
		for k: int in _nos_batiments:
			if is_same(_nos_batiments[k][0], b):
				n = k
		if n == 0:
			n = _suivant
			_suivant = _suivant % 60000 + 1
			_nos_batiments[n] = [b, b.coque / b.fiche.coque, b.alimente, _part_du_dome(b)]
			for p: int in a:
				_batiment_ne.rpc_id(p, n, _decrire_batiment(b))
		vus[n] = true
	for n: int in _nos_batiments.keys():
		if not vus.has(n):
			_nos_batiments.erase(n)
			for p: int in a:
				_batiment_parti.rpc_id(p, n)
	if _battement % 10 != 0:
		return
	var l := []
	for n: int in _nos_batiments:
		var x: Array = _nos_batiments[n]
		var vie: float = x[0].coque / x[0].fiche.coque
		var dome := _part_du_dome(x[0])
		if absf(vie - x[1]) > 0.01 or x[0].alimente != x[2] or absf(dome - x[3]) > 0.02 or (dome > 0.0) != (x[3] > 0.0):
			x[1] = vie
			x[2] = x[0].alimente
			x[3] = dome
			l.append([n, vie, x[2], dome])
	if not l.is_empty():
		for p: int in a:
			_batiments_changes.rpc_id(p, l)

@rpc("any_peer", "reliable")
func _batiment_ne(n: int, d: Dictionary) -> void:
	var v := _voisin_ici()
	if v == null or v.batiments.has(n) or v.batiments.size() > 150 or not d.get("pos") is Vector3 or not d.pos.is_finite():
		return
	var id := str(d.get("id", "")).get_file()
	if ResourceLoader.exists(Colonie.DOSSIER_BATIMENTS + id + ".tres"):
		v.batiments[n] = surface.ajouter_batiment_voisin(Colonie.fiche_batiment(id), d, multiplayer.get_remote_sender_id(), n)

@rpc("any_peer", "reliable")
func _batiment_parti(n: int) -> void:
	var v := _voisin_ici()
	if v and v.batiments.has(n):
		surface.retirer_batiment_voisin(v.batiments[n], true)
		v.batiments.erase(n)

@rpc("any_peer", "reliable")
func _batiments_changes(l: Array) -> void:
	var v := _voisin_ici()
	if v == null:
		return
	for x in l:
		if x is Array and x.size() == 4 and v.batiments.has(x[0]) and is_finite(float(x[3])):
			var b: Batiment = v.batiments[x[0]]
			b.coque = clampf(float(x[1]), 0.01, 1.0) * b.fiche.coque
			b.alimente = bool(x[2])
			b.recevoir_dome(float(x[3]))

# ------------------------------------------------------------------ ennemis
func _decrire_hostile(h: Hostile) -> Array:
	return [h.n, h.fiche.resource_path.get_file().get_basename(), h.position, h.camp, h.meute, h.lieu, h.coque]

func _suivre_hostiles(a: Array) -> void:
	var nes := []
	for h in surface.hostiles:
		if h.n == 0:
			h.n = _suivant_hostile
			_suivant_hostile += 1
			nes.append(_decrire_hostile(h))
	if not nes.is_empty():
		for p: int in a:
			_hostiles_nes.rpc_id(p, nes)
	if _battement % 2 != 0:
		return
	var f := StreamPeerBuffer.new()
	var rare := _battement % 20 == 0
	for h in surface.hostiles:
		if h._dort and not rare: # une bête endormie ne bouge pas
			continue
		if f.get_size() == 0:
			f.put_double(Reseau._simule)
		h.ecrire(f)
		if f.get_size() > 1050:
			for p: int in a:
				_places_hostiles.rpc_id(p, f.data_array)
			f = StreamPeerBuffer.new()
	if f.get_size() > 0:
		for p: int in a:
			_places_hostiles.rpc_id(p, f.data_array)

func _hostile(n: int) -> Hostile:
	for h in surface.hostiles:
		if h.n == n:
			return h
	return null

func _du_maitre() -> bool:
	return _voisin_ici() != null and multiplayer.get_remote_sender_id() == maitre()

@rpc("any_peer", "reliable")
func _hostiles_nes(l: Array) -> void:
	if _du_maitre() and accueilli:
		for x in l:
			_copier_hostile(x)

func _copier_hostile(x: Variant) -> void:
	if not (x is Array and x.size() == 7 and x[0] is int and x[2] is Vector3 and x[2].is_finite()) or surface.hostiles.size() > 200 or _hostile(x[0]):
		return
	var id := str(x[1]).get_file()
	if not ResourceLoader.exists(Surface.DOSSIER_HOSTILES + id + ".tres"):
		return
	var h := surface._ajouter_hostile(id, x[2], int(x[3]))
	h.distant = true
	h.n = x[0]
	h.meute = int(x[4])
	h.lieu = int(x[5])
	h.coque = float(x[6])
	h.position = x[2]
	h.rejoindre(x[2], Vector3.ZERO, h.cap)

@rpc("any_peer", "unreliable_ordered", "call_remote", 3)
func _places_hostiles(o: PackedByteArray) -> void:
	if not _du_maitre() or not accueilli or o.size() < 8:
		return
	var f := StreamPeerBuffer.new()
	f.data_array = o
	f.get_double()
	while f.get_available_bytes() >= Hostile.OCTETS:
		var h := _hostile(f.get_u16())
		var pos := Vector3(f.get_float(), f.get_float(), f.get_float())
		var vit := Vector3(f.get_half(), f.get_half(), f.get_half())
		var cap := f.get_half()
		var vie := f.get_u8() / 255.0
		var etat := f.get_u8()
		if h and h.distant and pos.is_finite() and vit.is_finite() and is_finite(cap):
			h.rejoindre(pos, vit, cap)
			h.coque = vie * h.fiche.coque
			h.lire_etat(etat)

## Un ennemi du maître a pris un coup de notre part.
func frapper_hostile(h: Hostile, d: float, arme: DonneesArme, ou: Vector3) -> void:
	if d > 0.0 and _coups.size() < 300:
		_coups.append([h.n, d, Reseau._numero_arme(arme), ou])

@rpc("any_peer", "reliable")
func _frapper_hostiles(l: Array) -> void:
	if _voisin_ici() == null or maitre() != moi():
		return
	var p := multiplayer.get_remote_sender_id()
	for x in l.slice(0, 320):
		if not (x is Array and x.size() == 4 and x[0] is int and x[1] is float and x[2] is int and x[3] is Vector3 and x[3].is_finite()):
			continue
		var h := _hostile(x[0])
		var arme: DonneesArme = Reseau._arme_de(p, x[2])
		if h == null or arme == null or not is_finite(x[1]) or x[1] <= 0.0:
			continue
		frappeur = p
		h.encaisser(minf(x[1], maxf(arme.degats, 1.0) * 60.0), arme, x[3])
		frappeur = 0

## Il est mort chez nous, son maître : tout le monde l'apprend, et sait à qui revient la prime.
func hostile_mort(h: Hostile) -> void:
	if h.n > 0 and partage():
		for p: int in ici():
			_hostile_mort.rpc_id(p, h.n, h.dernier if h.dernier != 0 else moi())

@rpc("any_peer", "reliable")
func _hostile_mort(n: int, tueur: int) -> void:
	if not _du_maitre():
		return
	var h := _hostile(n)
	if h and tueur < 0: # il est reparti, tout simplement
		surface.hostiles.erase(h)
		h.vivant = false
		h.queue_free()
	elif h:
		h.dernier = 0 if tueur == moi() else tueur
		h._mourir()

## Des pillards attaquent notre base, mais les ennemis vivent chez un autre : on lui demande de les envoyer.
func demander_attaque(n: int, base: bool, la: Vector3) -> void:
	_attaque.rpc_id(maitre(), n, base, la)

@rpc("any_peer", "reliable")
func _attaque(n: int, base: bool, la: Vector3) -> void:
	if _voisin_ici() and maitre() == moi() and la.is_finite() and surface.hostiles.size() < 90:
		surface.lancer_motards(clampi(n, 1, 8), base, la)

# ------------------------------------------------------------------ blessures d'une machine ou d'un bâtiment d'un autre
## Morsure ou explosion, vue par le maître, sur ce qui appartient à un autre.
func blesser_voisin(peer: int, n: int, quoi: Quoi, d: float, ou: Vector3) -> void:
	if d > 0.0 and maitre() == moi() and voisins.has(peer):
		_blesser.rpc_id(peer, n, quoi, d, ou)

@rpc("any_peer", "reliable")
func _blesser(n: int, quoi: int, d: float, ou: Vector3) -> void:
	if not _du_maitre() or not is_finite(d) or not ou.is_finite() or d <= 0.0:
		return
	if quoi == Quoi.BATIMENT:
		if _nos_batiments.has(n) and is_instance_valid(_nos_batiments[n][0]):
			_nos_batiments[n][0].blesser(minf(d, 400.0))
	elif _nos.has(n) and is_instance_valid(_nos[n].m):
		_nos[n].m.blesser(minf(d, 400.0), ou)

# entre joueurs
## Peut-on blesser la machine de ce joueur ?
func attaquable(m: Machine) -> bool:
	if m.jumeau == null or not m.vivant or not m.visible or not Reseau.reglages().pvp or Reseau.allie(m.jumeau.peer):
		return false
	var e := m.jumeau.dernier()
	return e != null and e.drapeaux & Jumeau.Drapeau.INTOUCHABLE == 0 and surface.poste_habite(m.position) == null

## Peut-on abîmer cette base ? Celle d'un allié, jamais.
func attaquable_bati(b: Batiment) -> bool:
	return b.voisin != 0 and b.en_service() and Reseau.reglages().pvp and not Reseau.allie(b.voisin) and Reseau.joueurs.has(b.voisin)

var _reproche := -99.0

## Un de nos tirs touche le bâtiment ou le dôme d'un autre joueur. Une balle perdue de nos défenses ne compte pas : il faut l'avoir voulu,
## ou être déjà en guerre avec lui.
func frapper_batiment(b: Batiment, d: float, arme: DonneesArme, ou: Vector3, dome: bool, voulu: bool) -> void:
	if d <= 0.0 or not attaquable_bati(b) or not voulu and not surface.joueur_hostile(b.voisin):
		return
	Reseau.rendre_hostile(b.voisin)
	surface.touche_confirmee = 0.18
	if not dome:
		b._eclat = 0.6
		surface.effets.etincelles(ou, Color("f5ad38"), 5, 50.0)
	_frapper_batiment.rpc_id(b.voisin, b.n_voisin, d, Reseau._numero_arme(arme), ou, dome)

@rpc("any_peer", "reliable")
func _frapper_batiment(n: int, d: float, i: int, ou: Vector3, dome: bool) -> void:
	var p := multiplayer.get_remote_sender_id()
	var arme: DonneesArme = Reseau._arme_de(p, i)
	if _voisin_ici() == null or arme == null or not Reseau.reglages().pvp or Reseau.allie(p) or not _nos_batiments.has(n) or not is_finite(d) or d <= 0.0 or not ou.is_finite():
		return
	var b: Variant = _nos_batiments[n][0]
	if not is_instance_valid(b) or not b.en_service():
		return
	Reseau.rendre_hostile(p)
	if Reseau.horloge() > _reproche:
		_reproche = Reseau.horloge() + 20.0
		Reseau.nouvelle.emit("%s attaque ta base !" % Reseau.pseudo_de(p), Jeu.ENNEMI)
		Sons.jouer("alerte", 0.6)
	d = minf(d, maxf(arme.degats, 1.0) * maxf(arme.contre_bouclier, 1.0) * 60.0)
	if dome:
		if b._dome:
			b._dome.frapper(ou)
			b.absorber(d, ou)
	else:
		b.blesser(d * arme.contre_coque * arme.contre_batiment)

## Une de nos bombes a explosé ici : les autres creusent le même trou et sentent le même souffle.
func deflagration(p: Vector3, arme: DonneesArme, r: float) -> void:
	if partage():
		for q: int in ici():
			_deflagration.rpc_id(q, p, Reseau._numero_arme(arme), r)

@rpc("any_peer", "reliable")
func _deflagration(p: Vector3, i: int, r: float) -> void:
	var de := multiplayer.get_remote_sender_id()
	var arme: DonneesArme = Reseau._arme_de(de, i)
	if _voisin_ici() == null or arme == null or not p.is_finite() or not is_finite(r) or absf(r) > arme.cratere + 1.0:
		return
	surface.deflagrer(p, arme, r, de)

# ce qui arrive à un missile ou à une bombe en vol, et les leurres
func missile_change(t: Projectiles.Tir, quoi: int) -> void:
	if t.n > 0 and partage():
		for p: int in ici():
			_missile.rpc_id(p, t.fantome if t.fantome else moi(), t.n, quoi)

@rpc("any_peer", "reliable")
func _missile(tireur: int, n: int, quoi: int) -> void:
	if _voisin_ici() == null or surface.tirs == null:
		return
	var de := multiplayer.get_remote_sender_id()
	for t in surface.tirs.tirs:
		if t.n != n or t.camp != 0 or t.fantome != (0 if tireur == moi() else tireur):
			continue
		if quoi == Reseau.Missile.ABATTU:
			surface.tirs.abattre(t)
		elif de == tireur: # perdu, ou trompé : c'est lui qui en décide
			surface.tirs.perdre(t)

func leurres_partis(m: Machine, genre: int) -> void:
	if partage() and numero_de(m) > 0:
		for p: int in ici():
			_leurres.rpc_id(p, numero_de(m), genre)

@rpc("any_peer", "reliable")
func _leurres(n: int, genre: int) -> void:
	var v := _voisin_ici()
	if v == null or not genre in [0, 1] or not v.machines.has(n) or surface.tirs == null or surface.tirs.leurres.actifs.size() > 200:
		return
	var m: Variant = v.machines[n].machine
	if is_instance_valid(m) and m.vivant:
		surface.tirs.leurres.lacher(m, genre, m.position, m.vitesse_reelle(), -m.avant(), m.demi_large)

func frapper(m: Machine, d: float, arme: DonneesArme, ou: Vector3) -> void:
	if d <= 0.0 or not attaquable(m):
		return
	Reseau.rendre_hostile(m.jumeau.peer)
	surface.touche_confirmee = 0.18
	surface.effets.etincelles(ou, Color("f5ad38"), 3, 50.0)
	_frapper.rpc_id(m.jumeau.peer, m.jumeau.n, d, Reseau._numero_arme(arme), ou)

@rpc("any_peer", "reliable")
func _frapper(n: int, d: float, i: int, ou: Vector3) -> void:
	var p := multiplayer.get_remote_sender_id()
	var arme: DonneesArme = Reseau._arme_de(p, i)
	if _voisin_ici() == null or arme == null or not Reseau.reglages().pvp or Reseau.allie(p) or not _nos.has(n) or not is_finite(d) or d <= 0.0 or not ou.is_finite():
		return
	var m: Variant = _nos[n].m
	if not is_instance_valid(m) or not m.vivant or surface.en_transit or surface.poste_habite(m.position):
		return
	Reseau.rendre_hostile(p)
	m.set_meta("tireur", [p, Reseau.horloge()])
	d = minf(d, maxf(arme.degats, 1.0) * 60.0) * Reseau.reglages().degats_joueurs * TirsSol.contre(m, arme)
	if m is Porteur:
		m.abattre(d, ou)
	else:
		m.blesser(d, ou)

## Le joueur qui vient de toucher cette machine, s'il y en a un.
func dernier_tireur(m: Machine) -> int:
	var t: Array = m.get_meta("tireur", [0, -INF])
	return t[0] if t[1] > Reseau.horloge() - 15.0 else 0

# ------------------------------------------------------------------ tirs
func _reference(n: Variant) -> Array:
	if not is_instance_valid(n):
		return []
	if n is Hostile:
		return [0, n.n]
	if n is Batiment:
		return [-n.voisin, n.n_voisin] if n.voisin else []
	if n is Machine:
		return [n.jumeau.peer, n.jumeau.n] if n.jumeau else [moi(), numero_de(n)]
	return []

func _designe(r: Variant) -> Node3D:
	if not (r is Array and r.size() == 2 and r[0] is int and r[1] is int):
		return null
	if r[0] == 0:
		return _hostile(r[1])
	if r[0] < 0: # un bâtiment
		var b: Variant = null
		if r[0] == -moi():
			b = _nos_batiments[r[1]][0] if _nos_batiments.has(r[1]) else null
		elif voisins.has(-r[0]):
			b = voisins[-r[0]].batiments.get(r[1])
		return b if is_instance_valid(b) else null
	if r[0] == moi():
		return _nos[r[1]].m if _nos.has(r[1]) and is_instance_valid(_nos[r[1]].m) else null
	var t: Variant = voisins[r[0]].machines.get(r[1]) if voisins.has(r[0]) else null
	return t.machine if t and is_instance_valid(t.machine) else null

func tir_parti(a: DonneesArme, pos: Vector3, dir: Vector3, vit: Vector3, camp: int, cible: Variant, numero := 0) -> void:
	if partage() and _tirs.size() < 100:
		_tirs.append([Reseau._numero_arme(a), pos, dir.normalized(), vit, camp, _reference(cible), numero])

## Rayon (0), éclair (1), gros laser qui brûle (2) ou qui se charge (3).
func faisceau_parti(genre: int, a: Vector3, b: Vector3, couleur: Color, epaisseur: float, force: float, son: String) -> void:
	if not partage() or _faisceaux.size() > 70:
		return
	if genre >= 2: # une seule image par envoi suffit, la dernière
		for i in _faisceaux.size():
			if _faisceaux[i][0] >= 2 and _faisceaux[i][6] == son:
				_faisceaux[i] = [genre, a, b, couleur, epaisseur, force, son]
				return
	_faisceaux.append([genre, a, b, couleur, epaisseur, force, son])

@rpc("any_peer", "unreliable", "call_remote", 2)
func _salve(t: float, tirs: Array, faisceaux: Array) -> void:
	if _voisin_ici() and _a_jouer.size() < 200 and tirs.size() <= 110 and faisceaux.size() <= 80:
		_a_jouer.append({"peer": multiplayer.get_remote_sender_id(), "t": t, "tirs": tirs, "faisceaux": faisceaux})

## Montre les tirs des autres au même instant que leurs machines.
func _jouer_tirs() -> void:
	for i in range(_a_jouer.size() - 1, -1, -1):
		var s := _a_jouer[i]
		if voisins.has(s.peer) and voisins[s.peer].decalage < INF and instant(s.peer) < s.t:
			continue
		_a_jouer.remove_at(i)
		if not Reseau.joueurs.has(s.peer):
			continue
		for x in s.tirs:
			if not (x is Array and x.size() == 7 and x[6] is int and x[1] is Vector3 and x[2] is Vector3 and x[3] is Vector3 and x[1].is_finite() and x[2].is_normalized() and x[3].is_finite() and x[4] is int):
				continue
			var arme: DonneesArme = Reseau.joueurs[s.peer].armes.get(x[0])
			if arme:
				surface.tirs.montrer_sol(arme, x[1], x[2], x[3], clampi(x[4], 0, 1), _designe(x[5]), s.peer, s.peer == maitre(), x[6])
				Sons.jouer_ici(arme.son, x[1], 0.45)
		for x in s.faisceaux:
			if not (x is Array and x.size() == 7 and x[0] is int and x[1] is Vector3 and x[2] is Vector3 and x[3] is Color and x[1].is_finite() and x[2].is_finite() and x[6] is String):
				continue
			var gros := clampf(float(x[4]), 0.2, 30.0)
			match x[0]:
				0: surface.effets.rayon(x[1], x[2], x[3], gros, clampf(float(x[5]), 0.03, 1.0))
				1: surface.effets.arc(x[1], x[2], x[3], gros)
				2: surface.effets.tenir_rayon("%d:%s" % [s.peer, x[6].left(30)], x[1], x[2], x[3], gros, clampf(float(x[5]), 0.05, 1.0))
				3: surface.effets.charger_rayon(x[1], x[3], gros, clampf(float(x[5]), 0.0, 1.0))
			if x[0] < 2 and x[6] != "":
				Sons.jouer_ici(x[6], x[1], 0.45)

# ------------------------------------------------------------------ terrain : minerai, rochers, coffres, météo
func _retenir_le_terrain() -> void:
	var r := surface.relief
	_instantane = {"stock": r.gisements.map(func(g: Dictionary) -> float: return g.stock), "vu": r.gisements.map(func(g: Dictionary) -> bool: return g.vu),
		"caches": r.caches.map(func(c: Dictionary) -> bool: return c.pleine), "coffres": _coffres(), "rochers": {}}
	for i in r._rochers.size():
		if r._rochers[i].vie <= 0.0:
			_instantane.rochers[i] = true

func _coffres() -> Dictionary:
	var d := {}
	for i in surface.postes.size():
		for c in surface.postes[i].cachettes:
			if c.vide:
				d[Vector2i(i, c.numero)] = true
	return d

## Ce qui a changé chez nous depuis la dernière fois part chez les autres.
func _comparer_le_terrain(a: Array) -> void:
	var r := surface.relief
	var d := {}
	var mines := {}
	var vus := []
	for i in r.gisements.size():
		var g := r.gisements[i]
		var pris: float = _instantane.stock[i] - g.stock
		if absf(pris) > 0.5 or pris > 0.0 and g.stock <= 0.0:
			mines[i] = pris
			_instantane.stock[i] = g.stock
		if g.vu and not _instantane.vu[i]:
			vus.append(i)
			_instantane.vu[i] = true
	var caches := []
	for i in r.caches.size():
		if not r.caches[i].pleine and _instantane.caches[i]:
			caches.append(i)
			_instantane.caches[i] = false
	var casses := []
	for i in r._rochers.size():
		if r._rochers[i].vie <= 0.0 and not _instantane.rochers.has(i):
			casses.append(i)
			_instantane.rochers[i] = true
	var coffres := []
	for k: Vector2i in _coffres():
		if not _instantane.coffres.has(k):
			coffres.append(k)
			_instantane.coffres[k] = true
	for x in [["mines", mines], ["vus", vus], ["caches", caches], ["rochers", casses], ["coffres", coffres]]:
		if not x[1].is_empty():
			d[x[0]] = x[1]
	if not d.is_empty():
		for p: int in a:
			_terrain.rpc_id(p, d)

@rpc("any_peer", "reliable")
func _terrain(d: Dictionary) -> void:
	if _voisin_ici():
		_appliquer(d)

func _appliquer(d: Dictionary) -> void:
	var r := surface.relief
	var mines: Variant = d.get("mines", {})
	for i in mines if mines is Dictionary else {}:
		if i is int and i >= 0 and i < r.gisements.size() and (mines[i] is float) and is_finite(mines[i]):
			surface.regler_gisement(i, r.gisements[i].stock - mines[i])
			_instantane.stock[i] = r.gisements[i].stock
	for i in _numeros(d.get("vus"), r.gisements.size()):
		surface.voir_gisement(i)
		_instantane.vu[i] = true
	for i in _numeros(d.get("caches"), r.caches.size()):
		r.caches[i].pleine = false
		_instantane.caches[i] = false
	for i in _numeros(d.get("rochers"), r._rochers.size()):
		if r._rochers[i].vie > 0.0:
			surface.casser_rocher(i)
		_instantane.rochers[i] = true
	var coffres: Variant = d.get("coffres", [])
	for k in coffres if coffres is Array else []:
		if k is Vector2i and k.x >= 0 and k.x < surface.postes.size():
			surface.postes[k.x].coffre_vide(k.y)
			_instantane.coffres[k] = true

func _numeros(l: Variant, n: int) -> Array:
	return l.filter(func(i: Variant) -> bool: return i is int and i >= 0 and i < n) if l is Array else []

## Le maître décrit son monde à celui qui arrive.
func _accueillir(p: int) -> void:
	for h in surface.hostiles:
		if h.n == 0:
			h.n = _suivant_hostile
			_suivant_hostile += 1
	var autres := ici().filter(func(q: int) -> bool: return q != p)
	for q: int in autres: # ceux qui étaient déjà là apprennent aussi les derniers nés
		_hostiles_nes.rpc_id(q, surface.hostiles.map(_decrire_hostile))
	var r := surface.relief
	var pleins := range(r.caches.size()).filter(func(i: int) -> bool: return not r.caches[i].pleine)
	var casses := range(r._rochers.size()).filter(func(i: int) -> bool: return r._rochers[i].vie <= 0.0)
	var vus := range(r.gisements.size()).filter(func(i: int) -> bool: return r.gisements[i].vu)
	_accueil.rpc_id(p, {"hostiles": surface.hostiles.map(_decrire_hostile), "stocks": PackedFloat32Array(r.gisements.map(func(g: Dictionary) -> float: return g.stock)),
		"vus": vus, "caches": pleins, "rochers": casses, "coffres": _coffres().keys(), "crateres": surface.relief.crateres, "meteo": surface.ecrire_meteo()})

@rpc("any_peer", "reliable")
func _demander_accueil() -> void:
	if _voisin_ici() and maitre() == moi() and accueilli:
		_accueillir(multiplayer.get_remote_sender_id())

@rpc("any_peer", "reliable")
func _accueil(d: Dictionary) -> void:
	if not _du_maitre() or accueilli:
		return
	accueilli = true
	surface.vider_hostiles()
	var l: Variant = d.get("hostiles", [])
	for x in l if l is Array else []:
		_copier_hostile(x)
	surface.recompter_les_camps()
	if d.get("crateres") is PackedFloat32Array:
		surface.relief.etranger = true
		surface.relief.refaire_crateres(d.crateres)
	var stocks: Variant = d.get("stocks")
	if stocks is PackedFloat32Array and stocks.size() == surface.relief.gisements.size():
		for i in stocks.size():
			surface.regler_gisement(i, stocks[i])
	_appliquer(d)
	_retenir_le_terrain()
	surface.lire_meteo(d.get("meteo"))

@rpc("any_peer", "unreliable")
func _meteo(l: Array) -> void:
	if _du_maitre():
		surface.lire_meteo(l)

func seisme() -> void:
	if partage() and maitre() == moi():
		for p: int in ici():
			_seisme.rpc_id(p)

@rpc("any_peer", "reliable")
func _seisme() -> void:
	if _du_maitre():
		surface.trembler()
