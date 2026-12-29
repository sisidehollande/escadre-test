## Un giravion : quatre rotors carénés. Il tient l'air sur place, se penche pour avancer, et se pose où il veut.
## La souris tourne le nez, Espace et Ctrl le montent et le descendent. Les constantes règlent la sensation de vol.
class_name Giravion
extends Speeder

const GARDE_POSE := 9.0       ## hauteur du ventre, posé
const PLAFOND := 340.0
const MONTEE := 78.0
const TENUE := 2.1            ## plus c'est grand, moins il glisse
const CROISIERE := 78.0       ## hauteur de vol quand il se déplace seul
const EN_VOL := 24.0          ## au-dessus, les bêtes ne l'attrapent plus et l'antiaérien le voit

var montee := 0.0             ## Espace et Ctrl, de -1 à 1
var veut_turbo := false
var hauteur_sol := 0.0
var reserve: Leurres.Reserve
var _rotors: Array[Node3D] = []
var _regime := 0.0            ## tours des rotors, de 0 à 1
var _reflexe := 0.0

func installer(c: Convoi, f: DonneesMachine, pos: Vector3, angle: float) -> void:
	super(c, f, pos, angle)
	garde = GARDE_POSE
	force_turbo = 1.35
	reserve = Leurres.Reserve.new(f.leurres, f.paillettes)
	for t in modele.tourelles:
		var r := MeshInstance3D.new()
		r.mesh = LecteurVox.charger("res://modeles/rotor.vox").maillage
		r.material_override = _matiere
		r.position = _coque.position + t
		r.scale = Vector3.ONE * (1.0 if t.z < 0.0 else 0.68)
		_corps.add_child(r)
		_rotors.append(r)
	position.y += garde

func en_vol() -> bool:
	return hauteur_sol > EN_VOL

func vitesse_reelle() -> Vector3:
	return vit + Vector3.UP * vy

func cadrage() -> Dictionary:
	var e := elan()
	return {
		"recul": demi_long * 1.75 + 34.0 + _pousse * 6.0,
		"hauteur": 24.0,
		"garde": 8.0,
		"champ": 60.0 + 26.0 * pow(e, 1.1),
		"roulis": _roulis * 0.18,
		"tremble": 0.05 * _regime + (0.16 + 0.2 * float(turbo_actif)) * e * e,
	}

## Il passe au-dessus de tout ce qui est plus bas que lui.
func _passe(p: Vector3) -> bool:
	return convoi.relief.hauteur(p.x, p.z) < position.y - 2.0 and absf(p.x) < convoi.relief.demi.x - 30.0 and absf(p.z) < convoi.relief.demi.y - 30.0

func _marche(_p: Vector3) -> float:
	return 6.0

func _pousser(de: Vector3) -> void:
	if convoi.relief.hauteur(position.x + de.x, position.z + de.z) < position.y:
		position += de

# ------------------------------------------------------------------ vol
func _rouler(delta: float) -> void:
	reserve.avancer(delta)
	_se_proteger(delta)
	var sol := convoi.relief.hauteur(position.x, position.z)
	hauteur_sol = position.y - sol
	var courant := energie > 0.0
	var veut := Vector3.ZERO
	var monte := 0.0
	var vmax := fiche.vitesse * (1.0 - 0.15 * convoi.blizzard)
	bloquee = 0.0
	if conduit:
		var av := avant()
		veut = av * manette.y * (1.0 if manette.y > 0.0 else 0.6) + Vector3(-av.z, 0, av.x) * manette.x * 0.7
		monte = montee
		if hauteur_sol < garde + 2.0 and monte <= 0.0: # posé : il ne glisse pas, il faut d'abord décoller
			veut = Vector3.ZERO
		var veut_t := veut_turbo and manette.y > 0.0 and courant and turbo > (0.0 if turbo_actif else 0.12)
		if veut_t and not turbo_actif:
			Sons.jouer("turbo", 0.7)
		turbo_actif = veut_t
	else:
		turbo_actif = false
		vmax *= 0.6
		var but := route[-1] if route.size() > 0 else position
		var d := _plat(but - position)
		if route.size() > 0 and d.length() < 14.0:
			route.clear()
		var a_faire: bool = route.size() > 0 or get_meta("consigne", {}).get("id", "") in ["attaquer", "chasser", "escorter", "explorer"] or arme_sol and is_instance_valid(arme_sol.cible)
		if d.length() > 6.0:
			visee = atan2(-d.x, -d.z)
		elif arme_sol and is_instance_valid(arme_sol.cible):
			var c: Vector3 = arme_sol.cible.position - position
			visee = atan2(-c.x, -c.z)
		veut = d.normalized() * minf(1.0, d.length() / 90.0) if hauteur_sol > 20.0 else Vector3.ZERO
		monte = clampf(((CROISIERE if a_faire else garde) - hauteur_sol) / 30.0, -0.55, 0.9)
	turbo = clampf(turbo + (-delta / DUREE_TURBO if turbo_actif else delta / RECHARGE_TURBO), 0.0, 1.0)
	if turbo_actif:
		vmax *= force_turbo
	if not courant: # plus d'énergie : les rotors le reposent doucement
		vmax *= 0.3
		monte = -0.35
	var taux := deg_to_rad(fiche.virage)
	if hauteur_sol > garde + 1.0:
		_virage = move_toward(_virage, clampf(angle_difference(cap, visee) * 4.0, -taux, taux), taux * 5.0 * delta)
	else:
		_virage = 0.0
	cap = wrapf(cap + _virage * delta, -PI, PI)
	var avant_v := vit
	vit = vit.move_toward(veut * vmax, fiche.acceleration * (1.5 if turbo_actif else 1.0) * delta)
	if veut == Vector3.ZERO or urgence:
		vit *= exp(-(TENUE * 2.5 if urgence else TENUE) * delta)
		urgence = urgence and vit.length() > 8.0 and manette.y <= 0.0
	if en_vol(): # le vent le pousse, moins que ses rotors
		position += _plat(convoi.vent) * 0.05 * delta if _passe(position + _plat(convoi.vent) * 0.05 * delta) else Vector3.ZERO
	_pousse = lerpf(_pousse, clampf((vit.length() - avant_v.length()) / maxf(delta, 0.001) / fiche.acceleration, -1.0, 1.5), 1.0 - exp(-5.0 * delta))
	derape = 0.0
	# il monte tout seul devant une pente
	var devant := maxf(convoi.relief.hauteur(position.x + vit.x * 0.7, position.z + vit.z * 0.7), convoi.relief.hauteur(position.x + vit.x * 0.35, position.z + vit.z * 0.35))
	var manque := devant + garde + 9.0 - position.y
	var veut_vy := monte * MONTEE * (1.0 if monte > 0.0 else 0.85)
	if manque > 0.0 and vit.length() > 15.0:
		veut_vy = maxf(veut_vy, clampf(manque * 3.5, 0.0, 170.0))
	if monte < 0.0: # il se pose en douceur
		veut_vy = maxf(veut_vy, -(hauteur_sol - garde) * 1.6 - 5.0)
	if hauteur_sol > PLAFOND:
		veut_vy = minf(veut_vy, -20.0)
	vy = lerpf(vy, veut_vy, 1.0 - exp(-3.4 * delta))
	_avancer(delta)
	allure = vit.length()

func _suivre_sol(delta: float) -> void:
	_phase += delta
	var ici := convoi.relief.hauteur(position.x, position.z)
	position.y += vy * delta
	if position.y < ici + garde:
		if vy < -60.0:
			_atterrir(-vy, ici)
		position.y = lerpf(position.y, ici + garde, 1.0 - exp(-18.0 * delta))
		position.y = maxf(position.y, ici + garde * 0.6)
		vy = maxf(vy, 0.0)
	hauteur_sol = position.y - ici
	en_lair = en_vol()
	pente = 0.0
	_regime = move_toward(_regime, (0.35 if hauteur_sol < garde + 2.0 and absf(vy) < 4.0 and not conduit else 1.0) if energie > 0.0 else 0.3, delta * 0.8)
	var av := avant()
	var vmax := maxf(fiche.vitesse, 1.0)
	var haut := smoothstep(garde, garde + 14.0, hauteur_sol)
	_tangage = lerpf(_tangage, (-vit.dot(av) / vmax * 0.30 - _pousse * 0.10) * haut, 1.0 - exp(-4.0 * delta))
	_roulis = lerpf(_roulis, (clampf(_virage * 0.22, -0.4, 0.4) - vit.dot(Vector3(-av.z, 0, av.x)) / vmax * 0.35) * haut, 1.0 - exp(-4.5 * delta))
	_poser(delta, ici, vit.length(), vit.normalized() if vit.length() > 1.0 else av)
	if conduit:
		Sons.moteur(0.3 + 0.35 * elan(), 0.8 + 0.5 * _regime + 0.3 * elan())

func _poser(delta: float, ici: float, v: float, sens: Vector3) -> void:
	super(delta, ici, v, sens)
	if jumeau:
		hauteur_sol = position.y - ici
		_regime = 1.0
	_corps.position.y += sin(_phase * 1.7) * 0.7 * smoothstep(garde, 30.0, hauteur_sol)
	for i in _rotors.size():
		_rotors[i].rotation.y += (1.0 if i % 2 else -1.0) * _regime * 34.0 * delta
	# le souffle des rotors soulève la poussière
	var pres := 1.0 - clampf((hauteur_sol - garde) / 60.0, 0.0, 1.0)
	if pres > 0.0 and _regime > 0.5 and visible and randf() < delta * 46.0 * pres:
		var a := randf() * TAU
		var p := position + Vector3(sin(a), 0, cos(a)) * randf_range(10, 30)
		p.y = convoi.relief.hauteur(p.x, p.z) + 1.5
		convoi.effets.cube(p, Vector3(sin(a), 0.18, cos(a)) * randf_range(30, 80), convoi.trajet.sol_3 if randf() < 0.6 else convoi.trajet.sol_2, 0.7, randf_range(1.4, 2.8))

func etat_partage() -> Jumeau.Etat:
	var e := super()
	e.vel = vit + Vector3.UP * vy
	return e

func _suivre_de_loin(delta: float) -> void:
	_phase += delta
	super(delta)
	var e := jumeau.dernier()
	vy = e.vel.y if e else 0.0

func _atterrir(force: float, sol: float) -> void:
	super(force * 0.7, sol)

# ------------------------------------------------------------------ leurres
func lacher_leurres(genre: int) -> bool:
	if not vivant or not reserve.prendre(genre):
		return false
	var s := convoi as Surface
	s.tirs.leurres.lacher(self, genre, position, vitesse_reelle(), -avant(), demi_large * 0.6)
	Reseau.sol.leurres_partis(self, genre)
	return true

## Sans pilote, il lâche ses leurres tout seul.
func _se_proteger(delta: float) -> void:
	_reflexe -= delta
	var s := convoi as Surface
	if conduit or _reflexe > 0.0 or s == null or s.tirs == null:
		return
	_reflexe = 0.5
	for t in s.tirs.menaces(self):
		if t.pos.distance_to(position) < Leurres.reglages().reflexe and randf() < Leurres.reglages().adresse:
			lacher_leurres(Leurres.Genre.FUSEES if Leurres.reglages().chance_fusee[t.arme.guidage] > 0.3 else Leurres.Genre.PAILLETTES)
