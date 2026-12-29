## Caméra : flèches ou ZQSD, bords de l'écran, molette pour zoomer, clic molette pour tourner et incliner.
## Sert dans l'espace et au sol.
class_name CameraTactique
extends Camera3D

@export var vitesse := 0.95
@export var zoom_min := 190.0
@export var zoom_max := 1500.0
## Inclinaison en degrés quand on est zoomé / dézoomé (90 = vue de dessus).
@export var inclinaison_pres := 44.0
@export var inclinaison_loin := 62.0
@export var defilement_bords := true

var centre := Vector3.ZERO
var recul := 480.0
var lacet := 0.0
## Vaisseau suivi (touche F), ou null.
var suivi: Node3D = null
var limite := 2600.0
## Limite différente en profondeur (cartes rectangulaires). 0 = comme la largeur.
var limite_z := 0.0
## Hauteur du plan regardé (altitude de la sélection dans l'espace).
var hauteur := 0.0
## Relief du sol, ou null dans l'espace.
var relief: Relief
var inclinaison_libre := 0.0
## Machine ou vaisseau conduit par le joueur : la caméra passe derrière.
## L'objet doit avoir « visee » (direction) et la fonction « vue » (recul, hauteur, côté).
var pilote: Node3D
var tangage := -0.18
var rendu: Rendu
## Regard libre (touche C maintenue) : la caméra tourne autour de l'engin, le cap et le viseur ne bougent pas.
var regard := Vector2.ZERO
var regard_libre := false
var plongee := 0.0            ## la vue penche vers le sol sans bouger le viseur : pour lâcher des bombes
var _oeil_vise := Vector3.ZERO ## place de la caméra sans le regard libre : c'est de là que part la visée

static var _pilotage: DonneesPilotage
static func pilotage() -> DonneesPilotage:
	if _pilotage == null:
		_pilotage = load("res://donnees/pilotage.tres")
	return _pilotage

static func _dir(lacet_: float, haut: float) -> Vector3:
	return Vector3(-sin(lacet_) * cos(haut), sin(haut), -cos(lacet_) * cos(haut))

## De 0 (arrêt) à 1 : ce que la vitesse doit donner à voir et à entendre, d'après la vraie vitesse.
static func impression(v: float) -> float:
	return clampf(v / pilotage().vitesse_pleine, 0.0, 1.0)

## Direction du viseur, même quand on regarde ailleurs.
func direction_visee() -> Vector3:
	return _dir(pilote.visee, tangage) if is_instance_valid(pilote) else -global_basis.z

func oeil_visee() -> Vector3:
	return _oeil_vise if is_instance_valid(pilote) else global_position

## Un mouvement de souris au volant : il déplace le viseur, ou seulement le regard si C est tenue.
func tourner(souris: Vector2, bas: float, haut: float) -> void:
	var p := pilotage()
	var d := Vector2(souris.x * 0.0052, souris.y * 0.0042 * (-1.0 if p.inverser_vertical else 1.0)) * p.sensibilite
	regard_libre = Touches.tenue("regarder")
	if regard_libre:
		regard.x = wrapf(regard.x - d.x, -PI, PI)
		regard.y = clampf(regard.y - d.y, -1.45 - tangage, 1.35 - tangage)
	else:
		pilote.visee = wrapf(pilote.visee - d.x, -PI, PI)
		tangage = clampf(tangage - d.y, bas, haut)

var _centre_vise := Vector3.ZERO
var _recul_vise := 480.0
var _secousse := 0.0
var _roulis := 0.0
var _recul_poursuite := 60.0
var _haut_poursuite := 0.0
var _appoint: OmniLight3D ## éclaire le dos de ce que l'on conduit

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	fov = 35.0
	_appoint = OmniLight3D.new()
	_appoint.omni_range = 260.0
	_appoint.omni_attenuation = 0.7
	_appoint.light_color = Color("cfe0ff")
	_appoint.light_energy = 0.0
	_appoint.position = Vector3(-18, 26, 0)
	add_child(_appoint)
	near = 8.0
	far = 60000.0 # les planètes se voient de très loin

func aller_a(p: Vector3, tout_de_suite := false) -> void:
	_centre_vise = Vector3(p.x, 0, p.z)
	if tout_de_suite:
		centre = _centre_vise

func zoomer(r: float, tout_de_suite := false) -> void:
	_recul_vise = clampf(r, zoom_min, zoom_max)
	if tout_de_suite:
		recul = _recul_vise

func secouer(force: float, pos: Vector3) -> void:
	_secousse = maxf(_secousse, force * clampf(1.0 - pos.distance_to(centre) / 900.0, 0.0, 1.0))

func _unhandled_input(e: InputEvent) -> void:
	if pilote:
		return
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP or e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			var avant := sol_sous(e.position)
			var facteur := 0.86 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.16
			var ancien := _recul_vise
			_recul_vise = clampf(_recul_vise * facteur, zoom_min, zoom_max)
			if facteur < 1.0 and suivi == null: # on zoome vers la souris
				_centre_vise = _centre_vise.lerp(avant, 1.0 - _recul_vise / ancien)
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		lacet -= e.relative.x * 0.008
		inclinaison_libre = clampf(inclinaison_libre + e.relative.y * 0.35, -30.0, 24.0)

func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_appoint.light_energy = lerpf(_appoint.light_energy, 1.5 if is_instance_valid(pilote) else 0.0, 0.1)
	_appoint.visible = _appoint.light_energy > 0.02
	if not regard_libre or not is_instance_valid(pilote): # on relâche C : la vue revient derrière
		regard = regard.lerp(Vector2.ZERO, 1.0 - exp(-10.0 * delta)) if regard.length() > 0.002 else Vector2.ZERO
	if is_instance_valid(pilote):
		if pilote.has_method("cadrage"):
			_poursuivre(delta)
		else:
			_suivre_epaule(delta)
		return
	near = 8.0
	fov = lerpf(fov, 35.0, 1.0 - exp(-6.0 * delta))
	var d := Vector2.ZERO
	if Touches.tenue("gauche", true): d.x -= 1
	if Touches.tenue("droite", true): d.x += 1
	if Touches.tenue("avancer", true): d.y -= 1
	if Touches.tenue("reculer", true): d.y += 1
	if Input.is_key_pressed(KEY_CTRL):
		d = Vector2.ZERO
	if defilement_bords and d == Vector2.ZERO and get_window().has_focus() and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		var s := get_viewport().get_mouse_position()
		var t := get_viewport().get_visible_rect().size
		if Rect2(Vector2.ZERO, t).has_point(s):
			if s.x < 3: d.x -= 1
			elif s.x > t.x - 4: d.x += 1
			if s.y < 3: d.y -= 1
			elif s.y > t.y - 4: d.y += 1
	if d != Vector2.ZERO:
		suivi = null
		var v := d.normalized() * recul * vitesse * delta
		_centre_vise += Vector3(v.x, 0, v.y).rotated(Vector3.UP, lacet)
	if is_instance_valid(suivi) and suivi.vivant:
		_centre_vise = Vector3(suivi.position.x, 0, suivi.position.z)
	var lz := limite_z if limite_z > 0.0 else limite
	_centre_vise = _centre_vise.clamp(Vector3(-limite, 0, -lz), Vector3(limite, 0, lz))
	_centre_vise.y = relief.hauteur(_centre_vise.x, _centre_vise.z) if relief else hauteur
	centre = centre.lerp(_centre_vise, 1.0 - exp(-11.0 * delta))
	recul = lerpf(recul, _recul_vise, 1.0 - exp(-9.0 * delta))
	_placer(delta)

## Vue à la troisième personne, au-dessus de l'épaule du mécha.
func _suivre_epaule(delta: float) -> void:
	var m := pilote
	var place: Vector3 = m.vue()
	near = 8.0
	fov = lerpf(fov, 58.0, 1.0 - exp(-5.0 * delta))
	var dir := _dir(m.visee + regard.x, tangage + regard.y)
	var droite := Vector3(cos(m.visee), 0, -sin(m.visee))
	var vise := m.position + Vector3.UP * place.y + droite * place.z
	var recul_epaule := place.x
	for k in 8: # on se rapproche si une paroi gêne
		var o := vise - dir * recul_epaule
		if relief == null or o.y > relief.hauteur(o.x, o.z) + 9.0:
			break
		recul_epaule *= 0.82
	var oeil := vise - dir * recul_epaule
	_oeil_vise = vise - _dir(m.visee, tangage) * recul_epaule
	if relief:
		oeil.y = maxf(oeil.y, relief.hauteur(oeil.x, oeil.z) + 9.0)
		_oeil_vise.y = maxf(_oeil_vise.y, relief.hauteur(_oeil_vise.x, _oeil_vise.z) + 9.0)
	if _secousse > 0.05:
		oeil += Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * _secousse
		_secousse *= exp(-7.0 * delta)
	var base := Basis.looking_at(dir, Vector3.UP)
	global_transform = global_transform.interpolate_with(Transform3D(base, oeil), 1.0 - exp(-16.0 * delta))
	centre = m.position
	_centre_vise = m.position
	hauteur = m.position.y
	recul = 300.0
	Sons.oreille = centre
	Sons.portee_oreille = 450.0

## Poursuite rapide : au ras du sol, le champ s'ouvre avec la vitesse et l'horizon penche dans les virages.
## Les réglages viennent de la fonction « cadrage » de la machine.
func _poursuivre(delta: float) -> void:
	var m := pilote
	var c: Dictionary = m.cadrage()
	plongee = lerpf(plongee, c.get("plongee", 0.0), 1.0 - exp(-4.0 * delta))
	if absf(plongee) < 0.003:
		plongee = 0.0
	near = 2.0
	fov = lerpf(fov, c.champ, 1.0 - exp(-4.5 * delta))
	_roulis = lerpf(_roulis, c.roulis, 1.0 - exp(-7.0 * delta))
	var dir := _dir(m.visee + regard.x, clampf(tangage + regard.y - plongee, -1.5, 1.5))
	var vise: Vector3 = m.position + Vector3.UP * c.hauteur
	var recule: float = c.recul
	if relief:
		for k in 8:
			var o := vise - dir * recule
			if o.y > relief.hauteur(o.x, o.z) + c.garde:
				break
			recule *= 0.84
	# la position suit au plus près, sinon la machine fuirait hors de l'image ; le recul, lui, prend son temps
	_recul_poursuite = lerpf(_recul_poursuite, recule, 1.0 - exp(-6.0 * delta))
	_haut_poursuite = lerpf(_haut_poursuite, vise.y, 1.0 - exp(-13.0 * delta)) if absf(_haut_poursuite - vise.y) < 90.0 else vise.y
	vise.y = _haut_poursuite
	var oeil := vise - dir * _recul_poursuite
	_oeil_vise = vise - _dir(m.visee, tangage) * _recul_poursuite
	if relief:
		oeil.y = maxf(oeil.y, relief.hauteur(oeil.x, oeil.z) + c.garde)
		_oeil_vise.y = maxf(_oeil_vise.y, relief.hauteur(_oeil_vise.x, _oeil_vise.z) + c.garde)
	var t := Time.get_ticks_msec() * 0.001
	oeil += Vector3(sin(t * 71.0), sin(t * 93.0 + 1.0), sin(t * 83.0 + 2.0)) * c.tremble
	if _secousse > 0.05:
		oeil += Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * _secousse
		_secousse *= exp(-7.0 * delta)
	global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP).rotated(dir, -_roulis), oeil)
	centre = m.position
	_centre_vise = m.position
	hauteur = m.position.y
	recul = 300.0
	Sons.oreille = centre
	Sons.portee_oreille = 450.0

func _placer(delta: float) -> void:
	var t := inverse_lerp(zoom_min, zoom_max, recul)
	var angle := deg_to_rad(clampf(lerpf(inclinaison_pres, inclinaison_loin, sqrt(clampf(t, 0, 1))) + inclinaison_libre, 16.0, 86.0))
	var dir := Vector3(0, sin(angle), cos(angle)).rotated(Vector3.UP, lacet)
	var tremble := Vector3.ZERO
	if _secousse > 0.05:
		tremble = Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * _secousse
		_secousse *= exp(-6.0 * delta)
	var oeil := centre + dir * recul
	if relief: # la caméra ne traverse pas les montagnes
		oeil.y = maxf(oeil.y, relief.hauteur(oeil.x, oeil.z) + 60.0)
	look_at_from_position(oeil + tremble, centre + tremble, Vector3.UP)
	Sons.oreille = centre
	Sons.portee_oreille = maxf(recul, 400.0)
	if rendu:
		rendu.suivre(centre, lacet)

## Point sous un pixel de l'écran : sur le relief au sol, ou sur le plan d'altitude y dans l'espace.
func sol_sous(pixel: Vector2, y := 0.0) -> Vector3:
	var o := project_ray_origin(pixel)
	var v := project_ray_normal(pixel)
	if relief:
		return relief.impact(o, v)
	if v.y > -0.02:
		v.y = -0.02
	return o + v * ((y - o.y) / v.y)
