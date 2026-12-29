## Les touches du jeu, que le joueur peut changer (menu Options). Accessible partout sous le nom « Touches ».
## Pour ajouter une action : une ligne dans ACTIONS, puis Touches.action(e, ...) ou Touches.tenue("...") là où elle sert.
extends Node

signal change

const FICHIER := "user://touches.cfg"
## Où une action sert. Deux actions qui ne servent jamais au même moment peuvent partager une touche.
enum { ESPACE = 1, VAISSEAU_AU_SOL = 2, MACHINE = 4, ENSEMBLE = 8 }
const VOL := ESPACE | VAISSEAU_AU_SOL
const CONDUITE := VOL | MACHINE
const PARTOUT := CONDUITE | ENSEMBLE

const GROUPES := ["Piloter", "Combattre", "Armes", "Voyager", "Ensemble", "Général"]
## Une souris se note en négatif : -1 clic gauche, -2 clic droit, -3 clic molette, -4 et -5 molette, -8 et -9 boutons du côté.
## Les touches sont celles d'un clavier anglais, à la même place : W est le Z d'un clavier français, Q le A.
const ACTIONS := {
	"avancer": [0, "Avancer", PARTOUT, [KEY_W, -2]],
	"reculer": [0, "Freiner, reculer", PARTOUT, [KEY_S, 0]],
	"frein": [0, "Arrêt d'urgence (ou reculer deux fois)", CONDUITE, [KEY_J, -9]],
	"gauche": [0, "Aller à gauche", PARTOUT, [KEY_A, 0]],
	"droite": [0, "Aller à droite", PARTOUT, [KEY_D, 0]],
	"monter": [0, "Vaisseau, giravion : monter", VOL, [KEY_SPACE, 0]],
	"plonger": [0, "Vaisseau, giravion : descendre", VOL, [KEY_CTRL, 0]],
	"turbo": [0, "Turbo, ou capacité", PARTOUT, [KEY_E, 0]],
	"sauter": [0, "Mécha : sauter. Speeder : turbo", MACHINE, [KEY_SPACE, 0]],
	"regarder": [0, "Regarder autour", CONDUITE, [KEY_C, 0]],
	"vue": [0, "Vue d'ensemble, ou conduire", PARTOUT, [KEY_V, 0]],
	"ordres": [1, "Roue d'ordres (garder enfoncé)", CONDUITE, [-3, KEY_SHIFT]],
	"tirer": [1, "Tirer, utiliser l'outil", CONDUITE, [-1, 0]],
	"suivante": [1, "Arme suivante", CONDUITE, [-5, 0]],
	"precedente": [1, "Arme précédente", CONDUITE, [-4, 0]],
	"leurres": [1, "Leurres contre la chaleur", VOL, [KEY_Q, 0]],
	"paillettes": [1, "Paillettes contre les radars", VOL, [KEY_Z, 0]],
	"cibler": [1, "Verrouiller la cible visée", CONDUITE, [KEY_Y, 0]],
	"radar": [1, "Radar allumé, ou écoute silencieuse", VOL, [KEY_O, 0]],
	"impulsion": [1, "Impulsion de sonar", CONDUITE, [KEY_U, 0]],
	"furtif": [1, "Mode furtif", ESPACE, [KEY_X, 0]],
	"drones": [1, "Drones", PARTOUT, [KEY_T, 0]],
	"ping": [1, "Ping aux alliés (garder enfoncé : la roue)", ESPACE, [KEY_N, -8]],
	"reparer": [1, "Réparer", PARTOUT, [KEY_H, 0]],
	"arme_1": [2, "Arme ou outil 1", PARTOUT, [KEY_1, KEY_KP_1]],
	"arme_2": [2, "Arme ou outil 2", PARTOUT, [KEY_2, KEY_KP_2]],
	"arme_3": [2, "Arme ou outil 3", PARTOUT, [KEY_3, KEY_KP_3]],
	"arme_4": [2, "Arme ou outil 4", PARTOUT, [KEY_4, KEY_KP_4]],
	"arme_5": [2, "Arme ou outil 5", PARTOUT, [KEY_5, KEY_KP_5]],
	"arme_6": [2, "Arme ou outil 6", PARTOUT, [KEY_6, KEY_KP_6]],
	"arme_7": [2, "Arme ou outil 7", PARTOUT, [KEY_7, KEY_KP_7]],
	"arme_8": [2, "Arme ou outil 8", PARTOUT, [KEY_8, KEY_KP_8]],
	"arme_9": [2, "Arme ou outil 9", PARTOUT, [KEY_9, KEY_KP_9]],
	"accoster": [3, "Accoster, parler", CONDUITE, [KEY_F, 0]],
	"atterrir": [3, "Descendre, ou remonter en orbite", PARTOUT, [KEY_G, 0]],
	"lancer": [3, "Lancer ou rappeler un vaisseau", ESPACE, [KEY_L, 0]],
	"choix_pont": [3, "Choisir le vaisseau à lancer", ESPACE, [KEY_K, 0]],
	"changer": [3, "Changer de vaisseau", ESPACE, [KEY_TAB, 0]],
	"recycler": [3, "Recycler air et carburant", ESPACE, [KEY_R, 0]],
	"onde": [2, "Onde de choc (gros vaisseaux)", ESPACE, [KEY_B, 0]],
	"payer": [3, "Payer les bandits, changer de camp", ESPACE, [KEY_P, 0]],
	"base": [3, "Ouvrir ma base", VAISSEAU_AU_SOL | MACHINE | ENSEMBLE, [KEY_B, 0]],
	"acheter": [3, "Acheter sur place (mode essai)", VAISSEAU_AU_SOL | MACHINE | ENSEMBLE, [KEY_P, 0]],
	"haut": [4, "Monter", ENSEMBLE, [KEY_R, 0]],
	"bas": [4, "Descendre", ENSEMBLE, [KEY_Q, 0]],
	"stop": [4, "Arrêter", ENSEMBLE, [KEY_X, 0]],
	"suivre": [4, "Suivre", ENSEMBLE, [KEY_F, 0]],
	"tout": [4, "Tout sélectionner", ENSEMBLE, [KEY_TAB, 0]],
	"pause": [4, "Pause tactique", ENSEMBLE, [KEY_SPACE, 0]],
	"parler": [5, "Écrire aux autres joueurs", PARTOUT, [KEY_ENTER, KEY_KP_ENTER]],
	"echanger": [5, "Échanger avec un joueur", PARTOUT, [KEY_F2, 0]],
	"fiche": [5, "État du vaisseau", PARTOUT, [KEY_I, 0]],
	"son": [5, "Couper le son", PARTOUT, [KEY_M, 0]],
	"plein_ecran": [5, "Plein écran", PARTOUT, [KEY_F11, 0]],
}
const NOMS_TOUCHES := {KEY_SPACE: "Espace", KEY_CTRL: "Ctrl", KEY_SHIFT: "Maj", KEY_ALT: "Alt", KEY_TAB: "Tab", KEY_ENTER: "Entrée", KEY_KP_ENTER: "Entrée pavé",
	KEY_BACKSPACE: "Retour", KEY_CAPSLOCK: "Verr maj", KEY_META: "Windows", KEY_INSERT: "Inser", KEY_HOME: "Début", KEY_END: "Fin", KEY_PAGEUP: "Page haut", KEY_PAGEDOWN: "Page bas",
	KEY_UP: "Haut", KEY_DOWN: "Bas", KEY_LEFT: "Gauche", KEY_RIGHT: "Droite", KEY_KP_ADD: "Pavé +", KEY_KP_SUBTRACT: "Pavé -", KEY_KP_MULTIPLY: "Pavé *", KEY_KP_DIVIDE: "Pavé /", KEY_KP_PERIOD: "Pavé ."}
const NOMS_SOURIS := {-1: "Clic gauche", -2: "Clic droit", -3: "Clic molette", -4: "Molette haut", -5: "Molette bas", -8: "Souris 4", -9: "Souris 5"}
## Une touche tenue ne peut pas être un cran de molette.
const TENUES := ["avancer", "reculer", "gauche", "droite", "monter", "plonger", "sauter", "regarder", "tirer", "turbo", "ordres", "ping"]
const FLECHES := {"avancer": KEY_UP, "reculer": KEY_DOWN, "gauche": KEY_LEFT, "droite": KEY_RIGHT}
## Place des lettres d'un clavier français, si le système ne sait pas nommer ses touches.
const AZERTY := {KEY_Q: "A", KEY_W: "Z", KEY_A: "Q", KEY_Z: "W", KEY_SEMICOLON: "M", KEY_M: ","}

## Freiner tout seul, dans l'espace, dès que les gaz sont lâchés.
var assistance := false
## Vrai pendant qu'on écrit : le clavier ne pilote plus, la souris si.
var muettes := false
## Vrai quand une fenêtre occupe le joueur sans arrêter le jeu : plus rien ne pilote.
var bloquees := false
var _touches := {} ## action -> [touche, seconde touche]
var _noms := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for id: String in ACTIONS:
		_touches[id] = d_origine(id)
	var f := ConfigFile.new()
	if f.load(FICHIER) == OK:
		assistance = bool(f.get_value("vol", "assistance", false))
		for id: String in ACTIONS:
			var v: Variant = f.get_value("touches", id, [])
			if v is Array and v.size() == 2 and v[0] is int and v[1] is int:
				_touches[id] = [v[0], v[1]]

func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_APPLICATION_FOCUS_IN: # le clavier a pu changer de langue
		_noms.clear()

func d_origine(id: String) -> Array:
	var l: Array = ACTIONS[id][3].duplicate()
	if id == "son" and _lettre(KEY_SEMICOLON) == "M": # le M d'un clavier français est ailleurs
		l[0] = KEY_SEMICOLON
	return l

# ------------------------------------------------------------------ lire
## Numéro de la touche ou du bouton qui vient d'être enfoncé. 0 = autre chose.
static func code(e: InputEvent) -> int:
	if e is InputEventKey and e.pressed and not e.echo:
		return e.physical_keycode if e.physical_keycode != 0 else e.keycode
	if e is InputEventMouseButton and e.pressed:
		return -e.button_index
	return 0

## L'action que déclenche cet appui, parmi celles qui servent « ou ». Vide = aucune.
func action(e: InputEvent, ou: int) -> String:
	var c := code(e)
	if muettes and c > 0:
		return ""
	if c != 0:
		for id: String in _touches:
			if ACTIONS[id][2] & ou and c in _touches[id]:
				return id
	return ""

## Numéro de l'arme choisie, de 1 à 9. 0 = autre touche.
func chiffre(e: InputEvent) -> int:
	var a := action(e, PARTOUT)
	return int(a.trim_prefix("arme_")) if a.begins_with("arme_") else 0

## L'action est-elle tenue ? « clavier » : sans regarder la souris.
func tenue(id: String, clavier := false) -> bool:
	if bloquees or muettes and clavier:
		return false
	for c: int in _touches[id]:
		if c > 0 and not muettes and Input.is_physical_key_pressed(c) or c < 0 and not clavier and Input.is_mouse_button_pressed(-c):
			return true
	return not muettes and FLECHES.has(id) and Input.is_physical_key_pressed(FLECHES[id]) and libre(FLECHES[id])

## Aucune action n'utilise cette touche.
func libre(c: int) -> bool:
	return not _touches.values().any(func(l: Array) -> bool: return c in l)

func touches_de(id: String) -> Array:
	return _touches[id]

# ------------------------------------------------------------------ nommer
func _lettre(c: int) -> String:
	var k := DisplayServer.keyboard_get_label_from_physical(c) if DisplayServer.get_name() != "headless" else KEY_NONE
	if k > 32 and k < 0x250:
		return String.chr(k).to_upper()
	return AZERTY.get(c, OS.get_keycode_string(c))

func nom_touche(c: int) -> String:
	if not _noms.has(c):
		var t := ""
		if c < 0:
			t = NOMS_SOURIS.get(c, "Souris %d" % -c)
		elif NOMS_TOUCHES.has(c):
			t = NOMS_TOUCHES[c]
		elif c >= KEY_0 and c <= KEY_9: # la rangée du haut porte des signes sur un clavier français : on garde le chiffre
			t = str(c - KEY_0)
		elif c >= KEY_KP_0 and c <= KEY_KP_9:
			t = "Pavé %d" % (c - KEY_KP_0)
		elif c >= KEY_F1 and c <= KEY_F35:
			t = "F%d" % (c - KEY_F1 + 1)
		elif c != 0:
			t = _lettre(c)
		_noms[c] = t
	return _noms[c]

## Nom de la touche d'une action, pour l'écrire à l'écran.
func nom(id: String) -> String:
	for c: int in _touches[id]:
		if c != 0:
			return nom_touche(c)
	return "?"

## Remplace {action} par le nom de sa touche : « [{vue}] Conduire » donne « [V] Conduire ».
func texte(t: String) -> String:
	if not "{" in t:
		return t
	for id: String in _touches:
		if "{%s}" % id in t:
			t = t.replace("{%s}" % id, nom(id))
	return t

## Un bouton ou une étiquette dont le texte suit les touches choisies.
func ecrire(n: Control, t: String) -> void:
	var maj := func() -> void: n.text = texte(t)
	maj.call()
	change.connect(maj)
	n.tree_exiting.connect(func() -> void:
		if change.is_connected(maj):
			change.disconnect(maj))

# ------------------------------------------------------------------ changer
## Pose une touche. Une autre action qui l'avait reçoit l'ancienne. Renvoie les actions touchées par l'échange.
func poser(id: String, place: int, c: int) -> Array[String]:
	var l: Array[String] = []
	var ancienne: int = _touches[id][place]
	if c == ancienne:
		return l
	if c != 0 and _touches[id][1 - place] == c:
		_touches[id][1 - place] = 0
	for autre: String in _touches if c != 0 else {}:
		if autre == id or not ACTIONS[autre][2] & ACTIONS[id][2]:
			continue
		var i: int = _touches[autre].find(c)
		if i < 0:
			continue
		l.append(autre)
		_touches[autre][i] = 0
		if ancienne != 0 and _acceptee(autre, ancienne) and not ancienne in _touches[autre]:
			_touches[autre][i] = ancienne
			for tiers: String in _touches: # l'ancienne servait aussi à une troisième action, ailleurs : elle prend la nouvelle, si elle est libre là-bas
				if tiers == autre or tiers == id or not ACTIONS[tiers][2] & ACTIONS[autre][2] or not ancienne in _touches[tiers]:
					continue
				var j: int = _touches[tiers].find(ancienne)
				_touches[tiers][j] = 0
				if not ACTIONS[tiers][2] & ACTIONS[id][2] and _acceptee(tiers, c) and _sans_conflit(tiers, id, c):
					_touches[tiers][j] = c
				l.append(tiers)
	_touches[id][place] = c
	_garder()
	return l

func _acceptee(id: String, c: int) -> bool:
	return not (c in [-4, -5] and id in TENUES)

func _sans_conflit(id: String, sauf: String, c: int) -> bool:
	for autre: String in _touches:
		if autre != id and autre != sauf and ACTIONS[autre][2] & ACTIONS[id][2] and c in _touches[autre]:
			return false
	return not c in _touches[id]

func changee(id: String) -> bool:
	return _touches[id] != d_origine(id)

func tout_remettre() -> void:
	for id: String in ACTIONS:
		_touches[id] = d_origine(id)
	_garder()

func choisir_assistance(oui: bool) -> void:
	assistance = oui
	_garder()

func _garder() -> void:
	var f := ConfigFile.new()
	f.set_value("vol", "assistance", assistance)
	for id: String in _touches:
		if changee(id):
			f.set_value("touches", id, _touches[id])
	f.save(FICHIER)
	change.emit()

## Arrêt d'urgence demandé : sa touche, ou deux appuis rapides pour reculer.
func veut_piler(e: InputEvent, ou: int) -> bool:
	var a := action(e, ou)
	if a != "reculer":
		return a == "frein"
	var t := Time.get_ticks_msec()
	var double := t - _dernier_recul < 280
	_dernier_recul = -1000 if double else t
	return double

var _dernier_recul := -1000
