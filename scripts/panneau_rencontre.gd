## Le salon d'une rencontre, dans le hangar : les équipes, les vaisseaux choisis, qui est prêt, et le bouton de l'hôte.
class_name PanneauRencontre
extends PanelContainer

var _v: VBoxContainer
var _vu := 0

func _ready() -> void:
	add_theme_stylebox_override("panel", Jeu.boite(Color(Jeu.FOND, 0.94), Jeu.BORD, 8))
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	offset_left = -396
	offset_right = -8
	offset_top = 8
	_v = VBoxContainer.new()
	_v.add_theme_constant_override("separation", 3)
	add_child(_v)
	Reseau.rencontre.change.connect(_relire)
	_relire()

func _relire() -> void:
	var r := Reseau.rencontre
	if not r.active():
		return
	var d := r.ecrire()
	d.erase("reste")
	d["noms"] = Reseau.joueurs.values().map(func(j: Reseau.Joueur) -> String: return j.pseudo)
	if hash(d) == _vu:
		return
	_vu = hash(d)
	for c in _v.get_children():
		_v.remove_child(c)
		c.queue_free()
	_remplir(r)
	reset_size()

func _label(t: String, c: Color, titre := false) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_color_override("font_color", c)
	if titre:
		l.add_theme_font_override("font", Jeu.police_titre)
		l.add_theme_font_size_override("font_size", 18)
	return l

func _bouton(parent: Control, t: String, large: float, action: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(large, 18)
	b.pressed.connect(func() -> void:
		Sons.jouer("clic", 0.6)
		action.call())
	parent.add_child(b)
	return b

func _remplir(r: Rencontre) -> void:
	var h := HBoxContainer.new()
	_v.add_child(h)
	var t := _label(r.mode.nom, Jeu.ACCENT, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	h.add_child(_label("Vaisseaux : %s" % str(Rencontre.CLASSES[r.classe][0]).to_lower(), Jeu.TEXTE_DOUX))
	if r.gagnants >= 0:
		_v.add_child(_label("Dernière rencontre : %s" % resultat(r), Jeu.JOUEUR))
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 12)
	_v.add_child(cols)
	var places := r.mode.par_equipe if r.par_equipes() else r.mode.joueurs_max
	for e in [1, 2] if r.par_equipes() else [1]:
		var c := VBoxContainer.new()
		c.add_theme_constant_override("separation", 1)
		c.custom_minimum_size.x = 180 if r.par_equipes() else 372
		cols.add_child(c)
		c.add_child(_label(Rencontre.EQUIPES[e].capitalize() if r.par_equipes() else "Pilotes", Rencontre.COULEURS[e]))
		var l := r.membres(e)
		for i in maxi(places, l.size()):
			var li := HBoxContainer.new()
			c.add_child(li)
			if i >= l.size():
				li.add_child(_label("place libre", Color("5c6b83")))
				continue
			var p: int = l[i]
			var pret := r.prets.has(p)
			var nom := _label(r.pseudo(p) + (" (toi)" if p == r.moi() else ""), Color.WHITE if p == r.moi() else Jeu.TEXTE)
			nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nom.clip_text = true
			li.add_child(nom)
			li.add_child(_label("en jeu" if r.en_jeu() and p in r.dedans else (str(r.prets[p]) if pret else "choisit..."), Jeu.VERT if pret else Jeu.TEXTE_DOUX))
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", 4)
	_v.add_child(b)
	if r.par_equipes() and r.etape == Rencontre.Etape.SALON:
		var autre := 3 - int(r.equipes.get(r.moi(), 1))
		var x := _bouton(b, "Passer chez %s" % Rencontre.EQUIPES[autre], 130, r.demander.bind("equipe"))
		x.disabled = r.membres(autre).size() >= r.mode.par_equipe
	if r.en_jeu():
		b.add_child(_label("En cours : tu entres au prochain départ" if r.suis_pret() else "En cours : dis « Prêt » pour entrer au prochain départ", Jeu.ACCENT))
	elif Reseau.hote:
		var non := r.empechement()
		var x := _bouton(b, "Lancer" if non == "" else non, 170, r.lancer)
		x.disabled = non != ""
		if non == "":
			x.add_theme_color_override("font_color", Jeu.VERT)
	else:
		var non := r.empechement()
		b.add_child(_label("L'hôte peut lancer" if non == "" else ("" if non.begins_with("Dis") else non), Jeu.TEXTE_DOUX))

static func resultat(r: Rencontre) -> String:
	if r.mode.genre == DonneesMode.Genre.VAGUES:
		return r.annonce
	return "égalité, %d à %d" % [r.scores[1], r.scores[2]] if r.gagnants == 0 else "%s gagne, %d à %d" % [Rencontre.EQUIPES[r.gagnants], r.scores[r.gagnants], r.scores[3 - r.gagnants]]

## Tableau de fin : qui a fait quoi.
static func tableau(r: Rencontre) -> Control:
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 24)
	var l := r.dedans.duplicate()
	l.sort_custom(func(a: int, b: int) -> bool: return r.bilans.get(a, [0, 0])[0] > r.bilans.get(b, [0, 0])[0])
	for x in [["Pilote", Jeu.TEXTE_DOUX], ["Détruits", Jeu.TEXTE_DOUX], ["Tombé", Jeu.TEXTE_DOUX]] + l.reduce(func(t: Array, p: int) -> Array:
			var s: Array = r.bilans.get(p, [0, 0])
			return t + [[r.pseudo(p), Rencontre.COULEURS[r.equipes.get(p, 0)]], [str(s[0]), Jeu.TEXTE], [str(s[1]), Jeu.TEXTE]], []):
		var n := Label.new()
		n.text = x[0]
		n.custom_minimum_size.x = 60
		n.add_theme_color_override("font_color", x[1])
		g.add_child(n)
	return g
