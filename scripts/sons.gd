## Joue les sons du dossier sons/ (accessible partout sous le nom « Sons »).
## Pour changer un son : remplace le fichier .wav en gardant son nom. Pour changer son niveau : donnees/sons.tres.
extends Node

const NB_VOIX := 20
const FICHIER := "user://sons.cfg"
const FAMILLES := ["General", "Bruitages", "Interface", "Musique"]

var mixage: DonneesSons = load("res://donnees/sons.tres")
## Curseurs du joueur, de 0 à 1 (gardés d'une partie à l'autre).
var curseurs := {"General": 0.8, "Bruitages": 0.8, "Interface": 0.8, "Musique": 0.8}

var _voix: Array[AudioStreamPlayer] = []
var _dernier := {}
var _usure := {}
var _cache := {}
var _musique := AudioStreamPlayer.new()
var _vent := AudioStreamPlayer.new()
var _vent_vise := 0.0
var _moteur := AudioStreamPlayer.new()
var _moteur_vise := 0.0
var _moteur_ton := 1.0
var _rayon := AudioStreamPlayer.new()
var _rayon_vise := 0.0
var _rayon_ton := 1.0
var muet := false
## Position écoutée (mise à jour par la caméra).
var oreille := Vector3.ZERO
var portee_oreille := 700.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_preparer_mixage()
	for i in NB_VOIX:
		var v := AudioStreamPlayer.new()
		add_child(v)
		_voix.append(v)
	add_child(_musique)
	var m: AudioStream = _charger("musique")
	if m is AudioStreamWAV:
		m.loop_mode = AudioStreamWAV.LOOP_FORWARD
		m.loop_end = int(m.get_length() * m.mix_rate)
	_musique.stream = m
	_musique.bus = "Musique"
	_musique.play()
	_musique.stream_paused = muet
	_vent.bus = "Bruitages"
	_moteur.bus = "Bruitages"
	_rayon.bus = "Bruitages"
	add_child(_rayon)
	var y: AudioStream = _charger("rayon")
	if y is AudioStreamWAV:
		y.loop_mode = AudioStreamWAV.LOOP_FORWARD
		y.loop_end = int(y.get_length() * y.mix_rate)
	_rayon.stream = y
	_rayon.volume_db = -80.0
	_rayon.play()
	add_child(_vent)
	var w: AudioStream = _charger("vent")
	if w is AudioStreamWAV:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = int(w.get_length() * w.mix_rate)
	_vent.stream = w
	_vent.volume_db = -80.0
	_vent.play()
	add_child(_moteur)
	var o: AudioStream = _charger("moteur")
	if o is AudioStreamWAV:
		o.loop_mode = AudioStreamWAV.LOOP_FORWARD
		o.loop_end = int(o.get_length() * o.mix_rate)
	_moteur.stream = o
	_moteur.volume_db = -80.0
	_moteur.play()

# ------------------------------------------------------------------ mixage
## Trois tranches : bruitages (avec un limiteur, pour que dix explosions ne crient pas plus fort qu'une), interface, musique.
func _preparer_mixage() -> void:
	for nom in FAMILLES.slice(1):
		if AudioServer.get_bus_index(nom) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, nom)
	var b := AudioServer.get_bus_index("Bruitages")
	if AudioServer.get_bus_effect_count(b) == 0:
		var doux := AudioEffectLowPassFilter.new() # arrondit le grain des bruits
		doux.cutoff_hz = 5200.0
		AudioServer.add_bus_effect(b, doux)
		var c := AudioEffectCompressor.new()
		c.threshold = mixage.plafond - 6.0
		c.ratio = 4.0
		c.attack_us = 800.0
		c.release_ms = 180.0
		AudioServer.add_bus_effect(b, c)
		var l := AudioEffectHardLimiter.new()
		l.ceiling_db = mixage.plafond + 5.0
		AudioServer.add_bus_effect(b, l)
	var f := ConfigFile.new()
	if f.load(FICHIER) == OK:
		for k in curseurs:
			curseurs[k] = clampf(float(f.get_value("volume", k, curseurs[k])), 0.0, 1.0)
		muet = bool(f.get_value("volume", "muet", false))
		AudioServer.set_bus_mute(0, muet)
	appliquer_volumes()

## Dans le vide, les bruits n'arrivent que par la coque : plus sourds. Dans l'air, ils sont clairs.
func milieu(air: bool) -> void:
	var doux: AudioEffectLowPassFilter = AudioServer.get_bus_effect(AudioServer.get_bus_index("Bruitages"), 0)
	doux.cutoff_hz = Physique.reglages().son_air if air else Physique.reglages().son_vide

func appliquer_volumes() -> void:
	var base := {"General": 1.0, "Bruitages": mixage.bruitages, "Interface": mixage.interface, "Musique": mixage.musique}
	for k in curseurs:
		var i := 0 if k == "General" else AudioServer.get_bus_index(k)
		# au carré : le curseur suit l'oreille. 80 % est le réglage d'origine
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(base[k] * pow(curseurs[k] / 0.8, 2.0), 0.0001)))

func regler(famille: String, valeur: float) -> void:
	curseurs[famille] = clampf(valeur, 0.0, 1.0)
	appliquer_volumes()
	retenir()

func retenir() -> void:
	var f := ConfigFile.new()
	f.set_value("volume", "muet", muet)
	for k in curseurs:
		f.set_value("volume", k, curseurs[k])
	f.save(FICHIER)

## Moteur du speeder conduit, à rappeler à chaque image. « ton » monte avec la vitesse.
func moteur(force: float, ton: float) -> void:
	_moteur_vise = force
	_moteur_ton = ton

## Souffle du vent, à rappeler à chaque image : il s'éteint tout seul sinon.
func ambiance_vent(force: float) -> void:
	_vent_vise = force

## Gros laser qui charge ou qui tire, à rappeler à chaque image. Le plus fort l'emporte.
func rayon(pos: Vector3, force: float, ton: float, largeur: float) -> void:
	var f := force * clampf(1.0 - pos.distance_to(oreille) / (portee_oreille * 1.6), 0.0, 1.0)
	if f > _rayon_vise:
		_rayon_vise = f
		_rayon_ton = ton * clampf(1.25 - largeur * 0.035, 0.6, 1.2) # les gros grondent plus bas

func _process(delta: float) -> void:
	var y := move_toward(db_to_linear(_rayon.volume_db), 0.0 if muet or get_tree().paused else _rayon_vise * mixage.niveaux.get("rayon", 0.4), delta * 3.0)
	_rayon.volume_db = linear_to_db(maxf(y, 0.0001))
	_rayon.pitch_scale = lerpf(_rayon.pitch_scale, _rayon_ton, 1.0 - exp(-14.0 * delta))
	_rayon_vise = 0.0
	var v := move_toward(db_to_linear(_vent.volume_db), 0.0 if muet else _vent_vise * 0.4, delta * 0.6)
	_vent.volume_db = linear_to_db(maxf(v, 0.0001))
	_vent.pitch_scale = 0.8 + _vent_vise * 0.35
	var m := move_toward(db_to_linear(_moteur.volume_db), 0.0 if muet or get_tree().paused else _moteur_vise * 0.36, delta * 1.6)
	_moteur.volume_db = linear_to_db(maxf(m, 0.0001))
	_moteur.pitch_scale = lerpf(_moteur.pitch_scale, _moteur_ton, 1.0 - exp(-8.0 * delta))
	_moteur_vise = 0.0
	_vent_vise = 0.0 if not get_tree().paused else _vent_vise

func _charger(nom: String) -> AudioStream:
	if not _cache.has(nom):
		var chemin := "res://sons/%s.wav" % nom
		_cache[nom] = load(chemin) if ResourceLoader.exists(chemin) else null
	return _cache[nom]

## Son d'interface, toujours au même volume.
func jouer(nom: String, force := 1.0, variation := 0.0) -> void:
	var flux := _charger(nom)
	if flux == null or muet:
		return
	var maintenant := Time.get_ticks_msec()
	if maintenant - _dernier.get(nom, -1000) < 45: # évite la bouillie quand 20 tourelles tirent ensemble
		return
	# un son répété sans arrêt s'efface derrière les autres
	var usure: float = maxf(_usure.get(nom, 0.0) - (maintenant - _dernier.get(nom, maintenant)) * 0.0028, 0.0)
	_usure[nom] = minf(usure + 1.0, 6.0)
	force = force * mixage.niveaux.get(nom, 1.0) / (1.0 + usure * mixage.fatigue * 0.6)
	_dernier[nom] = maintenant
	for v in _voix:
		if not v.playing:
			v.stream = flux
			v.bus = "Interface" if nom in mixage.sons_interface else "Bruitages"
			v.volume_db = linear_to_db(maxf(force, 0.001))
			v.pitch_scale = 1.0 + randf_range(-variation, variation)
			v.play()
			return

## Son placé dans l'espace : plus faible quand il est loin de la caméra.
func jouer_ici(nom: String, pos: Vector3, force := 1.0) -> void:
	var a := 1.0 - pos.distance_to(oreille) / (portee_oreille * 1.6)
	if a > 0.05:
		jouer(nom, force * a * clampf(500.0 / portee_oreille, 0.35, 1.0), 0.08)

func basculer() -> void:
	couper(not muet)

func couper(oui: bool) -> void:
	muet = oui
	AudioServer.set_bus_mute(0, muet)
	_musique.stream_paused = muet
	retenir()

## Le jeu se ferme : on coupe les sons, et on laisse à la carte son le temps de lâcher ses fichiers.
func _exit_tree() -> void:
	for n in get_children():
		if n is AudioStreamPlayer:
			n.stop()
			n.stream = null
	_cache.clear()
	OS.delay_msec(60)
